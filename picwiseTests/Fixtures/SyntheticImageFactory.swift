import CoreImage
import CoreImage.CIFilterBuiltins
import Testing
import UIKit

enum SyntheticImageFactory {
    static func jpegData(width: Int, height: Int, color: UIColor) throws -> Data {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format)
        let image = renderer.image { context in
            color.setFill()
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        }
        return try #require(image.jpegData(compressionQuality: 0.95))
    }

    static func stripedJPEGData(width: Int, height: Int) throws -> Data {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format)
        let image = renderer.image { context in
            for x in stride(from: 0, to: width, by: 16) {
                (x / 16).isMultiple(of: 2) ? UIColor.black.setFill() : UIColor.white.setFill()
                context.fill(CGRect(x: x, y: 0, width: 16, height: height))
            }
        }
        return try #require(image.jpegData(compressionQuality: 0.95))
    }

    static func blurredStripedJPEGData(width: Int, height: Int, radius: Double) throws -> Data {
        let data = try stripedJPEGData(width: width, height: height)
        let image = try #require(UIImage(data: data))
        let ciImage = try #require(CIImage(image: image))
        let filter = CIFilter.gaussianBlur()
        filter.inputImage = ciImage
        filter.radius = Float(radius)
        let output = try #require(filter.outputImage)
        let context = CIContext(options: nil)
        let cgImage = try #require(context.createCGImage(output, from: ciImage.extent))
        let blurred = UIImage(cgImage: cgImage)
        return try #require(blurred.jpegData(compressionQuality: 0.95))
    }
}
