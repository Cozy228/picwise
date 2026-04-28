import Foundation
@preconcurrency import Vision
import UIKit

protocol FeaturePrintExtracting {
    func extractFeaturePrint(from imageData: Data) async -> VNFeaturePrintObservation?
}

actor FeaturePrintExtractor: FeaturePrintExtracting {
    func extractFeaturePrint(from imageData: Data) async -> VNFeaturePrintObservation? {
        guard let cgImage = UIImage(data: imageData)?.cgImage else { return nil }

        let request = VNGenerateImageFeaturePrintRequest()
        let handler = VNImageRequestHandler(cgImage: cgImage)
        do {
            try handler.perform([request])
            return request.results?.first
        } catch {
            return nil
        }
    }
}
