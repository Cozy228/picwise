import SwiftUI

struct GroupListView: View {
    let groups: [RankedGroup]
    let showKeepList: () -> Void
    let thumbnailDataByAssetID: [UUID: Data]
    let setBest: (UUID, UUID) -> Void
    let markBackup: (UUID, UUID) -> Void
    let markIgnore: (UUID, UUID) -> Void

    var body: some View {
        List(groups) { group in
            NavigationLink {
                GroupDetailView(
                    group: group,
                    thumbnailDataByAssetID: thumbnailDataByAssetID,
                    setBest: setBest,
                    markBackup: markBackup,
                    markIgnore: markIgnore
                )
            } label: {
                groupRow(group)
            }
        }
        .navigationTitle("Groups")
        .toolbar {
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
}
