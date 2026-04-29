nonisolated struct ExplanationEngine: Sendable {
    func explain(reasonCodes: [ReasonCode]) -> String {
        let parts = reasonCodes.prefix(3).map { code in
            switch code {
            case .sharper, .lessBlur:
                "Sharper"
            case .betterExposure:
                "better exposure"
            case .betterFaceQuality:
                "better face quality"
            case .eyesOpen:
                "eyes look open"
            case .betterContrast:
                "better contrast"
            case .similarButLowerQuality:
                "similar, but lower quality"
            }
        }

        return parts.isEmpty ? "Best overall quality in this group." : parts.joined(separator: ", ") + "."
    }
}
