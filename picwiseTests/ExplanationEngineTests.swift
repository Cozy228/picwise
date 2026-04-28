import Testing
@testable import picwise

struct ExplanationEngineTests {
    @Test func keepsReasonsShortAndReadable() {
        let text = ExplanationEngine().explain(reasonCodes: [.sharper, .betterExposure, .eyesOpen, .betterContrast])

        #expect(text == "这张更清晰，曝光更稳定，眼睛状态更自然。")
    }

    @Test func fallsBackToGeneralReason() {
        #expect(ExplanationEngine().explain(reasonCodes: []) == "这张在同组照片中整体质量更稳定。")
    }
}
