import Foundation
import Network
import Security

struct TimeoutError: Error {}

/// Run `operation`, throwing `TimeoutError` if it doesn't finish within `seconds`.
func withTimeout<T>(_ seconds: TimeInterval, operation: @escaping () async throws -> T) async throws -> T {
    try await withThrowingTaskGroup(of: T.self) { group in
        group.addTask { try await operation() }
        group.addTask {
            try await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            throw TimeoutError()
        }
        guard let result = try await group.next() else { throw TimeoutError() }
        group.cancelAll()
        return result
    }
}

enum NetworkFactory {
    /// Use system TLS trust validation.
    static func tlsConnection(host: String, sni: String) -> NWConnection {
        let tls = NWProtocolTLS.Options()
        let sec = tls.securityProtocolOptions
        sni.withCString { cstr in
            sec_protocol_options_set_tls_server_name(sec, cstr)
        }


        let tcp = NWProtocolTCP.Options()
        tcp.noDelay = true
        let params = NWParameters(tls: tls, tcp: tcp)
        let endpoint = NWEndpoint.hostPort(host: NWEndpoint.Host(host),
                                           port: 443)
        return NWConnection(to: endpoint, using: params)
    }

    /// Plain TCP connection (used for the direct-DC fallback on port 443).
    static func tcpConnection(host: String, port: UInt16) -> NWConnection {
        let tcp = NWProtocolTCP.Options()
        tcp.noDelay = true
        let params = NWParameters(tls: nil, tcp: tcp)
        let endpoint = NWEndpoint.hostPort(host: NWEndpoint.Host(host),
                                           port: NWEndpoint.Port(rawValue: port)!)
        return NWConnection(to: endpoint, using: params)
    }

    private static let verifyQueue = DispatchQueue(label: "tgwsproxy.tlsverify")
}
