import Testing
import Foundation
import UIKit
@testable import picwise

struct AppModelTests {
    @Test @MainActor func movesThroughAnalysisFlow() {
        let model = AppModel()
        let group = RankedGroup(
            id: UUID(),
            group: PhotoGroup(id: UUID(), assetIDs: [UUID()], groupType: .single),
            assets: []
        )

        #expect(model.screen == .home)
        model.startAnalyzing()
        #expect(model.screen == .analyzing)
        model.finishAnalysis(groups: [group])
        #expect(model.screen == .groups)
        #expect(model.rankedGroups == [group])
        model.cancelAnalysis()
        #expect(model.screen == .home)
    }

    @Test @MainActor func fewerThanTenSelectedPhotosShowsValidationWarning() {
        let model = AppModel()

        model.validateSelection(count: 9)

        #expect(model.selectionWarning == .tooFew(minimum: 10))
        #expect(model.screen == .home)
    }

    @Test @MainActor func validSelectionStartsAnalysis() {
        let model = AppModel()

        model.validateSelection(count: 10)

        #expect(model.selectionWarning == nil)
        #expect(model.screen == .analyzing)
    }

    @Test @MainActor func setBestUpdatesKeepListProjection() async {
        let oldBest = UUID()
        let newBest = UUID()
        let groupID = UUID()
        let model = AppModel()
        model.finishAnalysis(groups: [
            RankedGroup(
                id: groupID,
                group: PhotoGroup(id: groupID, assetIDs: [oldBest, newBest], groupType: .similar),
                assets: [
                    RankedAsset(assetID: oldBest, score: 0.9, decision: .keep, reasonCodes: []),
                    RankedAsset(assetID: newBest, score: 0.8, decision: .ignore, reasonCodes: [])
                ]
            )
        ])

        await model.setBest(assetID: newBest, inGroupID: groupID)

        #expect(model.keepSummary.keepAssetIDs == [newBest])
    }

    @Test @MainActor func loadedPhotosDriveAnalysisAndProgress() async throws {
        let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
        let model = AppModel(
            analysisPipeline: AnalysisPipeline(analyzers: .stub()),
            sessionStore: SessionStore(directory: directory.appending(path: "sessions")),
            preferenceEventStore: PreferenceEventStore(directory: directory.appending(path: "preferences")),
            cacheStore: CacheStore(directory: directory)
        )
        let photos = (0..<10).map { index in
            SelectedPhotoLoadResult(
                id: UUID(),
                filename: "\(index).jpg",
                data: Data("image-\(index)".utf8),
                errorDescription: nil
            )
        }

        try await model.analyzeLoadedPhotos(photos)

        #expect(model.screen == .groups)
        #expect(model.progress.processedCount == 10)
        #expect(model.progress.totalCount == 10)
        #expect(model.rankedGroups.isEmpty == false)
        #expect(model.thumbnailDataByAssetID.count == 10)
    }

    @Test @MainActor func loadedPhotosStoreDownsampledThumbnailData() async throws {
        let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
        let model = AppModel(
            analysisPipeline: AnalysisPipeline(analyzers: .stub()),
            sessionStore: SessionStore(directory: directory.appending(path: "sessions")),
            preferenceEventStore: PreferenceEventStore(directory: directory.appending(path: "preferences")),
            cacheStore: CacheStore(directory: directory)
        )
        let originalData = try SyntheticImageFactory.jpegData(width: 1200, height: 800, color: .red)
        let photos = (0..<10).map { index in
            SelectedPhotoLoadResult(
                id: UUID(),
                filename: "\(index).jpg",
                data: originalData,
                errorDescription: nil
            )
        }

        try await model.analyzeLoadedPhotos(photos)

        let firstThumbnailData = try #require(model.thumbnailDataByAssetID[photos[0].id])
        let firstThumbnail = try #require(UIImage(data: firstThumbnailData))
        #expect(firstThumbnailData.count < originalData.count)
        #expect(max(firstThumbnail.size.width, firstThumbnail.size.height) <= 256)
    }

    @Test @MainActor func clearLocalDataRemovesPersistedSession() async throws {
        let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
        let sessionStore = SessionStore(directory: directory.appending(path: "sessions"))
        let model = AppModel(
            analysisPipeline: AnalysisPipeline(analyzers: .stub()),
            sessionStore: sessionStore,
            preferenceEventStore: PreferenceEventStore(directory: directory.appending(path: "preferences")),
            cacheStore: CacheStore(directory: directory)
        )
        let photos = (0..<10).map { index in
            SelectedPhotoLoadResult(
                id: UUID(),
                filename: "\(index).jpg",
                data: Data("image-\(index)".utf8),
                errorDescription: nil
            )
        }
        try await model.analyzeLoadedPhotos(photos)
        let sessionID = try #require(model.currentSessionID)
        #expect(try await sessionStore.loadSession(id: sessionID) != nil)

        try await model.clearLocalData()

        #expect(try await sessionStore.loadSession(id: sessionID) == nil)
        #expect(model.screen == .home)
        #expect(model.thumbnailDataByAssetID.isEmpty)
    }

    @Test @MainActor func setBestPersistsPreferenceEvent() async throws {
        let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
        let preferenceStore = PreferenceEventStore(directory: directory.appending(path: "preferences"))
        let oldBest = UUID()
        let newBest = UUID()
        let groupID = UUID()
        let sessionID = UUID()
        let model = AppModel(
            analysisPipeline: AnalysisPipeline(analyzers: .stub()),
            sessionStore: SessionStore(directory: directory.appending(path: "sessions")),
            preferenceEventStore: preferenceStore,
            cacheStore: CacheStore(directory: directory)
        )
        model.finishAnalysis(
            groups: [
                RankedGroup(
                    id: groupID,
                    group: PhotoGroup(id: groupID, assetIDs: [oldBest, newBest], groupType: .similar),
                    assets: [
                        RankedAsset(assetID: oldBest, score: 0.9, decision: .keep, reasonCodes: []),
                        RankedAsset(assetID: newBest, score: 0.8, decision: .ignore, reasonCodes: [])
                    ]
                )
            ],
            sessionID: sessionID
        )

        await model.setBest(assetID: newBest, inGroupID: groupID)

        let events = try await preferenceStore.loadEvents(sessionID: sessionID)
        #expect(events.map(\.eventType) == [.setBest])
        #expect(events.first?.winnerAssetID == newBest)
        #expect(events.first?.loserAssetID == oldBest)
    }

    @Test @MainActor func backupAndIgnorePersistPreferenceEvents() async throws {
        let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
        let preferenceStore = PreferenceEventStore(directory: directory.appending(path: "preferences"))
        let keep = UUID()
        let backup = UUID()
        let ignored = UUID()
        let groupID = UUID()
        let sessionID = UUID()
        let model = AppModel(
            analysisPipeline: AnalysisPipeline(analyzers: .stub()),
            sessionStore: SessionStore(directory: directory.appending(path: "sessions")),
            preferenceEventStore: preferenceStore,
            cacheStore: CacheStore(directory: directory)
        )
        model.finishAnalysis(
            groups: [
                RankedGroup(
                    id: groupID,
                    group: PhotoGroup(id: groupID, assetIDs: [keep, backup, ignored], groupType: .similar),
                    assets: [
                        RankedAsset(assetID: keep, score: 0.9, decision: .keep, reasonCodes: []),
                        RankedAsset(assetID: backup, score: 0.8, decision: .ignore, reasonCodes: []),
                        RankedAsset(assetID: ignored, score: 0.7, decision: .backup, reasonCodes: [])
                    ]
                )
            ],
            sessionID: sessionID
        )

        await model.markBackup(assetID: backup, inGroupID: groupID)
        await model.markIgnore(assetID: ignored, inGroupID: groupID)

        let events = try await preferenceStore.loadEvents(sessionID: sessionID)
        #expect(events.map(\.eventType) == [.markBackup, .markIgnore])
        #expect(events.map(\.winnerAssetID) == [backup, ignored])
    }
}
