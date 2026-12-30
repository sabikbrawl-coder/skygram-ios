import Foundation
import Network

struct WsHandshakeError: Error {
    let statusCode: Int
    let statusLine: String
    let location: String?
    var isRedirect: Bool { [301, 302, 303, 307, 308].contains(statusCode) }
}

/// Minimal client-side WebSocket over a raw (TLS) `NWStream`, ported from
/// `proxy/raw_websocket.py`. Only what the bridge needs: binary frames,
/// client-side masking, ping/pong, close.
final class RawWebSocket {
    private let stream: NWStream
    private var closed = false

    private static let OP_TEXT: UInt8 = 0x1
    private static let OP_BINARY: UInt8 = 0x2
    private static let OP_CLOSE: UInt8 = 0x8
    private static let OP_PING: UInt8 = 0x9
    private static let OP_PONG: UInt8 = 0xA

    private init(stream: NWStream) {
        self.stream = stream
    }

    /// Connect to `host:443` (TLS), send the WS upgrade with `Host: domain`,
    /// SNI = `sni ?? domain`, and return once the 101 response arrives.
    static func connect(host: String, domain: String, timeout: TimeInterval = 10,
                        path: String = "/apiws", sni: String? = nil) async throws -> RawWebSocket {
        let sniName = sni ?? domain
        let conn = NetworkFactory.tlsConnection(host: host, sni: sniName)
        let stream = NWStream(conn)
        try await stream.start(timeout: min(timeout, 10))

        let wsKey = Data(CryptoHelpers.randomBytes(16)).base64EncodedString()
        let request =
            "GET \(path) HTTP/1.1\r\n" +
            "Host: \(domain)\r\n" +
            "Upgrade: websocket\r\n" +
            "Connection: Upgrade\r\n" +
            "Sec-WebSocket-Key: \(wsKey)\r\n" +
            "Sec-WebSocket-Version: 13\r\n" +
            "Sec-WebSocket-Protocol: binary\r\n" +
            "\r\n"
        try await stream.write(Data(request.utf8))

        // Read status line + headers until a blank line.
        var lines: [String] = []
        while true {
            guard let lineData = try await withTimeout(timeout, operation: { try await stream.readLine() }) else {
                break
            }
            let text = String(decoding: lineData, as: UTF8.self)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if text.isEmpty { break }
            lines.append(text)
        }

        guard let first = lines.first else {
            stream.close()
            throw WsHandshakeError(statusCode: 0, statusLine: "empty response", location: nil)
        }

        let parts = first.split(separator: " ", maxSplits: 2, omittingEmptySubsequences: true)
        let status = parts.count >= 2 ? Int(parts[1]) ?? 0 : 0

        if status == 101 {
            return RawWebSocket(stream: stream)
        }

        var headers: [String: String] = [:]
        for hl in lines.dropFirst() {
            if let colon = hl.firstIndex(of: ":") {
                let k = hl[hl.startIndex..<colon].trimmingCharacters(in: .whitespaces).lowercased()
                let v = hl[hl.index(after: colon)...].trimmingCharacters(in: .whitespaces)
                headers[k] = v
            }
        }
        stream.close()
        throw WsHandshakeError(statusCode: status, statusLine: first, location: headers["location"])
    }

    // MARK: - Send

    func send(_ data: Data) async throws {
        if closed { throw StreamClosedError() }
        try await stream.write(Self.buildFrame(opcode: Self.OP_BINARY, data: data, mask: true))
    }

    func sendBatch(_ parts: [Data]) async throws {
        if closed { throw StreamClosedError() }
        var out = Data()
        for part in parts {
            out.append(Self.buildFrame(opcode: Self.OP_BINARY, data: part, mask: true))
        }
        try await stream.write(out)
    }

    // MARK: - Receive

    /// Returns the next binary payload, or nil when the socket closes.
    func recv() async throws -> Data? {
        while !closed {
            let (opcode, payload) = try await readFrame()
            switch opcode {
            case Self.OP_CLOSE:
                closed = true
                let echo = payload.count >= 2 ? payload.prefix(2) : Data()
                try? await stream.write(Self.buildFrame(opcode: Self.OP_CLOSE, data: Data(echo), mask: true))
                return nil
            case Self.OP_PING:
                try? await stream.write(Self.buildFrame(opcode: Self.OP_PONG, data: payload, mask: true))
                continue
            case Self.OP_PONG:
                continue
            case Self.OP_BINARY, Self.OP_TEXT:
                return payload
            default:
                continue
            }
        }
        return nil
    }

    func close() async {
        if closed { stream.close(); return }
        closed = true
        try? await stream.write(Self.buildFrame(opcode: Self.OP_CLOSE, data: Data(), mask: true))
        stream.close()
    }

    // MARK: - Framing

    private static func buildFrame(opcode: UInt8, data: Data, mask: Bool) -> Data {
        let length = data.count
        let fb: UInt8 = 0x80 | opcode
        var frame = Data()
        if !mask {
            if length < 126 {
                frame.append(contentsOf: [fb, UInt8(length)])
            } else if length < 65536 {
                frame.append(contentsOf: [fb, 126, UInt8(length >> 8), UInt8(length & 0xFF)])
            } else {
                frame.append(fb)
                frame.append(127)
                frame.append(be64(UInt64(length)))
            }
            frame.append(data)
            return frame
        }

        let maskKey = CryptoHelpers.randomBytes(4)
        if length < 126 {
            frame.append(contentsOf: [fb, 0x80 | UInt8(length)])
        } else if length < 65536 {
            let lenByte: UInt8 = 0x80 | 126
            frame.append(contentsOf: [fb, lenByte, UInt8(length >> 8), UInt8(length & 0xFF)])
        } else {
            frame.append(fb)
            let lenByte: UInt8 = 0x80 | 127
            frame.append(lenByte)
            frame.append(be64(UInt64(length)))
        }
        frame.append(contentsOf: maskKey)
        frame.append(xorMask(data, mask: maskKey))
        return frame
    }

    private func readFrame() async throws -> (UInt8, Data) {
        let hdr = try await stream.readExactly(2)
        let opcode = hdr[hdr.startIndex] & 0x0F
        var length = Int(hdr[hdr.startIndex + 1] & 0x7F)
        let masked = (hdr[hdr.startIndex + 1] & 0x80) != 0

        if length == 126 {
            let ext = try await stream.readExactly(2)
            length = Int(ext[ext.startIndex]) << 8 | Int(ext[ext.startIndex + 1])
        } else if length == 127 {
            let ext = try await stream.readExactly(8)
            var value = 0
            for i in 0..<8 { value = value << 8 | Int(ext[ext.startIndex + i]) }
            length = value
        }

        if masked {
            let maskKey = try await stream.readExactly(4)
            let payload = try await stream.readExactly(length)
            return (opcode, Self.xorMask(payload, mask: [UInt8](maskKey)))
        }
        let payload = try await stream.readExactly(length)
        return (opcode, payload)
    }

    private static func xorMask(_ data: Data, mask: [UInt8]) -> Data {
        if data.isEmpty { return data }
        var out = [UInt8](data)
        for i in 0..<out.count {
            out[i] ^= mask[i & 3]
        }
        return Data(out)
    }

    private static func be64(_ value: UInt64) -> Data {
        var v = value.bigEndian
        return withUnsafeBytes(of: &v) { Data($0) }
    }
}
