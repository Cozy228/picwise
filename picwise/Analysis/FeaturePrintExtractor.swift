import Foundation
@preconcurrency import Vision
import UIKit

nonisolated struct FeaturePrintDescriptor: Equatable, Sendable {
    let assetID: UUID
    let data: Data
}

nonisolated protocol FeaturePrintExtracting: Sendable {
    func extractFeaturePrint(from imageData: Data, assetID: UUID) async -> FeaturePrintDescriptor?
    func distance(
        between lhs: FeaturePrintDescriptor,
        and rhs: FeaturePrintDescriptor,
        assetPair: FeatureDistanceKey
    ) async -> Float?
    func clearCachedFeaturePrints() async
}

extension FeaturePrintExtracting {
    func clearCachedFeaturePrints() async {}
}

actor FeaturePrintExtractor: FeaturePrintExtracting {
    private var observationByAssetID: [UUID: VNFeaturePrintObservation] = [:]

    func extractFeaturePrint(from imageData: Data, assetID: UUID) async -> FeaturePrintDescriptor? {
        guard !Task.isCancelled else { return nil }
        guard let cgImage = UIImage(data: imageData)?.cgImage else { return nil }

        let request = VNGenerateImageFeaturePrintRequest()
        let handler = VNImageRequestHandler(cgImage: cgImage)
        do {
            try handler.perform([request])
            guard !Task.isCancelled else { return nil }
            guard let observation = request.results?.first else { return nil }
            let data = try NSKeyedArchiver.archivedData(
                withRootObject: observation,
                requiringSecureCoding: true
            )
            observationByAssetID[assetID] = observation
            return FeaturePrintDescriptor(assetID: assetID, data: data)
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
            let lhsObservation = observation(for: lhs),
            let rhsObservation = observation(for: rhs)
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

    func clearCachedFeaturePrints() async {
        observationByAssetID.removeAll()
    }

    private func observation(for descriptor: FeaturePrintDescriptor) -> VNFeaturePrintObservation? {
        if let observation = observationByAssetID[descriptor.assetID] {
            return observation
        }

        guard let observation = try? NSKeyedUnarchiver.unarchivedObject(
            ofClass: VNFeaturePrintObservation.self,
            from: descriptor.data
        ) else {
            return nil
        }
        observationByAssetID[descriptor.assetID] = observation
        return observation
    }
}
