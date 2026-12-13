//
//  TVDetailToolbar.swift
//  MoviesAPICore
//
//  Created by Aryan Rogye on 11/6/26.
//

#if os(macOS) || os(iOS)

import SwiftUI
import MoviesAPIData

struct TVDetailToolbar: ToolbarContent {

    @Environment(PlaybackSession.self) var playbackSession

    let result: KTSearchResult
    let tvUrl: URL?
    let history: History?
    @Binding var displayServer: KTDisplayServer
    let onResetPlaybackProgress: () -> Void
#if os(iOS)
    @Binding var showRemoteSheet: Bool
#endif
#if os(macOS)
    @Binding var reloadID: UUID
    @Binding var hideSeasonsAndEpisodes: Bool
    @Bindable var webViewModel: EmbeddedMovieViewModel
#endif
    let onSaveCurrentPlaybackPosition: () -> Void
    let onDismiss: () -> Void


    var body: some ToolbarContent {
        backbutton

#if os(macOS)
        ToolbarSpacer(.flexible)
#endif

        ToolbarItemGroup(placement: .primaryAction) {
#if os(macOS)
            Menu {
                hideSeasonAndEpisodes
            } label: {
                Image(systemName: "ellipsis")
            }
            .menuIndicator(.hidden)
            .environment(\.menuOrder, .fixed)
#endif

            /// Server Picker
            displayServerPicker

            /// Reload Button
        }

        /// Mainly for the iPhone Duo
#if os(iOS)
        if #available(iOS 27.0, *) {
            ToolbarItem(placement: .primaryAction) {
                reloadbutton
            }
            .visibilityPriority(.high)

            ToolbarItem(placement: .topBarTrailing) {
                remoteButton
            }
            .visibilityPriority(.low)
        } else {
            ToolbarItem(placement: .primaryAction) {
                reloadbutton
            }
            ToolbarItem(placement: .topBarTrailing) {
                remoteButton
            }
        }
#else
        ToolbarItem(placement: .primaryAction) {
            reloadbutton
        }
#endif
    }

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
        #elseif os(macOS)
        ToolbarItem(placement: .navigation) {
            backButtonView
        }
        #endif
    }

    private var backButtonView: some View {
        Button {
#if os(macOS)
            webViewModel.stopPlayback()
#endif
            onSaveCurrentPlaybackPosition()
            if playbackSession.isPlaying(result) {
                playbackSession.stop()
            }
            onDismiss()
        } label: {
            Image(systemName: "chevron.backward")
        }
    }

    // MARK: - Remote Button
    @ViewBuilder
    private var remoteButton: some View {
        #if os(iOS)
        Button {
            showRemoteSheet = true
        } label: {
            Image(systemName: "appletvremote.gen4")
        }
        #endif
    }

    // MARK: - Hide Season And Episodes
    @ViewBuilder
    private var hideSeasonAndEpisodes: some View {
#if os(macOS)
        /// Player Only on macOS
        Button {
            hideSeasonsAndEpisodes.toggle()
        } label: {
            Label(
                "Player Only",
                systemImage: hideSeasonsAndEpisodes ? "eye.slash" : "eye"
            )
            .labelStyle(.titleAndIcon)
        }
#endif
    }

    // MARK: - Display Server Picker
    private var displayServerPicker: some View {
        Menu {
            ForEach(KTDisplayServer.entries, id: \.self) { server in
                Button {
                    self.displayServer = server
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
        if let tvUrl {
            Button {
                onSaveCurrentPlaybackPosition()
                onResetPlaybackProgress()
#if os(macOS)
                reloadID = UUID()
#else
                playbackSession.webView?.load(tvUrl)
#endif
            } label: {
                Image(systemName: "arrow.clockwise")
            }
        }
    }
}

#endif
