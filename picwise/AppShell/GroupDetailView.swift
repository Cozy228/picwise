import SwiftUI

struct GroupDetailView: View {
    let group: RankedGroup
    let thumbnailDataByAssetID: [UUID: Data]
    let setBest: (UUID, UUID) -> Void
    let markBackup: (UUID, UUID) -> Void
    let markIgnore: (UUID, UUID) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if let recommended = group.assets.first {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Recommended")
                            .font(.headline)
                        PhotoThumbnailView(
                            assetID: recommended.assetID,
                            imageData: thumbnailDataByAssetID[recommended.assetID]
                        )
                        Text(ExplanationEngine().explain(reasonCodes: recommended.reasonCodes))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }

                VStack(alignment: .leading, spacing: 12) {
                    Text("Photos")
                        .font(.headline)
                    ForEach(group.assets, id: \.assetID) { asset in
                        HStack(spacing: 12) {
                            PhotoThumbnailView(
                                assetID: asset.assetID,
                                imageData: thumbnailDataByAssetID[asset.assetID]
                            )
                            VStack(alignment: .leading, spacing: 4) {
                                Text(asset.decision.rawValue.capitalized)
                                    .font(.subheadline.weight(.semibold))
                                Text(String(format: "%.2f", asset.score))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text(ExplanationEngine().explain(reasonCodes: asset.reasonCodes))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                VStack(alignment: .leading, spacing: 6) {
                                    if asset.decision != .keep && asset.decision != .single {
                                        Button {
                                            setBest(asset.assetID, group.id)
                                        } label: {
                                            Label("Set as Best", systemImage: "checkmark.circle")
                                        }
                                    }
                                    if asset.decision != .backup {
                                        Button {
                                            markBackup(asset.assetID, group.id)
                                        } label: {
                                            Label("Mark Backup", systemImage: "tray")
                                        }
                                    }
                                    if asset.decision != .ignore {
                                        Button {
                                            markIgnore(asset.assetID, group.id)
                                        } label: {
                                            Label("Ignore", systemImage: "xmark.circle")
                                        }
                                    }
                                }
                                .buttonStyle(.bordered)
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
