import SwiftUI

struct KeepListView: View {
    let summary: PickResultSummary
    let thumbnailDataByAssetID: [UUID: Data]

    var body: some View {
        List {
            Section("Keep") {
                ForEach(summary.keepAssetIDs, id: \.self) { assetID in
                    HStack(spacing: 12) {
                        PhotoThumbnailView(
                            assetID: assetID,
                            imageData: thumbnailDataByAssetID[assetID]
                        )
                        Text(assetID.uuidString)
                            .font(.caption)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
            }

            if !summary.backupAssetIDs.isEmpty {
                Section("Backup") {
                    ForEach(summary.backupAssetIDs, id: \.self) { assetID in
                        HStack(spacing: 12) {
                            PhotoThumbnailView(
                                assetID: assetID,
                                imageData: thumbnailDataByAssetID[assetID]
                            )
                            Text(assetID.uuidString)
                                .font(.caption)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                    }
                }
            }
        }
        .navigationTitle("Keep List")
    }
}
