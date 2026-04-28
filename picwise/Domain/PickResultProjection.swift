import Foundation

enum PickResultOverride: Equatable, Codable {
    case setBest(groupID: UUID, assetID: UUID)
}

struct PickResultSummary: Equatable {
    let groupCount: Int
    let keepAssetIDs: [UUID]
    let backupAssetIDs: [UUID]
}

enum PickResultProjection {
    static func project(groups: [RankedGroup], overrides: [PickResultOverride]) -> PickResultSummary {
        let overrideByGroupID = Dictionary(uniqueKeysWithValues: overrides.compactMap { override in
            if case .setBest(let groupID, let assetID) = override {
                return (groupID, assetID)
            }
            return nil
        })

        let keepAssetIDs = groups.compactMap { group -> UUID? in
            if let override = overrideByGroupID[group.id] {
                return override
            }
            return group.assets.first { asset in
                asset.decision == .keep || asset.decision == .single
            }?.assetID
        }

        let backupAssetIDs = groups.flatMap { group in
            group.assets.compactMap { asset -> UUID? in
                guard asset.decision == .backup else { return nil }
                if overrideByGroupID[group.id] == asset.assetID {
                    return nil
                }
                return asset.assetID
            }
        }

        return PickResultSummary(
            groupCount: groups.count,
            keepAssetIDs: keepAssetIDs,
            backupAssetIDs: backupAssetIDs
        )
    }
}
