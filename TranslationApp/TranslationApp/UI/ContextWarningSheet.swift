//
//  ContextWarningSheet.swift
//  TranslationApp
//
//  Sheet showing details of translation context warning.
//
//  ## Design
//
//  Displays:
//  - Header with icon and title (varies by status)
//  - Divider
//  - Main content (straightforward vs explanation)
//  - Dismiss button
//
//  Presents as medium-sized sheet.
//
//  ## Usage
//
//  ```swift
//  .sheet(isPresented: $showWarningSheet) {
//      ContextWarningSheet(status: viewModel.warningStatus)
//  }
//  ```
//

import SwiftUI

struct ContextWarningSheet: View {
    // MARK: - Properties

    /// The warning status to display
    let status: WarningCheckResult

    /// Environment dismiss action
    @Environment(\.dismiss) var dismiss

    // MARK: - Body

    var body: some View {
        VStack(spacing: 20) {
            // Header with icon and title
            HStack(spacing: 12) {
                Image(systemName: headerIcon)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(headerColor)

                Text(headerTitle)
                    .font(.headline)

                Spacer()
            }
            .padding(.top)
            .padding(.horizontal)

            Divider()

            // Main content
            VStack(alignment: .leading, spacing: 12) {
                Text(contentText)
                    .font(.body)
                    .multilineTextAlignment(.leading)
            }
            .padding(.horizontal)

            Spacer()

            // Dismiss button
            Button(action: { dismiss() }) {
                Text(buttonText)
                    .font(.system(.body, design: .default))
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.accentColor)
                    .foregroundColor(.white)
                    .cornerRadius(12)
            }
            .padding()
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }

    // MARK: - Computed Properties

    private var headerIcon: String {
        switch status {
        case .ok:
            return "checkmark.circle.fill"
        case .warning:
            return "exclamationmark.triangle.fill"
        case .checking:
            return "hourglass"
        case .failed:
            return "questionmark.circle"
        }
    }

    private var headerColor: Color {
        switch status {
        case .ok:
            return .green
        case .warning:
            return .yellow
        case .checking:
            return .gray
        case .failed:
            return .gray
        }
    }

    private var headerTitle: String {
        switch status {
        case .ok:
            return "Translation Status"
        case .warning:
            return "Translation Context"
        case .checking:
            return "Analyzing..."
        case .failed:
            return "Status Unknown"
        }
    }

    private var contentText: String {
        switch status {
        case .ok:
            return "This was a straightforward translation with no special context needed."

        case .warning(let explanation):
            return explanation

        case .checking:
            return "Still analyzing this translation..."

        case .failed:
            return "Unable to analyze this translation. The service may be temporarily unavailable."
        }
    }

    private var buttonText: String {
        switch status {
        case .warning:
            return "Got it"
        case .checking:
            return "Close"
        default:
            return "OK"
        }
    }
}

// MARK: - Preview

#Preview("Status: OK") {
    ContextWarningSheet(status: .ok)
}

#Preview("Status: Warning") {
    ContextWarningSheet(status: .warning(explanation: "This phrase is an idiom meaning 'good luck'. In the target language, a different expression is commonly used instead."))
}

#Preview("Status: Failed") {
    ContextWarningSheet(status: .failed)
}

#Preview("Status: Checking") {
    ContextWarningSheet(status: .checking)
}
