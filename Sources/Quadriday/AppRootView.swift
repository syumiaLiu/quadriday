import AppKit
import FourQuadrantCore
import SwiftUI

enum DisplayMode: String, CaseIterable, Identifiable {
    case matrix = "A"
    case focus = "B"
    case review = "C"

    var id: String { rawValue }

    var name: String {
        switch self {
        case .matrix: L10n.text("display.mode.matrix.name")
        case .focus: L10n.text("display.mode.focus.name")
        case .review: L10n.text("display.mode.review.name")
        }
    }

    var help: String {
        L10n.format("display.mode.option.help", name)
    }

    var symbol: String {
        switch self {
        case .matrix: "square.grid.2x2"
        case .focus: "scope"
        case .review: "rectangle.3.group"
        }
    }
}

struct AppRootView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("display.mode") private var displayModeRawValue = DisplayMode.matrix.rawValue
    @SceneStorage("detail.sidebar.isPresented") private var isDetailSidebarPresented = true
    @State private var isQuickAddPresented = false
    @State private var isGlobalTodoSearchPresented = false
    @State private var globalTodoSearchQuery = ""
    @State private var todoPendingDeletion: TodoRecord?
    @State private var isDeleteConfirmationPresented = false
    @State private var isSourceOpenFailurePresented = false

    private var displayMode: DisplayMode {
        get { DisplayMode(rawValue: displayModeRawValue) ?? .matrix }
        nonmutating set { displayModeRawValue = newValue.rawValue }
    }

    var body: some View {
        Group {
            switch displayMode {
            case .matrix:
                MatrixLayoutView(showsDetail: isDetailSidebarPresented)
            case .focus:
                FocusLayoutView(showsDetail: isDetailSidebarPresented)
            case .review:
                ReviewLayoutView(showsDetail: isDetailSidebarPresented)
            }
        }
        .frame(
            minWidth: 1_020,
            maxWidth: .infinity,
            minHeight: 700,
            maxHeight: .infinity
        )
        .environment(
            \.openTodoDetail,
            OpenTodoDetailAction { todoID in
                model.selectedTodoID = todoID
                detailSidebarBinding.wrappedValue = true
            }
        )
        .environment(
            \.openTodoSource,
            OpenTodoSourceAction { url in
                if !NSWorkspace.shared.open(url) {
                    isSourceOpenFailurePresented = true
                }
            }
        )
        .environment(
            \.requestTodoDeletion,
            RequestTodoDeletionAction { todo in
                todoPendingDeletion = todo
                isDeleteConfirmationPresented = true
            }
        )
        .toolbar {
            ToolbarItem(placement: .principal) {
                Picker(L10n.text("display.mode.picker.label"), selection: displayModeBinding) {
                    ForEach(DisplayMode.allCases) { mode in
                        Label(mode.name, systemImage: mode.symbol)
                            .labelStyle(.iconOnly)
                            .help(mode.help)
                            .accessibilityLabel(mode.name)
                            .accessibilityHint(mode.help)
                            .accessibilityIdentifier("display-mode-\(mode.rawValue)")
                            .tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 132)
                .accessibilityLabel(L10n.text("display.mode.picker.label"))
                .accessibilityValue(displayMode.name)
                .accessibilityHint(L10n.text("display.mode.picker.help"))
                .accessibilityIdentifier("display-mode-picker")
                .help(L10n.text("display.mode.picker.help"))
            }

            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    isGlobalTodoSearchPresented = true
                } label: {
                    Label(L10n.text("todo.search.action"), systemImage: "magnifyingglass")
                }
                .keyboardShortcut("f", modifiers: .command)
                .help(L10n.text("todo.search.help"))
                .accessibilityIdentifier("global-todo-search-button")
                .disabled(isQuickAddPresented)

                Toggle(isOn: detailSidebarBinding) {
                    Label(
                        L10n.text("detail.sidebar.title"),
                        systemImage: "sidebar.trailing"
                    )
                }
                .toggleStyle(.button)
                .keyboardShortcut("i", modifiers: [.command, .option])
                .help(
                    L10n.text(
                        isDetailSidebarPresented
                            ? "detail.sidebar.hide.help"
                            : "detail.sidebar.show.help"
                    )
                )
                .accessibilityLabel(L10n.text("detail.sidebar.title"))
                .accessibilityValue(
                    L10n.text(
                        isDetailSidebarPresented
                            ? "detail.sidebar.state.shown"
                            : "detail.sidebar.state.hidden"
                    )
                )
                .accessibilityIdentifier("detail-sidebar-toggle")

                Label(model.syncMessage, systemImage: model.isScanning ? "arrow.triangle.2.circlepath" : "checkmark.circle")
                    .foregroundStyle(.secondary)
                    .labelStyle(.titleAndIcon)

                Button {
                    model.requestInboxScan()
                } label: {
                    Label(L10n.text("inbox.scan.action"), systemImage: "arrow.clockwise")
                }
                .help(L10n.text("inbox.scan.help"))

                Button {
                    NSWorkspace.shared.activateFileViewerSelecting([model.paths.inboxDirectory])
                } label: {
                    Label(L10n.text("inbox.open.action"), systemImage: "folder")
                }

                Button {
                    isQuickAddPresented = true
                } label: {
                    Label(L10n.text("todo.new.action"), systemImage: "plus")
                }
                .keyboardShortcut("n", modifiers: .command)
            }
        }
        .sheet(isPresented: $isQuickAddPresented) {
            QuickAddView()
                .environmentObject(model)
        }
        .sheet(isPresented: $isGlobalTodoSearchPresented) {
            GlobalTodoSearchView(query: $globalTodoSearchQuery) { todo in
                model.selectedTodoID = todo.id
                detailSidebarBinding.wrappedValue = true
            }
            .environmentObject(model)
        }
        .alert(
            L10n.text("detail.source_open_failed.title"),
            isPresented: $isSourceOpenFailurePresented
        ) {
            Button(L10n.text("common.ok"), role: .cancel) {}
        } message: {
            Text(L10n.text("detail.source_open_failed.message"))
        }
        .confirmationDialog(
            L10n.text("detail.delete.confirmation.title"),
            isPresented: deleteConfirmationBinding,
            titleVisibility: .visible,
            presenting: todoPendingDeletion
        ) { todo in
            Button(L10n.text("detail.delete.confirmation.action"), role: .destructive) {
                model.deleteTodo(todo.id)
                todoPendingDeletion = nil
            }
            Button(L10n.text("common.action.cancel"), role: .cancel) {
                todoPendingDeletion = nil
            }
        } message: { todo in
            Text(L10n.format("detail.delete.confirmation.message", todo.sourceTitle))
        }
        .onAppear {
            model.start()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                model.requestInboxScan()
            }
        }
    }

    private var displayModeBinding: Binding<DisplayMode> {
        Binding(
            get: { displayMode },
            set: { displayMode = $0 }
        )
    }

    private var detailSidebarBinding: Binding<Bool> {
        Binding(
            get: { isDetailSidebarPresented },
            set: { isPresented in
                withAnimation(reduceMotion ? nil : .smooth(duration: 0.3)) {
                    isDetailSidebarPresented = isPresented
                }
            }
        )
    }

    private var deleteConfirmationBinding: Binding<Bool> {
        Binding(
            get: { isDeleteConfirmationPresented },
            set: { isPresented in
                isDeleteConfirmationPresented = isPresented
                if !isPresented {
                    todoPendingDeletion = nil
                }
            }
        )
    }
}

private struct QuickAddView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var quadrant = Quadrant.importantNotUrgent
    @State private var hasDueDate = false
    @State private var dueAt = Date().addingTimeInterval(86_400)

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 5) {
                Text(L10n.text("quickAdd.title"))
                    .font(.title2.bold())
                Text(L10n.text("quickAdd.description"))
                    .foregroundStyle(.secondary)
            }

            TextField(L10n.text("quickAdd.todoTitle.placeholder"), text: $title)
                .textFieldStyle(.roundedBorder)
                .onSubmit(add)

            Picker(L10n.text("quickAdd.quadrant.label"), selection: $quadrant) {
                ForEach(Quadrant.allCases) { quadrant in
                    Label(quadrant.title, systemImage: quadrant.symbol)
                        .tag(quadrant)
                }
            }

            Toggle(L10n.text("quickAdd.dueDate.toggle"), isOn: $hasDueDate)
            if hasDueDate {
                DatePicker(L10n.text("quickAdd.dueDate.label"), selection: $dueAt)
            }

            HStack {
                Spacer()
                Button(L10n.text("common.action.cancel")) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(L10n.text("quickAdd.action.add"), action: add)
                    .keyboardShortcut(.defaultAction)
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(24)
        .frame(width: 440)
    }

    private func add() {
        guard !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        model.addTodo(
            title: title,
            quadrant: quadrant,
            dueAt: hasDueDate ? dueAt : nil
        )
        dismiss()
    }
}
