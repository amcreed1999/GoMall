import ConversationCoachCore
import Foundation
import SwiftData

@Model
final class PersistedSession {
    @Attribute(.unique) var id: UUID
    var startedAt: Date
    var endedAt: Date?
    var statusRaw: String
    var payload: Data

    init(session: CoachingSession) throws {
        self.id = session.id
        self.startedAt = session.startedAt
        self.endedAt = session.endedAt
        self.statusRaw = session.status.rawValue
        self.payload = try JSONEncoder().encode(session)
    }

    func decoded() throws -> CoachingSession {
        try JSONDecoder().decode(CoachingSession.self, from: payload)
    }

    func apply(_ session: CoachingSession) throws {
        startedAt = session.startedAt
        endedAt = session.endedAt
        statusRaw = session.status.rawValue
        payload = try JSONEncoder().encode(session)
    }
}

@Model
final class PersistedSettings {
    var payload: Data

    init(settings: AppSettings) throws {
        self.payload = try JSONEncoder().encode(settings)
    }
}

/// Local SwiftData store. Sessions never leave the device.
public final class SwiftDataSessionStore: SessionPersisting, @unchecked Sendable {
    private let container: ModelContainer

    public init(inMemory: Bool = false) throws {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: inMemory)
        self.container = try ModelContainer(
            for: PersistedSession.self,
            PersistedSettings.self,
            configurations: configuration
        )
    }

    public func loadSessions() async throws -> [CoachingSession] {
        let context = ModelContext(container)
        let descriptor = FetchDescriptor<PersistedSession>(
            sortBy: [SortDescriptor(\.startedAt, order: .reverse)]
        )
        return try context.fetch(descriptor).map { try $0.decoded() }
    }

    public func save(_ session: CoachingSession) async throws {
        let context = ModelContext(container)
        let sessionID = session.id
        let descriptor = FetchDescriptor<PersistedSession>(
            predicate: #Predicate { $0.id == sessionID }
        )
        if let existing = try context.fetch(descriptor).first {
            try existing.apply(session)
        } else {
            context.insert(try PersistedSession(session: session))
        }
        try context.save()
    }

    public func delete(id: UUID) async throws {
        let context = ModelContext(container)
        let descriptor = FetchDescriptor<PersistedSession>(
            predicate: #Predicate { $0.id == id }
        )
        for item in try context.fetch(descriptor) {
            context.delete(item)
        }
        try context.save()
    }

    public func loadSettings() async throws -> AppSettings {
        let context = ModelContext(container)
        let descriptor = FetchDescriptor<PersistedSettings>()
        if let stored = try context.fetch(descriptor).first {
            return try JSONDecoder().decode(AppSettings.self, from: stored.payload)
        }
        return .default
    }

    public func saveSettings(_ settings: AppSettings) async throws {
        let context = ModelContext(container)
        let descriptor = FetchDescriptor<PersistedSettings>()
        if let stored = try context.fetch(descriptor).first {
            stored.payload = try JSONEncoder().encode(settings)
        } else {
            context.insert(try PersistedSettings(settings: settings))
        }
        try context.save()
    }
}

public final class InMemorySessionStore: SessionPersisting, @unchecked Sendable {
    private var sessions: [UUID: CoachingSession] = [:]
    private var settings: AppSettings = .default
    private let lock = NSLock()

    public init() {}

    public func loadSessions() async throws -> [CoachingSession] {
        lock.lock()
        defer { lock.unlock() }
        return sessions.values.sorted { $0.startedAt > $1.startedAt }
    }

    public func save(_ session: CoachingSession) async throws {
        lock.lock()
        sessions[session.id] = session
        lock.unlock()
    }

    public func delete(id: UUID) async throws {
        lock.lock()
        sessions[id] = nil
        lock.unlock()
    }

    public func loadSettings() async throws -> AppSettings {
        lock.lock()
        defer { lock.unlock() }
        return settings
    }

    public func saveSettings(_ settings: AppSettings) async throws {
        lock.lock()
        self.settings = settings
        lock.unlock()
    }
}
