//
//  Root.swift
//  MoviesAPICore
//
//  Created by Aryan Rogye on 11/30/26.
//

import SwiftUI
import Defaults

#if os(watchOS)

public struct WatchRoot: View {

    @Bindable var cloudKitSync: CloudKitSyncService
    @State private var tmdbManager: TMDBManager?
    @State private var defaultsManager = DefaultsManager()

    public init(
        cloudKitSync: CloudKitSyncService,
    ) {
        self.cloudKitSync = cloudKitSync
    }

    @Default(.hasShownCloudSavePrompt)
    private var hasShownCloudSavePrompt

    @State private var error: String?
    @State private var showError: Bool = false

    @AppStorage("SelectedTab") private var selectedTab: TabID = .home

    @AppStorage("TabOrdering") private var tabs: [TabID] = [
        .home,
        .history,
        .remote,
        .settings,
        .search
    ]

    public var body: some View {
        ZStack {
            if let tmdbManager {
                TabView(selection: $selectedTab) {
                    ForEach(tabs, id: \.self) { tab in
                        Tab(value: tab) {
                            switch tab {
                            case .home:
                                WatchHomeView()
                            case .history:
                                WatchHistoryView()
                            case .remote:
                                WatchRemoteView()
                            case .settings:
                                WatchSettingsView()
                            case .search:
                                WatchSearchView()
                            default:
                                EmptyView()
                            }
                        }
                    }
                }
                .environment(tmdbManager)
            } else if !hasShownCloudSavePrompt {
                CloudSavePrompt(cloudKitSync: cloudKitSync)
            } else {
                ProgressView()
            }
        }
        .alert(isPresented: $showError) {
            Alert(
                title: Text("Error"),
                message: Text("\(error, default: "Unknown Error")")
            )
        }
        .task {
            do {
                let manager = try TMDBManager(
                    defaultsManager: defaultsManager
                )

                self.tmdbManager = manager

                try await self.cloudKitSync.saveToCloud()
            } catch {
                self.error = error.localizedDescription
                self.showError = true
            }
        }

    }
}
#endif
