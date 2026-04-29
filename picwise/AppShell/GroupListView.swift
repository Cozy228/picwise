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
                VStack(alignment: .leading, spacing: 6) {
                    Text(groupTitle(group))
                        .font(.headline)
                    Text("\(group.assets.count) photos")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
            }
        }
        .navigationTitle("Groups")
        .toolbar {
            Button {
                showKeepList()
            } label: {
                Label("Keep List", systemImage: "checklist")
            }
        }
    }

    private func groupTitle(_ group: RankedGroup) -> String {
        switch group.group.groupType {
        case .similar:
            return "Similar Photos"
        case .single:
            return "Single Photo"
        }
    }
}
