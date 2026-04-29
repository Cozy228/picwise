import Foundation

nonisolated struct RankingEngine: Sendable {
    func rank(group: PhotoGroup, features: [PhotoFeature]) -> RankedGroup {
        let featureByID = Dictionary(uniqueKeysWithValues: features.map { ($0.assetID, $0) })
        let orderByAssetID = Dictionary(uniqueKeysWithValues: group.assetIDs.enumerated().map { ($0.element, $0.offset) })
        let scored = group.assetIDs.compactMap { assetID -> ScoredAsset? in
            guard let feature = featureByID[assetID] else { return nil }
            return ScoredAsset(
                assetID: assetID,
                score: score(feature),
                feature: feature
            )
        }
        .sorted { lhs, rhs in
            if lhs.score == rhs.score {
                return orderByAssetID[lhs.assetID, default: .max] < orderByAssetID[rhs.assetID, default: .max]
            }
            return lhs.score > rhs.score
        }

        if group.groupType == .single, let only = scored.first {
            return RankedGroup(
                id: group.id,
                group: group,
                assets: [RankedAsset(assetID: only.assetID, score: only.score, decision: .single, reasonCodes: [])]
            )
        }

        let decided = scored.enumerated().map { index, asset in
            RankedAsset(
                assetID: asset.assetID,
                score: asset.score,
                decision: decision(for: index, asset: asset, ranked: scored),
                reasonCodes: reasonCodes(
                    for: asset,
                    comparedTo: comparisonAsset(for: index, ranked: scored)
                )
            )
        }
        return RankedGroup(id: group.id, group: group, assets: decided)
    }

    private func decision(for index: Int, asset: ScoredAsset, ranked: [ScoredAsset]) -> PickDecision {
        if index == 0 {
            return .keep
        }
        if index == 1, let best = ranked.first, best.score - asset.score <= 0.12 {
            return .backup
        }
        return .ignore
    }

    private func score(_ feature: PhotoFeature) -> Float {
        let faceScore: Float
        if feature.faceCount > 0 {
            faceScore = 0.45 * (feature.faceQuality ?? 0.5)
                + 0.35 * (feature.eyeOpenScore ?? 0.5)
                + 0.20 * (feature.faceSharpness ?? 0.5)
        } else {
            faceScore = 0.5
        }

        var value = 0.40 * feature.blurScore
            + 0.25 * feature.exposureScore
            + 0.20 * faceScore
            + 0.10 * feature.contrastScore
            + 0.05 * (feature.compositionScore ?? 0.5)

        if feature.blurScore < 0.25 {
            value -= 0.4
        }
        if feature.exposureScore < 0.25 {
            value -= 0.3
        }
        if (feature.eyeOpenScore ?? 1.0) < 0.25 {
            value -= 0.4
        }
        if (feature.faceSharpness ?? 1.0) < 0.25 {
            value -= 0.3
        }
        return value
    }

    private func comparisonAsset(for index: Int, ranked: [ScoredAsset]) -> ScoredAsset? {
        if index == 0 {
            return ranked.dropFirst().first
        }
        return ranked.first
    }

    private func reasonCodes(for asset: ScoredAsset, comparedTo comparison: ScoredAsset?) -> [ReasonCode] {
        guard let comparison else { return [] }
        let feature = asset.feature
        let baseline = comparison.feature
        var codes: [ReasonCode] = []
        if feature.blurScore > baseline.blurScore + 0.05 {
            codes.append(.sharper)
        }
        if feature.exposureScore > baseline.exposureScore + 0.05 {
            codes.append(.betterExposure)
        }
        if (feature.eyeOpenScore ?? 0.5) > (baseline.eyeOpenScore ?? 0.5) + 0.05 {
            codes.append(.eyesOpen)
        }
        if feature.contrastScore > baseline.contrastScore + 0.05 {
            codes.append(.betterContrast)
        }
        if feature.faceCount > 0, (feature.faceQuality ?? 0) > (baseline.faceQuality ?? 0) + 0.05 {
            codes.append(.betterFaceQuality)
        }
        if asset.score < comparison.score, codes.isEmpty {
            codes.append(.similarButLowerQuality)
        }
        return codes
    }
}

private struct ScoredAsset {
    let assetID: UUID
    let score: Float
    let feature: PhotoFeature
}
