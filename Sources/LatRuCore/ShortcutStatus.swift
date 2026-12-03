import Foundation

public enum ShortcutStatus: String {
    case waitingForPermission
    case unavailable
    case ready

    public static let agentLabel = "org.latru.inputmethod.LatRu.Shortcut"
    public static let file = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/Tolk/shortcut-status")

    public static func current() -> Self? {
        guard let value = try? String(contentsOf: file, encoding: .utf8) else { return nil }
        return Self(rawValue: value)
    }

    public func save() throws {
        try FileManager.default.createDirectory(at: Self.file.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        try rawValue.write(to: Self.file, atomically: true, encoding: .utf8)
    }
}
