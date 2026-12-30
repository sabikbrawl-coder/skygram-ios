import Foundation

/// Splits the (tg-encrypted) TCP stream into individual MTProto transport
/// packets so each can be sent as its own WebSocket frame. Port of
/// `bridge.py: MsgSplitter`.
final class MsgSplitter {
    private let dec: AESCTR
    private let proto: UInt32
    private var cipherBuf = [UInt8]()
    private var plainBuf = [UInt8]()
    private var disabled = false

    private enum PacketLen {
        case need        // not enough bytes yet
        case disable     // unknown / zero-length -> stop splitting
        case len(Int)
    }

    init(relayInit: [UInt8], protoInt: UInt32) {
        let key = Data(relayInit[Proto.skipLen ..< (Proto.skipLen + Proto.prekeyLen)])       // [8..40]
        let iv = Data(relayInit[(Proto.skipLen + Proto.prekeyLen) ..< (Proto.skipLen + Proto.prekeyLen + Proto.ivLen)]) // [40..56]
        dec = AESCTR(key: key, iv: iv)
        dec.skip(64) // fast-forward, matching tgEnc keystream offset
        proto = protoInt
    }

    func split(_ chunk: Data) -> [Data] {
        if chunk.isEmpty { return [] }
        if disabled { return [chunk] }

        cipherBuf.append(contentsOf: chunk)
        plainBuf.append(contentsOf: [UInt8](dec.update(chunk)))

        var parts: [Data] = []
        var offset = 0
        let bufLen = cipherBuf.count

        while offset < bufLen {
            switch nextPacketLen(offset: offset, avail: bufLen - offset) {
            case .need:
                return finish(&parts, consumed: offset)
            case .disable:
                parts.append(Data(cipherBuf[offset...]))
                disabled = true
                return finish(&parts, consumed: bufLen)
            case .len(let packetLen):
                parts.append(Data(cipherBuf[offset ..< (offset + packetLen)]))
                offset += packetLen
            }
        }
        return finish(&parts, consumed: offset)
    }

    private func finish(_ parts: inout [Data], consumed offset: Int) -> [Data] {
        if offset > 0 {
            cipherBuf.removeFirst(offset)
            plainBuf.removeFirst(offset)
        }
        return parts
    }

    func flush() -> [Data] {
        if cipherBuf.isEmpty { return [] }
        let tail = Data(cipherBuf)
        cipherBuf.removeAll()
        plainBuf.removeAll()
        return [tail]
    }

    private func nextPacketLen(offset: Int, avail: Int) -> PacketLen {
        if avail <= 0 { return .need }
        if proto == Proto.intAbridged {
            return nextAbridgedLen(offset: offset, avail: avail)
        }
        if proto == Proto.intIntermediate || proto == Proto.intPaddedIntermediate {
            return nextIntermediateLen(offset: offset, avail: avail)
        }
        return .disable
    }

    private func nextAbridgedLen(offset: Int, avail: Int) -> PacketLen {
        let first = plainBuf[offset]
        var payloadLen: Int
        var headerLen: Int
        if first == 0x7F || first == 0xFF {
            if avail < 4 { return .need }
            payloadLen = (Int(plainBuf[offset + 1])
                          | Int(plainBuf[offset + 2]) << 8
                          | Int(plainBuf[offset + 3]) << 16) * 4
            headerLen = 4
        } else {
            payloadLen = Int(first & 0x7F) * 4
            headerLen = 1
        }
        if payloadLen <= 0 { return .disable }
        let packetLen = headerLen + payloadLen
        if avail < packetLen { return .need }
        return .len(packetLen)
    }

    private func nextIntermediateLen(offset: Int, avail: Int) -> PacketLen {
        if avail < 4 { return .need }
        let raw = UInt32(plainBuf[offset])
            | UInt32(plainBuf[offset + 1]) << 8
            | UInt32(plainBuf[offset + 2]) << 16
            | UInt32(plainBuf[offset + 3]) << 24
        let payloadLen = Int(raw & 0x7FFFFFFF)
        if payloadLen <= 0 { return .disable }
        let packetLen = 4 + payloadLen
        if avail < packetLen { return .need }
        return .len(packetLen)
    }
}
