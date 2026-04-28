import SwiftUI

struct HomeView: View {
    let model: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Picwise")
                        .font(.largeTitle.weight(.bold))
                    Text("Select photos. Picwise finds similar shots and recommends the best ones on your device.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                }

                VStack(alignment: .leading, spacing: 12) {
                    Button("Start Picking") {
                        model.startAnalyzing()
                    }
                    .buttonStyle(.borderedProminent)

                    if let selectionWarning = model.selectionWarning {
                        Text(selectionWarningText(selectionWarning))
                            .font(.footnote)
                            .foregroundStyle(.orange)
                    }
                }

                Divider()

                VStack(alignment: .leading, spacing: 12) {
                    Button("Privacy") {}
                        .buttonStyle(.bordered)
                    Button("Clear Local Data") {
                        model.cancelAnalysis()
                    }
                    .buttonStyle(.bordered)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(24)
        }
        .navigationTitle("Picwise")
    }

    private func selectionWarningText(_ result: SelectionValidationResult) -> String {
        switch result {
        case .accepted:
            return ""
        case .tooFew(let minimum):
            return "Select at least \(minimum) photos."
        case .tooManyRecommended(let maximum):
            return "Picwise works best with \(maximum) photos or fewer."
        }
    }
}
