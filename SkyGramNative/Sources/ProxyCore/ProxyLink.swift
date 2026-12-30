import Foundation

public enum ProxyLink {
    /// Build the `tg://proxy?...` link that configures Telegram to use this
    /// local MTProto proxy. Uses the `dd`-prefixed (random-padded) secret,
    /// matching the desktop app's default link.
    public static func tgURL(host: String, port: Int, secret: String) -> URL? {
        let linkHost = host == "0.0.0.0" ? "127.0.0.1" : host
        return URL(string: "tg://proxy?server=\(linkHost)&port=\(port)&secret=dd\(secret)")
    }

    public static func tgURLString(host: String, port: Int, secret: String) -> String {
        let linkHost = host == "0.0.0.0" ? "127.0.0.1" : host
        return "tg://proxy?server=\(linkHost)&port=\(port)&secret=dd\(secret)"
    }
}
