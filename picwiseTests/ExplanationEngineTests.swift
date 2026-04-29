import Testing
@testable import picwise

struct ExplanationEngineTests {
    @Test func keepsReasonsShortAndReadable() {
        let text = ExplanationEngine().explain(reasonCodes: [.sharper, .betterExposure, .eyesOpen, .betterContrast])

        #expect(text == "Sharper, better exposure, eyes look open.")
    }

    @Test func fallsBackToGeneralReason() {
        #expect(ExplanationEngine().explain(reasonCodes: []) == "Best overall quality in this group.")
    }
}
