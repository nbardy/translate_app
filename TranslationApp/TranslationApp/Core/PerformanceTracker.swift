//
//  PerformanceTracker.swift
//  TranslationApp
//
//  Local-only performance analytics for debugging and optimization.
//
//  ## Overview
//
//  Tracks translation performance metrics locally (no network calls):
//  - First token latency (how fast the model starts generating)
//  - Total translation time (end-to-end latency)
//  - Tokens generated per translation
//  - Memory usage during inference
//  - Success/failure rates
//
//  All data is persisted locally via UserDefaults.
//
//  ## Usage
//
//  ```swift
//  // In TranslateGemmaRunner.translate()
//  let timer = PerformanceTracker.shared.startTranslation()
//
//  // ... translation code ...
//  timer.recordFirstToken()  // Call when first token received
//
//  PerformanceTracker.shared.recordTranslation(timer, success: true)
//
//  // View stats in debug view
//  @ObservedObject var tracker = PerformanceTracker.shared
//  Text("Avg latency: \(tracker.aggregateMetrics.averageFirstTokenMs)ms")
//  ```
//
//  ## Privacy
//
//  All metrics are stored locally on device. No data is sent to servers.
//  Users can clear metrics anytime via settings.
//
//  ## References
//
//  - ENGINEERING_PLAN.md: Phase 6 (Go/No-Go evaluation)
//  - TranslateGemmaRunner.swift: Integration point
//

import Foundation

// MARK: - PerformanceTracker

/// Local performance analytics for the translation app.
///
/// Tracks and persists metrics across sessions without sending data anywhere.
/// Useful for identifying performance issues and validating device compatibility.
///
/// Thread Safety: Access from MainActor only (though metrics recording is thread-safe).
final class PerformanceTracker: ObservableObject {
    // MARK: - Singleton

    /// Shared singleton instance.
    static let shared = PerformanceTracker()

    // MARK: - Published State

    /// Metrics from the most recent translation session.
    ///
    /// Updated each time a translation completes.
    @Published var lastSessionMetrics: SessionMetrics?

    /// Aggregate metrics across all recorded sessions.
    ///
    /// Includes averages, success rates, peak memory, etc.
    /// Updated whenever new metrics are recorded.
    @Published var aggregateMetrics: AggregateMetrics = .empty

    // MARK: - Private Properties

    /// All recorded sessions (up to maxSessions).
    private var sessions: [SessionMetrics] = []

    /// Maximum number of sessions to keep in history (prevents unbounded growth).
    private let maxSessions = 100

    /// UserDefaults key for persisting metrics.
    private let storageKey = "performanceMetrics"

    // MARK: - Initialization

    /// Create the PerformanceTracker (private for singleton).
    ///
    /// Automatically loads persisted metrics from previous sessions.
    private init() {
        loadFromStorage()
    }

    // MARK: - Recording

    /// Start tracking a new translation.
    ///
    /// Returns a timer that should be updated as translation progresses:
    /// - Call `recordFirstToken()` when first token generated
    /// - Call `recordToken()` after each token generated
    /// - Pass to `recordTranslation()` when complete
    ///
    /// - Returns: Timer instance to track this translation
    func startTranslation() -> TranslationTimer {
        TranslationTimer()
    }

    /// Record a completed translation.
    ///
    /// Called after translation finishes (success or failure).
    /// Updates published state and persists to storage.
    ///
    /// - Parameters:
    ///   - timer: Timer instance from `startTranslation()`
    ///   - success: Whether translation succeeded or failed
    func recordTranslation(_ timer: TranslationTimer, success: Bool) {
        let metrics = TranslationMetrics(
            timestamp: Date(),
            firstTokenLatencyMs: timer.firstTokenLatencyMs,
            totalTimeMs: timer.totalTimeMs,
            tokensGenerated: timer.tokensGenerated,
            memoryUsageMB: MemoryManager.shared.appMemoryUsageMB,
            success: success
        )

        addMetrics(metrics)
    }

    /// Add metrics to the current session.
    ///
    /// Starts a new session if it's a different day.
    /// Trims old sessions if we exceed maxSessions.
    private func addMetrics(_ metrics: TranslationMetrics) {
        if sessions.isEmpty || !Calendar.current.isDateInToday(sessions.last!.date) {
            // New session (different day)
            sessions.append(SessionMetrics(date: Date(), translations: [metrics]))
        } else {
            // Add to current session
            sessions[sessions.count - 1].translations.append(metrics)
        }

        // Trim old sessions if needed
        if sessions.count > maxSessions {
            sessions.removeFirst(sessions.count - maxSessions)
        }

        // Update published state
        DispatchQueue.main.async { [weak self] in
            self?.lastSessionMetrics = self?.sessions.last
            self?.aggregateMetrics = self?.calculateAggregates() ?? .empty
        }

        // Persist to storage
        saveToStorage()
    }

    /// Calculate aggregate metrics across all sessions.
    ///
    /// Computes:
    /// - Total translation count
    /// - Success rate (percentage)
    /// - Average first token latency
    /// - Average total translation time
    /// - Peak memory usage
    ///
    /// - Returns: Aggregate metrics, or .empty if no sessions recorded
    private func calculateAggregates() -> AggregateMetrics {
        let allTranslations = sessions.flatMap { $0.translations }
        guard !allTranslations.isEmpty else { return .empty }

        let latencies = allTranslations.compactMap { $0.firstTokenLatencyMs }
        let totalTimes = allTranslations.map { $0.totalTimeMs }
        let successes = allTranslations.filter { $0.success }.count

        return AggregateMetrics(
            totalTranslations: allTranslations.count,
            successRate: Double(successes) / Double(allTranslations.count),
            averageFirstTokenMs: latencies.isEmpty ? 0 : latencies.reduce(0, +) / latencies.count,
            averageTotalTimeMs: totalTimes.isEmpty ? 0 : totalTimes.reduce(0, +) / totalTimes.count,
            peakMemoryMB: allTranslations.map { $0.memoryUsageMB }.max() ?? 0
        )
    }

    // MARK: - Persistence

    /// Save metrics to UserDefaults.
    ///
    /// Called after each translation completes.
    /// Serializes all sessions to JSON for storage.
    private func saveToStorage() {
        do {
            let encoded = try JSONEncoder().encode(sessions)
            UserDefaults.standard.set(encoded, forKey: storageKey)
        } catch {
            print("⚠️ [PerformanceTracker] Failed to save metrics: \(error)")
        }
    }

    /// Load metrics from UserDefaults.
    ///
    /// Called during init to restore persisted metrics from previous sessions.
    private func loadFromStorage() {
        guard let data = UserDefaults.standard.data(forKey: storageKey) else {
            return
        }

        do {
            let decoded = try JSONDecoder().decode([SessionMetrics].self, from: data)
            sessions = decoded
            lastSessionMetrics = sessions.last
            aggregateMetrics = calculateAggregates()
        } catch {
            print("⚠️ [PerformanceTracker] Failed to load metrics: \(error)")
            // If corrupt, start fresh
            sessions.removeAll()
        }
    }

    /// Clear all stored performance metrics.
    ///
    /// Called from settings when user wants to reset performance data.
    /// Clears memory and storage.
    func clearMetrics() {
        sessions.removeAll()
        DispatchQueue.main.async { [weak self] in
            self?.lastSessionMetrics = nil
            self?.aggregateMetrics = .empty
        }
        UserDefaults.standard.removeObject(forKey: storageKey)
        print("✅ [PerformanceTracker] Metrics cleared")
    }
}

// MARK: - TranslationTimer

/// Timer for measuring a single translation's performance.
///
/// Created by `startTranslation()` and passed to `recordTranslation()`.
/// Used to track:
/// - First token latency (time to first output)
/// - Total translation time
/// - Tokens generated
final class TranslationTimer {
    // MARK: - State

    /// Start time (using CFAbsoluteTime for microsecond precision).
    private let startTime = CFAbsoluteTimeGetCurrent()

    /// Time when first token was generated (nil until recordFirstToken() called).
    private var firstTokenTime: CFAbsoluteTime?

    /// Number of tokens generated so far.
    private(set) var tokensGenerated = 0

    // MARK: - Recording

    /// Mark that the first token has been generated.
    ///
    /// Call this callback from the token generation loop.
    /// Only records the time for the first call; subsequent calls are ignored.
    func recordFirstToken() {
        if firstTokenTime == nil {
            firstTokenTime = CFAbsoluteTimeGetCurrent()
        }
    }

    /// Increment token count.
    ///
    /// Call this after each token is generated.
    func recordToken() {
        tokensGenerated += 1
    }

    // MARK: - Metrics

    /// Latency until first token appeared (in milliseconds).
    ///
    /// Measures the time from `startTranslation()` until `recordFirstToken()` was called.
    /// Nil if first token hasn't been recorded yet.
    var firstTokenLatencyMs: Int? {
        guard let firstToken = firstTokenTime else { return nil }
        return Int((firstToken - startTime) * 1000)
    }

    /// Total time from start to now (in milliseconds).
    ///
    /// Measures elapsed time since `startTranslation()` was called.
    var totalTimeMs: Int {
        Int((CFAbsoluteTimeGetCurrent() - startTime) * 1000)
    }
}

// MARK: - Data Models

/// A single translation's metrics.
struct TranslationMetrics: Codable {
    /// When this translation occurred.
    let timestamp: Date

    /// Milliseconds from start to first token (nil if not captured).
    let firstTokenLatencyMs: Int?

    /// Total translation time in milliseconds.
    let totalTimeMs: Int

    /// Number of tokens generated.
    let tokensGenerated: Int

    /// App memory usage in MB during translation.
    let memoryUsageMB: Int

    /// Whether the translation succeeded.
    let success: Bool
}

/// A session is a grouping of translations by day.
///
/// All translations happening on the same calendar day belong to one session.
struct SessionMetrics: Codable {
    /// Date this session occurred.
    let date: Date

    /// All translations in this session.
    var translations: [TranslationMetrics]
}

/// Aggregate statistics across all sessions.
///
/// Computed from all recorded translations.
struct AggregateMetrics {
    /// Total number of translations recorded.
    let totalTranslations: Int

    /// Percentage of translations that succeeded (0.0 to 1.0).
    let successRate: Double

    /// Average first token latency in milliseconds.
    let averageFirstTokenMs: Int

    /// Average total translation time in milliseconds.
    let averageTotalTimeMs: Int

    /// Peak memory usage across all translations (in MB).
    let peakMemoryMB: Int

    /// Empty metrics for initialization.
    static let empty = AggregateMetrics(
        totalTranslations: 0,
        successRate: 0,
        averageFirstTokenMs: 0,
        averageTotalTimeMs: 0,
        peakMemoryMB: 0
    )
}
