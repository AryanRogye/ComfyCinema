//
//  MediaSectionView.swift
//  MoviesAPICore
//
//  Created by Aryan Rogye on 12/29/26.
//

#if os(macOS) || os(iOS)

import SwiftUI

struct MediaSectionView<Media: MediaListItem>: View {

    let label: String
    let contents: [Media]
    let showMediaType: Bool
    @Binding var error: String?
    @Binding var showError: Bool

    var body: some View {
        VStack(alignment: .leading) {
            HStack(alignment: .center) {
                Text(label)
                    .font(.title2.bold())
                    .padding(.horizontal)
                    .foregroundStyle(.yellow)

                NavigationLink {
                    MoviesAndTVShowDetailListView(
                        contents: contents,
                        error: $error,
                        showError: $showError
                    )
                } label: {
                    Image(systemName: "chevron.right")
                        .foregroundStyle(.yellow.opacity(0.7))
                }
                .buttonStyle(.plain)
            }

            MoviesAndTVShowListView(
                contents: contents,
                showMediaType: showMediaType,
                error: $error,
                showError: $showError
            )
        }
    }
}

#endif
