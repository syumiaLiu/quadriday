import Combine
import Darwin
import Foundation
import FourQuadrantCore

@MainActor
final class AppModel: ObservableObject {
    @Published private(set) var snapshot = StoreSnapshot()
    @Published var selectedTodoID: UUID?
    @Published private(set) var lastError: String?
    @Published private(set) var isScanning = false
    @Published private var latestScanResult: InboxScanResult?

    let paths: QuadridayPaths
    private let store: TodoStore
    private var watcher: InboxDirectoryWatcher?
    private var hasStarted = false
    private var scanAgain = false

    var syncMessage: String {
        latestScanResult.map(Self.message(for:)) ?? L10n.text("sync.preparing")
    }

    init() {
        do {
            let paths = try QuadridayPaths.environmentDefault()
            self.paths = paths
            store = try TodoStore(paths: paths)
        } catch {
            fatalError(L10n.format("storage.initialization_failed", error.localizedDescription))
        }
    }

    var activeTodos: [TodoRecord] {
        sorted(
            snapshot.todos.filter {
                $0.review.status == .accepted && $0.lifecycle == .active
            }
        )
    }

    var pendingTodos: [TodoRecord] {
        sorted(
            snapshot.todos.filter {
                $0.review.status == .pending && $0.lifecycle == .active
            }
        )
    }

    var completedTodos: [TodoRecord] {
        snapshot.todos
            .filter { $0.lifecycle == .completed }
            .sorted { ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast) }
    }

    var archivedTodos: [TodoRecord] {
        snapshot.todos
            .filter { $0.lifecycle == .archived || $0.review.status == .rejected }
            .sorted { $0.updatedAt > $1.updatedAt }
    }

    var selectedTodo: TodoRecord? {
        guard let selectedTodoID else { return nil }
        return snapshot.todos.first { $0.id == selectedTodoID }
    }

    func todos(in quadrant: Quadrant) -> [TodoRecord] {
        activeTodos.filter { $0.effectiveQuadrant == quadrant }
    }

    func start() {
        guard !hasStarted else { return }
        hasStarted = true
        watcher = InboxDirectoryWatcher(directory: paths.inboxDirectory) { [weak self] in
            Task { @MainActor in
                self?.requestInboxScan()
            }
        }
        requestInboxScan()
    }

    func requestInboxScan() {
        if isScanning {
            scanAgain = true
            return
        }

        Task {
            repeat {
                scanAgain = false
                isScanning = true
                let result = await store.processInbox()
                snapshot = await store.currentSnapshot()
                latestScanResult = result
                isScanning = false
            } while scanAgain
        }
    }

    func reload() {
        Task {
            snapshot = await store.currentSnapshot()
        }
    }

    func addTodo(title: String, quadrant: Quadrant, dueAt: Date?) {
        Task {
            do {
                selectedTodoID = try await store.addManualTodo(
                    title: title,
                    quadrant: quadrant,
                    dueAt: dueAt
                )
                snapshot = await store.currentSnapshot()
                lastError = nil
            } catch {
                lastError = error.localizedDescription
            }
        }
    }

    func moveTodo(_ id: UUID, to quadrant: Quadrant) {
        Task {
            do {
                try await store.moveTodo(id, to: quadrant)
                snapshot = await store.currentSnapshot()
                selectedTodoID = id
                lastError = nil
            } catch {
                lastError = error.localizedDescription
            }
        }
    }

    func setImportance(_ isImportant: Bool, for todo: TodoRecord) {
        moveTodo(
            todo.id,
            to: Quadrant(
                important: isImportant,
                urgent: todo.effectiveQuadrant.isUrgent
            )
        )
    }

    func setUrgency(_ isUrgent: Bool, for todo: TodoRecord) {
        moveTodo(
            todo.id,
            to: Quadrant(
                important: todo.effectiveQuadrant.isImportant,
                urgent: isUrgent
            )
        )
    }

    func clearManualPlacement(_ id: UUID) {
        Task {
            do {
                try await store.clearManualPlacement(id)
                snapshot = await store.currentSnapshot()
                lastError = nil
            } catch {
                lastError = error.localizedDescription
            }
        }
    }

    func accept(_ id: UUID) {
        setReview(id, status: .accepted)
    }

    func reject(_ id: UUID) {
        setReview(id, status: .rejected)
    }

    func toggleCompleted(_ id: UUID) {
        Task {
            do {
                try await store.toggleCompleted(id)
                snapshot = await store.currentSnapshot()
                lastError = nil
            } catch {
                lastError = error.localizedDescription
            }
        }
    }

    func archive(_ id: UUID) {
        setLifecycle(id, lifecycle: .archived)
    }

    func restore(_ id: UUID) {
        setLifecycle(id, lifecycle: .active)
    }

    func deleteTodo(_ id: UUID) {
        Task {
            do {
                try await store.deleteTodo(id)
                snapshot = await store.currentSnapshot()
                if selectedTodoID == id {
                    selectedTodoID = nil
                }
                lastError = nil
            } catch {
                lastError = error.localizedDescription
            }
        }
    }

    private func setReview(_ id: UUID, status: ReviewStatus) {
        Task {
            do {
                try await store.reviewTodo(id, status: status)
                snapshot = await store.currentSnapshot()
                lastError = nil
            } catch {
                lastError = error.localizedDescription
            }
        }
    }

    private func setLifecycle(_ id: UUID, lifecycle: TodoLifecycle) {
        Task {
            do {
                try await store.setLifecycle(id, lifecycle: lifecycle)
                snapshot = await store.currentSnapshot()
                lastError = nil
            } catch {
                lastError = error.localizedDescription
            }
        }
    }

    private func sorted(_ todos: [TodoRecord]) -> [TodoRecord] {
        todos.sorted {
            switch ($0.sourceDueAt, $1.sourceDueAt) {
            case let (left?, right?):
                if left != right { return left < right }
            case (_?, nil):
                return true
            case (nil, _?):
                return false
            case (nil, nil):
                break
            }
            return $0.createdAt < $1.createdAt
        }
    }

    private static func message(for result: InboxScanResult) -> String {
        if result.scannedFiles == 0 {
            return L10n.text("sync.ready")
        }
        if result.failedBatches > 0 {
            return L10n.format("sync.import_failed", result.importedBatches, result.failedBatches)
        }
        if result.duplicateBatches > 0 {
            return L10n.format("sync.duplicates", result.duplicateBatches)
        }
        return L10n.format("sync.updated", result.insertedTodos, result.updatedTodos)
    }
}

private final class InboxDirectoryWatcher {
    private let descriptor: Int32
    private let source: DispatchSourceFileSystemObject

    init?(directory: URL, onChange: @escaping () -> Void) {
        descriptor = open(directory.path, O_EVTONLY)
        guard descriptor >= 0 else { return nil }

        source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: descriptor,
            eventMask: [.write, .extend, .attrib, .link, .rename],
            queue: .main
        )
        source.setEventHandler(handler: onChange)
        source.setCancelHandler { [descriptor] in
            close(descriptor)
        }
        source.resume()
    }

    deinit {
        source.cancel()
    }
}
