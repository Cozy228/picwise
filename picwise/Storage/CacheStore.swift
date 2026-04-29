import Foundation

actor CacheStore {
    private let directory: URL

    init(directory: URL) {
        self.directory = directory
    }

    func saveImages(
        sessionID: UUID,
        thumbnailDataByAssetID: [UUID: Data],
        reviewImageDataByAssetID: [UUID: Data]
    ) throws {
        let directory = imageDirectory(for: sessionID)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        for (assetID, data) in thumbnailDataByAssetID {
            try data.write(to: imageURL(sessionID: sessionID, assetID: assetID, kind: "thumbnail"), options: .atomic)
        }
        for (assetID, data) in reviewImageDataByAssetID {
            try data.write(to: imageURL(sessionID: sessionID, assetID: assetID, kind: "review"), options: .atomic)
        }
    }

    func loadImages(
        sessionID: UUID,
        assetIDs: [UUID]
    ) throws -> CachedResultImages {
        var thumbnailDataByAssetID: [UUID: Data] = [:]
        var reviewImageDataByAssetID: [UUID: Data] = [:]
        for assetID in assetIDs {
            let thumbnailURL = imageURL(sessionID: sessionID, assetID: assetID, kind: "thumbnail")
            if FileManager.default.fileExists(atPath: thumbnailURL.path) {
                thumbnailDataByAssetID[assetID] = try Data(contentsOf: thumbnailURL)
            }
            let reviewURL = imageURL(sessionID: sessionID, assetID: assetID, kind: "review")
            if FileManager.default.fileExists(atPath: reviewURL.path) {
                reviewImageDataByAssetID[assetID] = try Data(contentsOf: reviewURL)
            }
        }
        return CachedResultImages(
            thumbnailDataByAssetID: thumbnailDataByAssetID,
            reviewImageDataByAssetID: reviewImageDataByAssetID
        )
    }

    func clearAll() throws {
        guard FileManager.default.fileExists(atPath: directory.path) else { return }
        try FileManager.default.removeItem(at: directory)
    }

    private func imageDirectory(for sessionID: UUID) -> URL {
        directory.appending(path: "image-cache").appending(path: sessionID.uuidString)
    }

    private func imageURL(sessionID: UUID, assetID: UUID, kind: String) -> URL {
        imageDirectory(for: sessionID).appending(path: "\(kind)-\(assetID.uuidString).jpg")
    }
}

nonisolated struct CachedResultImages: Equatable, Sendable {
    let thumbnailDataByAssetID: [UUID: Data]
    let reviewImageDataByAssetID: [UUID: Data]
}
