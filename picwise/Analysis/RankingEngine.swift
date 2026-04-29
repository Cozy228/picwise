import Foundation

nonisolated struct RankingEngine: Sendable {
    func rank(group: PhotoGroup, features: [PhotoFeature]) -> RankedGroup {
        let featureByID = Dictionary(uniqueKeysWithValues: features.map { ($0.assetID, $0) })
        let ranked = group.assetIDs.compactMap { assetID -> RankedAsset? in
            guard let feature = featureByID[assetID] else { return nil }
            return RankedAsset(
                assetID: assetID,
                score: score(feature),
                decision: .ignore,
                reasonCodes: reasonCodes(for: feature)
            )
        }
        .sorted { lhs, rhs in
            if lhs.score == rhs.score {
                return lhs.assetID.uuidString < rhs.assetID.uuidString
            }
            return lhs.score > rhs.score
        }

        if group.groupType == .single, let only = ranked.first {
            return RankedGroup(
                id: group.id,
                group: group,
                assets: [RankedAsset(assetID: only.assetID, score: only.score, decision: .single, reasonCodes: [])]
            )
        }

        let decided = ranked.enumerated().map { index, asset in
            RankedAsset(
                assetID: asset.assetID,
                score: asset.score,
                decision: decision(for: index, asset: asset, ranked: ranked),
                reasonCodes: asset.reasonCodes
            )
        }
        return RankedGroup(id: group.id, group: group, assets: decided)
    }

    private func decision(for index: Int, asset: RankedAsset, ranked: [RankedAsset]) -> PickDecision {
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
            faceScore = 0.6 * (feature.faceQuality ?? 0.5) + 0.4 * (feature.eyeOpenScore ?? 0.5)
        } else {
            faceScore = 0.5
        }

        var value = 0.40 * feature.blurScore
            + 0.25 * feature.exposureScore
            + 0.20 * faceScore
            + 0.10 * feature.contrastScore
            + 0.05 * 0.5

        if feature.blurScore < 0.25 {
            value -= 0.4
        }
        if feature.exposureScore < 0.25 {
            value -= 0.3
        }
        if (feature.eyeOpenScore ?? 1.0) < 0.25 {
            value -= 0.4
        }
        return value
    }

    private func reasonCodes(for feature: PhotoFeature) -> [ReasonCode] {
        var codes: [ReasonCode] = []
        if feature.blurScore >= 0.65 {
            codes.append(.sharper)
        }
        if feature.exposureScore >= 0.65 {
            codes.append(.betterExposure)
        }
        if (feature.eyeOpenScore ?? 0.5) >= 0.65 {
            codes.append(.eyesOpen)
        }
        if feature.contrastScore >= 0.45 {
            codes.append(.betterContrast)
        }
        if feature.faceCount > 0, (feature.faceQuality ?? 0) >= 0.65 {
            codes.append(.betterFaceQuality)
        }
        return codes
    }
}
