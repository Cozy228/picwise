import Foundation
import ImageIO

nonisolated struct ImageMetadata: Equatable, Sendable {
    let width: Int
    let height: Int
    let creationDate: Date?
}

nonisolated enum ImageMetadataReader {
    static func read(from data: Data) -> ImageMetadata {
        let sourceOptions: [CFString: Any] = [
            kCGImageSourceShouldCache: false
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, sourceOptions as CFDictionary),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [String: Any] else {
            return ImageMetadata(width: 0, height: 0, creationDate: nil)
        }

        return ImageMetadata(
            width: intValue(properties[kCGImagePropertyPixelWidth as String]) ?? 0,
            height: intValue(properties[kCGImagePropertyPixelHeight as String]) ?? 0,
            creationDate: creationDate(from: properties)
        )
    }

    private static func creationDate(from properties: [String: Any]) -> Date? {
        if let exif = properties[kCGImagePropertyExifDictionary as String] as? [String: Any],
           let value = exif[kCGImagePropertyExifDateTimeOriginal as String] as? String {
            return exifDate(from: value)
        }

        if let tiff = properties[kCGImagePropertyTIFFDictionary as String] as? [String: Any],
           let value = tiff[kCGImagePropertyTIFFDateTime as String] as? String {
            return exifDate(from: value)
        }

        return nil
    }

    private static func exifDate(from value: String) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy:MM:dd HH:mm:ss"
        return formatter.date(from: value)
    }

    private static func intValue(_ value: Any?) -> Int? {
        if let value = value as? Int {
            return value
        }
        if let value = value as? NSNumber {
            return value.intValue
        }
        return nil
    }
}
