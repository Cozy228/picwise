import Testing
import Foundation
@testable import picwise

struct SessionStoreTests {
    @Test func savesAndLoadsSessionResult() async throws {
        let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
        let store = SessionStore(directory: directory)
        let session = PickSession(
            id: UUID(),
            createdAt: Date(timeIntervalSince1970: 0),
            status: .completed,
            assetIDs: [UUID()]
        )

        try await store.save(session: session)
        let loaded = try await store.loadSession(id: session.id)

        #expect(loaded == session)
    }

    @Test func savesAndLoadsResultSnapshot() async throws {
        let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
        let store = SessionStore(directory: directory)
        let sessionID = UUID()
        let assetID = UUID()
        let snapshot = PickResultSnapshot(
            session: PickSession(
                id: sessionID,
                createdAt: Date(timeIntervalSince1970: 0),
                status: .completed,
                assetIDs: [assetID]
            ),
            assets: [
                PickAsset(
                    id: assetID,
                    sourceIdentifier: "asset",
                    originalFilename: "asset.jpg",
                    width: 100,
                    height: 100,
                    creationDate: Date(timeIntervalSince1970: 1)
                )
            ],
            features: [
                PhotoFeature(
                    assetID: assetID,
                    blurScore: 0.8,
                    exposureScore: 0.7,
                    contrastScore: 0.4,
                    faceCount: 0,
                    faceQuality: nil,
                    eyeOpenScore: nil,
                    faceSharpness: nil,
                    compositionScore: nil,
                    featurePrintData: Data("feature".utf8),
                    createdAt: Date(timeIntervalSince1970: 2)
                )
            ],
            groups: [
                RankedGroup(
                    id: UUID(),
                    group: PhotoGroup(id: UUID(), assetIDs: [assetID], groupType: .single),
                    assets: [
                        RankedAsset(assetID: assetID, score: 0.75, decision: .single, reasonCodes: [])
                    ]
                )
            ],
            failedAssetIDs: []
        )

        try await store.saveResult(snapshot)
        let loaded = try await store.loadResult(sessionID: sessionID)

        #expect(loaded == snapshot)
    }

    @Test func loadsLatestSavedResultSnapshot() async throws {
        let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
        let store = SessionStore(directory: directory)
        let old = snapshot(createdAt: Date(timeIntervalSince1970: 0))
        let latest = snapshot(createdAt: Date(timeIntervalSince1970: 1))

        try await store.saveResult(old)
        try await store.saveResult(latest)

        #expect(try await store.loadLatestResult() == latest)
    }

    @Test func clearRemovesStoredSessions() async throws {
        let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
        let store = SessionStore(directory: directory)
        let session = PickSession(
            id: UUID(),
            createdAt: Date(timeIntervalSince1970: 0),
            status: .completed,
            assetIDs: []
        )
        try await store.save(session: session)

        try await CacheStore(directory: directory).clearAll()

        #expect(try await store.loadSession(id: session.id) == nil)
    }

    private func snapshot(createdAt: Date) -> PickResultSnapshot {
        let assetID = UUID()
        return PickResultSnapshot(
            session: PickSession(
                id: UUID(),
                createdAt: createdAt,
                status: .completed,
                assetIDs: [assetID]
            ),
            assets: [
                PickAsset(
                    id: assetID,
                    sourceIdentifier: nil,
                    originalFilename: nil,
                    width: 100,
                    height: 100,
                    creationDate: nil
                )
            ],
            features: [],
            groups: [
                RankedGroup(
                    id: UUID(),
                    group: PhotoGroup(id: UUID(), assetIDs: [assetID], groupType: .single),
                    assets: [RankedAsset(assetID: assetID, score: 0.8, decision: .single, reasonCodes: [])]
                )
            ],
            failedAssetIDs: []
        )
    }
}
