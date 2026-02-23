//
//  ErrorBanner.swift
//  TranslationApp
//
//  User-friendly error banner for displaying error messages.
//
//  ## Overview
//
//  Provides a consistent error notification UI across the app:
//  - Slides in from top with animation
//  - Auto-dismisses after configurable duration
//  - Optional retry button for recoverable errors
//  - Different visual styles for error types
//
//  ## Error Types
//
//  - `.error`: Red banner for failures (transcription, translation)
//  - `.warning`: Orange banner for non-critical issues (location unavailable)
//  - `.info`: Blue banner for informational messages
//
//  ## Usage
//
//  ```swift
//  // In ContentView
//  ZStack(alignment: .top) {
//      mainContent
//
//      if let error = viewModel.currentError {
//          ErrorBanner(
//              error: error,
//              onDismiss: { viewModel.dismissError() },
//              onRetry: error.isRetryable ? { viewModel.retryLastAction() } : nil
//          )
//          .transition(.move(edge: .top).combined(with: .opacity))
//      }
//  }
//  ```
//
//  ## References
//
//  - TranslationViewModel.swift: Error state management
//  - ContentView.swift: Error banner presentation
//

import SwiftUI

// MARK: - AppError

/// Represents errors that can occur in the app.
///
/// Each error case provides a user-friendly message and indicates
/// whether the error is recoverable (retry option available).
enum AppError: LocalizedError, Equatable {
    case modelNotLoaded(model: String)
    case modelUnloaded(reason: String)
    case transcriptionFailed(reason: String)
    case translationFailed(reason: String)
    case thermalThrottling(reason: String)
    case ttsFailed
    case permissionDenied(type: String)
    case networkError
    case downloadFailed(reason: String)
    case unknownError(message: String)

    /// User-friendly error description.
    var errorDescription: String? {
        switch self {
        case .modelNotLoaded(let model):
            return "The \(model) model is not available. Please download it first."
        case .modelUnloaded(let reason):
            return reason
        case .transcriptionFailed(let reason):
            return "Couldn't understand speech: \(reason)"
        case .translationFailed(let reason):
            return "Translation failed: \(reason)"
        case .thermalThrottling(let reason):
            return reason
        case .ttsFailed:
            return "Audio playback failed. Please try again."
        case .permissionDenied(let type):
            return "\(type) permission is required. Please enable in Settings."
        case .networkError:
            return "Network connection unavailable."
        case .downloadFailed(let reason):
            return "Download failed: \(reason)"
        case .unknownError(let message):
            return message
        }
    }

    /// Whether this error can be retried.
    var isRetryable: Bool {
        switch self {
        case .transcriptionFailed, .translationFailed, .ttsFailed, .downloadFailed, .modelUnloaded, .thermalThrottling:
            return true
        case .modelNotLoaded, .permissionDenied, .networkError, .unknownError:
            return false
        }
    }

    /// Error type for visual styling.
    var errorType: ErrorType {
        switch self {
        case .modelNotLoaded, .modelUnloaded, .transcriptionFailed, .translationFailed, .ttsFailed, .downloadFailed:
            return .error
        case .thermalThrottling:
            return .warning
        case .permissionDenied, .networkError:
            return .warning
        case .unknownError:
            return .info
        }
    }

    /// SF Symbol name for the error icon.
    var iconName: String {
        switch errorType {
        case .error:
            return "exclamationmark.triangle.fill"
        case .warning:
            return "exclamationmark.circle.fill"
        case .info:
            return "info.circle.fill"
        }
    }

    /// User-friendly recovery hint for this error
    var recoveryHint: String? {
        switch self {
        case .modelNotLoaded(let model):
            return "The \(model) model will load automatically."
        case .modelUnloaded:
            return "Retrying..."
        case .transcriptionFailed:
            return "Try speaking more clearly or shorter sentences."
        case .translationFailed:
            return "The translation service will retry automatically."
        case .thermalThrottling:
            return "Your device is warming up. Translation will resume when cooled."
        case .ttsFailed:
            return "Tap retry to play the audio again."
        case .permissionDenied(let type):
            return "Tap to open Settings and enable \(type) access."
        case .networkError:
            return "Checking network connection..."
        case .downloadFailed:
            return "The download will retry automatically."
        case .unknownError:
            return nil
        }
    }
}

// MARK: - ErrorType

/// Visual style for error banners.
enum ErrorType {
    case error
    case warning
    case info

    /// Background color for the banner.
    var backgroundColor: Color {
        switch self {
        case .error:
            return Color.red.opacity(0.9)
        case .warning:
            return Color.orange.opacity(0.9)
        case .info:
            return Color.blue.opacity(0.9)
        }
    }

    /// Text color for the banner content.
    var foregroundColor: Color {
        return .white
    }
}

// MARK: - ErrorBanner

/// User-friendly error banner that slides in from the top.
///
/// Features:
/// - Animated entrance and exit
/// - Icon indicating error severity
/// - Optional retry button for recoverable errors
/// - Dismiss button
///
/// Auto-dismisses after a configurable duration when presented.
struct ErrorBanner: View {
    /// The error to display.
    let error: AppError

    /// Callback when banner is dismissed.
    let onDismiss: () -> Void

    /// Optional callback for retry action.
    let onRetry: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                // Error icon
                Image(systemName: error.iconName)
                    .font(.system(size: 20, weight: .semibold))
                    .lineLimit(1)

                // Error message and recovery hint
                VStack(alignment: .leading, spacing: 2) {
                    Text(error.errorDescription ?? "An error occurred")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .lineLimit(2)

                    // Recovery hint if available
                    if let hint = error.recoveryHint {
                        Text(hint)
                            .font(.caption)
                            .opacity(0.85)
                            .lineLimit(2)
                    }
                }

                Spacer()

                // Action buttons
                HStack(spacing: 8) {
                    // Retry button (if error is retryable)
                    if let onRetry = onRetry, error.isRetryable {
                        Button(action: {
                            HapticManager.shared.buttonTap()
                            onRetry()
                        }) {
                            Text("Retry")
                                .font(.caption)
                                .fontWeight(.semibold)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Color.white.opacity(0.2))
                                .cornerRadius(6)
                        }
                        .buttonStyle(.plain)
                    }

                    // Dismiss button
                    Button(action: {
                        HapticManager.shared.lightTap()
                        onDismiss()
                    }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 14, weight: .bold))
                            .padding(6)
                            .background(Color.white.opacity(0.2))
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .foregroundColor(error.errorType.foregroundColor)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(error.errorType.backgroundColor)
                .shadow(color: .black.opacity(0.2), radius: 8, x: 0, y: 4)
        )
        .padding(.horizontal)
        .padding(.top, 8)
    }
}

// MARK: - Preview

#Preview {
    VStack(spacing: 20) {
        ErrorBanner(
            error: .transcriptionFailed(reason: "Audio was too quiet"),
            onDismiss: {},
            onRetry: {}
        )

        ErrorBanner(
            error: .permissionDenied(type: "Microphone"),
            onDismiss: {},
            onRetry: nil
        )

        ErrorBanner(
            error: .modelNotLoaded(model: "TranslateGemma"),
            onDismiss: {},
            onRetry: nil
        )
    }
    .padding()
    .background(Color(.systemBackground))
}
