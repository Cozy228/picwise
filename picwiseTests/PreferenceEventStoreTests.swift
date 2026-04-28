import Testing
import Foundation
@testable import picwise

struct PreferenceEventStoreTests {
    @Test func appendsAndLoadsEventsForSession() async throws {
        let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
        let store = PreferenceEventStore(directory: directory)
        let sessionID = UUID()
        let event = PreferenceEvent(
            sessionID: sessionID,
            groupID: UUID(),
            winnerAssetID: UUID(),
            loserAssetID: UUID(),
            eventType: .setBest,
            createdAt: Date(timeIntervalSince1970: 0)
        )

        try await store.append(event: event)
        let events = try await store.loadEvents(sessionID: sessionID)

        #expect(events == [event])
    }
}
