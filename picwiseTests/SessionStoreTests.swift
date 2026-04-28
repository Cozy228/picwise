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
}
