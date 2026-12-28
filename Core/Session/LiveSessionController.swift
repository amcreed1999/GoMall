import ConversationCoachCore
import Foundation
import Observation

/// Wires capture, recognition, metrics, coaching, persistence, and Watch delivery.
@MainActor
@Observable
public final class LiveSessionController {
    public private(set) var session: CoachingSession
    public private(set) var metrics: SessionMetrics = .empty
    public private(set) var liveTranscript: String = ""
    public private(set) var watchState: WatchConnectionState = .unavailable
    public private(set) var lastErrorMessage: String?
    public var settings: AppSettings

    private let audio: AudioCapturing
    private let speech: SpeechRecognizing
    private let store: SessionPersisting
    private let watch: WatchConnecting
    private let haptics: HapticPlaying
    private var metricsEngine: MetricsEngine
    private var coachingEngine: CoachingEngine
    private var clockTask: Task<Void, Never>?
    private var speechTask: Task<Void, Never>?
    private var startedAtUptime: TimeInterval = 0
    private var pausedAccumulated: TimeInterval = 0
    private var pauseBegan: TimeInterval?
    private var segmentsByID: [UUID: TranscriptSegment] = [:]

    public init(
        audio: AudioCapturing,
        speech: SpeechRecognizing,
        store: SessionPersisting,
        watch: WatchConnecting,
        haptics: HapticPlaying,
        settings: AppSettings = .default
    ) {
        self.audio = audio
        self.speech = speech
        self.store = store
        self.watch = watch
        self.haptics = haptics
        self.settings = settings
        self.session = CoachingSession(thresholds: settings.thresholds)
        self.metricsEngine = MetricsEngine(thresholds: settings.thresholds)
        self.coachingEngine = CoachingEngine(thresholds: settings.thresholds)
    }

    public func start() async {
        lastErrorMessage = nil
        watch.activate()
        watchState = watch.connectionState

        session = CoachingSession(
            startedAt: Date(),
            status: .running,
            thresholds: settings.thresholds
        )
        metricsEngine.reset(thresholds: settings.thresholds)
        coachingEngine.reset(thresholds: settings.thresholds)
        segmentsByID = [:]
        liveTranscript = ""
        metrics = .empty
        pausedAccumulated = 0
        pauseBegan = nil
        startedAtUptime = ProcessInfo.processInfo.systemUptime

        do {
            try await speech.prepare()
            try await speech.start()
            try await audio.start()
        } catch {
            lastErrorMessage = error.localizedDescription
            session.status = .idle
            return
        }

        listenForSpeech()
        startClock()
    }

    public func pause() {
        guard session.status == .running else { return }
        session.status = .paused
        pauseBegan = ProcessInfo.processInfo.systemUptime
        audio.stop()
    }

    public func resume() async {
        guard session.status == .paused else { return }
        if let pauseBegan {
            pausedAccumulated += ProcessInfo.processInfo.systemUptime - pauseBegan
        }
        pauseBegan = nil
        session.status = .running
        do {
            try await audio.start()
        } catch {
            lastErrorMessage = error.localizedDescription
        }
    }

    public func end() async {
        clockTask?.cancel()
        speechTask?.cancel()
        clockTask = nil
        speechTask = nil
        audio.stop()
        await speech.stop()

        session.status = .ended
        session.endedAt = Date()
        session.metrics = metricsEngine.snapshot()
        session.events = coachingEngine.allEvents
        session.segments = orderedSegments()
        metrics = session.metrics

        if settings.transcriptRetentionEnabled {
            try? await store.save(session)
        }
    }

    public var elapsedSeconds: TimeInterval {
        metrics.elapsedSeconds
    }

    private func listenForSpeech() {
        speechTask = Task { [weak self] in
            guard let self else { return }
            // Capture the Sendable AsyncStream before iterating so we do not
            // repeatedly touch actor-isolated properties across suspensions.
            let updates = self.speech.updates
            for await update in updates {
                await self.handle(update)
            }
        }
    }

    private func startClock() {
        clockTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(250))
                guard let self else { return }
                await self.tick()
            }
        }
    }

    private func handle(_ update: TranscriptUpdate) async {
        guard session.status == .running else { return }
        metricsEngine.ingest(update)
        segmentsByID[update.segmentID] = update.segment
        liveTranscript = orderedSegments()
            .map(\.text)
            .joined(separator: " ")
        await evaluateCoaching()
    }

    private func tick() async {
        guard session.status == .running else { return }
        let elapsed = currentElapsed()
        metricsEngine.advance(to: elapsed)
        watchState = watch.connectionState
        await evaluateCoaching()
    }

    private func evaluateCoaching() async {
        let snapshot = metricsEngine.snapshot()
        metrics = snapshot
        session.metrics = snapshot
        session.segments = orderedSegments()

        let now = snapshot.elapsedSeconds
        _ = coachingEngine.evaluate(metrics: snapshot, at: now)
        session.events = coachingEngine.allEvents

        let ready = coachingEngine.eventsReadyForWatchDelivery(at: now)
        for event in ready {
            var delivered = false
            if settings.watchFeedbackEnabled {
                delivered = await watch.sendCoachingEvent(event)
            }
            if delivered {
                coachingEngine.markDelivered(event.id)
            } else {
                haptics.playFallbackHaptic()
                coachingEngine.markDelivered(event.id)
            }
        }
        session.events = coachingEngine.allEvents
    }

    private func currentElapsed() -> TimeInterval {
        let now = ProcessInfo.processInfo.systemUptime
        let paused = pauseBegan.map { now - $0 } ?? 0
        return max(0, now - startedAtUptime - pausedAccumulated - paused)
    }

    private func orderedSegments() -> [TranscriptSegment] {
        segmentsByID.values.sorted { $0.startTime < $1.startTime }
    }
}
