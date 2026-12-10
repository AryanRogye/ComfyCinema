//
//  SearchFilterView.swift
//  MoviesAPICore
//
//  Created by Aryan Rogye on 12/5/26.
//

#if os(iOS) || os(macOS)

import SwiftUI

struct SearchFilterView: View {

    let years: [Int]
    @Binding var yearSelected: Int?
    @Binding var mediaType: KTMediaType?

    var body: some View {
        Menu {
            Picker("Media Type", selection: $mediaType) {
                Text("All Media").tag(KTMediaType?.none)
                ForEach(KTMediaType.entries, id: \.self) { mediaType in
                    Text(mediaType.rawValue.capitalized).tag(KTMediaType?.some(mediaType))
                }
            }
            .pickerStyle(.menu)

            Picker("Date", selection: $yearSelected) {
                Text("All Years").tag(Int?.none)
                ForEach(years, id: \.self) { year in
                    Text(String(year)).tag(Int?.some(year))
                }
            }
            .pickerStyle(.menu)
        } label: {
            Image(systemName: "line.3.horizontal.decrease")
                .resizable()
                .scaledToFit()
                .frame(width: 20, height: 30)
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
    }
}

#endif
