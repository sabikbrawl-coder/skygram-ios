import Foundation

/// Protocol constants ported 1:1 from the desktop `proxy/utils.py`.
enum Proto {
    static let handshakeLen = 64
    static let skipLen = 8
    static let prekeyLen = 32
    static let keyLen = 32
    static let ivLen = 16
    static let protoTagPos = 56
    static let dcIdxPos = 60

    static let tagAbridged: [UInt8]     = [0xEF, 0xEF, 0xEF, 0xEF]
    static let tagIntermediate: [UInt8] = [0xEE, 0xEE, 0xEE, 0xEE]
    static let tagSecure: [UInt8]       = [0xDD, 0xDD, 0xDD, 0xDD]

    static let intAbridged: UInt32            = 0xEFEFEFEF
    static let intIntermediate: UInt32        = 0xEEEEEEEE
    static let intPaddedIntermediate: UInt32  = 0xDDDDDDDD

    static let reservedFirstBytes: Set<UInt8> = [0xEF]
    static let reservedStarts: Set<[UInt8]> = [
        [0x48, 0x45, 0x41, 0x44], // HEAD
        [0x50, 0x4F, 0x53, 0x54], // POST
        [0x47, 0x45, 0x54, 0x20], // "GET "
        [0xEE, 0xEE, 0xEE, 0xEE],
        [0xDD, 0xDD, 0xDD, 0xDD],
        [0x16, 0x03, 0x01, 0x02],
    ]
    static let reservedContinue: [UInt8] = [0x00, 0x00, 0x00, 0x00]

    static let zero64 = Data(count: 64)
}
