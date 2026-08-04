import AppKit
import FourQuadrantCore
import SwiftUI

struct OpenTodoDetailAction {
    private let handler: (UUID) -> Void

    init(_ handler: @escaping (UUID) -> Void = { _ in }) {
        self.handler = handler
    }

    func callAsFunction(_ todoID: UUID) {
        handler(todoID)
    }
}

struct OpenTodoSourceAction {
    private let handler: (URL) -> Void

    init(_ handler: @escaping (URL) -> Void = { _ in }) {
        self.handler = handler
    }

    func callAsFunction(_ url: URL) {
        handler(url)
    }
}

struct RequestTodoDeletionAction {
    private let handler: (TodoRecord) -> Void

    init(_ handler: @escaping (TodoRecord) -> Void = { _ in }) {
        self.handler = handler
    }

    func callAsFunction(_ todo: TodoRecord) {
        handler(todo)
    }
}

private struct OpenTodoDetailActionKey: EnvironmentKey {
    static let defaultValue = OpenTodoDetailAction()
}

private struct OpenTodoSourceActionKey: EnvironmentKey {
    static let defaultValue = OpenTodoSourceAction()
}

private struct RequestTodoDeletionActionKey: EnvironmentKey {
    static let defaultValue = RequestTodoDeletionAction()
}

extension EnvironmentValues {
    var openTodoDetail: OpenTodoDetailAction {
        get { self[OpenTodoDetailActionKey.self] }
        set { self[OpenTodoDetailActionKey.self] = newValue }
    }

    var openTodoSource: OpenTodoSourceAction {
        get { self[OpenTodoSourceActionKey.self] }
        set { self[OpenTodoSourceActionKey.self] = newValue }
    }

    var requestTodoDeletion: RequestTodoDeletionAction {
        get { self[RequestTodoDeletionActionKey.self] }
        set { self[RequestTodoDeletionActionKey.self] = newValue }
    }
}

private struct TodoDetailSelectionModifier: ViewModifier {
    @EnvironmentObject private var model: AppModel
    @Environment(\.openTodoDetail) private var openTodoDetail
    let todoID: UUID

    func body(content: Content) -> some View {
        content
            .contentShape(Rectangle())
            .gesture(
                TapGesture(count: 2)
                    .exclusively(before: TapGesture(count: 1))
                    .onEnded { result in
                        switch result {
                        case .first:
                            openTodoDetail(todoID)
                        case .second:
                            model.selectedTodoID = todoID
                        }
                    }
            )
    }
}

private struct TodoContextMenuModifier: ViewModifier {
    let todo: TodoRecord

    func body(content: Content) -> some View {
        content.contextMenu {
            TodoActionMenu(todo: todo)
        }
    }
}

extension View {
    func todoDetailSelection(_ todoID: UUID) -> some View {
        modifier(TodoDetailSelectionModifier(todoID: todoID))
    }

    func todoContextMenu(for todo: TodoRecord) -> some View {
        modifier(TodoContextMenuModifier(todo: todo))
    }
}

private struct TodoActionMenu: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.openTodoDetail) private var openTodoDetail
    @Environment(\.openTodoSource) private var openTodoSource
    @Environment(\.requestTodoDeletion) private var requestTodoDeletion
    let todo: TodoRecord

    var body: some View {
        Button {
            openTodoDetail(todo.id)
        } label: {
            Label(L10n.text("todo.context.show_details"), systemImage: "sidebar.right")
        }

        if let sourceURL {
            Button {
                openTodoSource(sourceURL)
            } label: {
                Label(sourceActionLabel(for: sourceURL), systemImage: "arrow.up.forward.app")
            }

            Button {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(sourceURL.absoluteString, forType: .string)
            } label: {
                Label(L10n.text("detail.copy_source_link"), systemImage: "doc.on.doc")
            }
        }

        Divider()

        if todo.review.status == .pending {
            Button {
                model.accept(todo.id)
            } label: {
                Label(L10n.text("common.accept_suggestion"), systemImage: "checkmark.circle")
            }

            Button {
                model.reject(todo.id)
            } label: {
                Label(L10n.text("common.ignore"), systemImage: "eye.slash")
            }
        } else {
            Button {
                model.toggleCompleted(todo.id)
            } label: {
                Label(
                    L10n.text(todo.lifecycle == .completed ? "todo.restore" : "todo.complete"),
                    systemImage: todo.lifecycle == .completed ? "arrow.uturn.backward.circle" : "checkmark.circle"
                )
            }

            Button {
                if todo.lifecycle == .archived {
                    model.restore(todo.id)
                } else {
                    model.archive(todo.id)
                }
            } label: {
                Label(
                    L10n.text(todo.lifecycle == .archived ? "common.restore" : "common.archive"),
                    systemImage: todo.lifecycle == .archived ? "tray.and.arrow.up" : "archivebox"
                )
            }
        }

        Divider()

        Toggle(isOn: importanceBinding) {
            Label(L10n.text("todo.important"), systemImage: "star")
        }

        Toggle(isOn: urgencyBinding) {
            Label(L10n.text("todo.urgent"), systemImage: "exclamationmark.circle")
        }

        if todo.manualPlacement != nil {
            Button {
                model.clearManualPlacement(todo.id)
            } label: {
                Label(L10n.text("detail.restore_suggestion"), systemImage: "arrow.uturn.backward")
            }
        }

        Divider()

        Button(role: .destructive) {
            requestTodoDeletion(todo)
        } label: {
            Label(L10n.text("detail.delete.action"), systemImage: "trash")
        }
    }

    private var sourceURL: URL? {
        model.snapshot.resolvedSourceURL(for: todo)
    }

    private var importanceBinding: Binding<Bool> {
        Binding(
            get: { todo.effectiveQuadrant.isImportant },
            set: { model.setImportance($0, for: todo) }
        )
    }

    private var urgencyBinding: Binding<Bool> {
        Binding(
            get: { todo.effectiveQuadrant.isUrgent },
            set: { model.setUrgency($0, for: todo) }
        )
    }

    private func sourceActionLabel(for url: URL) -> String {
        L10n.text(
            url.scheme?.lowercased() == "obsidian"
                ? "detail.open_in_obsidian"
                : "detail.open_source"
        )
    }
}

struct AnimatedDetailSidebar<Content: View, Detail: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let isPresented: Bool
    let minimumContentWidth: CGFloat
    let minimumDetailWidth: CGFloat
    let maximumDetailWidth: CGFloat

    @State private var preferredDetailWidth: CGFloat
    @State private var resizeStartWidth: CGFloat?
    @State private var isResizeHandleHovered = false

    private let content: () -> Content
    private let detail: () -> Detail

    init(
        isPresented: Bool,
        minimumContentWidth: CGFloat,
        minimumDetailWidth: CGFloat,
        idealDetailWidth: CGFloat,
        maximumDetailWidth: CGFloat,
        @ViewBuilder content: @escaping () -> Content,
        @ViewBuilder detail: @escaping () -> Detail
    ) {
        self.isPresented = isPresented
        self.minimumContentWidth = minimumContentWidth
        self.minimumDetailWidth = minimumDetailWidth
        self.maximumDetailWidth = maximumDetailWidth
        self.content = content
        self.detail = detail
        _preferredDetailWidth = State(initialValue: idealDetailWidth)
    }

    var body: some View {
        GeometryReader { geometry in
            let detailWidth = displayedDetailWidth(in: geometry.size.width)

            HStack(spacing: 0) {
                content()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                detailPane(width: detailWidth)
                    .frame(
                        width: isPresented ? detailWidth : 0,
                        alignment: .trailing
                    )
                    .clipped()
                    .opacity(isPresented ? 1 : 0)
                    .allowsHitTesting(isPresented)
                    .accessibilityHidden(!isPresented)
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
            .animation(sidebarAnimation, value: isPresented)
        }
    }

    private func detailPane(width: CGFloat) -> some View {
        HStack(spacing: 0) {
            resizeHandle(displayedWidth: width)

            detail()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(width: width)
        .background(QuadridayTheme.background)
    }

    private func resizeHandle(displayedWidth: CGFloat) -> some View {
        Rectangle()
            .fill(.clear)
            .frame(width: 9)
            .overlay(alignment: .leading) {
                Rectangle()
                    .fill(QuadridayTheme.border)
                    .frame(width: 1)
            }
            .contentShape(Rectangle())
            .onHover { hovering in
                guard hovering != isResizeHandleHovered else { return }
                isResizeHandleHovered = hovering
                if hovering {
                    NSCursor.resizeLeftRight.push()
                } else {
                    NSCursor.pop()
                }
            }
            .onDisappear {
                if isResizeHandleHovered {
                    NSCursor.pop()
                    isResizeHandleHovered = false
                }
            }
            .gesture(
                DragGesture(minimumDistance: 1)
                    .onChanged { value in
                        if resizeStartWidth == nil {
                            resizeStartWidth = displayedWidth
                        }
                        preferredDetailWidth = clampedDetailWidth(
                            (resizeStartWidth ?? displayedWidth) - value.translation.width
                        )
                    }
                    .onEnded { _ in
                        resizeStartWidth = nil
                    }
            )
            .accessibilityHidden(true)
    }

    private var sidebarAnimation: Animation? {
        reduceMotion ? nil : .smooth(duration: 0.3)
    }

    private func displayedDetailWidth(in availableWidth: CGFloat) -> CGFloat {
        let widthAllowedByContent = max(
            minimumDetailWidth,
            availableWidth - minimumContentWidth
        )
        return min(
            preferredDetailWidth,
            min(maximumDetailWidth, widthAllowedByContent)
        )
    }

    private func clampedDetailWidth(_ width: CGFloat) -> CGFloat {
        min(max(width, minimumDetailWidth), maximumDetailWidth)
    }
}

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
            .todoDetailSelection(todo.id)
        }
        .padding(compact ? 10 : 13)
        .background(QuadridayTheme.raised, in: RoundedRectangle(cornerRadius: compact ? 10 : 13))
        .overlay {
            RoundedRectangle(cornerRadius: compact ? 10 : 13)
                .stroke(model.selectedTodoID == todo.id ? todo.effectiveQuadrant.tint.opacity(0.75) : QuadridayTheme.border, lineWidth: model.selectedTodoID == todo.id ? 1.5 : 1)
        }
        .shadow(color: .black.opacity(compact ? 0.02 : 0.04), radius: 6, y: 2)
        .todoContextMenu(for: todo)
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
            }
            .todoDetailSelection(todo.id)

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
        .todoContextMenu(for: todo)
        .draggable(todo.id.uuidString)
    }
}

struct TodoDetailPanel: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.openTodoSource) private var openTodoSource
    @Environment(\.requestTodoDeletion) private var requestTodoDeletion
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

                        Divider()

                        Button(role: .destructive) {
                            requestTodoDeletion(todo)
                        } label: {
                            Label(L10n.text("detail.delete.action"), systemImage: "trash")
                        }
                        .buttonStyle(.bordered)
                        .tint(.red)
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
            openTodoSource(url)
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
            set: { model.setImportance($0, for: todo) }
        )
    }

    private func urgencyBinding(for todo: TodoRecord) -> Binding<Bool> {
        Binding(
            get: { todo.effectiveQuadrant.isUrgent },
            set: { model.setUrgency($0, for: todo) }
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
