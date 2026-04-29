import Testing
@testable import picwise

struct PhotoPreviewSheetTests {
    @Test @MainActor func photoPreviewUsesFitScaling() {
        #expect(PhotoPreviewSheet.imageScaling == .fit)
    }
}
