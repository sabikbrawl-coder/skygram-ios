import Foundation

/// Small counters shared from the extension to the app via the App Group
/// UserDefaults, so the UI can show live throughput / connection counts.
public final class SharedStats {
    public static let shared = SharedStats()

    private let defaults: UserDefaults? = .standard
    private let lock = NSLock()

    // Live counters (extension side).
    private var connectionsActive = 0
    private var connectionsTotal = 0
    private var connectionsWS = 0
    private var connectionsFallback = 0
    private var bytesUp: Int64 = 0
    private var bytesDown: Int64 = 0

    public struct Snapshot: Codable {
        public var connectionsActive = 0
        public var connectionsTotal = 0
        public var connectionsWS = 0
        public var connectionsFallback = 0
        public var bytesUp: Int64 = 0
        public var bytesDown: Int64 = 0
        public var running = false
        public init() {}
    }

    private init() {}

    // MARK: Extension-side mutations

    public func connectionOpened() { lock.lock(); connectionsActive += 1; connectionsTotal += 1; lock.unlock() }
    public func connectionClosed() { lock.lock(); connectionsActive = max(0, connectionsActive - 1); lock.unlock() }
    public func wsEstablished() { lock.lock(); connectionsWS += 1; lock.unlock() }
    public func fallbackUsed() { lock.lock(); connectionsFallback += 1; lock.unlock() }
    public func addUp(_ n: Int) { lock.lock(); bytesUp += Int64(n); lock.unlock() }
    public func addDown(_ n: Int) { lock.lock(); bytesDown += Int64(n); lock.unlock() }

    public func setRunning(_ running: Bool) {
        defaults?.set(running, forKey: "running")
        flush()
    }

    public func reset() {
        lock.lock()
        connectionsActive = 0; connectionsTotal = 0; connectionsWS = 0
        connectionsFallback = 0; bytesUp = 0; bytesDown = 0
        lock.unlock()
        flush()
    }

    /// Persist current counters to the shared defaults (call periodically).
    public func flush() {
        lock.lock()
        var snap = Snapshot()
        snap.connectionsActive = connectionsActive
        snap.connectionsTotal = connectionsTotal
        snap.connectionsWS = connectionsWS
        snap.connectionsFallback = connectionsFallback
        snap.bytesUp = bytesUp
        snap.bytesDown = bytesDown
        lock.unlock()
        snap.running = defaults?.bool(forKey: "running") ?? false
        if let data = try? JSONEncoder().encode(snap) {
            defaults?.set(data, forKey: "stats")
        }
    }

    // MARK: App-side read

    public func snapshot() -> Snapshot {
        guard let data = defaults?.data(forKey: "stats"),
              var snap = try? JSONDecoder().decode(Snapshot.self, from: data) else {
            var s = Snapshot()
            s.running = defaults?.bool(forKey: "running") ?? false
            return s
        }
        snap.running = defaults?.bool(forKey: "running") ?? false
        return snap
    }
}
