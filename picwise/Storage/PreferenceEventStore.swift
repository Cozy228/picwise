import Foundation

nonisolated struct PreferenceEvent: Codable, Equatable, Identifiable, Sendable {
    var id: UUID
    let sessionID: UUID
    let groupID: UUID
    let winnerAssetID: UUID
    let loserAssetID: UUID
    let eventType: PreferenceEventType
    let createdAt: Date

    init(
        id: UUID = UUID(),
        sessionID: UUID,
        groupID: UUID,
        winnerAssetID: UUID,
        loserAssetID: UUID,
        eventType: PreferenceEventType,
        createdAt: Date
    ) {
        self.id = id
        self.sessionID = sessionID
        self.groupID = groupID
        self.winnerAssetID = winnerAssetID
        self.loserAssetID = loserAssetID
        self.eventType = eventType
        self.createdAt = createdAt
    }
}

nonisolated enum PreferenceEventType: String, Codable, Equatable, Sendable {
    case setBest
    case markBackup
    case markIgnore
}

actor PreferenceEventStore {
    private let directory: URL
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(directory: URL) {
        self.directory = directory
    }

    func append(event: PreferenceEvent) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var events = try loadEvents(sessionID: event.sessionID)
        events.append(event)
        let data = try encoder.encode(events)
        try data.write(to: fileURL(for: event.sessionID), options: .atomic)
    }

    func loadEvents(sessionID: UUID) throws -> [PreferenceEvent] {
        let url = fileURL(for: sessionID)
        guard FileManager.default.fileExists(atPath: url.path) else { return [] }
        return try decoder.decode([PreferenceEvent].self, from: Data(contentsOf: url))
    }

    private func fileURL(for sessionID: UUID) -> URL {
        directory.appending(path: "preferences-\(sessionID.uuidString).json")
    }
}
