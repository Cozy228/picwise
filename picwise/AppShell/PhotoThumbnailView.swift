import SwiftUI
import UIKit

struct PhotoThumbnailView: View {
    let imageData: Data?
    var size: ThumbnailSize = .small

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
            if let imageData, let image = UIImage(data: imageData) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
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
    }

    private var placeholder: some View {
        Rectangle()
            .fill(.quaternary)
            .overlay {
                Image(systemName: "photo")
                    .foregroundStyle(.secondary)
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
