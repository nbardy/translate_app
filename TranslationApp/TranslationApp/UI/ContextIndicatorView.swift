//
//  ContextIndicatorView.swift
//  TranslationApp
//
//  Small circular indicator showing translation context warning status.
//
//  ## Design
//
//  Shows one of four states:
//  - Spinner: Analysis in progress
//  - Green ✓: Straightforward translation
//  - Yellow !: Idiom/context warning (tap for details)
//  - Gray ?: Analysis failed
//
//  ## Usage
//
//  ```swift
//  ContextIndicatorView(status: viewModel.warningStatus) {
//      showWarningSheet = true
//  }
//  ```
//

import SwiftUI

struct ContextIndicatorView: View {
    // MARK: - Properties

    /// Current warning status
    let status: WarningCheckResult

    /// Called when user taps the indicator
    let onTap: () -> Void

    // MARK: - Body

    var body: some View {
        Button(action: onTap) {
            ZStack {
                // Background circle
                Circle()
                    .fill(backgroundColor)
                    .frame(width: 32, height: 32)

                // Status icon/spinner
                statusIcon
            }
        }
        .disabled(status == .checking)
    }

    // MARK: - Computed Properties

    /// The icon or spinner shown in the center of the circle
    @ViewBuilder
    private var statusIcon: some View {
        switch status {
        case .checking:
            ProgressView()
                .scaleEffect(0.7)

        case .ok:
            Image(systemName: "checkmark")
                .foregroundColor(.white)
                .font(.system(size: 14, weight: .bold))

        case .warning:
            Text("!")
                .foregroundColor(.black)
                .font(.system(size: 16, weight: .bold))

        case .failed:
            Image(systemName: "questionmark")
                .foregroundColor(.white)
                .font(.system(size: 14, weight: .medium))
        }
    }

    /// Background color based on status
    private var backgroundColor: Color {
        switch status {
        case .checking:
            return .gray.opacity(0.3)
        case .ok:
            return .green
        case .warning:
            return .yellow
        case .failed:
            return .gray
        }
    }
}

// MARK: - Preview

#Preview("Status: Checking") {
    ContextIndicatorView(status: .checking) {}
}

#Preview("Status: OK") {
    ContextIndicatorView(status: .ok) {}
}

#Preview("Status: Warning") {
    ContextIndicatorView(status: .warning(explanation: "This is an idiom")) {}
}

#Preview("Status: Failed") {
    ContextIndicatorView(status: .failed) {}
}
