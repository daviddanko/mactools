import Foundation
import Imaging

public enum SaveName {
    public static func make(date: Date, timeZone: TimeZone = .current) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        formatter.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"
        return "MacTools " + formatter.string(from: date)
    }

    public static func renamed(_ name: String, to format: ImageFormat) -> String {
        let known: Set<String> = ["png", "jpg", "jpeg"]
        if let dot = name.lastIndex(of: "."), known.contains(name[name.index(after: dot)...].lowercased()) {
            return String(name[..<dot]) + "." + format.fileExtension
        }
        return name + "." + format.fileExtension
    }
}
