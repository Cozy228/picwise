import SwiftUI
import UIKit

struct AnalysisProgressView: View {
    let progress: AnalysisProgress
    let latestThumbnailData: Data?
    let cancel: () -> Void
    @State private var showCancelConfirmation = false

    var body: some View {
        VStack(spacing: 32) {
            Spacer()

            thumbnailPreview

            VStack(spacing: 16) {
                Text("Analyzing on device...")
                    .font(.title2.bold())

                progressBar

                Text(progressText)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button("Cancel Analysis", systemImage: "xmark.circle", role: .destructive) {
                showCancelConfirmation = true
            }
            .buttonStyle(.bordered)
            .padding(.bottom, 24)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, PicwiseTheme.contentPadding)
        .navigationTitle("Analysis")
        .confirmationDialog(
            "Cancel Analysis?",
            isPresented: $showCancelConfirmation,
            titleVisibility: .visible
        ) {
            Button("Cancel Analysis", role: .destructive, action: cancel)
        } message: {
            Text("Current progress will be lost.")
        }
    }

    private var thumbnailPreview: some View {
        PhotoThumbnailView(
            imageData: latestThumbnailData,
            size: .medium
        )
    }

    private var progressBar: some View {
        let fraction = Double(progress.processedCount) / Double(max(progress.totalCount, 1))

        return GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(.quaternary)

                Capsule()
                    .fill(.accent)
                    .frame(width: geometry.size.width * fraction)
                    .animation(.smooth, value: progress.processedCount)
            }
        }
        .frame(height: 8)
    }

    private var progressText: String {
        if progress.processedCount >= progress.totalCount, !progress.message.isEmpty {
            return progress.message
        }
        if progress.totalCount == 0 {
            return progress.message.isEmpty ? "Preparing..." : progress.message
        }
        return "\(progress.processedCount) of \(progress.totalCount) photos"
    }
}
