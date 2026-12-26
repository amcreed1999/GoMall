import ConversationCoachCore
import Foundation
import Observation

@MainActor
@Observable
final class AppModel {
    var sessions: [CoachingSession] = []
    var settings: AppSettings = .default
    var selectedSession: CoachingSession?
    var isShowingLiveSession = false
    var loadError: String?

    let store: SessionPersisting
    let liveSession: LiveSessionController

    init(
        store: SessionPersisting? = nil,
        audio: AudioCapturing = LiveAudioCaptureService(),
        speech: SpeechRecognizing = LiveSpeechRecognitionService(),
        watch: WatchConnecting = PhoneWatchConnectivityService(),
        haptics: HapticPlaying = PhoneHapticPlayer()
    ) {
        let resolvedStore: SessionPersisting
        if let store {
            resolvedStore = store
        } else if let swiftData = try? SwiftDataSessionStore() {
            resolvedStore = swiftData
        } else {
            resolvedStore = InMemorySessionStore()
        }

        self.store = resolvedStore
        self.liveSession = LiveSessionController(
            audio: audio,
            speech: speech,
            store: resolvedStore,
            watch: watch,
            haptics: haptics
        )
    }

    func load() async {
        do {
            settings = try await store.loadSettings()
            liveSession.settings = settings
            sessions = try await store.loadSessions()
            loadError = nil
        } catch {
            loadError = error.localizedDescription
        }
    }

    func startSession() async {
        liveSession.settings = settings
        isShowingLiveSession = true
        await liveSession.start()
    }

    func endSession() async {
        await liveSession.end()
        isShowingLiveSession = false
        selectedSession = liveSession.session
        await load()
    }

    func saveSettings() async {
        liveSession.settings = settings
        try? await store.saveSettings(settings)
    }

    var recentSessions: [CoachingSession] {
        Array(sessions.prefix(5))
    }

    var averagePace: Double {
        let values = sessions.map(\.metrics.averageWPM).filter { $0 > 0 }
        guard !values.isEmpty else { return 0 }
        return values.reduce(0, +) / Double(values.count)
    }
}
