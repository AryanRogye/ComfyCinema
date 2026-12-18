import CloudKit
import Foundation
import MoviesAPIData
import SwiftData
import Testing
@testable import MoviesAPICore

@MainActor
struct WatchRunTests {
    private func episode(_ seconds: Double, run: String? = nil, time: Double = 100) -> History {
        History(resultId: 42, name: "Example", mediaType: .episode, season: 1, episode: 1,
                watchedAt: Date(timeIntervalSince1970: time), lastStoppedAt: seconds, watchRunID: run)
    }

    @Test func handoffAndRewatch() async throws {
        let mac = episode(600)
        let original = try await CloudRecordResolver.createHistoryRecord(basedOn: mac)
        #expect(original.recordID.recordName == "episode-42-s1-e1")
        #expect(original["watchRunID"] == nil)
        let phone = try #require(CloudRecordResolver.history(from: original))
        phone.lastStoppedAt = 1440
        phone.updatedAt = Date(timeIntervalSince1970: 200)
        let updates = try await CloudHistoryResolver.recordsToSave(merged: [phone], existing: [original])
        let first = CloudHistoryResolver.resolve(from: [mac], with: updates)
        #expect(first.count == 1)
        #expect(HistoryStats(from: first).totalSeconds == 1440)

        let run = ShowWatchRun.nextID(after: nil)
        let repeatRecord = try await CloudRecordResolver.createHistoryRecord(basedOn: episode(1440, run: run))
        #expect(original.recordID != repeatRecord.recordID)
        let merged = CloudHistoryResolver.resolve(from: first + [episode(600, run: run, time: 300)],
                                                  with: [repeatRecord, original, repeatRecord])
        #expect(merged.count == 2)
        #expect(HistoryStats(from: merged).totalSeconds == 2880)
        #expect(merged.filter { $0.isActive(in: [42: run]) }.count == 1)
    }

    @Test func olderOfflineCompletionAdvancesCloudProgress() async throws {
        let run = ShowWatchRun.nextID(after: nil)
        let newer = try await CloudRecordResolver.createHistoryRecord(basedOn: episode(600, run: run, time: 200))
        let merged = CloudHistoryResolver.resolve(from: [episode(1440, run: run)], with: [newer])
        let saves = try await CloudHistoryResolver.recordsToSave(merged: merged, existing: [newer])
        #expect(saves.first?["lastStoppedAt"] as? Double == 1440)
        #expect(saves.first?.recordID == newer.recordID)
    }

    @Test func deletedRunStillDeterminesActiveShowAfterSync() async throws {
        let first = ShowWatchRun.nextID(after: nil)
        let second = ShowWatchRun.nextID(after: first, now: .distantPast)
        let marker = DeletedHistory(history: episode(10, run: second))
        let record = try await CloudRecordResolver.createHistoryDeletion(basedOn: marker)
        #expect(record.recordID.recordName == marker.recordName)
        let decoded = try #require(CloudRecordResolver.deletedHistory(from: record))
        let merged = CloudHistoryResolver.resolve(
            from: [episode(1440), episode(1440, run: first), episode(10, run: second)],
            with: [], deleted: [record]
        )
        #expect(merged.count == 2)
        let store = try ModelContainer(for: History.self, ShowWatchRun.self,
                                       configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = store.mainContext
        try CloudKitSyncService.reconcileLocalHistory(merged, deletions: [decoded], in: context)
        try CloudKitSyncService.reconcileLocalHistory(merged, deletions: [], in: context)
        let active = ShowWatchRun.activeIDs(try context.fetch(FetchDescriptor<ShowWatchRun>()))
        #expect(active[42] == second)
        #expect(!merged.contains { $0.isActive(in: active) })
        #expect(try context.fetchCount(FetchDescriptor<History>()) == 2)
    }

    @Test func deletedProgressDoesNotLeakIntoNewPlayback() async throws {
        let run = ShowWatchRun.nextID(after: nil)
        let old = try await CloudRecordResolver.createHistoryRecord(basedOn: episode(1440, run: run))
        let deletion = DeletedHistory(resultId: 42, mediaType: .episode, season: 1, episode: 1,
                                      deletedAt: Date(timeIntervalSince1970: 200), watchRunID: run)
        let merged = CloudHistoryResolver.resolve(
            from: [episode(60, run: run, time: 300)], with: [old], localDeletions: [deletion]
        )
        let saves = try await CloudHistoryResolver.recordsToSave(merged: merged, existing: [old])
        #expect(saves.first?["lastStoppedAt"] as? Double == 60)
    }

    @Test func simultaneousOfflineRewatchesConvergeRegardlessOfOrder() throws {
        let now = Date.now
        let a = ShowWatchRun.nextID(after: nil, now: now)
        let b = ShowWatchRun.nextID(after: nil, now: now)
        #expect(a != b)
        for order in [[a, b], [b, a]] {
            let store = try ModelContainer(for: History.self, ShowWatchRun.self,
                                           configurations: ModelConfiguration(isStoredInMemoryOnly: true))
            let context = store.mainContext
            for run in order {
                try CloudKitSyncService.reconcileLocalHistory([episode(600, run: run)], deletions: [], in: context)
            }
            let active = ShowWatchRun.activeIDs(try context.fetch(FetchDescriptor<ShowWatchRun>()))
            #expect(active[42] == max(a, b))
            #expect(try context.fetchCount(FetchDescriptor<History>()) == 2)
        }
    }

    @Test func migrateV5AndReopen() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let config = ModelConfiguration(url: folder.appendingPathComponent("test.store"), cloudKitDatabase: .none)
        let run = ShowWatchRun.nextID(after: nil)
        do {
            let old = try ModelContainer(for: Schema(versionedSchema: MoviesSchemaV5.self), configurations: [config])
            let item = MoviesSchemaV5.History(resultId: 42, name: "Example", mediaType: .episode)
            item.season = 1
            item.episode = 1
            item.lastStoppedAt = 600
            old.mainContext.insert(item)
            try old.mainContext.save()
        }
        func open() throws -> ModelContainer {
            try ModelContainer(for: Schema(versionedSchema: MoviesSchemaV6.self),
                               migrationPlan: MoviesMigrationPlan.self, configurations: [config])
        }
        do {
            let store = try open()
            let original = try #require(store.mainContext.fetch(FetchDescriptor<History>()).first)
            #expect(original.watchRunID == nil)
            #expect(original.lastStoppedAt == 600)
            store.mainContext.insert(ShowWatchRun(resultId: 42, watchRunID: run))
            store.mainContext.insert(episode(120, run: run))
            try store.mainContext.save()
        }
        let reopened = try open()
        let rows = try reopened.mainContext.fetch(FetchDescriptor<History>())
        let active = ShowWatchRun.activeIDs(try reopened.mainContext.fetch(FetchDescriptor<ShowWatchRun>()))
        #expect(rows.count == 2)
        #expect(rows.first { $0.isActive(in: active) }?.lastStoppedAt == 120)
    }
}
