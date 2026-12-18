//
//  DeletedHistory.swift
//  MoviesAPICore
//
//  Created by Aryan Rogye on 11/12/26.
//

import Foundation
import MoviesAPIData

struct DeletedHistory: Codable, Sendable {
    let resultId: Int
    let mediaType: HistoryMediaType
    let season: Int?
    let episode: Int?
    let watchRunID: String?
    let deletedAt: Date

    init(resultId: Int, mediaType: HistoryMediaType, season: Int?, episode: Int?, deletedAt: Date, watchRunID: String? = nil) {
        self.resultId = resultId
        self.mediaType = mediaType
        self.season = season
        self.episode = episode
        self.deletedAt = deletedAt
        self.watchRunID = mediaType == .episode ? watchRunID : nil
    }

    static func latestDates(for deletions: [Self]) -> [HistorySyncKey: Date] {
        var dates: [HistorySyncKey: Date] = [:]
        for deletion in deletions {
            let key = HistorySyncKey(
                resultId: deletion.resultId,
                mediaType: deletion.mediaType,
                season: deletion.season,
                episode: deletion.episode,
                watchRunID: deletion.watchRunID
            )
            dates[key] = max(dates[key] ?? deletion.deletedAt, deletion.deletedAt)
        }
        return dates
    }

    var recordName: String {
        switch mediaType {
        case .movie: "deletion-movie-\(resultId)"
        case .episode: "deletion-episode-\(resultId)-s\(season ?? 0)-e\(episode ?? 0)" + (watchRunID.map { "-run-\($0)" } ?? "")
        }
    }

    init(history: History) {
        self.resultId = history.resultId
        self.mediaType = history.mediaType
        self.season = history.season
        self.episode = history.episode
        self.watchRunID = history.watchRunID
        self.deletedAt = .now
    }
}
