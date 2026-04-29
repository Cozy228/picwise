import SwiftUI
import UIKit

struct PhotoThumbnailView: View {
    let imageData: Data?
    var size: ThumbnailSize = .small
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
                Image(uiImage: decodedImage)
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

    private var cornerRadius: CGFloat {
        switch size {
        case .small: 8
        case .medium: PicwiseTheme.thumbnailCornerRadius
        case .large: PicwiseTheme.cardCornerRadius
        }
    }
}
