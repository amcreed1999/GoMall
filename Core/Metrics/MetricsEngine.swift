import Foundation

/// Deterministic speaking-pace and turn metrics.
///
/// Rolling WPM uses a wall-clock window of ``CoachingThresholds/paceWindowSeconds``
/// and divides words by speaking seconds only, so silence does not dilute pace.
/// Transcript revisions replace the previous word count for the same segment ID.
/// When any segment is attributed, pace and turns follow the user's speech only.
public struct MetricsEngine: Sendable, Equatable {
    public var thresholds: CoachingThresholds
    public var userSpeechOnly = false

    private var segments: [UUID: TrackedSegment]
    private var currentTime: TimeInterval
    private var turnStart: TimeInterval?
    private var lastSpeechEnd: TimeInterval?
    private var completedLongestTurn: TimeInterval
    private var peakWPM: Double

    public init(thresholds: CoachingThresholds = .default) {
        self.thresholds = thresholds
        self.segments = [:]
        self.currentTime = 0
        self.turnStart = nil
        self.lastSpeechEnd = nil
        self.completedLongestTurn = 0
        self.peakWPM = 0
    }

    public mutating func reset(thresholds: CoachingThresholds? = nil) {
        if let thresholds {
            self.thresholds = thresholds
        }
        segments = [:]
        currentTime = 0
        turnStart = nil
        lastSpeechEnd = nil
        completedLongestTurn = 0
        peakWPM = 0
    }

    /// Apply a provisional or final transcript update.
    public mutating func ingest(_ update: TranscriptUpdate) {
        currentTime = max(currentTime, update.endTime)
        segments[update.segmentID] = TrackedSegment(update: update)
        rebuildTurns()
        recordPeakIfNeeded()
    }

    /// Advance session time so silence can close a speaking turn.
    public mutating func advance(to time: TimeInterval) {
        currentTime = max(currentTime, time)
        closeTurnIfSilenceElapsed()
        recordPeakIfNeeded()
    }

    public func snapshot() -> SessionMetrics {
        let intervals = mergedSpeakingIntervals()
        let speakingSeconds = intervals.reduce(0) { $0 + ($1.end - $1.start) }
        let words = scoredSegments.reduce(0) { $0 + $1.wordCount }
        let average = speakingSeconds > 0 ? (Double(words) / speakingSeconds) * 60 : 0
        let currentTurn = currentTurnDuration()
        let longest = max(completedLongestTurn, currentTurn)
        let conversationWide = !scoresUserSpeechOnly

        return SessionMetrics(
            currentWPM: rollingWPM(at: currentTime),
            averageWPM: average,
            peakWPM: peakWPM,
            currentTurnDuration: currentTurn,
            longestTurnSeconds: longest,
            totalSpeakingSeconds: speakingSeconds,
            totalWords: words,
            elapsedSeconds: currentTime,
            isConversationWide: conversationWide,
            isSpeaking: isCurrentlySpeaking()
        )
    }

    public var trackedWordCount: Int {
        scoredSegments.reduce(0) { $0 + $1.wordCount }
    }

    private var scoresUserSpeechOnly: Bool {
        userSpeechOnly || segments.values.contains { $0.speaker.isAttributed }
    }

    private var scoredSegments: [TrackedSegment] {
        if scoresUserSpeechOnly {
            return segments.values.filter { $0.speaker == .user }
        }
        return Array(segments.values)
    }

    // MARK: - Rolling pace

    func rollingWPM(at time: TimeInterval) -> Double? {
        let window = thresholds.paceWindowSeconds
        guard window > 0 else { return nil }

        let windowStart = max(0, time - window)
        let speakingSeconds = speakingSeconds(from: windowStart, to: time)
        guard speakingSeconds >= thresholds.minimumSpeechSecondsForPace else {
            return nil
        }

        let words = wordsSpoken(from: windowStart, to: time)
        guard speakingSeconds > 0 else { return nil }
        return (words / speakingSeconds) * 60
    }

    private func wordsSpoken(from windowStart: TimeInterval, to windowEnd: TimeInterval) -> Double {
        scoredSegments.reduce(0) { partial, segment in
            let overlap = overlapDuration(
                start: segment.startTime,
                end: segment.endTime,
                windowStart: windowStart,
                windowEnd: windowEnd
            )
            guard overlap > 0 else { return partial }
            if segment.duration > 0 {
                return partial + (Double(segment.wordCount) * (overlap / segment.duration))
            }
            if segment.endTime >= windowStart && segment.endTime <= windowEnd {
                return partial + Double(segment.wordCount)
            }
            return partial
        }
    }

    private func speakingSeconds(from windowStart: TimeInterval, to windowEnd: TimeInterval) -> TimeInterval {
        mergedSpeakingIntervals().reduce(0) { partial, interval in
            partial + overlapDuration(
                start: interval.start,
                end: interval.end,
                windowStart: windowStart,
                windowEnd: windowEnd
            )
        }
    }

    // MARK: - Turns

    private mutating func rebuildTurns() {
        let intervals = mergedSpeakingIntervals()
        completedLongestTurn = 0
        turnStart = nil
        lastSpeechEnd = nil

        guard !intervals.isEmpty else { return }

        var currentStart = intervals[0].start
        var currentEnd = intervals[0].end

        for interval in intervals.dropFirst() {
            let gap = interval.start - currentEnd
            if gap >= thresholds.silenceResetSeconds || otherSpeakerSpoke(from: currentEnd, to: interval.start) {
                completedLongestTurn = max(completedLongestTurn, currentEnd - currentStart)
                currentStart = interval.start
                currentEnd = interval.end
            } else {
                currentEnd = max(currentEnd, interval.end)
            }
        }

        turnStart = currentStart
        lastSpeechEnd = currentEnd
        closeTurnIfSilenceElapsed()
    }

    private mutating func closeTurnIfSilenceElapsed() {
        guard let start = turnStart, let end = lastSpeechEnd else { return }
        let silence = currentTime - end
        if silence >= thresholds.silenceResetSeconds || otherSpeakerEndedTurn(after: end) {
            completedLongestTurn = max(completedLongestTurn, end - start)
            turnStart = nil
            lastSpeechEnd = nil
        }
    }

    private func otherSpeakerEndedTurn(after userEnd: TimeInterval) -> Bool {
        otherSpeakerSpoke(from: userEnd, to: currentTime)
    }

    private func otherSpeakerSpoke(from start: TimeInterval, to end: TimeInterval) -> Bool {
        guard scoresUserSpeechOnly, end > start else { return false }
        return segments.values.contains { segment in
            segment.speaker == .other
                && segment.endTime > start
                && segment.startTime < end
        }
    }

    private func currentTurnDuration() -> TimeInterval {
        guard let start = turnStart, let end = lastSpeechEnd else { return 0 }
        if otherSpeakerEndedTurn(after: end) {
            return 0
        }
        let silence = currentTime - end
        if silence >= thresholds.silenceResetSeconds {
            return 0
        }
        return max(0, currentTime - start)
    }

    private func isCurrentlySpeaking() -> Bool {
        guard let end = lastSpeechEnd else { return false }
        if otherSpeakerEndedTurn(after: end) {
            return false
        }
        return (currentTime - end) < thresholds.silenceResetSeconds
    }

    private mutating func recordPeakIfNeeded() {
        if let wpm = rollingWPM(at: currentTime) {
            peakWPM = max(peakWPM, wpm)
        }
    }

    // MARK: - Intervals

    private func mergedSpeakingIntervals() -> [SpeakingInterval] {
        let raw = scoredSegments
            .filter { $0.duration > 0 || $0.wordCount > 0 }
            .map { segment -> SpeakingInterval in
                if segment.duration > 0 {
                    return SpeakingInterval(start: segment.startTime, end: segment.endTime)
                }
                return SpeakingInterval(start: segment.startTime, end: segment.startTime)
            }
            .filter { $0.end >= $0.start }
            .sorted { lhs, rhs in
                if lhs.start == rhs.start {
                    return lhs.end < rhs.end
                }
                return lhs.start < rhs.start
            }

        guard var current = raw.first else { return [] }
        var merged: [SpeakingInterval] = []

        for interval in raw.dropFirst() {
            if interval.start <= current.end {
                current.end = max(current.end, interval.end)
            } else {
                merged.append(current)
                current = interval
            }
        }
        merged.append(current)
        return merged
    }

    private func overlapDuration(
        start: TimeInterval,
        end: TimeInterval,
        windowStart: TimeInterval,
        windowEnd: TimeInterval
    ) -> TimeInterval {
        let overlapStart = max(start, windowStart)
        let overlapEnd = min(end, windowEnd)
        return max(0, overlapEnd - overlapStart)
    }
}

private struct TrackedSegment: Sendable, Equatable {
    var startTime: TimeInterval
    var endTime: TimeInterval
    var wordCount: Int
    var speaker: Speaker
    var isFinal: Bool

    var duration: TimeInterval {
        max(0, endTime - startTime)
    }

    init(update: TranscriptUpdate) {
        self.startTime = update.startTime
        self.endTime = update.endTime
        self.wordCount = update.wordCount
        self.speaker = update.speaker
        self.isFinal = update.isFinal
    }
}

private struct SpeakingInterval: Sendable, Equatable {
    var start: TimeInterval
    var end: TimeInterval
}
