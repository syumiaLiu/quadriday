import Foundation
import XCTest
@testable import FourQuadrantCore

final class SourceURLImportTests: XCTestCase {
    func testObsidianSourceURLIsPersisted() async throws {
        let fixture = try StoreFixture()
        defer { fixture.remove() }

        let sourceURL = "obsidian://open?vault=mdGit&file=personal_todo%2Fdayily_summary%2F2026-08%2F2026-08-03-daily-summary.md%23%E5%BE%85%E5%8A%9E%E8%BF%BD%E8%B8%AA"
        let store = try TodoStore(paths: fixture.paths)

        _ = try await store.importBatchData(
            batchData(batchID: "source-link-v1", generatedAt: "2026-08-03T10:00:00Z", sourceURL: sourceURL),
            fileName: "source-link-v1.todo.json"
        )

        let reloadedStore = try TodoStore(paths: fixture.paths)
        let snapshot = await reloadedStore.currentSnapshot()
        let todo = try XCTUnwrap(snapshot.todos.first)
        XCTAssertEqual(todo.sourceURL?.absoluteString, sourceURL)
    }

    func testNewSourceLinkDoesNotOverwriteUserOwnedState() async throws {
        let fixture = try StoreFixture()
        defer { fixture.remove() }

        let store = try TodoStore(paths: fixture.paths)
        _ = try await store.importBatchData(
            batchData(
                batchID: "source-link-original",
                generatedAt: "2026-08-03T10:00:00Z",
                sourceURL: "https://example.com/original"
            ),
            fileName: "source-link-original.todo.json"
        )

        let originalSnapshot = await store.currentSnapshot()
        let original = try XCTUnwrap(originalSnapshot.todos.first)
        try await store.moveTodo(original.id, to: .notImportantUrgent)
        try await store.setLifecycle(original.id, lifecycle: .completed)

        let updatedURL = "obsidian://open?vault=mdGit&file=Todo.md%23Source"
        _ = try await store.importBatchData(
            batchData(
                batchID: "source-link-updated",
                generatedAt: "2026-08-03T11:00:00Z",
                sourceURL: updatedURL
            ),
            fileName: "source-link-updated.todo.json"
        )

        let updatedSnapshot = await store.currentSnapshot()
        let updated = try XCTUnwrap(updatedSnapshot.todos.first)
        XCTAssertEqual(updated.sourceURL?.absoluteString, updatedURL)
        XCTAssertEqual(updated.manualPlacement?.quadrant, .notImportantUrgent)
        XCTAssertEqual(updated.lifecycle, .completed)
    }

    func testBatchSourceURLBecomesTheDefaultForEveryTodoInTheReport() async throws {
        let fixture = try StoreFixture()
        defer { fixture.remove() }

        let sourceURL = "obsidian://open?vault=mdGit&file=personal_todo%2Fdayily_summary%2F2026-08%2F2026-08-03-daily-summary.md%23%E5%BE%85%E5%8A%9E%E8%BF%BD%E8%B8%AA"
        let itemOverride = "obsidian://open?vault=mdGit&file=Todo.md%23Specific"
        let store = try TodoStore(paths: fixture.paths)

        _ = try await store.importBatchData(
            reportBatchData(
                batchID: "batch-source-link",
                reportID: "daily-summary-2026-08-03",
                generatedAt: "2026-08-03T10:00:00Z",
                batchSourceURL: sourceURL,
                items: [
                    ("uses-report-source", nil),
                    ("uses-item-override", itemOverride),
                ]
            ),
            fileName: "batch-source-link.todo.json"
        )

        let reloadedStore = try TodoStore(paths: fixture.paths)
        let snapshot = await reloadedStore.currentSnapshot()
        let reportTodo = try todo(withSourceID: "uses-report-source", in: snapshot)
        let overrideTodo = try todo(withSourceID: "uses-item-override", in: snapshot)

        XCTAssertNil(reportTodo.sourceURL)
        XCTAssertEqual(snapshot.resolvedSourceURL(for: reportTodo)?.absoluteString, sourceURL)
        XCTAssertEqual(snapshot.resolvedSourceURL(for: overrideTodo)?.absoluteString, itemOverride)
    }

    func testNewerImportWithoutSourceURLPreservesTheExistingItemLink() async throws {
        let fixture = try StoreFixture()
        defer { fixture.remove() }

        let sourceURL = "obsidian://open?vault=mdGit&file=Todo.md%23Original"
        let store = try TodoStore(paths: fixture.paths)
        _ = try await store.importBatchData(
            batchData(
                batchID: "original-link",
                generatedAt: "2026-08-03T10:00:00Z",
                sourceURL: sourceURL
            ),
            fileName: "original-link.todo.json"
        )
        _ = try await store.importBatchData(
            batchData(
                batchID: "link-omitted",
                generatedAt: "2026-08-03T11:00:00Z",
                sourceURL: nil
            ),
            fileName: "link-omitted.todo.json"
        )

        let snapshot = await store.currentSnapshot()
        let todo = try XCTUnwrap(snapshot.todos.first)
        XCTAssertEqual(todo.sourceURL?.absoluteString, sourceURL)
    }

    func testItemLinkDoesNotLeakToUnlinkedSibling() async throws {
        let fixture = try StoreFixture()
        defer { fixture.remove() }

        let sourceURL = "obsidian://open?vault=mdGit&file=personal_todo%2Fweek_summary%2F2026-07-27-weekly-summary.md%23%E6%9C%AA%E9%97%AD%E7%8E%AF%E5%BE%85%E5%8A%9E"
        let store = try TodoStore(paths: fixture.paths)
        _ = try await store.importBatchData(
            reportBatchData(
                batchID: "legacy-weekly-report",
                reportID: "weekly-summary-2026-07-27",
                generatedAt: "2026-08-03T10:00:00Z",
                items: [
                    ("legacy-linked", sourceURL),
                    ("legacy-unlinked", nil),
                ]
            ),
            fileName: "legacy-weekly-report.todo.json"
        )
        _ = try await store.importBatchData(
            reportBatchData(
                batchID: "unrelated-report",
                reportID: "weekly-summary-2026-08-03",
                generatedAt: "2026-08-03T11:00:00Z",
                items: [("unrelated-unlinked", nil)]
            ),
            fileName: "unrelated-report.todo.json"
        )

        let snapshot = await store.currentSnapshot()
        let sibling = try todo(withSourceID: "legacy-unlinked", in: snapshot)
        let unrelated = try todo(withSourceID: "unrelated-unlinked", in: snapshot)

        XCTAssertNil(snapshot.resolvedSourceURL(for: sibling))
        XCTAssertNil(snapshot.resolvedSourceURL(for: unrelated))
    }

    func testLegacyFallbackDoesNotGuessWhenAReportHasDifferentItemLinks() async throws {
        let fixture = try StoreFixture()
        defer { fixture.remove() }

        let store = try TodoStore(paths: fixture.paths)
        _ = try await store.importBatchData(
            reportBatchData(
                batchID: "mixed-item-links",
                reportID: "weekly-summary-2026-07-27",
                generatedAt: "2026-08-03T10:00:00Z",
                items: [
                    ("linked-a", "obsidian://open?vault=mdGit&file=Todo.md%23A"),
                    ("linked-b", "obsidian://open?vault=mdGit&file=Todo.md%23B"),
                    ("unlinked", nil),
                ]
            ),
            fileName: "mixed-item-links.todo.json"
        )

        let snapshot = await store.currentSnapshot()
        let unlinked = try todo(withSourceID: "unlinked", in: snapshot)
        XCTAssertNil(snapshot.resolvedSourceURL(for: unlinked))
    }

    func testMovingATodoToANewReportUsesThatReportsSource() async throws {
        let fixture = try StoreFixture()
        defer { fixture.remove() }

        let oldURL = "obsidian://open?vault=mdGit&file=Old.md%23Todos"
        let newURL = "obsidian://open?vault=mdGit&file=New.md%23Todos"
        let store = try TodoStore(paths: fixture.paths)
        _ = try await store.importBatchData(
            reportBatchData(
                batchID: "old-report",
                reportID: "daily-summary-2026-08-02",
                generatedAt: "2026-08-03T10:00:00Z",
                items: [("carried-todo", oldURL)]
            ),
            fileName: "old-report.todo.json"
        )
        _ = try await store.importBatchData(
            reportBatchData(
                batchID: "new-report",
                reportID: "daily-summary-2026-08-03",
                generatedAt: "2026-08-03T11:00:00Z",
                batchSourceURL: newURL,
                items: [("carried-todo", nil)]
            ),
            fileName: "new-report.todo.json"
        )

        let snapshot = await store.currentSnapshot()
        let carriedTodo = try todo(withSourceID: "carried-todo", in: snapshot)
        XCTAssertNil(carriedTodo.sourceURL)
        XCTAssertEqual(snapshot.resolvedSourceURL(for: carriedTodo)?.absoluteString, newURL)
    }

    func testStoreWithoutReportSourcesStillLoads() async throws {
        let fixture = try StoreFixture()
        defer { fixture.remove() }

        let store = try TodoStore(paths: fixture.paths)
        _ = try await store.importBatchData(
            batchData(
                batchID: "legacy-store",
                generatedAt: "2026-08-03T10:00:00Z",
                sourceURL: nil
            ),
            fileName: "legacy-store.todo.json"
        )

        let data = try Data(contentsOf: fixture.paths.storeURL)
        var payload = try XCTUnwrap(
            JSONSerialization.jsonObject(with: data) as? [String: Any]
        )
        payload.removeValue(forKey: "reportSources")
        try JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys])
            .write(to: fixture.paths.storeURL, options: .atomic)

        let reloadedStore = try TodoStore(paths: fixture.paths)
        let reloadedSnapshot = await reloadedStore.currentSnapshot()
        XCTAssertEqual(reloadedSnapshot.todos.count, 1)
        XCTAssertTrue(reloadedSnapshot.reportSources.isEmpty)
    }

    func testBatchSourceURLRequiresAReportID() async throws {
        let fixture = try StoreFixture()
        defer { fixture.remove() }

        let store = try TodoStore(paths: fixture.paths)
        do {
            _ = try await store.importBatchData(
                reportBatchData(
                    batchID: "missing-report-id",
                    reportID: nil,
                    generatedAt: "2026-08-03T10:00:00Z",
                    batchSourceURL: "obsidian://open?vault=mdGit&file=Todo.md",
                    items: [("todo", nil)]
                ),
                fileName: "missing-report-id.todo.json"
            )
            XCTFail("Expected a batch source URL without sourceReportId to be rejected")
        } catch TodoStoreError.invalidField(let field) {
            XCTAssertEqual(field, "sourceReportId")
        }
    }

    func testExplicitNullClearsAnItemOverrideAndRevealsTheReportSource() async throws {
        let fixture = try StoreFixture()
        defer { fixture.remove() }

        let itemURL = "obsidian://open?vault=mdGit&file=Todo.md%23Specific"
        let reportURL = "obsidian://open?vault=mdGit&file=Todo.md%23Report"
        let store = try TodoStore(paths: fixture.paths)
        _ = try await store.importBatchData(
            reportBatchData(
                batchID: "item-override",
                reportID: "daily-summary-2026-08-03",
                generatedAt: "2026-08-03T10:00:00Z",
                items: [("todo", itemURL)]
            ),
            fileName: "item-override.todo.json"
        )
        _ = try await store.importBatchData(
            reportBatchData(
                batchID: "clear-item-override",
                reportID: "daily-summary-2026-08-03",
                generatedAt: "2026-08-03T11:00:00Z",
                batchSourceURL: reportURL,
                items: [("todo", nil)],
                nullSourceIDs: ["todo"]
            ),
            fileName: "clear-item-override.todo.json"
        )

        let snapshot = await store.currentSnapshot()
        let todo = try todo(withSourceID: "todo", in: snapshot)
        XCTAssertNil(todo.sourceURL)
        XCTAssertEqual(snapshot.resolvedSourceURL(for: todo)?.absoluteString, reportURL)
    }

    func testConflictingReportLinksAtTheSameGeneratedTimeAreRejected() async throws {
        let fixture = try StoreFixture()
        defer { fixture.remove() }

        let originalURL = "obsidian://open?vault=mdGit&file=Original.md"
        let store = try TodoStore(paths: fixture.paths)
        _ = try await store.importBatchData(
            reportBatchData(
                batchID: "report-source-a",
                reportID: "daily-summary-2026-08-03",
                generatedAt: "2026-08-03T10:00:00Z",
                batchSourceURL: originalURL,
                items: [("todo-a", nil)]
            ),
            fileName: "report-source-a.todo.json"
        )

        do {
            _ = try await store.importBatchData(
                reportBatchData(
                    batchID: "report-source-b",
                    reportID: "daily-summary-2026-08-03",
                    generatedAt: "2026-08-03T10:00:00Z",
                    batchSourceURL: "obsidian://open?vault=mdGit&file=Conflicting.md",
                    items: [("todo-b", nil)]
                ),
                fileName: "report-source-b.todo.json"
            )
            XCTFail("Expected equal-time report links to conflict")
        } catch TodoStoreError.reportSourceConflict(let reportID) {
            XCTAssertEqual(reportID, "daily-summary-2026-08-03")
        }

        let snapshot = await store.currentSnapshot()
        XCTAssertEqual(snapshot.reportSources.first?.sourceURL.absoluteString, originalURL)
        XCTAssertNil(snapshot.todos.first { $0.sourceKey.sourceID == "todo-b" })
    }

    func testUnsupportedSourceURLSchemeIsRejected() async throws {
        let fixture = try StoreFixture()
        defer { fixture.remove() }

        let store = try TodoStore(paths: fixture.paths)
        do {
            _ = try await store.importBatchData(
                reportBatchData(
                    batchID: "unsupported-source-url",
                    reportID: "daily-summary-2026-08-03",
                    generatedAt: "2026-08-03T10:00:00Z",
                    batchSourceURL: "file:///tmp/source.md",
                    items: [("todo", nil)]
                ),
                fileName: "unsupported-source-url.todo.json"
            )
            XCTFail("Expected an unsupported source URL scheme to be rejected")
        } catch TodoStoreError.invalidField(let field) {
            XCTAssertEqual(field, "sourceUrl")
        }
    }

    private func batchData(batchID: String, generatedAt: String, sourceURL: String?) -> Data {
        reportBatchData(
            batchID: batchID,
            reportID: "daily-summary-2026-08-03",
            generatedAt: generatedAt,
            items: [("stable-source-todo", sourceURL)]
        )
    }

    private func reportBatchData(
        batchID: String,
        reportID: String?,
        generatedAt: String,
        batchSourceURL: String? = nil,
        items: [(sourceID: String, sourceURL: String?)],
        nullSourceIDs: Set<String> = []
    ) -> Data {
        let encodedItems: [[String: Any]] = items.map { item in
            var encoded: [String: Any] = [
                "externalId": item.sourceID,
                "title": item.sourceID,
                "important": true,
                "urgent": false,
                "confidence": 0.91,
            ]
            if nullSourceIDs.contains(item.sourceID) {
                encoded["sourceUrl"] = NSNull()
            } else {
                encoded["sourceUrl"] = item.sourceURL
            }
            return encoded
        }

        var payload: [String: Any] = [
            "schemaVersion": 1,
            "sourceNamespace": "daily-knowledge",
            "batchId": batchID,
            "generatedAt": generatedAt,
            "items": encodedItems,
        ]
        payload["sourceReportId"] = reportID
        payload["sourceUrl"] = batchSourceURL
        return try! JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys])
    }

    private func todo(withSourceID sourceID: String, in snapshot: StoreSnapshot) throws -> TodoRecord {
        try XCTUnwrap(snapshot.todos.first { $0.sourceKey.sourceID == sourceID })
    }
}

private struct StoreFixture {
    let root: URL
    let paths: QuadridayPaths

    init() throws {
        root = FileManager.default.temporaryDirectory
            .appendingPathComponent("QuadridayTests-\(UUID().uuidString)", isDirectory: true)
        paths = try QuadridayPaths(rootDirectory: root)
    }

    func remove() {
        try? FileManager.default.removeItem(at: root)
    }
}
