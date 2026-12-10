//
//  RecentSearchQueries.swift
//  MoviesAPICore
//
//  Created by Aryan Rogye on 12/9/26.
//

import SwiftUI
import MoviesAPIData
import SwiftData

struct RecentSearchQueries: View {

    @Environment(\.modelContext) private var modelContext
    let queries: [MoviesAPIData.SearchQuery]
    let onSubmit: (String) -> Void

    var body: some View {
        ForEach(Array(queries.enumerated()), id: \.element.id) { index, query in
            HStack {
                Button {
                    onSubmit(query.query)
                } label: {
                    HStack {
                        Text(query.query)
                            .foregroundStyle(.primary)
                            .font(.body.weight(.semibold))
                            .lineLimit(1)
                            .truncationMode(.tail)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        Spacer()

                        if let date = query.date {
                            dateView(date)
                        }
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .contextMenu {
                    Button("Delete", role: .destructive) {
                        modelContext.delete(query)
                        try? modelContext.save()
                    }
                }
            }
            .frame(minHeight: 44)
            .padding(.horizontal)

            if index < queries.count - 1 {
                Divider()
                    .padding(.leading)
            }
        }
    }

    private func dateView(_ date: Date) -> some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in

            let seconds = max(0, Int(context.date.timeIntervalSince(date)))
            let minutes = seconds / 60
            let hours = minutes / 60

            let calendar = Calendar.current

            let days = calendar.dateComponents(
                [.day],
                from: calendar.startOfDay(for: date),
                to: calendar.startOfDay(for: context.date)
            ).day ?? 0

            Group {
                if days >= 1 {
                    Text("\(days)d ago")
                } else if hours >= 1 {
                    Text("\(hours)h ago")
                } else if minutes >= 1 {
                    Text("\(minutes)m ago")
                } else {
                    Text("\(seconds)s ago")
                }
            }
            .contentTransition(.numericText())
            .animation(.snappy, value: seconds)
        }

    }
}
