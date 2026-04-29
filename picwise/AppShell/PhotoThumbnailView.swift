import SwiftUI
import UIKit

struct PhotoThumbnailView: View {
    let imageData: Data?
    var size: ThumbnailSize = .small
    var imageScaling: PhotoImageScaling = .fill
    @State private var decodedImage: UIImage?

    enum ThumbnailSize {
        case small
        case medium
        case large

        var dimension: CGFloat? {
            switch self {
            case .small: 72
            case .medium: 120
            case .large: nil
            }
        }
    }

    var body: some View {
        Group {
            if let decodedImage {
                scaledImage(decodedImage)
            } else {
                placeholder
            }
        }
        .frame(
            width: size.dimension,
            height: size.dimension
        )
        .clipShape(.rect(cornerRadius: cornerRadius))
        .accessibilityLabel("Photo")
        .task(id: imageData) {
            guard let imageData else {
                decodedImage = nil
                return
            }
            let image = await Task.detached(priority: .utility) {
                UIImage(data: imageData)
            }.value
            guard !Task.isCancelled else { return }
            decodedImage = image
        }
    }

    private var placeholder: some View {
        Rectangle()
            .fill(.quaternary)
            .overlay {
                Image(systemName: "photo")
                    .foregroundStyle(.secondary)
            }
    }

    @ViewBuilder
    private func scaledImage(_ image: UIImage) -> some View {
        let image = Image(uiImage: image).resizable()
        switch imageScaling {
        case .fill:
            image.scaledToFill()
        case .fit:
            image.scaledToFit()
        }
    }

    private var cornerRadius: CGFloat {
        switch size {
        case .small: 8
        case .medium: PicwiseTheme.thumbnailCornerRadius
        case .large: PicwiseTheme.cardCornerRadius
        }
    }
}

enum PhotoImageScaling: Equatable, Sendable {
    case fill
    case fit
}
