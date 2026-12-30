import Foundation

/// Runtime configuration for the proxy engine. Mirrors the subset of the
/// desktop `ProxyConfig` needed for the MVP (WS bridge + TCP fallback).
public struct ProxyConfig: Equatable {
    public var host: String
    public var port: Int
    /// 32 hex chars (16 bytes).
    public var secret: String
    /// DC id -> upstream IP used for the WebSocket connection.
    public var dcRedirects: [Int: String]
    /// Split the MTProto stream into one WS frame per transport packet.
    public var msgSplitting: Bool

    public static let appGroup = "group.com.ridiccur.tgwsproxy"
    public static let defaultPort = 1443

    public init(host: String = "127.0.0.1",
                port: Int = ProxyConfig.defaultPort,
                secret: String,
                dcRedirects: [Int: String] = [2: "149.154.167.220", 4: "149.154.167.220"],
                msgSplitting: Bool = true) {
        self.host = host
        self.port = port
        self.secret = secret
        self.dcRedirects = dcRedirects
        self.msgSplitting = msgSplitting
    }

    public var secretData: Data {
        Data(hex: secret) ?? Data()
    }

    // MARK: - Serialization for NETunnelProviderProtocol.providerConfiguration

    public func toProviderConfiguration() -> [String: Any] {
        var redirects: [String: String] = [:]
        for (dc, ip) in dcRedirects { redirects[String(dc)] = ip }
        return [
            "host": host,
            "port": port,
            "secret": secret,
            "dcRedirects": redirects,
            "msgSplitting": msgSplitting,
        ]
    }

    public init(providerConfiguration conf: [String: Any]) {
        let host = conf["host"] as? String ?? "127.0.0.1"
        let port = (conf["port"] as? Int) ?? (conf["port"] as? NSNumber)?.intValue ?? ProxyConfig.defaultPort
        let secret = conf["secret"] as? String ?? ""
        var redirects: [Int: String] = [:]
        if let raw = conf["dcRedirects"] as? [String: String] {
            for (k, v) in raw { if let dc = Int(k) { redirects[dc] = v } }
        }
        if redirects.isEmpty {
            redirects = [2: "149.154.167.220", 4: "149.154.167.220"]
        }
        let split = (conf["msgSplitting"] as? Bool) ?? (conf["msgSplitting"] as? NSNumber)?.boolValue ?? true
        self.init(host: host, port: port, secret: secret, dcRedirects: redirects, msgSplitting: split)
    }
}
