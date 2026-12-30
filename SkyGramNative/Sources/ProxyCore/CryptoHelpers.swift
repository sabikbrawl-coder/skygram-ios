import Foundation
import CryptoKit

public enum CryptoHelpers {
    static func sha256(_ data: Data) -> Data {
        Data(SHA256.hash(data: data))
    }

    static func randomBytes(_ count: Int) -> [UInt8] {
        var bytes = [UInt8](repeating: 0, count: count)
        let status = SecRandomCopyBytes(kSecRandomDefault, count, &bytes)
        if status != errSecSuccess {
            // Extremely unlikely; fall back to arc4random for robustness.
            for i in 0..<count { bytes[i] = UInt8(truncatingIfNeeded: Int(arc4random())) }
        }
        return bytes
    }

    public static func randomHex(_ byteCount: Int) -> String {
        randomBytes(byteCount).map { String(format: "%02x", $0) }.joined()
    }
}

extension Data {
    /// Hex string of the whole buffer.
    var hexString: String {
        map { String(format: "%02x", $0) }.joined()
    }

    /// Parse a hex string into raw bytes. Returns nil on odd length / bad chars.
    public init?(hex: String) {
        let chars = Array(hex)
        guard chars.count % 2 == 0 else { return nil }
        var out = [UInt8]()
        out.reserveCapacity(chars.count / 2)
        var i = 0
        while i < chars.count {
            guard let hi = chars[i].hexDigitValue, let lo = chars[i + 1].hexDigitValue else { return nil }
            out.append(UInt8(hi << 4 | lo))
            i += 2
        }
        self = Data(out)
    }
}
