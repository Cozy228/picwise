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
    private(set) var currentSessionID: UUID?
    var selectionWarning: SelectionValidationResult?
    private let selectedPhotoLoader: any SelectedPhotoLoading
    private let analysisPipeline: AnalysisPipeline
    private let sessionStore: SessionStore
    private let preferenceEventStore: PreferenceEventStore
    private let cacheStore: CacheStore
    private let imageDownsampler = ImageDownsampler()
    private var analysisTask: Task<Void, Never>?

    var keepSummary: PickResultSummary {
        PickResultProjection.project(groups: rankedGroups, overrides: overrides)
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

    func validateSelection(count: Int) {
        let result = SelectionPolicy().validateSelection(count: count)
        switch result {
        case .accepted:
            selectionWarning = nil
            startAnalyzing()
        case .tooFew:
            selectionWarning = result
            screen = .home
        case .tooManyRecommended:
            selectionWarning = result
            startAnalyzing()
        }
    }

    func analyzeSelectedItems(_ items: [PhotosPickerItem]) {
        analysisTask?.cancel()
        validateSelection(count: items.count)
        guard screen == .analyzing else { return }

        let sessionID = UUID()
        currentSessionID = sessionID
        progress = AnalysisProgress(
            processedCount: 0,
            totalCount: items.count,
            message: "Loading photos..."
        )

        analysisTask = Task { [weak self] in
            guard let self else { return }
            let loadedPhotos = await selectedPhotoLoader.load(items: items)
            do {
                try await analyzeLoadedPhotos(loadedPhotos, sessionID: sessionID)
            } catch is CancellationError {
                cancelAnalysis()
            } catch {
                progress = AnalysisProgress(
                    processedCount: 0,
                    totalCount: loadedPhotos.count,
                    message: "Analysis failed."
                )
                screen = .home
            }
        }
    }

    func analyzeLoadedPhotos(
        _ loadedPhotos: [SelectedPhotoLoadResult],
        sessionID: UUID = UUID()
    ) async throws {
        let loadedWithData = loadedPhotos.compactMap { result -> SelectedPhotoLoadResult? in
            result.data == nil ? nil : result
        }
        validateSelection(count: loadedWithData.count)
        guard screen == .analyzing else { return }

        currentSessionID = sessionID
        let assets = loadedWithData.map(makeAsset)
        let imageDataByAssetID = Dictionary(uniqueKeysWithValues: loadedWithData.map { result in
            (result.id, result.data ?? Data())
        })
        thumbnailDataByAssetID = try await makeThumbnailDataByAssetID(from: loadedWithData)

        try await sessionStore.save(session: PickSession(
            id: sessionID,
            createdAt: Date(),
            status: .analyzing,
            assetIDs: assets.map(\.id)
        ))

        let groups = try await analysisPipeline.run(
            assets: assets,
            imageDataByAssetID: imageDataByAssetID
        ) { [weak self] progress in
            self?.progress = progress
        }

        try await sessionStore.save(session: PickSession(
            id: sessionID,
            createdAt: Date(),
            status: .completed,
            assetIDs: assets.map(\.id)
        ))
        finishAnalysis(groups: groups, sessionID: sessionID)
    }

    func finishAnalysis(groups: [RankedGroup], sessionID: UUID? = nil) {
        rankedGroups = groups
        overrides = []
        if let sessionID {
            currentSessionID = sessionID
        }
        screen = .groups
    }

    func setBest(assetID: UUID, inGroupID groupID: UUID) async {
        overrides.removeAll { override in
            if case .setBest(let existingGroupID, _) = override {
                return existingGroupID == groupID
            }
            return false
        }
        overrides.append(.setBest(groupID: groupID, assetID: assetID))
        try? await persistPreferenceEvent(
            groupID: groupID,
            assetID: assetID,
            eventType: .setBest
        )
    }

    func markBackup(assetID: UUID, inGroupID groupID: UUID) async {
        overrides.removeAll { override in
            if case .markBackup(let existingGroupID, _) = override {
                return existingGroupID == groupID
            }
            return false
        }
        overrides.append(.markBackup(groupID: groupID, assetID: assetID))
        try? await persistPreferenceEvent(
            groupID: groupID,
            assetID: assetID,
            eventType: .markBackup
        )
    }

    func markIgnore(assetID: UUID, inGroupID groupID: UUID) async {
        overrides.removeAll { override in
            if case .markIgnore(let existingGroupID, let existingAssetID) = override {
                return existingGroupID == groupID && existingAssetID == assetID
            }
            return false
        }
        overrides.append(.markIgnore(groupID: groupID, assetID: assetID))
        try? await persistPreferenceEvent(
            groupID: groupID,
            assetID: assetID,
            eventType: .markIgnore
        )
    }

    func showKeepList() {
        screen = .keepList
    }

    func cancelAnalysis() {
        analysisTask?.cancel()
        analysisTask = nil
        progress = AnalysisProgress(processedCount: 0, totalCount: 0, message: "")
        screen = .home
    }

    func clearLocalData() async throws {
        analysisTask?.cancel()
        analysisTask = nil
        try await cacheStore.clearAll()
        progress = AnalysisProgress(processedCount: 0, totalCount: 0, message: "")
        rankedGroups = []
        overrides = []
        thumbnailDataByAssetID = [:]
        currentSessionID = nil
        selectionWarning = nil
        screen = .home
    }

    private func makeAsset(from result: SelectedPhotoLoadResult) -> PickAsset {
        let image = result.data.flatMap(UIImage.init(data:))
        return PickAsset(
            id: result.id,
            sourceIdentifier: result.filename,
            originalFilename: result.filename,
            width: Int(image?.size.width ?? 0),
            height: Int(image?.size.height ?? 0),
            creationDate: nil
        )
    }

    private func makeThumbnailDataByAssetID(from loadedPhotos: [SelectedPhotoLoadResult]) async throws -> [UUID: Data] {
        var thumbnailDataByAssetID: [UUID: Data] = [:]
        for photo in loadedPhotos {
            try Task.checkCancellation()
            guard let data = photo.data else { continue }
            thumbnailDataByAssetID[photo.id] = try await imageDownsampler.downsampleData(
                data: data,
                maxPixelSize: Self.thumbnailMaxPixelSize
            ) ?? data
        }
        return thumbnailDataByAssetID
    }

    private func persistPreferenceEvent(
        groupID: UUID,
        assetID: UUID,
        eventType: PreferenceEventType
    ) async throws {
        guard
            let sessionID = currentSessionID,
            let group = rankedGroups.first(where: { $0.id == groupID }),
            let loserAssetID = group.assets.first(where: { $0.assetID != assetID })?.assetID
        else {
            return
        }

        try await preferenceEventStore.append(event: PreferenceEvent(
            sessionID: sessionID,
            groupID: groupID,
            winnerAssetID: assetID,
            loserAssetID: loserAssetID,
            eventType: eventType,
            createdAt: Date()
        ))
    }

    private static var defaultStorageDirectory: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appending(path: "Picwise")
    }

    private static let thumbnailMaxPixelSize: CGFloat = 256
}
