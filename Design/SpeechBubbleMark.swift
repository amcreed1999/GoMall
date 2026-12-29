import Foundation
import SwiftUI

/// Cream speech bubble with the icon's brown ellipsis.
struct SpeechBubbleMark: View {
    var listening: Bool = false
    var paused: Bool = false
    var size: CGFloat = 72

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 24.0, paused: shouldPauseTimeline)) { context in
            let phase = pulsePhase(at: context.date)
            bubble(phase: phase)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private var shouldPauseTimeline: Bool {
        reduceMotion || !listening || paused
    }

    private func pulsePhase(at date: Date) -> Double {
        guard listening, !paused, !reduceMotion else { return 0 }
        let cycle = date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.6)
        return cycle / 1.6
    }

    private func bubble(phase: Double) -> some View {
        let breath = listening && !paused && !reduceMotion ? (0.5 + 0.5 * sin(phase * .pi * 2)) : 0
        return ZStack {
            SpeechBubbleShape()
                .fill(GoMallTheme.surface)
                .overlay {
                    SpeechBubbleShape()
                        .stroke(GoMallTheme.hairline, lineWidth: 1)
                }
                .shadow(
                    color: GoMallTheme.ink.opacity(0.08 + breath * 0.06),
                    radius: 8 + breath * 4,
                    y: 3
                )

            ellipsis(phase: phase)
                .padding(.bottom, size * 0.06)
        }
        .opacity(paused ? 0.72 : 1)
        .scaleEffect(reduceMotion ? 1 : (1 + breath * 0.025))
    }

    private func ellipsis(phase: Double) -> some View {
        HStack(spacing: size * 0.07) {
            markDot(index: 0, phase: phase)
            Capsule()
                .fill(GoMallTheme.ink)
                .frame(width: size * 0.12, height: size * 0.055)
                .opacity(dashOpacity(index: 0, phase: phase))
            markDot(index: 1, phase: phase)
            Capsule()
                .fill(GoMallTheme.ink)
                .frame(width: size * 0.12, height: size * 0.055)
                .opacity(dashOpacity(index: 1, phase: phase))
            markDot(index: 2, phase: phase)
        }
    }

    private func markDot(index: Int, phase: Double) -> some View {
        Circle()
            .fill(GoMallTheme.ink)
            .frame(width: size * 0.11, height: size * 0.11)
            .opacity(dotOpacity(index: index, phase: phase))
            .scaleEffect(reduceMotion ? 1 : (0.92 + 0.08 * dotWave(index: index, phase: phase)))
    }

    private func dotWave(index: Int, phase: Double) -> Double {
        guard listening, !paused, !reduceMotion else { return 1 }
        let shifted = phase - Double(index) * 0.18
        return 0.5 + 0.5 * sin(shifted * .pi * 2)
    }

    private func dotOpacity(index: Int, phase: Double) -> Double {
        0.55 + 0.45 * dotWave(index: index, phase: phase)
    }

    private func dashOpacity(index: Int, phase: Double) -> Double {
        guard listening, !paused, !reduceMotion else { return 1 }
        let shifted = phase - (Double(index) + 0.5) * 0.18
        return 0.55 + 0.45 * (0.5 + 0.5 * sin(shifted * .pi * 2))
    }
}

/// Organic bubble with a small trailing tail, matching the app icon.
struct SpeechBubbleShape: Shape {
    func path(in rect: CGRect) -> Path {
        let inset = rect.insetBy(dx: rect.width * 0.04, dy: rect.height * 0.06)
        var path = Path()
        let bubble = CGRect(
            x: inset.minX,
            y: inset.minY,
            width: inset.width * 0.92,
            height: inset.height * 0.82
        )
        path.addRoundedRect(
            in: bubble,
            cornerSize: CGSize(width: bubble.width * 0.46, height: bubble.height * 0.48)
        )

        let tail = Path { tailPath in
            let start = CGPoint(x: bubble.maxX - bubble.width * 0.28, y: bubble.maxY - bubble.height * 0.08)
            tailPath.move(to: start)
            tailPath.addQuadCurve(
                to: CGPoint(x: bubble.maxX + rect.width * 0.02, y: inset.maxY),
                control: CGPoint(x: bubble.maxX - bubble.width * 0.02, y: bubble.maxY + rect.height * 0.02)
            )
            tailPath.addQuadCurve(
                to: CGPoint(x: bubble.maxX - bubble.width * 0.18, y: bubble.maxY - bubble.height * 0.02),
                control: CGPoint(x: bubble.maxX - bubble.width * 0.08, y: inset.maxY - rect.height * 0.02)
            )
            tailPath.closeSubpath()
        }
        path.addPath(tail)
        return path
    }
}
