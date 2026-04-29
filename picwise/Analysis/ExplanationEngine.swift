nonisolated struct ExplanationEngine: Sendable {
    func explain(reasonCodes: [ReasonCode]) -> String {
        let parts = reasonCodes.prefix(3).map { code in
            switch code {
            case .sharper, .lessBlur:
                "这张更清晰"
            case .betterExposure:
                "曝光更稳定"
            case .betterFaceQuality:
                "人脸状态更好"
            case .eyesOpen:
                "眼睛状态更自然"
            case .betterContrast:
                "层次更清楚"
            case .similarButLowerQuality:
                "和推荐图相似，但质量略低"
            }
        }

        return parts.isEmpty ? "这张在同组照片中整体质量更稳定。" : parts.joined(separator: "，") + "。"
    }
}
