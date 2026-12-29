import AVFoundation
import ConversationCoachCore
import CoreMedia
import Foundation
import Speech

/// SpeechAnalyzer pipeline using SpeechTranscriber and SpeechDetector.
/// Recognition stays on device; this type does not persist raw audio.
public final class LiveSpeechRecognitionService: SpeechRecognizing, @unchecked Sendable {
    public let updates: AsyncStream<TranscriptUpdate>

    private let continuation: AsyncStream<TranscriptUpdate>.Continuation
    private var analyzer: SpeechAnalyzer?
    private var transcriber: SpeechTranscriber?
    private var detector: SpeechDetector?
    private var inputContinuation: AsyncStream<AnalyzerInput>.Continuation?
    private var resultsTask: Task<Void, Never>?
    private var detectorTask: Task<Void, Never>?
    private var isRunning = false
    private var analyzerFormat: AVAudioFormat?
    private var converter: AVAudioConverter?
    private var volatileSegmentID: UUID?
    private var analyzerSamples: Int64 = 0
    private var audioRing: [TimedAnalyzerBuffer] = []
    private let ringSeconds: TimeInterval = 45
    private let bufferLock = NSLock()
    private let locale: Locale

    public init(locale: Locale = .current) {
        self.locale = locale
        var captured: AsyncStream<TranscriptUpdate>.Continuation?
        self.updates = AsyncStream { continuation in
            captured = continuation
        }
        self.continuation = captured!
    }

    public func prepare() async throws {
        guard SpeechTranscriber.isAvailable else {
            throw SpeechRecognitionError.unavailable
        }

        let wanted = locale.identifier(.bcp47)
        let supported = await SpeechTranscriber.supportedLocales
        guard supported.contains(where: { $0.identifier(.bcp47) == wanted }) else {
            throw SpeechRecognitionError.localeUnsupported
        }

        let installed = await SpeechTranscriber.installedLocales
        if installed.contains(where: { $0.identifier(.bcp47) == wanted }) {
            return
        }

        let probe = SpeechTranscriber(locale: locale, preset: .progressiveTranscription)
        if let request = try await AssetInventory.assetInstallationRequest(supporting: [probe]) {
            do {
                try await request.downloadAndInstall()
            } catch {
                throw SpeechRecognitionError.assetInstallationFailed
            }
        }
    }

    public func start() async throws {
        try await prepare()

        let transcriber = SpeechTranscriber(
            locale: locale,
            transcriptionOptions: [],
            reportingOptions: [.volatileResults],
            attributeOptions: [.audioTimeRange]
        )
        let detector = SpeechDetector()
        let modules: [any SpeechModule] = [detector, transcriber]
        guard let format = Self.int16Format(
            from: await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: modules)
        ) else {
            throw SpeechRecognitionError.audioFormatUnavailable
        }
        let analyzer = SpeechAnalyzer(modules: modules)

        let (stream, inputContinuation) = AsyncStream<AnalyzerInput>.makeStream()
        self.transcriber = transcriber
        self.detector = detector
        self.analyzer = analyzer
        self.inputContinuation = inputContinuation
        bufferLock.withLock {
            self.analyzerFormat = format
            self.converter = nil
            self.volatileSegmentID = nil
            self.analyzerSamples = 0
            self.audioRing = []
            self.isRunning = true
        }

        try await analyzer.prepareToAnalyze(in: format)
        try await analyzer.start(inputSequence: stream)

        // Bind result sequences before creating Tasks so we do not capture the
        // non-Sendable SpeechTranscriber / SpeechDetector instances across isolation.
        let transcriptionResults = transcriber.results
        let detectorResults = detector.results

        resultsTask = Task { [weak self] in
            guard let self else { return }
            do {
                for try await result in transcriptionResults {
                    // Materialize Sendable values before yielding across the stream.
                    let text = String(result.text.characters)
                    let start = result.range.start.seconds
                    let end = result.range.end.seconds
                    let isFinal = result.isFinal
                    let update = TranscriptUpdate(
                        segmentID: self.segmentID(isFinal: isFinal),
                        text: text,
                        startTime: start,
                        endTime: end,
                        isFinal: isFinal,
                        speaker: .unknown
                    )
                    self.continuation.yield(update)
                }
            } catch {
                // Keep the updates stream open so a later session can still publish.
            }
        }

        detectorTask = Task { [weak self] in
            guard let self else { return }
            do {
                for try await result in detectorResults {
                    _ = result
                    _ = self
                }
            } catch {
                // Detector failures should not tear down transcription.
            }
        }
    }

    public func appendAudioBuffer(_ buffer: Any, time: TimeInterval) async {
        _ = time
        bufferLock.withLock {
            guard isRunning, let pcm = buffer as? AVAudioPCMBuffer else { return }
            guard let converted = convertToAnalyzerFormat(pcm) else { return }
            rememberAnalyzerAudio(converted)
            inputContinuation?.yield(AnalyzerInput(buffer: converted))
        }
    }

    public func recentPCM(from start: TimeInterval, to end: TimeInterval) -> Any? {
        bufferLock.withLock {
            sliceRing(from: start, to: end)
        }
    }

    public func stop() async {
        bufferLock.withLock {
            isRunning = false
            inputContinuation?.finish()
            inputContinuation = nil
            analyzerFormat = nil
            converter = nil
            analyzerSamples = 0
            audioRing = []
        }
        resultsTask?.cancel()
        detectorTask?.cancel()
        resultsTask = nil
        detectorTask = nil
        if let analyzer {
            try? await analyzer.finalizeAndFinishThroughEndOfInput()
        }
        analyzer = nil
        transcriber = nil
        detector = nil
        volatileSegmentID = nil
    }

    /// SpeechAnalyzer requires 16-bit integer PCM and does not convert input itself.
    private static func int16Format(from format: AVAudioFormat?) -> AVAudioFormat? {
        if let format, format.commonFormat == .pcmFormatInt16 {
            return format
        }
        return AVAudioFormat(
            commonFormat: .pcmFormatInt16,
            sampleRate: format?.sampleRate ?? 16_000,
            channels: 1,
            interleaved: false
        )
    }

    private func convertToAnalyzerFormat(_ buffer: AVAudioPCMBuffer) -> AVAudioPCMBuffer? {
        guard let analyzerFormat else { return nil }
        if buffer.format == analyzerFormat {
            return buffer
        }

        if converter?.inputFormat != buffer.format || converter?.outputFormat != analyzerFormat {
            converter = AVAudioConverter(from: buffer.format, to: analyzerFormat)
        }
        guard let converter else { return nil }

        let ratio = analyzerFormat.sampleRate / max(buffer.format.sampleRate, 1)
        let capacity = AVAudioFrameCount((Double(buffer.frameLength) * ratio).rounded(.up)) + 32
        guard let output = AVAudioPCMBuffer(pcmFormat: analyzerFormat, frameCapacity: max(capacity, 1)) else {
            return nil
        }

        var consumed = false
        var error: NSError?
        let status = converter.convert(to: output, error: &error) { _, outStatus in
            if consumed {
                outStatus.pointee = .noDataNow
                return nil
            }
            consumed = true
            outStatus.pointee = .haveData
            return buffer
        }
        guard error == nil, status != .error, output.frameLength > 0 else { return nil }
        return output
    }

    /// Keep one ID for the in-flight hypothesis so revisions replace word counts
    /// even when SpeechTranscriber jitters the reported start time.
    private func segmentID(isFinal: Bool) -> UUID {
        if let volatileSegmentID {
            if isFinal {
                self.volatileSegmentID = nil
            }
            return volatileSegmentID
        }
        let id = UUID()
        if !isFinal {
            volatileSegmentID = id
        }
        return id
    }

    /// Stamp converted buffers on the analyzer sample clock so transcript ranges line up.
    private func rememberAnalyzerAudio(_ buffer: AVAudioPCMBuffer) {
        guard let stored = PCMBufferCopy.clone(buffer),
              let format = analyzerFormat
        else {
            return
        }

        let start = Double(analyzerSamples) / max(format.sampleRate, 1)
        analyzerSamples += Int64(stored.frameLength)
        audioRing.append(TimedAnalyzerBuffer(startTime: start, buffer: stored))

        let newestEnd = Double(analyzerSamples) / max(format.sampleRate, 1)
        let cutoff = newestEnd - ringSeconds
        audioRing.removeAll { timed in
            let duration = Double(timed.buffer.frameLength) / max(timed.buffer.format.sampleRate, 1)
            return timed.startTime + duration < cutoff
        }
    }

    private func sliceRing(from start: TimeInterval, to end: TimeInterval) -> AVAudioPCMBuffer? {
        guard end > start, analyzerFormat != nil else { return nil }

        var pieces: [AVAudioPCMBuffer] = []
        for timed in audioRing {
            let sampleRate = timed.buffer.format.sampleRate
            let bufferEnd = timed.startTime + (Double(timed.buffer.frameLength) / max(sampleRate, 1))
            let overlapStart = max(start, timed.startTime)
            let overlapEnd = min(end, bufferEnd)
            guard overlapEnd > overlapStart else { continue }

            let startFrame = AVAudioFrameCount(((overlapStart - timed.startTime) * sampleRate).rounded(.down))
            let endFrame = AVAudioFrameCount(((overlapEnd - timed.startTime) * sampleRate).rounded(.up))
            let clampedEnd = min(endFrame, timed.buffer.frameLength)
            guard clampedEnd > startFrame,
                  let slice = slice(timed.buffer, startFrame: startFrame, endFrame: clampedEnd)
            else {
                continue
            }
            pieces.append(slice)
        }

        return AudioFeatureEmbedding.concatenate(pieces)
    }

    private func slice(
        _ buffer: AVAudioPCMBuffer,
        startFrame: AVAudioFrameCount,
        endFrame: AVAudioFrameCount
    ) -> AVAudioPCMBuffer? {
        let frameCount = endFrame - startFrame
        guard frameCount > 0,
              let output = AVAudioPCMBuffer(pcmFormat: buffer.format, frameCapacity: frameCount)
        else {
            return nil
        }
        output.frameLength = frameCount

        let source = UnsafeMutableAudioBufferListPointer(buffer.mutableAudioBufferList)
        let destination = UnsafeMutableAudioBufferListPointer(output.mutableAudioBufferList)
        guard source.count == destination.count else { return nil }

        let bytesPerFrame = Int(buffer.format.streamDescription.pointee.mBytesPerFrame)
        guard bytesPerFrame > 0 else { return nil }

        for index in 0..<source.count {
            guard let src = source[index].mData, let dst = destination[index].mData else { return nil }
            memcpy(
                dst,
                src.advanced(by: Int(startFrame) * bytesPerFrame),
                Int(frameCount) * bytesPerFrame
            )
            destination[index].mDataByteSize = UInt32(Int(frameCount) * bytesPerFrame)
        }
        return output
    }
}

private struct TimedAnalyzerBuffer {
    var startTime: TimeInterval
    var buffer: AVAudioPCMBuffer
}

public final class PreviewSpeechRecognitionService: SpeechRecognizing, @unchecked Sendable {
    public let updates: AsyncStream<TranscriptUpdate>
    private let continuation: AsyncStream<TranscriptUpdate>.Continuation

    public init() {
        var captured: AsyncStream<TranscriptUpdate>.Continuation?
        self.updates = AsyncStream { continuation in
            captured = continuation
        }
        self.continuation = captured!
    }

    public func prepare() async throws {}
    public func start() async throws {}
    public func appendAudioBuffer(_ buffer: Any, time: TimeInterval) async {
        _ = buffer
        _ = time
    }

    public func stop() async {
        continuation.finish()
    }

    public func recentPCM(from start: TimeInterval, to end: TimeInterval) -> Any? {
        _ = start
        _ = end
        return nil
    }

    public func emit(_ update: TranscriptUpdate) {
        continuation.yield(update)
    }
}
