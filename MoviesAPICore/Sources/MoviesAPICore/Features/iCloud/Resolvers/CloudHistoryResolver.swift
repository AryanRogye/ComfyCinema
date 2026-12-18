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
    let watchRunID: String?

    init(resultId: Int, mediaType: HistoryMediaType, season: Int?, episode: Int?, watchRunID: String? = nil) {
        self.resultId = resultId
        self.mediaType = mediaType
        self.season = mediaType == .episode ? season : nil
        self.watchRunID = mediaType == .episode ? watchRunID : nil
        self.episode = mediaType == .episode ? episode : nil
    }

    init(_ history: History) {
        self.init(
            resultId: history.resultId,
            mediaType: history.mediaType,
            season: history.season,
            episode: history.episode,
            watchRunID: history.watchRunID
        )
    }
}

enum CloudHistoryResolver {

    public static func resolve(
        from history: [History],
        with records: [CKRecord],
        deleted: [CKRecord] = [],
        localDeletions: [DeletedHistory] = []
    ) -> [History] {
        let storedHistory = records.compactMap(CloudRecordResolver.history(from:))
        let deletionDates = DeletedHistory.latestDates(
            for: deleted.compactMap(CloudRecordResolver.deletedHistory(from:)) + localDeletions
        )
        var indices: [HistorySyncKey: Int] = [:]
        var merged: [History] = []
        for item in history + storedHistory {
            let key = HistorySyncKey(item)
            if let deletedAt = deletionDates[key], item.syncDate <= deletedAt { continue }
            guard let index = indices[key] else {
                indices[key] = merged.count
                merged.append(item)
                continue
            }
            let previous = merged[index]
            let latest = item.syncDate >= previous.syncDate ? item : previous
            // A late offline checkpoint must not roll back a finished episode.
            // Keep the latest metadata without mutating a live SwiftData row.
            if item.mediaType == .episode,
               let furthest = [item.lastStoppedAt, previous.lastStoppedAt].compactMap({ $0 }).max(),
               furthest > (latest.lastStoppedAt ?? -1) {
                merged[index] = History(
                    id: latest.id, resultId: latest.resultId, name: latest.name,
                    mediaType: .episode, season: latest.season, episode: latest.episode,
                    posterPath: latest.posterPath, backdropPath: latest.backdropPath,
                    watchedAt: latest.watchedAt, lastStoppedAt: furthest,
                    updatedAt: latest.updatedAt, watchRunID: latest.watchRunID
                )
            } else {
                merged[index] = latest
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
                let advances = history.mediaType == .episode &&
                    (history.lastStoppedAt ?? -1) > (existing.record["lastStoppedAt"] as? Double ?? -1)
                guard existing.syncDate < syncDate || advances else { continue }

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
