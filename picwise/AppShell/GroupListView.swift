import SwiftUI

struct GroupListView: View {
    let groups: [RankedGroup]
    let failedPhotoCount: Int
    let startNewPick: () -> Void
    let showKeepList: () -> Void
    let thumbnailDataByAssetID: [UUID: Data]
    let reviewImageDataByAssetID: [UUID: Data]
    let setBest: (UUID, UUID) -> Void
    let markBackup: (UUID, UUID) -> Void
    let markIgnore: (UUID, UUID) -> Void

    var body: some View {
        List {
            if failedPhotoCount > 0 {
                Section {
                    Label(failedPhotoMessage, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.secondary)
                }
            }

            ForEach(groups) { group in
                NavigationLink(value: group.id) {
                    groupRow(group)
                }
            }
        }
        .navigationTitle("Groups")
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
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("New Pick", systemImage: "plus", action: startNewPick)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Keep List", systemImage: "checklist", action: showKeepList)
            }
        }
    }

    private func groupRow(_ group: RankedGroup) -> some View {
        HStack(spacing: 12) {
            coverThumbnail(for: group)

            VStack(alignment: .leading, spacing: 4) {
                Label(groupTitle(group), systemImage: groupIcon(group))
                    .font(.headline)
                Text("\(group.assets.count) photos")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }

    private func coverThumbnail(for group: RankedGroup) -> some View {
        let coverID = group.assets.first?.assetID
        return PhotoThumbnailView(
            imageData: coverID.flatMap { thumbnailDataByAssetID[$0] },
            size: .small
        )
    }

    private func groupTitle(_ group: RankedGroup) -> String {
        switch group.group.groupType {
        case .similar: "Similar Photos"
        case .single: "Single Photo"
        }
    }

    private func groupIcon(_ group: RankedGroup) -> String {
        switch group.group.groupType {
        case .similar: "photo.on.rectangle"
        case .single: "photo"
        }
    }

    private var failedPhotoMessage: String {
        if failedPhotoCount == 1 {
            "1 photo could not be analyzed."
        } else {
            "\(failedPhotoCount) photos could not be analyzed."
        }
    }
}
