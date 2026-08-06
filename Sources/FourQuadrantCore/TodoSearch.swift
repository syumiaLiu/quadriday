import Foundation

public enum TodoSearch {
    public static func results(
        in todos: [TodoRecord],
        matching query: String,
        locale: Locale = .current,
        additionalFields: (TodoRecord) -> [String] = { _ in [] }
    ) -> [TodoRecord] {
        let normalizedQuery = normalize(query, locale: locale)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let terms = normalizedQuery
            .split(whereSeparator: \.isWhitespace)
            .map(String.init)

        guard !terms.isEmpty else { return [] }

        return todos
            .compactMap { todo -> (todo: TodoRecord, score: Int)? in
                guard let score = relevance(
                    of: todo,
                    normalizedQuery: normalizedQuery,
                    terms: terms,
                    locale: locale,
                    additionalFields: additionalFields(todo)
                ) else {
                    return nil
                }
                return (todo, score)
            }
            .sorted { left, right in
                if left.score != right.score {
                    return left.score > right.score
                }

                let leftState = statePriority(for: left.todo)
                let rightState = statePriority(for: right.todo)
                if leftState != rightState {
                    return leftState < rightState
                }

                if left.todo.updatedAt != right.todo.updatedAt {
                    return left.todo.updatedAt > right.todo.updatedAt
                }

                let titleOrder = left.todo.sourceTitle.localizedStandardCompare(
                    right.todo.sourceTitle
                )
                if titleOrder != .orderedSame {
                    return titleOrder == .orderedAscending
                }
                return left.todo.id.uuidString < right.todo.id.uuidString
            }
            .map(\.todo)
    }

    public static func matches(
        _ todo: TodoRecord,
        query: String,
        locale: Locale = .current
    ) -> Bool {
        !results(in: [todo], matching: query, locale: locale).isEmpty
    }

    public static func matchingContext(
        for todo: TodoRecord,
        query: String,
        locale: Locale = .current,
        additionalFields: [String] = []
    ) -> String? {
        let terms = normalize(query, locale: locale)
            .split(whereSeparator: \.isWhitespace)
            .map(String.init)
        guard !terms.isEmpty else { return nil }

        return (supportingFields(for: todo) + additionalFields).first { field in
            let normalizedField = normalize(field, locale: locale)
            return terms.contains { normalizedField.contains($0) }
        }
    }

    private static func relevance(
        of todo: TodoRecord,
        normalizedQuery: String,
        terms: [String],
        locale: Locale,
        additionalFields: [String]
    ) -> Int? {
        let normalizedFields = (searchableFields(for: todo) + additionalFields).map {
            normalize($0, locale: locale)
        }
        guard terms.allSatisfy({ term in
            normalizedFields.contains { $0.contains(term) }
        }) else {
            return nil
        }

        let title = normalize(todo.sourceTitle, locale: locale)
        var score = 0
        if title == normalizedQuery {
            score += 10_000
        } else if title.hasPrefix(normalizedQuery) {
            score += 7_000
        } else if title.contains(normalizedQuery) {
            score += 5_000
        }

        for term in terms {
            if title == term {
                score += 500
            } else if title.hasPrefix(term) {
                score += 300
            } else if title.contains(term) {
                score += 200
            } else {
                score += 50
            }
        }
        return score
    }

    private static func searchableFields(for todo: TodoRecord) -> [String] {
        [todo.sourceTitle] + supportingFields(for: todo)
    }

    private static func supportingFields(for todo: TodoRecord) -> [String] {
        var fields: [String] = [
            todo.sourceNotes,
            todo.sourceExcerpt,
            todo.reason,
            todo.sourceReportID,
            todo.sourceKey.sourceID,
            todo.sourceKey.namespace,
        ]
        .compactMap { value in
            guard let value else { return nil }
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }

        if let sourceURL = todo.sourceURL {
            fields.append(contentsOf: sourceFields(for: sourceURL))
        }
        return fields
    }

    private static func sourceFields(for url: URL) -> [String] {
        let rawValue = url.absoluteString
        guard let decodedValue = rawValue.removingPercentEncoding,
              decodedValue != rawValue else {
            return [rawValue]
        }
        return [decodedValue, rawValue]
    }

    private static func normalize(_ value: String, locale: Locale) -> String {
        value
            .folding(
                options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive],
                locale: locale
            )
            .lowercased(with: locale)
    }

    private static func statePriority(for todo: TodoRecord) -> Int {
        if todo.lifecycle == .completed { return 2 }
        if todo.lifecycle == .archived || todo.review.status == .rejected { return 3 }
        if todo.review.status == .pending { return 0 }
        return 1
    }
}
