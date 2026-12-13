//
//  MoviesAndTVShowHeroView.swift
//  MoviesAPICore
//
//  Created by Aryan Rogye on 11/5/26.
//

#if os(macOS) || os(iOS)

import SwiftUI

// TODO: Make More Cleaner
struct MoviesAndTVShowHeroView<Media: MediaListItem>: View {

    @Environment(TMDBManager.self) var tmdbManager
    let contents: [Media]

    @State private var activeIndex: Int = 0
    @Namespace private var nm

    private let maxDots = 6

    private var visibleRange: Range<Int> {
        let count = contents.count
        guard count > maxDots else { return 0..<count }
        let start = min(max(activeIndex - maxDots / 2, 0), count - maxDots)
        return start..<(start + maxDots)
    }

    var displayName: String {
        if contents.isEmpty { return "" }
        return contents[activeIndex].displayName
    }

    var logoPath: String? {
        if contents.isEmpty { return nil }
        return contents[activeIndex].logoPath
    }

    var displayType: String {
        if contents.isEmpty { return "" }
        return contents[activeIndex].mediaType == .tv ? "TV Show" : "Movie"
    }

    var genres: String {
        if contents.isEmpty { return "" }
        return contents[activeIndex].genresTypes.map( { $0 }).joined(separator: " · ")
    }

    var description: String {
        if contents.isEmpty { return "" }
        return displayType + " · " + genres
    }

    @State private var isResolving: Bool = false
    @State private var resolveTask: Task<Void, Never>?
    @State private var resolvingMedia: Media?
    @State private var searchResult: KTSearchResult?
    @State private var goToDetail: Bool = false


    @State private var nextHeroTask: Task<Void, Never>?
    @State private var heroStartDate = Date()
    @State private var heroDuration: TimeInterval = 10
    /// Progress of the current hero, so it can pause and resume mid-way.
    @State private var heroRun = HeroRun()
    /// When the current running stretch began (nil while paused).
    @State private var heroSegmentStart: Date?

    @State private var isOnScreen = true
    @State private var isAppeared = false

    #if os(macOS)
    @Environment(\.controlActiveState) private var controlActiveState
    private var isWindowActive: Bool { controlActiveState != .inactive }
    #else
    @Environment(\.scenePhase) private var scenePhase
    private var isWindowActive: Bool { scenePhase == .active }
    #endif

    /// The carousel only advances (and the indicator only animates) while
    /// the window is active and the hero is actually visible.
    private var shouldRunHero: Bool {
        let result = isWindowActive && isOnScreen && isAppeared
            && !contents.isEmpty && selectedIndex != nil
        return result
    }


    @State private var error: String?
    @State private var showError: Bool = false
    @State private var selectedIndex: Int?

    var body: some View {
        ZStack {
            CarouselView(selectedIndex: $selectedIndex) {
                ForEach(contents, id: \.id) { result in
                    #if os(iOS)
                    if let path = result.heroPosterPath,
                       let url = URL(string: "https://image.tmdb.org/t/p/original\(path)") {
                        AsyncImage(url: url) { image in
                            GeometryReader { geometry in
                                image
                                    .resizable()
                                    .scaledToFill()
                                    .frame(
                                        width: geometry.size.width,
                                        height: geometry.size.height,
                                        alignment: .center
                                    )
                                    .clipped()
                            }
                            .overlay {
                                if resolvingMedia?.id == result.id && resolvingMedia?.mediaType == result.mediaType {
                                    ProgressView()
                                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                                        .background(.black.opacity(0.1))
                                }
                            }
                        } placeholder: {
                            Color.gray.opacity(0.2)
                        }
                    } else if let path = result.backdropPath,
                              let url = URL(string: "https://image.tmdb.org/t/p/original\(path)") {
                        AsyncImage(url: url) { image in
                            GeometryReader { geometry in
                                ZStack {
                                    image
                                        .resizable()
                                        .scaledToFill()
                                        .frame(width: geometry.size.width, height: geometry.size.height)
                                        .blur(radius: 35)
                                        .overlay(Color.black.opacity(0.3))

                                    image
                                        .resizable()
                                        .scaledToFit()
                                        .frame(width: geometry.size.width)
                                        .mask {
                                            LinearGradient(
                                                stops: [
                                                    .init(color: .clear, location: 0),
                                                    .init(color: .black, location: 0.15),
                                                    .init(color: .black, location: 0.85),
                                                    .init(color: .clear, location: 1)
                                                ],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            )
                                        }
                                        .position(x: geometry.size.width / 2, y: geometry.size.height * 0.4)
                                }
                                .frame(width: geometry.size.width, height: geometry.size.height)
                                .clipped()
                            }
                            .overlay {
                                if resolvingMedia?.id == result.id && resolvingMedia?.mediaType == result.mediaType {
                                    ProgressView()
                                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                                        .background(.black.opacity(0.1))
                                }
                            }
                        } placeholder: {
                            Color.gray.opacity(0.2)
                        }
                    }
                    #elseif os(macOS)
                    if let path = result.backdropPath,
                       let url = URL(string: "https://image.tmdb.org/t/p/original\(path)") {
                        AsyncImage(url: url) { image in
                            GeometryReader { geometry in
                                ZStack {
                                    image
                                        .resizable()
                                        .scaledToFill()
                                        .frame(width: geometry.size.width, height: geometry.size.height)
                                        .blur(radius: 35)
                                        .overlay(Color.black.opacity(0.3))

                                    image
                                        .resizable()
                                        .scaledToFit()
                                        .frame(width: geometry.size.width)
                                        .mask {
                                            LinearGradient(
                                                stops: [
                                                    .init(color: .clear, location: 0),
                                                    .init(color: .black, location: 0.15),
                                                    .init(color: .black, location: 0.85),
                                                    .init(color: .clear, location: 1)
                                                ],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            )
                                        }
                                        .position(x: geometry.size.width / 2, y: geometry.size.height * 0.4)
                                }
                                .frame(width: geometry.size.width, height: geometry.size.height)
                                .clipped()
                            }
                            .overlay {
                                if resolvingMedia?.id == result.id && resolvingMedia?.mediaType == result.mediaType {
                                    ProgressView()
                                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                                        .background(.black.opacity(0.1))
                                }
                            }
                        } placeholder: {
                            Color.gray.opacity(0.2)
                        }
                    }
                    #endif
                }
            } scrollProgress: { progress in
                guard !contents.isEmpty, progress.isFinite else { return }
                let newIndex = min(max(Int(progress.rounded()), 0), contents.count - 1)
                guard newIndex != activeIndex else { return }
                activeIndex = newIndex
            }
            .frame(height: 700)
            .scrollViewStretch()
            .overlay(alignment: .bottom) {
                ZStack {
                    // blur that ramps in toward the bottom
                    Rectangle()
                        .fill(.ultraThinMaterial)
                        .environment(\.colorScheme, .dark)
                        .mask(
                            LinearGradient(
                                stops: [
                                    .init(color: .clear, location: 0),
                                    .init(color: .black, location: 0.7)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )

                    // fade into the page background
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0),
                            .init(color: .black.opacity(0.5), location: 0.5),
                            .init(color: .black, location: 1)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
                .frame(height: 350)
                /// The images extend under the Duo sidebar / safe areas via
                /// backgroundExtensionEffect, so the fade has to as well.
                .ignoresSafeArea(edges: .horizontal)
                .allowsHitTesting(false)
            }

            VStack {
                Spacer()
                VStack {
                    textView

                    Text(description)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white.opacity(0.85))

                    Button {
                        if contents.indices.contains(activeIndex) {
                            let media = contents[activeIndex]
                            resolve(media)
                        }
                    } label: {
                        Label("Play", systemImage: "play.fill")
                            .foregroundStyle(.black)
                            .padding(12)
                            .padding(.horizontal, 32)
                            .background(.white, in: .capsule)
                    }
                    .buttonStyle(.plain)
                    .padding(.bottom, 8)
                    HStack(spacing: 6) {
                        ForEach(Array(visibleRange), id: \.self) { index in

                            let isFirstVisible = index == visibleRange.lowerBound
                            let isLastVisible  = index == visibleRange.upperBound - 1
                            let showSmall = (isFirstVisible || isLastVisible) && index != activeIndex

                            Capsule()
                                .fill(.gray.opacity(0.8))
                                .frame(
                                    width: activeIndex == index ? 20 : (showSmall ? 8 : 10),
                                    height: activeIndex == index ? 10 : (showSmall ? 8 : 10)
                                )
                                .overlay(alignment: .leading) {
                                    if activeIndex == index {
                                        HeroProgressIndicator(duration: heroDuration, run: heroRun)
                                            .id(heroStartDate)
                                    }
                                }
                                .clipShape(Capsule())
                                .animation(.smooth(duration: 0.35), value: activeIndex)
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .padding(.vertical)
            }
            .allowsTightening(false)
        }
        .alert(isPresented: $showError) {
            Alert(
                title: Text("Error"),
                message: Text("\(error, default: "Unknown Error")")
            )
        }
        .navigationDestination(isPresented: $goToDetail) {
            if let searchResult {
                WatchDetailView(result: searchResult)
            }
        }
        .onScrollVisibilityChange(threshold: 0.1) { visible in
            isOnScreen = visible
        }
        #if os(macOS)
        // macOS NavigationStack doesn't call onDisappear on the root when a view
        // is pushed (it just detaches it from the window), so check AppKit.
        .onWindowVisibilityChange { visible in
            isAppeared = visible
        }
        #else
        .onAppear {
            isAppeared = true
        }
        #endif
        .onDisappear {
            #if !os(macOS)
            isAppeared = false
            #endif
            resolveTask?.cancel()
        }
        .onChange(of: shouldRunHero) { _, run in
            run ? resumeHero() : pauseHero()
        }
        .onChange(of: selectedIndex) { _, newValue in
            /// The settled page is the source of truth; offset / width can be
            /// briefly wrong right after a width change (Duo hinge).
            if let newValue, contents.indices.contains(newValue) {
                activeIndex = newValue
            }
            startNewHero()
        }
        .onChange(of: contents) { _, newValue in
            guard !contents.isEmpty else { return }
            selectedIndex = 0
        }
    }

    /// A new hero is showing: restart its progress from zero.
    private func startNewHero() {
        nextHeroTask?.cancel()
        nextHeroTask = nil
        heroSegmentStart = nil
        heroStartDate = .now
        heroRun = HeroRun()
        if shouldRunHero { resumeHero() }
    }

    /// Continue the current hero from where it was paused.
    private func resumeHero() {
        guard !heroRun.isRunning else { return }

        let remaining = max(heroDuration - heroRun.elapsed, 0)
        heroSegmentStart = .now
        heroRun.isRunning = true

        nextHeroTask?.cancel()
        nextHeroTask = Task {
            try? await Task.sleep(for: .seconds(remaining))

            guard !Task.isCancelled,
                  let selectedIndex,
                  !contents.isEmpty else { return }

            withAnimation(.spring) {
                self.selectedIndex = (selectedIndex + 1) % contents.count
            }
        }
    }

    /// Stop the timer and freeze the indicator at its current progress.
    private func pauseHero() {
        guard heroRun.isRunning else { return }

        nextHeroTask?.cancel()
        nextHeroTask = nil

        let segment = heroSegmentStart.map { Date.now.timeIntervalSince($0) } ?? 0
        heroSegmentStart = nil
        heroRun = HeroRun(
            elapsed: min(heroRun.elapsed + segment, heroDuration),
            isRunning: false
        )
    }

    private func resolve(_ result: Media) {
        if isResolving { return }
        resolveTask = Task {

            self.resolvingMedia = result
            isResolving = true
            defer {
                isResolving = false
                resolvingMedia = nil
            }

            do {
                try await tmdbManager.search(result.displayName)
                if !tmdbManager.searchResults.isEmpty {
                    if let result = tmdbManager.searchResults.first(where: { $0.id == result.id }) {
                        self.searchResult = result
                        self.goToDetail = true
                    }
                    /// Clear once we finish
                    tmdbManager.clearSearchResults()
                }
            } catch {
                self.error = error.localizedDescription
                self.showError = true
            }
        }
    }

    @ViewBuilder
    private var textView: some View {
        if let logoPath,
           let url = URL(string: "https://image.tmdb.org/t/p/w500\(logoPath)") {
            AsyncImage(url: url) { image in
                image
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .padding(.horizontal, 6)
            }  placeholder: {
                Color.clear
            }
        } else {
            Text(displayName.uppercased())
                .font(.system(size: 44, weight: .heavy))
                .fontWidth(.condensed)
                .foregroundStyle(.white)
                .lineLimit(2)
                .minimumScaleFactor(0.6)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 6)
        }
    }
}

private struct HeroRun: Equatable {
    /// Seconds of progress already shown before the current running stretch.
    var elapsed: TimeInterval = 0
    var isRunning = false
}

private struct HeroProgressIndicator: View {
    let duration: TimeInterval
    let run: HeroRun

    @State private var progress: CGFloat

    init(duration: TimeInterval, run: HeroRun) {
        self.duration = duration
        self.run = run
        _progress = State(initialValue: Self.fraction(run.elapsed, of: duration))
    }

    var body: some View {
        Capsule()
            .fill(.white)
            .frame(width: 20, height: 10)
            .modifier(HeroProgressShader(progress: progress))
            .onAppear { apply(run) }
            .onChange(of: run) { _, run in apply(run) }
    }

    private func apply(_ run: HeroRun) {
        if run.isRunning {
            // Animate the rest of the way at the original speed.
            withAnimation(.linear(duration: max(duration - run.elapsed, 0))) {
                progress = 1
            }
        } else {
            // Setting the value without animation stops the running one, so
            // SwiftUI does no per-frame work while paused.
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                progress = Self.fraction(run.elapsed, of: duration)
            }
        }
    }

    private static func fraction(_ elapsed: TimeInterval, of duration: TimeInterval) -> CGFloat {
        guard duration > 0 else { return 1 }
        return CGFloat(min(max(elapsed / duration, 0), 1))
    }
}

/// Feeds the animated `progress` value into the `heroProgress` Metal shader.
private struct HeroProgressShader: ViewModifier, Animatable {
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        let progress = Float(progress)
        return content.visualEffect { content, proxy in
            content.colorEffect(
                ShaderLibrary.bundle(.module).heroProgress(
                    .float2(proxy.size),
                    .float(progress)
                )
            )
        }
    }
}

#endif
