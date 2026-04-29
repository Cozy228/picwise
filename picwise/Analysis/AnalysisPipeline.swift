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
    private static let basicQualityMaxConcurrency = 4
    private static let faceMaxConcurrency = 2
    private static let featurePrintMaxConcurrency = 2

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

            let analysisResults = try await analyzeAssets(
                assets: assets,
                imageDataByAssetID: imageDataByAssetID
            ) { processedCount in
                await onProgress(AnalysisProgress(
                    processedCount: processedCount,
                    totalCount: assets.count,
                    message: "Analyzing on device..."
                ))
            }

            for result in analysisResults {
                switch result {
                case .analyzed(let asset, let basic, let face, let featurePrint):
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
                case .failed(let assetID):
                    failedAssetIDs.append(assetID)
                }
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

    private func analyzeAssets(
        assets: [PickAsset],
        imageDataByAssetID: [UUID: Data],
        onProgress: (Int) async -> Void
    ) async throws -> [AssetAnalysisResult] {
        let basicQualityLimiter = AsyncSemaphore(value: Self.basicQualityMaxConcurrency)
        let faceLimiter = AsyncSemaphore(value: Self.faceMaxConcurrency)
        let featurePrintLimiter = AsyncSemaphore(value: Self.featurePrintMaxConcurrency)
        let inputs = assets.map { asset in
            AssetAnalysisInput(asset: asset, imageData: imageDataByAssetID[asset.id] ?? Data())
        }
        var processedCount = 0
        var results = Array<ConcurrentValue<AssetAnalysisResult>?>(repeating: nil, count: inputs.count)

        try await withThrowingTaskGroup(of: IndexedAnalysisResult.self) { group in
            for (index, input) in inputs.enumerated() {
                group.addTask {
                    let result = try await analyzeAsset(
                        input: input,
                        analyzers: analyzers,
                        basicQualityLimiter: basicQualityLimiter,
                        faceLimiter: faceLimiter,
                        featurePrintLimiter: featurePrintLimiter
                    )
                    return IndexedAnalysisResult(index: index, result: result)
                }
            }

            while let indexedResult = try await group.next() {
                results[indexedResult.index] = ConcurrentValue(value: indexedResult.result)
                processedCount += 1
                await onProgress(processedCount)
            }
        }

        var orderedResults: [AssetAnalysisResult] = []
        orderedResults.reserveCapacity(results.count)
        for result in results {
            guard let result else {
                throw AnalysisPipelineError.missingAnalysisResult
            }
            orderedResults.append(result.value)
        }
        return orderedResults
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

private func analyzeAsset(
    input: AssetAnalysisInput,
    analyzers: AnalysisDependencies,
    basicQualityLimiter: AsyncSemaphore,
    faceLimiter: AsyncSemaphore,
    featurePrintLimiter: AsyncSemaphore
) async throws -> AssetAnalysisResult {
    try Task.checkCancellation()
    let basic: BasicQuality
    do {
        basic = try await basicQualityLimiter.run {
            try await analyzers.basicQualityAnalyzer.analyze(imageData: input.imageData)
        }
    } catch is CancellationError {
        throw CancellationError()
    } catch {
        return .failed(assetID: input.asset.id)
    }

    async let face = faceLimiter.run {
        await analyzers.faceAnalyzer.analyzeFace(imageData: input.imageData)
    }
    async let featurePrint = featurePrintLimiter.run {
        await analyzers.featurePrintExtractor.extractFeaturePrint(
            from: input.imageData,
            assetID: input.asset.id
        )
    }
    let analyzedFace = try await face
    let analyzedFeaturePrint = try await featurePrint
    return .analyzed(
        asset: input.asset,
        basic: basic,
        face: analyzedFace,
        featurePrint: analyzedFeaturePrint
    )
}

private actor AsyncSemaphore {
    private var available: Int
    private var waiters: [CheckedContinuation<Void, Never>] = []

    init(value: Int) {
        available = max(1, value)
    }

    func run<Value: Sendable>(_ operation: @Sendable () async throws -> Value) async throws -> Value {
        await wait()
        do {
            let value = try await operation()
            signal()
            return value
        } catch {
            signal()
            throw error
        }
    }

    private func wait() async {
        if available > 0 {
            available -= 1
            return
        }

        await withCheckedContinuation { continuation in
            waiters.append(continuation)
        }
    }

    private func signal() {
        if waiters.isEmpty {
            available += 1
        } else {
            waiters.removeFirst().resume()
        }
    }
}

private struct AssetAnalysisInput: Sendable {
    let asset: PickAsset
    let imageData: Data
}

private enum AssetAnalysisResult: Sendable {
    case analyzed(
        asset: PickAsset,
        basic: BasicQuality,
        face: FaceFeature,
        featurePrint: FeaturePrintDescriptor?
    )
    case failed(assetID: UUID)
}

private struct IndexedAnalysisResult: Sendable {
    let index: Int
    let result: AssetAnalysisResult
}

private struct ConcurrentValue<Value: Sendable>: Sendable {
    let value: Value
}

private enum AnalysisPipelineError: Error {
    case missingAnalysisResult
}
