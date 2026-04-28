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
    var selectionWarning: SelectionValidationResult?

    func startAnalyzing() {
        screen = .analyzing
    }

    func finishAnalysis(groups: [RankedGroup]) {
        rankedGroups = groups
        screen = .groups
    }

    func cancelAnalysis() {
        progress = AnalysisProgress(processedCount: 0, totalCount: 0, message: "")
        screen = .home
    }
}
