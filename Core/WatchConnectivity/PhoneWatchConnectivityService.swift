import ConversationCoachCore
import Foundation
import WatchConnectivity
#if canImport(UIKit)
import UIKit
#endif

/// iPhone WatchConnectivity bridge. Coaching haptics prefer the Watch and fall back to the phone.
public final class PhoneWatchConnectivityService: NSObject, WatchConnecting, WCSessionDelegate, @unchecked Sendable {
    public private(set) var connectionState: WatchConnectionState = .unavailable

    public override init() {
        super.init()
    }

    public func activate() {
        guard WCSession.isSupported() else {
            connectionState = .unavailable
            return
        }
        let session = WCSession.default
        session.delegate = self
        session.activate()
        refreshState(session)
    }

    public func sendCoachingEvent(_ event: CoachingEvent) async -> Bool {
        guard WCSession.isSupported() else { return false }
        let session = WCSession.default
        refreshState(session)
        guard session.activationState == .activated else { return false }

        let payload: [String: Any] = [
            "id": event.id.uuidString,
            "type": event.type.rawValue,
            "timestamp": event.timestamp,
            "message": event.message,
        ]

        if session.isReachable {
            return await withCheckedContinuation { continuation in
                session.sendMessage(payload, replyHandler: { _ in
                    continuation.resume(returning: true)
                }, errorHandler: { _ in
                    continuation.resume(returning: false)
                })
            }
        }

        do {
            try session.updateApplicationContext(payload)
            return true
        } catch {
            return false
        }
    }

    public func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        _ = error
        refreshState(session)
        _ = activationState
    }

    public func sessionDidBecomeInactive(_ session: WCSession) {
        refreshState(session)
    }

    public func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
        refreshState(session)
    }

    public func sessionReachabilityDidChange(_ session: WCSession) {
        refreshState(session)
    }

    private func refreshState(_ session: WCSession) {
        if !WCSession.isSupported() {
            connectionState = .unavailable
        } else if session.activationState != .activated {
            connectionState = .inactive
        } else if session.isReachable {
            connectionState = .reachable
        } else if session.isPaired && session.isWatchAppInstalled {
            connectionState = .connected
        } else {
            connectionState = .inactive
        }
    }
}

public final class PhoneHapticPlayer: HapticPlaying, @unchecked Sendable {
    public init() {}

    public func playFallbackHaptic() {
        #if canImport(UIKit)
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.warning)
        #endif
    }
}

public final class PreviewWatchConnectivityService: WatchConnecting, @unchecked Sendable {
    public var connectionState: WatchConnectionState = .reachable
    public private(set) var sentEvents: [CoachingEvent] = []

    public init() {}

    public func activate() {}

    public func sendCoachingEvent(_ event: CoachingEvent) async -> Bool {
        sentEvents.append(event)
        return connectionState == .reachable || connectionState == .connected
    }
}
