import CoreGraphics
import Testing
import Vision
@testable import picwise

struct FaceAnalyzerTests {
    @Test func faceAnalyzerRequestsLandmarksForEyeOpenScore() {
        let requests = FaceAnalysisRequestFactory.makeRequests()

        #expect(requests.all.contains { $0 is VNDetectFaceCaptureQualityRequest })
        #expect(requests.all.contains { $0 is VNDetectFaceLandmarksRequest })
    }

    @Test func compositionScorePrefersLargeCenteredFace() throws {
        let centered = CGRect(x: 0.25, y: 0.2, width: 0.5, height: 0.6)
        let tinyCorner = CGRect(x: 0.02, y: 0.02, width: 0.1, height: 0.1)

        let centeredScore = try #require(FaceGeometryScorer.compositionScore(for: centered))
        let tinyCornerScore = try #require(FaceGeometryScorer.compositionScore(for: tinyCorner))

        #expect(centeredScore > tinyCornerScore)
        #expect(centeredScore > 0.7)
    }

    @Test func eyeOpenEstimatorScoresOpenEyeAboveClosedEye() throws {
        let openEye = [
            CGPoint(x: 0.0, y: 0.5),
            CGPoint(x: 0.25, y: 0.72),
            CGPoint(x: 0.5, y: 0.76),
            CGPoint(x: 0.75, y: 0.72),
            CGPoint(x: 1.0, y: 0.5),
            CGPoint(x: 0.5, y: 0.24)
        ]
        let closedEye = [
            CGPoint(x: 0.0, y: 0.5),
            CGPoint(x: 0.25, y: 0.53),
            CGPoint(x: 0.5, y: 0.54),
            CGPoint(x: 0.75, y: 0.53),
            CGPoint(x: 1.0, y: 0.5),
            CGPoint(x: 0.5, y: 0.47)
        ]

        let openScore = try #require(EyeOpenEstimator.score(points: openEye))
        let closedScore = try #require(EyeOpenEstimator.score(points: closedEye))

        #expect(openScore > closedScore)
        #expect(openScore >= 0.65)
        #expect(closedScore < 0.25)
    }
}
