//
//  SettingsView.swift
//  TranslationApp
//
//  Settings screen for model variant, context size, and language preferences.
//
//  ## Overview
//
//  SettingsView provides a comprehensive settings interface for users to:
//  - Select model quality (Q8_0, Q4_K_M, Q4_0)
//  - Configure context size (Fast, Balanced, Quality)
//  - Set default source/target languages
//  - Choose app theme (light/dark/system)
//  - Access debug information
//
//  ## Design
//
//  Uses SwiftUI List with organized sections for clarity.
//  Integrates with AppStorage for UserDefaults persistence.
//

import SwiftUI

// MARK: - SettingsView

/// Main settings view with organized sections.
///
/// Provides access to:
/// - Model quality selection
/// - Context size configuration
/// - Default language settings
/// - Theme selection
/// - Debug information
struct SettingsView: View {
    @AppStorage("modelVariant") private var modelVariant: String = ModelVariant.effective.rawValue
    @AppStorage("contextSize") private var contextSizeRaw: Int = ContextSize.effective.rawValue
    @AppStorage("defaultSourceLanguage") private var sourceLanguage: String = "en"
    @AppStorage("defaultTargetLanguage") private var targetLanguage: String = "es"
    @AppStorage("colorScheme") private var colorScheme: AppColorScheme = .system
    @AppStorage("autoPlayTranslation") private var autoPlayTranslation: Bool = false

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("Model") {
                    Picker("Quality", selection: $modelVariant) {
                        ForEach(ModelVariant.allCases, id: \.self) { variant in
                            HStack {
                                Text(variant.displayName)
                                Spacer()
                                Text(variant.fileSize)
                                    .foregroundColor(.secondary)
                                    .font(.caption)
                            }
                            .tag(variant.rawValue)
                        }
                    }
                    .pickerStyle(.navigationLink)

                    Picker("Context Size", selection: $contextSizeRaw) {
                        ForEach(ContextSize.allCases, id: \.self) { size in
                            HStack {
                                Text(size.displayName)
                                Spacer()
                                Text(size.description)
                                    .foregroundColor(.secondary)
                                    .font(.caption)
                            }
                            .tag(size.rawValue)
                        }
                    }
                    .pickerStyle(.navigationLink)
                }

                Section("Languages") {
                    NavigationLink {
                        LanguagePicker(
                            title: "Default Source Language",
                            selectedCode: $sourceLanguage
                        )
                    } label: {
                        HStack {
                            Text("Source")
                            Spacer()
                            if let lang = Language.fromCode(sourceLanguage) {
                                Text(lang.flag)
                                Text(lang.name)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }

                    NavigationLink {
                        LanguagePicker(
                            title: "Default Target Language",
                            selectedCode: $targetLanguage
                        )
                    } label: {
                        HStack {
                            Text("Target")
                            Spacer()
                            if let lang = Language.fromCode(targetLanguage) {
                                Text(lang.flag)
                                Text(lang.name)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                }

                Section("Appearance") {
                    Picker("Theme", selection: $colorScheme) {
                        Text("System").tag(AppColorScheme.system)
                        Text("Light").tag(AppColorScheme.light)
                        Text("Dark").tag(AppColorScheme.dark)
                    }
                    .pickerStyle(.navigationLink)
                }

                Section("Audio") {
                    Toggle("Auto-play translations", isOn: $autoPlayTranslation)
                }

                Section("Debug") {
                    NavigationLink("Performance Stats") {
                        DebugStatsView()
                    }

                    NavigationLink("Device Info") {
                        DeviceInfoView()
                    }
                }

                Section("About") {
                    LabeledContent("Version", value: Bundle.main.appVersion)
                    LabeledContent("Build", value: Bundle.main.buildNumber)

                    Link("Privacy Policy", destination: URL(string: "https://example.com/privacy")!)
                    Link("Terms of Service", destination: URL(string: "https://example.com/terms")!)
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

// MARK: - AppColorScheme

/// App-wide color scheme selection.
///
/// - system: Use device's system appearance
/// - light: Force light mode
/// - dark: Force dark mode
enum AppColorScheme: String, CaseIterable, Identifiable {
    case system, light, dark

    var id: String { rawValue }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    var displayName: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }
}

// MARK: - Bundle Extensions

extension Bundle {
    /// App version from Info.plist (CFBundleShortVersionString).
    var appVersion: String {
        infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    }

    /// Build number from Info.plist (CFBundleVersion).
    var buildNumber: String {
        infoDictionary?["CFBundleVersion"] as? String ?? "1"
    }
}

// MARK: - DeviceInfoView

/// Debug view showing device capabilities and current memory usage.
struct DeviceInfoView: View {
    @ObservedObject private var memoryManager = MemoryManager.shared

    var body: some View {
        List {
            Section("Hardware") {
                LabeledContent("Physical Memory", value: DeviceCapabilities.physicalMemoryDescription)
                LabeledContent("Recommended Model", value: DeviceCapabilities.recommendedModelVariant.displayName)
                LabeledContent("Recommended Context", value: DeviceCapabilities.recommendedContextSize.displayName)
            }

            Section("Current Usage") {
                LabeledContent("App Memory", value: String(format: "%.0f MB", memoryManager.appMemoryUsageMB))
            }

            Section("Device Availability") {
                ForEach(ModelVariant.allCases, id: \.self) { variant in
                    HStack {
                        Text(variant.displayName)
                        Spacer()
                        Image(systemName: variant.isAvailableOnDevice ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .foregroundColor(variant.isAvailableOnDevice ? .green : .red)
                    }
                }
            }

            Section("Context Availability") {
                ForEach(ContextSize.allCases, id: \.self) { size in
                    HStack {
                        Text(size.displayName)
                        Spacer()
                        Image(systemName: size.isAvailableOnDevice ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .foregroundColor(size.isAvailableOnDevice ? .green : .red)
                    }
                }
            }
        }
        .navigationTitle("Device Info")
    }
}

// MARK: - LanguagePicker

/// Full-screen language selection picker.
///
/// Displays all supported languages with:
/// - Flag emoji
/// - English name
/// - Native language name
/// - Checkmark for current selection
struct LanguagePicker: View {
    let title: String
    @Binding var selectedCode: String

    var body: some View {
        List {
            ForEach(Language.allCases, id: \.code) { language in
                Button {
                    selectedCode = language.code
                } label: {
                    HStack {
                        Text(language.flag)
                            .font(.title2)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(language.name)
                                .foregroundColor(.primary)
                            Text(language.nativeName)
                                .foregroundColor(.secondary)
                                .font(.caption)
                        }

                        Spacer()

                        if language.code == selectedCode {
                            Image(systemName: "checkmark")
                                .foregroundColor(.accentColor)
                                .fontWeight(.semibold)
                        }
                    }
                }
            }
        }
        .navigationTitle(title)
    }
}

// MARK: - Previews

#Preview("Settings") {
    NavigationStack {
        SettingsView()
    }
}

#Preview("Language Picker") {
    NavigationStack {
        LanguagePicker(
            title: "Default Target Language",
            selectedCode: .constant("es")
        )
    }
}
