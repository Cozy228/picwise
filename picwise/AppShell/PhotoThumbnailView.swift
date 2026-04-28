import SwiftUI

struct PhotoThumbnailView: View {
    let assetID: UUID

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8)
                .fill(.quaternary)
            Text(assetID.uuidString.prefix(4))
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
        }
        .frame(width: 72, height: 72)
        .accessibilityLabel("Photo \(assetID.uuidString)")
    }
}
