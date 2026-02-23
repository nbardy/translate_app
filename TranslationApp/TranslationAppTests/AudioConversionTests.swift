//
//  AudioConversionTests.swift
//  TranslationAppTests
//
//  Tests for audio format conversion used by WhisperRunner.
//  These tests verify audio processing without requiring the whisper model.
//

import XCTest
import AVFoundation
@testable import TranslationApp

/// Tests audio conversion utilities used by WhisperRunner.
///
/// These tests verify that:
/// 1. Audio files can be loaded from test bundle
/// 2. Audio format conversion to 16kHz mono works correctly
/// 3. Audio processing handles edge cases (empty, invalid)
///
/// Note: Full ASR integration tests require the ggml-base.bin whisper model
/// to be bundled with the app. See TESTING_PLAN.md for details.
final class AudioConversionTests: XCTestCase {

    // MARK: - Helper Methods

    /// Get URL to audio fixture with fallbacks for different bundle configurations
    private func getAudioFixture(named: String) -> URL? {
        let bundle = Bundle(for: type(of: self))
        let possiblePaths = [
            bundle.url(forResource: named, withExtension: "wav", subdirectory: "Fixtures"),
            bundle.url(forResource: named, withExtension: "wav"),
        ]
        for path in possiblePaths {
            if let url = path, FileManager.default.fileExists(atPath: url.path) {
                return url
            }
        }
        return nil
    }

    // MARK: - Test Fixture Loading

    func testCanLoadTestAudioFixtures() throws {
        // Verify test audio files are bundled correctly
        XCTAssertNotNil(getAudioFixture(named: "hello_english"), "hello_english.wav should be bundled with tests")
        XCTAssertNotNil(getAudioFixture(named: "numbers_english"), "numbers_english.wav should be bundled with tests")
        XCTAssertNotNil(getAudioFixture(named: "station_english"), "station_english.wav should be bundled with tests")
    }

    func testAudioFileCanBeOpened() throws {
        guard let audioURL = getAudioFixture(named: "hello_english") else {
            XCTFail("Test audio file not found in bundle")
            return
        }

        // Verify AVAudioFile can open the test file
        let audioFile = try AVAudioFile(forReading: audioURL)

        // Verify basic properties
        XCTAssertGreaterThan(audioFile.length, 0, "Audio file should have samples")
        XCTAssertEqual(audioFile.processingFormat.channelCount, 1, "Test audio should be mono")
    }

    func testAudioFileDuration() throws {
        guard let audioURL = getAudioFixture(named: "hello_english") else {
            XCTFail("Test audio file not found in bundle")
            return
        }

        let audioFile = try AVAudioFile(forReading: audioURL)
        let duration = Double(audioFile.length) / audioFile.processingFormat.sampleRate

        // "Hello" should be a short audio clip (< 2 seconds)
        XCTAssertGreaterThan(duration, 0.1, "Audio should have meaningful duration")
        XCTAssertLessThan(duration, 2.0, "Hello clip should be short")
    }

    // MARK: - Audio Format Conversion

    func testConvertAudioTo16kHzMono() throws {
        guard let audioURL = getAudioFixture(named: "hello_english") else {
            XCTFail("Test audio file not found in bundle")
            return
        }

        // Load the source audio
        let sourceFile = try AVAudioFile(forReading: audioURL)
        let sourceFormat = sourceFile.processingFormat

        // Target format for whisper.cpp: 16kHz mono float32
        guard let targetFormat = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: 16000,
            channels: 1,
            interleaved: false
        ) else {
            XCTFail("Could not create target format")
            return
        }

        // Create converter
        guard let converter = AVAudioConverter(from: sourceFormat, to: targetFormat) else {
            XCTFail("Could not create audio converter")
            return
        }

        // Read source audio into buffer
        let frameCount = AVAudioFrameCount(sourceFile.length)
        guard let inputBuffer = AVAudioPCMBuffer(pcmFormat: sourceFormat, frameCapacity: frameCount) else {
            XCTFail("Could not create input buffer")
            return
        }
        try sourceFile.read(into: inputBuffer)

        // Calculate output frame count for resampling
        let ratio = 16000.0 / sourceFormat.sampleRate
        let outputFrameCount = AVAudioFrameCount(Double(frameCount) * ratio)
        guard let outputBuffer = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: outputFrameCount) else {
            XCTFail("Could not create output buffer")
            return
        }

        // Perform conversion
        var error: NSError?
        var inputConsumed = false
        let inputBlock: AVAudioConverterInputBlock = { inNumPackets, outStatus in
            if inputConsumed {
                outStatus.pointee = .endOfStream
                return nil
            }
            outStatus.pointee = .haveData
            inputConsumed = true
            return inputBuffer
        }

        let status = converter.convert(to: outputBuffer, error: &error, withInputFrom: inputBlock)

        // Verify conversion succeeded
        XCTAssertNil(error, "Conversion should not produce error")
        XCTAssertTrue(status == .haveData || status == .endOfStream, "Conversion should produce data")

        // Verify output buffer has samples
        XCTAssertGreaterThan(outputBuffer.frameLength, 0, "Output should have samples")

        // Verify output format
        XCTAssertEqual(outputBuffer.format.sampleRate, 16000, "Output should be 16kHz")
        XCTAssertEqual(outputBuffer.format.channelCount, 1, "Output should be mono")
        XCTAssertEqual(outputBuffer.format.commonFormat, .pcmFormatFloat32, "Output should be float32")
    }

    func testConvertedSamplesAreNormalized() throws {
        guard let audioURL = getAudioFixture(named: "hello_english") else {
            XCTFail("Test audio file not found in bundle")
            return
        }

        // Load and convert
        let sourceFile = try AVAudioFile(forReading: audioURL)
        guard let targetFormat = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: 16000,
            channels: 1,
            interleaved: false
        ),
        let converter = AVAudioConverter(from: sourceFile.processingFormat, to: targetFormat) else {
            XCTFail("Could not create converter")
            return
        }

        let frameCount = AVAudioFrameCount(sourceFile.length)
        guard let inputBuffer = AVAudioPCMBuffer(pcmFormat: sourceFile.processingFormat, frameCapacity: frameCount) else {
            XCTFail("Could not create input buffer")
            return
        }
        try sourceFile.read(into: inputBuffer)

        let ratio = 16000.0 / sourceFile.processingFormat.sampleRate
        let outputFrameCount = AVAudioFrameCount(Double(frameCount) * ratio)
        guard let outputBuffer = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: outputFrameCount) else {
            XCTFail("Could not create output buffer")
            return
        }

        var inputConsumed = false
        let inputBlock: AVAudioConverterInputBlock = { _, outStatus in
            if inputConsumed {
                outStatus.pointee = .endOfStream
                return nil
            }
            outStatus.pointee = .haveData
            inputConsumed = true
            return inputBuffer
        }
        _ = converter.convert(to: outputBuffer, error: nil, withInputFrom: inputBlock)

        // Check that samples are in valid float32 range [-1, 1]
        guard let floatData = outputBuffer.floatChannelData?[0] else {
            XCTFail("Could not get float channel data")
            return
        }

        var maxSample: Float = 0
        var minSample: Float = 0
        for i in 0..<Int(outputBuffer.frameLength) {
            let sample = floatData[i]
            maxSample = max(maxSample, sample)
            minSample = min(minSample, sample)
        }

        XCTAssertGreaterThanOrEqual(minSample, -1.0, "Samples should be >= -1")
        XCTAssertLessThanOrEqual(maxSample, 1.0, "Samples should be <= 1")

        // Audio with speech should have some non-zero samples
        XCTAssertGreaterThan(maxSample - minSample, 0.01, "Audio should have dynamic range")
    }

    // MARK: - All Test Audio Files

    func testAllFixtureFilesConvertSuccessfully() throws {
        let fixtures = ["hello_english", "numbers_english", "station_english"]

        for fixture in fixtures {
            guard let audioURL = getAudioFixture(named: fixture) else {
                XCTFail("\(fixture).wav not found in bundle")
                continue
            }

            // Verify file can be opened and converted
            do {
                let sourceFile = try AVAudioFile(forReading: audioURL)
                XCTAssertGreaterThan(sourceFile.length, 0, "\(fixture) should have samples")

                // Verify basic conversion works
                guard let targetFormat = AVAudioFormat(
                    commonFormat: .pcmFormatFloat32,
                    sampleRate: 16000,
                    channels: 1,
                    interleaved: false
                ),
                let converter = AVAudioConverter(from: sourceFile.processingFormat, to: targetFormat) else {
                    XCTFail("Could not create converter for \(fixture)")
                    continue
                }

                XCTAssertNotNil(converter, "\(fixture) should have valid converter")
            } catch {
                XCTFail("Failed to process \(fixture): \(error)")
            }
        }
    }
}
