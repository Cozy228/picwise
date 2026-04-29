import Foundation
import CryptoKit
@preconcurrency import PhotosUI
import SwiftUI

nonisolated struct SelectedPhotoLoadResult: Identifiable, Equatable, Sendable {
    let id: UUID
    let filename: String?
    let data: Data?
    let errorDescription: String?
    let creationDate: Date?
    let selectionIndex: Int?

    init(
        id: UUID,
        filename: String?,
        data: Data?,
        errorDescription: String?,
        creationDate: Date? = nil,
        selectionIndex: Int? = nil
    ) {
        self.id = id
        self.filename = filename
        self.data = data
        self.errorDescription = errorDescription
        self.creationDate = creationDate
        self.selectionIndex = selectionIndex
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
        for (index, item) in items.enumerated() {
            try await onResult(await load(item: item, selectionIndex: index))
        }
    }

    private func load(item: PhotosPickerItem, selectionIndex: Int) async -> SelectedPhotoLoadResult {
        let id = Self.stableID(itemIdentifier: item.itemIdentifier, selectionIndex: selectionIndex)
        do {
            let data = try await item.loadTransferable(type: Data.self)
            let metadata = data.map(ImageMetadataReader.read)
            return SelectedPhotoLoadResult(
                id: id,
                filename: item.itemIdentifier,
                data: data,
                errorDescription: data == nil ? "No data returned." : nil,
                creationDate: metadata?.creationDate,
                selectionIndex: selectionIndex
            )
        } catch {
            return SelectedPhotoLoadResult(
                id: id,
                filename: item.itemIdentifier,
                data: nil,
                errorDescription: error.localizedDescription,
                selectionIndex: selectionIndex
            )
        }
    }

    private nonisolated static func stableID(itemIdentifier: String?, selectionIndex: Int) -> UUID {
        let key = itemIdentifier ?? "selection-\(selectionIndex)"
        let digest = SHA256.hash(data: Data(key.utf8))
        var bytes = Array(digest.prefix(16))
        bytes[6] = (bytes[6] & 0x0F) | 0x50
        bytes[8] = (bytes[8] & 0x3F) | 0x80
        return UUID(uuid: (
            bytes[0], bytes[1], bytes[2], bytes[3],
            bytes[4], bytes[5], bytes[6], bytes[7],
            bytes[8], bytes[9], bytes[10], bytes[11],
            bytes[12], bytes[13], bytes[14], bytes[15]
        ))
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
