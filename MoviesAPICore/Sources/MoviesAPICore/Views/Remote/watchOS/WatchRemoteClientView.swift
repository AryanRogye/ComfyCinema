//
//  WatchRemoteClientView.swift
//  MoviesAPICore
//
//  Created by Aryan Rogye on 12/5/26.
//

#if os(watchOS)

import SwiftUI

struct WatchRemoteClientView: View {

    @Bindable private var remoteClient = RemoteClient.shared

    var fallbackServerName = ""

    /// Parameters
    var result: KTSearchResult? = nil
    var season: Int? = nil
    var episode: Int? = nil

    @State private var isSending = false
    @State private var sent = false
    @State private var error: String?

    @State private var seconds: String = ""
    @FocusState private var isSeekFocused: Bool

    /// Display Server Related
    @State private var currentServer: KTDisplayServer?

    private let secondaryTextColor = Color.white.opacity(0.6)
    private let controlFill = Color.white.opacity(0.07)

    var body: some View {
        VStack(spacing: 4) {
            errorText
            WatchRemoteClientDeviceHeader(
                name: remoteClient.connectedServer?.name ?? fallbackServerName,
                secondaryTextColor: secondaryTextColor
            )
            playbackControls
            nextEpisodeView
            lastEpisodeView
            seekRow
            displayServerRow
                .padding(.horizontal)
                .padding(.bottom, 32)
        }
        .task(id: remoteClient.connectedServer?.url) {
            await refreshDisplayServer()
        }
    }

    @ViewBuilder
    private var errorText: some View {
        if let error = remoteClient.error?.localizedDescription ?? self.error {
            Text(error)
                .font(.caption)
                .foregroundStyle(.red)
        }
    }

    private var playbackControls: some View {
        VStack(spacing: 4) {
            HStack(spacing: 4) {
                skipButton("gobackward.10", label: "Back 10 seconds") {
                    run { try await remoteClient.backwardTenSeconds() }
                }

                Button {
                    run { try await remoteClient.sendPlay() }
                } label: {
                    Image(systemName: "play.fill")
                        .font(.system(size: 26, weight: .semibold))
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .background(Color.yellow, in: .rect(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(RemotePressStyle())
                .accessibilityLabel("Play")

                skipButton("goforward.10", label: "Forward 10 seconds") {
                    run { try await remoteClient.forwardTenSeconds() }
                }
            }

            HStack(spacing: 4) {
                secondaryButton("pause.fill", title: "Pause") {
                    run { try await remoteClient.sendPause() }
                }
                secondaryButton("arrow.up.left.and.arrow.down.right", title: "Fullscreen") {
                    run { try await remoteClient.sendFullscreen() }
                }
                secondaryButton("arrow.down.right.and.arrow.up.left", title: "Exit") {
                    run { try await remoteClient.sendExitFullscreen() }
                }
            }
        }
        .remoteSurface(padding: 4)
    }

    @ViewBuilder
    private var seekRow: some View {
        let isValid = Self.parseTime(seconds) != nil

        VStack(alignment: .leading, spacing: 8) {
            Label("Seek to", systemImage: "clock")
                .font(.footnote.weight(.medium))
                .foregroundStyle(secondaryTextColor)

            HStack(spacing: 6) {
                TextFieldLink(prompt: Text("Enter seek time")) {
                    Text(seconds.isEmpty ? "0:00" : seconds)
                        .font(.system(.title3, design: .rounded)
                            .monospacedDigit()
                            .weight(.medium))
                        .foregroundStyle(
                            .white.opacity(seconds.isEmpty ? 0.3 : 1)
                        )
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(
                            controlFill,
                            in: .rect(cornerRadius: 12)
                        )
                } onSubmit: { value in
                    seconds = value
                }
                .buttonStyle(.plain)

                Button(action: seek) {
                    Image(systemName: "arrow.right")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.black)
                        .frame(width: 44, height: 44)
                        .background(
                            Color.yellow,
                            in: .rect(cornerRadius: 12)
                        )
                }
                .buttonStyle(RemotePressStyle())
                .disabled(!isValid)
                .opacity(isValid ? 1 : 0.35)
                .accessibilityLabel("Seek to entered time")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var displayServerRow: some View {
        Picker("Display Server", selection: Binding<KTDisplayServer?>(
            get: { currentServer },
            set: { setDisplayServer($0) }
        )) {
            ForEach(KTDisplayServer.entries, id: \.self) { server in
                if currentServer == server {
                    Label(server.rawValue, systemImage: "checkmark")
                        .tag(server)
                } else {
                    Text(server.rawValue)
                        .tag(server)
                }
            }
        }
        .pickerStyle(.navigationLink)
    }

    private var nextEpisodeView: some View {
        SwipeAction(
            label: "Next Episode",
            timeToHold: 2,
            onFinish: {
                run { try await remoteClient.sendPlayNextEpisode() }
            }
        )
    }

    private var lastEpisodeView: some View {
        SwipeAction(
            label: "Last Episode",
            timeToHold: 2,
            onFinish: {
                run { try await remoteClient.sendPlayLastEpisode() }
            }
        )
    }

    private func skipButton(
        _ symbol: String,
        label: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(controlFill, in: .rect(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(RemotePressStyle())
        .accessibilityLabel(label)
    }

    private func secondaryButton(
        _ symbol: String,
        title: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.system(size: 18, weight: .semibold))
                Text(title)
                    .font(.caption.weight(.medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .padding(.horizontal, 4)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .background(controlFill, in: .rect(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(RemotePressStyle())
    }

    /// Accepts plain seconds ("90", "75.5") or clock style ("1:30", "1:02:03").
    static func parseTime(_ text: String) -> Double? {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        let parts = trimmed.split(separator: ":", omittingEmptySubsequences: false)
        guard parts.count <= 3 else { return nil }
        var total = 0.0
        for part in parts {
            guard let value = Double(part), value.isFinite, value >= 0 else { return nil }
            total = total * 60 + value
        }
        return total
    }

    private func seek() {
        // Invalid input does nothing.
        guard let time = Self.parseTime(seconds) else { return }
        isSeekFocused = false
        run { try await remoteClient.seek(to: time) }
    }

    /// Light haptic, then send.
    private func run(_ action: @escaping @MainActor () async throws -> Void) {
        WKInterfaceDevice.current().play(.click)
        sendAction(action)
    }

    private func refreshDisplayServer() async {
        guard remoteClient.connectedServer != nil else {
            currentServer = nil
            return
        }
        do {
            let server = try await remoteClient.getServer()
            if !Task.isCancelled { currentServer = server }
        } catch {
            if !Task.isCancelled { self.error = error.localizedDescription }
        }
    }

    private func setDisplayServer(_ server: KTDisplayServer?) {
        guard let server else { return }
        run {
            try await remoteClient.setServer(entry: server)
            currentServer = server
        }
    }

    private func sendAction(_ action: @escaping @MainActor () async throws -> Void) {
        isSending = true
        error = nil
        sent = false
        Task {
            defer { isSending = false }
            do {
                try await action()
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}

// MARK: - Header
private struct WatchRemoteClientDeviceHeader: View {

    let name: String
    let secondaryTextColor: Color

    var body: some View {
        HStack(spacing: 14) {
            Image("MacBookPro", bundle: .module)
                .resizable()
                .scaledToFit()
                .frame(width: 38, height: 24)

            VStack(alignment: .leading, spacing: 4) {
                Text(name)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .lineLimit(1)

                HStack(spacing: 6) {
                    Circle()
                        .fill(.green)
                        .frame(width: 7, height: 7)
                    Text("Connected")
                        .font(.subheadline)
                        .foregroundStyle(secondaryTextColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                }
            }

            Spacer(minLength: 0)
        }
        .remoteSurface(padding: 4)
    }
}


private extension View {
    /// Flat, solid card used by every section.
    func remoteSurface(padding: CGFloat = 16) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity)
            .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 20, style: .continuous))
    }
}

private struct RemotePressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.7 : 1)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

#if DEBUG
@MainActor
public func watchRemoteClientPreview() -> some View {
    WatchRemoteClientView(fallbackServerName: "Living Room TV")
}
#endif

#endif

