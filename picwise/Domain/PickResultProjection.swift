import Foundation

enum PickResultOverride: Equatable, Codable {
    case setBest(groupID: UUID, assetID: UUID)
}

struct PickResultSummary: Equatable {
    let keepAssetIDs: [UUID]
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

        return PickResultSummary(keepAssetIDs: keepAssetIDs)
    }
}
