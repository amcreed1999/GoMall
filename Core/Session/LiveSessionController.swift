import ConversationCoachCore
import Foundation
import Observation

/// Wires capture, recognition, metrics, coaching, persistence, and Watch delivery.
@MainActor
@Observable
public final class LiveSessionController {
    public private(set) var session: CoachingSession
    public private(set) var metrics: SessionMetrics = .empty
    public private(set) var displayWPM: Double?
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
    private let audioSink: SpeechRecognitionAudioSink
    private let speakerAttributor: LiveSpeakerAttributor
    private var pendingAttribution: [UUID: TranscriptUpdate] = [:]
    private var attributionTask: Task<Void, Never>?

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
        let audioSink = SpeechRecognitionAudioSink(speech: speech)
        self.audioSink = audioSink
        self.speakerAttributor = LiveSpeakerAttributor(speech: speech)
        audio.sink = audioSink
    }

    public func activateWatchConnectivity() {
        watch.activate()
        watchState = watch.connectionState
    }

    public func start() async {
        lastErrorMessage = nil
        activateWatchConnectivity()

        session = CoachingSession(
            startedAt: Date(),
            status: .running,
            thresholds: settings.thresholds
        )
        metricsEngine.reset(thresholds: settings.thresholds)
        coachingEngine.reset(thresholds: settings.thresholds)
        attributionTask?.cancel()
        attributionTask = nil
        pendingAttribution = [:]
        speakerAttributor.reset()
        metricsEngine.userSpeechOnly = speakerAttributor.isEnabled
        metrics = metricsEngine.snapshot()
        segmentsByID = [:]
        liveTranscript = ""
        displayWPM = nil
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
            audio.stop()
            await speech.stop()
            return
        }

        startedAtUptime = ProcessInfo.processInfo.systemUptime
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
        clockTask = nil
        await attributionTask?.value
        attributionTask = nil
        pendingAttribution = [:]
        audio.stop()
        await speech.stop()

        session.status = .ended
        session.endedAt = Date()
        session.metrics = metricsEngine.snapshot()
        session.events = coachingEngine.allEvents
        session.segments = orderedSegments()
        metrics = session.metrics
        displayWPM = session.metrics.currentWPM

        if settings.transcriptRetentionEnabled {
            try? await store.save(session)
        }
    }

    public var elapsedSeconds: TimeInterval {
        metrics.elapsedSeconds
    }

    private func listenForSpeech() {
        // Cancelling this consumer would permanently end the shared updates stream.
        guard speechTask == nil else { return }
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
        var update = update
        update.speaker = speakerAttributor.cachedSpeaker(for: update.segmentID)
        metricsEngine.ingest(update)
        segmentsByID[update.segmentID] = update.segment
        liveTranscript = labeledTranscript()
        pendingAttribution[update.segmentID] = update
        attributePendingSpeakers()
        await evaluateCoaching()
    }

    /// Label speakers off the transcript path so feature extraction cannot stall transcription.
    private func attributePendingSpeakers() {
        guard attributionTask == nil, speakerAttributor.isEnabled else {
            if !speakerAttributor.isEnabled { pendingAttribution = [:] }
            return
        }
        let sessionID = session.id
        attributionTask = Task { [weak self] in
            guard let self else { return }
            defer { if self.session.id == sessionID { self.attributionTask = nil } }
            while let next = self.pendingAttribution.values.min(by: { $0.startTime < $1.startTime }) {
                self.pendingAttribution[next.segmentID] = nil
                let speaker = await self.speakerAttributor.speaker(for: next)
                guard self.session.id == sessionID, self.session.status != .ended else { return }
                guard var segment = self.segmentsByID[next.segmentID], segment.speaker != speaker else { continue }
                segment.speaker = speaker
                self.segmentsByID[segment.id] = segment
                self.metricsEngine.ingest(segment.update)
                self.liveTranscript = self.labeledTranscript()
                if self.session.status == .running {
                    await self.evaluateCoaching()
                }
            }
        }
    }

    private func tick() async {
        guard session.status == .running else { return }
        let elapsed = currentElapsed()
        metricsEngine.advance(to: elapsed)
        watchState = watch.connectionState
        await evaluateCoaching()
        smoothDisplayedPace()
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

    private func smoothDisplayedPace() {
        guard let wpm = metrics.currentWPM else {
            displayWPM = nil
            return
        }
        if let displayWPM {
            self.displayWPM = (displayWPM * 0.7) + (wpm * 0.3)
        } else {
            displayWPM = wpm
        }
    }

    private func currentElapsed() -> TimeInterval {
        let now = ProcessInfo.processInfo.systemUptime
        let paused = pauseBegan.map { now - $0 } ?? 0
        return max(0, now - startedAtUptime - pausedAccumulated - paused)
    }

    private func orderedSegments() -> [TranscriptSegment] {
        segmentsByID.values.sorted { $0.startTime < $1.startTime }
    }

    private func labeledTranscript() -> String {
        let segments = orderedSegments().filter {
            !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        let attributed = segments.contains { $0.speaker.isAttributed }
        return segments.map { segment in
            if attributed {
                return "\(segment.speaker.displayName): \(segment.text)"
            }
            return segment.text
        }
        .joined(separator: "\n")
    }
}
