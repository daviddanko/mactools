import os

public enum Log {
    public static let subsystem = "io.github.daviddanko.mactools"

    public static func logger(_ category: String) -> Logger {
        Logger(subsystem: subsystem, category: category)
    }
}
