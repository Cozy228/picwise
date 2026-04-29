import Testing
import Foundation
@testable import picwise

struct PickResultProjectionTests {
    @Test func keepListUsesOneKeepPerGroupAndReflectsOverride() {
        let first = UUID()
        let second = UUID()
        let group = RankedGroup(
            id: UUID(),
            group: PhotoGroup(id: UUID(), assetIDs: [first, second], groupType: .similar),
            assets: [
                RankedAsset(assetID: first, score: 0.9, decision: .keep, reasonCodes: []),
                RankedAsset(assetID: second, score: 0.8, decision: .ignore, reasonCodes: [])
            ]
        )

        let projected = PickResultProjection.project(
            groups: [group],
            overrides: [.setBest(groupID: group.id, assetID: second)]
        )

        #expect(projected.keepAssetIDs == [second])
        #expect(projected.keepItems == [
            PickResultItem(assetID: second, groupID: group.id, decision: .keep)
        ])
    }

    @Test func backupAndIgnoreOverridesUpdateProjection() {
        let keep = UUID()
        let backup = UUID()
        let ignored = UUID()
        let group = RankedGroup(
            id: UUID(),
            group: PhotoGroup(id: UUID(), assetIDs: [keep, backup, ignored], groupType: .similar),
            assets: [
                RankedAsset(assetID: keep, score: 0.9, decision: .keep, reasonCodes: []),
                RankedAsset(assetID: backup, score: 0.8, decision: .ignore, reasonCodes: []),
                RankedAsset(assetID: ignored, score: 0.7, decision: .backup, reasonCodes: [])
            ]
        )

        let projected = PickResultProjection.project(
            groups: [group],
            overrides: [
                .markBackup(groupID: group.id, assetID: backup),
                .markIgnore(groupID: group.id, assetID: ignored)
            ]
        )

        #expect(projected.keepAssetIDs == [keep])
        #expect(projected.backupAssetIDs == [backup])
    }
}
