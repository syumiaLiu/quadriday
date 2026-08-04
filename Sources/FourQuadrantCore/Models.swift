import Foundation

public enum Quadrant: String, Codable, CaseIterable, Identifiable, Sendable {
    case importantUrgent
    case importantNotUrgent
    case notImportantUrgent
    case notImportantNotUrgent

    public var id: String { rawValue }

    public init(important: Bool, urgent: Bool) {
        switch (important, urgent) {
        case (true, true):
            self = .importantUrgent
        case (true, false):
            self = .importantNotUrgent
        case (false, true):
            self = .notImportantUrgent
        case (false, false):
            self = .notImportantNotUrgent
        }
    }

    public var isImportant: Bool {
        self == .importantUrgent || self == .importantNotUrgent
    }

    public var isUrgent: Bool {
        self == .importantUrgent || self == .notImportantUrgent
    }
}

public struct SourceKey: Codable, Hashable, Sendable {
    public let namespace: String
    public let sourceID: String

    public init(namespace: String, sourceID: String) {
        self.namespace = namespace
        self.sourceID = sourceID
    }
}

public enum ReviewStatus: String, Codable, Sendable {
    case pending
    case accepted
    case rejected
}

public enum ReviewOrigin: String, Codable, Sendable {
    case automatic
    case user
}

public struct ReviewState: Codable, Sendable {
    public var status: ReviewStatus
    public var origin: ReviewOrigin
    public var changedAt: Date

    public init(status: ReviewStatus, origin: ReviewOrigin, changedAt: Date) {
        self.status = status
        self.origin = origin
        self.changedAt = changedAt
    }
}

public struct ManualPlacement: Codable, Sendable {
    public var quadrant: Quadrant
    public var changedAt: Date

    public init(quadrant: Quadrant, changedAt: Date) {
        self.quadrant = quadrant
        self.changedAt = changedAt
    }
}

public enum TodoLifecycle: String, Codable, Sendable {
    case active
    case completed
    case archived
}

public struct TodoRecord: Codable, Identifiable, Sendable {
    public let id: UUID
    public let sourceKey: SourceKey

    // Source-owned facts. A newer import may update these fields.
    public var sourceTitle: String
    public var sourceNotes: String?
    public var sourceDueAt: Date?
    public var suggestedQuadrant: Quadrant
    public var confidence: Double
    public var reason: String?
    public var sourceExcerpt: String?
    public var sourceURL: URL?
    public var sourceReportID: String?
    public var sourceGeneratedAt: Date
    public var lastSeenBatchID: String

    // User-owned state. Re-imports must never overwrite these fields.
    public var manualPlacement: ManualPlacement?
    public var review: ReviewState
    public var lifecycle: TodoLifecycle
    public var completedAt: Date?

    public let createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        sourceKey: SourceKey,
        sourceTitle: String,
        sourceNotes: String? = nil,
        sourceDueAt: Date? = nil,
        suggestedQuadrant: Quadrant,
        confidence: Double,
        reason: String? = nil,
        sourceExcerpt: String? = nil,
        sourceURL: URL? = nil,
        sourceReportID: String? = nil,
        sourceGeneratedAt: Date,
        lastSeenBatchID: String,
        manualPlacement: ManualPlacement? = nil,
        review: ReviewState,
        lifecycle: TodoLifecycle = .active,
        completedAt: Date? = nil,
        createdAt: Date,
        updatedAt: Date
    ) {
        self.id = id
        self.sourceKey = sourceKey
        self.sourceTitle = sourceTitle
        self.sourceNotes = sourceNotes
        self.sourceDueAt = sourceDueAt
        self.suggestedQuadrant = suggestedQuadrant
        self.confidence = confidence
        self.reason = reason
        self.sourceExcerpt = sourceExcerpt
        self.sourceURL = sourceURL
        self.sourceReportID = sourceReportID
        self.sourceGeneratedAt = sourceGeneratedAt
        self.lastSeenBatchID = lastSeenBatchID
        self.manualPlacement = manualPlacement
        self.review = review
        self.lifecycle = lifecycle
        self.completedAt = completedAt
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public var effectiveQuadrant: Quadrant {
        manualPlacement?.quadrant ?? suggestedQuadrant
    }
}

public struct BatchReceipt: Codable, Identifiable, Sendable {
    public var id: String { "\(sourceNamespace)#\(batchID)" }

    public let sourceNamespace: String
    public let batchID: String
    public let contentSHA256: String
    public let generatedAt: Date
    public let importedAt: Date
    public let fileName: String
    public let insertedCount: Int
    public let updatedCount: Int

    public init(
        sourceNamespace: String,
        batchID: String,
        contentSHA256: String,
        generatedAt: Date,
        importedAt: Date,
        fileName: String,
        insertedCount: Int,
        updatedCount: Int
    ) {
        self.sourceNamespace = sourceNamespace
        self.batchID = batchID
        self.contentSHA256 = contentSHA256
        self.generatedAt = generatedAt
        self.importedAt = importedAt
        self.fileName = fileName
        self.insertedCount = insertedCount
        self.updatedCount = updatedCount
    }
}

public struct ReportSourceKey: Codable, Hashable, Sendable {
    public let namespace: String
    public let reportID: String

    public init(namespace: String, reportID: String) {
        self.namespace = namespace
        self.reportID = reportID
    }
}

public struct ReportSourceRecord: Codable, Identifiable, Sendable {
    public var id: ReportSourceKey { key }

    public let key: ReportSourceKey
    public var sourceURL: URL
    public var sourceGeneratedAt: Date
    public var lastSeenBatchID: String

    public init(
        key: ReportSourceKey,
        sourceURL: URL,
        sourceGeneratedAt: Date,
        lastSeenBatchID: String
    ) {
        self.key = key
        self.sourceURL = sourceURL
        self.sourceGeneratedAt = sourceGeneratedAt
        self.lastSeenBatchID = lastSeenBatchID
    }
}

public struct DeletedTodoRecord: Codable, Sendable {
    public let sourceKey: SourceKey
    public var deletedAt: Date

    public init(sourceKey: SourceKey, deletedAt: Date) {
        self.sourceKey = sourceKey
        self.deletedAt = deletedAt
    }
}

public struct StoreSnapshot: Codable, Sendable {
    public var schemaVersion: Int
    public var todos: [TodoRecord]
    public var batches: [BatchReceipt]
    public var reportSources: [ReportSourceRecord]
    public var deletedTodos: [DeletedTodoRecord]

    public init(
        schemaVersion: Int = 1,
        todos: [TodoRecord] = [],
        batches: [BatchReceipt] = [],
        reportSources: [ReportSourceRecord] = [],
        deletedTodos: [DeletedTodoRecord] = []
    ) {
        self.schemaVersion = schemaVersion
        self.todos = todos
        self.batches = batches
        self.reportSources = reportSources
        self.deletedTodos = deletedTodos
    }

    private enum CodingKeys: String, CodingKey {
        case schemaVersion
        case todos
        case batches
        case reportSources
        case deletedTodos
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try container.decode(Int.self, forKey: .schemaVersion)
        todos = try container.decodeIfPresent([TodoRecord].self, forKey: .todos) ?? []
        batches = try container.decodeIfPresent([BatchReceipt].self, forKey: .batches) ?? []
        reportSources = try container.decodeIfPresent(
            [ReportSourceRecord].self,
            forKey: .reportSources
        ) ?? []
        deletedTodos = try container.decodeIfPresent(
            [DeletedTodoRecord].self,
            forKey: .deletedTodos
        ) ?? []
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(schemaVersion, forKey: .schemaVersion)
        try container.encode(todos, forKey: .todos)
        try container.encode(batches, forKey: .batches)
        try container.encode(reportSources, forKey: .reportSources)
        try container.encode(deletedTodos, forKey: .deletedTodos)
    }

    public func resolvedSourceURL(for todo: TodoRecord) -> URL? {
        if let sourceURL = todo.sourceURL {
            return sourceURL
        }
        guard let reportID = todo.sourceReportID?.trimmingCharacters(in: .whitespacesAndNewlines),
              !reportID.isEmpty else {
            return nil
        }

        let key = ReportSourceKey(namespace: todo.sourceKey.namespace, reportID: reportID)
        if let reportSource = reportSources.first(where: { $0.key == key })?.sourceURL {
            return reportSource
        }

        return nil
    }
}

public struct InboxBatch: Codable, Sendable {
    public let schemaVersion: Int
    public let sourceNamespace: String
    public let batchID: String
    public let sourceReportID: String?
    public let sourceURL: URL?
    public let generatedAt: Date
    public let items: [InboxItem]

    enum CodingKeys: String, CodingKey {
        case schemaVersion
        case sourceNamespace
        case batchID = "batchId"
        case sourceReportID = "sourceReportId"
        case sourceURL = "sourceUrl"
        case generatedAt
        case items
    }
}

public enum SourceURLUpdate: Sendable {
    case absent
    case clear
    case value(URL)
}

public struct InboxItem: Codable, Sendable {
    public let sourceID: String
    public let title: String
    public let notes: String?
    public let dueAt: Date?
    public let important: Bool
    public let urgent: Bool
    public let confidence: Double
    public let reason: String?
    public let sourceExcerpt: String?
    public let sourceURLUpdate: SourceURLUpdate

    public var sourceURL: URL? {
        guard case .value(let sourceURL) = sourceURLUpdate else {
            return nil
        }
        return sourceURL
    }

    enum CodingKeys: String, CodingKey {
        case sourceID = "externalId"
        case title
        case notes
        case dueAt
        case important
        case urgent
        case confidence
        case reason
        case sourceExcerpt
        case sourceURL = "sourceUrl"
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        sourceID = try container.decode(String.self, forKey: .sourceID)
        title = try container.decode(String.self, forKey: .title)
        notes = try container.decodeIfPresent(String.self, forKey: .notes)
        dueAt = try container.decodeIfPresent(Date.self, forKey: .dueAt)
        important = try container.decode(Bool.self, forKey: .important)
        urgent = try container.decode(Bool.self, forKey: .urgent)
        confidence = try container.decode(Double.self, forKey: .confidence)
        reason = try container.decodeIfPresent(String.self, forKey: .reason)
        sourceExcerpt = try container.decodeIfPresent(String.self, forKey: .sourceExcerpt)

        if !container.contains(.sourceURL) {
            sourceURLUpdate = .absent
        } else if try container.decodeNil(forKey: .sourceURL) {
            sourceURLUpdate = .clear
        } else {
            sourceURLUpdate = .value(try container.decode(URL.self, forKey: .sourceURL))
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(sourceID, forKey: .sourceID)
        try container.encode(title, forKey: .title)
        try container.encodeIfPresent(notes, forKey: .notes)
        try container.encodeIfPresent(dueAt, forKey: .dueAt)
        try container.encode(important, forKey: .important)
        try container.encode(urgent, forKey: .urgent)
        try container.encode(confidence, forKey: .confidence)
        try container.encodeIfPresent(reason, forKey: .reason)
        try container.encodeIfPresent(sourceExcerpt, forKey: .sourceExcerpt)
        switch sourceURLUpdate {
        case .absent:
            break
        case .clear:
            try container.encodeNil(forKey: .sourceURL)
        case .value(let sourceURL):
            try container.encode(sourceURL, forKey: .sourceURL)
        }
    }
}

public struct ImportOutcome: Sendable {
    public let batchID: String
    public let insertedCount: Int
    public let updatedCount: Int
    public let pendingCount: Int
    public let wasDuplicate: Bool

    public init(
        batchID: String,
        insertedCount: Int,
        updatedCount: Int,
        pendingCount: Int,
        wasDuplicate: Bool
    ) {
        self.batchID = batchID
        self.insertedCount = insertedCount
        self.updatedCount = updatedCount
        self.pendingCount = pendingCount
        self.wasDuplicate = wasDuplicate
    }
}

public struct InboxScanResult: Sendable {
    public let scannedFiles: Int
    public let importedBatches: Int
    public let duplicateBatches: Int
    public let failedBatches: Int
    public let insertedTodos: Int
    public let updatedTodos: Int
    public let pendingTodos: Int

    public init(
        scannedFiles: Int = 0,
        importedBatches: Int = 0,
        duplicateBatches: Int = 0,
        failedBatches: Int = 0,
        insertedTodos: Int = 0,
        updatedTodos: Int = 0,
        pendingTodos: Int = 0
    ) {
        self.scannedFiles = scannedFiles
        self.importedBatches = importedBatches
        self.duplicateBatches = duplicateBatches
        self.failedBatches = failedBatches
        self.insertedTodos = insertedTodos
        self.updatedTodos = updatedTodos
        self.pendingTodos = pendingTodos
    }
}
