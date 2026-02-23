import SwiftUI

/// Displays an animated waveform visualization based on audio input level.
///
/// Shows 5 bars that animate based on the current audio level (0.0 to 1.0).
/// The center bars are taller, creating a wave pattern.
///
/// Used during speech recording to provide visual feedback that audio is being captured.
struct WaveformView: View {
    /// Audio level from 0.0 (silent) to 1.0 (loud)
    let audioLevel: CGFloat

    /// Number of bars to display
    private let barCount: Int = 5

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<barCount, id: \.self) { index in
                WaveformBar(
                    level: barHeight(for: index),
                    color: .accentColor
                )
            }
        }
        .frame(height: 40)
    }

    /// Calculate bar height based on index and audio level.
    /// Center bars are taller, creating a natural wave pattern.
    private func barHeight(for index: Int) -> CGFloat {
        // Center bars are taller
        let centerOffset = abs(CGFloat(index) - CGFloat(barCount) / 2.0)
        let baseHeight = 0.3 + (1.0 - centerOffset / CGFloat(barCount)) * 0.7
        return min(1.0, baseHeight * audioLevel)
    }
}

/// Individual bar in the waveform.
struct WaveformBar: View {
    let level: CGFloat
    let color: Color

    var body: some View {
        RoundedRectangle(cornerRadius: 2)
            .fill(color)
            .frame(width: 4, height: max(4, level * 40))
            .animation(.easeInOut(duration: 0.1), value: level)
    }
}

#Preview {
    VStack(spacing: 20) {
        Text("Waveform at 0%")
        WaveformView(audioLevel: 0.0)

        Text("Waveform at 50%")
        WaveformView(audioLevel: 0.5)

        Text("Waveform at 100%")
        WaveformView(audioLevel: 1.0)
    }
    .padding()
}
