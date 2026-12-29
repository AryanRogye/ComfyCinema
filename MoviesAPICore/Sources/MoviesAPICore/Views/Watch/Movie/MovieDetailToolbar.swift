//
//  MovieDetailToolbar.swift
//  MoviesAPICore
//
//  Created by Aryan Rogye on 11/6/26.
//

#if os(macOS) || os(iOS)

import SwiftUI
import MoviesAPIData

struct MovieDetailToolbar: ToolbarContent {

    @Environment(PlaybackSession.self) var playbackSession

    let result: KTSearchResult
    let history: History?
    @Binding var movieUrl: URL?
    @Binding var showCreateCollection: Bool
    @Binding var collectionName: String
    @Binding var collectionResultToAdd: KTSearchResult?
    @Binding var displayServer: KTDisplayServer
#if os(iOS)
    @Binding var showRemoteSheet: Bool
#endif
#if os(macOS)
    @Binding var reloadID: UUID
    @Bindable var webViewModel: EmbeddedMovieViewModel
#endif


    let screenshotter: EmbeddedMovieScreenshoter
    let onDismiss: () -> Void

    var body: some ToolbarContent {
        backbutton

#if os(macOS)
        ToolbarSpacer(.flexible)
#endif

#if os(iOS)
        if #available(iOS 27.1, *) {
            ToolbarItem(placement: .primaryAction) {
                HStack(spacing: 12) {
                    remoteButton
                        .frame(width: 44, height: 44)
                    displayServerPicker
                }
            }
            .axisBehavior(.horizontalOnly)
            .visibilityPriority(.high)
        } else {
            remoteItem
            serverItem
        }

        if #available(iOS 27.0, *) {
            ToolbarOverflowMenu {
                movieActions
            }
        } else {
            movieMenu
        }
#else
        movieMenu
        serverItem
#endif

        ToolbarItem(placement: .primaryAction) {
            reloadbutton
        }
    }

    private var serverItem: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            displayServerPicker
        }
    }

    private var movieMenu: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Menu {
                movieActions
            } label: {
                Image(systemName: "ellipsis")
            }
            .menuIndicator(.hidden)
            .environment(\.menuOrder, .fixed)
        }
    }

    @ViewBuilder
    private var movieActions: some View {
        historyId
        CollectionFavoriteMenu(
            result: result,
            showCreateCollection: $showCreateCollection,
            collectionName: $collectionName,
            collectionResultToAdd: $collectionResultToAdd
        )
    }

    // MARK: - Remote Button
#if os(iOS)
    @ToolbarContentBuilder
    private var remoteItem: some ToolbarContent {
        if #available(iOS 27.0, *) {
            ToolbarItem(placement: .primaryAction) {
                remoteButton
            }
            .visibilityPriority(.high)
        } else {
            ToolbarItem(placement: .primaryAction) {
                remoteButton
            }
        }
    }

    private var remoteButton: some View {
        Button("Remote", systemImage: "appletvremote.gen4") {
            showRemoteSheet = true
        }
        .labelStyle(.iconOnly)
    }
#endif

    // MARK: - Back Button
    @ToolbarContentBuilder
    private var backbutton: some ToolbarContent {
#if os(iOS)
        if #available(iOS 27.0, *) {
            ToolbarItem(placement: .navigation) {
                backButtonView
            }
            .visibilityPriority(.high)
        } else {
            ToolbarItem(placement: .navigation) {
                backButtonView
            }
        }
#else
        ToolbarItem(placement: .navigation) {
            backButtonView
        }
#endif
    }

    private var backButtonView: some View {
        Button("Back", systemImage: "chevron.backward") {
#if os(macOS)
            webViewModel.stopPlayback()
#endif
            if playbackSession.isPlaying(result) {
                playbackSession.stop()
            }

            if movieUrl != nil {
                screenshotter.stop()
                self.movieUrl = nil
            } else {
                onDismiss()
            }
        }
    }

    @ViewBuilder
    private var historyId: some View {
        if let history {
            Button {
#if os(iOS)
                UIPasteboard.general.string = history.id.uuidString
#elseif os(macOS)
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(
                    history.id.uuidString,
                    forType: .string
                )
#endif
            } label: {
                Text(history.id.uuidString)
            }
        }
    }

    // MARK: - Display Server Picker
    private var displayServerPicker: some View {
        Menu {
            ForEach(KTDisplayServer.entries, id: \.self) { server in
                Button {
                    displayServer = server
                } label: {
                    if displayServer == server {
                        Label(server.rawValue, systemImage: "checkmark")
                    } else {
                        Text(server.rawValue)
                    }
                }
            }
        } label: {
            Text(displayServer.rawValue)
                .foregroundStyle(.yellow)
        }
        .tint(.yellow)
    }

    // MARK: - Reload Button
    @ViewBuilder
    private var reloadbutton: some View {
        if let movieUrl {
            Button("Reload", systemImage: "arrow.clockwise") {
#if os(macOS)
                reloadID = UUID()
#else
                playbackSession.webView?.load(movieUrl)
#endif
            }
        }
    }
}

#endif
