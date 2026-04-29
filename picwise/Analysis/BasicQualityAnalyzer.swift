import UIKit

nonisolated struct BasicQuality: Codable, Equatable, Sendable {
    let blurScore: Float
    let exposureScore: Float
    let contrastScore: Float
    let overexposedRatio: Float
    let underexposedRatio: Float
}

actor BasicQualityAnalyzer {
    nonisolated static let sampleMaxDimension = 512

    nonisolated func analyze(imageData: Data) async throws -> BasicQuality {
        try Task.checkCancellation()
        guard let image = UIImage(data: imageData)?.cgImage else {
            throw BasicQualityAnalyzerError.invalidImageData
        }

        let samples = LumaSampler.sample(cgImage: image, maxDimension: Self.sampleMaxDimension)
        try Task.checkCancellation()
        return BasicQuality(
            blurScore: LumaSampler.tenengradScore(samples),
            exposureScore: LumaSampler.exposureScore(samples.values),
            contrastScore: LumaSampler.standardDeviation(samples.values),
            overexposedRatio: LumaSampler.ratio(samples.values, above: 0.98),
            underexposedRatio: LumaSampler.ratio(samples.values, below: 0.02)
        )
    }
}

nonisolated enum BasicQualityAnalyzerError: Error {
    case invalidImageData
}

nonisolated enum ImageSharpnessScorer {
    static func blurScore(cgImage: CGImage, maxDimension: Int) -> Float {
        LumaSampler.tenengradScore(LumaSampler.sample(cgImage: cgImage, maxDimension: maxDimension))
    }
}

nonisolated private struct LumaImage {
    let values: [Float]
    let width: Int
    let height: Int

    subscript(x: Int, y: Int) -> Float {
        values[y * width + x]
    }
}

nonisolated private enum LumaSampler {
    static func sample(cgImage: CGImage, maxDimension: Int) -> LumaImage {
        let scale = min(
            1,
            CGFloat(maxDimension) / CGFloat(max(cgImage.width, cgImage.height))
        )
        let width = max(1, Int(CGFloat(cgImage.width) * scale))
        let height = max(1, Int(CGFloat(cgImage.height) * scale))
        let bytesPerPixel = 4
        let bytesPerRow = width * bytesPerPixel
        var pixels = [UInt8](repeating: 0, count: height * bytesPerRow)

        guard let context = CGContext(
            data: &pixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return LumaImage(values: [], width: 0, height: 0)
        }

        context.interpolationQuality = .low
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))

        var samples: [Float] = []
        samples.reserveCapacity(width * height)
        for y in 0..<height {
            for x in 0..<width {
                let offset = y * bytesPerRow + x * bytesPerPixel
                let red = Float(pixels[offset]) / 255.0
                let green = Float(pixels[offset + 1]) / 255.0
                let blue = Float(pixels[offset + 2]) / 255.0
                samples.append(0.2126 * red + 0.7152 * green + 0.0722 * blue)
            }
        }
        return LumaImage(values: samples, width: width, height: height)
    }

    static func exposureScore(_ samples: [Float]) -> Float {
        guard !samples.isEmpty else { return 0 }
        let mean = samples.reduce(0, +) / Float(samples.count)
        return max(0, 1 - abs(mean - 0.5) * 2)
    }

    static func standardDeviation(_ samples: [Float]) -> Float {
        guard !samples.isEmpty else { return 0 }
        let mean = samples.reduce(0, +) / Float(samples.count)
        let variance = samples.reduce(Float(0)) { partial, sample in
            let delta = sample - mean
            return partial + delta * delta
        } / Float(samples.count)
        return sqrt(variance)
    }

    static func tenengradScore(_ image: LumaImage) -> Float {
        guard image.width > 2, image.height > 2 else { return 0 }
        var total: Float = 0
        var count = 0
        for y in 1..<(image.height - 1) {
            for x in 1..<(image.width - 1) {
                let topLeft = image[x - 1, y - 1]
                let top = image[x, y - 1]
                let topRight = image[x + 1, y - 1]
                let left = image[x - 1, y]
                let right = image[x + 1, y]
                let bottomLeft = image[x - 1, y + 1]
                let bottom = image[x, y + 1]
                let bottomRight = image[x + 1, y + 1]
                let gx = -topLeft - 2 * left - bottomLeft + topRight + 2 * right + bottomRight
                let gy = -topLeft - 2 * top - topRight + bottomLeft + 2 * bottom + bottomRight
                total += gx * gx + gy * gy
                count += 1
            }
        }
        guard count > 0 else { return 0 }
        return min(1, total / Float(count) * 0.5)
    }

    static func ratio(_ samples: [Float], above threshold: Float) -> Float {
        guard !samples.isEmpty else { return 0 }
        let count = samples.filter { $0 >= threshold }.count
        return Float(count) / Float(samples.count)
    }

    static func ratio(_ samples: [Float], below threshold: Float) -> Float {
        guard !samples.isEmpty else { return 0 }
        let count = samples.filter { $0 <= threshold }.count
        return Float(count) / Float(samples.count)
    }
}
