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
        let sorted = Self.sortedForGrouping(assets, timeBucketGap: timeBucketGap)
        var adjacency = Dictionary(uniqueKeysWithValues: sorted.map { ($0.id, Set<UUID>()) })

        for lhsIndex in sorted.indices {
            for rhsIndex in sorted.indices where rhsIndex > lhsIndex {
                let lhs = sorted[lhsIndex]
                let rhs = sorted[rhsIndex]
                guard Self.isWithinTimeBucket(lhs, rhs, timeBucketGap: timeBucketGap) else {
                    continue
                }
                guard distances[FeatureDistanceKey(lhs.id, rhs.id), default: .greatestFiniteMagnitude] <= featureDistanceThreshold else {
                    continue
                }
                adjacency[lhs.id, default: []].insert(rhs.id)
                adjacency[rhs.id, default: []].insert(lhs.id)
            }
        }

        var visited: Set<UUID> = []
        var groupedAssets: [[PickAsset]] = []
        for asset in sorted where !visited.contains(asset.id) {
            var componentIDs: [UUID] = []
            var stack = [asset.id]
            visited.insert(asset.id)

            while let current = stack.popLast() {
                componentIDs.append(current)
                for next in adjacency[current, default: []] where !visited.contains(next) {
                    visited.insert(next)
                    stack.append(next)
                }
            }

            let component = sorted.filter { componentIDs.contains($0.id) }
            groupedAssets.append(component)
        }

        return groupedAssets.map { groupAssets in
            PhotoGroup(
                id: groupAssets.first?.id ?? UUID(),
                assetIDs: groupAssets.map(\.id),
                groupType: groupAssets.count >= 2 ? .similar : .single
            )
        }
    }

    static func sortedForGrouping(
        _ assets: [PickAsset],
        timeBucketGap: TimeInterval = 30
    ) -> [PickAsset] {
        assets.sorted { lhs, rhs in
            let lhsKey = sortKey(lhs, timeBucketGap: timeBucketGap)
            let rhsKey = sortKey(rhs, timeBucketGap: timeBucketGap)
            if lhsKey.time != rhsKey.time {
                return lhsKey.time < rhsKey.time
            }
            return lhsKey.stableID < rhsKey.stableID
        }
    }

    static func isWithinTimeBucket(
        _ lhs: PickAsset,
        _ rhs: PickAsset,
        timeBucketGap: TimeInterval
    ) -> Bool {
        guard let lhsTime = groupingTime(lhs, timeBucketGap: timeBucketGap),
              let rhsTime = groupingTime(rhs, timeBucketGap: timeBucketGap) else {
            return false
        }
        return abs(rhsTime - lhsTime) <= timeBucketGap
    }

    private static func sortKey(
        _ asset: PickAsset,
        timeBucketGap: TimeInterval
    ) -> (time: TimeInterval, stableID: String) {
        (
            groupingTime(asset, timeBucketGap: timeBucketGap) ?? .greatestFiniteMagnitude,
            asset.sourceIdentifier ?? asset.originalFilename ?? asset.id.uuidString
        )
    }

    private static func groupingTime(_ asset: PickAsset, timeBucketGap: TimeInterval) -> TimeInterval? {
        if let creationDate = asset.creationDate {
            return creationDate.timeIntervalSinceReferenceDate
        }
        if let selectionIndex = asset.selectionIndex {
            return TimeInterval(selectionIndex) * timeBucketGap
        }
        return nil
    }
}
