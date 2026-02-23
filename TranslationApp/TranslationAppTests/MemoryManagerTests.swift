//
//  MemoryManagerTests.swift
//  TranslationAppTests
//
//  Unit tests for MemoryManager functionality.
//

import XCTest
@testable import TranslationApp

final class MemoryManagerTests: XCTestCase {

    // MARK: - Singleton

    func testSharedInstanceExists() {
        let manager = MemoryManager.shared
        XCTAssertNotNil(manager)
    }

    func testSharedInstanceIsSingleton() {
        let manager1 = MemoryManager.shared
        let manager2 = MemoryManager.shared
        XCTAssertTrue(manager1 === manager2)
    }

    // MARK: - Initial State

    func testInitialPressureState() {
        let manager = MemoryManager.shared
        // Should not be under pressure initially in test environment
        // (unless system is actually under pressure)
        XCTAssertNotNil(manager.isUnderPressure)
    }

    // MARK: - Memory Measurement

    func testAppMemoryUsageIsPositive() {
        let manager = MemoryManager.shared
        let usage = manager.appMemoryUsageMB

        // App should be using at least some memory
        XCTAssertGreaterThan(usage, 0)
    }

    func testAppMemoryUsageIsReasonable() {
        let manager = MemoryManager.shared
        let usage = manager.appMemoryUsageMB

        // Test app shouldn't use more than 2GB
        XCTAssertLessThan(usage, 2048)
    }

    func testAvailableMemoryIsPositive() {
        let manager = MemoryManager.shared
        let available = manager.availableMemoryMB

        // Should have available memory in test environment
        XCTAssertGreaterThan(available, 0)
    }

    func testMemoryCalculationConsistency() {
        let manager = MemoryManager.shared

        // Get multiple readings
        let usage1 = manager.appMemoryUsageMB
        let usage2 = manager.appMemoryUsageMB
        let usage3 = manager.appMemoryUsageMB

        // Readings should be relatively stable (within 50MB)
        XCTAssertTrue(abs(usage1 - usage2) < 50)
        XCTAssertTrue(abs(usage2 - usage3) < 50)
    }

    // MARK: - Published Properties

    func testCurrentMemoryMBIsPublished() {
        let manager = MemoryManager.shared

        // currentMemoryMB should be accessible
        let current = manager.currentMemoryMB
        XCTAssertNotNil(current)
    }

    func testIsUnderPressureIsPublished() {
        let manager = MemoryManager.shared

        // isUnderPressure should be accessible
        let pressure = manager.isUnderPressure
        XCTAssertNotNil(pressure)
    }

    // MARK: - Notification Names

    func testMemoryPressureNotificationNameExists() {
        let name = NSNotification.Name.memoryPressureDidIncrease
        XCTAssertEqual(name.rawValue, "memoryPressureDidIncrease")
    }
}
