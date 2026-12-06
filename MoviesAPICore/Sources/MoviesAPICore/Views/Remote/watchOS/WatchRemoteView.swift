//
//  WatchRemoteView.swift
//  MoviesAPICore
//
//  Created by Aryan Rogye on 12/5/26.
//

#if os(watchOS)

import SwiftUI

struct WatchRemoteView: View {

    @Bindable private var remoteClient = RemoteClient.shared

    var alwaysConnect: StoredServer? {
        remoteClient.alwaysConnect
    }

    @State private var error: String?
    @State private var showError: Bool = false

    var body: some View {
        if let alwaysConnect {
            if remoteClient.connectedServer != nil {
                ScrollView(.vertical, showsIndicators: false) {
                    WatchRemoteClientView()
                }
            } else {
                List {
                    Section {
                        WatchLabeledContent(label: "Name", value: alwaysConnect.name)
                        WatchLabeledContent(label: "Hostname", value: alwaysConnect.ip)
                        WatchLabeledContent(label: "Port", value: String(alwaysConnect.port))

                        Button {
                            connectToServer(alwaysConnect: alwaysConnect)
                        } label: {
                            Text("Connect")
                                .frame(maxWidth: .infinity)
                                .fontWeight(.semibold)
                        }
                    } header: {
                        Text("Saved Server")
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.horizontal, 2)
                }
                .alert(isPresented: $showError) {
                    Alert(
                        title: Text("Error"),
                        message: Text("\(error, default: "Unknown Error")")
                    )
                }
            }
        }
        else {
            Text("Your iOS Device Has Not Set A Always Connect Remote Server")
        }

    }

    private func connectToServer(alwaysConnect: StoredServer) {
        do {
            try remoteClient.connect(
                name: alwaysConnect.name,
                hostname: alwaysConnect.ip,
                port: alwaysConnect.port
            )
        } catch {
            self.error = error.localizedDescription
            self.showError = true
        }
    }
}

#endif
