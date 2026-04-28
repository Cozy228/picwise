import Foundation
import Testing
@testable import picwise

struct RankingEngineTests {
    @Test func clearPhotoBecomesKeepOverBlurryPhoto() {
        let clear = feature(blur: 0.9, exposure: 0.8, contrast: 0.7)
        let blurry = feature(blur: 0.1, exposure: 0.8, contrast: 0.7)
        let group = PhotoGroup(id: UUID(), assetIDs: [clear.assetID, blurry.assetID], groupType: .similar)

        let ranked = RankingEngine().rank(group: group, features: [clear, blurry])

        #expect(ranked.assets.first?.assetID == clear.assetID)
        #expect(ranked.assets.first?.decision == .keep)
        #expect(ranked.assets.last?.decision == .ignore)
    }

    @Test func singlePhotoGroupIsSingleDecision() {
        let only = feature(blur: 0.4, exposure: 0.4, contrast: 0.4)
        let group = PhotoGroup(id: UUID(), assetIDs: [only.assetID], groupType: .single)

        let ranked = RankingEngine().rank(group: group, features: [only])

        #expect(ranked.assets == [
            RankedAsset(assetID: only.assetID, score: ranked.assets[0].score, decision: .single, reasonCodes: [])
        ])
    }

    private func feature(blur: Float, exposure: Float, contrast: Float) -> PhotoFeature {
        PhotoFeature(
            assetID: UUID(),
            blurScore: blur,
            exposureScore: exposure,
            contrastScore: contrast,
            faceCount: 0,
            faceQuality: nil,
            eyeOpenScore: nil,
            featurePrintData: nil,
            createdAt: Date(timeIntervalSince1970: 0)
        )
    }
}
