import Testing
import Foundation
@testable import picwise

struct VisionAdapterContractTests {
    @Test func featurePrintFailureFallsBackToSingleAssetFeature() async {
        let extractor: FeaturePrintExtracting = FailingFeaturePrintExtractor()
        let result = await extractor.extractFeaturePrint(from: Data(), assetID: UUID())
        #expect(result == nil)
    }

    @Test func faceFailureProducesNeutralFaceFeature() async {
        let analyzer: FaceAnalyzing = FailingFaceAnalyzer()
        let result = await analyzer.analyzeFace(imageData: Data())
        #expect(result.faceCount == 0)
        #expect(result.faceQuality == nil)
    }
}

struct AnalysisPipelineTests {
    @Test func reportsProcessedCountForEachLoadedAsset() async throws {
        let assets = (0..<3).map { index in
            PickAsset(
                id: UUID(),
                sourceIdentifier: "\(index)",
                originalFilename: nil,
                width: 100,
                height: 100,
                creationDate: Date(timeIntervalSince1970: TimeInterval(index))
            )
        }
        let pipeline = AnalysisPipeline(analyzers: .stub())
        var progressValues: [AnalysisProgress] = []

        _ = try await pipeline.run(
            assets: assets,
            imageDataByAssetID: Dictionary(uniqueKeysWithValues: assets.map { ($0.id, Data("image".utf8)) })
        ) { progress in
            progressValues.append(progress)
        }

        #expect(Array(progressValues.map(\.processedCount).prefix(3)) == [1, 2, 3])
    }

    @Test func analyzesAssetsWithBoundedStageConcurrency() async throws {
        let assets = (0..<8).map { index in
            PickAsset(
                id: UUID(),
                sourceIdentifier: "\(index)",
                originalFilename: nil,
                width: 100,
                height: 100,
                creationDate: Date(timeIntervalSince1970: TimeInterval(index))
            )
        }
        let basicProbe = ConcurrencyProbe()
        let faceProbe = ConcurrencyProbe()
        let featurePrintProbe = ConcurrencyProbe()
        let pipeline = AnalysisPipeline(analyzers: AnalysisDependencies(
            basicQualityAnalyzer: ProbingBasicQualityAnalyzer(probe: basicProbe),
            faceAnalyzer: ProbingFaceAnalyzer(probe: faceProbe),
            featurePrintExtractor: ProbingFeaturePrintExtractor(probe: featurePrintProbe),
            rankingEngine: RankingEngine()
        ))

        _ = try await pipeline.run(
            assets: assets,
            imageDataByAssetID: Dictionary(uniqueKeysWithValues: assets.map { ($0.id, Data("image".utf8)) })
        ) { _ in }

        #expect(basicProbe.maxObserved > 1)
        #expect(basicProbe.maxObserved <= 4)
        #expect(faceProbe.maxObserved > 1)
        #expect(faceProbe.maxObserved <= 2)
        #expect(featurePrintProbe.maxObserved > 1)
        #expect(featurePrintProbe.maxObserved <= 2)
    }

    @Test func featurePrintDistanceControlsGrouping() async throws {
        let first = PickAsset(
            id: UUID(),
            sourceIdentifier: "first",
            originalFilename: nil,
            width: 100,
            height: 100,
            creationDate: Date(timeIntervalSince1970: 0)
        )
        let second = PickAsset(
            id: UUID(),
            sourceIdentifier: "second",
            originalFilename: nil,
            width: 100,
            height: 100,
            creationDate: Date(timeIntervalSince1970: 1)
        )
        let third = PickAsset(
            id: UUID(),
            sourceIdentifier: "third",
            originalFilename: nil,
            width: 100,
            height: 100,
            creationDate: Date(timeIntervalSince1970: 2)
        )
        let pipeline = AnalysisPipeline(analyzers: .stub(
            featurePrintExtractor: StubFeaturePrintExtractor(
                distances: [
                    FeatureDistanceKey(first.id, second.id): 0.1,
                    FeatureDistanceKey(second.id, third.id): 0.9
                ]
            )
        ))

        let groups = try await pipeline.run(
            assets: [first, second, third],
            imageDataByAssetID: [
                first.id: Data(first.id.uuidString.utf8),
                second.id: Data(second.id.uuidString.utf8),
                third.id: Data(third.id.uuidString.utf8)
            ]
        ) { _ in }

        #expect(groups.map { $0.group.assetIDs } == [[first.id, second.id], [third.id]])
    }

    @Test func featurePrintDistancesOnlyRequestCurrentGroupingCandidates() async throws {
        let assets = [
            PickAsset(
                id: UUID(),
                sourceIdentifier: "first",
                originalFilename: nil,
                width: 100,
                height: 100,
                creationDate: Date(timeIntervalSince1970: 0)
            ),
            PickAsset(
                id: UUID(),
                sourceIdentifier: "second",
                originalFilename: nil,
                width: 100,
                height: 100,
                creationDate: Date(timeIntervalSince1970: 1)
            ),
            PickAsset(
                id: UUID(),
                sourceIdentifier: "third",
                originalFilename: nil,
                width: 100,
                height: 100,
                creationDate: Date(timeIntervalSince1970: 2)
            ),
            PickAsset(
                id: UUID(),
                sourceIdentifier: "fourth",
                originalFilename: nil,
                width: 100,
                height: 100,
                creationDate: Date(timeIntervalSince1970: 100)
            )
        ]
        let extractor = RecordingFeaturePrintExtractor()
        let pipeline = AnalysisPipeline(analyzers: .stub(featurePrintExtractor: extractor))

        _ = try await pipeline.run(
            assets: assets,
            imageDataByAssetID: Dictionary(uniqueKeysWithValues: assets.map { ($0.id, Data($0.id.uuidString.utf8)) })
        ) { _ in }

        let requestedPairs = await extractor.requestedPairs
        #expect(requestedPairs == [
            FeatureDistanceKey(assets[0].id, assets[1].id),
            FeatureDistanceKey(assets[0].id, assets[2].id),
            FeatureDistanceKey(assets[1].id, assets[2].id)
        ])
    }

    @Test func bucketWideSimilarityCanBridgeAcrossAnOutlier() async throws {
        let first = PickAsset(
            id: UUID(),
            sourceIdentifier: "first",
            originalFilename: nil,
            width: 100,
            height: 100,
            creationDate: Date(timeIntervalSince1970: 0)
        )
        let outlier = PickAsset(
            id: UUID(),
            sourceIdentifier: "outlier",
            originalFilename: nil,
            width: 100,
            height: 100,
            creationDate: Date(timeIntervalSince1970: 1)
        )
        let third = PickAsset(
            id: UUID(),
            sourceIdentifier: "third",
            originalFilename: nil,
            width: 100,
            height: 100,
            creationDate: Date(timeIntervalSince1970: 2)
        )
        let pipeline = AnalysisPipeline(analyzers: .stub(
            featurePrintExtractor: StubFeaturePrintExtractor(distances: [
                FeatureDistanceKey(first.id, outlier.id): 0.9,
                FeatureDistanceKey(outlier.id, third.id): 0.9,
                FeatureDistanceKey(first.id, third.id): 0.1
            ])
        ))

        let groups = try await pipeline.run(
            assets: [first, outlier, third],
            imageDataByAssetID: [
                first.id: Data(first.id.uuidString.utf8),
                outlier.id: Data(outlier.id.uuidString.utf8),
                third.id: Data(third.id.uuidString.utf8)
            ]
        ) { _ in }

        #expect(groups.map { $0.group.assetIDs } == [[first.id, third.id], [outlier.id]])
    }

    @Test func groupingProgressReportsPostAnalysisStages() async throws {
        let assets = (0..<2).map { index in
            PickAsset(
                id: UUID(),
                sourceIdentifier: "\(index)",
                originalFilename: nil,
                width: 100,
                height: 100,
                creationDate: Date(timeIntervalSince1970: TimeInterval(index))
            )
        }
        let pipeline = AnalysisPipeline(analyzers: .stub())
        var messages: [String] = []

        _ = try await pipeline.run(
            assets: assets,
            imageDataByAssetID: Dictionary(uniqueKeysWithValues: assets.map { ($0.id, Data("image".utf8)) })
        ) { progress in
            messages.append(progress.message)
        }

        #expect(Array(messages.suffix(2)) == ["Finding similar photos...", "Ranking groups..."])
    }

    @Test func analysisConfigurationControlsGroupingThreshold() async throws {
        let first = PickAsset(
            id: UUID(),
            sourceIdentifier: "first",
            originalFilename: nil,
            width: 100,
            height: 100,
            creationDate: Date(timeIntervalSince1970: 0)
        )
        let second = PickAsset(
            id: UUID(),
            sourceIdentifier: "second",
            originalFilename: nil,
            width: 100,
            height: 100,
            creationDate: Date(timeIntervalSince1970: 1)
        )
        let pipeline = AnalysisPipeline(
            analyzers: .stub(featurePrintExtractor: StubFeaturePrintExtractor(
                distances: [FeatureDistanceKey(first.id, second.id): 0.4]
            )),
            configuration: AnalysisConfiguration(timeBucketGap: 30, featureDistanceThreshold: 0.45)
        )

        let groups = try await pipeline.run(
            assets: [first, second],
            imageDataByAssetID: [
                first.id: Data(first.id.uuidString.utf8),
                second.id: Data(second.id.uuidString.utf8)
            ]
        ) { _ in }

        #expect(groups.map { $0.group.assetIDs } == [[first.id, second.id]])
    }

    @Test func basicQualityFailureSkipsOnlyThatAsset() async throws {
        let badData = Data("bad".utf8)
        let assets = [
            PickAsset(
                id: UUID(),
                sourceIdentifier: "bad",
                originalFilename: nil,
                width: 100,
                height: 100,
                creationDate: Date(timeIntervalSince1970: 0)
            ),
            PickAsset(
                id: UUID(),
                sourceIdentifier: "first",
                originalFilename: nil,
                width: 100,
                height: 100,
                creationDate: Date(timeIntervalSince1970: 1)
            ),
            PickAsset(
                id: UUID(),
                sourceIdentifier: "second",
                originalFilename: nil,
                width: 100,
                height: 100,
                creationDate: Date(timeIntervalSince1970: 2)
            )
        ]
        let pipeline = AnalysisPipeline(analyzers: AnalysisDependencies(
            basicQualityAnalyzer: FailingForDataBasicQualityAnalyzer(failingData: badData),
            faceAnalyzer: PipelineNeutralFaceAnalyzer(),
            featurePrintExtractor: StubFeaturePrintExtractor(distances: [
                FeatureDistanceKey(assets[1].id, assets[2].id): 0.1
            ]),
            rankingEngine: RankingEngine()
        ))

        let groups = try await pipeline.run(
            assets: assets,
            imageDataByAssetID: [
                assets[0].id: badData,
                assets[1].id: Data("first".utf8),
                assets[2].id: Data("second".utf8)
            ]
        ) { _ in }

        #expect(groups.flatMap { $0.group.assetIDs }.contains(assets[0].id) == false)
        #expect(groups.map { $0.group.assetIDs } == [[assets[1].id, assets[2].id]])
    }

    @Test func basicQualityFailureReportsFailedAsset() async throws {
        let badData = Data("bad".utf8)
        let assets = [
            PickAsset(
                id: UUID(),
                sourceIdentifier: "bad",
                originalFilename: nil,
                width: 100,
                height: 100,
                creationDate: Date(timeIntervalSince1970: 0)
            ),
            PickAsset(
                id: UUID(),
                sourceIdentifier: "good",
                originalFilename: nil,
                width: 100,
                height: 100,
                creationDate: Date(timeIntervalSince1970: 1)
            )
        ]
        let pipeline = AnalysisPipeline(analyzers: AnalysisDependencies(
            basicQualityAnalyzer: FailingForDataBasicQualityAnalyzer(failingData: badData),
            faceAnalyzer: PipelineNeutralFaceAnalyzer(),
            featurePrintExtractor: StubFeaturePrintExtractor(),
            rankingEngine: RankingEngine()
        ))

        let output = try await pipeline.analyze(
            assets: assets,
            imageDataByAssetID: [
                assets[0].id: badData,
                assets[1].id: Data("good".utf8)
            ]
        ) { _ in }

        #expect(output.failedAssetIDs == [assets[0].id])
        #expect(output.groups.flatMap { $0.group.assetIDs } == [assets[1].id])
    }

    @Test func cancellationThrowsCancellationError() async throws {
        let pipeline = AnalysisPipeline(analyzers: .slowStub())
        let asset = PickAsset(
            id: UUID(),
            sourceIdentifier: nil,
            originalFilename: nil,
            width: 1,
            height: 1,
            creationDate: nil
        )
        let task = Task {
            try await pipeline.run(assets: [asset], imageDataByAssetID: [:]) { _ in }
        }
        task.cancel()

        await #expect(throws: CancellationError.self) {
            try await task.value
        }
    }
}

private struct FailingFeaturePrintExtractor: FeaturePrintExtracting {
    func extractFeaturePrint(from imageData: Data, assetID: UUID) async -> FeaturePrintDescriptor? {
        nil
    }

    func distance(
        between lhs: FeaturePrintDescriptor,
        and rhs: FeaturePrintDescriptor,
        assetPair: FeatureDistanceKey
    ) async -> Float? {
        nil
    }
}

private struct FailingFaceAnalyzer: FaceAnalyzing {
    func analyzeFace(imageData: Data) async -> FaceFeature {
        FaceFeature(faceCount: 0, faceQuality: nil, eyeOpenScore: nil, faceSharpness: nil, compositionScore: nil)
    }
}

private struct FailingForDataBasicQualityAnalyzer: BasicQualityAnalyzing {
    let failingData: Data

    func analyze(imageData: Data) async throws -> BasicQuality {
        if imageData == failingData {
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

private struct PipelineNeutralFaceAnalyzer: FaceAnalyzing {
    func analyzeFace(imageData: Data) async -> FaceFeature {
        FaceFeature(faceCount: 0, faceQuality: nil, eyeOpenScore: nil, faceSharpness: nil, compositionScore: nil)
    }
}

private actor RecordingFeaturePrintExtractor: FeaturePrintExtracting {
    private var pairs: [FeatureDistanceKey] = []

    var requestedPairs: [FeatureDistanceKey] {
        pairs
    }

    func extractFeaturePrint(from imageData: Data, assetID: UUID) async -> FeaturePrintDescriptor? {
        FeaturePrintDescriptor(assetID: assetID, data: imageData)
    }

    func distance(
        between lhs: FeaturePrintDescriptor,
        and rhs: FeaturePrintDescriptor,
        assetPair: FeatureDistanceKey
    ) async -> Float? {
        pairs.append(assetPair)
        return 0.1
    }
}

private final class ConcurrencyProbe: @unchecked Sendable {
    private let lock = NSLock()
    private var activeCount = 0
    private var maxActiveCount = 0

    var maxObserved: Int {
        lock.lock()
        defer { lock.unlock() }
        return maxActiveCount
    }

    func enter() {
        lock.lock()
        activeCount += 1
        maxActiveCount = max(maxActiveCount, activeCount)
        lock.unlock()
    }

    func leave() {
        lock.lock()
        activeCount -= 1
        lock.unlock()
    }
}

private struct ProbingBasicQualityAnalyzer: BasicQualityAnalyzing {
    let probe: ConcurrencyProbe

    func analyze(imageData: Data) async throws -> BasicQuality {
        probe.enter()
        defer { probe.leave() }
        try await Task.sleep(nanoseconds: 30_000_000)
        return BasicQuality(
            blurScore: 0.8,
            exposureScore: 0.8,
            contrastScore: 0.5,
            overexposedRatio: 0,
            underexposedRatio: 0
        )
    }
}

private struct ProbingFaceAnalyzer: FaceAnalyzing {
    let probe: ConcurrencyProbe

    func analyzeFace(imageData: Data) async -> FaceFeature {
        probe.enter()
        defer { probe.leave() }
        try? await Task.sleep(nanoseconds: 30_000_000)
        return FaceFeature(faceCount: 0, faceQuality: nil, eyeOpenScore: nil, faceSharpness: nil, compositionScore: nil)
    }
}

private struct ProbingFeaturePrintExtractor: FeaturePrintExtracting {
    let probe: ConcurrencyProbe

    func extractFeaturePrint(from imageData: Data, assetID: UUID) async -> FeaturePrintDescriptor? {
        probe.enter()
        defer { probe.leave() }
        try? await Task.sleep(nanoseconds: 30_000_000)
        return FeaturePrintDescriptor(assetID: assetID, data: imageData)
    }

    func distance(
        between lhs: FeaturePrintDescriptor,
        and rhs: FeaturePrintDescriptor,
        assetPair: FeatureDistanceKey
    ) async -> Float? {
        0.1
    }
}
