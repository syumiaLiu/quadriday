// Three persistent macOS display modes for the daily-report Todo inbox and
// four-quadrant workflow. The JSON repository remains the persistence boundary
// until the project can be migrated to SwiftData with a full Xcode toolchain.

import Foundation
import SwiftUI

private enum LegacyPreferencesMigration {
    private static let markerKey = "migration.preferences.four-quadrant-prototype.v1"
    private static let legacySuiteName = "com.example.FourQuadrantPrototype"

    static func runIfNeeded() {
        let current = UserDefaults.standard
        guard !current.bool(forKey: markerKey) else { return }
        defer { current.set(true, forKey: markerKey) }

        guard let legacy = UserDefaults(suiteName: legacySuiteName) else { return }

        if current.object(forKey: "display.mode") == nil {
            let candidate = legacy.string(forKey: "display.mode")
                ?? legacy.string(forKey: "prototype.variant")
            if let candidate, DisplayMode(rawValue: candidate) != nil {
                current.set(candidate, forKey: "display.mode")
            }
        }

        if current.object(forKey: AppLanguage.storageKey) == nil,
           let candidate = legacy.string(forKey: AppLanguage.storageKey),
           AppLanguage(rawValue: candidate) != nil {
            current.set(candidate, forKey: AppLanguage.storageKey)
        }
    }
}

@main
struct QuadridayApp: App {
    @StateObject private var model = AppModel()
    @AppStorage("display.mode") private var displayModeRawValue = DisplayMode.matrix.rawValue
    @AppStorage(AppLanguage.storageKey) private var languageRawValue = AppLanguage.system.rawValue

    init() {
        LegacyPreferencesMigration.runIfNeeded()
    }

    var body: some Scene {
        WindowGroup(L10n.text("app.title")) {
            AppRootView()
                .environmentObject(model)
                .environment(\.locale, L10n.locale)
                .id(languageRawValue)
        }
        .defaultSize(width: 1_280, height: 820)
        .windowStyle(.titleBar)
        .commands {
            CommandGroup(after: .newItem) {
                Button(L10n.text("inbox.scan.action")) {
                    model.requestInboxScan()
                }
                .keyboardShortcut("r", modifiers: [.command, .shift])
            }

            CommandMenu(L10n.text("command.layout.menu")) {
                Button(DisplayMode.matrix.name) {
                    displayModeRawValue = DisplayMode.matrix.rawValue
                }
                .keyboardShortcut("1", modifiers: .command)

                Button(DisplayMode.focus.name) {
                    displayModeRawValue = DisplayMode.focus.rawValue
                }
                .keyboardShortcut("2", modifiers: .command)

                Button(DisplayMode.review.name) {
                    displayModeRawValue = DisplayMode.review.rawValue
                }
                .keyboardShortcut("3", modifiers: .command)
            }
        }

        Settings {
            LanguageSettingsView()
                .environment(\.locale, L10n.locale)
                .id(languageRawValue)
        }
    }
}
