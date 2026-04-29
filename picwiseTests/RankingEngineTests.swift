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

    @Test func equalScoresPreserveGroupAssetOrder() {
        let first = feature(id: UUID(uuidString: "FFFFFFFF-FFFF-FFFF-FFFF-FFFFFFFFFFFF")!)
        let second = feature(id: UUID(uuidString: "00000000-0000-0000-0000-000000000000")!)
        let group = PhotoGroup(id: UUID(), assetIDs: [first.assetID, second.assetID], groupType: .similar)

        let ranked = RankingEngine().rank(group: group, features: [first, second])

        #expect(ranked.assets.map(\.assetID) == [first.assetID, second.assetID])
    }

    @Test func reasonCodesUseGroupComparison() {
        let best = feature(blur: 0.9, exposure: 0.9, contrast: 0.8)
        let lowerButStillGood = feature(blur: 0.8, exposure: 0.8, contrast: 0.7)
        let group = PhotoGroup(id: UUID(), assetIDs: [best.assetID, lowerButStillGood.assetID], groupType: .similar)

        let ranked = RankingEngine().rank(group: group, features: [best, lowerButStillGood])

        #expect(ranked.assets[0].reasonCodes.contains(.sharper))
        #expect(ranked.assets[1].reasonCodes == [.similarButLowerQuality])
    }

    @Test func faceSharpnessCanMoveBlurryFaceBelowSharpFace() {
        let blurryFace = feature(faceSharpness: 0.05)
        let sharpFace = feature(faceSharpness: 0.9)
        let group = PhotoGroup(id: UUID(), assetIDs: [blurryFace.assetID, sharpFace.assetID], groupType: .similar)

        let ranked = RankingEngine().rank(group: group, features: [blurryFace, sharpFace])

        #expect(ranked.assets.first?.assetID == sharpFace.assetID)
        #expect(ranked.assets.last?.reasonCodes == [.similarButLowerQuality])
    }

    @Test func scoreDisplayClampsUserVisibleValues() {
        #expect(ScoreDisplay.clampedScore(-0.4) == 0)
        #expect(ScoreDisplay.clampedScore(1.4) == 1)
        #expect(ScoreDisplay.percentage(-0.4) == 0)
        #expect(ScoreDisplay.percentage(1.4) == 100)
    }

    private func feature(blur: Float, exposure: Float, contrast: Float) -> PhotoFeature {
        feature(id: UUID(), blur: blur, exposure: exposure, contrast: contrast)
    }

    private func feature(
        id: UUID = UUID(),
        blur: Float = 0.8,
        exposure: Float = 0.8,
        contrast: Float = 0.5,
        faceSharpness: Float? = nil
    ) -> PhotoFeature {
        PhotoFeature(
            assetID: id,
            blurScore: blur,
            exposureScore: exposure,
            contrastScore: contrast,
            faceCount: faceSharpness == nil ? 0 : 1,
            faceQuality: faceSharpness == nil ? nil : 0.7,
            eyeOpenScore: faceSharpness == nil ? nil : 0.7,
            faceSharpness: faceSharpness,
            compositionScore: nil,
            featurePrintData: nil,
            createdAt: Date(timeIntervalSince1970: 0)
        )
    }
}
