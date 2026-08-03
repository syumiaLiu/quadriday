import AppKit
import FourQuadrantCore
import SwiftUI

struct AppHeader: View {
    let eyebrow: String
    let title: String
    let subtitle: String

    var body: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 5) {
                Text(eyebrow.uppercased(with: L10n.locale))
                    .font(.caption2.weight(.bold))
                    .tracking(1.2)
                    .foregroundStyle(.secondary)
                Text(title)
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
    }
}

struct TodoCard: View {
    @EnvironmentObject private var model: AppModel
    let todo: TodoRecord
    var showsReason = false
    var compact = false

    var body: some View {
        HStack(alignment: .top, spacing: compact ? 8 : 11) {
            Button {
                model.toggleCompleted(todo.id)
            } label: {
                Image(systemName: todo.lifecycle == .completed ? "checkmark.circle.fill" : "circle")
                    .font(compact ? .body : .title3)
                    .foregroundStyle(todo.lifecycle == .completed ? .green : todo.effectiveQuadrant.tint)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: compact ? 4 : 7) {
                Text(todo.sourceTitle)
                    .font(compact ? .subheadline.weight(.medium) : .body.weight(.semibold))
                    .foregroundStyle(todo.lifecycle == .completed ? .secondary : .primary)
                    .strikethrough(todo.lifecycle == .completed)
                    .lineLimit(compact ? 2 : 3)

                if showsReason, let reason = todo.displayReason, !reason.isEmpty {
                    Text(reason)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }

                HStack(spacing: 8) {
                    if let due = todo.dueLabel {
                        Label(due, systemImage: "clock")
                            .foregroundStyle(todo.sourceDueAt.map { $0 < Date() } == true ? .red : .secondary)
                    }
                    Label(todo.sourceLabel, systemImage: todo.sourceKey.namespace == "manual" ? "hand.tap" : "doc.text")
                        .foregroundStyle(.secondary)
                    if todo.manualPlacement != nil {
                        Image(systemName: "person.crop.circle.badge.checkmark")
                            .foregroundStyle(todo.effectiveQuadrant.tint)
                            .help(Text(L10n.text("todo.manual_override.help")))
                    }
                }
                .font(.caption2)
                .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture {
                model.selectedTodoID = todo.id
            }
        }
        .padding(compact ? 10 : 13)
        .background(QuadridayTheme.raised, in: RoundedRectangle(cornerRadius: compact ? 10 : 13))
        .overlay {
            RoundedRectangle(cornerRadius: compact ? 10 : 13)
                .stroke(model.selectedTodoID == todo.id ? todo.effectiveQuadrant.tint.opacity(0.75) : QuadridayTheme.border, lineWidth: model.selectedTodoID == todo.id ? 1.5 : 1)
        }
        .shadow(color: .black.opacity(compact ? 0.02 : 0.04), radius: 6, y: 2)
        .draggable(todo.id.uuidString)
    }
}

struct QuadrantDropZone: View {
    @EnvironmentObject private var model: AppModel
    let quadrant: Quadrant
    var compact = false
    var showsReasons = false

    private var todos: [TodoRecord] {
        model.todos(in: quadrant)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 9 : 12) {
            HStack(spacing: 9) {
                Image(systemName: quadrant.symbol)
                    .foregroundStyle(quadrant.tint)
                VStack(alignment: .leading, spacing: 1) {
                    Text(quadrant.title)
                        .font(compact ? .subheadline.bold() : .headline)
                    Text(quadrant.definition)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text("\(todos.count)")
                    .font(.caption.bold())
                    .foregroundStyle(quadrant.tint)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(quadrant.tint.opacity(0.12), in: Capsule())
            }

            ScrollView {
                LazyVStack(spacing: compact ? 7 : 10) {
                    ForEach(todos) { todo in
                        TodoCard(todo: todo, showsReason: showsReasons, compact: compact)
                    }

                    if todos.isEmpty {
                        VStack(spacing: 6) {
                            Image(systemName: "arrow.down.app")
                                .font(.title2)
                            Text(L10n.text("common.drop_here"))
                                .font(.caption)
                        }
                        .foregroundStyle(.tertiary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 24)
                    }
                }
            }
        }
        .padding(compact ? 12 : 16)
        .background(quadrant.tint.opacity(0.055), in: RoundedRectangle(cornerRadius: 17))
        .overlay {
            RoundedRectangle(cornerRadius: 17)
                .stroke(quadrant.tint.opacity(0.16), lineWidth: 1)
        }
        .dropDestination(for: String.self) { values, _ in
            guard let rawID = values.first, let id = UUID(uuidString: rawID) else { return false }
            model.moveTodo(id, to: quadrant)
            return true
        }
    }
}

struct PendingTodoRow: View {
    @EnvironmentObject private var model: AppModel
    let todo: TodoRecord
    var dense = false

    var body: some View {
        VStack(alignment: .leading, spacing: dense ? 8 : 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(todo.sourceTitle)
                        .font(dense ? .subheadline.weight(.semibold) : .body.weight(.semibold))
                    if let excerpt = todo.sourceExcerpt {
                        Text(L10n.format("todo.excerpt_quote", excerpt))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(dense ? 2 : 3)
                    }
                }
                Spacer()
                Text(todo.confidenceLabel)
                    .font(.caption.bold())
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(.orange.opacity(0.12), in: Capsule())
            }

            if let reason = todo.displayReason {
                Label(reason, systemImage: "sparkles")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            HStack {
                Label(todo.suggestedQuadrant.title, systemImage: todo.suggestedQuadrant.symbol)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(todo.suggestedQuadrant.tint)
                Spacer()
                Button(L10n.text("common.ignore")) {
                    model.reject(todo.id)
                }
                .buttonStyle(.borderless)
                Button(L10n.text("common.accept")) {
                    model.accept(todo.id)
                }
                .buttonStyle(.borderedProminent)
                .tint(todo.suggestedQuadrant.tint)
            }
        }
        .padding(dense ? 12 : 16)
        .background(QuadridayTheme.raised, in: RoundedRectangle(cornerRadius: 14))
        .overlay {
            RoundedRectangle(cornerRadius: 14)
                .stroke(.orange.opacity(0.16), lineWidth: 1)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            model.selectedTodoID = todo.id
        }
        .draggable(todo.id.uuidString)
    }
}

struct TodoDetailPanel: View {
    @EnvironmentObject private var model: AppModel
    @State private var sourceOpenFailed = false
    let todo: TodoRecord?
    var minimal = false

    var body: some View {
        Group {
            if let todo {
                ScrollView {
                    VStack(alignment: .leading, spacing: minimal ? 14 : 20) {
                        HStack {
                            Label(todo.effectiveQuadrant.title, systemImage: todo.effectiveQuadrant.symbol)
                                .font(.caption.bold())
                                .foregroundStyle(todo.effectiveQuadrant.tint)
                            Spacer()
                            Text(todo.confidenceLabel)
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }

                        Text(todo.sourceTitle)
                            .font(minimal ? .title3.bold() : .title2.bold())
                            .textSelection(.enabled)

                        if let notes = todo.sourceNotes, !notes.isEmpty {
                            Text(notes)
                                .foregroundStyle(.secondary)
                        }

                        VStack(alignment: .leading, spacing: 10) {
                            Toggle(L10n.text("todo.important"), isOn: importanceBinding(for: todo))
                            Toggle(L10n.text("todo.urgent"), isOn: urgencyBinding(for: todo))
                            if let due = todo.dueLabel {
                                Label(due, systemImage: "calendar")
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .toggleStyle(.switch)

                        if let reason = todo.displayReason {
                            DetailBlock(title: L10n.text("detail.reason"), symbol: "sparkles") {
                                Text(reason)
                            }
                        }

                        if let excerpt = todo.sourceExcerpt {
                            DetailBlock(title: L10n.text("detail.excerpt"), symbol: "quote.opening") {
                                Text(excerpt)
                                    .textSelection(.enabled)
                            }
                        }

                        DetailBlock(title: L10n.text("detail.source"), symbol: "link") {
                            if let sourceURL = model.snapshot.resolvedSourceURL(for: todo) {
                                sourceLink(todo: todo, url: sourceURL)
                            } else {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(todo.sourceKey.namespace)
                                    if let reportID = todo.sourceReportID {
                                        Text(reportID)
                                            .font(.caption.monospaced())
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }

                        if todo.review.status == .pending {
                            HStack {
                                Button(L10n.text("common.ignore")) { model.reject(todo.id) }
                                Button(L10n.text("common.accept_suggestion")) { model.accept(todo.id) }
                                    .buttonStyle(.borderedProminent)
                            }
                        } else {
                            HStack {
                                Button(L10n.text(todo.lifecycle == .completed ? "todo.restore" : "todo.complete")) {
                                    model.toggleCompleted(todo.id)
                                }
                                .buttonStyle(.borderedProminent)

                                if todo.lifecycle == .archived {
                                    Button(L10n.text("common.restore")) { model.restore(todo.id) }
                                } else {
                                    Button(L10n.text("common.archive")) { model.archive(todo.id) }
                                }
                            }
                        }

                        if todo.manualPlacement != nil {
                            Button(L10n.text("detail.restore_suggestion")) {
                                model.clearManualPlacement(todo.id)
                            }
                            .font(.caption)
                        }
                    }
                    .padding(minimal ? 16 : 22)
                }
            } else {
                ContentUnavailableView(
                    L10n.text("detail.empty.title"),
                    systemImage: "sidebar.right",
                    description: Text(L10n.text("detail.empty.description"))
                )
            }
        }
        .alert(
            L10n.text("detail.source_open_failed.title"),
            isPresented: $sourceOpenFailed
        ) {
            Button(L10n.text("common.ok"), role: .cancel) {}
        } message: {
            Text(L10n.text("detail.source_open_failed.message"))
        }
    }

    private func sourceLink(todo: TodoRecord, url: URL) -> some View {
        let isObsidian = url.scheme?.lowercased() == "obsidian"
        let vault = isObsidian ? obsidianVault(from: url) : nil
        let title = todo.sourceReportID?.nonEmpty
            ?? (isObsidian ? L10n.text("detail.obsidian_note") : L10n.text("detail.original_source"))
        let subtitle = vault.map { "Obsidian · \($0)" } ?? todo.sourceKey.namespace
        let actionLabel = isObsidian
            ? L10n.text("detail.open_in_obsidian")
            : L10n.text("detail.open_source")

        return Button {
            if !NSWorkspace.shared.open(url) {
                sourceOpenFailed = true
            }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: isObsidian ? "note.text" : "link")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
                    .frame(width: 22)

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                Image(systemName: "arrow.up.forward.app")
                    .foregroundStyle(.secondary)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .background(Color.accentColor.opacity(0.07), in: RoundedRectangle(cornerRadius: 9))
            .overlay {
                RoundedRectangle(cornerRadius: 9)
                    .stroke(Color.accentColor.opacity(0.14), lineWidth: 1)
            }
        }
        .buttonStyle(.plain)
        .help(actionLabel)
        .accessibilityLabel(actionLabel)
        .accessibilityHint(L10n.text("detail.source_link.hint"))
        .accessibilityAddTraits(.isLink)
        .accessibilityIdentifier("todo-source-link")
        .contextMenu {
            Button {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(url.absoluteString, forType: .string)
            } label: {
                Label(L10n.text("detail.copy_source_link"), systemImage: "doc.on.doc")
            }
        }
    }

    private func obsidianVault(from url: URL) -> String? {
        URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?
            .first(where: { $0.name == "vault" })?
            .value?
            .nonEmpty
    }

    private func importanceBinding(for todo: TodoRecord) -> Binding<Bool> {
        Binding(
            get: { todo.effectiveQuadrant.isImportant },
            set: { newValue in
                model.moveTodo(
                    todo.id,
                    to: Quadrant(important: newValue, urgent: todo.effectiveQuadrant.isUrgent)
                )
            }
        )
    }

    private func urgencyBinding(for todo: TodoRecord) -> Binding<Bool> {
        Binding(
            get: { todo.effectiveQuadrant.isUrgent },
            set: { newValue in
                model.moveTodo(
                    todo.id,
                    to: Quadrant(important: todo.effectiveQuadrant.isImportant, urgent: newValue)
                )
            }
        )
    }
}

private extension String {
    var nonEmpty: String? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

private struct DetailBlock<Content: View>: View {
    let title: String
    let symbol: String
    @ViewBuilder let content: Content

    init(title: String, symbol: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.symbol = symbol
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: symbol)
                .font(.caption.bold())
                .foregroundStyle(.secondary)
            content
                .font(.subheadline)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 11))
    }
}
