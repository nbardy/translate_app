import SwiftUI

/// Main view for the Translation App.
/// Shows the SPEAK button in resting state, or translation results after speech.
///
/// ## First Launch Flow
///
/// On first launch (when translation model isn't available), shows a
/// first-launch wizard that prompts the user to download the model.
/// Once downloaded (or if user chooses "Later"), shows the main translation UI.
///
/// ## Model Resource Management
///
/// Uses ModelResourceManager for:
/// - Checking model availability on launch
/// - Downloading translation model via On-Demand Resources
/// - Tracking download progress
struct ContentView: View {
    @StateObject private var viewModel = TranslationViewModel()

    /// Whether model check has completed.
    @State private var hasCheckedModels = false

    /// Whether to show the text input sheet (fallback for when speech isn't practical).
    @State private var showTextInput = false

    var body: some View {
        ZStack {
            // Background
            Color(.systemBackground)
                .ignoresSafeArea()

            if viewModel.showFirstLaunch {
                // First launch wizard
                FirstLaunchView(
                    resourceManager: viewModel.resourceManager,
                    onDismiss: {
                        withAnimation {
                            viewModel.completeFirstLaunch()
                        }
                    }
                )
            } else if viewModel.isModelLoading {
                // Model loading state
                ModelLoadingView(
                    statusMessage: "Loading translation model...",
                    progress: nil
                )
            } else if let modelError = viewModel.modelLoadError {
                // Model loading error state
                ModelErrorView(
                    errorMessage: modelError,
                    onRetry: { viewModel.retryModelLoading() }
                )
            } else if hasCheckedModels {
                // Main translation UI
                mainContentView
            } else {
                // Loading state while checking models
                ProgressView("Checking models...")
            }
        }
        .task {
            await checkModelsOnLaunch()
        }
    }

    // MARK: - Main Content

    @ViewBuilder
    private var mainContentView: some View {
        ZStack(alignment: .top) {
            // Main content
            VStack {
                // Top bar with history, location, and language selection
                TopBarView(
                    onHistoryTapped: { viewModel.showHistory = true },
                    onLanguageTapped: { viewModel.showLanguageSelection = true },
                    selectedLanguage: viewModel.targetLanguage,
                    locationContext: viewModel.locationContext
                )

                // Model download banner (if translation model not available)
                if !viewModel.resourceManager.translationModelAvailable {
                    ModelDownloadBanner(resourceManager: viewModel.resourceManager)
                        .padding(.horizontal)
                }

                Spacer()

                // Main content area
                if viewModel.isShowingResults {
                    // Translation card slides up
                    TranslationCard(
                        inputText: viewModel.inputText,
                        translatedText: viewModel.translatedText,
                        sourceLanguage: viewModel.sourceLanguage,
                        targetLanguage: viewModel.targetLanguage,
                        onPlayTapped: { viewModel.speakTranslation() },
                        onCopyTapped: { viewModel.copyToClipboard() },
                        onNewInputTapped: { viewModel.startNewInput() },
                        warningStatus: viewModel.warningStatus
                    )
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                } else {
                    // Resting state - SPEAK button
                    SpeakButton(
                        isRecording: viewModel.isRecording,
                        onTap: { viewModel.toggleRecording() }
                    )

                    // Waveform visualization during recording
                    if viewModel.isRecording {
                        VStack(spacing: 12) {
                            Text("LISTENING...")
                                .font(.headline)
                                .foregroundColor(.secondary)

                            WaveformView(audioLevel: viewModel.audioLevel)
                        }
                        .transition(.opacity.combined(with: .scale(scale: 0.8)))
                    } else {
                        // Rotating language text (only show when not recording)
                        RotatingLanguageText(languages: viewModel.displayLanguages)
                            .padding(.top, 20)
                            .transition(.opacity)
                    }

                    // Text input fallback button (subtle, secondary to speech)
                    if !viewModel.isRecording {
                        Button {
                            showTextInput = true
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "keyboard")
                                Text("Type instead")
                            }
                            .font(.caption)
                            .foregroundColor(.secondary)
                        }
                        .padding(.top, 24)
                        .transition(.opacity)
                    }
                }

                Spacer()
            }
            .padding()

            // Error banner overlay (slides in from top)
            if let error = viewModel.currentError {
                ErrorBanner(
                    error: error,
                    onDismiss: { viewModel.dismissError() },
                    onRetry: error.isRetryable ? { viewModel.retryLastAction() } : nil
                )
                .transition(.move(edge: .top).combined(with: .opacity))
                .zIndex(100)  // Ensure banner is above other content
            }
        }
        .animation(.spring(dampingFraction: 0.7), value: viewModel.isShowingResults)
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: viewModel.currentError != nil)
        .sheet(isPresented: $viewModel.showLanguageSelection) {
            LanguageSelectionView(
                selectedLanguage: $viewModel.targetLanguage,
                onDismiss: { viewModel.showLanguageSelection = false }
            )
        }
        .sheet(isPresented: $viewModel.showHistory) {
            HistoryView(
                history: viewModel.translationHistory,
                onSelectItem: { item in
                    viewModel.selectHistoryItem(item)
                },
                onPlayItem: { item in
                    viewModel.speakHistoryItem(item)
                },
                onClearHistory: {
                    viewModel.clearHistory()
                },
                onDismiss: { viewModel.showHistory = false }
            )
        }
        .sheet(isPresented: $showTextInput) {
            TextInputView(isPresented: $showTextInput) { text in
                viewModel.translateText(text)
            }
        }
    }

    // MARK: - Model Checking

    /// Check model availability on app launch.
    /// The ViewModel handles showing first launch if needed.
    private func checkModelsOnLaunch() async {
        // Brief delay to let the ViewModel's model check complete
        try? await Task.sleep(nanoseconds: 600_000_000)  // 0.6s

        await MainActor.run {
            hasCheckedModels = true
        }
    }
}

// MARK: - Model Download Banner

/// Compact banner shown when translation model needs download.
struct ModelDownloadBanner: View {
    @ObservedObject var resourceManager: ModelResourceManager

    var body: some View {
        HStack {
            Image(systemName: "exclamationmark.triangle")
                .foregroundColor(.orange)

            VStack(alignment: .leading, spacing: 2) {
                Text("Translation Model Required")
                    .font(.caption)
                    .fontWeight(.medium)

                if resourceManager.downloadState.isDownloading {
                    Text("Downloading \(Int(resourceManager.downloadProgress * 100))%")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                } else {
                    Text("Speech-to-text only until downloaded")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }

            Spacer()

            if resourceManager.downloadState.isDownloading {
                ProgressView()
            } else {
                Button("Download") {
                    Task {
                        try? await resourceManager.downloadTranslationModel()
                    }
                }
                .font(.caption)
                .buttonStyle(.bordered)
            }
        }
        .padding(12)
        .background(Color.orange.opacity(0.1))
        .cornerRadius(8)
    }
}

#Preview {
    ContentView()
}
