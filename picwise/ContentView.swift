//
//  ContentView.swift
//  picwise
//
//  Created by Ziyu Cai on 2026/4/27.
//

import SwiftUI

struct ContentView: View {
    @State private var model = AppModel()

    var body: some View {
        AppShellView(model: model)
    }
}

struct AppShellView: View {
    let model: AppModel

    var body: some View {
        NavigationStack {
            switch model.screen {
            case .home:
                HomeView(model: model)
            case .analyzing:
                AnalysisProgressView(progress: model.progress, cancel: {
                    model.cancelAnalysis()
                })
            case .groups:
                GroupListView(groups: model.rankedGroups)
            case .keepList:
                KeepListView(summary: PickResultProjection.project(groups: model.rankedGroups, overrides: []))
            }
        }
    }
}

#Preview {
    ContentView()
}
