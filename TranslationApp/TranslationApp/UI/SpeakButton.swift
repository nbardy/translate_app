//
//  SpeakButton.swift
//  TranslationApp
//
//  Main "SPEAK" button with pulse animation.
//
//  ## Design
//
//  The button serves as the primary call-to-action, featuring:
//  - Large 160pt circular button with accent color
//  - Continuous multi-property pulse animation when idle
//  - Recording state with red color and waveform icon
//  - Spring animations for state transitions
//  - Haptic feedback on tap
//
//  ## Animation Details (per MASTER_DESIGN.md)
//
//  Resting state (all continuous, 2s cycle, ease-in-out):
//  - Scale: 1.0 → 1.08
//  - Glow opacity: 0.5 → 0.8
//  - Glow blur: 8pt → 16pt
//  - Button opacity: 1.0 → 0.9 (subtle breathing)
//
//  Recording state:
//  - Button scales to 1.05
//  - Color changes to red
//  - Shows animated waveform icon + "LISTENING..."
//  - Pulse animation stops during recording
//
//  ## Haptic Feedback
//
//  - Medium impact on tap (UIImpactFeedbackGenerator)
//
//  ## References
//
//  - MASTER_DESIGN.md:329-341 (animation spec)
//  - MASTER_DESIGN.md:696-698 (spring parameters)
//  - TranslationViewModel.swift: Recording state management
//

import SwiftUI

// MARK: - SpeakButton

/// Main SPEAK button with pulse animation in resting state.
///
/// Features:
/// - Large 160pt circular button
/// - Pulse glow animation when idle
/// - Recording state (red, waveform icon)
/// - Spring-based state transitions
///
/// ## Usage
///
/// ```swift
/// SpeakButton(
///     isRecording: viewModel.isRecording,
///     onTap: { viewModel.toggleRecording() }
/// )
/// ```
struct SpeakButton: View {
    /// Whether the app is currently recording audio.
    let isRecording: Bool

    /// Callback when the button is tapped.
    let onTap: () -> Void

    /// Animation state for pulse scale effect (1.0 → 1.08).
    @State private var pulseScale: CGFloat = 1.0

    /// Animation state for glow opacity (0.5 → 0.8).
    @State private var glowOpacity: Double = 0.5

    /// Animation state for glow blur radius (8pt → 16pt).
    @State private var glowBlurRadius: CGFloat = 8

    /// Animation state for button opacity (1.0 → 0.9 subtle breathing).
    @State private var buttonOpacity: Double = 1.0

    /// Tracks tap for haptic feedback.
    @State private var tapTrigger: Bool = false

    var body: some View {
        Button(action: {
            // Trigger haptic feedback via centralized manager
            tapTrigger.toggle()
            HapticManager.shared.buttonTap()
            onTap()
        }) {
            ZStack {
                // Outer glow ring (pulse animation when not recording)
                if !isRecording {
                    Circle()
                        .stroke(Color.accentColor.opacity(glowOpacity), lineWidth: 3)
                        .frame(width: 180, height: 180)
                        .scaleEffect(pulseScale)
                        .blur(radius: glowBlurRadius)
                }

                // Main button circle
                Circle()
                    .fill(
                        isRecording
                            ? Color.red
                            : Color.accentColor
                    )
                    .frame(width: 160, height: 160)
                    .shadow(
                        color: (isRecording ? Color.red : Color.accentColor).opacity(0.4),
                        radius: 20,
                        x: 0,
                        y: 10
                    )
                    .opacity(isRecording ? 1.0 : buttonOpacity)

                // Button content
                VStack(spacing: 8) {
                    if isRecording {
                        // Recording indicator
                        recordingIndicatorView

                        Text("LISTENING...")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(.white)
                    } else {
                        // SPEAK text
                        Text("SPEAK")
                            .font(.system(size: 32, weight: .bold))
                            .foregroundColor(.white)
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .scaleEffect(isRecording ? 1.05 : 1.0)
        .animation(.spring(response: 0.4, dampingFraction: 0.7), value: isRecording)
        .accessibilityLabel(isRecording ? "Stop recording" : "Start speaking")
        .accessibilityHint(isRecording ? "Double tap to finish recording" : "Double tap to begin voice input for translation")
        .onAppear {
            startPulseAnimation()
        }
        .onChange(of: isRecording) { newValue in
            // Stop pulse animation when recording, restart when idle
            if newValue {
                stopPulseAnimation()
            } else {
                startPulseAnimation()
            }
        }
    }

    /// Start the continuous pulse animation for the resting state.
    ///
    /// Animation runs forever with autoreversal:
    /// - Scale oscillates between 1.0 and 1.08
    /// - Glow opacity oscillates between 0.5 and 0.8
    /// - Glow blur oscillates between 8pt and 16pt
    /// - Button opacity oscillates between 1.0 and 0.9 (subtle breathing)
    private func startPulseAnimation() {
        withAnimation(
            Animation.easeInOut(duration: 2.0)
                .repeatForever(autoreverses: true)
        ) {
            pulseScale = 1.08
            glowOpacity = 0.8
            glowBlurRadius = 16
            buttonOpacity = 0.9
        }
    }

    /// Stop the pulse animation and reset to default state.
    private func stopPulseAnimation() {
        withAnimation(.easeOut(duration: 0.3)) {
            pulseScale = 1.0
            glowOpacity = 0.5
            glowBlurRadius = 8
            buttonOpacity = 1.0
        }
    }

    /// Recording indicator view with waveform icon.
    /// Uses @available check for iOS 17+ symbolEffect API.
    @ViewBuilder
    private var recordingIndicatorView: some View {
        if #available(iOS 17.0, *) {
            Image(systemName: "waveform")
                .font(.system(size: 36, weight: .medium))
                .foregroundColor(.white)
                .symbolEffect(.variableColor.iterative.dimInactiveLayers, isActive: isRecording)
        } else {
            // iOS 16 fallback - static waveform icon
            Image(systemName: "waveform")
                .font(.system(size: 36, weight: .medium))
                .foregroundColor(.white)
        }
    }
}

#Preview {
    VStack(spacing: 40) {
        SpeakButton(isRecording: false, onTap: {})
        SpeakButton(isRecording: true, onTap: {})
    }
    .padding()
}
