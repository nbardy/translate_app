//
//  ModelDownloadView.swift
//  TranslationApp
//
//  UI components for model download progress and first-launch flow.
//

import SwiftUI

// MARK: - ModelDownloadView

/// Shows download progress for the translation model.
///
/// Displays:
/// - Progress bar with percentage
/// - Download state (downloading, completed, failed)
/// - Retry button on failure
struct ModelDownloadView: View {
    @ObservedObject var resourceManager: ModelResourceManager

    var body: some View {
        VStack(spacing: 20) {
            // Status icon
            statusIcon

            // Title
            Text(titleText)
                .font(.headline)

            // Progress or status
            if resourceManager.downloadState.isDownloading {
                downloadingContent
            } else if case .failed(let message) = resourceManager.downloadState {
                failedContent(message: message)
            } else if resourceManager.translationModelAvailable {
                completedContent
            } else {
                waitingContent
            }
        }
        .padding()
        .frame(maxWidth: .infinity)
        .background(Color(.secondarySystemBackground))
        .cornerRadius(16)
        .padding()
    }

    // MARK: - Subviews

    @ViewBuilder
    private var statusIcon: some View {
        Group {
            switch resourceManager.downloadState {
            case .downloading:
                ProgressView()
                    .scaleEffect(1.5)
            case .completed:
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 48))
                    .foregroundColor(.green)
            case .failed:
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 48))
                    .foregroundColor(.red)
            default:
                Image(systemName: "arrow.down.circle")
                    .font(.system(size: 48))
                    .foregroundColor(.accentColor)
            }
        }
    }

    private var titleText: String {
        switch resourceManager.downloadState {
        case .downloading:
            return "Downloading Translation Model"
        case .completed:
            return "Translation Ready"
        case .failed:
            return "Download Failed"
        case .checking:
            return "Checking Model..."
        default:
            return "Translation Model Required"
        }
    }

    @ViewBuilder
    private var downloadingContent: some View {
        VStack(spacing: 12) {
            ProgressView(value: resourceManager.downloadProgress)
                .progressViewStyle(.linear)
                .tint(.accentColor)

            HStack {
                Text("\(Int(resourceManager.downloadProgress * 100))%")
                    .font(.caption)
                    .foregroundColor(.secondary)

                Spacer()

                Text("of \(resourceManager.translationModelSizeString)")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Button("Cancel") {
                resourceManager.cancelDownload()
            }
            .buttonStyle(.bordered)
            .tint(.red)
        }
    }

    @ViewBuilder
    private func failedContent(message: String) -> some View {
        VStack(spacing: 12) {
            Text(message)
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)

            Button("Retry Download") {
                Task {
                    try? await resourceManager.downloadTranslationModel()
                }
            }
            .buttonStyle(.borderedProminent)
        }
    }

    @ViewBuilder
    private var completedContent: some View {
        Text("The translation model is ready to use.")
            .font(.subheadline)
            .foregroundColor(.secondary)
            .multilineTextAlignment(.center)
    }

    @ViewBuilder
    private var waitingContent: some View {
        VStack(spacing: 12) {
            Text("Download the translation model to enable offline translation.")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)

            HStack(spacing: 4) {
                Image(systemName: "wifi")
                Text("WiFi recommended")
            }
            .font(.caption)
            .foregroundColor(.secondary)

            Button("Download (\(resourceManager.translationModelSizeString))") {
                Task {
                    try? await resourceManager.downloadTranslationModel()
                }
            }
            .buttonStyle(.borderedProminent)
        }
    }
}

// MARK: - FirstLaunchView

/// Full-screen first launch wizard for model download.
///
/// Shows when the app launches without the translation model.
/// Offers options to download now or continue with limited functionality.
struct FirstLaunchView: View {
    @ObservedObject var resourceManager: ModelResourceManager
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: 32) {
            Spacer()

            // App icon/logo area
            VStack(spacing: 16) {
                Image(systemName: "globe")
                    .font(.system(size: 80))
                    .foregroundColor(.accentColor)

                Text("Welcome to Translate")
                    .font(.largeTitle)
                    .fontWeight(.bold)
            }

            // Description
            VStack(spacing: 8) {
                Text("Offline Translation Powered by AI")
                    .font(.headline)

                Text("To enable translation, we need to download the AI model. This is a one-time download of \(resourceManager.translationModelSizeString).")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }

            // Model status
            ModelStatusCard(resourceManager: resourceManager)
                .padding(.horizontal)

            Spacer()

            // Action buttons
            VStack(spacing: 12) {
                if !resourceManager.translationModelAvailable {
                    if resourceManager.downloadState.isDownloading {
                        // Show progress during download
                        VStack(spacing: 8) {
                            ProgressView(value: resourceManager.downloadProgress)
                                .progressViewStyle(.linear)
                                .padding(.horizontal)

                            Text("Downloading... \(Int(resourceManager.downloadProgress * 100))%")
                                .font(.caption)
                                .foregroundColor(.secondary)

                            Button("Cancel") {
                                resourceManager.cancelDownload()
                            }
                            .buttonStyle(.bordered)
                        }
                    } else {
                        // Download button
                        Button(action: {
                            Task {
                                try? await resourceManager.downloadTranslationModel()
                            }
                        }) {
                            HStack {
                                Image(systemName: "arrow.down.circle.fill")
                                Text("Download Now")
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .padding(.horizontal)

                        // Later button
                        Button("Later (Speech-to-Text Only)") {
                            onDismiss()
                        }
                        .buttonStyle(.bordered)
                        .padding(.horizontal)
                    }
                } else {
                    // Continue button (model ready)
                    Button(action: onDismiss) {
                        HStack {
                            Image(systemName: "checkmark.circle.fill")
                            Text("Continue")
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .padding(.horizontal)
                }
            }

            // Note about later download
            if !resourceManager.translationModelAvailable && !resourceManager.downloadState.isDownloading {
                Text("You can always download later from Settings.")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer()
                .frame(height: 32)
        }
        .background(Color(.systemBackground))
    }
}

// MARK: - ModelStatusCard

/// Shows the status of both models (Whisper + Translation).
struct ModelStatusCard: View {
    @ObservedObject var resourceManager: ModelResourceManager

    var body: some View {
        VStack(spacing: 16) {
            // Whisper model (always bundled)
            HStack {
                Image(systemName: "waveform")
                    .foregroundColor(.accentColor)

                VStack(alignment: .leading) {
                    Text("Speech Recognition")
                        .font(.subheadline)
                        .fontWeight(.medium)

                    Text("Whisper (\(resourceManager.whisperModelSizeString))")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Spacer()

                if resourceManager.whisperModelAvailable {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.green)
                } else {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.red)
                }
            }

            Divider()

            // Translation model (may need download)
            HStack {
                Image(systemName: "character.bubble")
                    .foregroundColor(.accentColor)

                VStack(alignment: .leading) {
                    Text("Translation")
                        .font(.subheadline)
                        .fontWeight(.medium)

                    Text("TranslateGemma (\(resourceManager.translationModelSizeString))")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Spacer()

                if resourceManager.translationModelAvailable {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.green)
                } else if resourceManager.downloadState.isDownloading {
                    ProgressView()
                } else {
                    Image(systemName: "arrow.down.circle")
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding()
        .background(Color(.tertiarySystemBackground))
        .cornerRadius(12)
    }
}

// MARK: - Previews

#Preview("Download View - Downloading") {
    let manager = ModelResourceManager()
    return ModelDownloadView(resourceManager: manager)
}

#Preview("First Launch") {
    let manager = ModelResourceManager()
    return FirstLaunchView(resourceManager: manager, onDismiss: {})
}
