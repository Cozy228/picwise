import SwiftUI

struct PrivacyInfoView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 32) {
                    Image(systemName: "lock.shield.fill")
                        .font(.system(size: 56))
                        .foregroundStyle(.accent)
                        .padding(.top, 24)

                    Text("Your photos stay on your device.")
                        .font(.title3.bold())
                        .multilineTextAlignment(.center)

                    VStack(spacing: 24) {
                        privacyRow(
                            icon: "iphone",
                            title: "100% On-Device Analysis",
                            description: "All photo analysis runs locally using Apple's Vision framework. Nothing leaves your device."
                        )
                        privacyRow(
                            icon: "icloud.slash",
                            title: "No Cloud Upload",
                            description: "Picwise never uploads your photos, metadata, or analysis results to any server."
                        )
                        privacyRow(
                            icon: "person.slash",
                            title: "No Account Required",
                            description: "No sign-up, no login, no tracking. Just open and use."
                        )
                        privacyRow(
                            icon: "photo.badge.checkmark",
                            title: "Your Photos Stay Untouched",
                            description: "Picwise only reads photos you select. It never modifies or deletes anything from your library."
                        )
                    }
                    .padding(.horizontal, PicwiseTheme.contentPadding)
                }
                .padding(.bottom, 40)
            }
            .navigationTitle("Privacy")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", action: dismiss.callAsFunction)
                }
            }
        }
    }

    private func privacyRow(icon: String, title: String, description: String) -> some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(.accent)
                .frame(width: 32)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                Text(description)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
