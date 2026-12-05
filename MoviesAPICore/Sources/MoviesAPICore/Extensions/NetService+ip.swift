//
//  NetService+ip.swift
//  MoviesAPICore
//
//  Created by Aryan Rogye on 12/5/26.
//

#if os(iOS)

import Network

extension NetService {
    /// Numeric IPs from a resolved service. IPv4 first, since it's the
    /// simplest to put in a URL.
    var ipAddresses: [String] {
        guard let addresses else { return [] }

        var ipv4: [String] = []
        var ipv6: [String] = []

        for data in addresses {
            data.withUnsafeBytes { raw in
                guard let sa = raw.baseAddress?.assumingMemoryBound(to: sockaddr.self) else { return }

                var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                let result = getnameinfo(
                    sa, socklen_t(data.count),
                    &host, socklen_t(host.count),
                    nil, 0,
                    NI_NUMERICHOST
                )
                guard result == 0 else { return }

                let ip = String(cString: host)
                switch Int32(sa.pointee.sa_family) {
                case AF_INET:  ipv4.append(ip)
                case AF_INET6: ipv6.append(ip)
                default: break
                }
            }
        }

        return ipv4 + ipv6
    }
}

#endif
