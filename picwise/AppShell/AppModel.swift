import Foundation
import Observation
@preconcurrency import PhotosUI
import SwiftUI
import UIKit

@Observable
@MainActor
final class AppModel {
    enum Screen: Equatable {
        case home
        case analyzing
        case groups
        case keepList
    }

    private(set) var screen: Screen = .home
    private(set) var progress = AnalysisProgress(processedCount: 0, totalCount: 0, message: "")
    private(set) var rankedGroups: [RankedGroup] = []
    private(set) var overrides: [PickResultOverride] = []
    private(set) var thumbnailDataByAssetID: [UUID: Data] = [:]
    private(set) var reviewImageDataByAssetID: [UUID: Data] = [:]
    private(set) var latestThumbnailData: Data?
    private(set) var currentSessionID: UUID?
    private(set) var failedPhotoCount = 0
    private(set) var canResumeLastResult = false
    private(set) var analysisErrorMessage: String?
    var selectionWarning: SelectionValidationResult?
    private let selectedPhotoLoader: any SelectedPhotoLoading
    private let analysisPipeline: AnalysisPipeline
    private let sessionStore: SessionStore
    private let preferenceEventStore: PreferenceEventStore
    private let cacheStore: CacheStore
    private let imageDownsampler = ImageDownsampler()
    private var analysisTask: Task<Void, Never>?
    private var baseRankedGroups: [RankedGroup] = []
    private var failedAssetIDs: [UUID] = []
    private var currentResultSnapshot: PickResultSnapshot?

    var keepSummary: PickResultSummary {
        PickResultProjection.project(groups: baseRankedGroups, overrides: overrides)
    }

    init(
        selectedPhotoLoader: (any SelectedPhotoLoading)? = nil,
        analysisPipeline: AnalysisPipeline = AnalysisPipeline(analyzers: .live()),
        sessionStore: SessionStore? = nil,
        preferenceEventStore: PreferenceEventStore? = nil,
        cacheStore: CacheStore? = nil
    ) {
        let directory = Self.defaultStorageDirectory
        self.selectedPhotoLoader = selectedPhotoLoader ?? SelectedPhotoLoader()
        self.analysisPipeline = analysisPipeline
        self.sessionStore = sessionStore ?? SessionStore(directory: directory.appending(path: "sessions"))
        self.preferenceEventStore = preferenceEventStore ?? PreferenceEventStore(directory: directory.appending(path: "preferences"))
        self.cacheStore = cacheStore ?? CacheStore(directory: directory)
    }

    func startAnalyzing() {
        screen = .analyzing
    }

    func validateSelection(count: Int, allowAboveRecommended: Bool = false) {
        let result = SelectionPolicy().validateSelection(count: count)
        switch result {
        case .accepted:
            selectionWarning = nil
            analysisErrorMessage = nil
            startAnalyzing()
        case .tooFew:
            selectionWarning = result
            screen = .home
        case .tooManyRecommended:
            if allowAboveRecommended {
                selectionWarning = nil
                analysisErrorMessage = nil
                startAnalyzing()
            } else {
                selectionWarning = result
                screen = .home
            }
        }
    }

    func analyzeSelectedItems(_ items: [PhotosPickerItem], allowAboveRecommended: Bool = false) {
        analysisTask?.cancel()
        guard !items.isEmpty else {
            selectionWarning = nil
            analysisErrorMessage = nil
            return
        }
        validateSelection(count: items.count, allowAboveRecommended: allowAboveRecommended)
        guard screen == .analyzing else { return }

        let sessionID = UUID()
        currentSessionID = sessionID
        failedPhotoCount = 0
        failedAssetIDs = []
        progress = AnalysisProgress(
            processedCount: 0,
            totalCount: items.count,
            message: "Loading photos..."
        )

        analysisTask = Task { [weak self] in
            guard let self else { return }
            var preparedPhotos: [PreparedPhoto] = []
            do {
                try await selectedPhotoLoader.load(items: items) { result in
                    try Task.checkCancellation()
                    guard let preparedPhoto = try await self.preparePhoto(result) else {
                        self.failedAssetIDs.append(result.id)
                        self.failedPhotoCount = self.failedAssetIDs.count
                        return
                    }
                    preparedPhotos.append(preparedPhoto)
                    self.latestThumbnailData = preparedPhoto.thumbnailData
                    self.progress = AnalysisProgress(
                        processedCount: preparedPhotos.count,
                        totalCount: items.count,
                        message: "Loading photos..."
                    )
                }
                try Task.checkCancellation()
                try await analyzePreparedPhotos(
                    preparedPhotos,
                    sessionID: sessionID,
                    selectedCount: items.count,
                    allowAboveRecommended: allowAboveRecommended
                )
            } catch is CancellationError {
                cancelAnalysis()
            } catch {
                reportAnalysisFailure(totalCount: items.count)
            }
        }
    }

    func analyzeLoadedPhotos(
        _ loadedPhotos: [SelectedPhotoLoadResult],
        sessionID: UUID = UUID(),
        allowAboveRecommended: Bool = false
    ) async throws {
        failedPhotoCount = 0
        failedAssetIDs = []
        do {
            validateSelection(count: loadedPhotos.count, allowAboveRecommended: allowAboveRecommended)
            guard screen == .analyzing else { return }

            let preparedPhotos = try await preparePhotos(from: loadedPhotos)
            try await analyzePreparedPhotos(
                preparedPhotos,
                sessionID: sessionID,
                selectedCount: loadedPhotos.count,
                allowAboveRecommended: allowAboveRecommended
            )
        } catch is CancellationError {
            cancelAnalysis()
            throw CancellationError()
        } catch {
            reportAnalysisFailure(totalCount: loadedPhotos.count)
            throw error
        }
    }

    private func analyzePreparedPhotos(
        _ preparedPhotos: [PreparedPhoto],
        sessionID: UUID,
        selectedCount: Int,
        allowAboveRecommended: Bool
    ) async throws {
        validateSelection(count: selectedCount, allowAboveRecommended: allowAboveRecommended)
        guard screen == .analyzing else { return }

        currentSessionID = sessionID
        let assets = preparedPhotos.map(\.asset)
        let imageDataByAssetID = Dictionary(uniqueKeysWithValues: preparedPhotos.map { photo in
            (photo.asset.id, photo.analysisData)
        })
        thumbnailDataByAssetID = Dictionary(uniqueKeysWithValues: preparedPhotos.map { photo in
            (photo.asset.id, photo.thumbnailData)
        })
        latestThumbnailData = preparedPhotos.last?.thumbnailData
        reviewImageDataByAssetID = Dictionary(uniqueKeysWithValues: preparedPhotos.map { photo in
            (photo.asset.id, photo.reviewData)
        })

        let createdAt = Date()
        let analyzingSession = PickSession(
            id: sessionID,
            createdAt: createdAt,
            status: .analyzing,
            assetIDs: assets.map(\.id)
        )
        try await sessionStore.save(session: analyzingSession)

        let output = try await analysisPipeline.analyze(
            assets: assets,
            imageDataByAssetID: imageDataByAssetID
        ) { [weak self] progress in
            self?.progress = progress
        }
        let snapshotFailedAssetIDs = failedAssetIDs + output.failedAssetIDs
        failedPhotoCount = snapshotFailedAssetIDs.count

        let completedSession = PickSession(
            id: sessionID,
            createdAt: createdAt,
            status: .completed,
            assetIDs: assets.map(\.id)
        )
        try await sessionStore.save(session: completedSession)
        let snapshot = PickResultSnapshot(
            session: completedSession,
            assets: assets,
            features: output.features,
            groups: output.groups,
            failedAssetIDs: snapshotFailedAssetIDs
        )
        try await sessionStore.saveResult(snapshot)
        try await cacheStore.saveImages(
            sessionID: sessionID,
            thumbnailDataByAssetID: thumbnailDataByAssetID,
            reviewImageDataByAssetID: reviewImageDataByAssetID
        )
        finishAnalysis(snapshot: snapshot)
    }

    func finishAnalysis(groups: [RankedGroup], sessionID: UUID? = nil) {
        baseRankedGroups = groups
        rankedGroups = groups
        overrides = []
        currentResultSnapshot = nil
        if let sessionID {
            currentSessionID = sessionID
        }
        analysisErrorMessage = nil
        screen = .groups
    }

    private func finishAnalysis(snapshot: PickResultSnapshot) {
        baseRankedGroups = snapshot.groups
        rankedGroups = snapshot.groups
        overrides = []
        currentResultSnapshot = snapshot
        currentSessionID = snapshot.session.id
        failedAssetIDs = snapshot.failedAssetIDs
        failedPhotoCount = snapshot.failedAssetIDs.count
        canResumeLastResult = true
        analysisErrorMessage = nil
        screen = .groups
    }

    func setBest(assetID: UUID, inGroupID groupID: UUID) async {
        let previousGroups = rankedGroups
        overrides.removeAll { override in
            if case .setBest(let existingGroupID, _) = override {
                return existingGroupID == groupID
            }
            return false
        }
        overrides.append(.setBest(groupID: groupID, assetID: assetID))
        refreshProjectedGroups()
        try? await persistPreferenceEvent(
            groupID: groupID,
            assetID: assetID,
            eventType: .setBest,
            previousGroups: previousGroups
        )
        try? await persistProjectedResultSnapshot()
    }

    func markBackup(assetID: UUID, inGroupID groupID: UUID) async {
        let previousGroups = rankedGroups
        overrides.removeAll { override in
            if case .markBackup(let existingGroupID, _) = override {
                return existingGroupID == groupID
            }
            return false
        }
        overrides.append(.markBackup(groupID: groupID, assetID: assetID))
        refreshProjectedGroups()
        try? await persistPreferenceEvent(
            groupID: groupID,
            assetID: assetID,
            eventType: .markBackup,
            previousGroups: previousGroups
        )
        try? await persistProjectedResultSnapshot()
    }

    func markIgnore(assetID: UUID, inGroupID groupID: UUID) async {
        let previousGroups = rankedGroups
        overrides.removeAll { override in
            if case .markIgnore(let existingGroupID, let existingAssetID) = override {
                return existingGroupID == groupID && existingAssetID == assetID
            }
            return false
        }
        overrides.append(.markIgnore(groupID: groupID, assetID: assetID))
        refreshProjectedGroups()
        try? await persistPreferenceEvent(
            groupID: groupID,
            assetID: assetID,
            eventType: .markIgnore,
            previousGroups: previousGroups
        )
        try? await persistProjectedResultSnapshot()
    }

    func showKeepList() {
        screen = .keepList
    }

    func clearSelectionWarning() {
        selectionWarning = nil
    }

    func refreshRestorableResultAvailability() async {
        canResumeLastResult = (try? await sessionStore.loadLatestResult()) != nil
    }

    func resumeLastResult() async {
        guard let snapshot = try? await sessionStore.loadLatestResult() else {
            canResumeLastResult = false
            return
        }
        let cachedImages = try? await cacheStore.loadImages(
            sessionID: snapshot.session.id,
            assetIDs: snapshot.session.assetIDs
        )
        thumbnailDataByAssetID = cachedImages?.thumbnailDataByAssetID ?? [:]
        reviewImageDataByAssetID = cachedImages?.reviewImageDataByAssetID ?? [:]
        latestThumbnailData = snapshot.session.assetIDs.reversed().lazy.compactMap { assetID in
            self.thumbnailDataByAssetID[assetID]
        }.first
        selectionWarning = nil
        finishAnalysis(snapshot: snapshot)
    }

    func backToGroups() {
        screen = .groups
    }

    func startNewPick() {
        analysisTask?.cancel()
        analysisTask = nil
        progress = AnalysisProgress(processedCount: 0, totalCount: 0, message: "")
        rankedGroups = []
        baseRankedGroups = []
        overrides = []
        thumbnailDataByAssetID = [:]
        reviewImageDataByAssetID = [:]
        latestThumbnailData = nil
        currentSessionID = nil
        currentResultSnapshot = nil
        failedPhotoCount = 0
        failedAssetIDs = []
        selectionWarning = nil
        analysisErrorMessage = nil
        screen = .home
    }

    func cancelAnalysis() {
        analysisTask?.cancel()
        analysisTask = nil
        progress = AnalysisProgress(processedCount: 0, totalCount: 0, message: "")
        failedPhotoCount = 0
        failedAssetIDs = []
        thumbnailDataByAssetID = [:]
        reviewImageDataByAssetID = [:]
        latestThumbnailData = nil
        currentSessionID = nil
        currentResultSnapshot = nil
        selectionWarning = nil
        analysisErrorMessage = nil
        screen = .home
    }

    func clearLocalData() async throws {
        analysisTask?.cancel()
        analysisTask = nil
        try await cacheStore.clearAll()
        progress = AnalysisProgress(processedCount: 0, totalCount: 0, message: "")
        rankedGroups = []
        baseRankedGroups = []
        overrides = []
        thumbnailDataByAssetID = [:]
        reviewImageDataByAssetID = [:]
        latestThumbnailData = nil
        currentSessionID = nil
        currentResultSnapshot = nil
        failedPhotoCount = 0
        failedAssetIDs = []
        canResumeLastResult = false
        selectionWarning = nil
        analysisErrorMessage = nil
        screen = .home
    }

    private func preparePhotos(from loadedPhotos: [SelectedPhotoLoadResult]) async throws -> [PreparedPhoto] {
        var preparedPhotos: [PreparedPhoto] = []
        for photo in loadedPhotos {
            try Task.checkCancellation()
            guard let preparedPhoto = try await preparePhoto(photo) else {
                failedAssetIDs.append(photo.id)
                failedPhotoCount = failedAssetIDs.count
                continue
            }
            preparedPhotos.append(preparedPhoto)
        }
        return preparedPhotos
    }

    private func preparePhoto(_ result: SelectedPhotoLoadResult) async throws -> PreparedPhoto? {
        guard let data = result.data else { return nil }
        let metadata = ImageMetadataReader.read(from: data)
        guard let analysisData = try await imageDownsampler.downsampleData(
            data: data,
            maxPixelSize: Self.analysisMaxPixelSize
        ) else {
            return nil
        }
        let thumbnailData = try await imageDownsampler.downsampleData(
            data: data,
            maxPixelSize: Self.thumbnailMaxPixelSize
        ) ?? analysisData

        return PreparedPhoto(
            asset: PickAsset(
                id: result.id,
                sourceIdentifier: result.filename,
                originalFilename: result.filename,
                width: metadata.width,
                height: metadata.height,
                creationDate: result.creationDate ?? metadata.creationDate,
                selectionIndex: result.selectionIndex
            ),
            analysisData: analysisData,
            thumbnailData: thumbnailData,
            reviewData: analysisData
        )
    }

    private func persistPreferenceEvent(
        groupID: UUID,
        assetID: UUID,
        eventType: PreferenceEventType,
        previousGroups: [RankedGroup]
    ) async throws {
        guard
            let sessionID = currentSessionID,
            let previousGroup = previousGroups.first(where: { $0.id == groupID }),
            let updatedGroup = rankedGroups.first(where: { $0.id == groupID }),
            let pair = preferencePair(
                assetID: assetID,
                eventType: eventType,
                previousGroup: previousGroup,
                updatedGroup: updatedGroup
            )
        else {
            return
        }

        try await preferenceEventStore.append(event: PreferenceEvent(
            sessionID: sessionID,
            groupID: groupID,
            winnerAssetID: pair.winnerAssetID,
            loserAssetID: pair.loserAssetID,
            eventType: eventType,
            createdAt: Date()
        ))
    }

    private func refreshProjectedGroups() {
        rankedGroups = PickResultProjection.projectGroups(groups: baseRankedGroups, overrides: overrides)
    }

    private func persistProjectedResultSnapshot() async throws {
        guard let snapshot = currentResultSnapshot else { return }
        let updatedSnapshot = PickResultSnapshot(
            session: snapshot.session,
            assets: snapshot.assets,
            features: snapshot.features,
            groups: rankedGroups,
            failedAssetIDs: snapshot.failedAssetIDs
        )
        try await sessionStore.saveResult(updatedSnapshot)
        currentResultSnapshot = updatedSnapshot
        canResumeLastResult = true
    }

    private func reportAnalysisFailure(totalCount: Int) {
        progress = AnalysisProgress(
            processedCount: 0,
            totalCount: totalCount,
            message: "Analysis failed."
        )
        analysisErrorMessage = "Analysis failed. Try selecting fewer photos or different images."
        screen = .home
    }

    private func preferencePair(
        assetID: UUID,
        eventType: PreferenceEventType,
        previousGroup: RankedGroup,
        updatedGroup: RankedGroup
    ) -> (winnerAssetID: UUID, loserAssetID: UUID)? {
        switch eventType {
        case .setBest, .markBackup:
            let previousWinner = recommendedAssetID(in: previousGroup)
            let loserAssetID = previousWinner == assetID ? firstOtherAssetID(in: previousGroup, assetID: assetID) : previousWinner
            guard let loserAssetID else {
                return nil
            }
            return (winnerAssetID: assetID, loserAssetID: loserAssetID)
        case .markIgnore:
            let previousWinner = recommendedAssetID(in: previousGroup)
            let updatedWinner = recommendedAssetID(in: updatedGroup)
            let winnerAssetID = previousWinner == assetID ? updatedWinner : previousWinner
            guard let winnerAssetID, winnerAssetID != assetID else { return nil }
            return (winnerAssetID: winnerAssetID, loserAssetID: assetID)
        }
    }

    private func recommendedAssetID(in group: RankedGroup) -> UUID? {
        group.assets.first { asset in
            asset.decision == .keep || asset.decision == .single
        }?.assetID
    }

    private func firstOtherAssetID(in group: RankedGroup, assetID: UUID) -> UUID? {
        group.assets.first { $0.assetID != assetID }?.assetID
    }

    private static var defaultStorageDirectory: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appending(path: "Picwise")
    }

    private static let thumbnailMaxPixelSize: CGFloat = 256
    private static let analysisMaxPixelSize: CGFloat = 1024
}

private struct PreparedPhoto {
    let asset: PickAsset
    let analysisData: Data
    let thumbnailData: Data
    let reviewData: Data
}
