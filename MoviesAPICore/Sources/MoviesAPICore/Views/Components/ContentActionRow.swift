//
//  ContentActionRow.swift
//  MoviesAPICore
//
//  Created by Aryan Rogye on 12/13/26.
//

#if os(iOS) || os(macOS)

import SwiftUI
import SwiftData
import MoviesAPIData

struct ContentActionRow: View {

    @Environment(\.modelContext) var modelContext
    let result: KTSearchResult
    let tvUrl: URL?
    @Binding var showCreateCollection: Bool
    @Binding var collectionName: String
    @Binding var collectionResultToAdd: KTSearchResult?
    let onShowLogs: () -> Void
    let onNextEpisode: () -> Void

    @Query var favorites: [Favorite]
    @Query var collections: [Collection]

    @State private var isDuoClosed = false

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    private var isDuoClosedPortrait: Bool {
        let result = isDuoClosed &&
        horizontalSizeClass == .compact &&
        verticalSizeClass == .regular

        print("IsDuoClosed: \(result)")

        return result
    }

    var body: some View {
        if #available(anyAppleOS 27.1, *) {
            content
                .onHingeChange { _, context in
                    isDuoClosed = context.hinge?.status == .closed
                }
        } else {
            content
        }
    }

    private var content: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 0) {
                favoriteView

                collectionView

                logsView

                copyUrlView

                nextEpisodeView
            }
        }
        .contentMargins(.leading, 16, for: .scrollContent)
        .contentMargins(.trailing, 32, for: .scrollContent)
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
    }

    // MARK: - Favorite View
    @ViewBuilder
    private var favoriteView: some View {
        let isFavorite = isFavorite(result)
        Button {
            withAnimation(.smooth) {
                toggleFavorite(isFavorite: isFavorite)
            }
        } label: {
            buttonLabel("Favorite", systemName: isFavorite ? "star.fill" : "star")
        }
        .accessibilityLabel("Toggle Favorite")
    }

    // MARK: - Collection View
    private var collectionView: some View {
        Menu {
            ForEach(collections) { collection in
                let inCollection = isInCollection(result, collection: collection)
                Button {
                    if inCollection {
                        collection.results.removeAll(where: {
                            $0.resultId == result.id && $0.mediaType == result.mediaType.rawValue
                        })
                    } else {
                        collection.results.append(CollectionItem(
                            resultId: Int(result.id),
                            name: result.title ?? result.name ?? "",
                            mediaType: result.mediaType.rawValue,
                            posterPath: result.posterPath
                        ))
                    }
                } label: {
                    Label(
                        collection.name,
                        systemImage: inCollection ? "checkmark" : "rectangle.stack"
                    )
                }
            }
            Button {
                showCreateCollection = true
                collectionName = ""
                collectionResultToAdd = result

            } label: {
                Label(
                    "New Collection",
                    systemImage: "plus"
                )
            }
        } label: {
            buttonLabel("Collection", systemName: "rectangle.stack.badge.plus")
        }
    }

    // MARK: - Logs View
    private var logsView: some View {
        Button {
            onShowLogs()
        } label: {
            buttonLabel("Logs", systemName: "list.bullet.rectangle")
        }
        .accessibilityLabel("View Logs")
    }

    // MARK: - Copy URL View
    private var copyUrlView: some View {
        Button {
#if os(iOS)
            UIPasteboard.general.url = tvUrl
#elseif os(macOS)
            if let tvUrl {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(tvUrl.absoluteString, forType: .string)
            }
#endif
        } label: {
            buttonLabel("Copy URL", systemName: "doc.on.doc")
        }
        .disabled(tvUrl == nil)
    }

    // MARK: - Next Episode View
    private var nextEpisodeView: some View {
        Button {
            onNextEpisode()
        } label: {
            buttonLabel("Next Episode", systemName: "forward.end")
        }
        .accessibilityLabel("Next Episode Button")
    }

    // MARK: - View Helpers

    private func buttonLabel(_ label: String, systemName: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: systemName)
                .contentTransition(.symbolEffect(.replace))
                .font(.system(size: 22, weight: .light))
                .frame(height: 26)

            Text(label)
                .font(.system(size: 11, weight: .medium))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        /// Split the visible width (minus content margins) across the 5 actions,
        /// clamped so slots never get cramped on the Duo or huge on iPad/macOS.
        .containerRelativeFrame(.horizontal) { length, _ in
            min(max(length / 5, 64), 84)
        }
        .foregroundStyle(.yellow)
        .contentShape(.rect)
    }

    // MARK: - Helper Functions

    func toggleFavorite(isFavorite: Bool) {
        if isFavorite {
            if let favorite = favorites.first(where: { $0.id == result.id }) {
                modelContext.delete(favorite)
                try? modelContext.save()
            }
        } else {
            let favorite = Favorite(
                id: Int(result.id),
                name: result.name ?? result.title ?? "",
                mediaType: result.mediaType.rawValue,
                posterPath: result.posterPath
            )
            modelContext.insert(favorite)
            try? modelContext.save()
        }
    }

    func isInCollection(
        _ result: KTSearchResult,
        collection: Collection
    ) -> Bool {
        collection.results.contains {
            $0.resultId == result.id &&
            $0.mediaType == result.mediaType.rawValue
        }
    }

    func isFavorite(_ result: KTSearchResult) -> Bool {
        for favorite in favorites {
            if result.id == favorite.id && favorite.mediaType == result.mediaType.rawValue {
                return true
            }
        }
        return false
    }
}

#endif
