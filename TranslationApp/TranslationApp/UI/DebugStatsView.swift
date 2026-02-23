//
//  DebugStatsView.swift
//  TranslationApp
//
//  Debug view for displaying local performance analytics.
//
//  ## Overview
//
//  Shows performance metrics collected by PerformanceTracker:
//  - Total translations and success rate
//  - Average first token latency and total time
//  - Peak memory usage
//
//  All data is local-only (no network calls). Users can view
//  and clear metrics from this view.
//
//  ## Usage
//
//  Navigate from Settings → Performance Stats
//
//  ## References
//
//  - PerformanceTracker.swift: Data source
//

import SwiftUI

// MARK: - DebugStatsView

/// Debug view showing local performance analytics.
///
/// Displays aggregated metrics across all recorded translations.
/// Allows user to clear metrics if desired.
struct DebugStatsView: View {
    // MARK: - State

    /// Performance tracker (live updates).
    @ObservedObject var tracker = PerformanceTracker.shared

    /// Whether showing clear confirmation.
    @State private var showingClearConfirmation = false

    // MARK: - View

    var body: some View {
        List {
            // Session Summary Section
            Section("Performance Summary") {
                LabeledContent("Total Translations") {
                    Text("\(tracker.aggregateMetrics.totalTranslations)")
                        .monospaced()
                        .foregroundColor(.secondary)
                }

                LabeledContent("Success Rate") {
                    Text("\(Int(tracker.aggregateMetrics.successRate * 100))%")
                        .monospaced()
                        .foregroundColor(tracker.aggregateMetrics.successRate > 0.95 ? .green : .orange)
                }
            }

            // Timing Section
            Section("Latency") {
                LabeledContent("Avg First Token") {
                    Text("\(tracker.aggregateMetrics.averageFirstTokenMs)ms")
                        .monospaced()
                        .foregroundColor(.secondary)
                }

                LabeledContent("Avg Total Time") {
                    Text("\(tracker.aggregateMetrics.averageTotalTimeMs)ms")
                        .monospaced()
                        .foregroundColor(.secondary)
                }
            }

            // Memory Section
            Section("Memory") {
                LabeledContent("Peak Usage") {
                    Text("\(tracker.aggregateMetrics.peakMemoryMB) MB")
                        .monospaced()
                        .foregroundColor(.secondary)
                }
            }

            // Info Section
            Section {
                Text("All data is stored locally on device. No information is sent to servers.")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            // Clear Section
            Section {
                Button(role: .destructive) {
                    showingClearConfirmation = true
                } label: {
                    HStack {
                        Image(systemName: "trash")
                        Text("Clear Metrics")
                    }
                }
            }
        }
        .navigationTitle("Performance Stats")
        .confirmationDialog(
            "Clear All Metrics?",
            isPresented: $showingClearConfirmation,
            presenting: ()
        ) { _ in
            Button("Clear", role: .destructive) {
                tracker.clearMetrics()
            }
        } message: { _ in
            Text("This will delete all recorded performance metrics.")
        }
    }
}

// MARK: - Preview

#Preview {
    NavigationStack {
        DebugStatsView()
    }
}
