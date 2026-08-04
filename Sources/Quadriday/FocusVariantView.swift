import FourQuadrantCore
import SwiftUI

struct FocusLayoutView: View {
    @EnvironmentObject private var model: AppModel
    let showsDetail: Bool

    var body: some View {
        GeometryReader { geometry in
            AnimatedDetailSidebar(
                isPresented: showsDetail,
                minimumContentWidth: 690,
                minimumDetailWidth: 270,
                idealDetailWidth: 310,
                maximumDetailWidth: 350
            ) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        AppHeader(
                            eyebrow: L10n.text("focus.header.eyebrow"),
                            title: L10n.text("focus.header.title"),
                            subtitle: L10n.text("focus.header.subtitle")
                        )

                        metrics

                        if let pending = model.pendingTodos.first {
                            PendingFocusBanner(todo: pending, remaining: model.pendingTodos.count - 1)
                        }

                        HStack(alignment: .top, spacing: 16) {
                            FocusNowPanel()
                                .frame(maxWidth: .infinity)
                            PlannedWorkPanel()
                                .frame(width: 330)
                        }

                        HStack(alignment: .top, spacing: 16) {
                            CompactBucket(quadrant: .notImportantUrgent)
                            CompactBucket(quadrant: .notImportantNotUrgent)
                        }
                    }
                    .padding(26)
                    .padding(.bottom, 24)
                }
                .frame(minWidth: 690)
                .frame(height: geometry.size.height)
                .background(
                    LinearGradient(
                        colors: [Color.blue.opacity(0.035), Color.clear],
                        startPoint: .topLeading,
                        endPoint: .center
                    )
                )
            } detail: {
                TodoDetailPanel(todo: model.selectedTodo, minimal: true)
                    .frame(height: geometry.size.height)
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
    }

    private var metrics: some View {
        HStack(spacing: 10) {
            MetricPill(value: model.todos(in: .importantUrgent).count, label: L10n.text("focus.metric.do_now"), tint: Quadrant.importantUrgent.tint)
            MetricPill(value: model.todos(in: .importantNotUrgent).count, label: L10n.text("focus.metric.plan"), tint: Quadrant.importantNotUrgent.tint)
            MetricPill(value: model.pendingTodos.count, label: L10n.text("focus.metric.pending"), tint: .orange)
            MetricPill(value: model.completedTodos.count, label: L10n.text("focus.metric.completed"), tint: .green)
            Spacer()
        }
    }
}

private struct MetricPill: View {
    let value: Int
    let label: String
    let tint: Color

    var body: some View {
        HStack(spacing: 7) {
            Text("\(value)")
                .font(.headline.monospacedDigit())
                .foregroundStyle(tint)
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(tint.opacity(0.08), in: Capsule())
    }
}

private struct PendingFocusBanner: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.openTodoDetail) private var openTodoDetail
    let todo: TodoRecord
    let remaining: Int

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "sparkles.rectangle.stack")
                .font(.title2)
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 3) {
                Text(L10n.format("focus.pending.uncertain_format", todo.sourceTitle))
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Text(
                    remaining > 0
                        ? L10n.format("focus.pending.remaining_format", remaining)
                        : L10n.text("focus.pending.ready_hint")
                )
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .todoDetailSelection(todo.id)
            Spacer()
            Button(L10n.text("common.view")) {
                openTodoDetail(todo.id)
            }
            Button(L10n.text("common.accept")) {
                model.accept(todo.id)
            }
            .buttonStyle(.borderedProminent)
            .tint(.orange)
        }
        .padding(14)
        .background(.orange.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))
        .overlay {
            RoundedRectangle(cornerRadius: 14)
                .stroke(.orange.opacity(0.18), lineWidth: 1)
        }
        .todoContextMenu(for: todo)
    }
}

private struct FocusNowPanel: View {
    @EnvironmentObject private var model: AppModel

    private var todos: [TodoRecord] {
        model.todos(in: .importantUrgent)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Label(L10n.text("focus.now.title"), systemImage: Quadrant.importantUrgent.symbol)
                        .font(.title3.bold())
                        .foregroundStyle(Quadrant.importantUrgent.tint)
                    Text(L10n.text("focus.now.subtitle"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text("\(todos.count)")
                    .font(.title2.bold().monospacedDigit())
                    .foregroundStyle(Quadrant.importantUrgent.tint)
            }

            if todos.isEmpty {
                ContentUnavailableView(L10n.text("focus.now.empty"), systemImage: "sun.max")
                    .frame(height: 180)
            } else {
                ForEach(todos) { todo in
                    TodoCard(todo: todo, showsReason: true)
                }
            }
        }
        .padding(20)
        .background(Quadrant.importantUrgent.tint.opacity(0.06), in: RoundedRectangle(cornerRadius: 20))
        .overlay {
            RoundedRectangle(cornerRadius: 20)
                .stroke(Quadrant.importantUrgent.tint.opacity(0.18), lineWidth: 1)
        }
        .dropDestination(for: String.self) { values, _ in
            guard let rawID = values.first, let id = UUID(uuidString: rawID) else { return false }
            model.moveTodo(id, to: .importantUrgent)
            return true
        }
    }
}

private struct PlannedWorkPanel: View {
    @EnvironmentObject private var model: AppModel

    private var todos: [TodoRecord] {
        model.todos(in: .importantNotUrgent)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            Label(L10n.text("focus.plan.title"), systemImage: Quadrant.importantNotUrgent.symbol)
                .font(.headline)
                .foregroundStyle(Quadrant.importantNotUrgent.tint)
            Text(L10n.text("focus.plan.subtitle"))
                .font(.caption)
                .foregroundStyle(.secondary)

            ForEach(todos) { todo in
                TodoCard(todo: todo, compact: true)
            }

            if todos.isEmpty {
                Text(L10n.text("focus.plan.empty_drop"))
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 30)
            }
            Spacer(minLength: 0)
        }
        .padding(17)
        .background(Quadrant.importantNotUrgent.tint.opacity(0.055), in: RoundedRectangle(cornerRadius: 18))
        .overlay {
            RoundedRectangle(cornerRadius: 18)
                .stroke(Quadrant.importantNotUrgent.tint.opacity(0.16), lineWidth: 1)
        }
        .dropDestination(for: String.self) { values, _ in
            guard let rawID = values.first, let id = UUID(uuidString: rawID) else { return false }
            model.moveTodo(id, to: .importantNotUrgent)
            return true
        }
    }
}

private struct CompactBucket: View {
    @EnvironmentObject private var model: AppModel
    let quadrant: Quadrant

    private var todos: [TodoRecord] { model.todos(in: quadrant) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(quadrant.title, systemImage: quadrant.symbol)
                    .font(.subheadline.bold())
                    .foregroundStyle(quadrant.tint)
                Spacer()
                Text("\(todos.count)")
                    .font(.caption.bold())
            }
            ForEach(todos.prefix(3)) { todo in
                TodoCard(todo: todo, compact: true)
            }
            if todos.count > 3 {
                Text(L10n.format("focus.bucket.more_format", todos.count - 3))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if todos.isEmpty {
                Text(L10n.text("focus.bucket.empty"))
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .padding(.vertical, 10)
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .padding(15)
        .background(quadrant.tint.opacity(0.045), in: RoundedRectangle(cornerRadius: 16))
        .dropDestination(for: String.self) { values, _ in
            guard let rawID = values.first, let id = UUID(uuidString: rawID) else { return false }
            model.moveTodo(id, to: quadrant)
            return true
        }
    }
}
