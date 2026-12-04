//
//  ModelConfigFetcher.swift
//  MoviesAPIClient
//
//  Created by Aryan Rogye on 11/9/26.
//

import SwiftData
import Foundation
import MoviesAPIData

@MainActor
enum ModelConfigFetcher: Sendable {
    public static func fetch() throws -> ModelContainer {

        /// Find identifier from Bundle
        guard let identifier = Bundle.main.object(
            forInfoDictionaryKey: "AppGroup"
        ) as? String else {
            fatalError("AppGroup not found")
        }
        if identifier.isEmpty {
            fatalError("AppGroup Empty")
        }

        /// Load Schema — must match the app's current schema exactly. The
        /// widget shares the app's store, and opening it with an older
        /// version means it can't read what the app writes.
        #if os(macOS)
        let schema = Schema(versionedSchema: current_macOS_schema)
        #else
        let schema = Schema(versionedSchema: current_iOS_schema)
        #endif

        /// Load Config
        let configuration = ModelConfiguration(
            schema: schema,
            groupContainer: .identifier(identifier),
            cloudKitDatabase: .none
        )

        /// Return Container
        return try ModelContainer(
            for: schema,
            migrationPlan: MoviesMigrationPlan.self,
            configurations: configuration
        )
    }
}
