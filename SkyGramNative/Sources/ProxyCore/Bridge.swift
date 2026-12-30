import Foundation

/// Bidirectional re-encrypting bridges, ported from `proxy/bridge.py`.
enum Bridge {
    private static let chunkSize = 65536

    /// client TCP <-> Telegram WebSocket, re-encrypting in both directions.
    static func wsReencrypt(client: NWStream, ws: RawWebSocket, ctx: CryptoContext,
                            splitter: MsgSplitter?) async {
        await withTaskGroup(of: Void.self) { group in
            group.addTask {
                await pumpClientToWs(client: client, ws: ws, ctx: ctx, splitter: splitter)
            }
            group.addTask {
                await pumpWsToClient(client: client, ws: ws, ctx: ctx)
            }
            // Wait for whichever direction ends first, then tear down both so
            // the other pump's blocked read unblocks.
            await group.next()
            await ws.close()
            client.close()
            await group.next()
        }
    }

    private static func pumpClientToWs(client: NWStream, ws: RawWebSocket,
                                       ctx: CryptoContext, splitter: MsgSplitter?) async {
        do {
            while true {
                let chunk = try await client.read(chunkSize)
                if chunk.isEmpty {
                    if let splitter = splitter {
                        for tail in splitter.flush() { try await ws.send(tail) }
                    }
                    break
                }
                SharedStats.shared.addUp(chunk.count)
                let plain = ctx.cltDec.update(chunk)
                let enc = ctx.tgEnc.update(plain)
                if let splitter = splitter {
                    let parts = splitter.split(enc)
                    if parts.isEmpty { continue }
                    if parts.count > 1 {
                        try await ws.sendBatch(parts)
                    } else {
                        try await ws.send(parts[0])
                    }
                } else {
                    try await ws.send(enc)
                }
            }
        } catch {
            // client gone or ws send failed; the other side will be torn down.
        }
    }

    private static func pumpWsToClient(client: NWStream, ws: RawWebSocket, ctx: CryptoContext) async {
        do {
            while true {
                guard let data = try await ws.recv() else { break }
                SharedStats.shared.addDown(data.count)
                let plain = ctx.tgDec.update(data)
                let out = ctx.cltEnc.update(plain)
                try await client.write(out)
            }
        } catch {
            // upstream closed or client write failed.
        }
    }

    /// client TCP <-> upstream TCP (direct-DC fallback), re-encrypting.
    static func tcpReencrypt(client: NWStream, remote: NWStream, ctx: CryptoContext) async {
        await withTaskGroup(of: Void.self) { group in
            group.addTask {
                await pump(src: client, dst: remote, isUp: true, ctx: ctx)
            }
            group.addTask {
                await pump(src: remote, dst: client, isUp: false, ctx: ctx)
            }
            await group.next()
            remote.close()
            client.close()
            await group.next()
        }
    }

    private static func pump(src: NWStream, dst: NWStream, isUp: Bool, ctx: CryptoContext) async {
        do {
            while true {
                let data = try await src.read(chunkSize)
                if data.isEmpty { break }
                let out: Data
                if isUp {
                    SharedStats.shared.addUp(data.count)
                    out = ctx.tgEnc.update(ctx.cltDec.update(data))
                } else {
                    SharedStats.shared.addDown(data.count)
                    out = ctx.cltEnc.update(ctx.tgDec.update(data))
                }
                try await dst.write(out)
            }
        } catch {
            // one side ended.
        }
    }
}
