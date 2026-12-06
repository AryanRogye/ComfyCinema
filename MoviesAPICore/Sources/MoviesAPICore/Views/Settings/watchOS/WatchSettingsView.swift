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
            NavigationLink {
                WatchReorderTabsView()
            } label: {
                Text("Reorder Tabs")
            }
        }
    }
}
#endif
