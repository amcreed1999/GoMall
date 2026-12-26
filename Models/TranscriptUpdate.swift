import Foundation

/// Incremental speech-recognition output, including provisional revisions.
public struct TranscriptUpdate: Sendable, Equatable {
    public var segmentID: UUID
    public var text: String
    public var startTime: TimeInterval
    public var endTime: TimeInterval
    public var isFinal: Bool
    public var speaker: Speaker

    public init(
        segmentID: UUID,
        text: String,
        startTime: TimeInterval,
        endTime: TimeInterval,
        isFinal: Bool,
        speaker: Speaker = .unknown
    ) {
        self.segmentID = segmentID
        self.text = text
        self.startTime = startTime
        self.endTime = max(endTime, startTime)
        self.isFinal = isFinal
        self.speaker = speaker
    }

    public var wordCount: Int {
        WordCounting.count(in: text)
    }

    public var duration: TimeInterval {
        max(0, endTime - startTime)
    }

    public var segment: TranscriptSegment {
        TranscriptSegment(
            id: segmentID,
            text: text,
            startTime: startTime,
            endTime: endTime,
            speaker: speaker,
            isFinal: isFinal,
            wordCount: wordCount
        )
    }
}
