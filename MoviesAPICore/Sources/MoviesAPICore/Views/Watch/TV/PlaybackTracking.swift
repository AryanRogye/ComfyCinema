//
//  PlaybackTracking.swift
//  MoviesAPICore
//

#if os(macOS) || os(iOS)

import Foundation
import Observation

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
    var timeInfo: TimeInfo?
    var lastSaveAt: Date?

    func reset() {
        timeInfo = nil
        lastSaveAt = nil
    }
}

#endif
