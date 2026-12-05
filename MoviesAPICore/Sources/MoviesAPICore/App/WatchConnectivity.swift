//
//  WatchConnectivity.swift
//  MoviesAPICore
//
//  Created by Aryan Rogye on 12/4/26.
//

#if os(iOS) || os(watchOS)
import WatchConnectivity

public final class WatchConnectivityManager: NSObject, WCSessionDelegate {
    public static let shared = WatchConnectivityManager()

    private override init() {
        super.init()

        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    // Delegate methods...
    public func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: (any Error)?
    ) {

    }

#if os(watchOS)
    @MainActor
    public func session(
        _ session: WCSession,
        didReceiveApplicationContext applicationContext: [String: Any]
    ) {
        guard let data = applicationContext[RemoteClient.alwaysConnectKey] as? Data else {
            return
        }

        UserDefaults.standard.set(data, forKey: RemoteClient.alwaysConnectKey)
    }
#endif

#if os(iOS)
    public func sessionDidBecomeInactive(
        _ session: WCSession
    ) {

    }

    public func sessionDidDeactivate(
        _ session: WCSession
    ) {
        session.activate()
    }
#endif
}

#endif
