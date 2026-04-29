nonisolated struct SelectionPolicy: Sendable {
    let minimumCount = 10
    let recommendedMaximumCount = 80

    func validateSelection(count: Int) -> SelectionValidationResult {
        if count < minimumCount {
            return .tooFew(minimum: minimumCount)
        }
        if count > recommendedMaximumCount {
            return .tooManyRecommended(maximum: recommendedMaximumCount)
        }
        return .accepted
    }
}

nonisolated enum SelectionValidationResult: Equatable, Sendable {
    case accepted
    case tooFew(minimum: Int)
    case tooManyRecommended(maximum: Int)
}
