import Foundation
@testable import picwise

extension AnalysisDependencies {
    static func stub() -> AnalysisDependencies {
        AnalysisDependencies(
            basicQualityAnalyzer: StubBasicQualityAnalyzer(delayNanoseconds: 0),
            faceAnalyzer: StubFaceAnalyzer(),
            rankingEngine: RankingEngine()
        )
    }

    static func slowStub() -> AnalysisDependencies {
        AnalysisDependencies(
            basicQualityAnalyzer: StubBasicQualityAnalyzer(delayNanoseconds: 1_000_000_000),
            faceAnalyzer: StubFaceAnalyzer(),
            rankingEngine: RankingEngine()
        )
    }
}

private struct StubBasicQualityAnalyzer: BasicQualityAnalyzing {
    let delayNanoseconds: UInt64

    func analyze(imageData: Data) async throws -> BasicQuality {
        if delayNanoseconds > 0 {
            try await Task.sleep(nanoseconds: delayNanoseconds)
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

private struct StubFaceAnalyzer: FaceAnalyzing {
    func analyzeFace(imageData: Data) async -> FaceFeature {
        FaceFeature(faceCount: 0, faceQuality: nil, eyeOpenScore: nil)
    }
}
