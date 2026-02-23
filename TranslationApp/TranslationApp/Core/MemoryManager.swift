//
//  MemoryManager.swift
//  TranslationApp
//
//  Monitors system memory and handles graceful degradation under memory pressure.
//
//  ## Overview
//
//  This manager listens for UIApplication.didReceiveMemoryWarningNotification
//  and notifies subscribers to release resources. On 4GB devices (iPhone 13, SE 3),
//  the translation model consumes most available RAM. This manager enables:
//
//  - Graceful model unloading when memory is critical
//  - Model reloading when memory recovers
//  - Real-time memory monitoring for diagnostics
//
//  ## Usage
//
//  ```swift
//  // Monitor memory pressure in TranslateGemmaRunner
//  memoryPressureObserver = NotificationCenter.default.addObserver(
//      forName: .memoryPressureDidIncrease,
//      object: nil,
//      queue: .main
//  ) { [weak self] _ in
//      self?.releaseModel()
//  }
//
//  // Check current memory usage
//  let usage = MemoryManager.shared.appMemoryUsageMB
//  ```
//
//  ## References
//
//  - TranslateGemmaRunner.swift: Model unloading/reloading
//  - TranslationViewModel.swift: UI error handling
//  - ENGINEERING_PLAN.md:387-388 (Memory mitigation strategy)
//

import Foundation
import UIKit

// MARK: - MemoryManager

/// Monitors app memory usage and handles system memory pressure.
///
/// Provides:
/// - Real-time memory usage tracking (polled every 5 seconds)
/// - Memory pressure notifications (when system issues memory warnings)
/// - Available memory calculation
/// - Published state for SwiftUI binding
///
/// Thread Safety: Main thread only (uses DispatchQueue.main)
final class MemoryManager: ObservableObject {
    // MARK: - Singleton

    /// Shared singleton instance.
    static let shared = MemoryManager()

    // MARK: - Published State

    /// Whether the system is under memory pressure.
    ///
    /// Set to true when UIApplication.didReceiveMemoryWarningNotification fires.
    /// Reset to false when memory usage drops below threshold.
    @Published var isUnderPressure = false

    /// Current app memory usage in megabytes.
    ///
    /// Updated every 5 seconds via timer. Use for diagnostics/logging.
    /// Note: This is resident memory (physical RAM), not virtual memory.
    @Published var currentMemoryMB: Int = 0

    // MARK: - Private State

    /// Observer handle for memory warning notification.
    private var memoryWarningObserver: NSObjectProtocol?

    /// Timer for periodic memory monitoring.
    private var monitoringTimer: Timer?

    // MARK: - Initialization

    /// Create the MemoryManager (private for singleton).
    ///
    /// Automatically sets up:
    /// - Memory warning observer
    /// - Periodic monitoring timer
    private init() {
        setupMemoryWarningObserver()
        startMemoryMonitoring()
    }

    deinit {
        if let observer = memoryWarningObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        monitoringTimer?.invalidate()
    }

    // MARK: - Memory Warning Handling

    /// Setup notification observer for memory warnings.
    ///
    /// Called during init to listen for UIApplication.didReceiveMemoryWarningNotification.
    /// When received, posts .memoryPressureDidIncrease to notify subscribers to release memory.
    private func setupMemoryWarningObserver() {
        memoryWarningObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.handleMemoryWarning()
        }
    }

    /// Handle incoming memory warning from system.
    ///
    /// Called when UIApplication.didReceiveMemoryWarningNotification fires.
    /// Posts .memoryPressureDidIncrease to notify all listeners.
    private func handleMemoryWarning() {
        print("⚠️ [MemoryManager] Memory warning received from system")
        isUnderPressure = true

        // Notify all listeners (e.g., TranslateGemmaRunner) to release resources
        NotificationCenter.default.post(
            name: NSNotification.Name.memoryPressureDidIncrease,
            object: nil
        )
    }

    // MARK: - Memory Monitoring

    /// Start periodic memory monitoring timer.
    ///
    /// Polls appMemoryUsageMB every 5 seconds and updates @Published currentMemoryMB.
    /// Used for diagnostics and to detect when memory recovers after pressure event.
    private func startMemoryMonitoring() {
        monitoringTimer = Timer.scheduledTimer(withTimeInterval: 5.0, repeats: true) { [weak self] _ in
            guard let self else { return }

            let newMemory = self.appMemoryUsageMB
            DispatchQueue.main.async {
                self.currentMemoryMB = newMemory

                // Reset pressure flag if memory drops below threshold
                if self.isUnderPressure && newMemory < 2500 {
                    print("✅ [MemoryManager] Memory recovered, pressure lifted")
                    self.isUnderPressure = false
                }
            }
        }
    }

    // MARK: - Memory Calculation

    /// Current resident memory usage of the app in megabytes.
    ///
    /// Uses mach task API to get task_basic_info.resident_size.
    /// This represents physical RAM used by the app (not virtual memory).
    ///
    /// - Returns: Memory usage in MB, or 0 if query fails
    var appMemoryUsageMB: Int {
        var info = mach_task_basic_info()
        var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size) / 4

        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: 1) {
                task_info(
                    mach_task_self_,
                    task_flavor_t(MACH_TASK_BASIC_INFO),
                    $0,
                    &count
                )
            }
        }

        guard result == KERN_SUCCESS else {
            print("❌ [MemoryManager] Failed to query memory usage")
            return 0
        }

        return Int(info.resident_size / 1_048_576)  // Convert bytes to MB
    }

    /// Estimated available memory for app use in megabytes.
    ///
    /// Calculated as: (total device RAM - current app usage).
    /// This is an estimate; actual available memory may vary.
    ///
    /// - Returns: Approximate available memory in MB
    var availableMemoryMB: Int {
        let totalMB = Int(ProcessInfo.processInfo.physicalMemory / 1_048_576)
        return totalMB - appMemoryUsageMB
    }
}

// MARK: - Notification Extension

extension NSNotification.Name {
    /// Posted when system memory pressure increases (received memory warning).
    ///
    /// Subscribe to this in TranslateGemmaRunner to release model when memory is critical.
    static let memoryPressureDidIncrease = NSNotification.Name("memoryPressureDidIncrease")
}
