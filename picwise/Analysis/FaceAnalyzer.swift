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
}

actor FaceAnalyzer: FaceAnalyzing {
    func analyzeFace(imageData: Data) async -> FaceFeature {
        guard let cgImage = UIImage(data: imageData)?.cgImage else {
            return Self.neutralFaceFeature
        }

        let request = VNDetectFaceCaptureQualityRequest()
        let handler = VNImageRequestHandler(cgImage: cgImage)
        do {
            try handler.perform([request])
            let observations = request.results ?? []
            let quality = observations.compactMap(\.faceCaptureQuality).max()
            let mainFace = observations.max { lhs, rhs in
                (lhs.faceCaptureQuality ?? 0) < (rhs.faceCaptureQuality ?? 0)
            }
            let eyeOpenScore = mainFace.flatMap { observation in
                EyeOpenEstimator.score(
                    leftEye: observation.landmarks?.leftEye?.normalizedPoints,
                    rightEye: observation.landmarks?.rightEye?.normalizedPoints
                )
            }
            return FaceFeature(faceCount: observations.count, faceQuality: quality, eyeOpenScore: eyeOpenScore)
        } catch {
            return Self.neutralFaceFeature
        }
    }

    nonisolated private static let neutralFaceFeature = FaceFeature(faceCount: 0, faceQuality: nil, eyeOpenScore: nil)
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
