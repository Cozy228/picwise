import Testing
import Foundation
import Vision
@testable import picwise

struct VisionAdapterContractTests {
    @Test func featurePrintFailureFallsBackToSingleAssetFeature() async {
        let extractor: FeaturePrintExtracting = FailingFeaturePrintExtractor()
        let result = await extractor.extractFeaturePrint(from: Data())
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

        #expect(progressValues.map(\.processedCount) == [1, 2, 3])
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
    func extractFeaturePrint(from imageData: Data) async -> VNFeaturePrintObservation? {
        nil
    }
}

private struct FailingFaceAnalyzer: FaceAnalyzing {
    func analyzeFace(imageData: Data) async -> FaceFeature {
        FaceFeature(faceCount: 0, faceQuality: nil, eyeOpenScore: nil)
    }
}
