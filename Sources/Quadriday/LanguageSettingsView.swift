import SwiftUI

struct LanguageSettingsView: View {
    @AppStorage(AppLanguage.storageKey) private var languageRawValue = AppLanguage.system.rawValue

    private var language: AppLanguage {
        get { AppLanguage(rawValue: languageRawValue) ?? .system }
        nonmutating set { languageRawValue = newValue.rawValue }
    }

    var body: some View {
        Form {
            Section(L10n.text("settings.language.section")) {
                Picker(L10n.text("settings.language.label"), selection: languageBinding) {
                    ForEach(AppLanguage.allCases) { option in
                        Text(option.displayName)
                            .accessibilityIdentifier("app-language-\(option.rawValue)")
                            .tag(option)
                    }
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("app-language-picker")

                Text(L10n.text("settings.language.description"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .formStyle(.grouped)
        .frame(width: 440, height: 180)
    }

    private var languageBinding: Binding<AppLanguage> {
        Binding(
            get: { language },
            set: { language = $0 }
        )
    }
}
