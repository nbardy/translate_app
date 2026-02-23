# TODO [055]: Implement Thermal Throttling Handling

**Created**: 2026-01-17 04:21:34 UTC
**Status**: ready
**Priority**: MEDIUM
**Phase**: 6 (Robustness)

## Description
Monitor device thermal state and handle throttling gracefully. When device gets hot from continuous translation, the app should pause/reduce workload to prevent thermal shutdown and protect battery.

## Requirements
- [ ] Monitor ProcessInfo.thermalState
- [ ] Reduce context size under thermal pressure
- [ ] Show user-friendly warning when throttled
- [ ] Pause model inference if critical thermal state
- [ ] Resume normal operation when cooled

## Implementation Notes

**From ENGINEERING_PLAN.md Risks:**
> | Thermal throttling on continuous use | Implement background cooling (unload model, pause, resume) |

**Thermal States (iOS):**
```swift
ProcessInfo.ThermalState:
  - .nominal    // Normal operation
  - .fair       // Slightly elevated temperature
  - .serious    // High temperature, reduce workload
  - .critical   // Very high, system will throttle CPU/GPU
```

**ThermalManager Implementation:**
```swift
// In Core/ThermalManager.swift

import Foundation
import Combine

final class ThermalManager: ObservableObject {
    static let shared = ThermalManager()

    @Published private(set) var thermalState: ProcessInfo.ThermalState = .nominal
    @Published private(set) var isThrottled: Bool = false

    private var cancellables = Set<AnyCancellable>()

    private init() {
        // Observe thermal state changes
        NotificationCenter.default.publisher(for: ProcessInfo.thermalStateDidChangeNotification)
            .sink { [weak self] _ in
                self?.updateThermalState()
            }
            .store(in: &cancellables)

        // Check initial state
        updateThermalState()
    }

    private func updateThermalState() {
        let newState = ProcessInfo.processInfo.thermalState
        thermalState = newState
        isThrottled = newState == .serious || newState == .critical

        NotificationCenter.default.post(
            name: .thermalStateChanged,
            object: nil,
            userInfo: ["state": newState]
        )
    }

    /// Recommended context size based on thermal state
    var recommendedContextSize: ContextSize {
        switch thermalState {
        case .nominal, .fair:
            return DeviceCapabilities.recommendedContextSize
        case .serious:
            return .balanced  // Reduce from quality if that was selected
        case .critical:
            return .fast      // Minimum workload
        @unknown default:
            return .balanced
        }
    }

    /// Whether translation should be paused
    var shouldPauseTranslation: Bool {
        thermalState == .critical
    }
}

extension Notification.Name {
    static let thermalStateChanged = Notification.Name("thermalStateChanged")
}
```

**Integration with TranslateGemmaRunner:**
```swift
// In TranslateGemmaRunner.swift

func translate(...) async throws -> String {
    // Check thermal state before starting
    if ThermalManager.shared.shouldPauseTranslation {
        throw TranslationError.thermalThrottling
    }

    // Use recommended context size
    let contextSize = ThermalManager.shared.recommendedContextSize
    // ... rest of translation
}
```

**UI Warning:**
```swift
// In ContentView or TranslationCard

if ThermalManager.shared.isThrottled {
    HStack {
        Image(systemName: "thermometer.high")
            .foregroundColor(.orange)
        Text("Device is warm. Translation may be slower.")
            .font(.caption)
    }
    .padding(8)
    .background(Color.orange.opacity(0.1))
    .cornerRadius(8)
}
```

**ErrorBanner addition:**
```swift
case thermalThrottling

var message: String {
    case .thermalThrottling:
        return "Device is too hot. Please wait a moment."
}

var icon: String {
    case .thermalThrottling:
        return "thermometer.high"
}
```

**Files to create:**
1. `TranslationApp/TranslationApp/Core/ThermalManager.swift` (new)

**Files to modify:**
1. `TranslationApp/TranslationApp/Core/TranslateGemmaRunner.swift` - thermal check
2. `TranslationApp/TranslationApp/Core/TranslationViewModel.swift` - handle throttling
3. `TranslationApp/TranslationApp/UI/ErrorBanner.swift` - thermal error case
4. `TranslationApp/TranslationApp/App/ContentView.swift` - optional thermal indicator

## Completion Criteria
- Thermal state monitored continuously
- Translation paused at critical temperature
- Context size reduced at serious temperature
- User sees warning when throttled
- Normal operation resumes when cooled

## References
- ENGINEERING_PLAN.md:365-368 (thermal throttling mitigation)
- Apple: ProcessInfo.thermalState documentation
- TranslationApp/TranslationApp/Core/MemoryManager.swift (similar pattern)
