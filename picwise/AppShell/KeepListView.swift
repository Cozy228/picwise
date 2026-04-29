import SwiftUI

struct KeepListView: View {
    let summary: PickResultSummary
    let groups: [RankedGroup]
    let thumbnailDataByAssetID: [UUID: Data]
    let reviewImageDataByAssetID: [UUID: Data]
    let backToGroups: () -> Void
    let startNewPick: () -> Void
    let setBest: (UUID, UUID) -> Void
    let markBackup: (UUID, UUID) -> Void
    let markIgnore: (UUID, UUID) -> Void
    @State private var previewItem: PickResultItem?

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
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("Groups", systemImage: "chevron.left", action: backToGroups)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("New Pick", systemImage: "plus", action: startNewPick)
            }
        }
        .navigationDestination(for: UUID.self) { groupID in
            if let group = groups.first(where: { $0.id == groupID }) {
                GroupDetailView(
                    group: group,
                    thumbnailDataByAssetID: thumbnailDataByAssetID,
                    reviewImageDataByAssetID: reviewImageDataByAssetID,
                    setBest: setBest,
                    markBackup: markBackup,
                    markIgnore: markIgnore
                )
            }
        }
        .sheet(item: $previewItem) { item in
            PhotoPreviewSheet(imageData: imageData(for: item.assetID))
        }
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
                photoGrid(items: summary.keepItems)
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

                photoGrid(items: summary.backupItems)
            }
        }
    }

    private func photoGrid(items: [PickResultItem]) -> some View {
        LazyVGrid(columns: columns, spacing: 12) {
            ForEach(items) { item in
                VStack(spacing: 8) {
                    Button {
                        previewItem = item
                    } label: {
                        PhotoThumbnailView(
                            imageData: imageData(for: item.assetID),
                            size: .large
                        )
                        .aspectRatio(1, contentMode: .fill)
                        .frame(maxWidth: .infinity)
                        .clipShape(.rect(cornerRadius: PicwiseTheme.thumbnailCornerRadius))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("View Photo")

                    NavigationLink(value: item.groupID) {
                        Label("Group", systemImage: "rectangle.stack")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
    }

    private func imageData(for assetID: UUID) -> Data? {
        reviewImageDataByAssetID[assetID] ?? thumbnailDataByAssetID[assetID]
    }

    private var totalCount: Int {
        summary.keepAssetIDs.count + summary.backupAssetIDs.count
    }
}

struct PhotoPreviewSheet: View {
    static let imageScaling: PhotoImageScaling = .fit

    let imageData: Data?

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()
                PhotoThumbnailView(
                    imageData: imageData,
                    size: .large,
                    imageScaling: Self.imageScaling
                )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding()
            }
            .navigationTitle("Photo")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
