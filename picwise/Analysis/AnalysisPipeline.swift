import Foundation

protocol BasicQualityAnalyzing {
    func analyze(imageData: Data) async throws -> BasicQuality
}

extension BasicQualityAnalyzer: BasicQualityAnalyzing {}

struct AnalysisDependencies {
    let basicQualityAnalyzer: any BasicQualityAnalyzing
    let faceAnalyzer: any FaceAnalyzing
    let rankingEngine: RankingEngine

    static func live() -> AnalysisDependencies {
        AnalysisDependencies(
            basicQualityAnalyzer: BasicQualityAnalyzer(),
            faceAnalyzer: FaceAnalyzer(),
            rankingEngine: RankingEngine()
        )
    }
}

struct AnalysisProgress: Equatable {
    let processedCount: Int
    let totalCount: Int
    let message: String
}

struct AnalysisPipeline {
    let analyzers: AnalysisDependencies

    func run(
        assets: [PickAsset],
        imageDataByAssetID: [UUID: Data],
        onProgress: @MainActor (AnalysisProgress) -> Void
    ) async throws -> [RankedGroup] {
        var features: [PhotoFeature] = []

        for asset in assets {
            try Task.checkCancellation()
            let imageData = imageDataByAssetID[asset.id] ?? Data()
            let basic = try await analyzers.basicQualityAnalyzer.analyze(imageData: imageData)
            let face = await analyzers.faceAnalyzer.analyzeFace(imageData: imageData)

            features.append(PhotoFeature(
                assetID: asset.id,
                blurScore: basic.blurScore,
                exposureScore: basic.exposureScore,
                contrastScore: basic.contrastScore,
                faceCount: face.faceCount,
                faceQuality: face.faceQuality,
                eyeOpenScore: face.eyeOpenScore,
                featurePrintData: nil,
                createdAt: Date()
            ))

            await onProgress(AnalysisProgress(
                processedCount: features.count,
                totalCount: assets.count,
                message: "Analyzing on device..."
            ))
        }

        let groups = SimilarityGroupingEngine(timeBucketGap: 30, featureDistanceThreshold: 0.35)
            .group(assets: assets, distances: [:])
        return groups.map { analyzers.rankingEngine.rank(group: $0, features: features) }
    }
}
