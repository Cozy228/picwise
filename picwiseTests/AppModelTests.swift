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
}
