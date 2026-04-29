import Foundation

nonisolated protocol BasicQualityAnalyzing: Sendable {
    func analyze(imageData: Data) async throws -> BasicQuality
}

extension BasicQualityAnalyzer: BasicQualityAnalyzing {}

nonisolated struct AnalysisDependencies: Sendable {
    let basicQualityAnalyzer: any BasicQualityAnalyzing
    let faceAnalyzer: any FaceAnalyzing
    let featurePrintExtractor: any FeaturePrintExtracting
    let rankingEngine: RankingEngine

    static func live() -> AnalysisDependencies {
        AnalysisDependencies(
            basicQualityAnalyzer: BasicQualityAnalyzer(),
            faceAnalyzer: FaceAnalyzer(),
            featurePrintExtractor: FeaturePrintExtractor(),
            rankingEngine: RankingEngine()
        )
    }
}

nonisolated struct AnalysisProgress: Equatable, Sendable {
    let processedCount: Int
    let totalCount: Int
    let message: String
}

nonisolated struct AnalysisOutput: Equatable, Sendable {
    let groups: [RankedGroup]
    let features: [PhotoFeature]
    let failedAssetIDs: [UUID]
}

nonisolated struct AnalysisConfiguration: Equatable, Sendable {
    let timeBucketGap: TimeInterval
    let featureDistanceThreshold: Float

    static let `default` = AnalysisConfiguration(
        timeBucketGap: 30,
        featureDistanceThreshold: 0.35
    )
}

nonisolated struct AnalysisPipeline: Sendable {
    let analyzers: AnalysisDependencies
    let configuration: AnalysisConfiguration

    init(
        analyzers: AnalysisDependencies,
        configuration: AnalysisConfiguration = .default
    ) {
        self.analyzers = analyzers
        self.configuration = configuration
    }

    func run(
        assets: [PickAsset],
        imageDataByAssetID: [UUID: Data],
        onProgress: @MainActor (AnalysisProgress) -> Void
        ) async throws -> [RankedGroup] {
        let output = try await analyze(
            assets: assets,
            imageDataByAssetID: imageDataByAssetID,
            onProgress: onProgress
        )
        return output.groups
    }

    func analyze(
        assets: [PickAsset],
        imageDataByAssetID: [UUID: Data],
        onProgress: @MainActor (AnalysisProgress) -> Void
        ) async throws -> AnalysisOutput {
        await analyzers.featurePrintExtractor.clearCachedFeaturePrints()
        do {
            var features: [PhotoFeature] = []
            var featurePrintByAssetID: [UUID: FeaturePrintDescriptor] = [:]
            var failedAssetIDs: [UUID] = []

            for asset in assets {
                try Task.checkCancellation()
                let imageData = imageDataByAssetID[asset.id] ?? Data()
                let basic: BasicQuality
                do {
                    basic = try await analyzers.basicQualityAnalyzer.analyze(imageData: imageData)
                } catch is CancellationError {
                    throw CancellationError()
                } catch {
                    failedAssetIDs.append(asset.id)
                    continue
                }
                let face = await analyzers.faceAnalyzer.analyzeFace(imageData: imageData)
                try Task.checkCancellation()
                let featurePrint = await analyzers.featurePrintExtractor.extractFeaturePrint(
                    from: imageData,
                    assetID: asset.id
                )
                try Task.checkCancellation()
                if let featurePrint {
                    featurePrintByAssetID[asset.id] = featurePrint
                }

                features.append(PhotoFeature(
                    assetID: asset.id,
                    blurScore: basic.blurScore,
                    exposureScore: basic.exposureScore,
                    contrastScore: basic.contrastScore,
                    faceCount: face.faceCount,
                    faceQuality: face.faceQuality,
                    eyeOpenScore: face.eyeOpenScore,
                    faceSharpness: face.faceSharpness,
                    compositionScore: face.compositionScore,
                    featurePrintData: featurePrint?.data,
                    createdAt: Date()
                ))

                await onProgress(AnalysisProgress(
                    processedCount: features.count + failedAssetIDs.count,
                    totalCount: assets.count,
                    message: "Analyzing on device..."
                ))
            }

            await onProgress(AnalysisProgress(
                processedCount: assets.count,
                totalCount: assets.count,
                message: "Finding similar photos..."
            ))

            let groupingEngine = SimilarityGroupingEngine(
                timeBucketGap: configuration.timeBucketGap,
                featureDistanceThreshold: configuration.featureDistanceThreshold
            )
            let analyzedAssetIDs = Set(features.map(\.assetID))
            let analyzedAssets = assets.filter { analyzedAssetIDs.contains($0.id) }
            let distances = await featureDistances(
                assets: analyzedAssets,
                featurePrintByAssetID: featurePrintByAssetID,
                timeBucketGap: groupingEngine.timeBucketGap
            )
            await onProgress(AnalysisProgress(
                processedCount: assets.count,
                totalCount: assets.count,
                message: "Ranking groups..."
            ))
            let groups = groupingEngine.group(assets: analyzedAssets, distances: distances)
            await analyzers.featurePrintExtractor.clearCachedFeaturePrints()
            return AnalysisOutput(
                groups: groups.map { analyzers.rankingEngine.rank(group: $0, features: features) },
                features: features,
                failedAssetIDs: failedAssetIDs
            )
        } catch {
            await analyzers.featurePrintExtractor.clearCachedFeaturePrints()
            throw error
        }
    }

    private func featureDistances(
        assets: [PickAsset],
        featurePrintByAssetID: [UUID: FeaturePrintDescriptor],
        timeBucketGap: TimeInterval
    ) async -> [FeatureDistanceKey: Float] {
        var distances: [FeatureDistanceKey: Float] = [:]
        let sortedAssets = SimilarityGroupingEngine.sortedForGrouping(
            assets,
            timeBucketGap: timeBucketGap
        )
        for lhsIndex in sortedAssets.indices {
            for rhsIndex in sortedAssets.indices where rhsIndex > lhsIndex {
                let lhs = sortedAssets[lhsIndex]
                let rhs = sortedAssets[rhsIndex]
                guard SimilarityGroupingEngine.isWithinTimeBucket(lhs, rhs, timeBucketGap: timeBucketGap) else {
                    continue
                }
                guard
                    let lhsFeaturePrint = featurePrintByAssetID[lhs.id],
                    let rhsFeaturePrint = featurePrintByAssetID[rhs.id]
                else {
                    continue
                }

                let key = FeatureDistanceKey(lhs.id, rhs.id)
                if let distance = await analyzers.featurePrintExtractor.distance(
                    between: lhsFeaturePrint,
                    and: rhsFeaturePrint,
                    assetPair: key
                ) {
                    distances[key] = distance
                }
            }
        }
        return distances
    }
}
