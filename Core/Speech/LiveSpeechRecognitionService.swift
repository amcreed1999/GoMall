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
        let analyzer = SpeechAnalyzer(modules: [detector, transcriber])

        let (stream, inputContinuation) = AsyncStream<AnalyzerInput>.makeStream()
        self.transcriber = transcriber
        self.detector = detector
        self.analyzer = analyzer
        self.inputContinuation = inputContinuation
        self.isRunning = true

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
                        segmentID: Self.segmentID(start: start),
                        text: text,
                        startTime: start,
                        endTime: end,
                        isFinal: isFinal,
                        speaker: .unknown
                    )
                    self.continuation.yield(update)
                }
            } catch {
                self.continuation.finish()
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
        guard isRunning, let pcm = buffer as? AVAudioPCMBuffer else { return }
        inputContinuation?.yield(AnalyzerInput(buffer: pcm))
        _ = time
    }

    public func stop() async {
        isRunning = false
        inputContinuation?.finish()
        inputContinuation = nil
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
    }

    /// Volatile revisions of the same audio span share a start time, so this ID
    /// lets MetricsEngine replace provisional word counts instead of adding them.
    private static func segmentID(start: TimeInterval) -> UUID {
        let startMs = abs(Int((start * 1000).rounded()))
        let raw = String(format: "00000000-0000-4000-8000-%012d", startMs % 1_000_000_000_000)
        return UUID(uuidString: raw) ?? UUID()
    }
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

    public func emit(_ update: TranscriptUpdate) {
        continuation.yield(update)
    }
}
