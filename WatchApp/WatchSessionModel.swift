import ConversationCoachCore
import Foundation
import Observation
import WatchConnectivity
import WatchKit

@MainActor
@Observable
final class WatchSessionModel: NSObject, WCSessionDelegate {
    var lastEvent: CoachingEvent?
    var statusText = "Waiting for iPhone"
    var isReachable = false
    private var activationRequested = false

    override init() {
        super.init()
        activate()
    }

    func activate() {
        guard WCSession.isSupported() else {
            statusText = "Watch connectivity unavailable"
            return
        }
        let session = WCSession.default
        session.delegate = self
        guard !activationRequested, session.activationState == .notActivated else { return }
        activationRequested = true
        session.activate()
    }

    nonisolated func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        // Extract Sendable values on the delegate thread before hopping actors.
        let isReachable = session.isReachable
        let statusText = activationState == .activated ? "Connected to iPhone" : "Connecting…"
        let pendingEvent = CoachingEvent.fromWatchConnectivityPayload(session.receivedApplicationContext)
        _ = error
        Task { @MainActor in
            self.isReachable = isReachable
            self.statusText = statusText
            if let pendingEvent {
                self.handle(pendingEvent)
            }
        }
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        let isReachable = session.isReachable
        Task { @MainActor in
            self.isReachable = isReachable
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        _ = session
        guard let event = CoachingEvent.fromWatchConnectivityPayload(message) else { return }
        Task { @MainActor in
            self.handle(event)
        }
    }

    nonisolated func session(
        _ session: WCSession,
        didReceiveMessage message: [String: Any],
        replyHandler: @escaping ([String: Any]) -> Void
    ) {
        _ = session
        let event = CoachingEvent.fromWatchConnectivityPayload(message)
        // Reply on the delegate thread; do not send the non-Sendable closure across actors.
        replyHandler(["ok": true])
        guard let event else { return }
        Task { @MainActor in
            self.handle(event)
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        _ = session
        guard let event = CoachingEvent.fromWatchConnectivityPayload(applicationContext) else { return }
        Task { @MainActor in
            self.handle(event)
        }
    }

    private func handle(_ event: CoachingEvent) {
        lastEvent = event
        statusText = event.type.title
        playHaptic(for: event.type)
    }

    private func playHaptic(for type: CoachingEventType) {
        let device = WKInterfaceDevice.current()
        switch type {
        case .paceViolation:
            device.play(.directionUp)
        case .durationViolation:
            device.play(.notification)
        }
    }
}
