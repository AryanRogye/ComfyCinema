//
//  EpisodesOptionView.swift
//  MoviesAPICore
//
//  Created by Aryan Rogye on 11/27/26.
//

#if os(macOS) || os(iOS)

import SwiftUI
import MoviesAPIData

struct EpisodesOptionView: View {

    @Bindable var defaultsManager: DefaultsManager
    let seasonInfo: KTSeasonInfo?
    let tvShow: KTTVShow?
    let history: [History]
    let result: KTSearchResult
    @Binding var selectedEpisode: KTEpisode?
    @Binding var selectedSeasonNumber: Int?
    let isLoadingSeason: Bool
    let rewatchShow: () -> Void

    @State private var confirmRewatch: Bool = false

    private var shouldShowRewatchButton: Bool {
        history.contains(where: { $0.mediaType == .episode && $0.resultId == Int(result.id) })
    }

    var body: some View {
        switch defaultsManager.seasonPicker {
        case .picker:
            HStack {
                SeasonsViewPicker(
                    tvShow: tvShow,
                    isLoadingSeason: isLoadingSeason,
                    selectedSeasonNumber: $selectedSeasonNumber
                )

                if shouldShowRewatchButton {
                    rewatchShowButton
                }

                Spacer()
            }
        case .showAll:
            SeasonsView(
                tvShow: tvShow,
                isLoadingSeason: isLoadingSeason,
                selectedSeasonNumber: $selectedSeasonNumber
            )
            rewatchShowButton
        }

        EpisodesView(
            seasonInfo: seasonInfo,
            selectedEpisode: $selectedEpisode
        )
        .padding(.bottom, 24)
    }

    private var rewatchShowButton: some View {
        Button("Rewatch Show", systemImage: "arrow.counterclockwise") {
            confirmRewatch = true
        }
        .buttonStyle(.bordered)
        .disabled(isLoadingSeason)
        .confirmationDialog("Start again from Season 1, Episode 1?", isPresented: $confirmRewatch, titleVisibility: .visible) {
            Button("Rewatch Show", action: rewatchShow)
        } message: {
            Text("Your previous watch history and progress will be kept.")
        }
    }
}

#endif
