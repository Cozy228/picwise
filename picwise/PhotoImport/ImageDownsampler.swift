import ImageIO
import UIKit

actor ImageDownsampler {
    func downsampleData(
        data: Data,
        maxPixelSize: CGFloat,
        compressionQuality: CGFloat = 0.82
    ) async throws -> Data? {
        guard let image = try await downsample(data: data, maxPixelSize: maxPixelSize) else {
            return nil
        }
        return image.jpegData(compressionQuality: compressionQuality) ?? image.pngData()
    }

    func downsample(data: Data, maxPixelSize: CGFloat) async throws -> UIImage? {
        try Task.checkCancellation()

        let sourceOptions: [CFString: Any] = [
            kCGImageSourceShouldCache: false
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, sourceOptions as CFDictionary) else {
            return nil
        }

        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return nil
        }

        return UIImage(cgImage: cgImage)
    }
}
