import FourQuadrantCore
import SwiftUI

private enum MatrixSection: String, CaseIterable, Identifiable {
    case board
    case review
    case completed
    case imports

    var id: String { rawValue }

    var title: String {
        switch self {
        case .board: L10n.text("matrix.section.board")
        case .review: L10n.text("matrix.section.review")
        case .completed: L10n.text("matrix.section.completed")
        case .imports: L10n.text("matrix.section.imports")
        }
    }

    var symbol: String {
        switch self {
        case .board: "square.grid.2x2"
        case .review: "tray.full"
        case .completed: "checkmark.circle"
        case .imports: "clock.arrow.circlepath"
        }
    }
}

struct MatrixLayoutView: View {
    @EnvironmentObject private var model: AppModel
    @State private var section = MatrixSection.board
    let showsDetail: Bool

    var body: some View {
        Group {
            if showsDetail {
                NavigationSplitView {
                    sidebar
                } content: {
                    sectionContent
                } detail: {
                    TodoDetailPanel(todo: model.selectedTodo)
                        .navigationSplitViewColumnWidth(min: 260, ideal: 320, max: 390)
                }
            } else {
                NavigationSplitView {
                    sidebar
                } detail: {
                    sectionContent
                }
            }
        }
    }

    private var sidebar: some View {
        List(selection: $section) {
            Section(L10n.text("matrix.sidebar.workspace")) {
                ForEach(MatrixSection.allCases) { item in
                    Label(item.title, systemImage: item.symbol)
                        .badge(badgeCount(for: item))
                        .tag(item)
                }
            }

            Section(L10n.text("matrix.sidebar.today")) {
                ForEach(Quadrant.allCases) { quadrant in
                    HStack {
                        Circle()
                            .fill(quadrant.tint)
                            .frame(width: 8, height: 8)
                        Text(quadrant.title)
                        Spacer()
                        Text("\(model.todos(in: quadrant).count)")
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .navigationTitle(L10n.text("matrix.navigation.title"))
        .navigationSplitViewColumnWidth(min: 180, ideal: 210, max: 250)
    }

    @ViewBuilder
    private var sectionContent: some View {
        Group {
            switch section {
            case .board:
                MatrixBoardContent()
            case .review:
                ReviewInboxContent()
            case .completed:
                CompletedContent()
            case .imports:
                ImportHistoryContent()
            }
        }
        .navigationSplitViewColumnWidth(min: 580, ideal: 760)
    }

    private func badgeCount(for section: MatrixSection) -> Int {
        switch section {
        case .board: model.activeTodos.count
        case .review: model.pendingTodos.count
        case .completed: model.completedTodos.count
        case .imports: model.snapshot.batches.count
        }
    }
}

private struct MatrixBoardContent: View {
    @EnvironmentObject private var model: AppModel
    private let columns = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                AppHeader(
                    eyebrow: Date().formatted(
                        Date.FormatStyle(date: .complete, time: .omitted)
                            .locale(L10n.locale)
                    ),
                    title: L10n.text("matrix.board.title"),
                    subtitle: L10n.text("matrix.board.subtitle")
                )

                if !model.pendingTodos.isEmpty {
                    HStack {
                        Image(systemName: "sparkles")
                            .foregroundStyle(.orange)
                        Text(L10n.format("matrix.board.pendingCount", model.pendingTodos.count))
                            .font(.subheadline.weight(.semibold))
                        Text(L10n.text("matrix.board.pendingHint"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                    }
                    .padding(12)
                    .background(.orange.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
                }

                LazyVGrid(columns: columns, spacing: 14) {
                    ForEach(Quadrant.allCases) { quadrant in
                        QuadrantDropZone(quadrant: quadrant)
                            .frame(minHeight: 275, idealHeight: 330)
                    }
                }
            }
            .padding(22)
            .padding(.bottom, 18)
        }
        .background(QuadridayTheme.background)
    }
}

private struct ReviewInboxContent: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                AppHeader(
                    eyebrow: L10n.text("matrix.review.eyebrow"),
                    title: L10n.text("matrix.review.title"),
                    subtitle: L10n.text("matrix.review.subtitle")
                )

                if model.pendingTodos.isEmpty {
                    ContentUnavailableView(
                        L10n.text("matrix.review.empty.title"),
                        systemImage: "checkmark.seal",
                        description: Text(L10n.text("matrix.review.empty.description"))
                    )
                    .frame(minHeight: 360)
                } else {
                    ForEach(model.pendingTodos) { todo in
                        PendingTodoRow(todo: todo)
                    }
                }
            }
            .padding(22)
            .padding(.bottom, 18)
        }
    }
}

private struct CompletedContent: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                AppHeader(
                    eyebrow: L10n.text("matrix.completed.eyebrow"),
                    title: L10n.text("matrix.completed.title"),
                    subtitle: L10n.text("matrix.completed.subtitle")
                )

                if model.completedTodos.isEmpty {
                    ContentUnavailableView(
                        L10n.text("matrix.completed.empty.title"),
                        systemImage: "checkmark.circle"
                    )
                    .frame(minHeight: 360)
                } else {
                    ForEach(model.completedTodos) { todo in
                        TodoCard(todo: todo, showsReason: true)
                    }
                }
            }
            .padding(22)
            .padding(.bottom, 18)
        }
    }
}

private struct ImportHistoryContent: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                AppHeader(
                    eyebrow: L10n.text("matrix.imports.eyebrow"),
                    title: L10n.text("matrix.imports.title"),
                    subtitle: L10n.text("matrix.imports.subtitle")
                )

                if model.snapshot.batches.isEmpty {
                    ContentUnavailableView(
                        L10n.text("matrix.imports.empty.title"),
                        systemImage: "tray.and.arrow.down"
                    )
                    .frame(minHeight: 360)
                } else {
                    ForEach(model.snapshot.batches.reversed()) { batch in
                        HStack(spacing: 14) {
                            Image(systemName: "doc.badge.arrow.up")
                                .font(.title2)
                                .foregroundStyle(.blue)
                                .frame(width: 34)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(batch.batchID)
                                    .font(.body.weight(.semibold))
                                Text(
                                    L10n.format(
                                        "matrix.imports.batchSummary",
                                        batch.insertedCount,
                                        batch.updatedCount,
                                        batch.fileName
                                    )
                                )
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(
                                batch.importedAt.formatted(
                                    Date.FormatStyle(date: .abbreviated, time: .shortened)
                                        .locale(L10n.locale)
                                )
                            )
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        }
                        .padding(14)
                        .background(QuadridayTheme.raised, in: RoundedRectangle(cornerRadius: 13))
                    }
                }
            }
            .padding(22)
            .padding(.bottom, 18)
        }
    }
}
