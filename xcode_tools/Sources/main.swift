import Foundation
import ArgumentParser
import XcodeProj
import PathKit

// MARK: - Configuration
let PROJECT_ROOT = "/Users/nicholasbardy/git/translate_app"
let APP_DIR = "\(PROJECT_ROOT)/TranslationApp"
let PROJECT_PATH = "\(APP_DIR)/TranslationApp.xcodeproj"
let SCHEME = "TranslationApp"

struct TranslateTools: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Development tools for TranslationApp - safe Xcode project manipulation.",
        subcommands: [
            SmartBuild.self,
            DeviceBuild.self,
            AddFile.self,
            RemoveFile.self,
            ListFiles.self,
            AddTestTarget.self,
            RunTests.self
        ]
    )
}

// MARK: - Build Commands

struct SmartBuild: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Lint + build for simulator (fast feedback loop)"
    )

    func run() throws {
        print("🔨 Smart Build: TranslationApp")
        print("=" .repeated(50))

        let logsDir = "\(APP_DIR)/build_logs"
        try? FileManager.default.createDirectory(atPath: logsDir, withIntermediateDirectories: true)

        // Step 1: SwiftLint (if available)
        print("\n📋 Step 1: Linting...")
        let (lintStatus, lintOut) = runShell("which swiftlint && swiftlint --quiet || echo 'SwiftLint not installed, skipping'", cwd: APP_DIR)
        if lintStatus != 0 && lintOut.contains("error:") {
            print("❌ Linting failed")
            print(lintOut)
            throw ExitCode.failure
        }
        print("✅ Lint passed (or skipped)")

        // Step 2: Build for simulator
        print("\n🏗️  Step 2: Building for simulator...")
        let buildCmd = """
            xcodebuild build \
                -scheme \(SCHEME) \
                -sdk iphonesimulator \
                -destination 'platform=iOS Simulator,name=iPhone 16' \
                -quiet \
                2>&1
            """
        let (buildStatus, buildOut) = runShell(buildCmd, cwd: APP_DIR)
        try? buildOut.write(toFile: "\(logsDir)/sim_build.log", atomically: true, encoding: .utf8)

        if buildStatus == 0 {
            print("✅ Build succeeded!")
        } else {
            print("❌ Build failed. See build_logs/sim_build.log")
            let summary = summarizeBuildOutput(buildOut)
            print("\n--- Error Summary ---")
            print(summary)
            throw ExitCode.failure
        }
    }
}

struct DeviceBuild: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Build for device (checks signing and provisioning)"
    )

    func run() throws {
        print("📱 Device Build: TranslationApp")
        print("=" .repeated(50))

        let logsDir = "\(APP_DIR)/build_logs"
        try? FileManager.default.createDirectory(atPath: logsDir, withIntermediateDirectories: true)

        print("\n🏗️  Building for device...")
        let buildCmd = """
            xcodebuild build \
                -scheme \(SCHEME) \
                -sdk iphoneos \
                -configuration Debug \
                -quiet \
                2>&1
            """
        let (buildStatus, buildOut) = runShell(buildCmd, cwd: APP_DIR)
        try? buildOut.write(toFile: "\(logsDir)/device_build.log", atomically: true, encoding: .utf8)

        if buildStatus == 0 {
            print("✅ Device build succeeded!")
        } else {
            print("❌ Device build failed. See build_logs/device_build.log")
            let summary = summarizeBuildOutput(buildOut)
            print("\n--- Error Summary ---")
            print(summary)
            throw ExitCode.failure
        }
    }
}

struct RunTests: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Run unit tests in simulator"
    )

    func run() throws {
        print("🧪 Running Tests: TranslationApp")
        print("=" .repeated(50))

        let logsDir = "\(APP_DIR)/build_logs"
        try? FileManager.default.createDirectory(atPath: logsDir, withIntermediateDirectories: true)

        let testCmd = """
            xcodebuild test \
                -scheme \(SCHEME) \
                -sdk iphonesimulator \
                -destination 'platform=iOS Simulator,name=iPhone 16' \
                -quiet \
                2>&1
            """
        let (testStatus, testOut) = runShell(testCmd, cwd: APP_DIR)
        try? testOut.write(toFile: "\(logsDir)/test_results.log", atomically: true, encoding: .utf8)

        if testStatus == 0 {
            print("✅ All tests passed!")
        } else {
            print("❌ Tests failed. See build_logs/test_results.log")
            // Extract test failures
            let failures = testOut.components(separatedBy: .newlines)
                .filter { $0.contains("failed") || $0.contains("error:") }
                .prefix(20)
                .joined(separator: "\n")
            print("\n--- Test Failures ---")
            print(failures)
            throw ExitCode.failure
        }
    }
}

// MARK: - File Management Commands

struct AddFile: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Add a file to the Xcode project (safe .pbxproj editing)"
    )

    @Argument(help: "Path to file relative to TranslationApp/")
    var filePath: String

    @Option(name: .shortAndLong, help: "Target to add the file to (default: auto-detect from path)")
    var target: String?

    func run() throws {
        print("➕ Adding file: \(filePath)")

        let fullPath = filePath.hasPrefix("/") ? filePath : "\(APP_DIR)/\(filePath)"
        guard FileManager.default.fileExists(atPath: fullPath) else {
            print("❌ File not found: \(fullPath)")
            throw ExitCode.failure
        }

        let xcodeproj = try XcodeProj(pathString: PROJECT_PATH)
        let fileName = URL(fileURLWithPath: filePath).lastPathComponent

        // Check if already exists
        let existing = xcodeproj.pbxproj.fileReferences.filter {
            $0.name == fileName || $0.path == fileName
        }
        if !existing.isEmpty {
            print("⚠️  File '\(fileName)' already in project")
            return
        }

        guard let mainGroup = try xcodeproj.pbxproj.rootGroup() else {
            print("❌ Could not find root group")
            throw ExitCode.failure
        }

        let file = try mainGroup.addFile(at: Path(filePath), sourceRoot: Path(APP_DIR))

        // Determine target: explicit flag > auto-detect from path > default
        let targetName: String
        if let explicitTarget = target {
            targetName = explicitTarget
        } else if filePath.contains("Tests/") || filePath.contains("TranslationAppTests") {
            targetName = "TranslationAppTests"
        } else {
            targetName = SCHEME
        }

        guard let targetObj = xcodeproj.pbxproj.nativeTargets.first(where: { $0.name == targetName }) else {
            print("❌ Could not find target: \(targetName)")
            print("Available targets: \(xcodeproj.pbxproj.nativeTargets.map { $0.name }.joined(separator: ", "))")
            throw ExitCode.failure
        }

        // Add to appropriate build phase
        let ext = URL(fileURLWithPath: filePath).pathExtension.lowercased()
        let resourceExts = ["json", "txt", "plist", "xcassets", "png", "jpg", "wav", "m4a", "mlmodel", "mlpackage"]

        if resourceExts.contains(ext) {
            if let phase = try? targetObj.resourcesBuildPhase() {
                _ = try phase.add(file: file)
                print("✅ Added to resources in \(targetName): \(fileName)")
            }
        } else {
            if let phase = try? targetObj.sourcesBuildPhase() {
                _ = try phase.add(file: file)
                print("✅ Added to sources in \(targetName): \(fileName)")
            }
        }

        try xcodeproj.write(pathString: PROJECT_PATH, override: true)
    }
}

struct RemoveFile: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Remove a file from the Xcode project"
    )

    @Argument(help: "Filename to remove")
    var fileName: String

    func run() throws {
        print("➖ Removing file: \(fileName)")

        let xcodeproj = try XcodeProj(pathString: PROJECT_PATH)

        let files = xcodeproj.pbxproj.fileReferences.filter {
            $0.name == fileName || $0.path == fileName
        }

        guard !files.isEmpty else {
            print("❌ File '\(fileName)' not found in project")
            throw ExitCode.failure
        }

        for file in files {
            // Remove from build phases
            for target in xcodeproj.pbxproj.nativeTargets {
                if let phase = try? target.sourcesBuildPhase() {
                    let buildFiles = phase.files?.filter { $0.file == file } ?? []
                    for bf in buildFiles {
                        phase.files?.removeAll { $0 == bf }
                        xcodeproj.pbxproj.delete(object: bf)
                    }
                }
            }

            // Remove from groups
            for group in xcodeproj.pbxproj.groups {
                group.children.removeAll { $0 == file }
            }

            xcodeproj.pbxproj.delete(object: file)
        }

        try xcodeproj.write(pathString: PROJECT_PATH, override: true)
        print("✅ Removed: \(fileName)")
    }
}

struct ListFiles: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "List all Swift files in the project"
    )

    func run() throws {
        print("📁 Files in TranslationApp:")
        print("=" .repeated(50))

        let sourceDir = "\(APP_DIR)/TranslationApp"
        let fm = FileManager.default

        if let enumerator = fm.enumerator(atPath: sourceDir) {
            let swiftFiles = enumerator.compactMap { $0 as? String }
                .filter { $0.hasSuffix(".swift") }
                .sorted()

            for (i, file) in swiftFiles.enumerated() {
                print("\(i + 1). \(file)")
            }
            print("\nTotal: \(swiftFiles.count) Swift files")
        }
    }
}

struct AddTestTarget: ParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Add a test target to the project (if not exists)"
    )

    func run() throws {
        print("🧪 Adding test target...")

        let xcodeproj = try XcodeProj(pathString: PROJECT_PATH)

        // Check if test target already exists
        if xcodeproj.pbxproj.nativeTargets.contains(where: { $0.name == "TranslationAppTests" }) {
            print("✅ Test target already exists")
            return
        }

        print("⚠️  Test target doesn't exist.")
        print("📝 To add manually in Xcode:")
        print("   1. File > New > Target")
        print("   2. Choose 'Unit Testing Bundle'")
        print("   3. Name it 'TranslationAppTests'")
        print("   4. Set target to test: TranslationApp")
        print("")
        print("Or run: xcodebuild -list to see available targets")
    }
}

// MARK: - Helpers

@discardableResult
func runShell(_ command: String, cwd: String? = nil) -> (Int32, String) {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
    process.arguments = ["sh", "-c", command]
    if let cwd = cwd {
        process.currentDirectoryURL = URL(fileURLWithPath: cwd)
    }
    let pipe = Pipe()
    process.standardOutput = pipe
    process.standardError = pipe
    do { try process.run() } catch {
        return (1, "Failed to run: \(command) — \(error)")
    }
    process.waitUntilExit()
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    return (process.terminationStatus, String(data: data, encoding: .utf8) ?? "")
}

func summarizeBuildOutput(_ text: String) -> String {
    let lines = text.components(separatedBy: .newlines)
    var errors: [String] = []

    for line in lines {
        if line.contains(": error:") || line.contains(" error: ") {
            errors.append(line)
        }
    }

    if errors.isEmpty { return "No errors found" }

    return errors.prefix(20).joined(separator: "\n")
        + (errors.count > 20 ? "\n... (\(errors.count - 20) more)" : "")
}

extension String {
    func repeated(_ times: Int) -> String {
        String(repeating: self, count: times)
    }
}

TranslateTools.main()
