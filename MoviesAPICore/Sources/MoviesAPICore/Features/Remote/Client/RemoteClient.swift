//
//  RemoteClient.swift
//  MoviesAPICore
//
//  Created by Aryan Rogye on 11/16/26.
//

#if os(iOS) || os(watchOS)

import Foundation
import WatchConnectivity

struct ConnectedServer {
    let name: String
    let hostname: String
    let port: Int
    let url: URL

    public func matches(with stored: StoredServer) -> Bool {
        return name == stored.name &&
        hostname == stored.hostname &&
        port == stored.port
    }
}

struct StoredServer: Codable {
    let name: String
    let ip: String
    let hostname: String
    let port: Int
}

enum RemoteClientError: LocalizedError {
    case cantMakeHealthRequest
    case cantMakePlayRequest
    case wrongPlayRequestArgument
    case playRequestFailed(Int, String)
    case cantMakePlayerAction
    case playerActionFailed(Int)

    var errorDescription: String? {
        switch self {
        case .cantMakeHealthRequest:
            "Cant Make Health Request"
        case .cantMakePlayRequest:
            "Cant Make Play Request"
        case .wrongPlayRequestArgument:
            "Wrong Play Request Argument"
        case .playRequestFailed(let status, let location):
            "Play request failed in (\(location)): (HTTP \(status))."
        case .cantMakePlayerAction:
            "Connect to a remote device first."
        case .playerActionFailed(let status):
            "Player action failed (HTTP \(status))."
        }
    }
}

@Observable
@MainActor
final class RemoteClient {

    #if os(watchOS)
    public static let shared = RemoteClient()
    #endif

    #if os(iOS)

    /// You can only resolve a server on iOS
    let remoteServerResolver = RemoteServerResolver()

    /// You can only discover devices on iOS
    var discoveredDevices: [ResolvedServer] {
        return remoteServerResolver.discoveredDevices
    }

    #endif

    /// Error
    private(set) var error: Error?

    private(set) var connectedServer: ConnectedServer?
    private(set) var alwaysConnect: StoredServer?

    /// Key For Always Connected Server
    static let alwaysConnectKey = "alwaysConnectResolvedServer"

    #if os(iOS)
    init() {
        loadAlwaysConnectServer()
        observeDevices()
    }
    #elseif os(watchOS)
    private init() {
        loadAlwaysConnectServer()
        if let alwaysConnect {
            try? self.connect(
                name: alwaysConnect.name,
                hostname: alwaysConnect.ip,
                port: alwaysConnect.port
            )
        }
    }
    #endif

    public func connect(
        name: String,
        hostname: String,
        port: Int
    ) throws {
        guard let url = URL(string: "http://\(hostname):\(port)/") else {
            throw URLError(.badURL)
        }

        connectedServer = ConnectedServer(
            name: name,
            hostname: hostname,
            port: port,
            url: url
        )
        sendHealthRequest()
        sendJustJoined()
    }

    #if os(iOS)
    public func saveAlwaysConnectServer(to server: ResolvedServer) {
        guard let hostname = server.hostname else { return }
        guard let port = server.port else { return }
        guard let ip = server.service.ipAddresses.first else { return }
        let storedServer = StoredServer(
            name: server.service.name,
            ip: ip,
            hostname: hostname,
            port: port
        )

        guard let data = try? JSONEncoder().encode(storedServer) else {
            return
        }

        UserDefaults.standard.set(data, forKey: Self.alwaysConnectKey)
        loadAlwaysConnectServer()
    }

    private func syncAlwaysConnectToWatch(_ data: Data) {
        if WCSession.default.activationState == .activated {
            do {
                try WCSession.default.updateApplicationContext([
                    Self.alwaysConnectKey: data
                ])
            } catch {
                print("Failed to sync server:", error)
            }
        }
    }
    #endif

    private func loadAlwaysConnectServer() {
        guard let data = UserDefaults.standard.data(
            forKey: Self.alwaysConnectKey
        ) else {
            return
        }

        alwaysConnect = try? JSONDecoder().decode(StoredServer.self, from: data)
        #if os(iOS)
        syncAlwaysConnectToWatch(data)
        #endif
    }
}

#if os(iOS)
// MARK: - Observation
extension RemoteClient {
    public func observeDevices() {
        withObservationTracking {
            _ = remoteServerResolver.discoveredDevices
        } onChange: { [weak self] in
            guard let self else { return }
            DispatchQueue.main.async {

                /// If always connected is set
                if let alwaysConnect = self.alwaysConnect {

                    /// Make sure that the current connected server isnt already the alwaysConnect, cuz we're already connected!
                    let currentConnectedServerIsAlwaysConnected = self.connectedServer?.matches(with: alwaysConnect) ?? false
                    if !currentConnectedServerIsAlwaysConnected {

                        /// See if any devices in the discovered match with the alwaysConnected set
                        for device in self.discoveredDevices {
                            if device.matches(with: alwaysConnect),
                               let port = device.port, let hostname = device.hostname {
                                try? self.connect(
                                    name: device.service.name,
                                    hostname: hostname,
                                    port: port
                                )
                                break
                            }
                        }

                    }
                    self.observeDevices()
                }
            }
        }
    }
}
#endif

extension RemoteClient {

    public func sendJustJoined() {
        Task {
            try? await sendPlayerAction(path: "client/connected")
        }
    }

    public func sendPause() async throws {
        try await sendPlayerAction(path: "remote/pause")
    }

    public func sendPlay() async throws {
        try await sendPlayerAction(path: "remote/player/play")
    }

    public func sendPlayNextEpisode() async throws {
        try await sendPlayerAction(path: "remote/player/nextEpisode")
    }

    public func sendPlayLastEpisode() async throws {
        try await sendPlayerAction(path: "remote/player/lastEpisode")
    }

    public func sendFullscreen() async throws {
        try await sendPlayerAction(path: "remote/player/fullscreen/enter")
    }

    public func sendExitFullscreen() async throws {
        try await sendPlayerAction(path: "remote/player/fullscreen/exit")
    }

    public func forwardTenSeconds() async throws {
        try await sendPlayerAction(path: "remote/player/forwardTenSeconds")
    }

    public func backwardTenSeconds() async throws {
        try await sendPlayerAction(path: "remote/player/backwardTenSeconds")
    }

    public func getVolume() async throws -> Float {
        guard let connectedServer else {
            throw RemoteClientError.cantMakePlayerAction
        }

        var urlRequest = URLRequest(url: connectedServer.url.appending(path: "volume"))
        urlRequest.httpMethod = "GET"

        let (data, response) = try await URLSession.shared.data(for: urlRequest)
        guard let response = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }
        guard (200..<300).contains(response.statusCode) else {
            throw RemoteClientError.playRequestFailed(response.statusCode, "Getting Volume")
        }

        guard let body = String(data: data, encoding: .utf8),
              let volume = Float(body.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            throw URLError(.cannotParseResponse)
        }

        return volume
    }

    public func getServer() async throws -> KTDisplayServer? {
        guard let connectedServer else {
            throw RemoteClientError.cantMakePlayerAction
        }

        var urlRequest = URLRequest(url: connectedServer.url.appending(path: "display"))
        urlRequest.httpMethod = "GET"

        let (data, response) = try await URLSession.shared.data(for: urlRequest)
        guard let response = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }
        guard (200..<300).contains(response.statusCode) else {
            throw RemoteClientError.playRequestFailed(response.statusCode, "Getting Server")
        }

        guard let body = String(data: data, encoding: .utf8) else {
            throw URLError(.cannotParseResponse)
        }
        if body == "No server set" { return nil }

        return KTDisplayServer.from(body)
    }

    public func setServer(entry: KTDisplayServer) async throws {
        guard let connectedServer else {
            throw RemoteClientError.cantMakePlayerAction
        }

        var urlRequest = URLRequest(url: connectedServer.url.appending(path: "display/set"))
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let json = DisplayServerCodec.shared.encode(server: entry)
        urlRequest.httpBody = Data(json.utf8)

        if Task.isCancelled { return }

        let (_, response) = try await URLSession.shared.data(for: urlRequest)
        if Task.isCancelled { return }

        guard let response = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }
        if Task.isCancelled { return }
        guard (200..<300).contains(response.statusCode) else {
            throw RemoteClientError.playRequestFailed(response.statusCode, "Set Server")
        }
    }

    public func setVolume(to value: Float) async throws {
        guard let connectedServer else {
            throw RemoteClientError.cantMakePlayerAction
        }

        var urlRequest = URLRequest(url: connectedServer.url.appending(path: "volume/set"))
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.httpBody = try JSONEncoder().encode(value)

        if Task.isCancelled { return }

        let (_, response) = try await URLSession.shared.data(for: urlRequest)
        if Task.isCancelled { return }

        guard let response = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }
        if Task.isCancelled { return }
        guard (200..<300).contains(response.statusCode) else {
            throw RemoteClientError.playRequestFailed(response.statusCode, "Set Volume")
        }
    }

    public func seek(to time: Double) async throws {
        guard let connectedServer else {
            throw RemoteClientError.cantMakePlayerAction
        }

        var urlRequest = URLRequest(url: connectedServer.url.appending(path: "remote/player/seek"))
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.httpBody = try JSONEncoder().encode(time)

        let (_, response) = try await URLSession.shared.data(for: urlRequest)
        guard let response = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }
        guard (200..<300).contains(response.statusCode) else {
            throw RemoteClientError.playRequestFailed(response.statusCode, "Seek To \(time)")
        }
    }

    private func sendPlayerAction(path: String) async throws {
        guard let connectedServer else {
            throw RemoteClientError.cantMakePlayerAction
        }
        var request = URLRequest(url: connectedServer.url.appending(path: path))
        request.httpMethod = "POST"
        let (_, response) = try await URLSession.shared.data(for: request)
        guard let response = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }
        guard (200..<300).contains(response.statusCode) else {
            throw RemoteClientError.playerActionFailed(response.statusCode)
        }
    }

    public func sendPlayRequest(
        id: Int,
        name: String,
        mediaType: KTMediaType,
        season: Int? = nil,
        episode: Int? = nil
    ) async throws {
        guard let connectedServer else {
            throw RemoteClientError.cantMakePlayRequest
        }

        let mtype: PlayRequest.MediaType
        switch mediaType {
        case .movie:
            mtype = .movie
        case .tv:
            mtype = .tv
        default:
            throw RemoteClientError.wrongPlayRequestArgument
        }

        let request = PlayRequest(
            id: id,
            name: name,
            mediaType: mtype,
            season: season,
            episode: episode
        )

        var urlRequest = URLRequest(url: connectedServer.url.appending(path: "remote/play"))
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.httpBody = try JSONEncoder().encode(request)

        let (_, response) = try await URLSession.shared.data(for: urlRequest)
        guard let response = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }
        guard (200..<300).contains(response.statusCode) else {
            throw RemoteClientError.playRequestFailed(response.statusCode, "Send Play Request")
        }
    }

    public func sendHealthRequest() {
        guard let connectedServer else {
            self.error = RemoteClientError.cantMakeHealthRequest
            return
        }
        let healthUrl = connectedServer.url.appending(path: "health")
        Task {
            do {
                let (data, response) = try await URLSession.shared.data(from: healthUrl)
                guard let response = response as? HTTPURLResponse,
                      response.statusCode == 200
                        else {
                    throw URLError(.badServerResponse)
                }

                print(String(decoding: data, as: UTF8.self))
            } catch {
                self.error = error
            }
        }
    }
}

private extension KTDisplayServer {
    /// `GET /display` returns the Kotlin enum name (e.g. "MOVIES_API"), while the
    /// UI uses `rawValue` (e.g. "MoviesAPI"). Accept either.
    static func from(_ string: String) -> KTDisplayServer? {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        return entries.first { $0.rawValue == trimmed || $0.name == trimmed }
    }
}

#endif
