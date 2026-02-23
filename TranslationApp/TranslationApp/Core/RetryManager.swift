//
//  RetryManager.swift
//  TranslationApp
//
//  Manages automatic retry logic with exponential backoff for recoverable errors.
//
//  ## Overview
//
//  Handles retry attempts for transient errors, with:
//  - Exponential backoff (1s, 2s, 4s, 8s...)
//  - Maximum attempt limits per error
//  - Error type classification
//  - Thread-safe tracking
//
//  ## Usage
//
//  ```swift
//  let manager = RetryManager()
//  if manager.shouldRetry(for: "translation_123") {
//      let delay = manager.delay(for: "translation_123")
//      try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
//      manager.recordAttempt(for: "translation_123")
//  }
//  ```
//

import Foundation

// MARK: - RetryManager

/// Manages automatic retry logic with exponential backoff for recoverable errors.
///
/// Tracks retry attempts per operation and calculates backoff delays.
/// Thread-safe via actor isolation.
@MainActor
class RetryManager {
    // MARK: - Configuration

    /// Maximum number of retry attempts per operation
    private let maxAttempts: Int

    /// Base delay in seconds for exponential backoff (1s, 2s, 4s...)
    private let baseDelay: TimeInterval

    /// Maximum delay cap in seconds
    private let maxDelay: TimeInterval

    // MARK: - State

    /// Tracks attempt count for each operation
    private var attemptCounts: [String: Int] = [:]

    /// Tracks last error timestamp for jitter calculation
    private var lastAttemptTime: [String: Date] = [:]

    // MARK: - Initialization

    /// Initialize retry manager with configuration
    /// - Parameters:
    ///   - maxAttempts: Maximum number of retries (default: 3)
    ///   - baseDelay: Base delay for exponential backoff in seconds (default: 1.0)
    ///   - maxDelay: Maximum delay cap in seconds (default: 30.0)
    init(maxAttempts: Int = 3, baseDelay: TimeInterval = 1.0, maxDelay: TimeInterval = 30.0) {
        self.maxAttempts = maxAttempts
        self.baseDelay = baseDelay
        self.maxDelay = maxDelay
    }

    // MARK: - Public Methods

    /// Check if an operation should be retried
    /// - Parameter errorId: Unique identifier for the error/operation
    /// - Returns: True if retries remaining, false if max attempts exceeded
    func shouldRetry(for errorId: String) -> Bool {
        let count = attemptCounts[errorId, default: 0]
        return count < maxAttempts
    }

    /// Record an attempt for an operation
    /// - Parameter errorId: Unique identifier for the error/operation
    func recordAttempt(for errorId: String) {
        attemptCounts[errorId, default: 0] += 1
        lastAttemptTime[errorId] = Date()
    }

    /// Reset attempts for an operation (call on success)
    /// - Parameter errorId: Unique identifier for the error/operation
    func resetAttempts(for errorId: String) {
        attemptCounts.removeValue(forKey: errorId)
        lastAttemptTime.removeValue(forKey: errorId)
    }

    /// Get the delay before the next retry attempt
    /// Uses exponential backoff: 1s, 2s, 4s, 8s, etc.
    /// - Parameter errorId: Unique identifier for the error/operation
    /// - Returns: Delay in seconds
    func delay(for errorId: String) -> TimeInterval {
        let attempt = attemptCounts[errorId, default: 0]
        // Exponential backoff: base * 2^attempt, capped at maxDelay
        let exponentialDelay = baseDelay * pow(2.0, Double(attempt))
        return min(exponentialDelay, maxDelay)
    }

    /// Get current attempt number for an operation
    /// - Parameter errorId: Unique identifier for the error/operation
    /// - Returns: Current attempt number (0-based)
    func attemptCount(for errorId: String) -> Int {
        return attemptCounts[errorId, default: 0]
    }

    /// Get total attempts including current one
    /// - Parameter errorId: Unique identifier for the error/operation
    /// - Returns: Total attempts as "current/max"
    func attemptString(for errorId: String) -> String {
        let current = attemptCounts[errorId, default: 0] + 1
        return "\(current)/\(maxAttempts)"
    }

    /// Clear all state (useful for testing or app reset)
    func reset() {
        attemptCounts.removeAll()
        lastAttemptTime.removeAll()
    }
}

// MARK: - Error Recovery Classification

/// Defines how an error should be handled during recovery
enum ErrorRecovery {
    /// Error is transient - retry automatically with backoff
    case automatic

    /// Error requires user action to retry
    case userAction

    /// Error is fatal and cannot be recovered
    case fatal

    /// Just informational, no action needed
    case informational
}

// MARK: - AppError Extension for Recovery

extension AppError {
    /// Determine how this error should be handled for recovery
    var recovery: ErrorRecovery {
        switch self {
        case .modelNotLoaded:
            return .automatic
        case .modelUnloaded:
            return .automatic
        case .transcriptionFailed:
            return .userAction
        case .translationFailed:
            return .userAction
        case .thermalThrottling:
            return .informational
        case .ttsFailed:
            return .userAction
        case .permissionDenied:
            return .fatal
        case .networkError:
            return .automatic
        case .downloadFailed:
            return .userAction
        case .unknownError:
            return .userAction
        }
    }

    // Note: recoveryHint property is defined in ErrorBanner.swift extension
}
