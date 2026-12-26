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
        session.activate()
    }

    nonisolated func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        Task { @MainActor in
            self.isReachable = session.isReachable
            self.statusText = activationState == .activated ? "Connected to iPhone" : "Connecting…"
            _ = error
        }
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        Task { @MainActor in
            self.isReachable = session.isReachable
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        Task { @MainActor in
            self.handle(message)
        }
    }

    nonisolated func session(
        _ session: WCSession,
        didReceiveMessage message: [String: Any],
        replyHandler: @escaping ([String: Any]) -> Void
    ) {
        Task { @MainActor in
            self.handle(message)
            replyHandler(["ok": true])
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        Task { @MainActor in
            self.handle(applicationContext)
        }
    }

    private func handle(_ message: [String: Any]) {
        guard
            let idString = message["id"] as? String,
            let id = UUID(uuidString: idString),
            let typeRaw = message["type"] as? String,
            let type = CoachingEventType(rawValue: typeRaw),
            let timestamp = message["timestamp"] as? TimeInterval
        else {
            return
        }

        let event = CoachingEvent(
            id: id,
            type: type,
            timestamp: timestamp,
            message: message["message"] as? String
        )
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
