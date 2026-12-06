//
//  TVDetailView.swift
//  MoviesAPICore
//
//  Created by Aryan Rogye on 9/17/26.
//

#if os(macOS) || os(iOS)

import SwiftUI
import SwiftData
import WebKit
import MoviesAPIData

enum TVDetailSelectedOption: String, CaseIterable {
    case episodes = "Episodes"
    case moreLikeThis = "More Like This"
    case castAndCrew = "Cast"
    case ratingsAndReviews = "Reviews"
}


public struct TVDetailView: View {

#if os(macOS)
    @Environment(WindowCoordinatorContainer.self) private var windowContainer
    @Environment(RemoteServer.self) private var remoteServer
#endif
    @Environment(TMDBManager.self) private var tmdbManager
    @Environment(PlaybackSession.self) private var playbackSession
    @Environment(CloudKitSyncService.self) private var cloudKitSyncService
    @Environment(DefaultsManager.self) private var defaultsManager
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    @Query var history: [History]
    @Binding var displayServer: KTDisplayServer
    let result: KTSearchResult

    public init(
        displayServer: Binding<KTDisplayServer>,
        result: KTSearchResult,
        restoredPlayback: PlaybackSession.TVPlayback? = nil
    ) {
        self._displayServer = displayServer
        self.result = result
        self._selectedSeasonNumber = .init(initialValue: restoredPlayback?.seasonNumber)
        self._seasonInfo = .init(initialValue: restoredPlayback?.seasonInfo)
        self._selectedEpisode = .init(initialValue: restoredPlayback?.episode)
        self._tvUrl = .init(initialValue: restoredPlayback?.url)
    }
    public init(displayServer: Binding<KTDisplayServer>, result: KTSearchResult, seasonNumber: Int?, episodeNumber: Int?) {
        self._displayServer = displayServer
        self.result = result
        self._selectedSeasonNumber = .init(initialValue: seasonNumber)
        self._selectedEpisodeNumber = .init(initialValue: episodeNumber)
    }

    @State private var error: String?
    @State private var showError: Bool = false

    @State private var tvShow: KTTVShow?
    @State private var selectedSeasonNumber: Int? = nil
    @State private var pendingEpisodeNumber: Int? = nil
    @State private var selectedEpisodeNumber: Int? = nil

    @State private var loadSeasonTask: Task<Void, Never>?
    @State private var isLoadingSeason = false

    @State private var seasonInfo: KTSeasonInfo?
    @State private var selectedEpisode: KTEpisode? = nil
    @State private var credits: KTCredits? = nil

    @State private var tvUrl: URL?
    @State private var reloadID = UUID()

    @State private var hideSeasonsAndEpisodes: Bool = false

    /// Not observed: updated ~once a second during playback, never displayed.
    @State private var progress = PlaybackProgressTracker()
    @State private var timeInfoTask: Task<Void, Never>?

    @State private var optionSelected: TVDetailSelectedOption = .episodes

    @State private var showingLogs = false
    @State private var logStore = PlaybackLogStore()

    @State private var showCreateCollection: Bool = false
    @State private var collectionName: String = ""
    @State private var collectionResultToAdd: KTSearchResult?
#if os(iOS)
    @State private var showRemoteSheet = false
#endif

    @State private var currentHistory: History?

    @State var webviewModel: EmbeddedMovieViewModel = .init()
    @State private var screenshotter = EmbeddedMovieScreenshoter()

    public var body: some View {
        GeometryReader { geometry in
            ScrollView {
                if let tvUrl {
                    let playerID = reloadID
                    let seasonNumber = selectedSeasonNumber
                    let episodeNumber = selectedEpisode.map { Int($0.episodeNumber) }
#if os(iOS)
                    EmbeddedMovieView(url: tvUrl, vm: webviewModel) { timeInfo in
                        receiveTimeInfo(timeInfo, playerID: playerID, season: seasonNumber, episode: episodeNumber)
                    } iFrameLogs: { log in
                        logStore.addIFrame(log)
                    } videoFrameLogs: { log in
                        logStore.addVideo(log)
                    } navigationLogs: { log in
                        logStore.addNavigation(log)
                    }  onWKWebView: { webView in
                        /// schedule to take a screenshot every 2 mins
                        screenshotter.scheduleWebViewScreenshot(webView: webView, for: result)
                    }
                    .id(reloadID)
                    .frame(maxWidth: .infinity)
                    .frame(height: 200)
                    .padding(.horizontal, 10)
#elseif os(macOS)
                    EmbeddedMovieView(url: tvUrl, vm: webviewModel) { timeInfo in
                        receiveTimeInfo(timeInfo, playerID: playerID, season: seasonNumber, episode: episodeNumber)
                    } iFrameLogs: { log in
                        logStore.addIFrame(log)
                    } videoFrameLogs: { log in
                        logStore.addVideo(log)
                    } navigationLogs: { log in
                        logStore.addNavigation(log)
                    } onWKWebView: { webView in
                        /// schedule to take a screenshot every 2 mins
                        screenshotter.scheduleWebViewScreenshot(webView: webView, for: result)
                        /// Attach here: `webviewModel.webView` is weak + ObservationIgnored, so onChange can miss it
                        remoteServer.attachWebViewFunctions(webView)
                    }
                    .id(reloadID)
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
                } else {
                    EpisodeImageView(
                        result: result,
                        tvShow: tvShow
                    )
                    .scrollViewStretch()
                }

                if !hideSeasonsAndEpisodes {

                    TVShowInfoView(
                        selectedEpisode: selectedEpisode
                    )

                    HStack(spacing: 12) {
                        ForEach(TVDetailSelectedOption.allCases, id: \.self) { option in
                            let isSelected = optionSelected == option

                            Text(option.rawValue)
                                .minimumScaleFactor(0.5)
                                .lineLimit(1)
                                .layoutPriority(1)
                                .foregroundStyle(
                                    isSelected ? .primary : .secondary
                                )
                                .frame(height: 30, alignment: .bottom)
                                .overlay(alignment: .top) {
                                    Rectangle()
                                        .fill(isSelected ? .yellow : .clear)
                                        .frame(height: 4)
                                        .scaleEffect(
                                            x: isSelected ? 1 : 0,
                                            y: 1,
                                            anchor: .leading
                                        )
                                        .animation(.easeInOut(duration: 0.25), value: isSelected)
                                }
                                .contentShape(.rect)
                                .onTapGesture {
                                    withAnimation(.spring) {
                                        optionSelected = option
                                    }
                                }
                        }
                        Spacer()
                    }
                    .padding(.horizontal)

                    switch optionSelected {
                    case .episodes:
                        EpisodesOptionView(
                            defaultsManager: defaultsManager,
                            seasonInfo: seasonInfo,
                            tvShow: tvShow,
                            selectedEpisode: $selectedEpisode,
                            selectedSeasonNumber: $selectedSeasonNumber,
                            isLoadingSeason: isLoadingSeason
                        )
                        .padding(.bottom, 8)
                    case .moreLikeThis:
                        TVMoreLikeThis(result: result)
                            .padding(.bottom, 8)
                    case .castAndCrew:
                        CastAndCrew(credits: credits, mediaType: result.mediaType)
                            .padding(.bottom, 8)
                    case .ratingsAndReviews:
                        RatingsAndReviews(result: result, type: .tv)
                            .padding(.bottom, 8)
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
        .scrollDisabled(hideSeasonsAndEpisodes)
        .navigationBarBackButtonHidden()
        .navigationTitle(result.name ?? result.title ?? "")
        .alert(isPresented: $showError) {
            Alert(
                title: Text("Error"),
                message: Text("\(error, default: "Unknown Error")")
            )
        }
        .onDisappear {
#if os(macOS)
            webviewModel.stopPlayback()
            remoteServer.onPlay = nil
            remoteServer.onPause = nil
            remoteServer.onEnterFullscreen = nil
            remoteServer.onExitFullscreen = nil
#endif
            saveCurrentPlaybackPosition()
        }
        .modifier(CreateCollectionViewModifier(
            showCreateCollection: $showCreateCollection,
            collectionName: $collectionName,
            collectionResultToAdd: $collectionResultToAdd
        ))
#if os(iOS)
        .sheet(isPresented: $showRemoteSheet) {
            RemoteClientView(
                result: result,
                season: seasonInfo.map { Int($0.seasonNumber) },
                episode: selectedEpisode.map { Int($0.episodeNumber) }
            )
        }
#endif
        .sheet(isPresented: $showingLogs) {
            NavigationStack {
                IFrameLogsView(store: logStore)
            }
            .frame(minWidth: 400, minHeight: 400)
        }
        .toolbar {
#if os(macOS)
            TVDetailToolbar(
                result: result,
                tvUrl: tvUrl,
                history: currentHistory,
                onShowLogs: { showingLogs = true },
                showCreateCollection: $showCreateCollection,
                collectionName: $collectionName,
                collectionResultToAdd: $collectionResultToAdd,
                displayServer: $displayServer,
                onResetPlaybackProgress: { progress.reset() },
                reloadID: $reloadID,
                hideSeasonsAndEpisodes: $hideSeasonsAndEpisodes,
                webViewModel: webviewModel,
                onSaveCurrentPlaybackPosition: saveCurrentPlaybackPosition,
                onDismiss: {
                    cloudKitSyncService.syncSaveToCloud()
                    screenshotter.stop()
                    dismiss()
                }
            )
#elseif os(iOS)
            TVDetailToolbar(
                result: result,
                tvUrl: tvUrl,
                history: currentHistory,
                onShowLogs: { showingLogs = true },
                showCreateCollection: $showCreateCollection,
                collectionName: $collectionName,
                collectionResultToAdd: $collectionResultToAdd,
                displayServer: $displayServer,
                onResetPlaybackProgress: { progress.reset() },
                showRemoteSheet: $showRemoteSheet,
                onSaveCurrentPlaybackPosition: saveCurrentPlaybackPosition,
                onDismiss: {
                    cloudKitSyncService.syncSaveToCloud()
                    screenshotter.stop()
                    dismiss()
                }
            )
#endif
        }
        .onDisappear {
            timeInfoTask?.cancel()
            timeInfoTask = nil
            screenshotter.stop()
#if os(macOS)
            webviewModel.stopPlayback()
            remoteServer.clearClosures()
#endif
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase != .active {
                saveCurrentPlaybackPosition()
            }
        }
        /// If we pick a season number, we must clear out any existing values
        .onChange(of: selectedSeasonNumber) { _, newValue in
            if let newValue {
                saveCurrentPlaybackPosition()
                clearPlaybackPosition()
                seasonInfo = nil
                tvUrl = nil
                selectedEpisode = nil
                selectedEpisodeNumber = nil
                loadSeason(season: newValue, pickingEpisode: pendingEpisodeNumber)
                pendingEpisodeNumber = nil
            }
        }
        /// If we pick a episode number, we clear out any web values so the view is clear
        /// and start the tv show
        .onChange(of: selectedEpisode) { _, newValue in
            if let newValue, let selectedSeasonNumber {
                saveCurrentPlaybackPosition()
                clearPlaybackPosition()
                tvUrl = nil
                reloadID = UUID()
                loadTVShow(season: selectedSeasonNumber, episode: Int(newValue.episodeNumber))
            }
        }
        /// If we change a server, we must reload
        /// and load the tv show again
        .onChange(of: displayServer) {
            if let selectedSeasonNumber, let selectedEpisode {
                saveCurrentPlaybackPosition()
                clearPlaybackPosition()
                self.tvUrl = nil
                reloadID = UUID()
                loadTVShow(season: selectedSeasonNumber, episode: Int(selectedEpisode.episodeNumber))
            }
        }
#if os(macOS)
        .onAppear {
            remoteServer.attachKTDisplayServerFunctions(
                onSetServer: { server in
                    self.displayServer = server
                },
                onGetServer: {
                    return self.displayServer
                }
            )
            remoteServer.attachEpisodeFunctions(
                onNextEpisode: {
                    loadNextEpisode()
                },
                onLastEpisode: {
                    loadLastEpisode()
                }
            )
        }
        .onChange(of: webviewModel.webView, initial: true) { _, webView in
            guard let webView else {
                remoteServer.clearClosures(
                    avoidingKTDisplayServer: true,
                    avoidingEpisodeFunctions: true
                )
                return
            }
            remoteServer.attachWebViewFunctions(webView)
            remoteServer.attachOnBackServerFunction { [weak webView] in
                await webView?.pauseAllMediaPlayback()
                await webView?.closeAllMediaPresentations()

                let deadline = ContinuousClock.now + .seconds(3)
                while let webView, webView.fullscreenState != .notInFullscreen, ContinuousClock.now < deadline {
                    try? await Task.sleep(for: .milliseconds(50))
                }
                cloudKitSyncService.syncSaveToCloud()
                screenshotter.stop()
                dismiss()
            }
        }
#endif
        /// Attach history if we came including the tvUrl being nil and the currentHistory not being set
        .task {
            if tvUrl != nil,
               currentHistory == nil,
               let selectedSeasonNumber,
               let selectedEpisode {
                attachHistory(season: selectedSeasonNumber, episode: Int(selectedEpisode.episodeNumber))
            }
        }
        /// if we load in wtih selectedSeasonNumber and selectedEpisodeNumber
        /// we can load in the season right away
        .task {
            if let selectedSeasonNumber, let selectedEpisodeNumber {
                loadSeason(season: selectedSeasonNumber, pickingEpisode: selectedEpisodeNumber)
            }
        }
        /// Get TV Show Info on launch
        .task {
            do {
                tvShow = try await tmdbManager.infoOnTV(for: Int(result.id))
            } catch {
                self.error = error.localizedDescription
                self.showError = true
            }
        }
    }

    private func loadNextEpisode() {
        guard let seasonInfo = seasonInfo else { return }
        guard let selectedEpisode = selectedEpisode else { return }

        guard let index = seasonInfo.episodes.firstIndex(
            where: { $0.episodeNumber == selectedEpisode.episodeNumber }
        ) else {
            return
        }

        let nextIndex = index + 1

        guard seasonInfo.episodes.indices.contains(nextIndex) else {
            /// this means that there is a new season we should be trying to play
            playNextSeason()
            return
        }
        self.selectedEpisode = seasonInfo.episodes[nextIndex]
    }

    private func loadLastEpisode() {
        guard let seasonInfo = seasonInfo else { return }
        guard let selectedEpisode = selectedEpisode else { return }

        guard let index = seasonInfo.episodes.firstIndex(
            where: { $0.episodeNumber == selectedEpisode.episodeNumber }
        ) else {
            return
        }

        let previousIndex = index - 1

        guard seasonInfo.episodes.indices.contains(previousIndex) else {
            /// this means that there is a new season we should be trying to play
            playLastSeason()
            return
        }

        self.selectedEpisode = seasonInfo.episodes[previousIndex]
    }

    private func playLastSeason() {
        guard let tvShow, let selectedSeasonNumber else { return }

        let lastSeason = tvShow.seasons
            .filter {
                Int($0.seasonNumber) < selectedSeasonNumber &&
                /// don't fall back into "Specials" (season 0)
                $0.seasonNumber > 0 &&
                $0.episodeCount > 0
            }
            .max { $0.seasonNumber < $1.seasonNumber }

        guard let lastSeason else { return }
        pendingEpisodeNumber = Int(lastSeason.episodeCount)
        self.selectedSeasonNumber = Int(lastSeason.seasonNumber)
    }

    private func playNextSeason() {
        guard let tvShow, let selectedSeasonNumber else { return }

        let nextSeason = tvShow.seasons
            .filter { Int($0.seasonNumber) > selectedSeasonNumber && $0.episodeCount > 0 }
            .min { $0.seasonNumber < $1.seasonNumber }

        guard let nextSeason else { return }   // last season: nothing to play next

        pendingEpisodeNumber = 1
        self.selectedSeasonNumber = Int(nextSeason.seasonNumber)
    }

    /// Function loads a TV Show based on a season and episode number
    private func loadTVShow(season: Int, episode: Int) {
        do {
            let tvUrlString = displayServer.loadTvShow(showId: result.id, season: Int32(season), episode: Int32(episode))
            guard let url = URL(string: tvUrlString) else {
                throw DisplayServerError.cantConstructURL
            }

            attachHistory(season: season, episode: episode)

            /// ok to start on the background
            Task {
                do {
                    self.credits = try await tmdbManager.creditsForEpisode(
                        id: result.id,
                        seasonNumber: Int32(season),
                        episodeNumber: Int32(episode)
                    )
                } catch {
                    self.error = error.localizedDescription
                    self.showError = true
                }
            }
            self.startPlaybackSession(with: url, season: season)
            self.tvUrl = url
        } catch {
            self.error = error.localizedDescription
            self.showError = true
        }
    }

    /// Function loads the seasonInfo value of type `KTSeasonInfo?`
    private func loadSeason(season: Int, pickingEpisode: Int? = nil) {
        if isLoadingSeason { return }
        loadSeasonTask = Task {
            isLoadingSeason = true
            defer { isLoadingSeason = false }
            do {
                seasonInfo = try await tmdbManager.seasonInfo(for: Int(result.id), seasonNumber: season)

                /// if we're picking an episode, and seasonInfo does exist
                /// we pick that episode of the season
                /// should only get triggered if we came from history or playback
                if let pickingEpisode, let seasonInfo {
                    for episode in seasonInfo.episodes {
                        if (episode.episodeNumber == pickingEpisode) {
                            self.selectedEpisode = episode
                            return
                        }
                    }
                }
            } catch {
                self.error = error.localizedDescription
                self.showError = true
            }
        }
    }

    /// Function stores or replaces a history item and assigns the current history
    private func attachHistory(season: Int, episode: Int) {
        if let history = history.first(where: {
            $0.resultId == Int(result.id) &&
            $0.mediaType == .episode &&
            $0.season == season &&
            $0.episode == episode
        }) {
            history.watchedAt = .now
            history.updatedAt = history.watchedAt
            currentHistory = history
            cloudKitSyncService.syncSaveToCloud()
        } else {
            let history = History(
                resultId: Int(result.id),
                name: result.name ?? result.title ?? "",
                mediaType: .episode,
                season: season,
                episode: episode,
                posterPath: result.posterPath
            )
            currentHistory = history
            modelContext.insert(history)
            cloudKitSyncService.addToHistoryThenSync(history)
        }
    }

    /// Save current playback for the history item
    private func saveCurrentPlaybackPosition() {
        guard let timeInfo = progress.timeInfo else { return }
        updateLastStoppedAt(with: timeInfo)
    }

    /// Clears the playback position when we change season, episode, or the display server
    private func clearPlaybackPosition() {
        progress.reset()
        currentHistory = nil
    }

    /// Function updates the last time we stopped on this current video in the history
    private func updateLastStoppedAt(with timeInfo: TimeInfo) {
        guard let currentHistory else { return }
        currentHistory.lastStoppedAt = timeInfo.currentTime
        currentHistory.updatedAt = .now
        try? modelContext.save()
    }

    /// Function starts a playback session, this is only useful on iOS so that we can
    /// restore the session again
    private func startPlaybackSession(with url: URL, season: Int) {
        guard let seasonInfo, let selectedEpisode else { return }
        playbackSession.startEpisode(
            result: result,
            url: url,
            seasonInfo: seasonInfo,
            episode: selectedEpisode,
            seasonNumber: season
        )
    }

    /// Function is called by the `EmbeddedMovieView` when the time info we get is updated
    private func receiveTimeInfo(_ info: TimeInfo, playerID: UUID, season: Int?, episode: Int?) {
        guard playerID == reloadID,
              let currentHistory,
              currentHistory.season == season,
              currentHistory.episode == episode else { return }

        progress.timeInfo = info
        let now = Date.now
        if info.currentTime > 0,
           progress.lastSaveAt.map({ now.timeIntervalSince($0) >= 10 }) ?? true {
            updateLastStoppedAt(with: info)
            progress.lastSaveAt = now
        }
    }
}

#if DEBUG
#Preview {
    @Previewable @State var tmdbManager: TMDBManager?

    if let tmdbManager {
        NavigationStack {
            TVDetailView(
                displayServer: .constant(.moviesApi),
                result: KTSearchResult(
                    id: 38867,
                    mediaType: .tv,
                    title: nil,
                    name: "Lab Rats",
                    posterPath: "/lcQMvn9ZptPd3dxn0a17viRfi7Y.jpg",
                    profile_path: nil,
                    overview: """
                    Leo is an ordinary teenager who has moved into a high-tech "smart" house with his mother, inventor stepfather and Eddy, the computer that runs the house. Leo's life becomes less ordinary when, one day, he discovers a secret underground lab that houses three experiments: superhuman teenagers. The trio -- Adam, the strong one, Bree, the fast one and Chase, the smart one -- convinces Leo and his parents to let them leave their lab and join Leo at school, where they try to fit in while having to manage their unpredictable bionic strengths. As Leo figures out a way to keep his new pals' bionic abilities a secret, they help him build self-confidence.
                    """,
                    releaseDate: nil,
                    firstAirDate: nil,
                    logoPath: nil,
                    heroPosterPath: nil
                )
            )
            .environment(tmdbManager)
            .environment(PlaybackSession())
            .environment(BlockingService())
            .modelContainer(for: [Favorite.self, History.self], inMemory: true)
        }
    } else {
        ProgressView()
            .task {
                do {
                    tmdbManager = try .init(
                        tmdbClient: TMDBClientPreview(),
                        defaultsManager: DefaultsManager(),
                        token: "preview"
                    )
                } catch {
                    print(error.localizedDescription)
                }
            }
    }
}
#endif

#endif
