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

    @Test @MainActor func keepListCanReturnToGroupsAndStartNewPick() {
        let assetID = UUID()
        let groupID = UUID()
        let model = AppModel()
        model.finishAnalysis(groups: [
            RankedGroup(
                id: groupID,
                group: PhotoGroup(id: groupID, assetIDs: [assetID], groupType: .single),
                assets: [
                    RankedAsset(assetID: assetID, score: 0.8, decision: .single, reasonCodes: [])
                ]
            )
        ])

        model.showKeepList()
        #expect(model.screen == .keepList)

        model.backToGroups()
        #expect(model.screen == .groups)

        model.showKeepList()
        model.startNewPick()

        #expect(model.screen == .home)
        #expect(model.rankedGroups.isEmpty)
        #expect(model.keepSummary.keepAssetIDs.isEmpty)
    }

    @Test @MainActor func cancelAnalysisClearsTemporaryState() async throws {
        let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
        let model = AppModel(
            analysisPipeline: AnalysisPipeline(analyzers: .stub()),
            sessionStore: SessionStore(directory: directory.appending(path: "sessions")),
            preferenceEventStore: PreferenceEventStore(directory: directory.appending(path: "preferences")),
            cacheStore: CacheStore(directory: directory)
        )
        let imageData = try SyntheticImageFactory.jpegData(width: 80, height: 80, color: .red)
        let photos = (0..<10).map { index in
            SelectedPhotoLoadResult(
                id: UUID(),
                filename: "\(index).jpg",
                data: imageData,
                errorDescription: nil
            )
        }
        try await model.analyzeLoadedPhotos(photos)

        model.cancelAnalysis()

        #expect(model.currentSessionID == nil)
        #expect(model.thumbnailDataByAssetID.isEmpty)
        #expect(model.reviewImageDataByAssetID.isEmpty)
        #expect(model.latestThumbnailData == nil)
        #expect(model.selectionWarning == nil)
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

    @Test @MainActor func aboveRecommendedSelectionRequiresConfirmation() {
        let model = AppModel()

        model.validateSelection(count: 81)

        #expect(model.selectionWarning == .tooManyRecommended(maximum: 80))
        #expect(model.screen == .home)
    }

    @Test @MainActor func confirmedAboveRecommendedSelectionStartsAnalysis() {
        let model = AppModel()

        model.validateSelection(count: 81, allowAboveRecommended: true)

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

    @Test @MainActor func setBestUpdatesVisibleRankedGroup() async throws {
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

        let updatedGroup = try #require(model.rankedGroups.first)
        #expect(updatedGroup.assets.first?.assetID == newBest)
        #expect(updatedGroup.assets.first?.decision == .keep)
        #expect(updatedGroup.assets.first { $0.assetID == oldBest }?.decision == .ignore)
    }

    @Test @MainActor func loadedPhotosDriveAnalysisAndProgress() async throws {
        let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
        let model = AppModel(
            analysisPipeline: AnalysisPipeline(analyzers: .stub()),
            sessionStore: SessionStore(directory: directory.appending(path: "sessions")),
            preferenceEventStore: PreferenceEventStore(directory: directory.appending(path: "preferences")),
            cacheStore: CacheStore(directory: directory)
        )
        let imageData = try SyntheticImageFactory.jpegData(width: 80, height: 80, color: .red)
        let photos = (0..<10).map { index in
            SelectedPhotoLoadResult(
                id: UUID(),
                filename: "\(index).jpg",
                data: imageData,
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

    @Test @MainActor func loadedPhotoFailuresDoNotInvalidateOriginalSelection() async throws {
        let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
        let sessionStore = SessionStore(directory: directory.appending(path: "sessions"))
        let model = AppModel(
            analysisPipeline: AnalysisPipeline(analyzers: .stub()),
            sessionStore: sessionStore,
            preferenceEventStore: PreferenceEventStore(directory: directory.appending(path: "preferences")),
            cacheStore: CacheStore(directory: directory)
        )
        let imageData = try SyntheticImageFactory.jpegData(width: 80, height: 80, color: .red)
        var photos = (0..<9).map { index in
            SelectedPhotoLoadResult(
                id: UUID(),
                filename: "\(index).jpg",
                data: imageData,
                errorDescription: nil
            )
        }
        let failedID = UUID()
        photos.append(SelectedPhotoLoadResult(
            id: failedID,
            filename: "failed.jpg",
            data: nil,
            errorDescription: "No data returned."
        ))

        try await model.analyzeLoadedPhotos(photos)

        #expect(model.screen == .groups)
        #expect(model.thumbnailDataByAssetID.count == 9)
        #expect(model.failedPhotoCount == 1)
        #expect(model.selectionWarning == nil)
        let sessionID = try #require(model.currentSessionID)
        let snapshot = try #require(try await sessionStore.loadResult(sessionID: sessionID))
        #expect(snapshot.assets.count == 9)
        #expect(snapshot.failedAssetIDs == [failedID])
    }

    @Test @MainActor func analysisFailuresAreReportedToModel() async throws {
        let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
        let sessionStore = SessionStore(directory: directory.appending(path: "sessions"))
        let model = AppModel(
            analysisPipeline: AnalysisPipeline(analyzers: AnalysisDependencies(
                basicQualityAnalyzer: FailingFirstBasicQualityAnalyzer(),
            faceAnalyzer: NeutralFaceAnalyzer(),
                featurePrintExtractor: StubFeaturePrintExtractor(),
                rankingEngine: RankingEngine()
            )),
            sessionStore: sessionStore,
            preferenceEventStore: PreferenceEventStore(directory: directory.appending(path: "preferences")),
            cacheStore: CacheStore(directory: directory)
        )
        let imageData = try SyntheticImageFactory.jpegData(width: 80, height: 80, color: .red)
        let photos = (0..<10).map { index in
            SelectedPhotoLoadResult(
                id: UUID(),
                filename: "\(index).jpg",
                data: imageData,
                errorDescription: nil
            )
        }

        try await model.analyzeLoadedPhotos(photos)

        #expect(model.screen == .groups)
        #expect(model.failedPhotoCount == 1)
        #expect(model.rankedGroups.flatMap { $0.group.assetIDs }.count == 9)
        let sessionID = try #require(model.currentSessionID)
        let snapshot = try #require(try await sessionStore.loadResult(sessionID: sessionID))
        #expect(snapshot.failedAssetIDs == [photos[0].id])
    }

    @Test @MainActor func loadedPhotosPassDownsampledAnalysisDataToPipeline() async throws {
        let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
        let analyzer = RecordingBasicQualityAnalyzer()
        let model = AppModel(
            analysisPipeline: AnalysisPipeline(analyzers: AnalysisDependencies(
                basicQualityAnalyzer: analyzer,
                faceAnalyzer: NeutralFaceAnalyzer(),
                featurePrintExtractor: StubFeaturePrintExtractor(),
                rankingEngine: RankingEngine()
            )),
            sessionStore: SessionStore(directory: directory.appending(path: "sessions")),
            preferenceEventStore: PreferenceEventStore(directory: directory.appending(path: "preferences")),
            cacheStore: CacheStore(directory: directory)
        )
        let originalData = try SyntheticImageFactory.jpegData(width: 1600, height: 1200, color: .red)
        let photos = (0..<10).map { index in
            SelectedPhotoLoadResult(
                id: UUID(),
                filename: "\(index).jpg",
                data: originalData,
                errorDescription: nil
            )
        }

        try await model.analyzeLoadedPhotos(photos)

        let analyzedLongestSides = await analyzer.analyzedLongestSides
        #expect(analyzedLongestSides.count == 10)
        #expect(analyzedLongestSides.allSatisfy { $0 <= 1024 })
        let reviewData = try #require(model.reviewImageDataByAssetID[photos[0].id])
        let reviewImage = try #require(UIImage(data: reviewData))
        #expect(max(reviewImage.size.width, reviewImage.size.height) > 256)
    }

    @Test @MainActor func loadedPhotoCreationDatesControlGrouping() async throws {
        let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
        let imageData = try SyntheticImageFactory.jpegData(width: 80, height: 80, color: .blue)
        let ids = (0..<10).map { _ in UUID() }
        let dates = [
            0, 1, 100, 200, 300,
            400, 500, 600, 700, 800
        ].map { Date(timeIntervalSince1970: TimeInterval($0)) }
        var distances: [FeatureDistanceKey: Float] = [:]
        for index in ids.indices.dropLast() {
            distances[FeatureDistanceKey(ids[index], ids[index + 1])] = 0.1
        }
        let model = AppModel(
            analysisPipeline: AnalysisPipeline(analyzers: .stub(
                featurePrintExtractor: StubFeaturePrintExtractor(distances: distances)
            )),
            sessionStore: SessionStore(directory: directory.appending(path: "sessions")),
            preferenceEventStore: PreferenceEventStore(directory: directory.appending(path: "preferences")),
            cacheStore: CacheStore(directory: directory)
        )
        let photos = ids.indices.map { index in
            SelectedPhotoLoadResult(
                id: ids[index],
                filename: "\(index).jpg",
                data: imageData,
                errorDescription: nil,
                creationDate: dates[index]
            )
        }

        try await model.analyzeLoadedPhotos(photos)

        #expect(model.rankedGroups.map { $0.group.assetIDs } == [
            [ids[0], ids[1]],
            [ids[2]],
            [ids[3]],
            [ids[4]],
            [ids[5]],
            [ids[6]],
            [ids[7]],
            [ids[8]],
            [ids[9]]
        ])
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
        let imageData = try SyntheticImageFactory.jpegData(width: 80, height: 80, color: .red)
        let photos = (0..<10).map { index in
            SelectedPhotoLoadResult(
                id: UUID(),
                filename: "\(index).jpg",
                data: imageData,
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

    @Test @MainActor func loadedPhotosPersistResultSnapshot() async throws {
        let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
        let sessionStore = SessionStore(directory: directory.appending(path: "sessions"))
        let model = AppModel(
            analysisPipeline: AnalysisPipeline(analyzers: .stub()),
            sessionStore: sessionStore,
            preferenceEventStore: PreferenceEventStore(directory: directory.appending(path: "preferences")),
            cacheStore: CacheStore(directory: directory)
        )
        let imageData = try SyntheticImageFactory.jpegData(width: 80, height: 80, color: .red)
        let photos = (0..<10).map { index in
            SelectedPhotoLoadResult(
                id: UUID(),
                filename: "\(index).jpg",
                data: imageData,
                errorDescription: nil
            )
        }

        try await model.analyzeLoadedPhotos(photos)

        let sessionID = try #require(model.currentSessionID)
        let snapshot = try #require(try await sessionStore.loadResult(sessionID: sessionID))
        #expect(snapshot.session.status == .completed)
        #expect(snapshot.assets.count == 10)
        #expect(snapshot.features.count == 10)
        #expect(snapshot.groups == model.rankedGroups)
        #expect(snapshot.failedAssetIDs == [])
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
        #expect(events[0].winnerAssetID == backup)
        #expect(events[1].winnerAssetID == keep)
        #expect(events[1].loserAssetID == ignored)
    }
}

private actor RecordingBasicQualityAnalyzer: BasicQualityAnalyzing {
    private var longestSides: [Double] = []

    var analyzedLongestSides: [Double] {
        longestSides
    }

    func analyze(imageData: Data) async throws -> BasicQuality {
        if let image = UIImage(data: imageData) {
            longestSides.append(max(image.size.width, image.size.height))
        }
        return BasicQuality(
            blurScore: 0.8,
            exposureScore: 0.8,
            contrastScore: 0.5,
            overexposedRatio: 0,
            underexposedRatio: 0
        )
    }
}

private struct NeutralFaceAnalyzer: FaceAnalyzing {
    func analyzeFace(imageData: Data) async -> FaceFeature {
        FaceFeature(faceCount: 0, faceQuality: nil, eyeOpenScore: nil, compositionScore: nil)
    }
}

private actor FailingFirstBasicQualityAnalyzer: BasicQualityAnalyzing {
    private var shouldFail = true

    func analyze(imageData: Data) async throws -> BasicQuality {
        if shouldFail {
            shouldFail = false
            throw BasicQualityAnalyzerError.invalidImageData
        }
        return BasicQuality(
            blurScore: 0.8,
            exposureScore: 0.8,
            contrastScore: 0.5,
            overexposedRatio: 0,
            underexposedRatio: 0
        )
    }
}
