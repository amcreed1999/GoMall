import ConversationCoachCore
import Foundation

public protocol SessionPersisting: AnyObject, Sendable {
    func loadSessions() async throws -> [CoachingSession]
    func save(_ session: CoachingSession) async throws
    func delete(id: UUID) async throws
    func loadSettings() async throws -> AppSettings
    func saveSettings(_ settings: AppSettings) async throws
}
