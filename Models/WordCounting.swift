import Foundation

/// Deterministic word counting used by metrics and transcript export.
public enum WordCounting: Sendable {
    public static func count(in text: String) -> Int {
        words(in: text).count
    }

    public static func words(in text: String) -> [String] {
        text.split { character in
            character.isWhitespace || character.isNewline
        }
        .map(String.init)
        .filter { !$0.isEmpty }
    }
}
