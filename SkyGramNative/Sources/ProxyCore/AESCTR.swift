import Foundation
import CommonCrypto

/// Stateful AES-256-CTR stream cipher (big-endian counter), matching the
/// semantics of Python's `cryptography` `Cipher(AES(key), CTR(iv)).encryptor()`.
///
/// CTR is symmetric, so the same primitive is used for both encryption and
/// decryption. State (the keystream position / counter) is preserved across
/// `update(_:)` calls, exactly like the reference implementation.
final class AESCTR {
    private var cryptor: CCCryptorRef?

    init(key: Data, iv: Data) {
        precondition(iv.count == kCCBlockSizeAES128, "CTR IV must be 16 bytes")
        var ref: CCCryptorRef?
        let status = key.withUnsafeBytes { keyPtr in
            iv.withUnsafeBytes { ivPtr in
                CCCryptorCreateWithMode(
                    CCOperation(kCCEncrypt),
                    CCMode(kCCModeCTR),
                    CCAlgorithm(kCCAlgorithmAES),
                    CCPadding(ccNoPadding),
                    ivPtr.baseAddress,
                    keyPtr.baseAddress,
                    key.count,
                    nil, 0, 0,
                    CCModeOptions(kCCModeOptionCTR_BE),
                    &ref
                )
            }
        }
        precondition(status == kCCSuccess, "CCCryptorCreateWithMode failed: \(status)")
        cryptor = ref
    }

    /// XOR the keystream over `data`, advancing the cipher state by `data.count`.
    func update(_ data: Data) -> Data {
        guard let cryptor = cryptor else { return Data() }
        if data.isEmpty { return Data() }
        let outCount = data.count
        var out = Data(count: outCount)
        var moved = 0
        let status = out.withUnsafeMutableBytes { outPtr in
            data.withUnsafeBytes { inPtr in
                CCCryptorUpdate(
                    cryptor,
                    inPtr.baseAddress, data.count,
                    outPtr.baseAddress, outCount,
                    &moved
                )
            }
        }
        precondition(status == kCCSuccess, "CCCryptorUpdate failed: \(status)")
        if moved != out.count { out.removeSubrange(moved..<out.count) }
        return out
    }

    /// Convenience for advancing the keystream by `count` zero bytes.
    func skip(_ count: Int) {
        _ = update(Data(count: count))
    }

    deinit {
        if let cryptor = cryptor {
            CCCryptorRelease(cryptor)
        }
    }
}
