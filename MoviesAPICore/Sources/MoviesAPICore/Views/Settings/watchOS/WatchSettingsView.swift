//
//  WatchSettingsView.swift
//  MoviesAPICore
//
//  Created by Aryan Rogye on 12/5/26.
//

#if os(watchOS)

import SwiftUI

struct WatchSettingsView: View {
    var body: some View {
        List {
            ReorderView()
        }
    }
}

struct ReorderView: View {

    @AppStorage("TabOrdering") private var tabs: [TabID] = [
        .home,
        .history,
        .remote,
        .settings,
        .search
    ]

    var body: some View {
        ForEach(tabs, id: \.self) { item in
            Text(item.rawValue)
        }
        .onMove { source, destination in
            tabs.move(
                fromOffsets: source,
                toOffset: destination
            )
        }
    }
}
#endif
