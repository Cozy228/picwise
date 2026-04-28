import Foundation
import Testing
@testable import picwise

struct PicwiseSmokeTests {

    @Test("Unit tests run inside the Picwise app host")
    func unitTestsRunInsidePicwiseAppHost() throws {
        let bundleIdentifier = try #require(Bundle.main.bundleIdentifier)
        #expect(bundleIdentifier == "com.ziyu.picwise")
    }
}
