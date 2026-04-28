import Foundation
import PhotosUI
import SwiftUI

struct SelectedPhotoLoadResult: Identifiable, Equatable {
    let id: UUID
    let filename: String?
    let data: Data?
    let errorDescription: String?
}

actor SelectedPhotoLoader {
    func load(items: [PhotosPickerItem]) async -> [SelectedPhotoLoadResult] {
        var results: [SelectedPhotoLoadResult] = []
        for item in items {
            do {
                let data = try await item.loadTransferable(type: Data.self)
                results.append(
                    SelectedPhotoLoadResult(
                        id: UUID(),
                        filename: item.itemIdentifier,
                        data: data,
                        errorDescription: data == nil ? "No data returned." : nil
                    )
                )
            } catch {
                results.append(
                    SelectedPhotoLoadResult(
                        id: UUID(),
                        filename: item.itemIdentifier,
                        data: nil,
                        errorDescription: error.localizedDescription
                    )
                )
            }
        }
        return results
    }
}
