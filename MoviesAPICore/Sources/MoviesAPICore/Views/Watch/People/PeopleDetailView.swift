//
//  PeopleDetailView.swift
//  MoviesAPICore
//
//  Created by Aryan Rogye on 11/19/26.
//

#if os(macOS) || os(iOS)

import SwiftUI

struct PeopleDetailView: View {

    @Environment(TMDBManager.self) var tmdbManager
    @Environment(PlaybackSession.self) var playbackSession
    @Environment(\.dismiss) var dismiss

    @Binding var displayServer: KTDisplayServer
    let result: KTSearchResult

    @State private var results: [KTSearchResult] = []
    @State private var error: String?
    @State private var showError: Bool = false

    @State private var searchResult: KTSearchResult?
    @State private var isSearching: Bool = false

    var body: some View {
        ZStack {
            if isSearching {
                IsSearchingView(name: result.title ?? result.name)
            } else if results.isEmpty {
                SearchResultsEmpty(name: result.title ?? result.name)
            } else {
                ScrollView {
                    ForEach(results) { result in
                        SearchResultsRow(result: result)
                            .onTapGesture {
                                playbackSession.stop()
                                searchResult = result
                            }
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .navigationBarBackButtonHidden()
        .toolbar {
            ToolbarItem(placement: .navigation) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "chevron.backward")
                }
            }
        }
        .navigationDestination(item: $searchResult) { searchResult in
            WatchDetailView(result: searchResult)
        }
        .alert(isPresented: $showError) {
            Alert(
                title: Text("Error"),
                message: Text("\(error, default: "Unknown Error")")
            )
        }
        .task {
            do {
                isSearching = true
                defer { isSearching = false }
                results = try await tmdbManager.creditsForPerson(id: result.id)
            } catch {
                self.error = error.localizedDescription
                self.showError = true
            }
        }
    }
}

private struct SearchResultsEmpty: View {

    let name: String?

    var body: some View {
        VStack(spacing: 16) {
            Text("No results found For \(name ?? "(Name not available)")")
                .font(.title2.weight(.semibold))
                .lineLimit(2)
        }
        .padding(.horizontal, 32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct IsSearchingView: View {

    let name: String?

    var body: some View {
        VStack(spacing: 16) {
            ProgressView()
                .controlSize(.large)

            VStack(spacing: 6) {
                Text(name ?? "")
                    .font(.title2.weight(.semibold))
                    .lineLimit(2)

                Text("Searching movies and TV shows…")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

#endif
