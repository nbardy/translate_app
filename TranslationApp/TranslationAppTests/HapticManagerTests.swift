//
//  HapticManagerTests.swift
//  TranslationAppTests
//
//  Unit tests for HapticManager.
//

import XCTest
@testable import TranslationApp

final class HapticManagerTests: XCTestCase {

    // MARK: - Singleton

    func testSharedInstanceExists() {
        let manager = HapticManager.shared
        XCTAssertNotNil(manager)
    }

    func testSharedInstanceIsSingleton() {
        let manager1 = HapticManager.shared
        let manager2 = HapticManager.shared
        XCTAssertTrue(manager1 === manager2)
    }

    // MARK: - Haptic Methods Exist (No Crash Tests)

    func testPrepareMethodExists() {
        let manager = HapticManager.shared

        // This should not crash
        manager.prepare()

        XCTAssertTrue(true, "prepare() executed without crash")
    }

    func testButtonTapMethodExists() {
        let manager = HapticManager.shared

        // This should not crash - actual haptics require device
        manager.buttonTap()

        XCTAssertTrue(true, "buttonTap() executed without crash")
    }

    func testSuccessMethodExists() {
        let manager = HapticManager.shared

        // This should not crash
        manager.success()

        XCTAssertTrue(true, "success() executed without crash")
    }

    func testErrorMethodExists() {
        let manager = HapticManager.shared

        // This should not crash
        manager.error()

        XCTAssertTrue(true, "error() executed without crash")
    }

    func testWarningMethodExists() {
        let manager = HapticManager.shared

        // This should not crash
        manager.warning()

        XCTAssertTrue(true, "warning() executed without crash")
    }

    func testSelectionMethodExists() {
        let manager = HapticManager.shared

        // This should not crash
        manager.selection()

        XCTAssertTrue(true, "selection() executed without crash")
    }

    func testLightTapMethodExists() {
        let manager = HapticManager.shared

        // This should not crash
        manager.lightTap()

        XCTAssertTrue(true, "lightTap() executed without crash")
    }

    func testHeavyTapMethodExists() {
        let manager = HapticManager.shared

        // This should not crash
        manager.heavyTap()

        XCTAssertTrue(true, "heavyTap() executed without crash")
    }

    func testSoftTapMethodExists() {
        let manager = HapticManager.shared

        // This should not crash with default intensity
        manager.softTap()

        // This should not crash with custom intensity
        manager.softTap(intensity: 0.8)

        XCTAssertTrue(true, "softTap() executed without crash")
    }

    // MARK: - All Methods In Sequence

    func testAllMethodsInSequence() {
        let manager = HapticManager.shared

        // Call all haptic methods in sequence - none should crash
        manager.prepare()
        manager.buttonTap()
        manager.success()
        manager.error()
        manager.warning()
        manager.selection()
        manager.lightTap()
        manager.heavyTap()
        manager.softTap(intensity: 0.5)

        XCTAssertTrue(true, "All haptic methods executed without crash")
    }
}
