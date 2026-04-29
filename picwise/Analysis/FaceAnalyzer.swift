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
            return FaceFeature(faceCount: observations.count, faceQuality: quality, eyeOpenScore: nil)
        } catch {
            return Self.neutralFaceFeature
        }
    }

    nonisolated private static let neutralFaceFeature = FaceFeature(faceCount: 0, faceQuality: nil, eyeOpenScore: nil)
}
