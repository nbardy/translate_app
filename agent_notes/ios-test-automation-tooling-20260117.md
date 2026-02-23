# iOS Test Automation Tooling - Comprehensive Guide

**Created:** 2026-01-17
**Topic:** research | documentation
**Purpose:** Complete reference for automating iOS simulator testing without human interaction

---

## Table of Contents

1. [xcrun simctl - The Foundation](#1-xcrun-simctl---the-foundation)
2. [xcodebuild for CI/CD](#2-xcodebuild-for-cicd)
3. [XCUITest - Apple's UI Testing Framework](#3-xcuitest---apples-ui-testing-framework)
4. [Maestro - Modern Mobile UI Testing](#4-maestro---modern-mobile-ui-testing)
5. [fastlane](#5-fastlane)
6. [Other Tools](#6-other-tools)
7. [Automation Without Xcode Open](#7-automation-without-xcode-open)
8. [Practical Automation Scripts](#8-practical-automation-scripts)

---

## 1. xcrun simctl - The Foundation

`simctl` is the command-line interface for controlling iOS Simulators. It's accessed through `xcrun simctl` to ensure the tool version matches your active Xcode installation. The binary lives at `/Applications/Xcode.app/Contents/Developer/usr/bin/simctl`.

### Getting Help

```bash
# List all available commands
xcrun simctl help

# Get help for a specific command
xcrun simctl help boot
xcrun simctl help privacy
```

### Device Management

#### Listing Devices

```bash
# List all simulators (runtimes, device types, devices)
xcrun simctl list

# List only devices
xcrun simctl list devices

# List available (non-booted) devices
xcrun simctl list devices available

# Output as JSON for scripting
xcrun simctl list devices -j
xcrun simctl list devices --json

# Filter by runtime
xcrun simctl list devices "iOS 17"
```

#### Creating Devices

```bash
# Create a new simulator
# Syntax: xcrun simctl create <name> <device type id> <runtime id>
xcrun simctl create "My Test iPhone" "iPhone 15 Pro" "iOS 17.0"

# Get device type IDs
xcrun simctl list devicetypes

# Get runtime IDs
xcrun simctl list runtimes
```

#### Booting and Shutting Down

```bash
# Boot a specific device by UDID
xcrun simctl boot <UDID>

# Boot by name (if unique)
xcrun simctl boot "iPhone 15 Pro"

# Open Simulator app with the booted device
open -a Simulator

# Boot headlessly (without opening Simulator.app)
# Just boot - the simulator runs in background
xcrun simctl boot <UDID>

# Shutdown a device
xcrun simctl shutdown <UDID>
xcrun simctl shutdown booted  # Shutdown currently booted device
xcrun simctl shutdown all     # Shutdown all running simulators

# Erase a device (reset to factory state)
xcrun simctl erase <UDID>
xcrun simctl erase all  # Erase all simulators
```

#### Cloning and Deleting

```bash
# Clone an existing device
xcrun simctl clone <source-UDID> "Cloned Device Name"

# Delete a device
xcrun simctl delete <UDID>

# Delete all unavailable devices (cleanup)
xcrun simctl delete unavailable
```

### App Installation and Management

```bash
# Install an app
xcrun simctl install booted /path/to/MyApp.app
xcrun simctl install <UDID> ~/Build/Products/Debug-iphonesimulator/MyApp.app

# Uninstall an app
xcrun simctl uninstall booted com.example.myapp

# Launch an app
xcrun simctl launch booted com.example.myapp

# Launch with arguments
xcrun simctl launch booted com.example.myapp --argument1 --argument2

# Launch and wait for app to exit
xcrun simctl launch --console booted com.example.myapp

# Terminate a running app
xcrun simctl terminate booted com.example.myapp

# Get app container paths
xcrun simctl get_app_container booted com.example.myapp
xcrun simctl get_app_container booted com.example.myapp data      # Data container
xcrun simctl get_app_container booted com.example.myapp groups    # App groups
```

### simctl io - Screenshots and Video Recording

#### Taking Screenshots

```bash
# Basic screenshot (PNG by default)
xcrun simctl io booted screenshot screenshot.png

# Specify format
xcrun simctl io booted screenshot --type=png screenshot.png
xcrun simctl io booted screenshot --type=jpeg screenshot.jpg
xcrun simctl io booted screenshot --type=tiff screenshot.tiff
xcrun simctl io booted screenshot --type=bmp screenshot.bmp

# Screenshot with mask handling (for notch/dynamic island)
xcrun simctl io booted screenshot --mask=ignored screenshot.png  # Ignore mask
xcrun simctl io booted screenshot --mask=alpha screenshot.png    # Use as alpha

# Screenshot specific display (for iPad external display testing)
xcrun simctl io booted screenshot --display=internal screenshot.png
xcrun simctl io booted screenshot --display=external screenshot.png

# Save to specific path
xcrun simctl io booted screenshot ~/Desktop/test-screenshot.png
```

#### Recording Video

```bash
# Start recording (press Ctrl+C to stop)
xcrun simctl io booted recordVideo video.mov

# Specify codec
xcrun simctl io booted recordVideo --codec=h264 video.mov
xcrun simctl io booted recordVideo --codec=hevc video.mov  # Default, better compression

# Specify format
xcrun simctl io booted recordVideo --type=mp4 video.mp4

# Record specific device
xcrun simctl io "iPhone 15 Pro" recordVideo test-recording.mov

# Full example with all options
xcrun simctl io booted recordVideo --codec=h264 --type=mp4 ~/Desktop/test.mp4
```

### simctl pbcopy/pbpaste - Clipboard Operations

```bash
# Copy text to simulator clipboard
echo "Hello, Simulator!" | xcrun simctl pbcopy booted

# Copy from a file
cat myfile.txt | xcrun simctl pbcopy booted

# Paste from simulator clipboard to host
xcrun simctl pbpaste booted

# Copy between simulator and host
xcrun simctl pbpaste booted | pbcopy  # Simulator to Mac
pbpaste | xcrun simctl pbcopy booted  # Mac to Simulator
```

### simctl openurl - Deep Links and URL Schemes

```bash
# Open a URL in the simulator
xcrun simctl openurl booted "https://apple.com"

# Test deep links
xcrun simctl openurl booted "myapp://path/to/content"
xcrun simctl openurl booted "myapp://product?id=12345"

# Open universal links
xcrun simctl openurl booted "https://myapp.com/product/12345"

# Open specific URL schemes
xcrun simctl openurl booted "mailto:test@example.com"
xcrun simctl openurl booted "tel:+1234567890"
xcrun simctl openurl booted "maps://?q=Apple+Park"
```

### simctl push - Test Push Notifications

Push notifications can be tested on simulators without needing a server or Apple Push Notification service.

#### Creating a Push Payload

Create a JSON file (e.g., `push.json`):

```json
{
    "Simulator Target Bundle": "com.example.myapp",
    "aps": {
        "alert": {
            "title": "Test Notification",
            "body": "This is a test push notification"
        },
        "badge": 1,
        "sound": "default"
    },
    "customKey": "customValue"
}
```

#### Sending Push Notifications

```bash
# Send push notification
xcrun simctl push booted com.example.myapp push.json

# If payload includes "Simulator Target Bundle", bundle ID is optional
xcrun simctl push booted push.json

# Send from stdin
echo '{"aps":{"alert":"Hello"}}' | xcrun simctl push booted com.example.myapp -

# Rich notification with image
cat > rich_push.json << 'EOF'
{
    "Simulator Target Bundle": "com.example.myapp",
    "aps": {
        "alert": {
            "title": "New Photo",
            "body": "Someone shared a photo with you"
        },
        "mutable-content": 1
    }
}
EOF
xcrun simctl push booted rich_push.json
```

**Note:** Only regular remote push notifications are supported. VoIP, Complication, File Provider, and other special notification types are not supported in the simulator.

### simctl status_bar - Mock Status Bar

Override the status bar to create consistent screenshots or test specific conditions.

```bash
# Override multiple status bar elements
xcrun simctl status_bar booted override \
    --time "9:41" \
    --batteryState charged \
    --batteryLevel 100 \
    --cellularBars 4 \
    --wifiBars 3 \
    --dataNetwork "5G" \
    --wifiMode active \
    --operatorName "Carrier"

# Override just the time
xcrun simctl status_bar booted override --time "9:41"

# Clear all overrides
xcrun simctl status_bar booted clear

# List current overrides
xcrun simctl status_bar booted list
```

**Available Override Options:**

| Option | Values | Description |
|--------|--------|-------------|
| `--time` | String (e.g., "9:41") | Display time, or ISO date string |
| `--dataNetwork` | wifi, 3g, 4g, lte, lte-a, lte+, 5g, 5g+, 5g-uwb | Cellular data indicator |
| `--wifiMode` | searching, failed, active | WiFi status |
| `--wifiBars` | 0-3 | WiFi signal strength |
| `--cellularMode` | notSupported, searching, failed, active | Cellular status |
| `--cellularBars` | 0-4 | Cellular signal strength |
| `--operatorName` | String | Carrier name |
| `--batteryState` | charging, charged, discharging | Battery status |
| `--batteryLevel` | 0-100 | Battery percentage |

### simctl privacy - Grant Permissions Automatically

This is extremely useful for automated testing - grant or revoke permissions without user interaction.

```bash
# Grant permission
xcrun simctl privacy booted grant <permission> <bundle-id>

# Revoke permission
xcrun simctl privacy booted revoke <permission> <bundle-id>

# Reset permission (returns to "ask" state)
xcrun simctl privacy booted reset <permission> <bundle-id>

# Reset all permissions for an app
xcrun simctl privacy booted reset all com.example.myapp

# Reset all permissions for all apps
xcrun simctl privacy booted reset all
```

**Available Permissions:**

| Permission | Description |
|------------|-------------|
| `all` | All permissions |
| `calendar` | Calendar access |
| `contacts-limited` | Limited contacts access |
| `contacts` | Full contacts access |
| `location` | Location services |
| `location-always` | Always location access |
| `photos-add` | Add photos only |
| `photos` | Full photo library access |
| `media-library` | Media library access |
| `microphone` | Microphone access |
| `motion` | Motion and fitness data |
| `reminders` | Reminders access |
| `siri` | Siri access |

**Practical Examples:**

```bash
# Grant all permissions before running tests
xcrun simctl privacy booted grant all com.example.myapp

# Grant specific permissions for a camera app
xcrun simctl privacy booted grant camera com.example.cameraapp
xcrun simctl privacy booted grant photos com.example.cameraapp
xcrun simctl privacy booted grant microphone com.example.cameraapp

# Reset permissions to test onboarding flow
xcrun simctl privacy booted reset all com.example.myapp
```

### simctl spawn - Run Processes in Simulator

Execute commands within the simulator's environment.

```bash
# Stream device logs
xcrun simctl spawn booted log stream

# Stream logs with debug level
xcrun simctl spawn booted log stream --level=debug

# Stream logs as JSON
xcrun simctl spawn booted log stream --style=json

# Filter logs for specific app
xcrun simctl spawn booted log stream --predicate 'subsystem == "com.example.myapp"'

# Read UserDefaults
xcrun simctl spawn booted defaults read com.example.myapp

# Write UserDefaults (great for test configuration)
xcrun simctl spawn booted defaults write com.example.myapp apiBaseURL -string "https://staging.api.com"
xcrun simctl spawn booted defaults write com.example.myapp debugMode -bool YES
xcrun simctl spawn booted defaults write com.example.myapp featureFlags -dict flagA 1 flagB 0

# List all defaults domains
xcrun simctl spawn booted defaults domains

# Delete UserDefaults
xcrun simctl spawn booted defaults delete com.example.myapp

# Run launchctl commands
xcrun simctl spawn booted launchctl list
```

### Additional Useful Commands

```bash
# Add media to the simulator (photos, videos, contacts)
xcrun simctl addmedia booted ~/Desktop/test-photo.jpg
xcrun simctl addmedia booted ~/Desktop/test-video.mp4
xcrun simctl addmedia booted ~/Desktop/contacts.vcf

# Get device appearance (light/dark mode)
xcrun simctl ui booted appearance

# Set appearance
xcrun simctl ui booted appearance light
xcrun simctl ui booted appearance dark

# Trigger iCloud sync
xcrun simctl icloud_sync booted

# Pair Apple Watch with iPhone (for watchOS testing)
xcrun simctl pair <watch-UDID> <phone-UDID>

# Unpair
xcrun simctl unpair <pair-UDID>

# Check keychain operations
xcrun simctl keychain booted add-root-cert /path/to/cert.pem
xcrun simctl keychain booted add-cert /path/to/cert.pem
xcrun simctl keychain booted reset
```

### Scripting Patterns

#### Get Booted Device UDID

```bash
# Get the UDID of the currently booted device
DEVICE_UDID=$(xcrun simctl list devices booted -j | jq -r '.devices | to_entries | .[].value | .[] | select(.state == "Booted") | .udid' | head -1)
echo "Booted device: $DEVICE_UDID"
```

#### Wait for Device to Boot

```bash
wait_for_boot() {
    local device_udid=$1
    local timeout=${2:-60}
    local elapsed=0

    while [ $elapsed -lt $timeout ]; do
        state=$(xcrun simctl list devices -j | jq -r --arg udid "$device_udid" '.devices | to_entries | .[].value | .[] | select(.udid == $udid) | .state')
        if [ "$state" = "Booted" ]; then
            echo "Device booted successfully"
            return 0
        fi
        sleep 1
        elapsed=$((elapsed + 1))
    done

    echo "Timeout waiting for device to boot"
    return 1
}

# Usage
xcrun simctl boot "$DEVICE_UDID"
wait_for_boot "$DEVICE_UDID" 120
```

#### Complete Test Setup Script

```bash
#!/bin/bash
set -e

APP_PATH="./build/MyApp.app"
BUNDLE_ID="com.example.myapp"
DEVICE_NAME="iPhone 15 Pro"
RUNTIME="iOS 17.0"

# Find or create device
DEVICE_UDID=$(xcrun simctl list devices -j | jq -r --arg name "$DEVICE_NAME" '.devices | to_entries | .[].value | .[] | select(.name == $name and .isAvailable == true) | .udid' | head -1)

if [ -z "$DEVICE_UDID" ]; then
    echo "Creating device..."
    DEVICE_UDID=$(xcrun simctl create "$DEVICE_NAME" "$DEVICE_NAME" "$RUNTIME")
fi

echo "Using device: $DEVICE_UDID"

# Ensure clean state
xcrun simctl shutdown "$DEVICE_UDID" 2>/dev/null || true
xcrun simctl erase "$DEVICE_UDID"
xcrun simctl boot "$DEVICE_UDID"

# Wait for boot
sleep 5

# Grant permissions
xcrun simctl privacy "$DEVICE_UDID" grant all "$BUNDLE_ID"

# Set status bar for screenshots
xcrun simctl status_bar "$DEVICE_UDID" override --time "9:41" --batteryState charged --batteryLevel 100

# Install and launch app
xcrun simctl install "$DEVICE_UDID" "$APP_PATH"
xcrun simctl launch "$DEVICE_UDID" "$BUNDLE_ID"

echo "App launched successfully!"
```

---

## 2. xcodebuild for CI/CD

`xcodebuild` is the command-line tool for building and testing Xcode projects. It's essential for CI/CD pipelines.

### Building for Simulator

```bash
# Basic build for simulator
xcodebuild \
    -project MyApp.xcodeproj \
    -scheme MyApp \
    -sdk iphonesimulator \
    -configuration Debug \
    build

# Build with workspace (for CocoaPods/SPM)
xcodebuild \
    -workspace MyApp.xcworkspace \
    -scheme MyApp \
    -sdk iphonesimulator \
    -configuration Debug \
    build

# Build for specific destination
xcodebuild \
    -project MyApp.xcodeproj \
    -scheme MyApp \
    -destination 'platform=iOS Simulator,name=iPhone 15 Pro,OS=17.0' \
    build

# Clean before build
xcodebuild \
    -project MyApp.xcodeproj \
    -scheme MyApp \
    -sdk iphonesimulator \
    clean build

# Build with derived data path (useful for CI caching)
xcodebuild \
    -project MyApp.xcodeproj \
    -scheme MyApp \
    -sdk iphonesimulator \
    -derivedDataPath ./DerivedData \
    build

# Skip code signing for simulator builds
xcodebuild \
    -project MyApp.xcodeproj \
    -scheme MyApp \
    -sdk iphonesimulator \
    CODE_SIGN_IDENTITY="" \
    CODE_SIGNING_REQUIRED=NO \
    build
```

### Running Tests

```bash
# Run all tests
xcodebuild \
    -project MyApp.xcodeproj \
    -scheme MyApp \
    -destination 'platform=iOS Simulator,name=iPhone 15 Pro,OS=17.0' \
    test

# Run tests with result bundle (for detailed results)
xcodebuild \
    -project MyApp.xcodeproj \
    -scheme MyApp \
    -destination 'platform=iOS Simulator,name=iPhone 15 Pro,OS=17.0' \
    -resultBundlePath ./TestResults.xcresult \
    test

# Run specific test class
xcodebuild \
    -project MyApp.xcodeproj \
    -scheme MyApp \
    -destination 'platform=iOS Simulator,name=iPhone 15 Pro,OS=17.0' \
    -only-testing:MyAppTests/LoginTests \
    test

# Run specific test method
xcodebuild \
    -project MyApp.xcodeproj \
    -scheme MyApp \
    -destination 'platform=iOS Simulator,name=iPhone 15 Pro,OS=17.0' \
    -only-testing:MyAppTests/LoginTests/testSuccessfulLogin \
    test

# Skip specific tests
xcodebuild \
    -project MyApp.xcodeproj \
    -scheme MyApp \
    -destination 'platform=iOS Simulator,name=iPhone 15 Pro,OS=17.0' \
    -skip-testing:MyAppTests/SlowTests \
    test

# Test without building (use previously built product)
xcodebuild \
    -project MyApp.xcodeproj \
    -scheme MyApp \
    -destination 'platform=iOS Simulator,name=iPhone 15 Pro,OS=17.0' \
    test-without-building

# Enable code coverage
xcodebuild \
    -project MyApp.xcodeproj \
    -scheme MyApp \
    -destination 'platform=iOS Simulator,name=iPhone 15 Pro,OS=17.0' \
    -enableCodeCoverage YES \
    -resultBundlePath ./TestResults.xcresult \
    test
```

### Destination Specifiers

```bash
# By name and OS version
-destination 'platform=iOS Simulator,name=iPhone 15 Pro,OS=17.0'

# By UDID
-destination 'platform=iOS Simulator,id=<DEVICE-UDID>'

# Latest OS version
-destination 'platform=iOS Simulator,name=iPhone 15 Pro,OS=latest'

# Any available iPhone
-destination 'platform=iOS Simulator,name=iPhone 15 Pro'

# Generic simulator (for build only)
-destination 'generic/platform=iOS Simulator'

# Multiple destinations (tests run on all)
-destination 'platform=iOS Simulator,name=iPhone 15 Pro,OS=17.0' \
-destination 'platform=iOS Simulator,name=iPad Pro (12.9-inch),OS=17.0'
```

### Parallel Testing

Parallel testing runs test classes on multiple simulator clones simultaneously.

```bash
# Enable parallel testing
xcodebuild \
    -project MyApp.xcodeproj \
    -scheme MyApp \
    -destination 'platform=iOS Simulator,name=iPhone 15 Pro,OS=17.0' \
    -parallel-testing-enabled YES \
    test

# Specify maximum parallel workers
xcodebuild \
    -project MyApp.xcodeproj \
    -scheme MyApp \
    -destination 'platform=iOS Simulator,name=iPhone 15 Pro,OS=17.0' \
    -parallel-testing-enabled YES \
    -maximum-parallel-testing-workers 4 \
    test

# Use test plan for parallel configuration
xcodebuild \
    -project MyApp.xcodeproj \
    -scheme MyApp \
    -destination 'platform=iOS Simulator,name=iPhone 15 Pro,OS=17.0' \
    -testPlan ParallelTestPlan \
    test-without-building
```

**Important Notes on Parallel Testing:**

1. **Test Class Distribution**: Tests within the same Swift class run on the same simulator. Structure tests across multiple classes for better parallelization.

2. **Resource Requirements**: Each simulator clone uses 1-2GB RAM. With 4 workers, plan for 8-16GB+ RAM.

3. **Test Isolation**: Each test class must be independent - no shared state between classes.

4. **Workaround for Single Class**: To run individual tests in parallel from the same class:

```bash
xcodebuild \
    -project MyApp.xcodeproj \
    -scheme MyApp \
    -destination 'platform=iOS Simulator,name=iPhone 15 Pro,OS=17.0' \
    -only-testing:MyAppTests/LargeTestClass/testMethod1 \
    -only-testing:MyAppTests/LargeTestClass/testMethod2 \
    -only-testing:MyAppTests/LargeTestClass/testMethod3 \
    -parallel-testing-enabled YES \
    test
```

### Test Result Parsing (xcresult Bundles)

After running tests with `-resultBundlePath`, you get an `.xcresult` bundle containing detailed test results.

#### Using xcresulttool (Apple's Built-in Tool)

```bash
# Get summary in JSON format
xcrun xcresulttool get --format json --path TestResults.xcresult

# Get specific object by reference ID
xcrun xcresulttool get --format json --path TestResults.xcresult --id <REF_ID>

# Get test results summary
xcrun xcresulttool get --format json --path TestResults.xcresult | jq '.actions._values[0].actionResult.testsRef'

# Export test attachments (screenshots, etc.)
xcrun xcresulttool export --type file --path TestResults.xcresult --id <ATTACHMENT_REF> --output-path ./attachment.png
```

#### Using xcresultparser (Third-Party CLI)

```bash
# Install
brew install a7ex/tap/xcresultparser

# Generate JUnit XML (for CI systems)
xcresultparser -o junit TestResults.xcresult > test-results.xml

# Generate HTML report
xcresultparser -o html TestResults.xcresult > test-report.html

# Generate Markdown
xcresultparser -o md TestResults.xcresult > test-results.md

# Generate Cobertura coverage (for coverage tools)
xcresultparser -o cobertura TestResults.xcresult > coverage.xml

# CLI output with colors
xcresultparser -o cli TestResults.xcresult
```

#### Using xcparse (ChargePoint's Tool)

```bash
# Install
brew install chargepoint/xcparse/xcparse

# Extract screenshots
xcparse screenshots TestResults.xcresult ./screenshots/

# Extract code coverage
xcparse codecov TestResults.xcresult ./coverage/

# Extract logs
xcparse logs TestResults.xcresult ./logs/
```

### Code Coverage Extraction

#### Using xccov (Apple's Recommended Tool)

```bash
# View coverage report
xcrun xccov view --report TestResults.xcresult

# View coverage for specific file
xcrun xccov view --file /path/to/MyFile.swift TestResults.xcresult

# Export as JSON
xcrun xccov view --report --json TestResults.xcresult > coverage.json

# Get coverage for specific target
xcrun xccov view --report --target MyApp.app TestResults.xcresult
```

#### Converting to Other Formats

```bash
# Using slather for Cobertura format
gem install slather
slather coverage --cobertura-xml --output-directory ./coverage \
    --scheme MyApp \
    --workspace MyApp.xcworkspace \
    MyApp.xcodeproj

# Using xcov with fastlane
fastlane run xcov \
    workspace:"MyApp.xcworkspace" \
    scheme:"MyApp" \
    output_directory:"./coverage"
```

### CI Integration Example

```bash
#!/bin/bash
set -e

SCHEME="MyApp"
WORKSPACE="MyApp.xcworkspace"
DESTINATION="platform=iOS Simulator,name=iPhone 15 Pro,OS=17.0"
RESULT_BUNDLE="./build/TestResults.xcresult"

# Clean previous results
rm -rf "$RESULT_BUNDLE"
rm -rf ./build/DerivedData

# Build
xcodebuild \
    -workspace "$WORKSPACE" \
    -scheme "$SCHEME" \
    -destination "$DESTINATION" \
    -derivedDataPath ./build/DerivedData \
    -configuration Debug \
    CODE_SIGN_IDENTITY="" \
    CODE_SIGNING_REQUIRED=NO \
    build-for-testing

# Run tests
xcodebuild \
    -workspace "$WORKSPACE" \
    -scheme "$SCHEME" \
    -destination "$DESTINATION" \
    -derivedDataPath ./build/DerivedData \
    -resultBundlePath "$RESULT_BUNDLE" \
    -enableCodeCoverage YES \
    -parallel-testing-enabled YES \
    -maximum-parallel-testing-workers 3 \
    test-without-building

# Generate reports
xcrun xccov view --report --json "$RESULT_BUNDLE" > ./build/coverage.json
xcresultparser -o junit "$RESULT_BUNDLE" > ./build/test-results.xml

echo "Tests completed. Results at: $RESULT_BUNDLE"
```

---

## 3. XCUITest - Apple's UI Testing Framework

XCUITest is Apple's native framework for UI testing iOS, macOS, tvOS, and watchOS applications. It runs tests in a separate process from the app, simulating user interactions.

### Architecture

- **XCUIApplication**: Proxy for the app under test
- **XCUIElement**: Represents a UI element
- **XCUIElementQuery**: Finds elements in the view hierarchy
- Tests run in a separate process, communicating with the app via accessibility

### Basic Test Structure

```swift
import XCTest

class LoginTests: XCTestCase {

    let app = XCUIApplication()

    override func setUpWithError() throws {
        continueAfterFailure = false
        app.launchArguments = ["--uitesting"]
        app.launchEnvironment = ["DISABLE_ANIMATIONS": "1"]
        app.launch()
    }

    override func tearDownWithError() throws {
        app.terminate()
    }

    func testSuccessfulLogin() throws {
        // Find elements
        let usernameField = app.textFields["usernameTextField"]
        let passwordField = app.secureTextFields["passwordTextField"]
        let loginButton = app.buttons["loginButton"]

        // Interact
        usernameField.tap()
        usernameField.typeText("testuser")

        passwordField.tap()
        passwordField.typeText("password123")

        loginButton.tap()

        // Assert
        let welcomeLabel = app.staticTexts["Welcome, testuser!"]
        XCTAssertTrue(welcomeLabel.waitForExistence(timeout: 5))
    }
}
```

### XCUIApplication

```swift
// Launch app
let app = XCUIApplication()
app.launch()

// Launch with arguments
app.launchArguments = ["--reset-state", "--mock-data"]
app.launch()

// Launch with environment variables
app.launchEnvironment = [
    "API_BASE_URL": "https://mock.api.com",
    "FEATURE_FLAG_NEW_UI": "true"
]
app.launch()

// Activate already running app
app.activate()

// Terminate app
app.terminate()

// Launch another app
let safari = XCUIApplication(bundleIdentifier: "com.apple.mobilesafari")
safari.launch()

// Access Springboard (for system interactions)
let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
```

### XCUIElement and XCUIElementQuery

#### Finding Elements

```swift
// By accessibility identifier (preferred)
let button = app.buttons["submitButton"]
let textField = app.textFields["emailTextField"]

// By accessibility label
let label = app.staticTexts["Welcome"]

// By predicate
let buttons = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Submit'"))

// By index
let firstButton = app.buttons.element(boundBy: 0)

// Descendants of any type matching identifier
let element = app.descendants(matching: .any)["myIdentifier"]

// Chaining queries
let cell = app.tables.cells["userCell"]
let deleteButton = cell.buttons["Delete"]

// Using element type
let allLabels = app.staticTexts.allElementsBoundByIndex
let allButtons = app.buttons.allElementsBoundByIndex
```

#### Element Types

| Type | Description |
|------|-------------|
| `buttons` | UIButton, tappable controls |
| `staticTexts` | UILabel, text displays |
| `textFields` | UITextField, text input |
| `secureTextFields` | Password fields |
| `textViews` | UITextView, multiline text |
| `images` | UIImageView |
| `tables` | UITableView |
| `cells` | UITableViewCell |
| `collectionViews` | UICollectionView |
| `scrollViews` | UIScrollView |
| `switches` | UISwitch |
| `sliders` | UISlider |
| `pickers` | UIPickerView |
| `alerts` | UIAlertController |
| `sheets` | Action sheets |
| `navigationBars` | UINavigationBar |
| `tabBars` | UITabBar |

### Accessibility Identifiers

Setting identifiers in code is crucial for reliable test element selection.

#### UIKit

```swift
// In your view controller or view
usernameTextField.accessibilityIdentifier = "usernameTextField"
loginButton.accessibilityIdentifier = "loginButton"
welcomeLabel.accessibilityIdentifier = "welcomeLabel"
```

#### SwiftUI

```swift
// In your SwiftUI view
TextField("Username", text: $username)
    .accessibilityIdentifier("usernameTextField")

Button("Login") { login() }
    .accessibilityIdentifier("loginButton")

Text("Welcome!")
    .accessibilityIdentifier("welcomeLabel")
```

#### Best Practices

```swift
// Use an enum for identifiers to avoid typos
enum AccessibilityID: String {
    case usernameTextField
    case passwordTextField
    case loginButton
    case welcomeLabel
    case errorAlert
}

// In production code
usernameTextField.accessibilityIdentifier = AccessibilityID.usernameTextField.rawValue

// In test code
let usernameField = app.textFields[AccessibilityID.usernameTextField.rawValue]
```

### User Interactions

```swift
// Tap
element.tap()
element.doubleTap()
element.twoFingerTap()
element.tap(withNumberOfTaps: 3, numberOfTouches: 1)

// Long press
element.press(forDuration: 1.0)
element.press(forDuration: 1.0, thenDragTo: otherElement)

// Type text
textField.tap()
textField.typeText("Hello, World!")

// Clear and type
textField.tap()
textField.clearAndEnterText("New text") // Custom extension needed

// Swipe
element.swipeUp()
element.swipeDown()
element.swipeLeft()
element.swipeRight()

// Scroll
scrollView.scroll(byDeltaX: 0, deltaY: -200)

// Pinch
element.pinch(withScale: 0.5, velocity: -1) // Zoom out
element.pinch(withScale: 2.0, velocity: 1)  // Zoom in

// Rotate
element.rotate(0.5, withVelocity: 1.0)

// Drag
element.press(forDuration: 0.5, thenDragTo: targetElement)

// Coordinate-based tap
let coordinate = element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
coordinate.tap()
```

#### Useful Extensions

```swift
extension XCUIElement {
    func clearAndEnterText(_ text: String) {
        guard let stringValue = self.value as? String else {
            XCTFail("Tried to clear and enter text into a non-string value")
            return
        }

        self.tap()

        let deleteString = String(repeating: XCUIKeyboardKey.delete.rawValue, count: stringValue.count)
        self.typeText(deleteString)
        self.typeText(text)
    }

    func scrollToElement(element: XCUIElement) {
        while !element.isHittable {
            swipeUp()
        }
    }
}
```

### Handling System Alerts and Dialogs

System alerts (permissions, etc.) appear in a separate process and need special handling.

#### Using Interruption Monitor

```swift
class PermissionTests: XCTestCase {

    var interruptionMonitor: NSObjectProtocol?

    override func setUpWithError() throws {
        continueAfterFailure = false

        // Add interruption monitor BEFORE launching app
        interruptionMonitor = addUIInterruptionMonitor(withDescription: "System Alert") { alert -> Bool in
            // Handle different alert types
            if alert.buttons["Allow"].exists {
                alert.buttons["Allow"].tap()
                return true
            }
            if alert.buttons["OK"].exists {
                alert.buttons["OK"].tap()
                return true
            }
            // Note: "Don't Allow" uses a special apostrophe: ' (U+2019)
            if alert.buttons["Don\u{2019}t Allow"].exists {
                alert.buttons["Don\u{2019}t Allow"].tap()
                return true
            }
            return false
        }

        app.launch()
    }

    override func tearDownWithError() throws {
        if let monitor = interruptionMonitor {
            removeUIInterruptionMonitor(monitor)
        }
    }

    func testCameraPermission() throws {
        // Trigger the permission alert
        app.buttons["openCamera"].tap()

        // IMPORTANT: Must interact with app to trigger the monitor
        app.tap()

        // Continue with test
        XCTAssertTrue(app.images["cameraPreview"].waitForExistence(timeout: 5))
    }
}
```

#### Direct Springboard Access (iOS 13+)

```swift
func testLocationPermission() throws {
    app.buttons["requestLocation"].tap()

    // Access the system alert directly via Springboard
    let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    let allowButton = springboard.buttons["Allow While Using App"]

    if allowButton.waitForExistence(timeout: 5) {
        allowButton.tap()
    }

    // Continue with test
    XCTAssertTrue(app.staticTexts["Location: "].waitForExistence(timeout: 5))
}
```

### Waiting for Elements

#### waitForExistence (Recommended)

```swift
// Wait up to 5 seconds for element to exist
let exists = element.waitForExistence(timeout: 5)
XCTAssertTrue(exists, "Element did not appear in time")

// Or use directly in assertion
XCTAssertTrue(element.waitForExistence(timeout: 5))
```

#### XCTWaiter for Complex Conditions

```swift
// Wait for element to exist
func waitForElement(_ element: XCUIElement, timeout: TimeInterval = 10) -> Bool {
    let predicate = NSPredicate(format: "exists == true")
    let expectation = XCTNSPredicateExpectation(predicate: predicate, object: element)
    let result = XCTWaiter().wait(for: [expectation], timeout: timeout)
    return result == .completed
}

// Wait for element to disappear
func waitForElementToDisappear(_ element: XCUIElement, timeout: TimeInterval = 10) -> Bool {
    let predicate = NSPredicate(format: "exists == false")
    let expectation = XCTNSPredicateExpectation(predicate: predicate, object: element)
    let result = XCTWaiter().wait(for: [expectation], timeout: timeout)
    return result == .completed
}

// Wait for element to be hittable (visible and not blocked)
func waitForElementToBeHittable(_ element: XCUIElement, timeout: TimeInterval = 10) -> Bool {
    let predicate = NSPredicate(format: "isHittable == true")
    let expectation = XCTNSPredicateExpectation(predicate: predicate, object: element)
    let result = XCTWaiter().wait(for: [expectation], timeout: timeout)
    return result == .completed
}

// Wait for multiple conditions
func testComplexWait() throws {
    let loadingIndicator = app.activityIndicators["loadingIndicator"]
    let content = app.staticTexts["contentLabel"]

    // Wait for loading to disappear AND content to appear
    let loadingGone = XCTNSPredicateExpectation(
        predicate: NSPredicate(format: "exists == false"),
        object: loadingIndicator
    )
    let contentAppears = XCTNSPredicateExpectation(
        predicate: NSPredicate(format: "exists == true"),
        object: content
    )

    let result = XCTWaiter().wait(for: [loadingGone, contentAppears], timeout: 30)
    XCTAssertEqual(result, .completed)
}
```

#### XCTWaiter Results

| Result | Meaning |
|--------|---------|
| `.completed` | All expectations fulfilled |
| `.timedOut` | Timeout before completion |
| `.incorrectOrder` | Expectations fulfilled in wrong order |
| `.invertedFulfillment` | Inverted expectation was fulfilled |
| `.interrupted` | Wait was interrupted |

### Screenshots and Attachments

```swift
func testWithScreenshot() throws {
    // Take screenshot
    let screenshot = app.screenshot()

    // Attach to test results
    let attachment = XCTAttachment(screenshot: screenshot)
    attachment.name = "Login Screen"
    attachment.lifetime = .keepAlways // or .deleteOnSuccess
    add(attachment)

    // Take screenshot of specific element
    let elementScreenshot = app.buttons["submitButton"].screenshot()
    let elementAttachment = XCTAttachment(screenshot: elementScreenshot)
    elementAttachment.name = "Submit Button"
    add(elementAttachment)
}

// Automatic screenshot on failure (in test setup)
override func setUpWithError() throws {
    continueAfterFailure = false

    // This is enabled by default, but you can configure it
    // in the test plan or scheme settings
}
```

### Performance Testing

```swift
func testScrollPerformance() throws {
    let table = app.tables["mainTable"]

    measure(metrics: [XCTClockMetric(), XCTCPUMetric(), XCTMemoryMetric()]) {
        table.swipeUp()
        table.swipeDown()
    }
}

func testLaunchPerformance() throws {
    measure(metrics: [XCTApplicationLaunchMetric()]) {
        app.launch()
    }
}
```

### Limitations and Pain Points

1. **Flakiness**: Tests can be flaky due to timing issues, animations, and async operations
2. **Slow Execution**: UI tests are slower than unit tests
3. **Limited Access**: Can't access app internals (data, state) directly
4. **System Dialogs**: Handling system alerts can be tricky
5. **Simulator Only for CI**: Real device testing requires additional setup
6. **Debugging**: Harder to debug than unit tests
7. **Maintenance**: UI changes often break tests
8. **No Cross-Platform**: iOS only (unlike Appium)

### Best Practices

```swift
// 1. Use accessibility identifiers consistently
// 2. Keep tests independent and isolated
// 3. Use page object pattern for maintainability

class LoginPage {
    let app: XCUIApplication

    init(app: XCUIApplication) {
        self.app = app
    }

    var usernameField: XCUIElement { app.textFields["usernameTextField"] }
    var passwordField: XCUIElement { app.secureTextFields["passwordTextField"] }
    var loginButton: XCUIElement { app.buttons["loginButton"] }
    var errorLabel: XCUIElement { app.staticTexts["errorLabel"] }

    func login(username: String, password: String) {
        usernameField.tap()
        usernameField.typeText(username)
        passwordField.tap()
        passwordField.typeText(password)
        loginButton.tap()
    }

    func assertErrorMessage(_ message: String) {
        XCTAssertTrue(errorLabel.waitForExistence(timeout: 5))
        XCTAssertEqual(errorLabel.label, message)
    }
}

// In test
func testInvalidLogin() throws {
    let loginPage = LoginPage(app: app)
    loginPage.login(username: "invalid", password: "wrong")
    loginPage.assertErrorMessage("Invalid credentials")
}
```

---

## 4. Maestro - Modern Mobile UI Testing

Maestro is an open-source, YAML-based mobile UI testing framework that aims to be simpler and more reliable than traditional approaches.

### What is Maestro and Why Use It?

**Key Benefits:**
- **Simple YAML syntax**: No programming required
- **Built-in synchronization**: Automatically waits for elements
- **Cross-platform**: Works on iOS and Android
- **Fast iteration**: Continuous mode for development
- **Tolerant matching**: Handles minor UI changes gracefully

### Installation

```bash
# macOS
curl -Ls "https://get.maestro.mobile.dev" | bash

# Verify installation
maestro --version

# Requirements:
# - Xcode (for iOS)
# - A running simulator
```

### Basic Flow Structure

Create a YAML file (e.g., `login_flow.yaml`):

```yaml
# App identifier (bundle ID for iOS)
appId: com.example.myapp
---
# Flow steps
- launchApp
- tapOn: "Username"
- inputText: "testuser@example.com"
- tapOn: "Password"
- inputText: "password123"
- tapOn: "Login"
- assertVisible: "Welcome, testuser!"
```

### Running Flows

```bash
# Run a single flow
maestro test login_flow.yaml

# Run all flows in a directory
maestro test flows/

# Run on specific device
maestro test --device "iPhone 15 Pro" login_flow.yaml

# Run with specific locale
maestro start-device --platform ios --device-locale en_GB --os-version=17
maestro test login_flow.yaml

# Continuous mode (re-runs on file changes)
maestro test --continuous login_flow.yaml
```

### Command Reference

#### App Lifecycle

```yaml
# Launch app
- launchApp

# Launch with clear state
- launchApp:
    clearState: true

# Launch with arguments
- launchApp:
    arguments:
      - "--uitesting"
      - "--reset"

# Stop app
- stopApp

# Clear app state without launching
- clearState
```

#### Tap Commands

```yaml
# Tap by text
- tapOn: "Login"

# Tap by accessibility ID
- tapOn:
    id: "loginButton"

# Tap by point (percentage)
- tapOn:
    point: "50%,50%"  # Center of screen

# Tap by point (pixels)
- tapOn:
    point: "100,200"

# Tap with index (multiple matches)
- tapOn:
    text: "Item"
    index: 2  # Third matching element (0-indexed)

# Long press
- longPressOn: "Delete"
- longPressOn:
    text: "Item"
    duration: 2000  # milliseconds

# Double tap
- doubleTapOn: "Image"
```

#### Text Input

```yaml
# Type text into focused field
- inputText: "Hello World"

# Tap field then type
- tapOn: "Email"
- inputText: "user@example.com"

# Type with special characters
- inputText: "Password!@#$%"

# Clear text and type
- tapOn: "Search"
- eraseText: 20  # Erase 20 characters
- inputText: "new search"

# Random text for testing
- inputRandomText:
    length: 10

# Random email
- inputRandomEmail

# Random number
- inputRandomNumber:
    length: 6
```

#### Assertions

```yaml
# Assert element is visible
- assertVisible: "Welcome"

# Assert with timeout
- assertVisible:
    text: "Loading complete"
    timeout: 10000  # 10 seconds

# Assert not visible
- assertNotVisible: "Error"

# Assert with ID
- assertVisible:
    id: "successBanner"

# Assert with regex
- assertVisible: "Order #[0-9]+"

# Assert true/false
- assertTrue: ${isLoggedIn}
- assertFalse: ${hasError}
```

#### Scrolling

```yaml
# Scroll down
- scroll

# Scroll in direction
- scrollUntilVisible:
    element: "Load More"
    direction: DOWN
    timeout: 30000

# Scroll with speed
- scroll:
    direction: DOWN
    speed: 50  # percentage of default speed
```

#### Swipe

```yaml
# Swipe in direction
- swipe:
    direction: LEFT
    duration: 500

# Swipe from point to point
- swipe:
    start: "90%,50%"
    end: "10%,50%"

# Swipe on element
- swipe:
    direction: LEFT
    element: "Card"
```

#### Wait Commands

```yaml
# Wait for time
- wait: 2000  # 2 seconds

# Extended wait for element
- extendedWaitUntil:
    visible: "Data Loaded"
    timeout: 60000  # 1 minute

# Wait until not visible
- extendedWaitUntil:
    notVisible: "Loading..."
    timeout: 30000
```

#### Clipboard Operations

```yaml
# Copy text from element
- copyTextFrom: "Share Code"

# Assert copied text
- assertVisible: ${maestro.copiedText}

# Use copied text
- tapOn: "Paste Field"
- inputText: ${maestro.copiedText}
```

#### Screenshots

```yaml
# Take screenshot
- takeScreenshot: "login_screen"

# Screenshots are saved to specified output directory
```

#### Conditional Logic

```yaml
# Run commands conditionally
- runFlow:
    when:
      visible: "Accept Cookies"
    commands:
      - tapOn: "Accept All"

# Skip if element exists
- runFlow:
    when:
      notVisible: "Welcome Back"
    commands:
      - tapOn: "Sign In"
      - inputText: "user@example.com"
```

#### Sub-flows

```yaml
# login_flow.yaml
appId: com.example.myapp
---
- launchApp
- runFlow: flows/login_steps.yaml
- assertVisible: "Dashboard"
```

```yaml
# flows/login_steps.yaml (no appId needed)
- tapOn: "Email"
- inputText: ${EMAIL}
- tapOn: "Password"
- inputText: ${PASSWORD}
- tapOn: "Login"
```

#### Environment Variables

```yaml
appId: com.example.myapp
env:
  EMAIL: test@example.com
  PASSWORD: testpass123
  API_URL: https://api.example.com
---
- launchApp
- tapOn: "Email"
- inputText: ${EMAIL}
- tapOn: "Password"
- inputText: ${PASSWORD}
```

```bash
# Override from command line
maestro test -e EMAIL=override@example.com login_flow.yaml
```

### Selectors

Maestro uses flexible selectors to find elements:

```yaml
# By text (exact match)
- tapOn: "Submit"

# By text (contains)
- tapOn:
    text: "Submit"
    contains: true

# By accessibility ID
- tapOn:
    id: "submitButton"

# By ID with regex
- tapOn:
    id: ".*_button"

# By index (for multiple matches)
- tapOn:
    text: "Item"
    index: 0  # First match

# Relative to another element
- tapOn:
    below: "Email"
    text: "Password"

- tapOn:
    above: "Submit"
    id: "checkbox"
```

### Maestro Studio

Maestro Studio is a visual tool for building flows:

```bash
# Launch Maestro Studio
maestro studio

# Opens browser interface at http://localhost:9999
# - See device screen
# - Click to generate selectors
# - Build flows visually
```

### CI Integration

```yaml
# .github/workflows/maestro.yml
name: Maestro Tests

on: [push, pull_request]

jobs:
  test:
    runs-on: macos-latest
    steps:
      - uses: actions/checkout@v4

      - name: Install Maestro
        run: curl -Ls "https://get.maestro.mobile.dev" | bash

      - name: Boot Simulator
        run: |
          xcrun simctl boot "iPhone 15 Pro"

      - name: Build App
        run: |
          xcodebuild -project MyApp.xcodeproj \
            -scheme MyApp \
            -destination 'platform=iOS Simulator,name=iPhone 15 Pro' \
            build

      - name: Install App
        run: |
          xcrun simctl install booted ./build/MyApp.app

      - name: Run Maestro Tests
        run: |
          export PATH="$PATH:$HOME/.maestro/bin"
          maestro test flows/

      - name: Upload Results
        if: always()
        uses: actions/upload-artifact@v3
        with:
          name: maestro-results
          path: ~/.maestro/tests/
```

### Parallel Testing (v1.37.0+)

```bash
# Run tests in parallel across devices
maestro test --shards 4 flows/

# The shards flag splits the test suite across
# multiple connected devices/simulators
```

### Comparison: Maestro vs XCUITest

| Aspect | Maestro | XCUITest |
|--------|---------|----------|
| **Language** | YAML | Swift |
| **Learning Curve** | Low | Medium-High |
| **Setup Time** | Minutes | Hours |
| **Synchronization** | Automatic | Manual |
| **Cross-Platform** | Yes (iOS, Android) | iOS only |
| **Debugging** | Basic | Full Xcode |
| **Flexibility** | Limited | Full |
| **Speed** | Fast | Slower |
| **Maintenance** | Easy | More work |
| **CI Integration** | Easy | Standard |

### When to Use Maestro vs XCUITest

**Use Maestro when:**
- You need quick, simple UI tests
- Cross-platform testing (iOS + Android)
- QA team without Swift experience
- Rapid prototyping of test flows
- Smoke tests and basic regression

**Use XCUITest when:**
- Complex test scenarios
- Need access to app internals
- Performance testing required
- Tight integration with Xcode
- Need full debugging capabilities
- Custom framework/page objects

### Limitations

1. **No real iOS device support**: Simulator only (as of 2025)
2. **Limited programmatic control**: YAML-only, no Swift/code
3. **Debugging**: Less powerful than XCUITest
4. **Complex scenarios**: May need workarounds
5. **Ecosystem**: Smaller than XCUITest

---

## 5. fastlane

fastlane is a Ruby-based automation tool for iOS and Android development. It provides actions for building, testing, and deploying apps.

### Installation

```bash
# Using RubyGems
gem install fastlane

# Using Homebrew
brew install fastlane

# Initialize in project
cd /path/to/project
fastlane init
```

### Core Actions for Testing

#### scan - Running Tests

```ruby
# Fastfile
lane :test do
  scan(
    project: "MyApp.xcodeproj",
    scheme: "MyApp",
    device: "iPhone 15 Pro",
    clean: true
  )
end
```

**Full Options:**

```ruby
scan(
  # Project settings
  workspace: "MyApp.xcworkspace",  # or project:
  scheme: "MyApp",
  configuration: "Debug",

  # Destination
  device: "iPhone 15 Pro",
  devices: ["iPhone 15 Pro", "iPad Pro (12.9-inch)"],

  # Output
  output_directory: "./test_results",
  output_types: "html,junit",
  result_bundle: true,

  # Code coverage
  code_coverage: true,

  # Parallel testing
  parallel_testing: true,
  concurrent_workers: 4,

  # Test selection
  only_testing: ["MyAppTests/LoginTests"],
  skip_testing: ["MyAppTests/SlowTests"],

  # Other options
  clean: true,
  skip_build: false,
  fail_build: true,  # Fail if tests fail

  # Derived data
  derived_data_path: "./DerivedData",

  # Build settings
  xcargs: "CODE_SIGN_IDENTITY='' CODE_SIGNING_REQUIRED=NO"
)
```

#### snapshot - Automated Screenshots

```ruby
# Snapfile
devices([
  "iPhone 15 Pro Max",
  "iPhone 15",
  "iPhone SE (3rd generation)",
  "iPad Pro (12.9-inch) (6th generation)"
])

languages([
  "en-US",
  "de-DE",
  "ja",
  "es-ES"
])

scheme("MyAppUITests")
output_directory("./screenshots")

clear_previous_screenshots(true)
override_status_bar(true)

# In Fastfile
lane :screenshots do
  snapshot
end
```

**In your UI tests:**

```swift
import XCTest

class ScreenshotTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        setupSnapshot(app)  // fastlane helper
        app.launch()
    }

    func testScreenshots() {
        snapshot("01-LoginScreen")

        app.textFields["email"].tap()
        app.textFields["email"].typeText("test@example.com")
        snapshot("02-EmailEntered")

        app.buttons["Login"].tap()
        snapshot("03-Dashboard")
    }
}
```

#### gym - Building Apps

```ruby
# Build for simulator
gym(
  project: "MyApp.xcodeproj",
  scheme: "MyApp",
  configuration: "Debug",
  sdk: "iphonesimulator",
  skip_codesigning: true,
  output_directory: "./build",
  output_name: "MyApp"
)

# Build for App Store
gym(
  workspace: "MyApp.xcworkspace",
  scheme: "MyApp",
  configuration: "Release",
  export_method: "app-store",
  output_directory: "./build"
)
```

### Complete Fastfile Example

```ruby
# Fastfile
default_platform(:ios)

platform :ios do

  desc "Run all tests"
  lane :test do
    # Boot simulator
    sh "xcrun simctl boot 'iPhone 15 Pro' || true"

    scan(
      workspace: "MyApp.xcworkspace",
      scheme: "MyApp",
      device: "iPhone 15 Pro",
      code_coverage: true,
      output_directory: "./fastlane/test_output",
      result_bundle: true
    )
  end

  desc "Run UI tests"
  lane :ui_test do
    scan(
      workspace: "MyApp.xcworkspace",
      scheme: "MyAppUITests",
      device: "iPhone 15 Pro",
      only_testing: "MyAppUITests"
    )
  end

  desc "Run tests in parallel"
  lane :parallel_test do
    scan(
      workspace: "MyApp.xcworkspace",
      scheme: "MyApp",
      device: "iPhone 15 Pro",
      parallel_testing: true,
      concurrent_workers: 4
    )
  end

  desc "Generate screenshots"
  lane :screenshots do
    snapshot(
      scheme: "MyAppUITests",
      devices: ["iPhone 15 Pro Max", "iPhone SE (3rd generation)"],
      languages: ["en-US", "de-DE"],
      output_directory: "./fastlane/screenshots"
    )
  end

  desc "Build and test"
  lane :ci do
    # Build
    gym(
      workspace: "MyApp.xcworkspace",
      scheme: "MyApp",
      configuration: "Debug",
      sdk: "iphonesimulator",
      skip_codesigning: true,
      derived_data_path: "./DerivedData"
    )

    # Test
    scan(
      workspace: "MyApp.xcworkspace",
      scheme: "MyApp",
      device: "iPhone 15 Pro",
      code_coverage: true,
      derived_data_path: "./DerivedData",
      skip_build: true  # Use already built app
    )

    # Coverage report
    xcov(
      workspace: "MyApp.xcworkspace",
      scheme: "MyApp",
      output_directory: "./fastlane/coverage"
    )
  end

  desc "Full CI pipeline"
  lane :full_ci do
    ci
    screenshots
  end

end
```

### xcov - Code Coverage

```ruby
# In Fastfile
lane :coverage do
  scan(
    workspace: "MyApp.xcworkspace",
    scheme: "MyApp",
    code_coverage: true
  )

  xcov(
    workspace: "MyApp.xcworkspace",
    scheme: "MyApp",
    output_directory: "./coverage",
    html_report: true,
    json_report: true,
    minimum_coverage_percentage: 70.0
  )
end
```

### Running fastlane

```bash
# Run a lane
fastlane test
fastlane ci
fastlane screenshots

# Run with options
fastlane test device:"iPhone 15"

# List available lanes
fastlane lanes

# Get help for an action
fastlane action scan
fastlane action snapshot
```

---

## 6. Other Tools

### Appium

Appium is a cross-platform automation framework supporting iOS, Android, and web apps.

#### Setup

```bash
# Install Appium
npm install -g appium

# Install XCUITest driver
appium driver install xcuitest

# Start Appium server
appium
```

#### Capabilities for iOS Simulator

```python
# Python example
from appium import webdriver
from appium.options.ios import XCUITestOptions

options = XCUITestOptions()
options.platform_name = "iOS"
options.platform_version = "17.0"
options.device_name = "iPhone 15 Pro"
options.automation_name = "XCUITest"
options.app = "/path/to/MyApp.app"
# or for installed app:
# options.bundle_id = "com.example.myapp"

driver = webdriver.Remote("http://localhost:4723", options=options)

# Find and interact with elements
username = driver.find_element("accessibility id", "usernameTextField")
username.send_keys("testuser")

login_button = driver.find_element("accessibility id", "loginButton")
login_button.click()

driver.quit()
```

#### Key Differences from XCUITest

- **Language Agnostic**: Write tests in Python, Java, JavaScript, Ruby, etc.
- **Cross-Platform**: Same API for iOS and Android
- **Inspector Tool**: Appium Inspector for element discovery
- **Slower**: External communication adds overhead
- **More Setup**: Requires Appium server, WebDriverAgent

### Detox (React Native)

Detox is designed specifically for React Native apps.

#### Installation

```bash
# Install CLI
npm install -g detox-cli

# Add to project
npm install detox --save-dev

# iOS dependencies
brew tap wix/brew
brew install applesimutils
```

#### Configuration

```javascript
// .detoxrc.js
module.exports = {
  testRunner: {
    args: {
      '$0': 'jest',
      config: 'e2e/jest.config.js'
    },
    jest: {
      setupTimeout: 120000
    }
  },
  apps: {
    'ios.debug': {
      type: 'ios.app',
      binaryPath: 'ios/build/Build/Products/Debug-iphonesimulator/MyApp.app',
      build: 'xcodebuild -workspace ios/MyApp.xcworkspace -scheme MyApp -configuration Debug -sdk iphonesimulator -derivedDataPath ios/build'
    }
  },
  devices: {
    simulator: {
      type: 'ios.simulator',
      device: {
        type: 'iPhone 15 Pro'
      }
    }
  },
  configurations: {
    'ios.sim.debug': {
      device: 'simulator',
      app: 'ios.debug'
    }
  }
};
```

#### Writing Tests

```javascript
// e2e/login.test.js
describe('Login Flow', () => {
  beforeAll(async () => {
    await device.launchApp();
  });

  beforeEach(async () => {
    await device.reloadReactNative();
  });

  it('should login successfully', async () => {
    await element(by.id('usernameInput')).typeText('testuser');
    await element(by.id('passwordInput')).typeText('password123');
    await element(by.id('loginButton')).tap();

    await expect(element(by.text('Welcome!'))).toBeVisible();
  });
});
```

#### Running Tests

```bash
# Build app
detox build --configuration ios.sim.debug

# Run tests
detox test --configuration ios.sim.debug
```

### EarlGrey (Google)

EarlGrey is Google's iOS UI testing framework with advanced synchronization.

**Note:** EarlGrey 1.0 is deprecated. Use EarlGrey 2.0 which integrates with XCUITest.

#### Installation

```ruby
# Podfile
target 'MyAppUITests' do
  pod 'EarlGreyTest'
end
```

#### Usage

```swift
import EarlGrey

class LoginTests: XCTestCase {
    func testLogin() {
        // EarlGrey automatically synchronizes with app
        EarlGrey.selectElement(with: grey_accessibilityID("usernameTextField"))
            .perform(grey_typeText("testuser"))

        EarlGrey.selectElement(with: grey_accessibilityID("passwordTextField"))
            .perform(grey_typeText("password123"))

        EarlGrey.selectElement(with: grey_accessibilityID("loginButton"))
            .perform(grey_tap())

        EarlGrey.selectElement(with: grey_text("Welcome!"))
            .assert(grey_sufficientlyVisible())
    }
}
```

#### Key Features

- **Synchronization**: Waits for network, animations, main thread
- **Grey-box**: Access to app internals
- **Used by Google**: Battle-tested on YouTube, Calendar, etc.

### swift-snapshot-testing (Point-Free)

Snapshot testing for UI regression detection.

#### Installation

```swift
// Package.swift
dependencies: [
    .package(url: "https://github.com/pointfreeco/swift-snapshot-testing", from: "1.12.0")
]
```

#### Usage

```swift
import XCTest
import SnapshotTesting

class SnapshotTests: XCTestCase {
    func testLoginView() {
        let view = LoginView()

        // Snapshot as image
        assertSnapshot(matching: view, as: .image)

        // Snapshot with specific device
        assertSnapshot(matching: view, as: .image(on: .iPhone13Pro))

        // Snapshot with traits (dark mode, etc.)
        assertSnapshot(matching: view, as: .image(traits: .init(userInterfaceStyle: .dark)))
    }

    func testViewController() {
        let vc = LoginViewController()

        assertSnapshot(matching: vc, as: .image(on: .iPhone13Pro))
    }

    func testViewHierarchy() {
        let view = ComplexView()

        // Text representation of view hierarchy
        assertSnapshot(matching: view, as: .recursiveDescription)
    }
}
```

#### First Run

On first run, snapshots are recorded as reference images. Subsequent runs compare against these references.

```bash
# Record new snapshots
record=true swift test  # Set via environment

# Or in code
isRecording = true
```

### Percy/Chromatic Equivalents

For visual regression testing with cloud storage and review:

1. **Emerge Tools** - iOS-specific visual diffing
2. **Applitools Eyes** - AI-powered visual testing
3. **Percy (BrowserStack)** - Cross-platform visual testing

---

## 7. Automation Without Xcode Open

### Headless Testing

iOS simulators can run without the Simulator.app GUI open.

```bash
# Boot simulator (runs headlessly)
xcrun simctl boot "iPhone 15 Pro"

# The simulator runs in background - no GUI needed

# Run tests
xcodebuild test \
    -project MyApp.xcodeproj \
    -scheme MyApp \
    -destination 'platform=iOS Simulator,name=iPhone 15 Pro' \
    -quiet

# Shutdown when done
xcrun simctl shutdown "iPhone 15 Pro"
```

### GitHub Actions Configuration

```yaml
# .github/workflows/test.yml
name: iOS Tests

on:
  push:
    branches: [main]
  pull_request:
    branches: [main]

jobs:
  test:
    runs-on: macos-14  # M1 macOS runner

    steps:
      - uses: actions/checkout@v4

      - name: Select Xcode
        run: sudo xcode-select -s /Applications/Xcode_15.2.app

      - name: Show Xcode version
        run: xcodebuild -version

      - name: List simulators
        run: xcrun simctl list devices available

      - name: Cache DerivedData
        uses: actions/cache@v4
        with:
          path: DerivedData
          key: ${{ runner.os }}-derived-data-${{ hashFiles('**/*.xcodeproj/project.pbxproj') }}
          restore-keys: |
            ${{ runner.os }}-derived-data-

      - name: Build
        run: |
          xcodebuild build-for-testing \
            -project MyApp.xcodeproj \
            -scheme MyApp \
            -destination 'platform=iOS Simulator,name=iPhone 15 Pro,OS=17.2' \
            -derivedDataPath DerivedData \
            CODE_SIGN_IDENTITY="" \
            CODE_SIGNING_REQUIRED=NO

      - name: Test
        run: |
          xcodebuild test-without-building \
            -project MyApp.xcodeproj \
            -scheme MyApp \
            -destination 'platform=iOS Simulator,name=iPhone 15 Pro,OS=17.2' \
            -derivedDataPath DerivedData \
            -resultBundlePath TestResults.xcresult \
            -parallel-testing-enabled YES

      - name: Upload test results
        if: always()
        uses: actions/upload-artifact@v4
        with:
          name: test-results
          path: TestResults.xcresult
```

### CircleCI Configuration

```yaml
# .circleci/config.yml
version: 2.1

orbs:
  macos: circleci/macos@2

jobs:
  test:
    macos:
      xcode: "15.2.0"  # Specify Xcode version
    resource_class: macos.m1.medium.gen1  # M1 runner

    steps:
      - checkout

      - restore_cache:
          keys:
            - derived-data-{{ checksum "MyApp.xcodeproj/project.pbxproj" }}
            - derived-data-

      - run:
          name: Build
          command: |
            xcodebuild build-for-testing \
              -project MyApp.xcodeproj \
              -scheme MyApp \
              -destination 'platform=iOS Simulator,name=iPhone 15 Pro' \
              -derivedDataPath DerivedData

      - save_cache:
          paths:
            - DerivedData
          key: derived-data-{{ checksum "MyApp.xcodeproj/project.pbxproj" }}

      - run:
          name: Run Tests
          command: |
            xcodebuild test-without-building \
              -project MyApp.xcodeproj \
              -scheme MyApp \
              -destination 'platform=iOS Simulator,name=iPhone 15 Pro' \
              -derivedDataPath DerivedData \
              -resultBundlePath TestResults.xcresult

      - store_test_results:
          path: TestResults.xcresult

      - store_artifacts:
          path: TestResults.xcresult

workflows:
  test:
    jobs:
      - test
```

### Docker Limitations

**iOS simulators cannot run in Docker.** This is because:

1. macOS is required to run iOS simulators
2. macOS cannot legally run in Docker (Apple's EULA)
3. iOS simulators require macOS frameworks

**Solutions:**
- Use macOS-based CI (GitHub Actions, CircleCI, Bitrise)
- Self-hosted Mac mini runners
- Cloud Mac services (MacStadium, AWS EC2 Mac)

### Self-Hosted Runners

For cost savings on high-volume CI:

```bash
# On your Mac mini/Mac Studio
# Download runner from GitHub/CircleCI

# GitHub Actions self-hosted runner
./config.sh --url https://github.com/YOUR_ORG/YOUR_REPO --token YOUR_TOKEN
./run.sh

# Multiple runners on one machine (for parallel jobs)
# Create separate directories for each runner
mkdir runner1 runner2 runner3
# Configure each separately
```

**Performance Tips:**
- Use M1/M2/M3 Macs for faster builds
- SSD storage is essential
- 16GB+ RAM for parallel testing
- Run 3-5 runners per machine depending on test complexity

### Caching Strategies

```yaml
# DerivedData caching (most impactful)
- uses: actions/cache@v4
  with:
    path: |
      DerivedData
      ~/Library/Developer/Xcode/DerivedData
    key: derived-${{ hashFiles('**/*.pbxproj', '**/Package.resolved') }}

# SPM cache
- uses: actions/cache@v4
  with:
    path: ~/Library/Developer/Xcode/DerivedData/*/SourcePackages
    key: spm-${{ hashFiles('**/Package.resolved') }}

# CocoaPods cache
- uses: actions/cache@v4
  with:
    path: Pods
    key: pods-${{ hashFiles('**/Podfile.lock') }}
```

---

## 8. Practical Automation Scripts

### Complete Test Automation Script

```bash
#!/bin/bash
# run_tests.sh - Full test automation

set -e  # Exit on error

# Configuration
PROJECT="MyApp.xcodeproj"
SCHEME="MyApp"
DEVICE_NAME="iPhone 15 Pro"
RUNTIME="17.0"
APP_BUNDLE_ID="com.example.myapp"
RESULTS_DIR="./test-results"
DERIVED_DATA="./DerivedData"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

log_info() { echo -e "${GREEN}[INFO]${NC} $1"; }
log_warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }

# Create results directory
mkdir -p "$RESULTS_DIR"

# Find device UDID
log_info "Finding device..."
DEVICE_UDID=$(xcrun simctl list devices -j | \
    jq -r --arg name "$DEVICE_NAME" --arg runtime "$RUNTIME" \
    '.devices | to_entries | .[] | select(.key | contains($runtime)) | .value[] | select(.name == $name and .isAvailable == true) | .udid' | head -1)

if [ -z "$DEVICE_UDID" ]; then
    log_error "Device not found: $DEVICE_NAME (iOS $RUNTIME)"
    exit 1
fi
log_info "Using device: $DEVICE_UDID"

# Shutdown any running simulator
log_info "Cleaning up simulators..."
xcrun simctl shutdown all 2>/dev/null || true

# Erase and boot simulator
log_info "Preparing simulator..."
xcrun simctl erase "$DEVICE_UDID"
xcrun simctl boot "$DEVICE_UDID"

# Wait for boot
log_info "Waiting for simulator to boot..."
sleep 10

# Grant permissions
log_info "Granting permissions..."
xcrun simctl privacy "$DEVICE_UDID" grant all "$APP_BUNDLE_ID"

# Set status bar for consistent screenshots
log_info "Setting status bar..."
xcrun simctl status_bar "$DEVICE_UDID" override \
    --time "9:41" \
    --batteryState charged \
    --batteryLevel 100 \
    --cellularBars 4 \
    --wifiBars 3

# Build
log_info "Building..."
xcodebuild build-for-testing \
    -project "$PROJECT" \
    -scheme "$SCHEME" \
    -destination "platform=iOS Simulator,id=$DEVICE_UDID" \
    -derivedDataPath "$DERIVED_DATA" \
    -quiet \
    CODE_SIGN_IDENTITY="" \
    CODE_SIGNING_REQUIRED=NO

# Run tests
log_info "Running tests..."
RESULT_BUNDLE="$RESULTS_DIR/TestResults.xcresult"
rm -rf "$RESULT_BUNDLE"

set +e  # Don't exit on test failure
xcodebuild test-without-building \
    -project "$PROJECT" \
    -scheme "$SCHEME" \
    -destination "platform=iOS Simulator,id=$DEVICE_UDID" \
    -derivedDataPath "$DERIVED_DATA" \
    -resultBundlePath "$RESULT_BUNDLE" \
    -enableCodeCoverage YES \
    -parallel-testing-enabled YES
TEST_EXIT_CODE=$?
set -e

# Generate reports
log_info "Generating reports..."
if command -v xcresultparser &> /dev/null; then
    xcresultparser -o junit "$RESULT_BUNDLE" > "$RESULTS_DIR/junit.xml"
    xcresultparser -o html "$RESULT_BUNDLE" > "$RESULTS_DIR/report.html"
fi

# Generate coverage report
log_info "Generating coverage report..."
xcrun xccov view --report --json "$RESULT_BUNDLE" > "$RESULTS_DIR/coverage.json"

# Cleanup
log_info "Cleaning up..."
xcrun simctl shutdown "$DEVICE_UDID"
xcrun simctl status_bar "$DEVICE_UDID" clear

# Summary
if [ $TEST_EXIT_CODE -eq 0 ]; then
    log_info "Tests PASSED"
else
    log_error "Tests FAILED"
fi

log_info "Results saved to: $RESULTS_DIR"
exit $TEST_EXIT_CODE
```

### Screenshot Automation Script

```bash
#!/bin/bash
# capture_screenshots.sh - Automated screenshot capture

set -e

APP_PATH="./Build/MyApp.app"
BUNDLE_ID="com.example.myapp"
DEVICE_NAME="iPhone 15 Pro"
OUTPUT_DIR="./screenshots"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)

mkdir -p "$OUTPUT_DIR"

# Get device UDID
DEVICE_UDID=$(xcrun simctl list devices booted -j | \
    jq -r '.devices | to_entries | .[].value | .[] | select(.state == "Booted") | .udid' | head -1)

if [ -z "$DEVICE_UDID" ]; then
    echo "No booted simulator found. Booting..."
    DEVICE_UDID=$(xcrun simctl list devices -j | \
        jq -r --arg name "$DEVICE_NAME" '.devices | to_entries | .[].value | .[] | select(.name == $name and .isAvailable == true) | .udid' | head -1)
    xcrun simctl boot "$DEVICE_UDID"
    sleep 10
fi

# Set clean status bar
xcrun simctl status_bar "$DEVICE_UDID" override \
    --time "9:41" \
    --batteryState charged \
    --batteryLevel 100

# Install and launch app
xcrun simctl install "$DEVICE_UDID" "$APP_PATH"
xcrun simctl launch "$DEVICE_UDID" "$BUNDLE_ID"
sleep 3

# Capture screenshots
take_screenshot() {
    local name=$1
    local filename="$OUTPUT_DIR/${name}_${TIMESTAMP}.png"
    xcrun simctl io "$DEVICE_UDID" screenshot "$filename"
    echo "Captured: $filename"
}

# Example: Capture different screens
# You would need to navigate to each screen (via deep links, app arguments, etc.)

take_screenshot "01_launch"

# Open specific URL/deep link
xcrun simctl openurl "$DEVICE_UDID" "myapp://login"
sleep 2
take_screenshot "02_login"

xcrun simctl openurl "$DEVICE_UDID" "myapp://dashboard"
sleep 2
take_screenshot "03_dashboard"

xcrun simctl openurl "$DEVICE_UDID" "myapp://settings"
sleep 2
take_screenshot "04_settings"

# Dark mode screenshot
xcrun simctl ui "$DEVICE_UDID" appearance dark
sleep 1
take_screenshot "05_settings_dark"

# Reset
xcrun simctl ui "$DEVICE_UDID" appearance light
xcrun simctl status_bar "$DEVICE_UDID" clear

echo "Screenshots saved to: $OUTPUT_DIR"
```

### Video Recording Script

```bash
#!/bin/bash
# record_test_run.sh - Record video of test execution

set -e

OUTPUT_DIR="./recordings"
VIDEO_NAME="test_run_$(date +%Y%m%d_%H%M%S).mp4"
VIDEO_PATH="$OUTPUT_DIR/$VIDEO_NAME"

mkdir -p "$OUTPUT_DIR"

# Get booted device
DEVICE_UDID=$(xcrun simctl list devices booted -j | \
    jq -r '.devices | to_entries | .[].value | .[] | select(.state == "Booted") | .udid' | head -1)

if [ -z "$DEVICE_UDID" ]; then
    echo "No booted simulator. Please boot a simulator first."
    exit 1
fi

echo "Recording to: $VIDEO_PATH"
echo "Press Ctrl+C to stop recording"

# Start recording in background
xcrun simctl io "$DEVICE_UDID" recordVideo --codec=h264 "$VIDEO_PATH" &
RECORD_PID=$!

# Trap to ensure recording stops on script exit
cleanup() {
    echo ""
    echo "Stopping recording..."
    kill -INT $RECORD_PID 2>/dev/null || true
    wait $RECORD_PID 2>/dev/null || true
    echo "Video saved to: $VIDEO_PATH"
}
trap cleanup EXIT INT TERM

# Run your tests here
# Example: Run XCUITests while recording
xcodebuild test \
    -project MyApp.xcodeproj \
    -scheme MyAppUITests \
    -destination "platform=iOS Simulator,id=$DEVICE_UDID" \
    -only-testing:MyAppUITests/SmokeTests \
    || true

# Recording stops via trap when script exits
```

### Log Extraction Script

```bash
#!/bin/bash
# extract_logs.sh - Extract and parse simulator logs

set -e

OUTPUT_DIR="./logs"
LOG_FILE="$OUTPUT_DIR/device_$(date +%Y%m%d_%H%M%S).log"
BUNDLE_ID="com.example.myapp"

mkdir -p "$OUTPUT_DIR"

# Get booted device
DEVICE_UDID=$(xcrun simctl list devices booted -j | \
    jq -r '.devices | to_entries | .[].value | .[] | select(.state == "Booted") | .udid' | head -1)

if [ -z "$DEVICE_UDID" ]; then
    echo "No booted simulator found."
    exit 1
fi

echo "Streaming logs for: $BUNDLE_ID"
echo "Output: $LOG_FILE"
echo "Press Ctrl+C to stop"

# Stream logs filtered by app
xcrun simctl spawn "$DEVICE_UDID" log stream \
    --predicate "subsystem == '$BUNDLE_ID' OR processImagePath CONTAINS 'MyApp'" \
    --style compact \
    | tee "$LOG_FILE"
```

### Comprehensive CI Script

```bash
#!/bin/bash
# ci_pipeline.sh - Full CI pipeline

set -e

# Configuration
PROJECT="MyApp.xcodeproj"
SCHEME="MyApp"
UI_TEST_SCHEME="MyAppUITests"
DEVICE="iPhone 15 Pro"
RESULTS_DIR="./ci-results"
DERIVED_DATA="./DerivedData"

echo "=== iOS CI Pipeline ==="
echo "Started at: $(date)"

# Clean
echo ""
echo "=== Cleaning ==="
rm -rf "$RESULTS_DIR"
mkdir -p "$RESULTS_DIR"

# Build for testing
echo ""
echo "=== Building ==="
xcodebuild build-for-testing \
    -project "$PROJECT" \
    -scheme "$SCHEME" \
    -destination "platform=iOS Simulator,name=$DEVICE" \
    -derivedDataPath "$DERIVED_DATA" \
    -quiet \
    CODE_SIGN_IDENTITY="" \
    CODE_SIGNING_REQUIRED=NO

# Unit tests
echo ""
echo "=== Running Unit Tests ==="
xcodebuild test-without-building \
    -project "$PROJECT" \
    -scheme "$SCHEME" \
    -destination "platform=iOS Simulator,name=$DEVICE" \
    -derivedDataPath "$DERIVED_DATA" \
    -resultBundlePath "$RESULTS_DIR/UnitTests.xcresult" \
    -enableCodeCoverage YES \
    -only-testing:MyAppTests \
    || echo "Unit tests completed with failures"

# UI tests
echo ""
echo "=== Running UI Tests ==="
xcodebuild test-without-building \
    -project "$PROJECT" \
    -scheme "$UI_TEST_SCHEME" \
    -destination "platform=iOS Simulator,name=$DEVICE" \
    -derivedDataPath "$DERIVED_DATA" \
    -resultBundlePath "$RESULTS_DIR/UITests.xcresult" \
    -only-testing:MyAppUITests \
    || echo "UI tests completed with failures"

# Generate reports
echo ""
echo "=== Generating Reports ==="

# Coverage
xcrun xccov view --report "$RESULTS_DIR/UnitTests.xcresult" > "$RESULTS_DIR/coverage.txt"
xcrun xccov view --report --json "$RESULTS_DIR/UnitTests.xcresult" > "$RESULTS_DIR/coverage.json"

# JUnit (if xcresultparser is installed)
if command -v xcresultparser &> /dev/null; then
    xcresultparser -o junit "$RESULTS_DIR/UnitTests.xcresult" > "$RESULTS_DIR/unit-tests.xml"
    xcresultparser -o junit "$RESULTS_DIR/UITests.xcresult" > "$RESULTS_DIR/ui-tests.xml"
fi

# Summary
echo ""
echo "=== Summary ==="
echo "Completed at: $(date)"
echo "Results: $RESULTS_DIR"
echo ""
echo "Coverage Report:"
head -20 "$RESULTS_DIR/coverage.txt"
```

### Maestro Flow Runner Script

```bash
#!/bin/bash
# run_maestro.sh - Run Maestro flows

set -e

FLOWS_DIR="./maestro-flows"
RESULTS_DIR="./maestro-results"
DEVICE="iPhone 15 Pro"
APP_PATH="./Build/MyApp.app"

mkdir -p "$RESULTS_DIR"

# Ensure simulator is running
DEVICE_UDID=$(xcrun simctl list devices booted -j | \
    jq -r '.devices | to_entries | .[].value | .[] | select(.state == "Booted") | .udid' | head -1)

if [ -z "$DEVICE_UDID" ]; then
    echo "Booting simulator..."
    xcrun simctl boot "$DEVICE"
    sleep 10
fi

# Install app
echo "Installing app..."
xcrun simctl install booted "$APP_PATH"

# Run all flows
echo "Running Maestro flows..."
maestro test \
    --output "$RESULTS_DIR" \
    --format junit \
    "$FLOWS_DIR"

echo "Results saved to: $RESULTS_DIR"
```

---

## Summary

This document covers the complete iOS test automation toolchain:

1. **xcrun simctl**: Foundation for simulator control - device management, app lifecycle, permissions, screenshots, video, push notifications, and status bar customization.

2. **xcodebuild**: Build and test from command line with parallel testing, code coverage, and result bundles.

3. **XCUITest**: Apple's native UI testing with Swift, offering full control but requiring more setup.

4. **Maestro**: Simple YAML-based testing for rapid development and cross-platform needs.

5. **fastlane**: Ruby-based automation tying everything together with scan, snapshot, and gym.

6. **Other tools**: Appium for cross-platform, Detox for React Native, EarlGrey for grey-box testing, and swift-snapshot-testing for visual regression.

7. **CI/CD**: GitHub Actions, CircleCI, and self-hosted runners with caching strategies.

8. **Practical scripts**: Ready-to-use bash scripts for complete automation workflows.

Choose tools based on your needs:
- **Quick smoke tests**: Maestro
- **Full control/complex scenarios**: XCUITest
- **Cross-platform**: Appium
- **React Native**: Detox
- **CI orchestration**: fastlane + xcodebuild

---

## References

- [NSHipster - simctl](https://nshipster.com/simctl/)
- [iOS Dev Recipes - simctl](https://www.iosdev.recipes/simctl/)
- [Apple Developer - XCTest](https://developer.apple.com/documentation/xctest)
- [Maestro Documentation](https://docs.maestro.dev/)
- [fastlane Documentation](https://docs.fastlane.tools/)
- [Point-Free - swift-snapshot-testing](https://github.com/pointfreeco/swift-snapshot-testing)
- [Detox Documentation](https://wix.github.io/Detox/)
- [Appium XCUITest Driver](https://appium.github.io/appium-xcuitest-driver/)
- [Google EarlGrey](https://github.com/google/EarlGrey)
- [CircleCI iOS Documentation](https://circleci.com/docs/testing-ios/)
- [GitHub Actions macOS Runners](https://docs.github.com/en/actions/using-github-hosted-runners/about-github-hosted-runners)
