import Foundation
@preconcurrency import Vision
import UIKit

nonisolated struct FeaturePrintDescriptor: Equatable, Sendable {
    let data: Data
}

nonisolated protocol FeaturePrintExtracting: Sendable {
    func extractFeaturePrint(from imageData: Data) async -> FeaturePrintDescriptor?
    func distance(
        between lhs: FeaturePrintDescriptor,
        and rhs: FeaturePrintDescriptor,
        assetPair: FeatureDistanceKey
    ) async -> Float?
}

actor FeaturePrintExtractor: FeaturePrintExtracting {
    func extractFeaturePrint(from imageData: Data) async -> FeaturePrintDescriptor? {
        guard let cgImage = UIImage(data: imageData)?.cgImage else { return nil }

        let request = VNGenerateImageFeaturePrintRequest()
        let handler = VNImageRequestHandler(cgImage: cgImage)
        do {
            try handler.perform([request])
            guard let observation = request.results?.first else { return nil }
            let data = try NSKeyedArchiver.archivedData(
                withRootObject: observation,
                requiringSecureCoding: true
            )
            return FeaturePrintDescriptor(data: data)
        } catch {
            return nil
        }
    }

    func distance(
        between lhs: FeaturePrintDescriptor,
        and rhs: FeaturePrintDescriptor,
        assetPair: FeatureDistanceKey
    ) async -> Float? {
        guard
            let lhsObservation = try? NSKeyedUnarchiver.unarchivedObject(
                ofClass: VNFeaturePrintObservation.self,
                from: lhs.data
            ),
            let rhsObservation = try? NSKeyedUnarchiver.unarchivedObject(
                ofClass: VNFeaturePrintObservation.self,
                from: rhs.data
            )
        else {
            return nil
        }

        var distance = Float.greatestFiniteMagnitude
        do {
            try lhsObservation.computeDistance(&distance, to: rhsObservation)
            return distance
        } catch {
            return nil
        }
    }
}
