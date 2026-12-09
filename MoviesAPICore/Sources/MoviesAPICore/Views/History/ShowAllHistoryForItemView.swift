//
//  ShowAllHistoryForItemView.swift
//  MoviesAPICore
//
//  Created by Aryan Rogye on 11/18/26.
//

import SwiftUI
import MoviesAPIData
import SwiftData

struct ShowAllHistoryForItemView: View {

    @Environment(\.dismiss) private var dismiss
    @Query(sort: \History.watchedAt, order: .reverse)
    var history: [History]

    let item: History
    let onOpen: (History) -> Void

    private var matchingHistory: [History] {
        history.filter {
            $0.resultId == item.resultId &&
            $0.mediaType == item.mediaType
        }
    }

    private var hours: Double {
        matchingHistory.compactMap(\.lastStoppedAt).reduce(0, +) / 3600
    }

    private var lastWatched: Date? {
        matchingHistory.first?.watchedAt
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 10) {

                    /// show summary here
                    VStack(alignment: .leading, spacing: 16) {
                        HStack(spacing: 12) {
                            summaryTimeStat(
                                title: "Watch Time",
                                value: hours,
                                icon: "timer"
                            )

                            summaryStat(
                                title: "Last Watched",
                                value: lastWatched?.formatted(
                                    .dateTime.month(.abbreviated).day()
                                ) ?? "Never",
                                icon: "calendar"
                            )
                        }

                        HStack {
                            Text("Watch Activity")
                                .font(.headline)

                            Spacer()

                            Text("Most Recent First")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    ForEach(matchingHistory, id: \.id) { entry in
                        Button {
                            dismiss()
                            onOpen(entry)
                        } label: {
                            HistoryRow(
                                history: entry,
                                isResolving: false
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
            }
            .contentMargins(.top, 12, for: .scrollContent)
            .navigationTitle(item.name)
#if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
#endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }

    private func summaryTimeStat(
        title: String,
        value: Double,
        icon: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: icon)
                .font(.caption)
                .foregroundStyle(.secondary)

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(value, format: .number.precision(.fractionLength(0...1)))
                    .font(.largeTitle.weight(.semibold))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Text("Hours")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 50)
        .padding(16)
        .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 16))
    }

    private func summaryStat(
        title: String,
        value: String,
        icon: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: icon)
                .font(.caption)
                .foregroundStyle(.secondary)

            Text(value)
                .font(.title2.bold())
                .contentTransition(.numericText())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 50)
        .padding(16)
        .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 16))
    }
}
