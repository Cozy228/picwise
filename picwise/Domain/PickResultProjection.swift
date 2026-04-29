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
    let keepItems: [PickResultItem]
    let backupItems: [PickResultItem]
}

nonisolated enum PickResultProjection {
    static func project(groups: [RankedGroup], overrides: [PickResultOverride]) -> PickResultSummary {
        let projectedGroups = projectGroups(groups: groups, overrides: overrides)
        let keepAssetIDs = projectedGroups.compactMap { group in
            group.assets.first { $0.decision == .keep || $0.decision == .single }?.assetID
        }
        let backupAssetIDs = projectedGroups.compactMap { group in
            group.assets.first { $0.decision == .backup }?.assetID
        }
        let keepItems = projectedGroups.compactMap { group -> PickResultItem? in
            guard let asset = group.assets.first(where: { $0.decision == .keep || $0.decision == .single }) else {
                return nil
            }
            return PickResultItem(assetID: asset.assetID, groupID: group.id, decision: asset.decision)
        }
        let backupItems = projectedGroups.compactMap { group -> PickResultItem? in
            guard let asset = group.assets.first(where: { $0.decision == .backup }) else {
                return nil
            }
            return PickResultItem(assetID: asset.assetID, groupID: group.id, decision: asset.decision)
        }

        return PickResultSummary(
            groupCount: groups.count,
            keepAssetIDs: keepAssetIDs,
            backupAssetIDs: backupAssetIDs,
            keepItems: keepItems,
            backupItems: backupItems
        )
    }

    static func projectGroups(groups: [RankedGroup], overrides: [PickResultOverride]) -> [RankedGroup] {
        let overridesByGroupID = Dictionary(grouping: overrides, by: \.groupID)
        return groups.map { group in
            projectGroup(group, overrides: overridesByGroupID[group.id, default: []])
        }
    }

    private static func projectGroup(_ group: RankedGroup, overrides: [PickResultOverride]) -> RankedGroup {
        let ignoredAssetIDs = Set(overrides.compactMap(\.ignoredAssetID))
        let keepAssetID = preferredKeepAssetID(
            in: group,
            overrides: overrides,
            ignoredAssetIDs: ignoredAssetIDs
        )
        let backupAssetID = preferredBackupAssetID(
            in: group,
            overrides: overrides,
            keepAssetID: keepAssetID,
            ignoredAssetIDs: ignoredAssetIDs
        )
        let projectedAssets: [RankedAsset] = orderedAssetIDs(
            in: group,
            keepAssetID: keepAssetID,
            backupAssetID: backupAssetID
        ).compactMap { assetID -> RankedAsset? in
            guard let asset = group.assets.first(where: { $0.assetID == assetID }) else { return nil }
            return RankedAsset(
                assetID: asset.assetID,
                score: asset.score,
                decision: decision(
                    for: asset.assetID,
                    group: group,
                    keepAssetID: keepAssetID,
                    backupAssetID: backupAssetID,
                    ignoredAssetIDs: ignoredAssetIDs
                ),
                reasonCodes: asset.reasonCodes
            )
        }

        return RankedGroup(id: group.id, group: group.group, assets: projectedAssets)
    }

    private static func preferredKeepAssetID(
        in group: RankedGroup,
        overrides: [PickResultOverride],
        ignoredAssetIDs: Set<UUID>
    ) -> UUID? {
        if let override = overrides.compactMap(\.bestAssetID).last,
           !ignoredAssetIDs.contains(override) {
            return override
        }
        return group.assets.first { asset in
            !ignoredAssetIDs.contains(asset.assetID)
                && (asset.decision == .keep || asset.decision == .single)
        }?.assetID
    }

    private static func preferredBackupAssetID(
        in group: RankedGroup,
        overrides: [PickResultOverride],
        keepAssetID: UUID?,
        ignoredAssetIDs: Set<UUID>
    ) -> UUID? {
        if let backup = overrides.compactMap(\.backupAssetID).last,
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

    private static func orderedAssetIDs(
        in group: RankedGroup,
        keepAssetID: UUID?,
        backupAssetID: UUID?
    ) -> [UUID] {
        var ordered: [UUID] = []
        if let keepAssetID {
            ordered.append(keepAssetID)
        }
        if let backupAssetID {
            ordered.append(backupAssetID)
        }
        ordered.append(contentsOf: group.assets.map(\.assetID).filter { assetID in
            assetID != keepAssetID && assetID != backupAssetID
        })
        return ordered
    }

    private static func decision(
        for assetID: UUID,
        group: RankedGroup,
        keepAssetID: UUID?,
        backupAssetID: UUID?,
        ignoredAssetIDs: Set<UUID>
    ) -> PickDecision {
        if ignoredAssetIDs.contains(assetID) {
            return .ignore
        }
        if assetID == keepAssetID {
            return group.group.groupType == .single ? .single : .keep
        }
        if assetID == backupAssetID {
            return .backup
        }
        return .ignore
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
