import Foundation

actor SessionStore {
    private let directory: URL
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(directory: URL) {
        self.directory = directory
    }

    func save(session: PickSession) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let data = try encoder.encode(session)
        try data.write(to: fileURL(for: session.id), options: .atomic)
    }

    func saveResult(_ snapshot: PickResultSnapshot) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let data = try encoder.encode(snapshot)
        try data.write(to: resultFileURL(for: snapshot.session.id), options: .atomic)
    }

    func loadSession(id: UUID) throws -> PickSession? {
        let url = fileURL(for: id)
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        return try decoder.decode(PickSession.self, from: Data(contentsOf: url))
    }

    func loadResult(sessionID: UUID) throws -> PickResultSnapshot? {
        let url = resultFileURL(for: sessionID)
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        return try decoder.decode(PickResultSnapshot.self, from: Data(contentsOf: url))
    }

    func loadLatestResult() throws -> PickResultSnapshot? {
        guard FileManager.default.fileExists(atPath: directory.path) else { return nil }
        let urls = try FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: nil
        )
        .filter { url in
            url.lastPathComponent.hasPrefix("result-") && url.pathExtension == "json"
        }
        let snapshots = try urls.map { url in
            try decoder.decode(PickResultSnapshot.self, from: Data(contentsOf: url))
        }
        return snapshots.max { lhs, rhs in
            lhs.session.createdAt < rhs.session.createdAt
        }
    }

    private func fileURL(for id: UUID) -> URL {
        directory.appending(path: "\(id.uuidString).json")
    }

    private func resultFileURL(for id: UUID) -> URL {
        directory.appending(path: "result-\(id.uuidString).json")
    }
}
