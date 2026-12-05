//
//  CloudKitResolver.swift
//  MoviesAPICore
//
//  Created by Aryan Rogye on 11/8/26.
//

import CloudKit
import MoviesAPIData

struct HistorySyncKey: Hashable {
    let resultId: Int
    let mediaType: HistoryMediaType
    let season: Int?
    let episode: Int?

    init(resultId: Int, mediaType: HistoryMediaType, season: Int?, episode: Int?) {
        self.resultId = resultId
        self.mediaType = mediaType
        self.season = mediaType == .episode ? season : nil
        self.episode = mediaType == .episode ? episode : nil
    }

    init(_ history: History) {
        self.init(
            resultId: history.resultId,
            mediaType: history.mediaType,
            season: history.season,
            episode: history.episode
        )
    }
}

enum CloudHistoryResolver {

    /// Merge watch history in its original order, consuming the first cloud match
    /// for each local item and filtering deletions by their latest timestamp.
    public static func resolve(
        from history: [History],
        with records: [CKRecord],
        deleted: [CKRecord] = [],
        localDeletions: [DeletedHistory] = []
    ) -> [History] {
        let storedHistory = records.compactMap(CloudRecordResolver.history(from:))
        var storedByKey: [HistorySyncKey: [Int]] = [:]
        for index in storedHistory.indices.reversed() {
            storedByKey[HistorySyncKey(storedHistory[index]), default: []].append(index)
        }

        var merged: [History] = []
        merged.reserveCapacity(max(history.count, storedHistory.count))
        var consumedIDs: Set<UUID> = []

        for local in history {
            let key = HistorySyncKey(local)
            var match: History?
            while let index = storedByKey[key]?.popLast() {
                let stored = storedHistory[index]
                if consumedIDs.insert(stored.id).inserted {
                    match = stored
                    break
                }
            }

            if let match, match.syncDate >= local.syncDate {
                merged.append(match)
            } else {
                merged.append(local)
            }
        }

        merged.append(contentsOf: storedHistory.filter { !consumedIDs.contains($0.id) })

        let deletionDates = DeletedHistory.latestDates(
            for: deleted.compactMap(CloudRecordResolver.deletedHistory(from:)) + localDeletions
        )
        if !deletionDates.isEmpty {
            merged.removeAll { history in
                guard let deletedAt = deletionDates[HistorySyncKey(history)] else { return false }
                return history.syncDate <= deletedAt
            }
        }

        return merged
    }

    static func recordsToSave(
        merged: [History],
        existing: [CKRecord]
    ) async throws -> [CKRecord] {
        var existingByKey: [HistorySyncKey: (record: CKRecord, syncDate: Date)] = [:]
        for record in existing {
            guard let history = CloudRecordResolver.history(from: record) else { continue }
            let key = HistorySyncKey(history)
            if existingByKey[key] == nil {
                existingByKey[key] = (record, history.syncDate)
            }
        }

        var recordsToSave: [CKRecord] = []
        for history in merged {
            let key = HistorySyncKey(history)
            if let existing = existingByKey[key] {
                let syncDate = history.syncDate
                guard existing.syncDate < syncDate else { continue }

                // Update the existing record, preserving its ID and change tag.
                existing.record["watchedAt"] = history.watchedAt
                existing.record["updatedAt"] = syncDate
                existing.record["lastStoppedAt"] = history.lastStoppedAt.map { NSNumber(value: $0) }

                existingByKey[key] = (existing.record, syncDate)
                recordsToSave.append(existing.record)
            } else {
                let record = try await CloudRecordResolver.createHistoryRecord(basedOn: history)
                recordsToSave.append(record)
            }
        }

        return recordsToSave
    }
}
