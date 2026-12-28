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
        if #available(iOS 27.0, *) {
            ToolbarItem(placement: .primaryAction) {
                remoteButton
            }
            .visibilityPriority(.high)

            ToolbarOverflowMenu {
                movieActions
            }
        } else {
            ToolbarItem(placement: .primaryAction) {
                remoteButton
            }
            movieMenu
        }
#else
        movieMenu
#endif

        ToolbarItemGroup(placement: .primaryAction) {
            displayServerPicker
            reloadbutton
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
    private var remoteButton: some View {
        Button {
            showRemoteSheet = true
        } label: {
            Image(systemName: "appletvremote.gen4")
        }
    }
#endif

    // MARK: - Back Button
    private var backbutton: some ToolbarContent {
        ToolbarItem(placement: .navigation) {
            Button {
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
            } label: {
                Image(systemName: "chevron.backward")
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
            Button {
#if os(macOS)
                reloadID = UUID()
#else
                playbackSession.webView?.load(movieUrl)
#endif
            } label: {
                Image(systemName: "arrow.clockwise")
            }
        }
    }
}

#endif
