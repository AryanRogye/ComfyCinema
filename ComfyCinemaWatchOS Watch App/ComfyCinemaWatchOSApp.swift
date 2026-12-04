//
//  ComfyCinemaWatchOSApp.swift
//  ComfyCinemaWatchOS Watch App
//
//  Created by Aryan Rogye on 11/30/26.
//

import SwiftUI
import MoviesAPICore
import MoviesAPIData
import SwiftData

@main
struct ComfyCinemaWatchOS_Watch_AppApp: App {

    private let modelContainer: ModelContainer
    private let cloudKitSync: CloudKitSyncService

    init() {
        do {

            guard let identifier = Bundle.main.object(
                forInfoDictionaryKey: "AppGroup"
            ) as? String else {
                fatalError("AppGroup not found")
            }
            if identifier.isEmpty {
                fatalError("AppGroup Empty")
            }


            let schema = Schema(versionedSchema: current_watchOS_schema)
            let configuration = ModelConfiguration(
                schema: schema,
                groupContainer: .identifier(identifier),
                cloudKitDatabase: .none
            )
            let container = try ModelContainer(
                for: schema,
                migrationPlan: MoviesMigrationPlan.self,
                configurations: [configuration]
            )

            self.modelContainer = container
            self.cloudKitSync = .init(
                modelContainer: container,
                cloudKitManager: try CloudKitManager()
            )
            _ = WatchConnectivityManager.shared
        } catch {
            fatalError("Could not create model container: \(error)")
        }
    }


    var body: some Scene {
        WindowGroup {
            WatchRoot(
                cloudKitSync: cloudKitSync
            )
        }
        .modelContainer(modelContainer)
    }
}
