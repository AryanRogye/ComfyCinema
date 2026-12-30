//
//  MediaSectionCollectionViewContainer.swift
//  MoviesAPICore
//
//  Created by Aryan Rogye on 12/29/26.
//

#if os(iOS)

import SwiftUI

struct MediaSectionCollectionViewContainer: View {

    @Environment(TMDBManager.self) var tmdbManager

    @Binding var error: String?
    @Binding var showError: Bool

    /// Filter
    @AppStorage("home.selectedFilter")
    private var selectedFilter: LibraryFilter = .all

    /// When we click a search result this is what will get presented in the navigation
    @State private var selectedSearchResultFromUICollectionView: KTSearchResult?

    /// When a section header is clicked, we use these values to show it in a new view.
    /// We use `showSection` because `[any MediaListItem]` is not able to be presented
    /// using `navigationDestination(item:)`
    @State private var selectedViewAllMediaListItemsFromUICollectionView: [any MediaListItem] = []
    @State private var showSection = false

    /// Collection Creation Values
    @State private var showCreateCollection: Bool = false
    @State private var collectionName: String = ""
    @State private var collectionResultToAdd: AnyMediaListItem?

    private var collectionViewSections: [MediaSectionCollectionSection] {
        guard EnvFlags.useCollectionView else { return [] }
        var sections: [MediaSectionCollectionSection] = []

        if selectedFilter == .movies || selectedFilter == .all {
            sections.append(
                .init(
                    title: "Now Playing Movies",
                    contents: tmdbManager.nowPlayingMovies
                )
            )
        }
        if selectedFilter == .tv || selectedFilter == .all {
            sections.append(
                .init(
                    title: "Popular TV Shows",
                    contents: tmdbManager.popularTV
                )
            )
        }
        if selectedFilter == .movies || selectedFilter == .all {
            sections.append(
                .init(
                    title: "Popular Movies",
                    contents: tmdbManager.popularMovies
                )
            )
        }

        if selectedFilter == .tv || selectedFilter == .all {
            sections.append(
                .init(
                    title: "Top Rated TV Shows",
                    contents: tmdbManager.topRatedTV
                )
            )
        }

        if selectedFilter == .movies || selectedFilter == .all {
            sections.append(
                .init(
                    title: "Top Rated Movies",
                    contents: tmdbManager.topRatedMovies
                )
            )
        }

        return sections.filter { !$0.contents.isEmpty }
    }

    var body: some View {
        MediaSectionCollectionView(
            sections: collectionViewSections,
            error: $error,
            showError: $showError,
            showCreateCollection: $showCreateCollection,
            collectionName: $collectionName,
            collectionResultToAdd: $collectionResultToAdd,
            onSelectMediaItem: { result in
                self.selectedSearchResultFromUICollectionView = result
            },
            onViewAll: { items in
                selectedViewAllMediaListItemsFromUICollectionView = items
                showSection = true
            }
        )
        .ignoresSafeArea(.container, edges: .trailing)
        .navigationDestination(item: $selectedSearchResultFromUICollectionView) { searchResult in
            WatchDetailView(result: searchResult)
        }
        .navigationDestination(isPresented: $showSection) {
            MoviesAndTVShowDetailListView(
                contents: selectedViewAllMediaListItemsFromUICollectionView.map { AnyMediaListItem($0) },
                error: $error,
                showError: $showError
            )
        }
        .modifier(CreateCollectionModifier(
            showCreateCollection: $showCreateCollection,
            collectionName: $collectionName,
            collectionResultToAdd: $collectionResultToAdd
        ))
    }
}

#endif
