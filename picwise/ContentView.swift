import SwiftUI

struct ContentView: View {
    @State private var model = AppModel()

    var body: some View {
        AppShellView(model: model)
    }
}

struct AppShellView: View {
    let model: AppModel
    @State private var path: [UUID] = []

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                switch model.screen {
                case .home:
                    HomeView(model: model)
                case .analyzing:
                    AnalysisProgressView(
                        progress: model.progress,
                        latestThumbnailData: model.latestThumbnailData,
                        cancel: { model.cancelAnalysis() }
                    )
                case .groups:
                    GroupListView(
                        groups: model.rankedGroups,
                        failedPhotoCount: model.failedPhotoCount,
                        startNewPick: {
                            path.removeAll()
                            model.startNewPick()
                        },
                        showKeepList: { model.showKeepList() },
                        thumbnailDataByAssetID: model.thumbnailDataByAssetID,
                        reviewImageDataByAssetID: model.reviewImageDataByAssetID,
                        setBest: { assetID, groupID in
                            Task { await model.setBest(assetID: assetID, inGroupID: groupID) }
                        },
                        markBackup: { assetID, groupID in
                            Task { await model.markBackup(assetID: assetID, inGroupID: groupID) }
                        },
                        markIgnore: { assetID, groupID in
                            Task { await model.markIgnore(assetID: assetID, inGroupID: groupID) }
                        }
                    )
                case .keepList:
                    KeepListView(
                        summary: model.keepSummary,
                        groups: model.rankedGroups,
                        thumbnailDataByAssetID: model.thumbnailDataByAssetID,
                        reviewImageDataByAssetID: model.reviewImageDataByAssetID,
                        backToGroups: {
                            path.removeAll()
                            model.backToGroups()
                        },
                        startNewPick: {
                            path.removeAll()
                            model.startNewPick()
                        },
                        setBest: { assetID, groupID in
                            Task { await model.setBest(assetID: assetID, inGroupID: groupID) }
                        },
                        markBackup: { assetID, groupID in
                            Task { await model.markBackup(assetID: assetID, inGroupID: groupID) }
                        },
                        markIgnore: { assetID, groupID in
                            Task { await model.markIgnore(assetID: assetID, inGroupID: groupID) }
                        }
                    )
                }
            }
            .animation(.smooth, value: model.screen)
        }
        .modifier(ScrollEdgeEffectModifier())
    }
}

private struct ScrollEdgeEffectModifier: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            content.scrollEdgeEffectStyle(.soft, for: .top)
        } else {
            content
        }
    }
}

#Preview {
    ContentView()
}
