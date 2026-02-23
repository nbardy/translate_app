import SwiftUI

/// Shows loading state while TranslateGemma model is being initialized.
///
/// Displays an animated brain icon with status message and a circular
/// progress indicator. The view explains that this is a one-time operation.
struct ModelLoadingView: View {
    let statusMessage: String
    let progress: Double?

    @State private var isAnimating = false

    var body: some View {
        VStack(spacing: 24) {
            // Animated brain icon
            Image(systemName: "brain")
                .font(.system(size: 60))
                .foregroundStyle(.secondary)
                .scaleEffect(isAnimating ? 1.1 : 1.0)
                .animation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true), value: isAnimating)
                .onAppear {
                    isAnimating = true
                }

            // Status text
            Text(statusMessage)
                .font(.headline)
                .foregroundColor(.secondary)

            // Progress indicator
            if let progress = progress {
                ProgressView(value: progress)
                    .progressViewStyle(.linear)
                    .frame(width: 200)

                Text("\(Int(progress * 100))%")
                    .font(.caption)
                    .foregroundColor(.secondary)
            } else {
                ProgressView()
                    .progressViewStyle(.circular)
            }

            // Tip text
            Text("This only happens once")
                .font(.caption2)
                .foregroundColor(.secondary.opacity(0.7))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground))
    }
}

/// Shows error state when model fails to load.
///
/// Displays an error icon, message, and retry button.
struct ModelErrorView: View {
    let errorMessage: String
    let onRetry: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 50))
                .foregroundColor(.orange)

            Text("Failed to Load Model")
                .font(.headline)

            Text(errorMessage)
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            Button("Try Again", action: onRetry)
                .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground))
    }
}

#Preview {
    VStack(spacing: 40) {
        ModelLoadingView(
            statusMessage: "Loading translation model...",
            progress: nil
        )

        Divider()

        ModelLoadingView(
            statusMessage: "Loading translation model...",
            progress: 0.65
        )

        Divider()

        ModelErrorView(
            errorMessage: "The model file is corrupted. Please try again or reinstall the app.",
            onRetry: {}
        )
    }
}
