import AVFoundation
import Foundation

/// Live `AVAudioEngine` microphone capture. Raw audio is not written to disk.
public final class LiveAudioCaptureService: AudioCapturing, @unchecked Sendable {
    public private(set) var isRunning = false

    private let engine = AVAudioEngine()
    public weak var sink: AudioBufferSink?

    public init() {}

    public func requestPermission() async -> Bool {
        await withCheckedContinuation { continuation in
            AVAudioApplication.requestRecordPermission { granted in
                continuation.resume(returning: granted)
            }
        }
    }

    public func start() async throws {
        if isRunning {
            throw AudioCaptureError.alreadyRunning
        }

        let granted = await requestPermission()
        guard granted else {
            throw AudioCaptureError.microphonePermissionDenied
        }

        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.record, mode: .measurement, options: [.duckOthers])
        try await activate(session)

        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else {
            throw AudioCaptureError.engineUnavailable
        }

        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, time in
            // AVAudioPCMBuffer / AVAudioTime are not Sendable. Extract the time as a
            // primitive and deliver the buffer on this realtime callback thread only —
            // do not hop actors while still holding the buffer.
            let seconds = Double(time.sampleTime) / max(time.sampleRate, 1)
            guard let sink = self?.sink else { return }
            sink.receiveAudioBuffer(buffer, time: seconds)
        }

        engine.prepare()
        try engine.start()
        isRunning = true
    }

    public func stop() {
        if isRunning {
            engine.inputNode.removeTap(onBus: 0)
            engine.stop()
            isRunning = false
        }
        deactivate(AVAudioSession.sharedInstance())
    }

    private func activate(_ session: AVAudioSession) async throws {
        if #available(iOS 27.0, *) {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                session.activate(options: []) { activated, error in
                    if let error {
                        continuation.resume(throwing: error)
                    } else if activated {
                        continuation.resume()
                    } else {
                        continuation.resume(throwing: AudioCaptureError.engineUnavailable)
                    }
                }
            }
        } else {
            try await Task.detached(priority: .userInitiated) {
                try AVAudioSession.sharedInstance().setActive(true, options: .notifyOthersOnDeactivation)
            }.value
        }
    }

    private func deactivate(_ session: AVAudioSession) {
        if #available(iOS 27.0, *) {
            session.deactivate(options: .notifyOthersOnDeactivation) { _, _ in }
        } else {
            Task.detached(priority: .userInitiated) {
                try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            }
        }
    }
}

/// Copies a tap buffer before it is reused by `AVAudioEngine`.
enum PCMBufferCopy {
    static func clone(_ buffer: AVAudioPCMBuffer) -> AVAudioPCMBuffer? {
        guard buffer.frameLength > 0 else { return nil }
        guard let copy = AVAudioPCMBuffer(pcmFormat: buffer.format, frameCapacity: buffer.frameLength) else {
            return nil
        }
        copy.frameLength = buffer.frameLength

        let source = UnsafeMutableAudioBufferListPointer(buffer.mutableAudioBufferList)
        let destination = UnsafeMutableAudioBufferListPointer(copy.mutableAudioBufferList)
        guard source.count == destination.count else { return nil }

        for index in 0..<source.count {
            guard let src = source[index].mData, let dst = destination[index].mData else { return nil }
            memcpy(dst, src, Int(source[index].mDataByteSize))
            destination[index].mDataByteSize = source[index].mDataByteSize
        }
        return copy
    }
}

/// Forwards copied microphone buffers into speech recognition off the audio thread.
final class SpeechRecognitionAudioSink: AudioBufferSink, @unchecked Sendable {
    private let speech: SpeechRecognizing

    init(speech: SpeechRecognizing) {
        self.speech = speech
    }

    func receiveAudioBuffer(_ buffer: Any, time: TimeInterval) {
        guard let pcm = buffer as? AVAudioPCMBuffer, let copied = PCMBufferCopy.clone(pcm) else { return }
        let boxed = UncheckedPCMBuffer(buffer: copied)
        let speech = speech
        Task {
            await speech.appendAudioBuffer(boxed.buffer, time: time)
        }
    }
}

private struct UncheckedPCMBuffer: @unchecked Sendable {
    let buffer: AVAudioPCMBuffer
}

/// In-memory stand-in used by previews and unit tests that do not need a microphone.
public final class PreviewAudioCaptureService: AudioCapturing, @unchecked Sendable {
    public private(set) var isRunning = false
    public var sink: AudioBufferSink?

    public init() {}

    public func requestPermission() async -> Bool { true }

    public func start() async throws {
        isRunning = true
    }

    public func stop() {
        isRunning = false
    }
}
