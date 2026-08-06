import Foundation
import XCTest
@testable import FourQuadrantCore

final class TodoSearchTests: XCTestCase {
    func testSearchMatchesTitleIgnoringCaseDiacriticsAndWidth() {
        let todo = makeTodo(title: "Café ＡＰＩ Review")

        let results = TodoSearch.results(
            in: [todo],
            matching: "cafe api",
            locale: Locale(identifier: "en_US")
        )

        XCTAssertEqual(results.map(\.id), [todo.id])
    }

    func testSearchRequiresEveryTermButAllowsTermsAcrossFields() {
        let match = makeTodo(
            title: "推动下游重新刷数",
            excerpt: "验证已修复数据并完成闭环"
        )
        let partial = makeTodo(
            title: "推动下游重新刷数",
            excerpt: "等待新的执行窗口"
        )

        let results = TodoSearch.results(
            in: [partial, match],
            matching: "刷数 验证",
            locale: Locale(identifier: "zh-Hans")
        )

        XCTAssertEqual(results.map(\.id), [match.id])
    }

    func testSearchIncludesNotesReasonReportAndSourceIdentifiers() {
        let notes = makeTodo(title: "Notes", notes: "consumer migration")
        let reason = makeTodo(title: "Reason", reason: "blocks release")
        let report = makeTodo(title: "Report", reportID: "weekly-2026-08-03")
        let source = makeTodo(
            title: "Source",
            sourceID: "ticket-4821",
            namespace: "daily-knowledge"
        )

        XCTAssertEqual(
            TodoSearch.results(in: [notes], matching: "migration").map(\.id),
            [notes.id]
        )
        XCTAssertEqual(
            TodoSearch.results(in: [reason], matching: "release").map(\.id),
            [reason.id]
        )
        XCTAssertEqual(
            TodoSearch.results(in: [report], matching: "weekly-2026").map(\.id),
            [report.id]
        )
        XCTAssertEqual(
            TodoSearch.results(in: [source], matching: "4821 daily-knowledge").map(\.id),
            [source.id]
        )
    }

    func testSearchIncludesItemAndResolvedSourceURLs() {
        let itemURL = makeTodo(
            title: "Item URL",
            sourceURL: URL(
                string: "obsidian://open?vault=mdGit&file=Daily%2F2026-08-06.md"
            )
        )
        let reportURL = makeTodo(title: "Report URL")

        XCTAssertEqual(
            TodoSearch.results(in: [itemURL], matching: "mdGit 2026-08-06").map(\.id),
            [itemURL.id]
        )

        let results = TodoSearch.results(
            in: [reportURL],
            matching: "knowledge-vault weekly-summary",
            additionalFields: { _ in
                ["Obsidian · knowledge-vault · weekly-summary"]
            }
        )
        XCTAssertEqual(results.map(\.id), [reportURL.id])
    }

    func testTitleMatchesRankAheadOfSupportingTextMatches() {
        let bodyMatch = makeTodo(
            title: "Prepare release notes",
            notes: "verify downstream refresh",
            updatedAt: Date(timeIntervalSince1970: 200)
        )
        let titleContains = makeTodo(
            title: "Verify downstream refresh",
            updatedAt: Date(timeIntervalSince1970: 100)
        )
        let titleExact = makeTodo(
            title: "downstream refresh",
            updatedAt: Date(timeIntervalSince1970: 50)
        )

        let results = TodoSearch.results(
            in: [bodyMatch, titleContains, titleExact],
            matching: "downstream refresh"
        )

        XCTAssertEqual(results.map(\.id), [titleExact.id, titleContains.id, bodyMatch.id])
    }

    func testSearchReturnsTodosAcrossEveryState() {
        let active = makeTodo(title: "Global active")
        let pending = makeTodo(
            title: "Global pending",
            reviewStatus: .pending
        )
        let completed = makeTodo(
            title: "Global completed",
            lifecycle: .completed
        )
        let archived = makeTodo(
            title: "Global archived",
            lifecycle: .archived
        )
        let ignored = makeTodo(
            title: "Global ignored",
            reviewStatus: .rejected
        )

        let results = TodoSearch.results(
            in: [active, pending, completed, archived, ignored],
            matching: "Global"
        )

        XCTAssertEqual(
            Set(results.map(\.id)),
            Set([active.id, pending.id, completed.id, archived.id, ignored.id])
        )
    }

    func testMatchingContextReturnsTheFirstSupportingMatch() {
        let todo = makeTodo(
            title: "Investigate data issue",
            notes: "Ask the owner for context",
            excerpt: "The downstream refresh has not completed"
        )

        XCTAssertEqual(
            TodoSearch.matchingContext(for: todo, query: "refresh"),
            "The downstream refresh has not completed"
        )
    }

    func testBlankQueryReturnsNoResults() {
        XCTAssertTrue(
            TodoSearch.results(in: [makeTodo(title: "Any Todo")], matching: "  \n ").isEmpty
        )
    }

    private func makeTodo(
        title: String,
        notes: String? = nil,
        excerpt: String? = nil,
        reason: String? = nil,
        reportID: String? = nil,
        sourceURL: URL? = nil,
        sourceID: String = UUID().uuidString,
        namespace: String = "daily-report",
        lifecycle: TodoLifecycle = .active,
        reviewStatus: ReviewStatus = .accepted,
        updatedAt: Date = Date(timeIntervalSince1970: 100)
    ) -> TodoRecord {
        TodoRecord(
            sourceKey: SourceKey(namespace: namespace, sourceID: sourceID),
            sourceTitle: title,
            sourceNotes: notes,
            suggestedQuadrant: .importantNotUrgent,
            confidence: 0.9,
            reason: reason,
            sourceExcerpt: excerpt,
            sourceURL: sourceURL,
            sourceReportID: reportID,
            sourceGeneratedAt: Date(timeIntervalSince1970: 10),
            lastSeenBatchID: "search-tests",
            review: ReviewState(
                status: reviewStatus,
                origin: .automatic,
                changedAt: Date(timeIntervalSince1970: 10)
            ),
            lifecycle: lifecycle,
            createdAt: Date(timeIntervalSince1970: 10),
            updatedAt: updatedAt
        )
    }
}
