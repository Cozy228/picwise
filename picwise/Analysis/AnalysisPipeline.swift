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

nonisolated struct AnalysisPipeline: Sendable {
    let analyzers: AnalysisDependencies

    func run(
        assets: [PickAsset],
        imageDataByAssetID: [UUID: Data],
        onProgress: @MainActor (AnalysisProgress) -> Void
        ) async throws -> [RankedGroup] {
        await analyzers.featurePrintExtractor.clearCachedFeaturePrints()
        do {
            var features: [PhotoFeature] = []
            var featurePrintByAssetID: [UUID: FeaturePrintDescriptor] = [:]

            for asset in assets {
                try Task.checkCancellation()
                let imageData = imageDataByAssetID[asset.id] ?? Data()
                let basic: BasicQuality
                do {
                    basic = try await analyzers.basicQualityAnalyzer.analyze(imageData: imageData)
                } catch is CancellationError {
                    throw CancellationError()
                } catch {
                    continue
                }
                let face = await analyzers.faceAnalyzer.analyzeFace(imageData: imageData)
                let featurePrint = await analyzers.featurePrintExtractor.extractFeaturePrint(
                    from: imageData,
                    assetID: asset.id
                )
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
                    featurePrintData: featurePrint?.data,
                    createdAt: Date()
                ))

                await onProgress(AnalysisProgress(
                    processedCount: features.count,
                    totalCount: assets.count,
                    message: "Analyzing on device..."
                ))
            }

            let groupingEngine = SimilarityGroupingEngine(timeBucketGap: 30, featureDistanceThreshold: 0.35)
            let analyzedAssetIDs = Set(features.map(\.assetID))
            let analyzedAssets = assets.filter { analyzedAssetIDs.contains($0.id) }
            let distances = await featureDistances(
                assets: analyzedAssets,
                featurePrintByAssetID: featurePrintByAssetID,
                timeBucketGap: groupingEngine.timeBucketGap
            )
            let groups = groupingEngine.group(assets: analyzedAssets, distances: distances)
            await analyzers.featurePrintExtractor.clearCachedFeaturePrints()
            return groups.map { analyzers.rankingEngine.rank(group: $0, features: features) }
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
        let sortedAssets = assets.sorted {
            ($0.creationDate ?? .distantPast) < ($1.creationDate ?? .distantPast)
        }
        for lhsIndex in sortedAssets.indices {
            let rhsIndex = sortedAssets.index(after: lhsIndex)
            guard rhsIndex < sortedAssets.endIndex else { break }

            let lhs = sortedAssets[lhsIndex]
            let rhs = sortedAssets[rhsIndex]
            let timeDistance = abs((rhs.creationDate ?? .distantPast)
                .timeIntervalSince(lhs.creationDate ?? .distantPast))
            guard timeDistance <= timeBucketGap else { continue }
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
        return distances
    }
}
