import SwiftUI

struct GroupDetailView: View {
    let group: RankedGroup

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if let recommended = group.assets.first {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Recommended")
                            .font(.headline)
                        PhotoThumbnailView(assetID: recommended.assetID)
                    }
                }

                VStack(alignment: .leading, spacing: 12) {
                    Text("Photos")
                        .font(.headline)
                    ForEach(group.assets, id: \.assetID) { asset in
                        HStack(spacing: 12) {
                            PhotoThumbnailView(assetID: asset.assetID)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(asset.decision.rawValue.capitalized)
                                    .font(.subheadline.weight(.semibold))
                                Text(String(format: "%.2f", asset.score))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(24)
        }
        .navigationTitle("Group")
    }
}
