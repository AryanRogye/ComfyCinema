//
//  CloudKitSyncService.swift
//  MoviesAPICore
//
//  Created by Aryan Rogye on 11/8/26.
//

import CloudKit
import SwiftData
import Defaults
import MoviesAPIData
import WidgetKit

@Observable
@MainActor
public final class CloudKitSyncService {
    let modelContainer: ModelContainer
    private let cloudKitManager: CloudKitManager
    private let deletionStore: HistoryDeletionStore

    private(set) var isSyncing: Bool = false
    private var cloudQueue = TaskQueue()

    var resolveStatus: String?

    var enabledCloudSave: Bool = Defaults[.enabledCloudSave] {
        didSet {
            Defaults[.enabledCloudSave] = enabledCloudSave
        }
    }

    public init(
        modelContainer: ModelContainer,
        cloudKitManager: CloudKitManager
    ) {
        self.modelContainer = modelContainer
        self.cloudKitManager = cloudKitManager
        self.deletionStore = HistoryDeletionStore(identifier: cloudKitManager.identifier)
    }

    var pendingSyncs: Int = 0

    func didJustDeleteHistory(_ history: History) {
        deletionStore.record(DeletedHistory(history: history))
        syncSaveToCloud()
    }

    func syncSaveToCloud() {
        // Local history changed: refresh widgets even when iCloud sync is
        // off or fails. Deferred so a caller's delete/insert lands first.
        refreshWidgets()
        guard enabledCloudSave else { return }
        Task {
            cloudQueue.enqueue {
                do {
                    try await self.saveToCloud()
                } catch {
                    /// ignore error
                }
            }
        }
    }

    func saveToCloud() async throws {
        guard enabledCloudSave else { return }

        do {
            try await syncHistory()
        } catch let error as CKError {
            if let message = CloudKitError(syncError: error) {
                throw message
            }
            throw error
        }
    }

    private func syncHistory() async throws {
        pendingSyncs += 1
        guard !isSyncing else { return }

        isSyncing = true
        defer {
            isSyncing = false
            WidgetCenter.shared.reloadAllTimelines()
        }

        let ctx = modelContainer.mainContext

        repeat {
            pendingSyncs = 0

            // Never import cloud history until pending deletions are uploaded.
            // Failed uploads remain durable and are retried on the next sync.
            for deletion in deletionStore.pending {
                try await cloudKitManager.markHistoryAsDeleted(deletion)
                deletionStore.markUploaded(deletion)
            }

            let (merged, deleted) = try await cloudKitManager.resolveHistory(
                from: ctx,
                localDeletions: deletionStore.deletions,
                resolveStatusCompletionHandler: { str in
                    self.resolveStatus = str
                }
            )
            deletionStore.remember(deleted)
            try Self.reconcileLocalHistory(merged, deletions: deletionStore.deletions, in: ctx)
            try removeFromHistoryDeleted(deletionStore.deletions, in: ctx)

#if os(iOS)
            SettingLogs.shared.add("Synced to iCloud")
#endif
        } while pendingSyncs > 0 && enabledCloudSave
    }

    /// The widget extension reads the shared store from disk, so unsaved
    /// changes must be flushed before asking WidgetKit to reload.
    private func refreshWidgets() {
        Task { @MainActor in
            try? modelContainer.mainContext.save()
            WidgetCenter.shared.reloadTimelines(ofKind: "MostRecentWidget")
        }
    }

    func removeFromHistoryDeleted(
        _ deleted: [DeletedHistory],
        in ctx: ModelContext
    ) throws {

        guard !deleted.isEmpty else { return }
        let deletionDates = DeletedHistory.latestDates(for: deleted)
        let history = try ctx.fetch(FetchDescriptor<History>())
        for item in history {
            if let deletedAt = deletionDates[HistorySyncKey(item)], item.syncDate <= deletedAt {
                ctx.delete(item)
            }
        }
        try ctx.save()
    }

    @MainActor
    static func reconcileLocalHistory(
        _ merged: [History],
        deletions: [DeletedHistory],
        in ctx: ModelContext
    ) throws {
        let existing = try ctx.fetch(FetchDescriptor<History>())
        // Both episode records and deletion markers carry the immutable start ID.
        // A device that first syncs after a deletion still learns the current run.
        var runs = try ctx.fetch(FetchDescriptor<ShowWatchRun>())
        var active = ShowWatchRun.activeIDs(runs)
        func remember(_ show: Int, _ id: String?) {
            guard let id, id > (active[show] ?? "") else { return }
            active[show] = id
            if let run = runs.first(where: { $0.resultId == show }) {
                run.watchRunID = id
            } else {
                let run = ShowWatchRun(resultId: show, watchRunID: id)
                ctx.insert(run)
                runs.append(run)
            }
        }
        for marker in deletions { remember(marker.resultId, marker.watchRunID) }
        for item in merged { remember(item.resultId, item.watchRunID) }

        let existingByKey = Dictionary(
            existing.map { (HistorySyncKey($0), $0) },
            uniquingKeysWith: { first, _ in first }
        )

        let deleted = DeletedHistory.latestDates(for: deletions)
        for incoming in merged {
            if let match = existingByKey[HistorySyncKey(incoming)] {
                // Preserve local edits made while CloudKit was awaiting a response.
                let wasDeleted = deleted[HistorySyncKey(match)].map { match.syncDate <= $0 } ?? false
                if !wasDeleted, match.mediaType == .episode,
                   let position = incoming.lastStoppedAt, position > (match.lastStoppedAt ?? -1) {
                    match.lastStoppedAt = position
                }
                guard incoming.syncDate > match.syncDate else { continue }

                // Update the existing SwiftData object.
                match.watchedAt = incoming.watchedAt
                if wasDeleted || match.mediaType == .movie { match.lastStoppedAt = incoming.lastStoppedAt }
                match.updatedAt = incoming.updatedAt
                match.name = incoming.name
                match.posterPath = incoming.posterPath
                match.backdropPath = incoming.backdropPath
            } else {
                // Important: create a new object rather than
                // inserting an object owned by another context.
                ctx.insert(incoming)
            }
        }

        try ctx.save()
    }
}
