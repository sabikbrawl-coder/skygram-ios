import Foundation
import os

/// Lightweight logging shim. Uses the unified logging system so output is
/// visible in Console.app / `log stream` for both the app and the extension.
public enum Log {
    private static let logger = Logger(subsystem: "com.ridiccur.tgwsproxy", category: "proxy")

    public static func info(_ message: @autoclosure () -> String) {
        let text = message()
        logger.info("\(text, privacy: .private)")
    }

    public static func debug(_ message: @autoclosure () -> String) {
        let text = message()
        logger.debug("\(text, privacy: .private)")
    }

    public static func warn(_ message: @autoclosure () -> String) {
        let text = message()
        logger.warning("\(text, privacy: .private)")
    }

    public static func error(_ message: @autoclosure () -> String) {
        let text = message()
        logger.error("\(text, privacy: .private)")
    }
}
