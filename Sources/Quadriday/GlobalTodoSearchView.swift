import FourQuadrantCore
import SwiftUI

struct GlobalTodoSearchView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @Binding var query: String
    let onOpenTodo: (TodoRecord) -> Void

    @FocusState private var isSearchFieldFocused: Bool

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var searchResults: [TodoRecord] {
        TodoSearch.results(
            in: model.snapshot.todos,
            matching: query,
            locale: L10n.locale,
            additionalFields: sourceSearchFields(for:)
        )
    }

    var body: some View {
        let currentResults = searchResults

        VStack(spacing: 0) {
            header(resultCount: currentResults.count)
            Divider()
            searchField
            Divider()
            resultsContent(currentResults)
        }
        .frame(width: 680, height: 540)
        .background(QuadridayTheme.background)
        .onAppear {
            Task { @MainActor in
                await Task.yield()
                isSearchFieldFocused = true
            }
        }
    }

    private func header(resultCount: Int) -> some View {
        HStack(spacing: 12) {
            Label(L10n.text("todo.search.title"), systemImage: "magnifyingglass")
                .font(.title3.bold())

            Spacer()

            if !trimmedQuery.isEmpty {
                Text(L10n.format("todo.search.results_count", resultCount))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.cancelAction)
            .help(L10n.text("common.action.cancel"))
            .accessibilityLabel(L10n.text("common.action.cancel"))
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)

            TextField(L10n.text("todo.search.placeholder"), text: $query)
                .textFieldStyle(.plain)
                .font(.title3)
                .focused($isSearchFieldFocused)
                .onSubmit(openFirstResult)
                .accessibilityIdentifier("global-todo-search-field")

            if !query.isEmpty {
                Button {
                    query = ""
                    isSearchFieldFocused = true
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .help(L10n.text("todo.search.clear"))
                .accessibilityLabel(L10n.text("todo.search.clear"))
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .background(QuadridayTheme.raised)
    }

    @ViewBuilder
    private func resultsContent(_ results: [TodoRecord]) -> some View {
        if model.snapshot.todos.isEmpty {
            ContentUnavailableView(
                L10n.text("todo.search.no_todos.title"),
                systemImage: "checklist",
                description: Text(L10n.text("todo.search.no_todos.description"))
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if trimmedQuery.isEmpty {
            ContentUnavailableView(
                L10n.text("todo.search.prompt.title"),
                systemImage: "text.magnifyingglass",
                description: Text(L10n.text("todo.search.prompt.description"))
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if results.isEmpty {
            ContentUnavailableView(
                L10n.text("todo.search.no_results.title"),
                systemImage: "magnifyingglass",
                description: Text(
                    L10n.format("todo.search.no_results.description", trimmedQuery)
                )
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(results) { todo in
                        let additionalFields = sourceSearchFields(for: todo)
                        let context = TodoSearch.matchingContext(
                            for: todo,
                            query: query,
                            locale: L10n.locale,
                            additionalFields: additionalFields
                        )

                        Button {
                            open(todo)
                        } label: {
                            TodoSearchResultRow(
                                todo: todo,
                                context: context
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(todo.sourceTitle)
                        .accessibilityValue(
                            accessibilityDetails(for: todo, context: context)
                        )
                        .accessibilityHint(L10n.text("todo.search.result.hint"))
                        .accessibilityIdentifier("global-todo-search-result-\(todo.id.uuidString)")
                    }
                }
                .padding(14)
            }
        }
    }

    private func openFirstResult() {
        guard let todo = searchResults.first else { return }
        open(todo)
    }

    private func open(_ todo: TodoRecord) {
        onOpenTodo(todo)
        dismiss()
    }

    private func sourceSearchFields(for todo: TodoRecord) -> [String] {
        guard let url = model.snapshot.resolvedSourceURL(for: todo) else { return [] }

        let rawValue = url.absoluteString
        var fields = [rawValue]
        if let decodedValue = rawValue.removingPercentEncoding,
           decodedValue != rawValue {
            fields.insert(decodedValue, at: 0)
        }

        if url.scheme?.lowercased() == "obsidian",
           let components = URLComponents(url: url, resolvingAgainstBaseURL: false) {
            let vault = components.queryItems?.first { $0.name == "vault" }?.value
            let file = components.queryItems?.first { $0.name == "file" }?.value
            let summary = (["Obsidian", vault, file] as [String?])
                .compactMap { $0 }
                .joined(separator: " · ")
            if !summary.isEmpty {
                fields.insert(summary, at: 0)
            }
        }
        return fields
    }

    private func accessibilityDetails(for todo: TodoRecord, context: String?) -> Text {
        let status = TodoSearchStatus(todo: todo)
        var details = [
            status.label,
            todo.effectiveQuadrant.title,
            todo.sourceLabel,
        ]
        if let context, context != todo.sourceTitle {
            details.append(context)
        }
        if let due = todo.dueLabel {
            details.append(due)
        }
        return Text(details.joined(separator: ", "))
    }
}

private struct TodoSearchResultRow: View {
    let todo: TodoRecord
    let context: String?
    @State private var isHovered = false

    private var status: TodoSearchStatus {
        TodoSearchStatus(todo: todo)
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: todo.effectiveQuadrant.symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(todo.effectiveQuadrant.tint)
                .frame(width: 24, height: 24)
                .background(
                    todo.effectiveQuadrant.tint.opacity(0.1),
                    in: RoundedRectangle(cornerRadius: 7)
                )

            VStack(alignment: .leading, spacing: 6) {
                Text(todo.sourceTitle)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(2)

                if let context, context != todo.sourceTitle {
                    Text(context)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }

                HStack(spacing: 8) {
                    Label(todo.effectiveQuadrant.title, systemImage: "square.grid.2x2")
                    Label(todo.sourceLabel, systemImage: todo.sourceKey.namespace == "manual" ? "hand.tap" : "doc.text")
                    if let due = todo.dueLabel {
                        Label(due, systemImage: "clock")
                    }
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Label(status.label, systemImage: status.symbol)
                .labelStyle(.titleAndIcon)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(status.tint)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(status.tint.opacity(0.1), in: Capsule())

            Image(systemName: "chevron.right")
                .font(.caption.bold())
                .foregroundStyle(.tertiary)
                .padding(.top, 5)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            isHovered ? Color.accentColor.opacity(0.08) : QuadridayTheme.raised,
            in: RoundedRectangle(cornerRadius: 12)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .stroke(
                    isHovered ? Color.accentColor.opacity(0.2) : QuadridayTheme.border,
                    lineWidth: 1
                )
        }
        .contentShape(Rectangle())
        .onHover { isHovered = $0 }
    }
}

private struct TodoSearchStatus {
    let label: String
    let symbol: String
    let tint: Color

    init(todo: TodoRecord) {
        if todo.lifecycle == .completed {
            label = L10n.text("todo.search.status.completed")
            symbol = "checkmark.circle.fill"
            tint = .green
        } else if todo.lifecycle == .archived {
            label = L10n.text("todo.search.status.archived")
            symbol = "archivebox.fill"
            tint = .secondary
        } else if todo.review.status == .rejected {
            label = L10n.text("todo.search.status.ignored")
            symbol = "eye.slash.fill"
            tint = .secondary
        } else if todo.review.status == .pending {
            label = L10n.text("todo.search.status.pending")
            symbol = "sparkles"
            tint = .orange
        } else {
            label = L10n.text("todo.search.status.active")
            symbol = "circle.fill"
            tint = todo.effectiveQuadrant.tint
        }
    }
}
