import Testing
import Foundation
@testable import picwise

struct AppModelTests {
    @Test @MainActor func movesThroughAnalysisFlow() {
        let model = AppModel()
        let group = RankedGroup(
            id: UUID(),
            group: PhotoGroup(id: UUID(), assetIDs: [UUID()], groupType: .single),
            assets: []
        )

        #expect(model.screen == .home)
        model.startAnalyzing()
        #expect(model.screen == .analyzing)
        model.finishAnalysis(groups: [group])
        #expect(model.screen == .groups)
        #expect(model.rankedGroups == [group])
        model.cancelAnalysis()
        #expect(model.screen == .home)
    }

    @Test @MainActor func fewerThanTenSelectedPhotosShowsValidationWarning() {
        let model = AppModel()

        model.validateSelection(count: 9)

        #expect(model.selectionWarning == .tooFew(minimum: 10))
        #expect(model.screen == .home)
    }

    @Test @MainActor func validSelectionStartsAnalysis() {
        let model = AppModel()

        model.validateSelection(count: 10)

        #expect(model.selectionWarning == nil)
        #expect(model.screen == .analyzing)
    }

    @Test @MainActor func setBestUpdatesKeepListProjection() {
        let oldBest = UUID()
        let newBest = UUID()
        let groupID = UUID()
        let model = AppModel()
        model.finishAnalysis(groups: [
            RankedGroup(
                id: groupID,
                group: PhotoGroup(id: groupID, assetIDs: [oldBest, newBest], groupType: .similar),
                assets: [
                    RankedAsset(assetID: oldBest, score: 0.9, decision: .keep, reasonCodes: []),
                    RankedAsset(assetID: newBest, score: 0.8, decision: .ignore, reasonCodes: [])
                ]
            )
        ])

        model.setBest(assetID: newBest, inGroupID: groupID)

        #expect(model.keepSummary.keepAssetIDs == [newBest])
    }
}
