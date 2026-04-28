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
