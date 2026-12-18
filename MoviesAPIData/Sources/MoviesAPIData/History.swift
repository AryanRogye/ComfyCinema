//
//  HistoryMediaType.swift
//  MoviesAPIData
//
//  Created by Aryan Rogye on 11/9/26.
//

import SwiftData
import Foundation

public enum HistoryMediaType: String, Codable, Sendable {
    case movie = "movie"
    case episode = "episode"
}

@Model
public class History {
    /// we dont make resultid the main id because we may have multiple episodes
    public var id: UUID
    public var resultId: Int
    public var name: String
    public var mediaType: HistoryMediaType
    public var season: Int?
    public var episode: Int?
    public var watchedAt: Date
    public var posterPath: String?
    public var backdropPath: String?
    public var lastStoppedAt: Double?
    public var updatedAt: Date? = nil

    /// nil identifies the original viewing, including pre-V6 episodes.
    public var watchRunID: String?

    /// Older local and cloud records use their last watch date.
    public var syncDate: Date { updatedAt ?? watchedAt }

    public init(
        id: UUID = UUID(),
        resultId: Int,
        name: String,
        mediaType: HistoryMediaType,
        season: Int? = nil,
        episode: Int? = nil,
        posterPath: String? = nil,
        backdropPath: String? = nil,
        watchedAt: Date = .now,
        lastStoppedAt: Double? = nil,
        updatedAt: Date? = nil,
        watchRunID: String? = nil
    ) {
        self.id = id
        self.resultId = resultId
        self.name = name
        self.mediaType = mediaType
        self.season = season
        self.episode = episode
        self.posterPath = posterPath
        self.watchedAt = watchedAt
        self.backdropPath = backdropPath
        self.lastStoppedAt = lastStoppedAt
        self.updatedAt = updatedAt
        self.watchRunID = mediaType == .episode ? watchRunID : nil
    }
}

/// Retain the latest start even if every episode of that run is deleted.
/// Fixed-width time plus UUID gives concurrent offline starts a stable order.
@Model
public final class ShowWatchRun {
    public var resultId: Int
    public var watchRunID: String

    public init(resultId: Int, watchRunID: String) {
        self.resultId = resultId
        self.watchRunID = watchRunID
    }

    public static func nextID(after previous: String?, now: Date = .now) -> String {
        let last = previous.flatMap { Int64($0.prefix(20)) } ?? 0
        let micros = Int64(now.timeIntervalSince1970 * 1_000_000)
        return String(format: "%020lld", max(micros, last + 1)) + "-" + UUID().uuidString
    }

    public static func activeIDs(_ runs: [ShowWatchRun]) -> [Int: String] {
        Dictionary(runs.map { ($0.resultId, $0.watchRunID) }, uniquingKeysWith: max)
    }
}

extension History {
    public func isActive(in runs: [Int: String]) -> Bool {
        mediaType == .movie || watchRunID == runs[resultId]
    }
}
