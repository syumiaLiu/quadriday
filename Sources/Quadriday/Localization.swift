import Foundation

enum AppLanguage: String, CaseIterable, Identifiable {
    static let storageKey = "app.language"

    case system
    case simplifiedChinese = "zh-Hans"
    case english = "en"

    var id: String { rawValue }

    static var current: AppLanguage {
        guard let rawValue = UserDefaults.standard.string(forKey: storageKey) else {
            return .system
        }
        return AppLanguage(rawValue: rawValue) ?? .system
    }

    var displayName: String {
        switch self {
        case .system:
            L10n.text("settings.language.system")
        case .simplifiedChinese:
            L10n.text("settings.language.zhHans")
        case .english:
            L10n.text("settings.language.english")
        }
    }
}

enum L10n {
    private static var baseBundle: Bundle {
        if Bundle.main.url(
            forResource: "Localizable",
            withExtension: "strings",
            subdirectory: nil,
            localization: AppLanguage.english.rawValue
        ) != nil {
            return .main
        }
        return .module
    }

    private static var languageIdentifier: String {
        switch AppLanguage.current {
        case .system:
            for preferred in baseBundle.preferredLocalizations {
                if preferred.caseInsensitiveCompare(AppLanguage.english.rawValue) == .orderedSame {
                    return AppLanguage.english.rawValue
                }
                if preferred.caseInsensitiveCompare(AppLanguage.simplifiedChinese.rawValue) == .orderedSame {
                    return AppLanguage.simplifiedChinese.rawValue
                }
            }
            return AppLanguage.simplifiedChinese.rawValue
        case .simplifiedChinese:
            return AppLanguage.simplifiedChinese.rawValue
        case .english:
            return AppLanguage.english.rawValue
        }
    }

    private static var bundle: Bundle {
        guard AppLanguage.current != .system else {
            return baseBundle
        }
        let resourceIdentifier = baseBundle.localizations.first(where: {
            $0.caseInsensitiveCompare(languageIdentifier) == .orderedSame
        }) ?? languageIdentifier
        guard
            let path = baseBundle.path(forResource: resourceIdentifier, ofType: "lproj"),
            let localizedBundle = Bundle(path: path)
        else {
            return baseBundle
        }
        return localizedBundle
    }

    static var locale: Locale {
        switch AppLanguage.current {
        case .system:
            Locale.current
        case .simplifiedChinese, .english:
            Locale(identifier: languageIdentifier)
        }
    }

    static func text(_ key: String) -> String {
        bundle.localizedString(forKey: key, value: key, table: nil)
    }

    static func format(_ key: String, _ arguments: CVarArg...) -> String {
        String(format: text(key), locale: locale, arguments: arguments)
    }
}
