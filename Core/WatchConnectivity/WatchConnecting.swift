import ConversationCoachCore
import Foundation

public enum WatchConnectionState: String, Sendable, Equatable {
    case unavailable
    case inactive
    case reachable
    case connected

    public var displayName: String {
        switch self {
        case .unavailable:
            return "Watch unavailable"
        case .inactive:
            return "Watch not reachable"
        case .reachable:
            return "Watch reachable"
        case .connected:
            return "Watch connected"
        }
    }
}

public protocol WatchConnecting: AnyObject, Sendable {
    var connectionState: WatchConnectionState { get }
    func activate()
    func sendCoachingEvent(_ event: CoachingEvent) async -> Bool
}

public protocol HapticPlaying: AnyObject, Sendable {
    func playFallbackHaptic()
}
