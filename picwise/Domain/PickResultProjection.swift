import Foundation

nonisolated enum PickResultOverride: Equatable, Codable, Sendable {
    case setBest(groupID: UUID, assetID: UUID)
    case markBackup(groupID: UUID, assetID: UUID)
    case markIgnore(groupID: UUID, assetID: UUID)
}

nonisolated struct PickResultSummary: Equatable, Sendable {
    let groupCount: Int
    let keepAssetIDs: [UUID]
    let backupAssetIDs: [UUID]
}

nonisolated enum PickResultProjection {
    static func project(groups: [RankedGroup], overrides: [PickResultOverride]) -> PickResultSummary {
        let overridesByGroupID = Dictionary(grouping: overrides, by: \.groupID)
        let keepAssetIDs = groups.compactMap { group -> UUID? in
            let groupOverrides = overridesByGroupID[group.id, default: []]
            let ignoredAssetIDs = Set(groupOverrides.compactMap(\.ignoredAssetID))
            if let override = groupOverrides.compactMap(\.bestAssetID).last, !ignoredAssetIDs.contains(override) {
                return override
            }
            return group.assets.first { asset in
                !ignoredAssetIDs.contains(asset.assetID)
                    && (asset.decision == .keep || asset.decision == .single)
            }?.assetID
        }

        let backupAssetIDs = groups.compactMap { group -> UUID? in
            let groupOverrides = overridesByGroupID[group.id, default: []]
            let ignoredAssetIDs = Set(groupOverrides.compactMap(\.ignoredAssetID))
            let keepAssetID = keepAssetIDs.first { assetID in
                group.group.assetIDs.contains(assetID)
            }
            if let backup = groupOverrides.compactMap(\.backupAssetID).last,
               backup != keepAssetID,
               !ignoredAssetIDs.contains(backup) {
                return backup
            }
            return group.assets.first { asset in
                asset.decision == .backup
                    && asset.assetID != keepAssetID
                    && !ignoredAssetIDs.contains(asset.assetID)
            }?.assetID
        }

        return PickResultSummary(
            groupCount: groups.count,
            keepAssetIDs: keepAssetIDs,
            backupAssetIDs: backupAssetIDs
        )
    }
}

private extension PickResultOverride {
    nonisolated var groupID: UUID {
        switch self {
        case .setBest(let groupID, _),
             .markBackup(let groupID, _),
             .markIgnore(let groupID, _):
            return groupID
        }
    }

    nonisolated var bestAssetID: UUID? {
        if case .setBest(_, let assetID) = self {
            return assetID
        }
        return nil
    }

    nonisolated var backupAssetID: UUID? {
        if case .markBackup(_, let assetID) = self {
            return assetID
        }
        return nil
    }

    nonisolated var ignoredAssetID: UUID? {
        if case .markIgnore(_, let assetID) = self {
            return assetID
        }
        return nil
    }
}
