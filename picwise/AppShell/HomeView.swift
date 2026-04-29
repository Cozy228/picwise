import SwiftUI
import PhotosUI

struct HomeView: View {
    let model: AppModel
    @State private var selectedItems: [PhotosPickerItem] = []
    @State private var showPrivacy = false
    @State private var showClearConfirmation = false
    @State private var showClearDone = false

    var body: some View {
        ScrollView {
            VStack(spacing: 40) {
                brandHeader
                pickerSection
                trustBadges
                Divider()
                    .padding(.horizontal, PicwiseTheme.contentPadding)
                actionsSection
            }
            .padding(.vertical, 24)
        }
        .navigationTitle("Picwise")
        .sheet(isPresented: $showPrivacy) {
            PrivacyInfoView()
        }
        .task {
            await model.refreshRestorableResultAvailability()
        }
        .confirmationDialog(
            "Clear All Local Data?",
            isPresented: $showClearConfirmation,
            titleVisibility: .visible
        ) {
            Button("Clear", role: .destructive) {
                Task {
                    try? await model.clearLocalData()
                    showClearDone = true
                }
            }
        } message: {
            Text("This removes cached thumbnails, analysis results, and preference history. Your Photos library is not affected.")
        }
        .alert("Data Cleared", isPresented: $showClearDone) { }
    }

    private var brandHeader: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "sparkle.magnifyingglass")
                    .font(.title)
                    .foregroundStyle(.accent)
                Text("Picwise")
                    .font(.largeTitle.bold())
            }

            Text("Select photos. Picwise finds similar shots and recommends the best ones — all on your device.")
                .font(.body)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, PicwiseTheme.contentPadding)
    }

    private var pickerSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            PhotosPicker(selection: $selectedItems, matching: .images) {
                Label("Select Photos", systemImage: "photo.stack")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .onChange(of: selectedItems) {
                model.analyzeSelectedItems(selectedItems)
            }

            if let selectionWarning = model.selectionWarning {
                Label(selectionWarningText(selectionWarning), systemImage: "exclamationmark.triangle")
                    .font(.footnote)
                    .foregroundStyle(.orange)

                if case .tooManyRecommended = selectionWarning {
                    HStack {
                        Button("Choose Fewer", systemImage: "photo.badge.minus") {
                            selectedItems = []
                            model.clearSelectionWarning()
                        }
                        .buttonStyle(.bordered)

                        Button("Continue", systemImage: "arrow.right") {
                            model.analyzeSelectedItems(selectedItems, allowAboveRecommended: true)
                        }
                        .buttonStyle(.borderedProminent)
                    }
                }
            }

            if let analysisErrorMessage = model.analysisErrorMessage {
                Label(analysisErrorMessage, systemImage: "exclamationmark.triangle")
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
        }
        .padding(.horizontal, PicwiseTheme.contentPadding)
    }

    private var trustBadges: some View {
        HStack(spacing: 20) {
            trustBadge(icon: "lock.iphone", text: "On-Device")
            trustBadge(icon: "icloud.slash", text: "No Upload")
            trustBadge(icon: "person.slash", text: "No Account")
        }
        .padding(.vertical, 12)
        .padding(.horizontal, PicwiseTheme.contentPadding)
        .modifier(GlassCardModifier())
        .padding(.horizontal, PicwiseTheme.contentPadding)
    }

    private func trustBadge(icon: String, text: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(.accent)
            Text(text)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private var actionsSection: some View {
        VStack(spacing: 12) {
            if model.canResumeLastResult {
                Button("Resume Last Result", systemImage: "clock.arrow.circlepath") {
                    Task {
                        await model.resumeLastResult()
                    }
                }
                .buttonStyle(.borderedProminent)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            Button("Privacy", systemImage: "hand.raised") {
                showPrivacy = true
            }
            .buttonStyle(.bordered)
            .frame(maxWidth: .infinity, alignment: .leading)

            Button("Clear Local Data", systemImage: "trash", role: .destructive) {
                showClearConfirmation = true
            }
            .buttonStyle(.bordered)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, PicwiseTheme.contentPadding)
    }

    private func selectionWarningText(_ result: SelectionValidationResult) -> String {
        switch result {
        case .accepted:
            ""
        case .tooFew(let minimum):
            "Select at least \(minimum) photos."
        case .tooManyRecommended(let maximum):
            "Picwise works best with \(maximum) photos or fewer."
        }
    }
}
