import Foundation
@preconcurrency import PhotosUI
import SwiftUI

nonisolated struct SelectedPhotoLoadResult: Identifiable, Equatable, Sendable {
    let id: UUID
    let filename: String?
    let data: Data?
    let errorDescription: String?
    let creationDate: Date?

    init(
        id: UUID,
        filename: String?,
        data: Data?,
        errorDescription: String?,
        creationDate: Date? = nil
    ) {
        self.id = id
        self.filename = filename
        self.data = data
        self.errorDescription = errorDescription
        self.creationDate = creationDate
    }
}

@MainActor
protocol SelectedPhotoLoading: AnyObject {
    func load(items: [PhotosPickerItem]) async -> [SelectedPhotoLoadResult]
    func load(
        items: [PhotosPickerItem],
        onResult: (SelectedPhotoLoadResult) async throws -> Void
    ) async rethrows
}

@MainActor
final class SelectedPhotoLoader: SelectedPhotoLoading {
    func load(items: [PhotosPickerItem]) async -> [SelectedPhotoLoadResult] {
        var results: [SelectedPhotoLoadResult] = []
        await load(items: items) { result in
            results.append(result)
        }
        return results
    }

    func load(
        items: [PhotosPickerItem],
        onResult: (SelectedPhotoLoadResult) async throws -> Void
    ) async rethrows {
        for item in items {
            try await onResult(await load(item: item))
        }
    }

    private func load(item: PhotosPickerItem) async -> SelectedPhotoLoadResult {
        do {
            let data = try await item.loadTransferable(type: Data.self)
            let metadata = data.map(ImageMetadataReader.read)
            return SelectedPhotoLoadResult(
                id: UUID(),
                filename: item.itemIdentifier,
                data: data,
                errorDescription: data == nil ? "No data returned." : nil,
                creationDate: metadata?.creationDate
            )
        } catch {
            return SelectedPhotoLoadResult(
                id: UUID(),
                filename: item.itemIdentifier,
                data: nil,
                errorDescription: error.localizedDescription
            )
        }
    }
}

extension SelectedPhotoLoading {
    func load(
        items: [PhotosPickerItem],
        onResult: (SelectedPhotoLoadResult) async throws -> Void
    ) async rethrows {
        let results = await load(items: items)
        for result in results {
            try await onResult(result)
        }
    }
}
