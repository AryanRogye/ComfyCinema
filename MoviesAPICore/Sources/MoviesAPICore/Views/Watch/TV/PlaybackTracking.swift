//
//  PlaybackTracking.swift
//  MoviesAPICore
//

#if os(macOS) || os(iOS)

import Foundation
import MoviesAPIData
import Observation
import SwiftData

/// Playback logs, kept outside the detail view's state so that appending a log
/// (about once a second during playback) only invalidates views that read the
/// logs, i.e. the logs sheet while it is open, not the whole detail screen.
@MainActor
@Observable
final class PlaybackLogStore {
    static let limit = 200

    var iframe: [String] = []
    var video: [String] = []
    var navigation: [String] = []

    func addIFrame(_ log: String) { Self.append(log, to: &iframe) }
    func addVideo(_ log: String) { Self.append(log, to: &video) }
    func addNavigation(_ log: String) { Self.append(log, to: &navigation) }

    private static func append(_ log: String, to logs: inout [String]) {
        logs.append(log)
        if logs.count > limit {
            logs.removeFirst(logs.count - limit)
        }
    }
}

/// Latest playback position reported by the player. Deliberately not observable:
/// no view displays it, so updating it must not trigger a SwiftUI re-render.
@MainActor
final class PlaybackProgressTracker {
    private var timeInfo: TimeInfo?
    private var lastSaveAt: Date?

    func receive(_ info: TimeInfo, for history: History) {
        timeInfo = info
        let now = Date.now
        if info.currentTime > 0,
           lastSaveAt.map({ now.timeIntervalSince($0) >= 10 }) ?? true {
            save(to: history)
            lastSaveAt = now
        }
    }

    func save(to history: History?) {
        guard let timeInfo, let history, let context = history.modelContext,
              !history.isDeleted, timeInfo.currentTime > (history.lastStoppedAt ?? 0) else { return }
        history.lastStoppedAt = timeInfo.currentTime
        history.updatedAt = .now
        try? context.save()
    }

    func reset() {
        timeInfo = nil
        lastSaveAt = nil
    }
}

#endif
