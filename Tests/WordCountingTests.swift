import Testing
@testable import ConversationCoachCore

@Suite("WordCounting")
struct WordCountingTests {
    @Test("Counts whitespace-separated words")
    func countsWords() {
        #expect(WordCounting.count(in: "one two  three") == 3)
        #expect(WordCounting.count(in: "  ") == 0)
        #expect(WordCounting.count(in: "hello\nworld") == 2)
    }
}
