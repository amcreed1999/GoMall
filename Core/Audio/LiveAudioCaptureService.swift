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
        try session.setActive(true, options: .notifyOthersOnDeactivation)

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
        guard isRunning else { return }
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        isRunning = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}

/// In-memory stand-in used by previews and unit tests that do not need a microphone.
public final class PreviewAudioCaptureService: AudioCapturing, @unchecked Sendable {
    public private(set) var isRunning = false

    public init() {}

    public func requestPermission() async -> Bool { true }

    public func start() async throws {
        isRunning = true
    }

    public func stop() {
        isRunning = false
    }
}
