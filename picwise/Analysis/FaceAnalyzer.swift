import Foundation
import Vision
import UIKit

nonisolated protocol FaceAnalyzing: Sendable {
    func analyzeFace(imageData: Data) async -> FaceFeature
}

nonisolated struct FaceFeature: Codable, Equatable, Sendable {
    let faceCount: Int
    let faceQuality: Float?
    let eyeOpenScore: Float?
    let faceSharpness: Float?
    let compositionScore: Float?
}

nonisolated struct FaceAnalysisRequests {
    let quality: VNDetectFaceCaptureQualityRequest
    let landmarks: VNDetectFaceLandmarksRequest

    var all: [VNRequest] {
        [quality, landmarks]
    }
}

nonisolated enum FaceAnalysisRequestFactory {
    static func makeRequests() -> FaceAnalysisRequests {
        FaceAnalysisRequests(
            quality: VNDetectFaceCaptureQualityRequest(),
            landmarks: VNDetectFaceLandmarksRequest()
        )
    }
}

actor FaceAnalyzer: FaceAnalyzing {
    nonisolated func analyzeFace(imageData: Data) async -> FaceFeature {
        guard !Task.isCancelled else {
            return Self.neutralFaceFeature
        }
        guard let cgImage = UIImage(data: imageData)?.cgImage else {
            return Self.neutralFaceFeature
        }

        let requests = FaceAnalysisRequestFactory.makeRequests()
        let handler = VNImageRequestHandler(cgImage: cgImage)
        do {
            try handler.perform([requests.quality])
            guard !Task.isCancelled else {
                return Self.neutralFaceFeature
            }
            let qualityObservations = requests.quality.results ?? []
            requests.landmarks.inputFaceObservations = qualityObservations
            try handler.perform([requests.landmarks])
            guard !Task.isCancelled else {
                return Self.neutralFaceFeature
            }
            let landmarkObservations = requests.landmarks.results ?? []
            let qualityCandidates = qualityObservations.map {
                FaceQualityCandidate(boundingBox: $0.boundingBox, faceQuality: $0.faceCaptureQuality)
            }
            let faceObservations = landmarkObservations.isEmpty ? qualityObservations : landmarkObservations
            let faceSummaries = faceObservations.map { observation in
                FaceObservationSummary(
                    boundingBox: observation.boundingBox,
                    faceQuality: observation.faceCaptureQuality
                        ?? FaceQualityMatcher.quality(for: observation.boundingBox, in: qualityCandidates),
                    leftEye: observation.landmarks?.leftEye?.normalizedPoints,
                    rightEye: observation.landmarks?.rightEye?.normalizedPoints
                )
            }
            let mainFace = FaceObservationSelector.mainFace(in: faceSummaries)
            let eyeOpenScore = mainFace.flatMap { face in
                EyeOpenEstimator.score(
                    leftEye: face.leftEye,
                    rightEye: face.rightEye
                )
            }
            return FaceFeature(
                faceCount: qualityObservations.count,
                faceQuality: mainFace?.faceQuality,
                eyeOpenScore: eyeOpenScore,
                faceSharpness: mainFace.flatMap {
                    FaceSharpnessScorer.score(cgImage: cgImage, boundingBox: $0.boundingBox)
                },
                compositionScore: mainFace.flatMap { FaceGeometryScorer.compositionScore(for: $0.boundingBox) }
            )
        } catch {
            return Self.neutralFaceFeature
        }
    }

    nonisolated private static let neutralFaceFeature = FaceFeature(
        faceCount: 0,
        faceQuality: nil,
        eyeOpenScore: nil,
        faceSharpness: nil,
        compositionScore: nil
    )
}

nonisolated struct FaceObservationSummary: Equatable, Sendable {
    let boundingBox: CGRect
    let faceQuality: Float?
    let leftEye: [CGPoint]?
    let rightEye: [CGPoint]?
}

nonisolated enum FaceObservationSelector {
    static func mainFace(in observations: [FaceObservationSummary]) -> FaceObservationSummary? {
        observations.max { lhs, rhs in
            let lhsArea = lhs.boundingBox.width * lhs.boundingBox.height
            let rhsArea = rhs.boundingBox.width * rhs.boundingBox.height
            if lhsArea != rhsArea {
                return lhsArea < rhsArea
            }

            return centerDistance(lhs.boundingBox) > centerDistance(rhs.boundingBox)
        }
    }

    private static func centerDistance(_ rect: CGRect) -> CGFloat {
        let dx = rect.midX - 0.5
        let dy = rect.midY - 0.5
        return dx * dx + dy * dy
    }
}

nonisolated struct FaceQualityCandidate: Equatable, Sendable {
    let boundingBox: CGRect
    let faceQuality: Float?
}

nonisolated enum FaceQualityMatcher {
    static func quality(for boundingBox: CGRect, in candidates: [FaceQualityCandidate]) -> Float? {
        candidates
            .compactMap { candidate -> (quality: Float, overlap: CGFloat)? in
                guard let quality = candidate.faceQuality else { return nil }
                return (quality, intersectionOverUnion(boundingBox, candidate.boundingBox))
            }
            .filter { $0.overlap >= 0.5 }
            .max { lhs, rhs in lhs.overlap < rhs.overlap }?
            .quality
    }

    private static func intersectionOverUnion(_ lhs: CGRect, _ rhs: CGRect) -> CGFloat {
        let intersection = lhs.intersection(rhs)
        guard !intersection.isNull else { return 0 }
        let intersectionArea = intersection.width * intersection.height
        let unionArea = lhs.width * lhs.height + rhs.width * rhs.height - intersectionArea
        guard unionArea > 0 else { return 0 }
        return intersectionArea / unionArea
    }
}

nonisolated enum FaceSharpnessScorer {
    static func score(cgImage: CGImage, boundingBox: CGRect) -> Float? {
        guard boundingBox.width > 0, boundingBox.height > 0 else { return nil }
        let imageWidth = CGFloat(cgImage.width)
        let imageHeight = CGFloat(cgImage.height)
        let cropRect = CGRect(
            x: boundingBox.minX * imageWidth,
            y: (1 - boundingBox.maxY) * imageHeight,
            width: boundingBox.width * imageWidth,
            height: boundingBox.height * imageHeight
        )
        .integral
        .intersection(CGRect(x: 0, y: 0, width: imageWidth, height: imageHeight))
        guard cropRect.width > 2, cropRect.height > 2, let crop = cgImage.cropping(to: cropRect) else {
            return nil
        }
        return ImageSharpnessScorer.blurScore(cgImage: crop, maxDimension: 256)
    }
}

nonisolated enum FaceGeometryScorer {
    static func compositionScore(for boundingBox: CGRect) -> Float? {
        guard boundingBox.width > 0, boundingBox.height > 0 else { return nil }
        let area = min(max(boundingBox.width * boundingBox.height, 0), 1)
        let centerDistance = hypot(boundingBox.midX - 0.5, boundingBox.midY - 0.5)
        let centeredness = max(0, 1 - centerDistance / 0.70710678)
        let sizeScore = min(area / 0.18, 1)
        return Float(0.65 * centeredness + 0.35 * sizeScore)
    }
}

nonisolated enum EyeOpenEstimator {
    static func score(leftEye: [CGPoint]?, rightEye: [CGPoint]?) -> Float? {
        let scores = [leftEye, rightEye].compactMap { points in
            points.flatMap(score)
        }
        guard !scores.isEmpty else { return nil }
        return scores.reduce(0, +) / Float(scores.count)
    }

    static func score(points: [CGPoint]) -> Float? {
        guard points.count >= 4 else { return nil }
        let minX = points.map(\.x).min() ?? 0
        let maxX = points.map(\.x).max() ?? 0
        let minY = points.map(\.y).min() ?? 0
        let maxY = points.map(\.y).max() ?? 0
        let width = maxX - minX
        guard width > 0 else { return nil }

        let openness = (maxY - minY) / width
        return Float(min(max((openness - 0.04) / 0.31, 0), 1))
    }
}
