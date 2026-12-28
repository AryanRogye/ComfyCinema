//
//  CloudKitManager.swift
//  MoviesAPICore
//
//  Created by Aryan Rogye on 11/7/26.
//

import CloudKit
import SwiftData
import Defaults
import MoviesAPIData

enum CloudKitError: LocalizedError {
    case noToken
    case tokenEmpty
    case storageFull
    case historySchemaUnavailable

    init?(syncError: CKError) {
        if syncError.code == .quotaExceeded {
            self = .storageFull
        } else if syncError.code == .partialFailure {
            let failures = syncError.partialErrorsByItemID?.values.compactMap { error in
                (error as? CKError).flatMap { CloudKitError(syncError: $0) }
            } ?? []
            guard let failure = failures.first(where: { $0 == .storageFull }) ?? failures.first else {
                return nil
            }
            self = failure
        } else if syncError.localizedDescription.contains("in production schema") {
            self = .historySchemaUnavailable
        } else {
            return nil
        }
    }

    var errorDescription: String? {
        switch self {
        case .noToken:
            "No iCloudIdentifier in Info.plist"
        case .tokenEmpty:
            "iCloudIdentifier is empty"
        case .storageFull:
            "Your iCloud storage is full. Free up space in iCloud Settings, then sync your watch history again."
        case .historySchemaUnavailable:
            "iCloud can’t sync your watch history right now. Please try again later."
        }
    }
}

public actor CloudKitManager {

    let identifier: String
    let container: CKContainer
    let database: CKDatabase

    public init() throws {
        guard let identifier = Bundle.main.object(
            forInfoDictionaryKey: "iCloudIdentifier"
        ) as? String else {
            throw CloudKitError.noToken
        }
        if identifier.isEmpty {
            throw CloudKitError.tokenEmpty
        }

        self.identifier = identifier
        self.container = CKContainer(identifier: identifier)
        self.database = container.privateCloudDatabase
    }
}

// MARK: - History iCloud
extension CloudKitManager {

    /// Called when created history so we can remove from the iCloud Records if it exists
    public func removeHistoryFromDeletedIfNeeded(_ history: History) async throws {
        let deletedHistory = DeletedHistory(history: history)
        let deleted = try await CloudRecordResolver.createHistoryDeletion(basedOn: deletedHistory)
        try await database.deleteRecord(withID: deleted.recordID)
    }

    /// Called when history is deleted
    public func markHistoryAsDeleted(_ history: History) async throws {
        try await markHistoryAsDeleted(DeletedHistory(history: history))
    }

    func markHistoryAsDeleted(_ deletion: DeletedHistory) async throws {
        let record = try await CloudRecordResolver.createHistoryDeletion(basedOn: deletion)
        _ = try await saveDeletionResolvingConflict(record)
    }

    private func saveDeletionResolvingConflict(
        _ record: CKRecord,
        retriesRemaining: Int = 3
    ) async throws -> CKRecord {
        do {
            return try await database.save(record)
        } catch let error as CKError {
            guard error.code == .serverRecordChanged,
                  retriesRemaining > 0,
                  let server = error.serverRecord,
                  let localDate = record["deletedAt"] as? Date,
                  let serverDate = server["deletedAt"] as? Date else {
                throw error
            }
            guard localDate > serverDate else { return server }
            server["deletedAt"] = localDate
            return try await saveDeletionResolvingConflict(
                server,
                retriesRemaining: retriesRemaining - 1
            )
        }
    }

    public func resolveHistory(
        from ctx: ModelContext,
        resolveStatusCompletionHandler: @escaping (String?) -> Void
    ) async throws -> [History] {
        try await resolveHistory(
            from: ctx,
            localDeletions: [],
            resolveStatusCompletionHandler: resolveStatusCompletionHandler
        ).history
    }

    func resolveHistory(
        from ctx: ModelContext,
        localDeletions: [DeletedHistory],
        resolveStatusCompletionHandler: @escaping (String?) -> Void
    ) async throws -> (history: [History], deletions: [DeletedHistory]) {
        defer {
            resolveStatusCompletionHandler(nil)
        }
        let currentHistory = try extractHistory(from: ctx)
        resolveStatusCompletionHandler("Gathered Current History: \(currentHistory.count)")

        let cloudHistory = try await fetchAllHistoryRecords()
        resolveStatusCompletionHandler("Gathered Cloud History: \(cloudHistory.count)")

        let deletedHistory = try await fetchAllDeletedRecords()
        resolveStatusCompletionHandler("Gathered Deleted Cloud History: \(deletedHistory.count)")

        let markers = deletedHistory.compactMap(CloudRecordResolver.deletedHistory(from:))
        let deletions = localDeletions + markers
        let mergedHistory = CloudHistoryResolver.resolve(
            from: currentHistory,
            with: cloudHistory,
            localDeletions: deletions
        )
        resolveStatusCompletionHandler("Merged History: \(mergedHistory.count)")

        let recordsToSave = try await CloudHistoryResolver.recordsToSave(
            merged: mergedHistory,
            existing: cloudHistory
        )
        resolveStatusCompletionHandler("Resolved Records To Save: \(recordsToSave.count)")

        guard !recordsToSave.isEmpty else {
            return (mergedHistory, markers)
        }

        // CloudKit rejects requests with more than 400 items (CKError.limitExceeded),
        // so upload in batches. Stay under the cap to leave room for the size limit too.
        let batchSize = 300
        var saveResults: [CKRecord.ID: Result<CKRecord, Error>] = [:]

        for start in stride(from: 0, to: recordsToSave.count, by: batchSize) {
            let batch = Array(recordsToSave[start..<min(start + batchSize, recordsToSave.count)])
            resolveStatusCompletionHandler(
                "Uploading \(start + batch.count)/\(recordsToSave.count)"
            )

            let results = try await database.modifyRecords(
                saving: batch,
                deleting: [],
                savePolicy: .ifServerRecordUnchanged,
                atomically: false
            )
            saveResults.merge(results.saveResults) { _, new in new }
        }

        var latestCloudRecords = cloudHistory

        for (recordID, result) in saveResults {
            let saved: CKRecord

            switch result {
            case .success(let record):
                saved = record

            case .failure(let error):
                guard let ckError = error as? CKError,
                      ckError.code == .serverRecordChanged else {
                    throw error
                }

                guard let original = recordsToSave.first(where: {
                    $0.recordID == recordID
                }) else {
                    throw error
                }

                saved = try await saveResolvingConflict(
                    original,
                    deletions: deletions,
                    resolveStatusCompletionHandler: resolveStatusCompletionHandler
                )
            }

            latestCloudRecords.removeAll {
                $0.recordID == saved.recordID
            }
            latestCloudRecords.append(saved)
        }

        /// if the server won a conflict, we need to apply its winning version locally too.
        /// Returning your original mergedHistory would return data from before the conflict was resolved.
        let resolved = CloudHistoryResolver.resolve(
            from: currentHistory,
            with: latestCloudRecords,
            localDeletions: deletions
        )
        return (resolved, markers)
    }

    private func saveResolvingConflict(
        _ record: CKRecord,
        deletions: [DeletedHistory],
        retriesRemaining: Int = 3,
        resolveStatusCompletionHandler: @escaping (String?) -> Void
    ) async throws -> CKRecord {
        do {
            return try await database.save(record)
        } catch let error as CKError {
            guard error.code == .serverRecordChanged,
                  retriesRemaining > 0,
                  let server = error.serverRecord,
                  let client = CloudRecordResolver.history(from: record),
                  let remote = CloudRecordResolver.history(from: server),
                  HistorySyncKey(client) == HistorySyncKey(remote) else {
                throw error
            }

            // Apply the same progress and deletion rules against the latest change tag.
            let merged = CloudHistoryResolver.resolve(
                from: [client], with: [server], localDeletions: deletions
            )
            let updates = try await CloudHistoryResolver.recordsToSave(merged: merged, existing: [server])
            guard let update = updates.first else { return server }
            resolveStatusCompletionHandler("Saving conflict retry: \(retriesRemaining)")
            return try await saveResolvingConflict(
                update,
                deletions: deletions,
                retriesRemaining: retriesRemaining - 1,
                resolveStatusCompletionHandler: resolveStatusCompletionHandler
            )
        }
    }

}

// MARK: - SwiftData retrieval
extension CloudKitManager {
    /// Function Gets all the `[History]` from SwiftData
    private func extractHistory(from ctx: ModelContext) throws -> [History] {
        let descriptor = FetchDescriptor<History>(
            sortBy: [
                SortDescriptor(\.watchedAt, order: .reverse)
            ]
        )

        return try ctx.fetch(descriptor)
    }
}

// MARK: - Fetch From iCloud
extension CloudKitManager {

    @concurrent
    public func fetchAllDeletedRecords() async throws -> [CKRecord] {
        let query = CKQuery(
            recordType: "DeletedHistory",
            predicate: NSPredicate(value: true)
        )

        return try await fetchAllRecords(matching: query)
    }

    @concurrent
    public func fetchAllHistoryRecords() async throws -> [CKRecord] {
        let query = CKQuery(
            recordType: "SyncedHistory",
            predicate: NSPredicate(value: true)
        )

        return try await fetchAllRecords(matching: query)
    }

    @concurrent
    private func fetchAllRecords(
        matching query: CKQuery
    ) async throws -> [CKRecord] {
        var allRecords: [CKRecord] = []

        let firstPage = try await database.records(
            matching: query,
            resultsLimit: CKQueryOperation.maximumResults
        )

        for (_, result) in firstPage.matchResults {
            allRecords.append(try result.get())
        }

        var cursor = firstPage.queryCursor

        while let currentCursor = cursor {
            let page = try await database.records(
                continuingMatchFrom: currentCursor,
                resultsLimit: CKQueryOperation.maximumResults
            )

            for (_, result) in page.matchResults {
                allRecords.append(try result.get())
            }

            cursor = page.queryCursor
        }

        return allRecords
    }
}
