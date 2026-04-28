import Foundation
import Observation

@Observable
@MainActor
final class AppModel {
    enum Screen: Equatable {
        case home
        case analyzing
        case groups
        case keepList
    }

    private(set) var screen: Screen = .home
    private(set) var progress = AnalysisProgress(processedCount: 0, totalCount: 0, message: "")
    private(set) var rankedGroups: [RankedGroup] = []
    private(set) var overrides: [PickResultOverride] = []
    var selectionWarning: SelectionValidationResult?
    var keepSummary: PickResultSummary {
        PickResultProjection.project(groups: rankedGroups, overrides: overrides)
    }

    func startAnalyzing() {
        screen = .analyzing
    }

    func validateSelection(count: Int) {
        let result = SelectionPolicy().validateSelection(count: count)
        switch result {
        case .accepted:
            selectionWarning = nil
            startAnalyzing()
        case .tooFew:
            selectionWarning = result
            screen = .home
        case .tooManyRecommended:
            selectionWarning = result
            startAnalyzing()
        }
    }

    func finishAnalysis(groups: [RankedGroup]) {
        rankedGroups = groups
        overrides = []
        screen = .groups
    }

    func setBest(assetID: UUID, inGroupID groupID: UUID) {
        overrides.removeAll { override in
            if case .setBest(let existingGroupID, _) = override {
                return existingGroupID == groupID
            }
            return false
        }
        overrides.append(.setBest(groupID: groupID, assetID: assetID))
    }

    func showKeepList() {
        screen = .keepList
    }

    func cancelAnalysis() {
        progress = AnalysisProgress(processedCount: 0, totalCount: 0, message: "")
        screen = .home
    }
}
