//
//  EpisodesOptionView.swift
//  MoviesAPICore
//
//  Created by Aryan Rogye on 11/27/26.
//

#if os(macOS) || os(iOS)

import SwiftUI

struct EpisodesOptionView: View {

    @Bindable var defaultsManager: DefaultsManager
    let seasonInfo: KTSeasonInfo?
    let tvShow: KTTVShow?
    @Binding var selectedEpisode: KTEpisode?
    @Binding var selectedSeasonNumber: Int?
    let isLoadingSeason: Bool

    var body: some View {
        switch defaultsManager.seasonPicker {
        case .picker:
            SeasonsViewPicker(
                tvShow: tvShow,
                isLoadingSeason: isLoadingSeason,
                selectedSeasonNumber: $selectedSeasonNumber
            )
        case .showAll:
            SeasonsView(
                tvShow: tvShow,
                isLoadingSeason: isLoadingSeason,
                selectedSeasonNumber: $selectedSeasonNumber
            )
        }

        EpisodesView(
            seasonInfo: seasonInfo,
            selectedEpisode: $selectedEpisode
        )
        .padding(.bottom, 24)
    }
}

#endif
