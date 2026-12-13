//
//  SearchTab.swift
//  MoviesAPIClient
//

#if os(iOS)

import SwiftUI
import SwiftData
import MoviesAPIData

public struct SearchTab: View {

    @Environment(TMDBManager.self) private var tmdbManager
    @Environment(\.modelContext) private var modelContext
    /// Most recent first. Rows saved before `date` existed have nil dates and sort last.
    @Query(sort: \MoviesAPIData.SearchQuery.date, order: .reverse)
    private var searchQueries: [MoviesAPIData.SearchQuery]
    @State private var searchText: String = ""
    @State private var isSearching: Bool = false

    @State private var error: String?
    @State private var showError: Bool = false
    @State private var didSubmit: Bool = false
    @FocusState private var focused

    public init() {}

    private var years: [Int] {
        Set(tmdbManager.searchResults.compactMap(\.year)).sorted(by: >)
    }

    @State private var yearSelected: Int?
    @State private var mediaType: KTMediaType?

    /// All saved queries when `searchText` is empty, otherwise only those whose text contains it.
    private var filteredSearchQueries: [MoviesAPIData.SearchQuery] {
        let text = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return searchQueries }
        return searchQueries.filter { $0.query.localizedCaseInsensitiveContains(text) }
    }

    @State private var expandProgress: CGFloat = 0
    @State private var isExpanded: Bool = false

    private var animation: Animation = .bouncy(duration: 0.4, extraBounce: 0)

    public var body: some View {
        ScrollView {
            if tmdbManager.searchResults.isEmpty && didSubmit {
                ContentUnavailableView.search
            } else if didSubmit {
                SearchResultsView(
                    searchResults: tmdbManager.searchResults,
                    yearSelected: $yearSelected,
                    mediaType: $mediaType
                ) {
                    focused = false
                }
            } else {
                ContentUnavailableView(
                    "Find your next watch",
                    systemImage: "play.rectangle",
                    description: Text("Search for a movie or TV show by title.")
                )
                .frame(maxWidth: .infinity)
                .padding(.top, 24)
            }
        }
        .pullDownGesture(allowOverScroll: true) { state, translation, velocity in
            let distance: CGFloat = 200
            let progress = max(min(translation.y / distance, 1), 0)
            let springProgress = min(max(translation.y - distance, 0) / 720, 1) * 0.2
            let velocityProgress = max(min((velocity.y / 10) / distance, 1), 0)

            if state == .began || state == .changed {
                expandProgress = progress + springProgress
            } else {
                withAnimation(animation) {
                    if (progress + velocityProgress) > 0.5 {
                        expandProgress = 1
                        isExpanded = true
                    } else {
                        expandProgress = 0
                        isExpanded = false
                    }
                }
            }
        }
        .compositingGroup()
        .blur(radius: expandProgress * 12)
        .overlay {
            Rectangle()
                .foregroundStyle(.clear)
                .contentShape(.rect)
                .onTapGesture {
                    withAnimation(animation) {
                        expandProgress = 0
                        isExpanded = false
                    }
                }
                .allowsHitTesting(isExpanded)
        }
        .safeAreaBar(edge: .top, spacing: 0) {
            SearchTopArea(
                isDisabled: !didSubmit,
                years: years,
                expandProgress: expandProgress,
                yearSelected: $yearSelected,
                mediaType: $mediaType
            )
        }
        .overlay(alignment: .top) {
            ExpandableSearchBar(
                searchText: $searchText,
                focused: $focused,
                progress: $expandProgress,
                isExpanded: $isExpanded,
                showXMark: focused || !tmdbManager.searchResults.isEmpty,
                onSubmit: submit,
                clearResults: tmdbManager.clearSearchResults
            ) {
                RecentSearchQueries(queries: filteredSearchQueries) { query in
                    searchText = query
                    submit()
                    withAnimation(animation) {
                        expandProgress = 0
                        isExpanded = false
                    }
                }
            }
            .padding(.top, 10)
        }
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Text("Search")
                    .font(.title2)
                    .fontWeight(.bold)
                    .fixedSize()
                    .frame(minWidth: 100, alignment: .leading)
            }
            .sharedBackgroundVisibility(.hidden)
        }
        .scrollEdgeEffectStyle(.hard, for: .top)
        .onChange(of: searchText) { _, newValue in
            didSubmit = false
        }
        .alert(isPresented: $showError) {
            Alert(
                title: Text("Error"),
                message: Text("\(error, default: "Unknown Error")")
            )
        }
        .onTapGesture {
            focused = false
        }
        .onDisappear {
            focused = false
        }
    }

    private func submit() {
        guard !searchText.isEmpty else { return }
        guard !isSearching else { return }

        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else {
            tmdbManager.clearSearchResults()
            return
        }

        isSearching = true
        Task {
            defer { isSearching = false }
            do {
                try await tmdbManager.search(query)
                didSubmit = true
                if let existing = searchQueries.first(where: {
                    $0.query.caseInsensitiveCompare(query) == .orderedSame
                }) {
                    // Bump it back to the top.
                    existing.date = .now
                    return
                }
                modelContext.insert(MoviesAPIData.SearchQuery(query: query))
                try? modelContext.save()
            } catch {
                self.error = error.localizedDescription
                self.showError = true
            }
        }
    }
}

struct ExpandableSearchBar<Content: View>: View {

    @Binding var searchText: String
    var focused: FocusState<Bool>.Binding
    @Binding var progress: CGFloat
    @Binding var isExpanded: Bool
    let showXMark: Bool
    let onSubmit: () -> Void
    let clearResults: () -> Void
    @ViewBuilder var content: Content

    private let contentHeight: CGFloat = 290
    private let searchBarHeight: CGFloat = 45
    private var animation: Animation = .bouncy(duration: 0.4, extraBounce: 0)

    var body: some View {

        let height: CGFloat = searchBarHeight + (contentHeight - searchBarHeight) * progress
        let radius = min(30, height / 2)

        ScrollView {
            LazyVStack(spacing: 6) {
                content
            }
            .opacity(isExpanded ? 1 : 0)
        }
        .safeAreaBar(edge: .top, spacing: 0) {
            SearchBar()
        }
        .scrollIndicators(.hidden)
        .scrollEdgeEffectStyle(.soft, for: .top)
        .frame(height: height)
        .allowsHitTesting(isExpanded)
        .overlay {
            if !isExpanded {
                Rectangle()
                    .foregroundStyle(.clear)
                    .contentShape(.rect)
                    .onTapGesture {
                        withAnimation(animation) {
                            progress = 1
                            isExpanded = true
                        }
                    }
            }
        }
        .clipShape(.rect(cornerRadius: radius, style: .continuous))
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: radius, style: .continuous))
        .padding(.trailing, 60 * (1 - progress))
        .padding(.horizontal, 15)
        .geometryGroup()
    }

    @ContentBuilder
    private func SearchBar() -> some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(
                    .secondary.opacity(focused.wrappedValue ? 1 : 0.5)
                )
                .font(.body.weight(.medium))
                .scaleEffect(focused.wrappedValue ? 1.08 : 1.0)
                .symbolEffect(.pulse, value: focused.wrappedValue)
                .animation(.snappy(duration: 0.25), value: focused.wrappedValue)

            TextField(
                "Search Movies, TV, and People",
                text: $searchText,
                prompt: Text("Search Movies, TV, and People")
                    .foregroundStyle(.secondary)
                    .font(.body.weight(.medium))
            )
            .focused(focused)
            .submitLabel(.search)
            .onSubmit { onSubmit() }

            if showXMark {
                xmark
            }
        }
        .padding(.horizontal, 15)
        .frame(height: searchBarHeight)
        .padding(.top, 5 * progress)
        .onChange(of: isExpanded) { oldValue, newValue in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
                focused.wrappedValue = newValue
            }
        }
    }

    private var xmark: some View {
        Button {
            if !searchText.isEmpty {
                searchText = ""
            } else {
                focused.wrappedValue = false
            }
            clearResults()

            withAnimation(animation) {
                progress = 0
                isExpanded = false
            }
        } label: {
            Image(systemName: "xmark.circle.fill")
                .foregroundStyle(.secondary.opacity(0.6))
                .imageScale(.medium)
                .frame(width: 40, height: 40, alignment: .trailing)
                .symbolEffect(.bounce, value: showXMark)
        }
        .buttonStyle(.plain)
        .transition(.scale(scale: 0.7).combined(with: .opacity))
    }

}

struct SearchTopArea: View {

    let isDisabled: Bool
    let years: [Int]
    let expandProgress: CGFloat
    @Binding var yearSelected: Int?
    @Binding var mediaType: KTMediaType?

    var body: some View {
        HStack {
            Spacer()

            SearchFilterView(
                years: years,
                yearSelected: $yearSelected,
                mediaType: $mediaType
            )
            .disabled(isDisabled)
        }
        .buttonStyle(.glass)
        .compositingGroup()
        .opacity(1 - expandProgress)
        .blur(radius: 5 * expandProgress)
        .padding(.horizontal, 15)
        .frame(height: 45)
        .padding(.vertical, 10)
    }
}

#endif
