import Foundation

/// Data-center endpoint knowledge, ported from `proxy/utils.py`.
enum DCInfo {
    /// Real DC IPs used for the direct-TCP fallback.
    static let defaultIPs: [Int: String] = [
        1: "149.154.175.50",
        2: "149.154.167.51",
        3: "149.154.175.100",
        4: "149.154.167.91",
        5: "149.154.171.5",
        203: "91.105.192.100",
    ]

    /// WebSocket masking domains for a DC, ordered by preference.
    static func wsDomains(dc: Int, isMedia: Bool) -> [String] {
        var dc = dc
        if dc == 203 { dc = 2 }
        if isMedia {
            return ["kws\(dc)-1.web.telegram.org", "kws\(dc).web.telegram.org"]
        }
        return ["kws\(dc).web.telegram.org", "kws\(dc)-1.web.telegram.org"]
    }
}
