import Foundation
import XCTest
@testable import FourQuadrantCore

final class TodoDeletionTests: XCTestCase {
    func testDeleteTodoRemovesOnlyTheTodoAndPersistsTheDeletion() async throws {
        let fixture = try DeletionStoreFixture()
        defer { fixture.remove() }

        let store = try TodoStore(paths: fixture.paths)
        _ = try await store.importBatchData(
            batchData(
                batchID: "delete-original",
                generatedAt: "2026-08-03T10:00:00Z",
                sourceIDs: ["delete-me", "keep-me"]
            ),
            fileName: "delete-original.todo.json"
        )

        let original = await store.currentSnapshot()
        let todo = try XCTUnwrap(
            original.todos.first { $0.sourceKey.sourceID == "delete-me" }
        )
        let deletedAt = Date(timeIntervalSince1970: 1_786_000_000)
        try await store.deleteTodo(todo.id, now: deletedAt)

        let updated = await store.currentSnapshot()
        XCTAssertEqual(updated.todos.map(\.sourceKey.sourceID), ["keep-me"])
        XCTAssertEqual(updated.batches.count, 1)
        XCTAssertEqual(updated.reportSources.count, 1)
        XCTAssertEqual(updated.deletedTodos.count, 1)
        XCTAssertEqual(updated.deletedTodos.first?.sourceKey, todo.sourceKey)
        XCTAssertEqual(updated.deletedTodos.first?.deletedAt, deletedAt)

        let reloadedStore = try TodoStore(paths: fixture.paths)
        let reloaded = await reloadedStore.currentSnapshot()
        XCTAssertEqual(reloaded.todos.map(\.sourceKey.sourceID), ["keep-me"])
        XCTAssertEqual(reloaded.deletedTodos.first?.sourceKey, todo.sourceKey)
    }

    func testDeletedImportedTodoDoesNotReturnInLaterBatches() async throws {
        let fixture = try DeletionStoreFixture()
        defer { fixture.remove() }

        let store = try TodoStore(paths: fixture.paths)
        _ = try await store.importBatchData(
            batchData(
                batchID: "delete-v1",
                generatedAt: "2026-08-03T10:00:00Z",
                sourceIDs: ["stable-deleted-todo"]
            ),
            fileName: "delete-v1.todo.json"
        )

        let original = await store.currentSnapshot()
        let todo = try XCTUnwrap(original.todos.first)
        try await store.deleteTodo(todo.id)

        let outcome = try await store.importBatchData(
            batchData(
                batchID: "delete-v2",
                generatedAt: "2026-08-03T11:00:00Z",
                sourceIDs: ["stable-deleted-todo"]
            ),
            fileName: "delete-v2.todo.json"
        )

        XCTAssertEqual(outcome.insertedCount, 0)
        XCTAssertEqual(outcome.updatedCount, 0)
        let updated = await store.currentSnapshot()
        XCTAssertTrue(updated.todos.isEmpty)
        XCTAssertEqual(updated.deletedTodos.count, 1)
        XCTAssertEqual(updated.batches.count, 2)

        let reloadedStore = try TodoStore(paths: fixture.paths)
        _ = try await reloadedStore.importBatchData(
            batchData(
                batchID: "delete-v3",
                generatedAt: "2026-08-03T12:00:00Z",
                sourceIDs: ["stable-deleted-todo"]
            ),
            fileName: "delete-v3.todo.json"
        )
        let reloaded = await reloadedStore.currentSnapshot()
        XCTAssertTrue(reloaded.todos.isEmpty)
        XCTAssertEqual(reloaded.deletedTodos.count, 1)
    }

    func testDeletingMissingTodoDoesNotChangeTheStore() async throws {
        let fixture = try DeletionStoreFixture()
        defer { fixture.remove() }

        let store = try TodoStore(paths: fixture.paths)
        _ = try await store.addManualTodo(
            title: "Keep this Todo",
            quadrant: .importantNotUrgent,
            dueAt: nil
        )
        let dataBefore = try Data(contentsOf: fixture.paths.storeURL)
        let missingID = UUID()

        do {
            try await store.deleteTodo(missingID)
            XCTFail("Expected a missing Todo error")
        } catch TodoStoreError.missingTodo(let id) {
            XCTAssertEqual(id, missingID)
        }

        let dataAfter = try Data(contentsOf: fixture.paths.storeURL)
        XCTAssertEqual(dataAfter, dataBefore)
        let snapshot = await store.currentSnapshot()
        XCTAssertEqual(snapshot.todos.count, 1)
        XCTAssertTrue(snapshot.deletedTodos.isEmpty)
    }

    func testStoreWithoutDeletionRecordsStillLoads() async throws {
        let fixture = try DeletionStoreFixture()
        defer { fixture.remove() }

        let store = try TodoStore(paths: fixture.paths)
        _ = try await store.addManualTodo(
            title: "Legacy Todo",
            quadrant: .importantNotUrgent,
            dueAt: nil
        )

        let data = try Data(contentsOf: fixture.paths.storeURL)
        var payload = try XCTUnwrap(
            JSONSerialization.jsonObject(with: data) as? [String: Any]
        )
        payload.removeValue(forKey: "deletedTodos")
        try JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys])
            .write(to: fixture.paths.storeURL, options: .atomic)

        let reloadedStore = try TodoStore(paths: fixture.paths)
        let reloaded = await reloadedStore.currentSnapshot()
        XCTAssertEqual(reloaded.todos.count, 1)
        XCTAssertTrue(reloaded.deletedTodos.isEmpty)
    }

    private func batchData(
        batchID: String,
        generatedAt: String,
        sourceIDs: [String]
    ) -> Data {
        let items = sourceIDs.map { sourceID in
            [
                "externalId": sourceID,
                "title": sourceID,
                "important": true,
                "urgent": false,
                "confidence": 0.91,
            ] as [String: Any]
        }
        let payload: [String: Any] = [
            "schemaVersion": 1,
            "sourceNamespace": "daily-knowledge",
            "batchId": batchID,
            "sourceReportId": "daily-summary-2026-08-03",
            "sourceUrl": "obsidian://open?vault=mdGit&file=Daily.md",
            "generatedAt": generatedAt,
            "items": items,
        ]
        return try! JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys])
    }
}

private struct DeletionStoreFixture {
    let root: URL
    let paths: QuadridayPaths

    init() throws {
        root = FileManager.default.temporaryDirectory
            .appendingPathComponent("QuadridayDeletionTests-\(UUID().uuidString)", isDirectory: true)
        paths = try QuadridayPaths(rootDirectory: root)
    }

    func remove() {
        try? FileManager.default.removeItem(at: root)
    }
}
