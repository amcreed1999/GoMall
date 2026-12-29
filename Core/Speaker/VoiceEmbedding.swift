import Foundation

/// Mean audio embedding stored for on-device speaker matching.
public struct VoiceEmbedding: Codable, Sendable, Equatable {
    public var values: [Float]

    public init(values: [Float]) {
        self.values = values
    }

    public var isEmpty: Bool {
        values.isEmpty
    }

    /// Cosine similarity in `-1...1`, or `nil` when the vectors cannot be compared.
    public func cosineSimilarity(to other: VoiceEmbedding) -> Float? {
        guard values.count == other.values.count, !values.isEmpty else { return nil }

        var dot: Float = 0
        var leftNorm: Float = 0
        var rightNorm: Float = 0
        for index in values.indices {
            let left = values[index]
            let right = other.values[index]
            dot += left * right
            leftNorm += left * left
            rightNorm += right * right
        }

        let denominator = leftNorm.squareRoot() * rightNorm.squareRoot()
        guard denominator > 0 else { return nil }
        return dot / denominator
    }

    public static func mean(_ embeddings: [VoiceEmbedding]) -> VoiceEmbedding? {
        guard let first = embeddings.first, !first.values.isEmpty else { return nil }
        let dimension = first.values.count
        guard embeddings.allSatisfy({ $0.values.count == dimension }) else { return nil }

        var totals = [Float](repeating: 0, count: dimension)
        for embedding in embeddings {
            for index in 0..<dimension {
                totals[index] += embedding.values[index]
            }
        }

        let count = Float(embeddings.count)
        return VoiceEmbedding(values: totals.map { $0 / count })
    }
}
