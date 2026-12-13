//
//  TVVideoView.swift
//  MoviesAPICore
//
//  Created by Aryan Rogye on 12/13/26.
//

#if os(macOS) || os(iOS)

import WebKit
import SwiftUI

struct TVVideoView: View {

    let tvUrl: URL
    let playerID: UUID
    let seasonNumber: Int?
    let episodeNumber: Int?
    let result: KTSearchResult
    let hideSeasonsAndEpisodes: Bool
    let geometry: GeometryProxy

    @Bindable var vm: EmbeddedMovieViewModel
    @Bindable var logStore: PlaybackLogStore
    let onReceiveTimeInfo: (TimeInfo, UUID, Int?, Int?) -> Void
    let onScreenshot: (WKWebView, KTSearchResult) -> Void

    var body: some View {
#if os(iOS)
        EmbeddedMovieView(url: tvUrl, vm: vm) { timeInfo in
            onReceiveTimeInfo(timeInfo,  playerID, seasonNumber, episodeNumber)
        } iFrameLogs: { log in
            logStore.addIFrame(log)
        } videoFrameLogs: { log in
            logStore.addVideo(log)
        } navigationLogs: { log in
            logStore.addNavigation(log)
        }  onWKWebView: { webView in
            /// schedule to take a screenshot every 2 mins
            onScreenshot(webView, result)
        }
        .id(playerID)
        .frame(maxWidth: .infinity)
        .frame(height: 200)
        .padding(.horizontal, 10)
#elseif os(macOS)
        EmbeddedMovieView(url: tvUrl, vm: vm) { timeInfo in
            onReceiveTimeInfo(timeInfo,  playerID, seasonNumber, episodeNumber)
        } iFrameLogs: { log in
            logStore.addIFrame(log)
        } videoFrameLogs: { log in
            logStore.addVideo(log)
        } navigationLogs: { log in
            logStore.addNavigation(log)
        } onWKWebView: { webView in
            onScreenshot(webView, result)
        }
        .id(playerID)
        .frame(maxWidth: .infinity)
        .frame(
            height: hideSeasonsAndEpisodes
            ? geometry.size.height - 50
            : 400
        )
        .padding(.horizontal, 10)
        .padding(.top, hideSeasonsAndEpisodes ? 0 : 50)
        .padding(.vertical, hideSeasonsAndEpisodes ? 50 : 0)
#endif
    }
}

#endif
