import Foundation

public enum AudioCaptureError: Error, Sendable, Equatable {
    case microphonePermissionDenied
    case engineUnavailable
    case alreadyRunning
}

/// Microphone capture used by a live coaching session.
public protocol AudioCapturing: AnyObject, Sendable {
    var isRunning: Bool { get }
    var sink: AudioBufferSink? { get set }
    func requestPermission() async -> Bool
    func start() async throws
    func stop()
}

/// Receives PCM buffers from ``AudioCapturing`` without persisting raw audio.
public protocol AudioBufferSink: AnyObject, Sendable {
    func receiveAudioBuffer(_ buffer: Any, time: TimeInterval)
}
