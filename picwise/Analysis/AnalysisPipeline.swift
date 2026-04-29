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
        var features: [PhotoFeature] = []
        var featurePrintByAssetID: [UUID: FeaturePrintDescriptor] = [:]

        for asset in assets {
            try Task.checkCancellation()
            let imageData = imageDataByAssetID[asset.id] ?? Data()
            let basic = try await analyzers.basicQualityAnalyzer.analyze(imageData: imageData)
            let face = await analyzers.faceAnalyzer.analyzeFace(imageData: imageData)
            let featurePrint = await analyzers.featurePrintExtractor.extractFeaturePrint(from: imageData)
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

        let distances = await featureDistances(assets: assets, featurePrintByAssetID: featurePrintByAssetID)
        let groups = SimilarityGroupingEngine(timeBucketGap: 30, featureDistanceThreshold: 0.35)
            .group(assets: assets, distances: distances)
        return groups.map { analyzers.rankingEngine.rank(group: $0, features: features) }
    }

    private func featureDistances(
        assets: [PickAsset],
        featurePrintByAssetID: [UUID: FeaturePrintDescriptor]
    ) async -> [FeatureDistanceKey: Float] {
        var distances: [FeatureDistanceKey: Float] = [:]
        for lhsIndex in assets.indices {
            for rhsIndex in assets.index(after: lhsIndex)..<assets.endIndex {
                let lhs = assets[lhsIndex]
                let rhs = assets[rhsIndex]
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
