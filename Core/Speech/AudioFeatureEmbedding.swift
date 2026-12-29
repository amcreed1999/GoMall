import AVFoundation
import ConversationCoachCore
import CoreML
import CreateMLComponents
import Foundation

enum AudioFeatureEmbeddingError: Error, Sendable {
    case emptyAudio
    case conversionFailed
    case extractionFailed
}

/// Extracts a mean `AudioFeaturePrint` embedding from in-memory PCM.
enum AudioFeatureEmbedding {
    static func embedding(from buffers: [AVAudioPCMBuffer]) async throws -> VoiceEmbedding {
        try await embedding(from: UncheckedPCMBuffers(buffers: buffers))
    }

    static func embedding(from boxed: UncheckedPCMBuffers) async throws -> VoiceEmbedding {
        let converted = try boxed.buffers.compactMap { try convertToFeatureFormat($0) }
        guard !converted.isEmpty else {
            throw AudioFeatureEmbeddingError.emptyAudio
        }

        let sequence = PCMBufferSequence(buffers: converted)
        let extractor = AudioFeaturePrint(windowDuration: 0.5, overlapFactor: 0.5)
        let features = try extractor.applied(to: sequence)

        var windows: [VoiceEmbedding] = []
        for try await item in features {
            let values = item.feature.scalars
            guard !values.isEmpty else { continue }
            windows.append(VoiceEmbedding(values: values))
        }

        guard let mean = VoiceEmbedding.mean(windows) else {
            throw AudioFeatureEmbeddingError.extractionFailed
        }
        return mean
    }

    static func concatenate(_ buffers: [AVAudioPCMBuffer]) -> AVAudioPCMBuffer? {
        guard let first = buffers.first else { return nil }
        let format = first.format
        let totalFrames = buffers.reduce(AVAudioFrameCount(0)) { $0 + $1.frameLength }
        guard totalFrames > 0,
              let output = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: totalFrames)
        else {
            return nil
        }

        output.frameLength = totalFrames
        var written: AVAudioFrameCount = 0
        for buffer in buffers {
            guard buffer.format == format else { return nil }
            copyFrames(from: buffer, sourceOffset: 0, frameCount: buffer.frameLength, to: output, destinationOffset: written)
            written += buffer.frameLength
        }
        return output
    }

    private static func convertToFeatureFormat(_ buffer: AVAudioPCMBuffer) throws -> AVAudioPCMBuffer {
        guard let target = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: 16_000,
            channels: 1,
            interleaved: false
        ) else {
            throw AudioFeatureEmbeddingError.conversionFailed
        }

        if buffer.format == target {
            return buffer
        }

        guard let converter = AVAudioConverter(from: buffer.format, to: target) else {
            throw AudioFeatureEmbeddingError.conversionFailed
        }

        let ratio = target.sampleRate / max(buffer.format.sampleRate, 1)
        let capacity = AVAudioFrameCount((Double(buffer.frameLength) * ratio).rounded(.up)) + 32
        guard let output = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: max(capacity, 1)) else {
            throw AudioFeatureEmbeddingError.conversionFailed
        }

        var consumed = false
        var error: NSError?
        let status = converter.convert(to: output, error: &error) { _, outStatus in
            if consumed {
                outStatus.pointee = .noDataNow
                return nil
            }
            consumed = true
            outStatus.pointee = .haveData
            return buffer
        }
        guard error == nil, status != .error, output.frameLength > 0 else {
            throw AudioFeatureEmbeddingError.conversionFailed
        }
        return output
    }

    private static func copyFrames(
        from source: AVAudioPCMBuffer,
        sourceOffset: AVAudioFrameCount,
        frameCount: AVAudioFrameCount,
        to destination: AVAudioPCMBuffer,
        destinationOffset: AVAudioFrameCount
    ) {
        let sourceBuffers = UnsafeMutableAudioBufferListPointer(source.mutableAudioBufferList)
        let destinationBuffers = UnsafeMutableAudioBufferListPointer(destination.mutableAudioBufferList)
        guard sourceBuffers.count == destinationBuffers.count else { return }

        let bytesPerFrame = Int(source.format.streamDescription.pointee.mBytesPerFrame)
        guard bytesPerFrame > 0 else { return }

        for index in 0..<sourceBuffers.count {
            guard let src = sourceBuffers[index].mData, let dst = destinationBuffers[index].mData else { continue }
            let srcStart = src.advanced(by: Int(sourceOffset) * bytesPerFrame)
            let dstStart = dst.advanced(by: Int(destinationOffset) * bytesPerFrame)
            memcpy(dstStart, srcStart, Int(frameCount) * bytesPerFrame)
        }
    }
}

struct UncheckedPCMBuffers: @unchecked Sendable {
    let buffers: [AVAudioPCMBuffer]
}

private struct PCMBufferSequence: TemporalSequence {
    typealias Feature = AVAudioPCMBuffer

    let buffers: [AVAudioPCMBuffer]

    var count: Int? { buffers.count }

    func makeAsyncIterator() -> Iterator {
        Iterator(buffers: buffers)
    }

    struct Iterator: AsyncIteratorProtocol {
        let buffers: [AVAudioPCMBuffer]
        var index = 0
        var sampleOffset = 0

        mutating func next() async -> TemporalFeature<AVAudioPCMBuffer>? {
            guard index < buffers.count else { return nil }
            let buffer = buffers[index]
            let start = sampleOffset
            sampleOffset += Int(buffer.frameLength)
            index += 1
            let identifier = TemporalSegmentIdentifier(
                source: "gomall-voice",
                range: start..<sampleOffset,
                timescale: Swift.max(Int(buffer.format.sampleRate.rounded()), 1)
            )
            return TemporalFeature(id: identifier, feature: buffer)
        }
    }
}
