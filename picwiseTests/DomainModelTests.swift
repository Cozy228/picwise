import Foundation
import Testing
@testable import picwise

struct DomainModelTests {
    @Test func singlePhotoGroupUsesSingleDecision() {
        let group = PhotoGroup(id: UUID(), assetIDs: [UUID()], groupType: .single)

        #expect(group.groupType == .single)
        #expect(PickDecision.single.rawValue == "single")
    }

    @Test func rankedAssetIsStableAndIdentifiableByAssetID() {
        let assetID = UUID()
        let ranked = RankedAsset(
            assetID: assetID,
            score: 0.82,
            decision: .keep,
            reasonCodes: [.sharper, .betterExposure]
        )

        #expect(ranked.assetID == assetID)
        #expect(ranked.reasonCodes == [.sharper, .betterExposure])
    }
}
