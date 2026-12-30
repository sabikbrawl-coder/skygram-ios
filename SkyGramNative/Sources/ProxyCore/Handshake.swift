import Foundation

/// Result of decoding a client's 64-byte MTProto obfuscated init packet.
struct HandshakeInfo {
    let dc: Int
    let isMedia: Bool
    let protoTag: [UInt8]        // 4 bytes
    let protoInt: UInt32
    /// handshake[8..56] — prekey(32) + iv(16), used to build the client crypto keys.
    let decPrekeyIv: [UInt8]
}

/// Re-encryption keystreams for one bridged connection.
/// "dec" = decrypt data coming from the client (Telegram),
/// "enc" = encrypt data going to the client.
/// "tgEnc" = encrypt to the upstream relay, "tgDec" = decrypt from the relay.
final class CryptoContext {
    let cltDec: AESCTR
    let cltEnc: AESCTR
    let tgEnc: AESCTR
    let tgDec: AESCTR

    init(cltDec: AESCTR, cltEnc: AESCTR, tgEnc: AESCTR, tgDec: AESCTR) {
        self.cltDec = cltDec
        self.cltEnc = cltEnc
        self.tgEnc = tgEnc
        self.tgDec = tgDec
    }
}

enum Handshake {
    /// Port of `_try_handshake`. Returns nil if the secret/proto don't match.
    static func decode(_ handshake: [UInt8], secret: Data) -> HandshakeInfo? {
        guard handshake.count == Proto.handshakeLen else { return nil }

        let decPrekeyIv = Array(handshake[Proto.skipLen ..< (Proto.skipLen + Proto.prekeyLen + Proto.ivLen)]) // [8..56]
        let decPrekey = Array(decPrekeyIv[0 ..< Proto.prekeyLen])
        let decIv = Array(decPrekeyIv[Proto.prekeyLen ..< (Proto.prekeyLen + Proto.ivLen)])

        let decKey = CryptoHelpers.sha256(Data(decPrekey) + secret)

        let cipher = AESCTR(key: decKey, iv: Data(decIv))
        let decrypted = [UInt8](cipher.update(Data(handshake)))

        let protoTag = Array(decrypted[Proto.protoTagPos ..< (Proto.protoTagPos + 4)])
        guard protoTag == Proto.tagAbridged
                || protoTag == Proto.tagIntermediate
                || protoTag == Proto.tagSecure else {
            return nil
        }

        // dc index: signed little-endian int16 at [60..62]
        let lo = UInt16(decrypted[Proto.dcIdxPos])
        let hi = UInt16(decrypted[Proto.dcIdxPos + 1])
        let dcIdx = Int(Int16(bitPattern: lo | (hi << 8)))

        let dc = abs(dcIdx)
        let isMedia = dcIdx < 0

        let protoInt: UInt32
        if protoTag == Proto.tagAbridged {
            protoInt = Proto.intAbridged
        } else if protoTag == Proto.tagIntermediate {
            protoInt = Proto.intIntermediate
        } else {
            protoInt = Proto.intPaddedIntermediate
        }

        return HandshakeInfo(dc: dc, isMedia: isMedia, protoTag: protoTag,
                             protoInt: protoInt, decPrekeyIv: decPrekeyIv)
    }

    /// Port of `_generate_relay_init`. Builds a fresh 64-byte obfuscated init
    /// for the upstream connection encoding `protoTag` + `dcIdx`.
    static func generateRelayInit(protoTag: [UInt8], dcIdx: Int) -> [UInt8] {
        var rnd = [UInt8]()
        while true {
            rnd = CryptoHelpers.randomBytes(Proto.handshakeLen)
            if Proto.reservedFirstBytes.contains(rnd[0]) { continue }
            if Proto.reservedStarts.contains(Array(rnd[0..<4])) { continue }
            if Array(rnd[4..<8]) == Proto.reservedContinue { continue }
            break
        }

        let encKey = Data(rnd[Proto.skipLen ..< (Proto.skipLen + Proto.prekeyLen)])       // [8..40]
        let encIv = Data(rnd[(Proto.skipLen + Proto.prekeyLen) ..< (Proto.skipLen + Proto.prekeyLen + Proto.ivLen)]) // [40..56]
        let enc = AESCTR(key: encKey, iv: encIv)

        // tail plaintext: protoTag(4) + int16le(dcIdx)(2) + 2 random bytes
        let dcBytes = int16LE(dcIdx)
        var tailPlain = protoTag
        tailPlain.append(contentsOf: dcBytes)
        tailPlain.append(contentsOf: CryptoHelpers.randomBytes(2))

        let encryptedFull = [UInt8](enc.update(Data(rnd)))
        var keystreamTail = [UInt8](repeating: 0, count: 8)
        for i in 0..<8 { keystreamTail[i] = encryptedFull[56 + i] ^ rnd[56 + i] }

        var result = rnd
        for i in 0..<8 { result[56 + i] = tailPlain[i] ^ keystreamTail[i] }
        return result
    }

    /// Port of `_build_crypto_ctx`.
    static func buildCryptoContext(decPrekeyIv: [UInt8], secret: Data, relayInit: [UInt8]) -> CryptoContext {
        // ---- client side ----
        let cltDecPrekey = Array(decPrekeyIv[0..<Proto.prekeyLen])
        let cltDecIv = Array(decPrekeyIv[Proto.prekeyLen ..< (Proto.prekeyLen + Proto.ivLen)])
        let cltDecKey = CryptoHelpers.sha256(Data(cltDecPrekey) + secret)

        let cltEncPrekeyIv = Array(decPrekeyIv.reversed())
        let cltEncKey = CryptoHelpers.sha256(Data(cltEncPrekeyIv[0..<Proto.prekeyLen]) + secret)
        let cltEncIv = Array(cltEncPrekeyIv[Proto.prekeyLen ..< (Proto.prekeyLen + Proto.ivLen)])

        let cltDec = AESCTR(key: cltDecKey, iv: Data(cltDecIv))
        let cltEnc = AESCTR(key: cltEncKey, iv: Data(cltEncIv))
        cltDec.skip(Proto.handshakeLen) // fast-forward past the 64-byte init

        // ---- relay side (raw obfuscation, no secret hash) ----
        let relayEncKey = Data(relayInit[Proto.skipLen ..< (Proto.skipLen + Proto.prekeyLen)])
        let relayEncIv = Data(relayInit[(Proto.skipLen + Proto.prekeyLen) ..< (Proto.skipLen + Proto.prekeyLen + Proto.ivLen)])

        let relayDecPrekeyIv = Array(relayInit[Proto.skipLen ..< (Proto.skipLen + Proto.prekeyLen + Proto.ivLen)].reversed())
        let relayDecKey = Data(relayDecPrekeyIv[0..<Proto.keyLen])
        let relayDecIv = Data(relayDecPrekeyIv[Proto.keyLen ..< (Proto.keyLen + Proto.ivLen)])

        let tgEnc = AESCTR(key: relayEncKey, iv: relayEncIv)
        let tgDec = AESCTR(key: relayDecKey, iv: relayDecIv)
        tgEnc.skip(Proto.handshakeLen)

        return CryptoContext(cltDec: cltDec, cltEnc: cltEnc, tgEnc: tgEnc, tgDec: tgDec)
    }

    private static func int16LE(_ value: Int) -> [UInt8] {
        let u = UInt16(bitPattern: Int16(truncatingIfNeeded: value))
        return [UInt8(u & 0xFF), UInt8((u >> 8) & 0xFF)]
    }
}
