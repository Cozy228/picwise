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
    }
}
