import Foundation

/// A timed slice of local transcript text.
public struct TranscriptSegment: Identifiable, Codable, Sendable, Equatable {
    public var id: UUID
    public var text: String
    public var startTime: TimeInterval
    public var endTime: TimeInterval
    public var speaker: Speaker
    public var isFinal: Bool
    public var wordCount: Int

    public init(
        id: UUID = UUID(),
        text: String,
        startTime: TimeInterval,
        endTime: TimeInterval,
        speaker: Speaker = .unknown,
        isFinal: Bool = true,
        wordCount: Int? = nil
    ) {
        self.id = id
        self.text = text
        self.startTime = startTime
        self.endTime = max(endTime, startTime)
        self.speaker = speaker
        self.isFinal = isFinal
        self.wordCount = wordCount ?? WordCounting.count(in: text)
    }

    public var duration: TimeInterval {
        max(0, endTime - startTime)
    }

    public var update: TranscriptUpdate {
        TranscriptUpdate(
            segmentID: id,
            text: text,
            startTime: startTime,
            endTime: endTime,
            isFinal: isFinal,
            speaker: speaker
        )
    }
}
