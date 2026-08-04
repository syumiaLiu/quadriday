import CryptoKit
import Foundation

private enum CoreLanguage {
    static var isEnglish: Bool {
        Locale.preferredLanguages.first?.lowercased().hasPrefix("en") == true
    }

    static func text(zhHans: String, en: String) -> String {
        isEnglish ? en : zhHans
    }
}

public struct QuadridayPaths: Sendable {
    public static let storeFileName = "store-v1.json"
    public static let legacyStoreFileName = "PROTOTYPE-store-v1.json"

    public let rootDirectory: URL
    public let inboxDirectory: URL
    public let processedDirectory: URL
    public let failedDirectory: URL
    public let storeURL: URL

    public init(rootDirectory: URL, storeFileName: String = QuadridayPaths.storeFileName) throws {
        self.rootDirectory = rootDirectory
        inboxDirectory = rootDirectory.appendingPathComponent("Inbox", isDirectory: true)
        processedDirectory = rootDirectory.appendingPathComponent("Processed", isDirectory: true)
        failedDirectory = rootDirectory.appendingPathComponent("Failed", isDirectory: true)
        storeURL = rootDirectory.appendingPathComponent(storeFileName)

        for directory in [rootDirectory, inboxDirectory, processedDirectory, failedDirectory] {
            try FileManager.default.createDirectory(
                at: directory,
                withIntermediateDirectories: true
            )
        }
    }

    public static func environmentDefault() throws -> QuadridayPaths {
        let environment = ProcessInfo.processInfo.environment
        if let override = environment["QUADRIDAY_HOME"], !override.isEmpty {
            return try paths(forConfiguredRoot: URL(fileURLWithPath: override, isDirectory: true))
        }
        if let legacyOverride = environment["FOURQ_PROTOTYPE_HOME"], !legacyOverride.isEmpty {
            return try paths(forConfiguredRoot: URL(fileURLWithPath: legacyOverride, isDirectory: true))
        }

        let applicationSupport = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let rootDirectory = applicationSupport.appendingPathComponent("Quadriday", isDirectory: true)
        let legacyRootDirectory = applicationSupport
            .appendingPathComponent("FourQuadrantPrototype", isDirectory: true)
            .appendingPathComponent("PROTOTYPE_DATA_WIPE_ME", isDirectory: true)

        let fileManager = FileManager.default
        let storeURL = rootDirectory.appendingPathComponent(storeFileName)
        let legacyStoreURL = legacyRootDirectory.appendingPathComponent(legacyStoreFileName)

        if fileManager.fileExists(atPath: storeURL.path) {
            return try QuadridayPaths(rootDirectory: rootDirectory)
        }

        if fileManager.fileExists(atPath: legacyStoreURL.path) {
            if !fileManager.fileExists(atPath: rootDirectory.path) {
                do {
                    try migrateLegacyData(
                        from: legacyRootDirectory,
                        legacyStoreURL: legacyStoreURL,
                        to: rootDirectory
                    )
                    return try QuadridayPaths(rootDirectory: rootDirectory)
                } catch {
                    writeMigrationWarning(error)
                }
            }

            // Never overwrite a partially populated new directory. Falling back
            // keeps the existing store usable while leaving both roots intact.
            return try QuadridayPaths(
                rootDirectory: legacyRootDirectory,
                storeFileName: legacyStoreFileName
            )
        }

        return try QuadridayPaths(rootDirectory: rootDirectory)
    }

    private static func paths(forConfiguredRoot rootDirectory: URL) throws -> QuadridayPaths {
        let fileManager = FileManager.default
        let currentStore = rootDirectory.appendingPathComponent(storeFileName)
        let legacyStore = rootDirectory.appendingPathComponent(legacyStoreFileName)
        let selectedStoreName = !fileManager.fileExists(atPath: currentStore.path)
            && fileManager.fileExists(atPath: legacyStore.path)
            ? legacyStoreFileName
            : storeFileName
        return try QuadridayPaths(
            rootDirectory: rootDirectory,
            storeFileName: selectedStoreName
        )
    }

    private static func migrateLegacyData(
        from legacyRootDirectory: URL,
        legacyStoreURL: URL,
        to rootDirectory: URL
    ) throws {
        let fileManager = FileManager.default
        let stagingDirectory = rootDirectory
            .deletingLastPathComponent()
            .appendingPathComponent(".Quadriday-migration-\(UUID().uuidString)", isDirectory: true)

        defer {
            if fileManager.fileExists(atPath: stagingDirectory.path) {
                try? fileManager.removeItem(at: stagingDirectory)
            }
        }

        try fileManager.copyItem(at: legacyRootDirectory, to: stagingDirectory)
        let stagedLegacyStore = stagingDirectory.appendingPathComponent(legacyStoreFileName)
        let stagedStore = stagingDirectory.appendingPathComponent(storeFileName)
        try fileManager.moveItem(at: stagedLegacyStore, to: stagedStore)

        let legacyData = try Data(contentsOf: legacyStoreURL)
        let stagedData = try Data(contentsOf: stagedStore)
        guard SHA256.hash(data: legacyData) == SHA256.hash(data: stagedData) else {
            throw QuadridayMigrationError.storeChecksumMismatch
        }

        let legacySnapshot = try TodoStore.loadSnapshot(from: legacyStoreURL)
        let stagedSnapshot = try TodoStore.loadSnapshot(from: stagedStore)
        guard legacySnapshot.todos.count == stagedSnapshot.todos.count,
              legacySnapshot.batches.count == stagedSnapshot.batches.count else {
            throw QuadridayMigrationError.storeCountMismatch
        }

        try fileManager.moveItem(at: stagingDirectory, to: rootDirectory)
        let marker = rootDirectory.appendingPathComponent(".migrated-from-FourQuadrantPrototype")
        try Data(Date().ISO8601Format().utf8).write(to: marker, options: .atomic)
    }

    private static func writeMigrationWarning(_ error: Error) {
        let message = "Quadriday: legacy data migration was skipped: \(error.localizedDescription)\n"
        FileHandle.standardError.write(Data(message.utf8))
    }
}

private enum QuadridayMigrationError: LocalizedError {
    case storeChecksumMismatch
    case storeCountMismatch

    var errorDescription: String? {
        switch self {
        case .storeChecksumMismatch:
            "The migrated store checksum did not match the legacy store"
        case .storeCountMismatch:
            "The migrated Todo or batch count did not match the legacy store"
        }
    }
}

public enum TodoStoreError: LocalizedError {
    case unsupportedSchema(Int)
    case invalidField(String)
    case duplicateSourceID(String)
    case invalidConfidence(Double)
    case batchIDCollision(String)
    case reportSourceConflict(String)
    case missingTodo(UUID)

    public var errorDescription: String? {
        switch self {
        case .unsupportedSchema(let version):
            return CoreLanguage.text(
                zhHans: "不支持 schemaVersion=\(version)，当前只支持 1",
                en: "Unsupported schemaVersion=\(version); only version 1 is supported"
            )
        case .invalidField(let field):
            return CoreLanguage.text(
                zhHans: "字段 \(field) 不能为空",
                en: "Field \(field) cannot be empty"
            )
        case .duplicateSourceID(let sourceID):
            return CoreLanguage.text(
                zhHans: "同一批次内 externalId 重复：\(sourceID)",
                en: "Duplicate externalId in the same batch: \(sourceID)"
            )
        case .invalidConfidence(let value):
            return CoreLanguage.text(
                zhHans: "confidence 必须位于 0...1，收到 \(value)",
                en: "confidence must be between 0 and 1; received \(value)"
            )
        case .batchIDCollision(let batchID):
            return CoreLanguage.text(
                zhHans: "batchId \(batchID) 已导入，但文件内容不同",
                en: "batchId \(batchID) was already imported with different content"
            )
        case .reportSourceConflict(let reportID):
            return CoreLanguage.text(
                zhHans: "来源报告 \(reportID) 在同一生成时间包含不同链接",
                en: "Source report \(reportID) has conflicting links at the same generated time"
            )
        case .missingTodo(let id):
            return CoreLanguage.text(
                zhHans: "找不到 Todo：\(id.uuidString)",
                en: "Todo not found: \(id.uuidString)"
            )
        }
    }
}

public actor TodoStore {
    public static let automaticReviewThreshold = 0.75

    public let paths: QuadridayPaths
    private var snapshot: StoreSnapshot

    public init(paths: QuadridayPaths) throws {
        self.paths = paths
        snapshot = try Self.loadSnapshot(from: paths.storeURL)
    }

    public func currentSnapshot() -> StoreSnapshot {
        snapshot
    }

    public func processInbox(now: Date = Date()) -> InboxScanResult {
        let files: [URL]
        do {
            files = try FileManager.default
                .contentsOfDirectory(
                    at: paths.inboxDirectory,
                    includingPropertiesForKeys: [.isRegularFileKey],
                    options: [.skipsHiddenFiles]
                )
                .filter { $0.lastPathComponent.hasSuffix(".todo.json") }
                .sorted { $0.lastPathComponent < $1.lastPathComponent }
        } catch {
            return InboxScanResult(failedBatches: 1)
        }

        var imported = 0
        var duplicates = 0
        var failures = 0
        var inserted = 0
        var updated = 0
        var pending = 0

        for file in files {
            do {
                let data = try Data(contentsOf: file)
                let outcome = try importBatchData(data, fileName: file.lastPathComponent, now: now)
                if outcome.wasDuplicate {
                    duplicates += 1
                } else {
                    imported += 1
                }
                inserted += outcome.insertedCount
                updated += outcome.updatedCount
                pending += outcome.pendingCount
                _ = try move(file, into: paths.processedDirectory)
            } catch {
                failures += 1
                let failedURL = (try? move(file, into: paths.failedDirectory)) ?? file
                let message = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
                let sidecar = failedURL.appendingPathExtension("error.txt")
                try? Data(message.utf8).write(to: sidecar, options: .atomic)
            }
        }

        return InboxScanResult(
            scannedFiles: files.count,
            importedBatches: imported,
            duplicateBatches: duplicates,
            failedBatches: failures,
            insertedTodos: inserted,
            updatedTodos: updated,
            pendingTodos: pending
        )
    }

    public func importBatchData(
        _ data: Data,
        fileName: String,
        now: Date = Date()
    ) throws -> ImportOutcome {
        let batch = try Self.decoder.decode(InboxBatch.self, from: data)
        try validate(batch)

        let contentHash = Self.sha256(data)
        let receiptID = "\(batch.sourceNamespace)#\(batch.batchID)"

        if let receipt = snapshot.batches.first(where: { $0.id == receiptID }) {
            guard receipt.contentSHA256 == contentHash else {
                throw TodoStoreError.batchIDCollision(batch.batchID)
            }
            return ImportOutcome(
                batchID: batch.batchID,
                insertedCount: 0,
                updatedCount: 0,
                pendingCount: 0,
                wasDuplicate: true
            )
        }

        var draft = snapshot
        var indexBySourceKey = Dictionary(
            uniqueKeysWithValues: draft.todos.indices.map { (draft.todos[$0].sourceKey, $0) }
        )
        let deletedSourceKeys = Set(draft.deletedTodos.map(\.sourceKey))
        var insertedCount = 0
        var updatedCount = 0
        var pendingCount = 0

        if let sourceURL = batch.sourceURL,
           let reportID = batch.sourceReportID?.trimmingCharacters(in: .whitespacesAndNewlines),
           !reportID.isEmpty {
            let reportKey = ReportSourceKey(
                namespace: batch.sourceNamespace,
                reportID: reportID
            )
            var reportSources = draft.reportSources
            if let index = reportSources.firstIndex(where: { $0.key == reportKey }) {
                if batch.generatedAt == reportSources[index].sourceGeneratedAt,
                   sourceURL.absoluteString != reportSources[index].sourceURL.absoluteString {
                    throw TodoStoreError.reportSourceConflict(reportID)
                }
                if batch.generatedAt > reportSources[index].sourceGeneratedAt {
                    reportSources[index].sourceURL = sourceURL
                    reportSources[index].sourceGeneratedAt = batch.generatedAt
                    reportSources[index].lastSeenBatchID = batch.batchID
                } else if batch.generatedAt == reportSources[index].sourceGeneratedAt {
                    reportSources[index].lastSeenBatchID = batch.batchID
                }
            } else {
                reportSources.append(
                    ReportSourceRecord(
                        key: reportKey,
                        sourceURL: sourceURL,
                        sourceGeneratedAt: batch.generatedAt,
                        lastSeenBatchID: batch.batchID
                    )
                )
            }
            draft.reportSources = reportSources
        }

        for item in batch.items {
            let key = SourceKey(namespace: batch.sourceNamespace, sourceID: item.sourceID)
            guard !deletedSourceKeys.contains(key) else { continue }
            let suggestedQuadrant = Quadrant(important: item.important, urgent: item.urgent)

            if let index = indexBySourceKey[key] {
                var existing = draft.todos[index]

                if batch.generatedAt >= existing.sourceGeneratedAt {
                    let previousReportID = existing.sourceReportID?
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                    let incomingReportID = batch.sourceReportID?
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                    existing.sourceTitle = item.title.trimmingCharacters(in: .whitespacesAndNewlines)
                    existing.sourceNotes = item.notes
                    existing.sourceDueAt = item.dueAt
                    existing.suggestedQuadrant = suggestedQuadrant
                    existing.confidence = item.confidence
                    existing.reason = item.reason
                    existing.sourceExcerpt = item.sourceExcerpt
                    switch item.sourceURLUpdate {
                    case .value(let sourceURL):
                        existing.sourceURL = sourceURL
                    case .clear:
                        existing.sourceURL = nil
                    case .absent:
                        if previousReportID != incomingReportID {
                            existing.sourceURL = nil
                        }
                    }
                    existing.sourceReportID = batch.sourceReportID
                    existing.sourceGeneratedAt = batch.generatedAt
                    existing.lastSeenBatchID = batch.batchID
                    existing.updatedAt = now

                    if existing.review.origin == .automatic {
                        existing.review = Self.automaticReview(confidence: item.confidence, now: now)
                    }

                    draft.todos[index] = existing
                    updatedCount += 1
                    if existing.review.status == .pending {
                        pendingCount += 1
                    }
                }
            } else {
                let review = Self.automaticReview(confidence: item.confidence, now: now)
                let record = TodoRecord(
                    sourceKey: key,
                    sourceTitle: item.title.trimmingCharacters(in: .whitespacesAndNewlines),
                    sourceNotes: item.notes,
                    sourceDueAt: item.dueAt,
                    suggestedQuadrant: suggestedQuadrant,
                    confidence: item.confidence,
                    reason: item.reason,
                    sourceExcerpt: item.sourceExcerpt,
                    sourceURL: item.sourceURL,
                    sourceReportID: batch.sourceReportID,
                    sourceGeneratedAt: batch.generatedAt,
                    lastSeenBatchID: batch.batchID,
                    review: review,
                    createdAt: now,
                    updatedAt: now
                )
                draft.todos.append(record)
                indexBySourceKey[key] = draft.todos.endIndex - 1
                insertedCount += 1
                if review.status == .pending {
                    pendingCount += 1
                }
            }
        }

        draft.batches.append(
            BatchReceipt(
                sourceNamespace: batch.sourceNamespace,
                batchID: batch.batchID,
                contentSHA256: contentHash,
                generatedAt: batch.generatedAt,
                importedAt: now,
                fileName: fileName,
                insertedCount: insertedCount,
                updatedCount: updatedCount
            )
        )

        try persist(draft)
        snapshot = draft

        return ImportOutcome(
            batchID: batch.batchID,
            insertedCount: insertedCount,
            updatedCount: updatedCount,
            pendingCount: pendingCount,
            wasDuplicate: false
        )
    }

    public func addManualTodo(
        title: String,
        quadrant: Quadrant,
        dueAt: Date?,
        now: Date = Date()
    ) throws -> UUID {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else {
            throw TodoStoreError.invalidField("title")
        }

        let id = UUID()
        let sourceID = id.uuidString
        var draft = snapshot
        draft.todos.append(
            TodoRecord(
                id: id,
                sourceKey: SourceKey(namespace: "manual", sourceID: sourceID),
                sourceTitle: trimmedTitle,
                sourceDueAt: dueAt,
                suggestedQuadrant: quadrant,
                confidence: 1,
                reason: CoreLanguage.text(zhHans: "手动创建", en: "Created manually"),
                sourceGeneratedAt: now,
                lastSeenBatchID: "manual-\(sourceID)",
                manualPlacement: ManualPlacement(quadrant: quadrant, changedAt: now),
                review: ReviewState(status: .accepted, origin: .user, changedAt: now),
                createdAt: now,
                updatedAt: now
            )
        )
        try persist(draft)
        snapshot = draft
        return id
    }

    public func moveTodo(_ id: UUID, to quadrant: Quadrant, now: Date = Date()) throws {
        var draft = snapshot
        guard let index = draft.todos.firstIndex(where: { $0.id == id }) else {
            throw TodoStoreError.missingTodo(id)
        }
        draft.todos[index].manualPlacement = ManualPlacement(quadrant: quadrant, changedAt: now)
        draft.todos[index].review = ReviewState(status: .accepted, origin: .user, changedAt: now)
        draft.todos[index].updatedAt = now
        try persist(draft)
        snapshot = draft
    }

    public func clearManualPlacement(_ id: UUID, now: Date = Date()) throws {
        var draft = snapshot
        guard let index = draft.todos.firstIndex(where: { $0.id == id }) else {
            throw TodoStoreError.missingTodo(id)
        }
        draft.todos[index].manualPlacement = nil
        draft.todos[index].updatedAt = now
        try persist(draft)
        snapshot = draft
    }

    public func reviewTodo(_ id: UUID, status: ReviewStatus, now: Date = Date()) throws {
        var draft = snapshot
        guard let index = draft.todos.firstIndex(where: { $0.id == id }) else {
            throw TodoStoreError.missingTodo(id)
        }
        draft.todos[index].review = ReviewState(status: status, origin: .user, changedAt: now)
        draft.todos[index].updatedAt = now
        try persist(draft)
        snapshot = draft
    }

    public func toggleCompleted(_ id: UUID, now: Date = Date()) throws {
        var draft = snapshot
        guard let index = draft.todos.firstIndex(where: { $0.id == id }) else {
            throw TodoStoreError.missingTodo(id)
        }
        if draft.todos[index].lifecycle == .completed {
            draft.todos[index].lifecycle = .active
            draft.todos[index].completedAt = nil
        } else {
            draft.todos[index].lifecycle = .completed
            draft.todos[index].completedAt = now
            draft.todos[index].review = ReviewState(status: .accepted, origin: .user, changedAt: now)
        }
        draft.todos[index].updatedAt = now
        try persist(draft)
        snapshot = draft
    }

    public func setLifecycle(_ id: UUID, lifecycle: TodoLifecycle, now: Date = Date()) throws {
        var draft = snapshot
        guard let index = draft.todos.firstIndex(where: { $0.id == id }) else {
            throw TodoStoreError.missingTodo(id)
        }
        draft.todos[index].lifecycle = lifecycle
        draft.todos[index].completedAt = lifecycle == .completed ? now : nil
        draft.todos[index].updatedAt = now
        try persist(draft)
        snapshot = draft
    }

    public func deleteTodo(_ id: UUID, now: Date = Date()) throws {
        var draft = snapshot
        guard let index = draft.todos.firstIndex(where: { $0.id == id }) else {
            throw TodoStoreError.missingTodo(id)
        }

        let deletedTodo = draft.todos.remove(at: index)
        if let deletionIndex = draft.deletedTodos.firstIndex(
            where: { $0.sourceKey == deletedTodo.sourceKey }
        ) {
            draft.deletedTodos[deletionIndex].deletedAt = now
        } else {
            draft.deletedTodos.append(
                DeletedTodoRecord(sourceKey: deletedTodo.sourceKey, deletedAt: now)
            )
        }

        try persist(draft)
        snapshot = draft
    }

    private func validate(_ batch: InboxBatch) throws {
        guard batch.schemaVersion == 1 else {
            throw TodoStoreError.unsupportedSchema(batch.schemaVersion)
        }
        guard !batch.sourceNamespace.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw TodoStoreError.invalidField("sourceNamespace")
        }
        guard !batch.batchID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw TodoStoreError.invalidField("batchId")
        }
        if let sourceURL = batch.sourceURL {
            guard let reportID = batch.sourceReportID?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !reportID.isEmpty else {
                throw TodoStoreError.invalidField("sourceReportId")
            }
            guard Self.isSupportedSourceURL(sourceURL) else {
                throw TodoStoreError.invalidField("sourceUrl")
            }
        }

        var seenSourceIDs = Set<String>()
        for item in batch.items {
            let sourceID = item.sourceID.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !sourceID.isEmpty else {
                throw TodoStoreError.invalidField("externalId")
            }
            guard !item.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw TodoStoreError.invalidField("title")
            }
            guard (0...1).contains(item.confidence) else {
                throw TodoStoreError.invalidConfidence(item.confidence)
            }
            if let sourceURL = item.sourceURL, !Self.isSupportedSourceURL(sourceURL) {
                throw TodoStoreError.invalidField("sourceUrl")
            }
            guard seenSourceIDs.insert(sourceID).inserted else {
                throw TodoStoreError.duplicateSourceID(sourceID)
            }
        }
    }

    private static func automaticReview(confidence: Double, now: Date) -> ReviewState {
        ReviewState(
            status: confidence < automaticReviewThreshold ? .pending : .accepted,
            origin: .automatic,
            changedAt: now
        )
    }

    private static func isSupportedSourceURL(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased() else {
            return false
        }
        return ["http", "https", "obsidian"].contains(scheme)
    }

    private func persist(_ snapshot: StoreSnapshot) throws {
        let data = try Self.encoder.encode(snapshot)
        try data.write(to: paths.storeURL, options: .atomic)
    }

    fileprivate static func loadSnapshot(from url: URL) throws -> StoreSnapshot {
        guard FileManager.default.fileExists(atPath: url.path) else {
            return StoreSnapshot()
        }
        let snapshot = try decoder.decode(StoreSnapshot.self, from: Data(contentsOf: url))
        guard snapshot.schemaVersion == 1 else {
            throw TodoStoreError.unsupportedSchema(snapshot.schemaVersion)
        }
        return snapshot
    }

    private func move(_ source: URL, into destinationDirectory: URL) throws -> URL {
        let fileManager = FileManager.default
        var destination = destinationDirectory.appendingPathComponent(source.lastPathComponent)
        if fileManager.fileExists(atPath: destination.path) {
            destination = destinationDirectory.appendingPathComponent(
                "\(UUID().uuidString.prefix(8))-\(source.lastPathComponent)"
            )
        }
        try fileManager.moveItem(at: source, to: destination)
        return destination
    }

    private static func sha256(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()
}
