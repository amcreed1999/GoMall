import ConversationCoachCore
import Foundation
import WatchConnectivity
#if canImport(UIKit)
import UIKit
#endif

/// iPhone WatchConnectivity bridge. Coaching haptics prefer the Watch and fall back to the phone.
public final class PhoneWatchConnectivityService: NSObject, WatchConnecting, WCSessionDelegate, @unchecked Sendable {
    private let stateLock = NSLock()
    private var _connectionState: WatchConnectionState = .unavailable
    private var activationRequested = false

    public var connectionState: WatchConnectionState {
        stateLock.lock()
        defer { stateLock.unlock() }
        return _connectionState
    }

    public override init() {
        super.init()
    }

    public func activate() {
        guard WCSession.isSupported() else {
            setConnectionState(.unavailable)
            return
        }
        let session = WCSession.default
        session.delegate = self
        stateLock.lock()
        let shouldActivate = !activationRequested && session.activationState == .notActivated
        if shouldActivate {
            activationRequested = true
        }
        stateLock.unlock()
        if shouldActivate {
            session.activate()
        }
        refreshState(session)
    }

    public func sendCoachingEvent(_ event: CoachingEvent) async -> Bool {
        guard WCSession.isSupported() else { return false }
        let session = WCSession.default
        refreshState(session)
        guard session.activationState == .activated, session.isWatchAppInstalled else { return false }

        // Build the payload and snapshot reachability on this thread before any await.
        let payload = event.watchConnectivityPayload
        let isReachable = session.isReachable

        if isReachable {
            return await withCheckedContinuation { continuation in
                WCSession.default.sendMessage(
                    payload,
                    replyHandler: { _ in
                        continuation.resume(returning: true)
                    },
                    errorHandler: { _ in
                        continuation.resume(returning: false)
                    }
                )
            }
        }

        do {
            try WCSession.default.updateApplicationContext(payload)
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
        _ = activationState
        refreshState(session)
    }

    public func sessionDidBecomeInactive(_ session: WCSession) {
        refreshState(session)
    }

    public func sessionDidDeactivate(_ session: WCSession) {
        stateLock.lock()
        activationRequested = true
        stateLock.unlock()
        session.activate()
        refreshState(session)
    }

    public func sessionReachabilityDidChange(_ session: WCSession) {
        refreshState(session)
    }

    public func sessionWatchStateDidChange(_ session: WCSession) {
        refreshState(session)
    }

    private func refreshState(_ session: WCSession) {
        // Snapshot WCSession properties on the delegate/caller thread; do not retain `session`.
        let next: WatchConnectionState
        if !WCSession.isSupported() {
            next = .unavailable
        } else if session.activationState != .activated {
            next = .inactive
        } else if session.isReachable {
            next = .reachable
        } else if session.isPaired && session.isWatchAppInstalled {
            next = .connected
        } else {
            next = .inactive
        }
        setConnectionState(next)
    }

    private func setConnectionState(_ state: WatchConnectionState) {
        stateLock.lock()
        _connectionState = state
        stateLock.unlock()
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
    private let lock = NSLock()
    private var _connectionState: WatchConnectionState = .reachable
    private var _sentEvents: [CoachingEvent] = []

    public var connectionState: WatchConnectionState {
        get {
            lock.lock()
            defer { lock.unlock() }
            return _connectionState
        }
        set {
            lock.lock()
            _connectionState = newValue
            lock.unlock()
        }
    }

    public var sentEvents: [CoachingEvent] {
        lock.lock()
        defer { lock.unlock() }
        return _sentEvents
    }

    public init() {}

    public func activate() {}

    public func sendCoachingEvent(_ event: CoachingEvent) async -> Bool {
        lock.withLock {
            _sentEvents.append(event)
            let state = _connectionState
            return state == .reachable || state == .connected
        }
    }
}
