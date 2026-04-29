import Foundation

nonisolated struct FeatureDistanceKey: Hashable, Sendable {
    let a: UUID
    let b: UUID

    init(_ lhs: UUID, _ rhs: UUID) {
        if lhs.uuidString < rhs.uuidString {
            a = lhs
            b = rhs
        } else {
            a = rhs
            b = lhs
        }
    }
}

nonisolated struct SimilarityGroupingEngine: Sendable {
    let timeBucketGap: TimeInterval
    let featureDistanceThreshold: Float

    func group(assets: [PickAsset], distances: [FeatureDistanceKey: Float]) -> [PhotoGroup] {
        let sorted = assets.sorted {
            ($0.creationDate ?? .distantPast) < ($1.creationDate ?? .distantPast)
        }
        var groupedAssets: [[PickAsset]] = []

        for asset in sorted {
            if let last = groupedAssets.last, shouldJoin(asset, with: last, distances: distances) {
                groupedAssets[groupedAssets.count - 1].append(asset)
            } else {
                groupedAssets.append([asset])
            }
        }

        return groupedAssets.map { groupAssets in
            PhotoGroup(
                id: UUID(),
                assetIDs: groupAssets.map(\.id),
                groupType: groupAssets.count >= 2 ? .similar : .single
            )
        }
    }

    private func shouldJoin(
        _ asset: PickAsset,
        with group: [PickAsset],
        distances: [FeatureDistanceKey: Float]
    ) -> Bool {
        guard let previous = group.last else { return false }
        let timeDistance = abs((asset.creationDate ?? .distantPast)
            .timeIntervalSince(previous.creationDate ?? .distantPast))
        guard timeDistance <= timeBucketGap else { return false }

        return distances[FeatureDistanceKey(asset.id, previous.id), default: .greatestFiniteMagnitude] <= featureDistanceThreshold
    }
}
