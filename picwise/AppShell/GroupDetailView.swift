import SwiftUI

struct GroupDetailView: View {
    let group: RankedGroup
    let thumbnailDataByAssetID: [UUID: Data]
    let reviewImageDataByAssetID: [UUID: Data]
    let setBest: (UUID, UUID) -> Void
    let markBackup: (UUID, UUID) -> Void
    let markIgnore: (UUID, UUID) -> Void

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                if let recommended = group.assets.first {
                    recommendedSection(recommended)
                }

                if group.assets.count > 1 {
                    otherPhotosSection
                }
            }
            .padding(PicwiseTheme.contentPadding)
        }
        .navigationTitle(group.group.groupType == .single ? "Photo" : "Group")
    }

    private func recommendedSection(_ asset: RankedAsset) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Recommended", systemImage: "star.fill")
                .font(.headline)
                .foregroundStyle(.accent)

            PhotoThumbnailView(
                imageData: reviewImageData(for: asset.assetID),
                size: .large
            )
            .aspectRatio(4 / 3, contentMode: .fill)
            .frame(maxWidth: .infinity)
            .clipShape(.rect(cornerRadius: PicwiseTheme.cardCornerRadius))

            scoreBar(score: asset.score, decision: asset.decision)

            Text(ExplanationEngine().explain(reasonCodes: asset.reasonCodes))
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }

    private var otherPhotosSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("All Photos")
                .font(.headline)

            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(group.assets, id: \.assetID) { asset in
                    assetCard(asset)
                }
            }
        }
    }

    private func assetCard(_ asset: RankedAsset) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            PhotoThumbnailView(
                imageData: reviewImageData(for: asset.assetID),
                size: .large
            )
            .aspectRatio(1, contentMode: .fill)
            .frame(maxWidth: .infinity)
            .clipShape(.rect(cornerRadius: PicwiseTheme.thumbnailCornerRadius))

            decisionBadge(asset.decision)
            scoreBar(score: asset.score, decision: asset.decision)

            Text(ExplanationEngine().explain(reasonCodes: asset.reasonCodes))
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)

            actionButtons(for: asset)
        }
    }

    private func decisionBadge(_ decision: PickDecision) -> some View {
        Text(decision.rawValue.capitalized)
            .font(.caption.bold())
            .foregroundStyle(PicwiseTheme.decisionColor(for: decision))
    }

    private func scoreBar(score: Float, decision: PickDecision) -> some View {
        let clampedScore = ScoreDisplay.clampedScore(score)
        let percentage = ScoreDisplay.percentage(score)
        return HStack(spacing: 8) {
            ProgressView(value: Double(clampedScore), total: 1.0)
                .tint(PicwiseTheme.decisionColor(for: decision))
            Text("\(percentage)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
        }
    }

    private func actionButtons(for asset: RankedAsset) -> some View {
        HStack(spacing: 8) {
            if asset.decision != .keep && asset.decision != .single {
                Button {
                    setBest(asset.assetID, group.id)
                } label: {
                    Image(systemName: "checkmark.circle")
                }
                .accessibilityLabel("Set as Best")
            }
            if asset.decision != .backup && asset.decision != .keep && asset.decision != .single {
                Button {
                    markBackup(asset.assetID, group.id)
                } label: {
                    Image(systemName: "tray")
                }
                .accessibilityLabel("Mark Backup")
            }
            if asset.decision != .ignore {
                Button {
                    markIgnore(asset.assetID, group.id)
                } label: {
                    Image(systemName: "xmark.circle")
                }
                .accessibilityLabel("Ignore")
            }
        }
        .buttonStyle(.bordered)
    }

    private func reviewImageData(for assetID: UUID) -> Data? {
        reviewImageDataByAssetID[assetID] ?? thumbnailDataByAssetID[assetID]
    }
}

nonisolated enum ScoreDisplay {
    static func clampedScore(_ score: Float) -> Float {
        min(max(score, 0), 1)
    }

    static func percentage(_ score: Float) -> Int {
        Int((clampedScore(score) * 100).rounded())
    }
}
