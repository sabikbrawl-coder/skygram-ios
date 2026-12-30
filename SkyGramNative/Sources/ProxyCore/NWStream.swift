import Foundation
import Network

struct IncompleteReadError: Error {}
struct StreamClosedError: Error {}

/// Async buffered wrapper over an `NWConnection`, providing the
/// `readExactly` / `readLine` / `read(max)` / `write` primitives the proxy
/// engine needs (mirroring Python's `asyncio` StreamReader/Writer).
final class NWStream {
    let connection: NWConnection
    private var buffer = Data()
    private var eof = false
    private let queue: DispatchQueue

    init(_ connection: NWConnection, queue: DispatchQueue = NWStream.defaultQueue) {
        self.connection = connection
        self.queue = queue
    }

    static let defaultQueue = DispatchQueue(label: "tgwsproxy.nwstream", qos: .userInitiated, attributes: .concurrent)

    // MARK: - Connection lifecycle

    /// For an outbound connection: start and wait until `.ready`.
    func start(timeout: TimeInterval = 10) async throws {
        try await withTimeout(timeout) {
            try await self.startReady()
        }
    }

    private func startReady() async throws {
        var resumed = false
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            connection.stateUpdateHandler = { [weak self] state in
                guard let self = self else { return }
                switch state {
                case .ready:
                    if !resumed { resumed = true; cont.resume() }
                    self.connection.stateUpdateHandler = self.idleStateHandler
                case .failed(let error):
                    if !resumed { resumed = true; cont.resume(throwing: error) }
                case .cancelled:
                    if !resumed { resumed = true; cont.resume(throwing: StreamClosedError()) }
                default:
                    break
                }
            }
            connection.start(queue: queue)
        }
    }

    /// For an inbound connection already handed to us by NWListener: just start.
    func startInbound() {
        connection.stateUpdateHandler = idleStateHandler
        connection.start(queue: queue)
    }

    private func idleStateHandler(_ state: NWConnection.State) {
        switch state {
        case .failed, .cancelled:
            eof = true
        default:
            break
        }
    }

    // MARK: - Reads

    private func receiveChunk() async throws -> Data? {
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Data?, Error>) in
            connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { data, _, isComplete, error in
                if let error = error {
                    cont.resume(throwing: error)
                    return
                }
                if let data = data, !data.isEmpty {
                    cont.resume(returning: data)
                    return
                }
                if isComplete {
                    cont.resume(returning: nil) // EOF
                    return
                }
                cont.resume(returning: Data()) // spurious empty; caller loops
            }
        }
    }

    /// Return up to `maxLen` bytes; empty Data signals EOF.
    func read(_ maxLen: Int) async throws -> Data {
        if !buffer.isEmpty {
            let n = min(maxLen, buffer.count)
            let out = buffer.prefix(n)
            buffer.removeFirst(n)
            return Data(out)
        }
        if eof { return Data() }
        while true {
            guard let chunk = try await receiveChunk() else { eof = true; return Data() }
            if chunk.isEmpty { continue }
            if chunk.count <= maxLen { return chunk }
            let out = chunk.prefix(maxLen)
            buffer.append(chunk.suffix(from: chunk.startIndex + maxLen))
            return Data(out)
        }
    }

    func readExactly(_ n: Int) async throws -> Data {
        while buffer.count < n {
            if eof { throw IncompleteReadError() }
            guard let chunk = try await receiveChunk() else { eof = true; throw IncompleteReadError() }
            buffer.append(chunk)
        }
        let out = Data(buffer.prefix(n))
        buffer.removeFirst(n)
        return out
    }

    /// Read a line terminated by `\n` (inclusive). Returns nil at EOF with no data.
    func readLine(maxLength: Int = 16384) async throws -> Data? {
        while true {
            if let nlIndex = buffer.firstIndex(of: 0x0A) {
                let count = buffer.distance(from: buffer.startIndex, to: nlIndex) + 1
                let line = Data(buffer.prefix(count))
                buffer.removeFirst(count)
                return line
            }
            if eof {
                if buffer.isEmpty { return nil }
                let line = Data(buffer)
                buffer.removeAll()
                return line
            }
            if buffer.count > maxLength {
                let line = Data(buffer)
                buffer.removeAll()
                return line
            }
            guard let chunk = try await receiveChunk() else { eof = true; continue }
            buffer.append(chunk)
        }
    }

    // MARK: - Writes

    func write(_ data: Data) async throws {
        if data.isEmpty { return }
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            connection.send(content: data, completion: .contentProcessed { error in
                if let error = error {
                    cont.resume(throwing: error)
                } else {
                    cont.resume()
                }
            })
        }
    }

    func close() {
        connection.cancel()
    }
}
