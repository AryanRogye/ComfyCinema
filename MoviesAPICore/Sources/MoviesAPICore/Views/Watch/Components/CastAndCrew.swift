//
//  CastAndCrew.swift
//  MoviesAPICore
//
//  Created by Aryan Rogye on 11/6/26.
//

#if os(macOS) || os(iOS)

import SwiftUI

struct CastAndCrew: View {

    @Environment(PlaybackSession.self) var playbackSession

    let credits: KTCredits?
    let mediaType: KTMediaType

    @State private var selectedPerson: KTSearchResult?

    private let imageHeight: CGFloat = 180
    private let imageWidth: CGFloat = 120
    private let imageContentSpacing: CGFloat = 8
    private let nameHeight: CGFloat = 36
    private let paddingAround: CGFloat = 12

    private var totalHeight: CGFloat {
        imageHeight
        + imageContentSpacing
        + paddingAround * 2
    }

    var body: some View {
        if let credits {
            if credits.cast.isEmpty {
                NoCastFoundView(height: totalHeight, mediaType: mediaType)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack {
                        ForEach(credits.cast, id: \.self) { star in
                            VStack(spacing: imageContentSpacing) {
                                ZStack {
                                    if let path = star.profilePath,
                                       let url = URL(string: "https://image.tmdb.org/t/p/w185\(path)") {
                                        AsyncImage(url: url) { image in
                                            image
                                                .resizable()
                                                .scaledToFill()
                                        } placeholder: {
                                            ProgressView()
                                        }
                                    } else {
                                        Rectangle()
                                            .fill(.gray.opacity(0.4))
                                            .overlay {
                                                Image(systemName: "person.fill")
                                                    .font(.system(size: 64))
                                                    .foregroundStyle(.secondary)
                                            }
                                    }


                                    VStack {
                                        Spacer()
                                        Text(star.name)
                                            .font(.system(size: 13, weight: .medium))
                                            .foregroundStyle(.primary)
                                            .multilineTextAlignment(.center)
                                            .lineLimit(2)
                                            .fixedSize(horizontal: false, vertical: true)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                            .frame(height: nameHeight, alignment: .bottom)
                                            .padding(.leading, 4)
                                            .background {
                                                Rectangle()
                                                    .fill(
                                                        LinearGradient(
                                                            colors: [
                                                                .clear,
                                                                .black
                                                            ],
                                                            startPoint: .top,
                                                            endPoint: .bottom
                                                        )
                                                    )
                                            }
                                    }
                                }
                                .frame(width: imageWidth, height: imageHeight)
                                .clipped()
                                .clipShape(.rect(cornerRadius: 12))
                            }
                            .frame(width: imageWidth)
                            .padding(.vertical, paddingAround)
                            .contentShape(.rect)
                            .onTapGesture {
                                playbackSession.stop()
                                selectedPerson = KTSearchResult(
                                    id: star.id,
                                    mediaType: .person,
                                    title: nil,
                                    name: star.name,
                                    posterPath: nil,
                                    profile_path: star.profilePath,
                                    overview: nil,
                                    releaseDate: nil,
                                    firstAirDate: nil,
                                    logoPath: nil,
                                    heroPosterPath: nil
                                )
                            }
                        }
                    }
                    .padding(.horizontal, 8)
                }
                .frame(maxHeight: totalHeight)
                .navigationDestination(item: $selectedPerson) { person in
                    WatchDetailView(result: person)
                }
            }
        } else {
            NoCastFoundView(height: totalHeight, mediaType: mediaType)
        }
    }
}

private struct NoCastFoundView: View {

    let height: CGFloat
    let mediaType: KTMediaType

    var body: some View {
        VStack {
            Text("No Cast Found")
                .font(.title2.weight(.semibold))
                .lineLimit(2)
                .foregroundStyle(.secondary)
            if mediaType == .tv {
                Text("Make Sure A Episode Is Selected")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .background {
            RoundedRectangle(cornerRadius: 12)
                .fill(.white.opacity(0.06))
        }
    }
}


#endif
