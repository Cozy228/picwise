import Testing
import UIKit
@testable import picwise

struct BasicQualityAnalyzerTests {
    @Test func samplesAtMVPRequiredDimension() {
        #expect(BasicQualityAnalyzer.sampleMaxDimension == 512)
    }

    @Test func overexposedImageHasLowerExposureScore() async throws {
        let normal = try SyntheticImageFactory.jpegData(width: 512, height: 512, color: UIColor(white: 0.45, alpha: 1))
        let bright = try SyntheticImageFactory.jpegData(width: 512, height: 512, color: .white)
        let analyzer = BasicQualityAnalyzer()

        let normalScore = try await analyzer.analyze(imageData: normal).exposureScore
        let brightScore = try await analyzer.analyze(imageData: bright).exposureScore

        #expect(brightScore < normalScore)
    }

    @Test func flatImageHasLowerContrastScoreThanStripedImage() async throws {
        let flat = try SyntheticImageFactory.jpegData(width: 512, height: 512, color: UIColor(white: 0.5, alpha: 1))
        let striped = try SyntheticImageFactory.stripedJPEGData(width: 512, height: 512)
        let analyzer = BasicQualityAnalyzer()

        let flatScore = try await analyzer.analyze(imageData: flat).contrastScore
        let stripedScore = try await analyzer.analyze(imageData: striped).contrastScore

        #expect(flatScore < stripedScore)
    }

    @Test func clearStripeImageHasHigherBlurScoreThanBlurredStripeImage() async throws {
        let clear = try SyntheticImageFactory.stripedJPEGData(width: 512, height: 512)
        let blurred = try SyntheticImageFactory.blurredStripedJPEGData(width: 512, height: 512, radius: 12)
        let analyzer = BasicQualityAnalyzer()

        let clearScore = try await analyzer.analyze(imageData: clear).blurScore
        let blurredScore = try await analyzer.analyze(imageData: blurred).blurScore

        #expect(clearScore > blurredScore + 0.2)
    }
}
