import SwiftUI

struct GroupListView: View {
    let groups: [RankedGroup]

    var body: some View {
        List(groups) { group in
            NavigationLink {
                GroupDetailView(group: group)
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
