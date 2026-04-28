import Testing
import UIKit
@testable import picwise

struct ImageDownsamplerTests {
    @Test func downsampleKeepsLongestSideWithinLimit() async throws {
        let data = try SyntheticImageFactory.jpegData(width: 1200, height: 800, color: .red)

        let image = try await ImageDownsampler().downsample(data: data, maxPixelSize: 256)

        let unwrappedImage = try #require(image)
        #expect(max(unwrappedImage.size.width, unwrappedImage.size.height) <= 256.0)
    }

    @Test func invalidImageDataReturnsNil() async throws {
        let image = try await ImageDownsampler().downsample(data: Data("bad".utf8), maxPixelSize: 256)

        #expect(image == nil)
    }
}
