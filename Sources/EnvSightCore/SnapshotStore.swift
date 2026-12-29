import Foundation

public enum SnapshotStore {
    public static func appSupportDirectory() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support")
        return base.appendingPathComponent("EnvSight", isDirectory: true)
    }

    public static func defaultSnapshotURL() -> URL {
        appSupportDirectory().appendingPathComponent("snapshot.json")
    }

    private static func makeEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }

    private static func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    public static func save(_ snapshot: ScanSnapshot, to url: URL = defaultSnapshotURL()) throws {
        let directory = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let data = try makeEncoder().encode(snapshot)
        try data.write(to: url, options: .atomic)
    }

    public static func load(from url: URL = defaultSnapshotURL()) -> ScanSnapshot? {
        guard let data = try? Data(contentsOf: url),
              let snapshot = try? makeDecoder().decode(ScanSnapshot.self, from: data),
              snapshot.schemaVersion == ScanSnapshot.currentSchemaVersion else {
            return nil
        }
        return snapshot
    }
}
