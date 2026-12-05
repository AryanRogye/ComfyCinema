//
//  WatchLabeledContent.swift
//  MoviesAPICore
//
//  Created by Aryan Rogye on 12/5/26.
//

#if os(watchOS)

import SwiftUI

struct WatchLabeledContent: View {

    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .lineLimit(1)
                .truncationMode(.middle)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#endif
