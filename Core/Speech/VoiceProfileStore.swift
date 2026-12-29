import ConversationCoachCore
import Foundation

/// Persists the enrolled voice embedding on device. Raw enrollment audio is not stored.
final class VoiceProfileStore: @unchecked Sendable {
    static let shared = VoiceProfileStore()

    private let fileURL: URL
    private let lock = NSLock()

    init(fileURL: URL? = nil) {
        if let fileURL {
            self.fileURL = fileURL
        } else {
            let root = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            let directory = root.appendingPathComponent("GoMall", isDirectory: true)
            self.fileURL = directory.appendingPathComponent("voice-profile.json")
        }
    }

    var hasProfile: Bool {
        load() != nil
    }

    func load() -> VoiceEmbedding? {
        lock.withLock {
            guard let data = try? Data(contentsOf: fileURL) else { return nil }
            return try? JSONDecoder().decode(VoiceEmbedding.self, from: data)
        }
    }

    func save(_ embedding: VoiceEmbedding) throws {
        try lock.withLock {
            let directory = fileURL.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let data = try JSONEncoder().encode(embedding)
            try data.write(to: fileURL, options: .atomic)
        }
    }

    func delete() throws {
        try lock.withLock {
            if FileManager.default.fileExists(atPath: fileURL.path) {
                try FileManager.default.removeItem(at: fileURL)
            }
        }
    }
}
