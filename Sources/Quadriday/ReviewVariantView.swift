import FourQuadrantCore
import SwiftUI

struct ReviewLayoutView: View {
    @EnvironmentObject private var model: AppModel
    let showsDetail: Bool

    var body: some View {
        AnimatedDetailSidebar(
            isPresented: showsDetail,
            minimumContentWidth: 770,
            minimumDetailWidth: 250,
            idealDetailWidth: 290,
            maximumDetailWidth: 340
        ) {
            HSplitView {
                reviewQueue
                    .frame(minWidth: 250, idealWidth: 290, maxWidth: 340)

                board
                    .frame(minWidth: 520)
            }
        } detail: {
            TodoDetailPanel(todo: model.selectedTodo, minimal: true)
        }
        .background(QuadridayTheme.background)
    }

    private var reviewQueue: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text(L10n.text("review.inbox.eyebrow"))
                    .font(.caption2.bold())
                    .tracking(1.4)
                    .foregroundStyle(.orange)
                Text(L10n.text("review.inbox.title"))
                    .font(.title3.bold())
                Text(L10n.text("review.inbox.subtitle"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.top, 18)

            Divider()

            ScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(model.pendingTodos) { todo in
                        PendingTodoRow(todo: todo, dense: true)
                    }

                    if model.pendingTodos.isEmpty {
                        ContentUnavailableView(
                            L10n.text("review.inbox.empty_title"),
                            systemImage: "tray",
                            description: Text(L10n.text("review.inbox.empty_description"))
                        )
                        .frame(minHeight: 280)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 12)
            }

            Divider()

            HStack {
                Label(
                    L10n.format("review.inbox.imported_batches_format", model.snapshot.batches.count),
                    systemImage: "tray.and.arrow.down"
                )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
        }
        .background(QuadridayTheme.background)
    }

    private var board: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(L10n.text("review.board.title"))
                        .font(.title2.bold())
                    Text(L10n.text("review.board.subtitle"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(L10n.format("review.board.active_count_format", model.activeTodos.count))
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 18)
            .padding(.top, 18)

            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(Quadrant.allCases) { quadrant in
                        QuadrantDropZone(
                            quadrant: quadrant,
                            compact: true,
                            showsReasons: false
                        )
                        .frame(width: 250)
                        .frame(minHeight: 520)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 20)
            }
        }
        .background(QuadridayTheme.background)
    }
}
