import Foundation
import Testing
@testable import ConversationCoachCore

@Suite("CoachingEvent WatchConnectivity payload")
struct CoachingEventPayloadTests {
    @Test("Round-trips Sendable fields through a WatchConnectivity dictionary")
    func roundTripPayload() {
        let original = CoachingEvent(
            id: UUID(uuidString: "12345678-1234-1234-1234-123456789abc")!,
            type: .paceViolation,
            timestamp: 42.5,
            message: "Slow down"
        )

        let parsed = CoachingEvent.fromWatchConnectivityPayload(original.watchConnectivityPayload)

        #expect(parsed == original)
    }

    @Test("Returns nil when required keys are missing or malformed")
    func rejectsMalformedPayload() {
        #expect(CoachingEvent.fromWatchConnectivityPayload([:]) == nil)
        #expect(
            CoachingEvent.fromWatchConnectivityPayload([
                "id": "not-a-uuid",
                "type": CoachingEventType.paceViolation.rawValue,
                "timestamp": 1.0,
            ]) == nil
        )
        #expect(
            CoachingEvent.fromWatchConnectivityPayload([
                "id": UUID().uuidString,
                "type": "unknownType",
                "timestamp": 1.0,
            ]) == nil
        )
        #expect(
            CoachingEvent.fromWatchConnectivityPayload([
                "id": UUID().uuidString,
                "type": CoachingEventType.durationViolation.rawValue,
            ]) == nil
        )
    }

    @Test("Falls back to the type default message when payload omits message")
    func defaultMessageWhenOmitted() {
        let id = UUID()
        let parsed = CoachingEvent.fromWatchConnectivityPayload([
            "id": id.uuidString,
            "type": CoachingEventType.durationViolation.rawValue,
            "timestamp": 12.0,
        ])

        #expect(parsed?.id == id)
        #expect(parsed?.type == .durationViolation)
        #expect(parsed?.timestamp == 12.0)
        #expect(parsed?.message == CoachingEventType.durationViolation.defaultMessage)
    }
}
