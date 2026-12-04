//
//  IFrameLogsView.swift
//  MoviesAPICore
//
//  Created by Aryan Rogye on 9/23/26.
//

#if os(macOS) || os(iOS)

import SwiftUI

struct IFrameLogsView: View {
    let store: PlaybackLogStore

    private var logs: [String] { store.iframe }
    private var videoLogs: [String] { store.video }
    private var navigationLogs: [String] { store.navigation }

    @State private var filter: LogFilter = .all
    @State private var iframeEntries: [PlaybackLogEntry] = []
    @State private var videoEntries: [PlaybackLogEntry] = []
    @State private var navigationEntries: [PlaybackLogEntry] = []

    @Environment(\.dismiss) var dismiss

    private var displayedLogsAreEmpty: Bool {
        switch filter {
        case .all: logs.isEmpty && videoLogs.isEmpty && navigationLogs.isEmpty
        case .iframe: logs.isEmpty
        case .video: videoLogs.isEmpty
        case .navigation: navigationLogs.isEmpty
        }
    }

    var body: some View {
        List {
            Picker("Log type", selection: $filter) {
                ForEach(LogFilter.allCases) { option in
                    Text(option.title).tag(option)
                }
            }
            .pickerStyle(.segmented)

            if displayedLogsAreEmpty {
                Text("No Logs Yet")
            } else {
                if (filter == .all || filter == .iframe) && !logs.isEmpty {
                    Section("IFrame Logs") {
                        ForEach(iframeEntries.reversed()) { entry in
                            logRow(entry: entry, title: "IFrame Log")
                        }
                    }
                }
                if (filter == .all || filter == .video) && !videoLogs.isEmpty {
                    Section("Video Frame Logs") {
                        ForEach(videoEntries.reversed()) { entry in
                            logRow(entry: entry, title: "Video Frame Log")
                        }
                    }
                }
                if (filter == .all || filter == .navigation) && !navigationLogs.isEmpty {
                    Section("Navigation Logs") {
                        ForEach(navigationEntries.reversed()) { entry in
                            logRow(entry: entry, title: "Navigation Log")
                        }
                    }
                }
            }
        }
        .onChange(of: logs, initial: true) { _, values in
            iframeEntries = PlaybackLogEntry.updated(iframeEntries, with: values)
        }
        .onChange(of: videoLogs, initial: true) { _, values in
            videoEntries = PlaybackLogEntry.updated(videoEntries, with: values)
        }
        .onChange(of: navigationLogs, initial: true) { _, values in
            navigationEntries = PlaybackLogEntry.updated(navigationEntries, with: values)
        }
        .navigationTitle("Playback Logs")
        .toolbar {
            ToolbarItem(placement: .navigation) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "chevron.backward")
                }
            }

            #if os(macOS)
                ToolbarSpacer(.flexible)
            #endif

            ToolbarItem(placement: .primaryAction) {
                ShareLink(item: (["IFrame Logs"] + logs + ["Video and JavaScript Logs"] + videoLogs + ["Navigation Logs"] + navigationLogs).joined(separator: "\n\n")) {
                    Label("Export logs", systemImage: "square.and.arrow.up")
                }
                .disabled(logs.isEmpty && videoLogs.isEmpty && navigationLogs.isEmpty)
            }

            ToolbarItem(placement: .primaryAction) {
                Button(role: .destructive) {
                    if filter == .all || filter == .iframe { store.iframe.removeAll() }
                    if filter == .all || filter == .video { store.video.removeAll() }
                    if filter == .all || filter == .navigation { store.navigation.removeAll() }
                } label: {
                    Image(systemName: "trash")
                }
                .disabled(displayedLogsAreEmpty)
                .help("Clear displayed logs")
            }
        }
    }

    private func logRow(entry: PlaybackLogEntry, title: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            IFrameLogRow(number: entry.number, log: entry.text)

            NavigationLink {
                LogDetailView(title: "\(title) #\(entry.number)", log: entry.text)
            } label: {
                Label("View Details", systemImage: "arrow.right.circle")
            }
            .buttonStyle(.bordered)
        }
    }
}

/// Preserve row identity when the bounded buffers append or trim old logs.
private struct PlaybackLogEntry: Identifiable {
    let id = UUID()
    let number: Int
    let text: String

    static func updated(_ previous: [Self], with values: [String]) -> [Self] {
        let overlap = stride(from: min(previous.count, values.count), through: 0, by: -1)
            .first { count in
                previous.suffix(count).map(\.text).elementsEqual(values.prefix(count))
            } ?? 0
        let retained = Array(previous.suffix(overlap))
        let nextNumber = (previous.last?.number ?? 0) + 1
        return retained + values.dropFirst(overlap).enumerated().map { offset, text in
            Self(number: nextNumber + offset, text: text)
        }
    }
}

private enum LogFilter: String, CaseIterable, Identifiable {
    case all, iframe, video, navigation

    var id: Self { self }

    var title: String {
        switch self {
        case .all: "All"
        case .iframe: "IFrame"
        case .video: "Video"
        case .navigation: "Navigation"
        }
    }
}

private struct IFrameLogRow: View {
    let number: Int
    let log: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("#\(number)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                Spacer()
            }

            Text(LogFormatting.formattedJSON(log))
                .font(.callout.monospaced())
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)

            if let decoded = LogFormatting.decodedData(in: log)
            {
                DisclosureGroup("Decoded data") {
                    Text(decoded)
                        .font(.callout.monospaced())
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 6)
                }
            }
        }
        .padding(.vertical, 6)
    }

}

private enum LogFormatting {
    static func formattedJSON(_ string: String) -> String {
        guard let data = string.data(using: .utf8),
            let json = try? JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed)
        else {
            return string
        }
        return prettyPrinted(json) ?? string
    }

    static func decodedData(in log: String) -> String? {
        guard let outerData = log.data(using: .utf8),
              let fields = (try? JSONSerialization.jsonObject(with: outerData)) as? [String: Any],
              let string = fields["data"] as? String else { return nil }
        guard let data = string.data(using: .utf8),
            let json = try? JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed)
        else {
            return nil
        }
        return prettyPrinted(json)
    }

    private static func prettyPrinted(_ value: Any) -> String? {
        if let data = try? JSONSerialization.data(
            withJSONObject: value,
            options: [.prettyPrinted, .sortedKeys, .fragmentsAllowed, .withoutEscapingSlashes]
        ), let text = String(data: data, encoding: .utf8) {
            return text
        }
        return nil
    }
}

private struct LogDetailView: View {
    let title: String
    let log: String

    @State private var query = ""
    @State private var selectedMatch = 0

    private var content: String {
        let outer = LogFormatting.formattedJSON(log)
        guard let decoded = LogFormatting.decodedData(in: log) else { return outer }
        return outer + "\n\nDecoded data:\n" + decoded
    }

    private var lines: [String] {
        content.components(separatedBy: "\n")
    }

    private var matchingLines: [Int] {
        guard !query.isEmpty else { return [] }
        return lines.indices.filter { lines[$0].localizedStandardContains(query) }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                TextField("Find in log", text: $query)
                    .textFieldStyle(.roundedBorder)
                    .onChange(of: query) { _, _ in selectedMatch = 0 }

                if !query.isEmpty {
                    Text(matchingLines.isEmpty ? "No matches" : "\(min(selectedMatch + 1, matchingLines.count)) of \(matchingLines.count) lines")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                    Button { moveMatch(by: -1) } label: {
                        Image(systemName: "chevron.up")
                    }
                    .disabled(matchingLines.isEmpty)
                    Button { moveMatch(by: 1) } label: {
                        Image(systemName: "chevron.down")
                    }
                    .disabled(matchingLines.isEmpty)
                }
            }
            .padding()

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(lines.indices, id: \.self) { index in
                            highlighted(lines[index])
                                .font(.callout.monospaced())
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, minHeight: 20, alignment: .leading)
                                .padding(.horizontal)
                                .background(currentLine == index ? Color.accentColor.opacity(0.12) : Color.clear)
                                .id(index)
                        }
                    }
                    .padding(.vertical)
                }
                .onChange(of: query) { _, _ in scrollToMatch(proxy) }
                .onChange(of: selectedMatch) { _, _ in scrollToMatch(proxy) }
            }
        }
        .navigationTitle(title)
    }

    private var currentLine: Int? {
        guard matchingLines.indices.contains(selectedMatch) else { return nil }
        return matchingLines[selectedMatch]
    }

    private func moveMatch(by offset: Int) {
        guard !matchingLines.isEmpty else { return }
        selectedMatch = (selectedMatch + offset + matchingLines.count) % matchingLines.count
    }

    private func scrollToMatch(_ proxy: ScrollViewProxy) {
        guard let currentLine else { return }
        withAnimation { proxy.scrollTo(currentLine, anchor: .center) }
    }

    private func highlighted(_ line: String) -> Text {
        guard !query.isEmpty else { return Text(verbatim: line) }
        var result = Text("")
        var start = line.startIndex
        while start < line.endIndex,
              let range = line.range(of: query, options: [.caseInsensitive, .diacriticInsensitive], range: start..<line.endIndex) {
            let prefix = Text(verbatim: String(line[start..<range.lowerBound]))
            let match = Text(verbatim: String(line[range]))
                .foregroundColor(.orange)
                .bold()
            result = Text("\(result)\(prefix)\(match)")
            start = range.upperBound
        }
        return Text("\(result)\(Text(verbatim: String(line[start...])))")
    }
}

#endif
