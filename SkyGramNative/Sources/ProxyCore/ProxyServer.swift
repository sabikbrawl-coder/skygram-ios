import Foundation
import Network

/// The local MTProto proxy: listens on `127.0.0.1:port`, decodes each client's
/// obfuscated handshake, and bridges it to Telegram over WebSocket (with a
/// direct-TCP fallback). Port of the core of `proxy/tg_ws_proxy.py` limited to
/// the MVP feature set.
public final class ProxyServer {
    private let config: ProxyConfig
    private let secret: Data
    private var listener: NWListener?
    private let queue = DispatchQueue(label: "tgwsproxy.listener", qos: .userInitiated)

    private static let wsFailTimeout: TimeInterval = 2.0
    private static let wsConnectTimeout: TimeInterval = 5.0

    public init(config: ProxyConfig) {
        self.config = config
        self.secret = config.secretData
    }

    var onState: ((Bool) -> Void)?
    public func start() throws {
        let params = NWParameters.tcp
        if let tcp = params.defaultProtocolStack.transportProtocol as? NWProtocolTCP.Options {
            tcp.noDelay = true
        }
        params.allowLocalEndpointReuse = true
        params.requiredLocalEndpoint = NWEndpoint.hostPort(
            host: NWEndpoint.Host(config.host),
            port: NWEndpoint.Port(rawValue: UInt16(config.port))!
        )

        let listener = try NWListener(using: params)
        listener.newConnectionHandler = { [weak self] connection in
            self?.handleNewConnection(connection)
        }
        listener.stateUpdateHandler = { [weak self] state in
            guard let self else { return }
            switch state {
            case .ready:
                self.onState?(true)
                Log.info("Proxy listening on \(self.config.host):\(self.config.port)")
            case .failed(let error):
                self.onState?(false)
                Log.error("Listener failed: \(error)")
            default:
                break
            }
        }
        listener.start(queue: queue)
        self.listener = listener
        SharedStats.shared.reset()
        SharedStats.shared.setRunning(true)
    }

    public func stop() {
        listener?.cancel()
        listener = nil
        SharedStats.shared.setRunning(false)
        SharedStats.shared.flush()
    }

    private func handleNewConnection(_ connection: NWConnection) {
        Task.detached { [weak self] in
            guard let self = self else { return }
            await self.handleClient(connection)
        }
    }

    private func handleClient(_ connection: NWConnection) async {
        let client = NWStream(connection)
        client.startInbound()
        SharedStats.shared.connectionOpened()
        defer {
            SharedStats.shared.connectionClosed()
            SharedStats.shared.flush()
            client.close()
        }

        do {
            // Read the 64-byte obfuscated init packet.
            let handshakeData = try await withTimeout(10) { try await client.readExactly(Proto.handshakeLen) }
            let handshake = [UInt8](handshakeData)

            guard let info = Handshake.decode(handshake, secret: secret) else {
                Log.warn("Bad handshake (wrong secret or proto)")
                await drain(client)
                return
            }

            let dcIdx = info.isMedia ? -info.dc : info.dc
            let relayInit = Handshake.generateRelayInit(protoTag: info.protoTag, dcIdx: dcIdx)
            let ctx = Handshake.buildCryptoContext(decPrekeyIv: info.decPrekeyIv, secret: secret, relayInit: relayInit)

            Log.info("Handshake ok: DC\(info.dc)\(info.isMedia ? " media" : "") proto=\(String(format: "0x%08X", info.protoInt))")

            let target = config.dcRedirects[info.dc]

            // Fallback if DC not configured for WebSocket.
            guard let target = target else {
                Log.info("DC\(info.dc) not in config -> fallback")
                _ = await doFallback(client: client, relayInit: relayInit, dc: info.dc, ctx: ctx)
                return
            }

            // Try WebSocket to each candidate domain.
            let domains = DCInfo.wsDomains(dc: info.dc, isMedia: info.isMedia)
            var ws: RawWebSocket? = nil
            for domain in domains {
                do {
                    ws = try await RawWebSocket.connect(host: target, domain: domain,
                                                        timeout: Self.wsConnectTimeout)
                    Log.info("DC\(info.dc)\(info.isMedia ? " media" : "") -> wss://\(domain)/apiws via \(target)")
                    break
                } catch let err as WsHandshakeError {
                    Log.warn("DC\(info.dc) WS \(domain): HTTP \(err.statusCode) \(err.location ?? "")")
                    continue
                } catch {
                    Log.warn("DC\(info.dc) WS connect failed via \(domain): \(error)")
                }
            }

            guard let ws = ws else {
                Log.info("DC\(info.dc) WS unavailable -> fallback")
                _ = await doFallback(client: client, relayInit: relayInit, dc: info.dc, ctx: ctx)
                return
            }

            SharedStats.shared.wsEstablished()

            let splitter = config.msgSplitting ? MsgSplitter(relayInit: relayInit, protoInt: info.protoInt) : nil
            try await ws.send(Data(relayInit))
            await Bridge.wsReencrypt(client: client, ws: ws, ctx: ctx, splitter: splitter)
        } catch is TimeoutError {
            Log.warn("Timeout during handshake")
        } catch is IncompleteReadError {
            Log.debug("Client disconnected before handshake")
        } catch {
            Log.error("Unexpected client error: \(error)")
        }
    }

    /// Direct-TCP fallback to the real DC IP on port 443 (raw obfuscated MTProto).
    private func doFallback(client: NWStream, relayInit: [UInt8], dc: Int, ctx: CryptoContext) async -> Bool {
        guard let dst = DCInfo.defaultIPs[dc] else {
            Log.warn("DC\(dc) no fallback IP available")
            return false
        }
        let remoteConn = NetworkFactory.tcpConnection(host: dst, port: 443)
        let remote = NWStream(remoteConn)
        do {
            try await remote.start(timeout: 10)
        } catch {
            Log.warn("TCP fallback to \(dst):443 failed: \(error)")
            remote.close()
            return false
        }
        Log.info("DC\(dc) -> TCP fallback to \(dst):443")
        SharedStats.shared.fallbackUsed()
        do {
            try await remote.write(Data(relayInit))
        } catch {
            remote.close()
            return false
        }
        await Bridge.tcpReencrypt(client: client, remote: remote, ctx: ctx)
        return true
    }

    /// Drain-and-discard a bad connection until the client hangs up.
    private func drain(_ client: NWStream) async {
        do {
            while true {
                let data = try await client.read(4096)
                if data.isEmpty { break }
            }
        } catch {
            // ignore
        }
    }
}
