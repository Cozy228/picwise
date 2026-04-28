import SwiftUI

struct AnalysisProgressView: View {
    let progress: AnalysisProgress
    let cancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Analyzing")
                .font(.title.weight(.semibold))
            ProgressView(value: Double(progress.processedCount), total: Double(max(progress.totalCount, 1)))
            Text(progressText)
                .font(.body)
                .foregroundStyle(.secondary)
            Button("Cancel", action: cancel)
                .buttonStyle(.bordered)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(24)
        .navigationTitle("Analysis")
    }

    private var progressText: String {
        if progress.message.isEmpty {
            return "\(progress.processedCount) of \(progress.totalCount) photos"
        }
        return progress.message
    }
}
