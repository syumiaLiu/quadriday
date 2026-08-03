import FourQuadrantCore
import SwiftUI

enum QuadridayTheme {
    static let background = Color(nsColor: .windowBackgroundColor)
    static let raised = Color(nsColor: .controlBackgroundColor)
    static let border = Color.primary.opacity(0.09)
    static let secondaryText = Color.secondary.opacity(0.9)
}

extension Quadrant {
    var shortCode: String {
        switch self {
        case .importantUrgent: "Q1"
        case .importantNotUrgent: "Q2"
        case .notImportantUrgent: "Q3"
        case .notImportantNotUrgent: "Q4"
        }
    }

    var title: String {
        switch self {
        case .importantUrgent: L10n.text("quadrant.importantUrgent.title")
        case .importantNotUrgent: L10n.text("quadrant.importantNotUrgent.title")
        case .notImportantUrgent: L10n.text("quadrant.notImportantUrgent.title")
        case .notImportantNotUrgent: L10n.text("quadrant.notImportantNotUrgent.title")
        }
    }

    var definition: String {
        switch self {
        case .importantUrgent: L10n.text("quadrant.importantUrgent.definition")
        case .importantNotUrgent: L10n.text("quadrant.importantNotUrgent.definition")
        case .notImportantUrgent: L10n.text("quadrant.notImportantUrgent.definition")
        case .notImportantNotUrgent: L10n.text("quadrant.notImportantNotUrgent.definition")
        }
    }

    var symbol: String {
        switch self {
        case .importantUrgent: "flame.fill"
        case .importantNotUrgent: "calendar.badge.clock"
        case .notImportantUrgent: "paperplane.fill"
        case .notImportantNotUrgent: "archivebox.fill"
        }
    }

    var tint: Color {
        switch self {
        case .importantUrgent: Color(red: 0.88, green: 0.27, blue: 0.28)
        case .importantNotUrgent: Color(red: 0.19, green: 0.47, blue: 0.86)
        case .notImportantUrgent: Color(red: 0.92, green: 0.55, blue: 0.14)
        case .notImportantNotUrgent: Color(red: 0.43, green: 0.43, blue: 0.53)
        }
    }
}

extension TodoRecord {
    var displayReason: String? {
        guard let reason else { return nil }
        return sourceKey.namespace == "manual"
            ? L10n.text("todo.manual_reason")
            : reason
    }

    var sourceLabel: String {
        sourceKey.namespace == "manual"
            ? L10n.text("todo.source.manual")
            : L10n.text("todo.source.dailyReport")
    }

    var confidenceLabel: String {
        confidence.formatted(
            .percent
                .precision(.fractionLength(0))
                .locale(L10n.locale)
        )
    }

    var dueLabel: String? {
        guard let sourceDueAt else { return nil }
        let time = sourceDueAt.formatted(
            Date.FormatStyle(date: .omitted, time: .shortened)
                .locale(L10n.locale)
        )
        if Calendar.current.isDateInToday(sourceDueAt) {
            return L10n.format("todo.due.today", time)
        }
        if Calendar.current.isDateInTomorrow(sourceDueAt) {
            return L10n.format("todo.due.tomorrow", time)
        }
        return sourceDueAt.formatted(
            Date.FormatStyle(date: .abbreviated, time: .shortened)
                .locale(L10n.locale)
        )
    }
}
