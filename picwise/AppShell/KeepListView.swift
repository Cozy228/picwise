import SwiftUI

struct KeepListView: View {
    let summary: PickResultSummary
    let thumbnailDataByAssetID: [UUID: Data]
    let reviewImageDataByAssetID: [UUID: Data]

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                statsSummary
                keepSection
                backupSection
            }
            .padding(PicwiseTheme.contentPadding)
        }
        .navigationTitle("Keep List")
    }

    private var statsSummary: some View {
        HStack(spacing: 0) {
            statItem(
                count: summary.keepAssetIDs.count,
                label: "Keep",
                color: PicwiseTheme.DecisionColor.keep
            )
            statItem(
                count: summary.backupAssetIDs.count,
                label: "Backup",
                color: PicwiseTheme.DecisionColor.backup
            )
            statItem(
                count: totalCount,
                label: "Total",
                color: .primary
            )
        }
        .padding()
        .frame(maxWidth: .infinity)
        .modifier(GlassCardModifier())
    }

    private func statItem(count: Int, label: String, color: Color) -> some View {
        VStack(spacing: 4) {
            Text("\(count)")
                .font(.title.bold())
                .foregroundStyle(color)
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private var keepSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Keep", systemImage: "checkmark.circle.fill")
                .font(.headline)
                .foregroundStyle(PicwiseTheme.DecisionColor.keep)

            if summary.keepAssetIDs.isEmpty {
                ContentUnavailableView("No photos to keep", systemImage: "photo.slash")
            } else {
                photoGrid(assetIDs: summary.keepAssetIDs)
            }
        }
    }

    @ViewBuilder
    private var backupSection: some View {
        if !summary.backupAssetIDs.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Label("Backup", systemImage: "tray.fill")
                    .font(.headline)
                    .foregroundStyle(PicwiseTheme.DecisionColor.backup)

                photoGrid(assetIDs: summary.backupAssetIDs)
            }
        }
    }

    private func photoGrid(assetIDs: [UUID]) -> some View {
        LazyVGrid(columns: columns, spacing: 12) {
            ForEach(assetIDs, id: \.self) { assetID in
                PhotoThumbnailView(
                    imageData: reviewImageDataByAssetID[assetID] ?? thumbnailDataByAssetID[assetID],
                    size: .large
                )
                .aspectRatio(1, contentMode: .fill)
                .frame(maxWidth: .infinity)
                .clipShape(.rect(cornerRadius: PicwiseTheme.thumbnailCornerRadius))
            }
        }
    }

    private var totalCount: Int {
        summary.keepAssetIDs.count + summary.backupAssetIDs.count
    }
}
