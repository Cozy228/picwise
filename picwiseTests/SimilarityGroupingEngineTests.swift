import Testing
import Foundation
@testable import picwise

struct SimilarityGroupingEngineTests {
    @Test func groupsNearbySimilarPhotos() {
        let base = Date(timeIntervalSince1970: 100)
        let assets = [
            asset(at: base),
            asset(at: base.addingTimeInterval(3)),
            asset(at: base.addingTimeInterval(90))
        ]
        let distances: [FeatureDistanceKey: Float] = [
            .init(assets[0].id, assets[1].id): 0.25,
            .init(assets[0].id, assets[2].id): 0.90,
            .init(assets[1].id, assets[2].id): 0.88
        ]

        let groups = SimilarityGroupingEngine(timeBucketGap: 30, featureDistanceThreshold: 0.35)
            .group(assets: assets, distances: distances)

        #expect(groups.map(\.assetIDs.count) == [2, 1])
        #expect(groups[0].groupType == .similar)
        #expect(groups[1].groupType == .single)
    }

    @Test func groupIdentifiersUseFirstAssetForStableResults() {
        let base = Date(timeIntervalSince1970: 100)
        let assets = [
            asset(at: base),
            asset(at: base.addingTimeInterval(1))
        ]
        let groups = SimilarityGroupingEngine(timeBucketGap: 30, featureDistanceThreshold: 0.35)
            .group(assets: assets, distances: [
                .init(assets[0].id, assets[1].id): 0.1
            ])

        #expect(groups.first?.id == assets[0].id)
    }

    @Test func missingDatesUseSelectionOrderInsteadOfCollapsingToOneTime() {
        let assets = [
            asset(selectionIndex: 0),
            asset(selectionIndex: 1),
            asset(selectionIndex: 2)
        ]
        let distances: [FeatureDistanceKey: Float] = [
            .init(assets[0].id, assets[1].id): 0.1,
            .init(assets[0].id, assets[2].id): 0.1,
            .init(assets[1].id, assets[2].id): 0.9
        ]

        let groups = SimilarityGroupingEngine(timeBucketGap: 30, featureDistanceThreshold: 0.35)
            .group(assets: assets, distances: distances)

        #expect(groups.map { $0.assetIDs } == [[assets[0].id, assets[1].id], [assets[2].id]])
    }

    private func asset(at date: Date) -> PickAsset {
        PickAsset(id: UUID(), sourceIdentifier: nil, originalFilename: nil, width: 100, height: 100, creationDate: date)
    }

    private func asset(selectionIndex: Int) -> PickAsset {
        PickAsset(
            id: UUID(),
            sourceIdentifier: nil,
            originalFilename: nil,
            width: 100,
            height: 100,
            creationDate: nil,
            selectionIndex: selectionIndex
        )
    }
}
