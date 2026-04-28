# Picwise MVP Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build Picwise v0.1 so a user can select 10 to 80 photos, run local analysis, review similar-photo groups, override the recommended best shot, and see the final recommended keep list.

**Architecture:** Keep the first release small: pure SwiftUI shell, testable domain and analysis engines, Vision and PhotosUI isolated at the edges, JSON/file cache storage only. The UI owns navigation state through a single `@Observable` app model while analysis and storage stay outside views.

**Tech Stack:** SwiftUI, Swift Testing, XCTest UI tests, PhotosUI `PhotosPicker`, Vision feature prints and face requests, Core Image/Core Graphics/ImageIO, Accelerate/vImage where useful, Swift Concurrency, JSON file storage.

---

## Assumptions

- `docs/MVP.md` is the v0.1 source of truth. `docs/PRD.md` and `docs/Techstack.md` are supporting context only.
- Current project target is iOS 26.4. Use modern SwiftUI and Observation directly; do not add iOS 16 compatibility code.
- New Swift files under `picwise/`, `picwiseTests/`, and `picwiseUITests/` are included by Xcode file-system synchronized groups. Do not edit `picwise.xcodeproj/project.pbxproj` unless a build proves a new file is not compiled.
- Keep code and comments in English. User-facing copy may be English for MVP because the existing MVP home copy is English; reason strings can be Chinese because `docs/MVP.md` specifies Chinese natural-language reasons.
- Do not add cloud services, account system, photo deletion, full-library indexing, custom Core ML models, or social-media workflows.
- The previous Xcode project warning source was removed on 2026-04-28: an invalid empty nested `picwise/picwise.xcodeproj` directory. The generated launch screenshot/performance UI templates were replaced with an opt-in launch smoke test.

## Verification Commands

Use these commands throughout implementation:

```bash
xcodebuild test -project picwise.xcodeproj -scheme picwise -destination 'platform=iOS Simulator,name=iPhone 17 Pro,OS=26.4'
```

For focused test iteration, use test filters:

```bash
xcodebuild test -project picwise.xcodeproj -scheme picwise -destination 'platform=iOS Simulator,name=iPhone 17 Pro,OS=26.4' -only-testing:picwiseTests/RankingEngineTests
```

Expected RED state: the new test fails because the target type or behavior does not exist yet.
Expected GREEN state: the focused test passes, then the full command passes.

## File Structure

Create these production files:

- `picwise/Domain/PickModels.swift` - shared domain models, status enums, decision enums, reason codes.
- `picwise/Domain/PickResultProjection.swift` - converts ranked groups and overrides into the keep-list summary.
- `picwise/PhotoImport/SelectionPolicy.swift` - validates selected photo counts and user-facing warnings.
- `picwise/PhotoImport/SelectedPhotoLoader.swift` - loads `PhotosPickerItem` image data without requesting full-library access.
- `picwise/PhotoImport/ImageDownsampler.swift` - downsample images off the main actor with ImageIO.
- `picwise/Analysis/BasicQualityAnalyzer.swift` - blur, exposure, contrast, overexposed, and underexposed metrics.
- `picwise/Analysis/FaceAnalyzer.swift` - Vision face count, face quality, eye-open approximation, and safe no-face behavior.
- `picwise/Analysis/FeaturePrintExtractor.swift` - Vision feature print extraction and distance calculation.
- `picwise/Analysis/SimilarityGroupingEngine.swift` - deterministic time bucket plus feature distance grouping.
- `picwise/Analysis/RankingEngine.swift` - group-level keep, backup, ignore, and single decisions.
- `picwise/Analysis/ExplanationEngine.swift` - rule-based short reasons from reason codes.
- `picwise/Analysis/AnalysisPipeline.swift` - cancellable foreground pipeline with progress events.
- `picwise/Storage/SessionStore.swift` - JSON session/result persistence.
- `picwise/Storage/PreferenceEventStore.swift` - stores user override events.
- `picwise/Storage/CacheStore.swift` - removes cached thumbnails/features and session files for Clear Local Data.
- `picwise/AppShell/AppModel.swift` - `@Observable` navigation, selection, analysis, and override state.
- `picwise/AppShell/HomeView.swift` - start, privacy, and clear-local-data entry points.
- `picwise/AppShell/AnalysisProgressView.swift` - local analysis progress and cancel action.
- `picwise/AppShell/GroupListView.swift` - grouped results.
- `picwise/AppShell/GroupDetailView.swift` - large recommended image, thumbnails, and override actions.
- `picwise/AppShell/KeepListView.swift` - final recommended keep summary.
- `picwise/AppShell/PhotoThumbnailView.swift` - bounded thumbnail display with accessibility labels.
- Modify `picwise/ContentView.swift` - replace hello-world with `AppShellView`.

Create these test files:

- `picwiseTests/Fixtures/SyntheticImageFactory.swift` - creates deterministic test images.
- `picwiseTests/Fixtures/StubAnalyzers.swift` - stub analyzers for pipeline tests.
- `picwiseTests/DomainModelTests.swift`
- `picwiseTests/SelectionPolicyTests.swift`
- `picwiseTests/ImageDownsamplerTests.swift`
- `picwiseTests/BasicQualityAnalyzerTests.swift`
- `picwiseTests/SimilarityGroupingEngineTests.swift`
- `picwiseTests/RankingEngineTests.swift`
- `picwiseTests/ExplanationEngineTests.swift`
- `picwiseTests/PickResultProjectionTests.swift`
- `picwiseTests/PreferenceEventStoreTests.swift`
- `picwiseTests/SessionStoreTests.swift`
- `picwiseTests/AnalysisPipelineTests.swift`
- `picwiseTests/AppModelTests.swift`
- Modify `picwiseUITests/picwiseUITests.swift` - replace template smoke test with home-screen assertions.

## Task 1: Domain Models

**Files:**
- Create: `picwise/Domain/PickModels.swift`
- Test: `picwiseTests/DomainModelTests.swift`

- [ ] **Step 1: Write the failing tests**

```swift
import Testing
import Foundation
@testable import picwise

struct DomainModelTests {
    @Test func singlePhotoGroupUsesSingleDecision() {
        let group = PhotoGroup(id: UUID(), assetIDs: [UUID()], groupType: .single)
        #expect(group.groupType == .single)
        #expect(PickDecision.single.rawValue == "single")
    }

    @Test func rankedAssetIsStableAndIdentifiableByAssetID() {
        let assetID = UUID()
        let ranked = RankedAsset(
            assetID: assetID,
            score: 0.82,
            decision: .keep,
            reasonCodes: [.sharper, .betterExposure]
        )

        #expect(ranked.assetID == assetID)
        #expect(ranked.reasonCodes == [.sharper, .betterExposure])
    }
}
```

- [ ] **Step 2: Verify RED**

Run:

```bash
xcodebuild test -project picwise.xcodeproj -scheme picwise -destination 'platform=iOS Simulator,name=iPhone 17 Pro,OS=26.4' -only-testing:picwiseTests/DomainModelTests
```

Expected: FAIL because `PhotoGroup`, `PickDecision`, `RankedAsset`, or `ReasonCode` is not defined.

- [ ] **Step 3: Implement minimal models**

Use value types and stable IDs:

```swift
import Foundation
import CoreGraphics

struct PickSession: Identifiable, Codable, Equatable {
    let id: UUID
    let createdAt: Date
    var status: PickSessionStatus
    var assetIDs: [UUID]
}

enum PickSessionStatus: String, Codable, Equatable {
    case selecting
    case analyzing
    case completed
    case cancelled
}

struct PickAsset: Identifiable, Codable, Equatable {
    let id: UUID
    let sourceIdentifier: String?
    let originalFilename: String?
    let width: Int
    let height: Int
    let creationDate: Date?
}

struct PhotoFeature: Codable, Equatable {
    let assetID: UUID
    let blurScore: Float
    let exposureScore: Float
    let contrastScore: Float
    let faceCount: Int
    let faceQuality: Float?
    let eyeOpenScore: Float?
    let featurePrintData: Data?
    let createdAt: Date
}

struct PhotoGroup: Identifiable, Codable, Equatable {
    let id: UUID
    var assetIDs: [UUID]
    var groupType: PhotoGroupType
}

enum PhotoGroupType: String, Codable, Equatable {
    case similar
    case single
}

enum PickDecision: String, Codable, Equatable {
    case keep
    case backup
    case ignore
    case single
}

struct RankedAsset: Codable, Equatable {
    let assetID: UUID
    let score: Float
    let decision: PickDecision
    let reasonCodes: [ReasonCode]
}

struct RankedGroup: Identifiable, Codable, Equatable {
    let id: UUID
    let group: PhotoGroup
    var assets: [RankedAsset]
}

enum ReasonCode: String, Codable, Equatable {
    case sharper
    case betterExposure
    case betterFaceQuality
    case eyesOpen
    case lessBlur
    case betterContrast
    case similarButLowerQuality
}
```

- [ ] **Step 4: Verify GREEN**

Run the focused test, then the full verification command.

- [ ] **Step 5: Commit**

```bash
git add picwise/Domain/PickModels.swift picwiseTests/DomainModelTests.swift
git commit -m "feat: add picwise domain models"
```

## Task 2: Selection Policy

**Files:**
- Create: `picwise/PhotoImport/SelectionPolicy.swift`
- Test: `picwiseTests/SelectionPolicyTests.swift`

- [ ] **Step 1: Write the failing tests**

```swift
import Testing
@testable import picwise

struct SelectionPolicyTests {
    @Test func rejectsFewerThanTenPhotos() {
        let result = SelectionPolicy().validateSelection(count: 9)
        #expect(result == .tooFew(minimum: 10))
    }

    @Test func acceptsTenToEightyPhotos() {
        #expect(SelectionPolicy().validateSelection(count: 10) == .accepted)
        #expect(SelectionPolicy().validateSelection(count: 80) == .accepted)
    }

    @Test func warnsButDoesNotRejectAboveEightyPhotos() {
        let result = SelectionPolicy().validateSelection(count: 100)
        #expect(result == .tooManyRecommended(maximum: 80))
    }
}
```

- [ ] **Step 2: Verify RED**

Expected: FAIL because `SelectionPolicy` and `SelectionValidationResult` do not exist.

- [ ] **Step 3: Implement minimal policy**

```swift
struct SelectionPolicy {
    let minimumCount = 10
    let recommendedMaximumCount = 80

    func validateSelection(count: Int) -> SelectionValidationResult {
        if count < minimumCount {
            return .tooFew(minimum: minimumCount)
        }
        if count > recommendedMaximumCount {
            return .tooManyRecommended(maximum: recommendedMaximumCount)
        }
        return .accepted
    }
}

enum SelectionValidationResult: Equatable {
    case accepted
    case tooFew(minimum: Int)
    case tooManyRecommended(maximum: Int)
}
```

- [ ] **Step 4: Verify GREEN**

Run focused test, then full verification.

- [ ] **Step 5: Commit**

```bash
git add picwise/PhotoImport/SelectionPolicy.swift picwiseTests/SelectionPolicyTests.swift
git commit -m "feat: validate photo selection size"
```

## Task 3: Image Downsampling

**Files:**
- Create: `picwise/PhotoImport/ImageDownsampler.swift`
- Create: `picwiseTests/Fixtures/SyntheticImageFactory.swift`
- Test: `picwiseTests/ImageDownsamplerTests.swift`

- [ ] **Step 1: Write failing tests**

```swift
import Testing
import UIKit
@testable import picwise

struct ImageDownsamplerTests {
    @Test func downsampleKeepsLongestSideWithinLimit() async throws {
        let data = try SyntheticImageFactory.jpegData(width: 1200, height: 800, color: .red)
        let image = try await ImageDownsampler().downsample(data: data, maxPixelSize: 256)

        #expect(max(image.size.width, image.size.height) <= 256.0)
    }

    @Test func invalidImageDataReturnsNil() async throws {
        let image = try await ImageDownsampler().downsample(data: Data("bad".utf8), maxPixelSize: 256)
        #expect(image == nil)
    }
}
```

- [ ] **Step 2: Verify RED**

Expected: FAIL because `SyntheticImageFactory` or `ImageDownsampler` does not exist.

- [ ] **Step 3: Implement deterministic test fixture**

```swift
import UIKit

enum SyntheticImageFactory {
    static func jpegData(width: Int, height: Int, color: UIColor) throws -> Data {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format)
        let image = renderer.image { context in
            color.setFill()
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        }
        return try #require(image.jpegData(compressionQuality: 0.95))
    }
}
```

- [ ] **Step 4: Implement downsampler off the main actor**

```swift
import ImageIO
import UIKit

actor ImageDownsampler {
    func downsample(data: Data, maxPixelSize: CGFloat) async throws -> UIImage? {
        try Task.checkCancellation()

        let sourceOptions: [CFString: Any] = [
            kCGImageSourceShouldCache: false
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, sourceOptions as CFDictionary) else {
            return nil
        }

        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true
        ]

        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return nil
        }
        return UIImage(cgImage: cgImage)
    }
}
```

- [ ] **Step 5: Verify GREEN**

Run focused test, then full verification.

- [ ] **Step 6: Commit**

```bash
git add picwise/PhotoImport/ImageDownsampler.swift picwiseTests/Fixtures/SyntheticImageFactory.swift picwiseTests/ImageDownsamplerTests.swift
git commit -m "feat: downsample selected images"
```

## Task 4: Basic Quality Analyzer

**Files:**
- Create: `picwise/Analysis/BasicQualityAnalyzer.swift`
- Test: `picwiseTests/BasicQualityAnalyzerTests.swift`

- [ ] **Step 1: Write failing tests**

```swift
import Testing
import UIKit
@testable import picwise

struct BasicQualityAnalyzerTests {
    @Test func overexposedImageHasLowerExposureScore() async throws {
        let normal = try SyntheticImageFactory.jpegData(width: 512, height: 512, color: UIColor(white: 0.45, alpha: 1))
        let bright = try SyntheticImageFactory.jpegData(width: 512, height: 512, color: .white)
        let analyzer = BasicQualityAnalyzer()

        let normalScore = try await analyzer.analyze(imageData: normal).exposureScore
        let brightScore = try await analyzer.analyze(imageData: bright).exposureScore

        #expect(brightScore < normalScore)
    }

    @Test func flatImageHasLowerContrastScoreThanStripedImage() async throws {
        let flat = try SyntheticImageFactory.jpegData(width: 512, height: 512, color: UIColor(white: 0.5, alpha: 1))
        let striped = try SyntheticImageFactory.stripedJPEGData(width: 512, height: 512)
        let analyzer = BasicQualityAnalyzer()

        #expect(try await analyzer.analyze(imageData: flat).contrastScore < try await analyzer.analyze(imageData: striped).contrastScore)
    }
}
```

- [ ] **Step 2: Verify RED**

Expected: FAIL because `BasicQualityAnalyzer`, `BasicQuality`, or `stripedJPEGData` does not exist.

- [ ] **Step 3: Add fixture helper**

```swift
static func stripedJPEGData(width: Int, height: Int) throws -> Data {
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    let renderer = UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format)
    let image = renderer.image { context in
        for x in stride(from: 0, to: width, by: 16) {
            (x / 16).isMultiple(of: 2) ? UIColor.black.setFill() : UIColor.white.setFill()
            context.fill(CGRect(x: x, y: 0, width: 16, height: height))
        }
    }
    return try #require(image.jpegData(compressionQuality: 0.95))
}
```

- [ ] **Step 4: Implement minimal analyzer**

Use Core Image or Core Graphics to compute luma samples. Keep the first version deterministic and simple; only introduce Accelerate if the focused tests are green and performance tests require it.

```swift
struct BasicQuality: Codable, Equatable {
    let blurScore: Float
    let exposureScore: Float
    let contrastScore: Float
    let overexposedRatio: Float
    let underexposedRatio: Float
}

actor BasicQualityAnalyzer {
    func analyze(imageData: Data) async throws -> BasicQuality {
        try Task.checkCancellation()
        guard let image = UIImage(data: imageData)?.cgImage else {
            throw BasicQualityAnalyzerError.invalidImageData
        }
        let samples = LumaSampler.sample(cgImage: image, maxDimension: 128)
        return BasicQuality(
            blurScore: LumaSampler.edgeVariance(samples),
            exposureScore: LumaSampler.exposureScore(samples),
            contrastScore: LumaSampler.standardDeviation(samples),
            overexposedRatio: LumaSampler.ratio(samples, above: 0.98),
            underexposedRatio: LumaSampler.ratio(samples, below: 0.02)
        )
    }
}

enum BasicQualityAnalyzerError: Error {
    case invalidImageData
}
```

- [ ] **Step 5: Verify GREEN**

Run focused test, then full verification.

- [ ] **Step 6: Commit**

```bash
git add picwise/Analysis/BasicQualityAnalyzer.swift picwiseTests/BasicQualityAnalyzerTests.swift picwiseTests/Fixtures/SyntheticImageFactory.swift
git commit -m "feat: score basic photo quality"
```

## Task 5: Ranking and Explanation Engines

**Files:**
- Create: `picwise/Analysis/RankingEngine.swift`
- Create: `picwise/Analysis/ExplanationEngine.swift`
- Test: `picwiseTests/RankingEngineTests.swift`
- Test: `picwiseTests/ExplanationEngineTests.swift`

- [ ] **Step 1: Write failing ranking tests**

```swift
import Testing
import Foundation
@testable import picwise

struct RankingEngineTests {
    @Test func clearPhotoBecomesKeepOverBlurryPhoto() {
        let clear = feature(blur: 0.9, exposure: 0.8, contrast: 0.7)
        let blurry = feature(blur: 0.1, exposure: 0.8, contrast: 0.7)
        let group = PhotoGroup(id: UUID(), assetIDs: [clear.assetID, blurry.assetID], groupType: .similar)

        let ranked = RankingEngine().rank(group: group, features: [clear, blurry])

        #expect(ranked.assets.first?.assetID == clear.assetID)
        #expect(ranked.assets.first?.decision == .keep)
        #expect(ranked.assets.last?.decision == .ignore)
    }

    @Test func singlePhotoGroupIsSingleDecision() {
        let only = feature(blur: 0.4, exposure: 0.4, contrast: 0.4)
        let group = PhotoGroup(id: UUID(), assetIDs: [only.assetID], groupType: .single)

        let ranked = RankingEngine().rank(group: group, features: [only])

        #expect(ranked.assets == [RankedAsset(assetID: only.assetID, score: ranked.assets[0].score, decision: .single, reasonCodes: [])])
    }

    private func feature(blur: Float, exposure: Float, contrast: Float) -> PhotoFeature {
        PhotoFeature(
            assetID: UUID(),
            blurScore: blur,
            exposureScore: exposure,
            contrastScore: contrast,
            faceCount: 0,
            faceQuality: nil,
            eyeOpenScore: nil,
            featurePrintData: nil,
            createdAt: Date(timeIntervalSince1970: 0)
        )
    }
}
```

- [ ] **Step 2: Write failing explanation tests**

```swift
import Testing
@testable import picwise

struct ExplanationEngineTests {
    @Test func keepsReasonsShortAndReadable() {
        let text = ExplanationEngine().explain(reasonCodes: [.sharper, .betterExposure, .eyesOpen, .betterContrast])
        #expect(text == "这张更清晰，曝光更稳定，眼睛状态更自然。")
    }

    @Test func fallsBackToGeneralReason() {
        #expect(ExplanationEngine().explain(reasonCodes: []) == "这张在同组照片中整体质量更稳定。")
    }
}
```

- [ ] **Step 3: Verify RED**

Expected: FAIL because ranking and explanation engines do not exist.

- [ ] **Step 4: Implement minimal engines**

Ranking formula:

```swift
struct RankingEngine {
    func rank(group: PhotoGroup, features: [PhotoFeature]) -> RankedGroup {
        let featureByID = Dictionary(uniqueKeysWithValues: features.map { ($0.assetID, $0) })
        let ranked = group.assetIDs.compactMap { assetID -> RankedAsset? in
            guard let feature = featureByID[assetID] else { return nil }
            let score = score(feature)
            return RankedAsset(assetID: assetID, score: score, decision: .ignore, reasonCodes: reasonCodes(for: feature))
        }
        .sorted { $0.score > $1.score }

        if group.groupType == .single, let only = ranked.first {
            return RankedGroup(id: group.id, group: group, assets: [RankedAsset(assetID: only.assetID, score: only.score, decision: .single, reasonCodes: [])])
        }

        let decided = ranked.enumerated().map { index, asset in
            RankedAsset(
                assetID: asset.assetID,
                score: asset.score,
                decision: index == 0 ? .keep : (index == 1 && ranked[0].score - asset.score <= 0.12 ? .backup : .ignore),
                reasonCodes: asset.reasonCodes
            )
        }
        return RankedGroup(id: group.id, group: group, assets: decided)
    }

    private func score(_ feature: PhotoFeature) -> Float {
        let faceScore: Float = {
            guard feature.faceCount > 0 else { return 0.5 }
            return 0.6 * (feature.faceQuality ?? 0.5) + 0.4 * (feature.eyeOpenScore ?? 0.5)
        }()
        var value = 0.40 * feature.blurScore + 0.25 * feature.exposureScore + 0.20 * faceScore + 0.10 * feature.contrastScore + 0.05 * 0.5
        if feature.blurScore < 0.25 { value -= 0.4 }
        if feature.exposureScore < 0.25 { value -= 0.3 }
        if (feature.eyeOpenScore ?? 1.0) < 0.25 { value -= 0.4 }
        return value
    }
}
```

Explanation mapping:

```swift
struct ExplanationEngine {
    func explain(reasonCodes: [ReasonCode]) -> String {
        let parts = reasonCodes.prefix(3).map { code in
            switch code {
            case .sharper, .lessBlur: "这张更清晰"
            case .betterExposure: "曝光更稳定"
            case .betterFaceQuality: "人脸状态更好"
            case .eyesOpen: "眼睛状态更自然"
            case .betterContrast: "层次更清楚"
            case .similarButLowerQuality: "和推荐图相似，但质量略低"
            }
        }
        return parts.isEmpty ? "这张在同组照片中整体质量更稳定。" : parts.joined(separator: "，") + "。"
    }
}
```

- [ ] **Step 5: Verify GREEN**

Run both focused tests, then full verification.

- [ ] **Step 6: Commit**

```bash
git add picwise/Analysis/RankingEngine.swift picwise/Analysis/ExplanationEngine.swift picwiseTests/RankingEngineTests.swift picwiseTests/ExplanationEngineTests.swift
git commit -m "feat: rank grouped photos with reasons"
```

## Task 6: Similarity Grouping

**Files:**
- Create: `picwise/Analysis/SimilarityGroupingEngine.swift`
- Test: `picwiseTests/SimilarityGroupingEngineTests.swift`

- [ ] **Step 1: Write failing tests**

```swift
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

    private func asset(at date: Date) -> PickAsset {
        PickAsset(id: UUID(), sourceIdentifier: nil, originalFilename: nil, width: 100, height: 100, creationDate: date)
    }
}
```

- [ ] **Step 2: Verify RED**

Expected: FAIL because grouping engine and distance key do not exist.

- [ ] **Step 3: Implement deterministic grouping**

```swift
struct FeatureDistanceKey: Hashable {
    let a: UUID
    let b: UUID

    init(_ lhs: UUID, _ rhs: UUID) {
        if lhs.uuidString < rhs.uuidString {
            a = lhs
            b = rhs
        } else {
            a = rhs
            b = lhs
        }
    }
}

struct SimilarityGroupingEngine {
    let timeBucketGap: TimeInterval
    let featureDistanceThreshold: Float

    func group(assets: [PickAsset], distances: [FeatureDistanceKey: Float]) -> [PhotoGroup] {
        let sorted = assets.sorted { ($0.creationDate ?? .distantPast) < ($1.creationDate ?? .distantPast) }
        var groups: [[PickAsset]] = []
        for asset in sorted {
            if var last = groups.popLast(), shouldJoin(asset, with: last, distances: distances) {
                last.append(asset)
                groups.append(last)
            } else {
                groups.append([asset])
            }
        }
        return groups.map { assets in
            PhotoGroup(
                id: UUID(),
                assetIDs: assets.map(\.id),
                groupType: assets.count >= 2 ? .similar : .single
            )
        }
    }

    private func shouldJoin(_ asset: PickAsset, with group: [PickAsset], distances: [FeatureDistanceKey: Float]) -> Bool {
        guard let previous = group.last else { return false }
        let timeDistance = abs((asset.creationDate ?? .distantPast).timeIntervalSince(previous.creationDate ?? .distantPast))
        guard timeDistance <= timeBucketGap else { return false }
        return distances[FeatureDistanceKey(asset.id, previous.id), default: .greatestFiniteMagnitude] <= featureDistanceThreshold
    }
}
```

- [ ] **Step 4: Verify GREEN**

Run focused test, then full verification.

- [ ] **Step 5: Commit**

```bash
git add picwise/Analysis/SimilarityGroupingEngine.swift picwiseTests/SimilarityGroupingEngineTests.swift
git commit -m "feat: group similar photos deterministically"
```

## Task 7: Vision Edge Adapters

**Files:**
- Create: `picwise/Analysis/FeaturePrintExtractor.swift`
- Create: `picwise/Analysis/FaceAnalyzer.swift`
- Test: add compile and safe-fallback tests in `picwiseTests/AnalysisPipelineTests.swift`

- [ ] **Step 1: Write failing tests against protocols**

```swift
import Testing
import Foundation
@testable import picwise

struct VisionAdapterContractTests {
    @Test func featurePrintFailureFallsBackToSingleAssetFeature() async {
        let extractor: FeaturePrintExtracting = FailingFeaturePrintExtractor()
        let result = await extractor.extractFeaturePrint(from: Data())
        #expect(result == nil)
    }

    @Test func faceFailureProducesNeutralFaceFeature() async {
        let analyzer: FaceAnalyzing = FailingFaceAnalyzer()
        let result = await analyzer.analyzeFace(imageData: Data())
        #expect(result.faceCount == 0)
        #expect(result.faceQuality == nil)
    }
}
```

- [ ] **Step 2: Verify RED**

Expected: FAIL because adapter protocols and neutral result type do not exist.

- [ ] **Step 3: Implement protocols and Vision-backed adapters**

```swift
import Foundation
import Vision
import UIKit

protocol FeaturePrintExtracting {
    func extractFeaturePrint(from imageData: Data) async -> VNFeaturePrintObservation?
}

protocol FaceAnalyzing {
    func analyzeFace(imageData: Data) async -> FaceFeature
}

struct FaceFeature: Codable, Equatable {
    let faceCount: Int
    let faceQuality: Float?
    let eyeOpenScore: Float?
}

actor FeaturePrintExtractor: FeaturePrintExtracting {
    func extractFeaturePrint(from imageData: Data) async -> VNFeaturePrintObservation? {
        guard let cgImage = UIImage(data: imageData)?.cgImage else { return nil }
        let request = VNGenerateImageFeaturePrintRequest()
        let handler = VNImageRequestHandler(cgImage: cgImage)
        do {
            try handler.perform([request])
            return request.results?.first as? VNFeaturePrintObservation
        } catch {
            return nil
        }
    }
}

actor FaceAnalyzer: FaceAnalyzing {
    func analyzeFace(imageData: Data) async -> FaceFeature {
        guard let cgImage = UIImage(data: imageData)?.cgImage else {
            return FaceFeature(faceCount: 0, faceQuality: nil, eyeOpenScore: nil)
        }
        let request = VNDetectFaceCaptureQualityRequest()
        let handler = VNImageRequestHandler(cgImage: cgImage)
        do {
            try handler.perform([request])
            let observations = request.results ?? []
            let quality = observations.compactMap(\.faceCaptureQuality).max()
            return FaceFeature(faceCount: observations.count, faceQuality: quality, eyeOpenScore: nil)
        } catch {
            return FaceFeature(faceCount: 0, faceQuality: nil, eyeOpenScore: nil)
        }
    }
}
```

- [ ] **Step 4: Verify GREEN**

Run focused tests, then full verification. Do not tune Vision thresholds in this task.

- [ ] **Step 5: Commit**

```bash
git add picwise/Analysis/FeaturePrintExtractor.swift picwise/Analysis/FaceAnalyzer.swift picwiseTests/AnalysisPipelineTests.swift
git commit -m "feat: add vision analysis adapters"
```

## Task 8: Pipeline with Progress and Cancellation

**Files:**
- Create: `picwise/Analysis/AnalysisPipeline.swift`
- Create: `picwiseTests/Fixtures/StubAnalyzers.swift`
- Test: `picwiseTests/AnalysisPipelineTests.swift`

- [ ] **Step 1: Write failing tests**

```swift
import Testing
import Foundation
@testable import picwise

struct AnalysisPipelineTests {
    @Test func reportsProcessedCountForEachLoadedAsset() async throws {
        let assets = (0..<3).map { index in
            PickAsset(id: UUID(), sourceIdentifier: "\(index)", originalFilename: nil, width: 100, height: 100, creationDate: Date(timeIntervalSince1970: TimeInterval(index)))
        }
        let pipeline = AnalysisPipeline(analyzers: .stub())
        var progressValues: [AnalysisProgress] = []

        _ = try await pipeline.run(assets: assets, imageDataByAssetID: Dictionary(uniqueKeysWithValues: assets.map { ($0.id, Data("image".utf8)) })) { progress in
            progressValues.append(progress)
        }

        #expect(progressValues.map(\.processedCount) == [1, 2, 3])
    }

    @Test func cancellationThrowsCancellationError() async throws {
        let pipeline = AnalysisPipeline(analyzers: .slowStub())
        let task = Task {
            try await pipeline.run(assets: [PickAsset(id: UUID(), sourceIdentifier: nil, originalFilename: nil, width: 1, height: 1, creationDate: nil)], imageDataByAssetID: [:]) { _ in }
        }
        task.cancel()
        await #expect(throws: CancellationError.self) {
            try await task.value
        }
    }
}
```

- [ ] **Step 2: Verify RED**

Expected: FAIL because pipeline, progress type, and stub analyzers do not exist.

- [ ] **Step 3: Implement cancellable pipeline**

```swift
struct AnalysisProgress: Equatable {
    let processedCount: Int
    let totalCount: Int
    let message: String
}

struct AnalysisPipeline {
    let analyzers: AnalysisDependencies

    func run(
        assets: [PickAsset],
        imageDataByAssetID: [UUID: Data],
        onProgress: @MainActor (AnalysisProgress) -> Void
    ) async throws -> [RankedGroup] {
        var features: [PhotoFeature] = []
        for asset in assets {
            try Task.checkCancellation()
            let data = imageDataByAssetID[asset.id] ?? Data()
            let basic = try await analyzers.basicQualityAnalyzer.analyze(imageData: data)
            let face = await analyzers.faceAnalyzer.analyzeFace(imageData: data)
            features.append(PhotoFeature(
                assetID: asset.id,
                blurScore: basic.blurScore,
                exposureScore: basic.exposureScore,
                contrastScore: basic.contrastScore,
                faceCount: face.faceCount,
                faceQuality: face.faceQuality,
                eyeOpenScore: face.eyeOpenScore,
                featurePrintData: nil,
                createdAt: Date()
            ))
            await onProgress(AnalysisProgress(processedCount: features.count, totalCount: assets.count, message: "Analyzing on device..."))
        }
        let groups = SimilarityGroupingEngine(timeBucketGap: 30, featureDistanceThreshold: 0.35).group(assets: assets, distances: [:])
        return groups.map { analyzers.rankingEngine.rank(group: $0, features: features) }
    }
}
```

- [ ] **Step 4: Verify GREEN**

Run focused test, then full verification.

- [ ] **Step 5: Commit**

```bash
git add picwise/Analysis/AnalysisPipeline.swift picwiseTests/AnalysisPipelineTests.swift picwiseTests/Fixtures/StubAnalyzers.swift
git commit -m "feat: orchestrate local photo analysis"
```

## Task 9: Storage and Clear Local Data

**Files:**
- Create: `picwise/Storage/SessionStore.swift`
- Create: `picwise/Storage/PreferenceEventStore.swift`
- Create: `picwise/Storage/CacheStore.swift`
- Test: `picwiseTests/SessionStoreTests.swift`
- Test: `picwiseTests/PreferenceEventStoreTests.swift`

- [ ] **Step 1: Write failing tests**

```swift
import Testing
import Foundation
@testable import picwise

struct SessionStoreTests {
    @Test func savesAndLoadsSessionResult() async throws {
        let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
        let store = SessionStore(directory: directory)
        let session = PickSession(id: UUID(), createdAt: Date(timeIntervalSince1970: 0), status: .completed, assetIDs: [UUID()])

        try await store.save(session: session)
        let loaded = try await store.loadSession(id: session.id)

        #expect(loaded == session)
    }

    @Test func clearRemovesStoredSessions() async throws {
        let directory = URL.temporaryDirectory.appending(path: UUID().uuidString)
        let store = SessionStore(directory: directory)
        let session = PickSession(id: UUID(), createdAt: Date(timeIntervalSince1970: 0), status: .completed, assetIDs: [])
        try await store.save(session: session)

        try await CacheStore(directory: directory).clearAll()

        #expect(try await store.loadSession(id: session.id) == nil)
    }
}
```

- [ ] **Step 2: Verify RED**

Expected: FAIL because stores do not exist.

- [ ] **Step 3: Implement actor-backed JSON stores**

```swift
actor SessionStore {
    private let directory: URL
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(directory: URL) {
        self.directory = directory
    }

    func save(session: PickSession) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let data = try encoder.encode(session)
        try data.write(to: directory.appending(path: "\(session.id.uuidString).json"), options: .atomic)
    }

    func loadSession(id: UUID) throws -> PickSession? {
        let url = directory.appending(path: "\(id.uuidString).json")
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        return try decoder.decode(PickSession.self, from: Data(contentsOf: url))
    }
}
```

- [ ] **Step 4: Verify GREEN**

Run storage tests, then full verification.

- [ ] **Step 5: Commit**

```bash
git add picwise/Storage picwiseTests/SessionStoreTests.swift picwiseTests/PreferenceEventStoreTests.swift
git commit -m "feat: persist local sessions and overrides"
```

## Task 10: App Model and Navigation State

**Files:**
- Create: `picwise/AppShell/AppModel.swift`
- Create: `picwise/Domain/PickResultProjection.swift`
- Test: `picwiseTests/AppModelTests.swift`
- Test: `picwiseTests/PickResultProjectionTests.swift`

- [ ] **Step 1: Write failing tests**

```swift
import Testing
import Foundation
@testable import picwise

struct PickResultProjectionTests {
    @Test func keepListUsesOneKeepPerGroupAndReflectsOverride() {
        let first = UUID()
        let second = UUID()
        let group = RankedGroup(
            id: UUID(),
            group: PhotoGroup(id: UUID(), assetIDs: [first, second], groupType: .similar),
            assets: [
                RankedAsset(assetID: first, score: 0.9, decision: .keep, reasonCodes: []),
                RankedAsset(assetID: second, score: 0.8, decision: .ignore, reasonCodes: [])
            ]
        )

        let projected = PickResultProjection.project(groups: [group], overrides: [.setBest(groupID: group.id, assetID: second)])

        #expect(projected.keepAssetIDs == [second])
    }
}
```

- [ ] **Step 2: Verify RED**

Expected: FAIL because projection and app model do not exist.

- [ ] **Step 3: Implement observable model**

Use `@Observable` and keep the object on the main actor. Views that own it must use `@State private var model = AppModel(...)`.

```swift
import Observation
import Foundation

@Observable
@MainActor
final class AppModel {
    enum Screen: Equatable {
        case home
        case analyzing
        case groups
        case keepList
    }

    private(set) var screen: Screen = .home
    private(set) var progress = AnalysisProgress(processedCount: 0, totalCount: 0, message: "")
    private(set) var rankedGroups: [RankedGroup] = []
    var selectionWarning: SelectionValidationResult?

    func startAnalyzing() {
        screen = .analyzing
    }

    func finishAnalysis(groups: [RankedGroup]) {
        rankedGroups = groups
        screen = .groups
    }

    func cancelAnalysis() {
        progress = AnalysisProgress(processedCount: 0, totalCount: 0, message: "")
        screen = .home
    }
}
```

- [ ] **Step 4: Verify GREEN**

Run focused tests, then full verification.

- [ ] **Step 5: Commit**

```bash
git add picwise/AppShell/AppModel.swift picwise/Domain/PickResultProjection.swift picwiseTests/AppModelTests.swift picwiseTests/PickResultProjectionTests.swift
git commit -m "feat: manage picwise app flow state"
```

## Task 11: SwiftUI Shell

**Files:**
- Create: `picwise/AppShell/HomeView.swift`
- Create: `picwise/AppShell/AnalysisProgressView.swift`
- Create: `picwise/AppShell/GroupListView.swift`
- Create: `picwise/AppShell/GroupDetailView.swift`
- Create: `picwise/AppShell/KeepListView.swift`
- Create: `picwise/AppShell/PhotoThumbnailView.swift`
- Modify: `picwise/ContentView.swift`
- Modify: `picwiseUITests/picwiseUITests.swift`

- [ ] **Step 1: Write failing UI smoke test**

```swift
import XCTest

final class picwiseUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testHomeScreenShowsCoreMVPOnly() throws {
        let app = XCUIApplication()
        app.launch()

        XCTAssertTrue(app.buttons["Start Picking"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.staticTexts["Select photos. Picwise finds similar shots and recommends the best ones on your device."].exists)
        XCTAssertTrue(app.buttons["Privacy"].exists)
        XCTAssertTrue(app.buttons["Clear Local Data"].exists)
        XCTAssertFalse(app.staticTexts["Filters"].exists)
        XCTAssertFalse(app.staticTexts["Retouch"].exists)
    }
}
```

- [ ] **Step 2: Verify RED**

Expected: FAIL because the app still shows the hello-world template.

- [ ] **Step 3: Implement SwiftUI shell**

Use `NavigationStack`, native `Button`, `PhotosPicker`, stable `ForEach` identity, and accessibility labels. Avoid `onTapGesture` for controls.

```swift
import SwiftUI

struct ContentView: View {
    @State private var model = AppModel()

    var body: some View {
        AppShellView(model: model)
    }
}

struct AppShellView: View {
    @Bindable var model: AppModel

    var body: some View {
        NavigationStack {
            switch model.screen {
            case .home:
                HomeView(model: model)
            case .analyzing:
                AnalysisProgressView(progress: model.progress, cancel: model.cancelAnalysis)
            case .groups:
                GroupListView(groups: model.rankedGroups)
            case .keepList:
                KeepListView(summary: PickResultProjection.project(groups: model.rankedGroups, overrides: []))
            }
        }
    }
}
```

- [ ] **Step 4: Verify GREEN**

Run UI test, then full verification.

- [ ] **Step 5: Commit**

```bash
git add picwise/AppShell picwise/ContentView.swift picwiseUITests/picwiseUITests.swift
git commit -m "feat: build picwise swiftui shell"
```

## Task 12: PhotosPicker and Selected Photo Loading

**Files:**
- Create: `picwise/PhotoImport/SelectedPhotoLoader.swift`
- Modify: `picwise/AppShell/HomeView.swift`
- Modify: `picwise/AppShell/AppModel.swift`
- Test: `picwiseTests/AppModelTests.swift`

- [ ] **Step 1: Write failing app-model tests**

```swift
import Testing
@testable import picwise

struct AppModelSelectionTests {
    @Test @MainActor func fewerThanTenSelectedPhotosShowsValidationWarning() {
        let model = AppModel()

        model.validateSelection(count: 9)

        #expect(model.selectionWarning == .tooFew(minimum: 10))
        #expect(model.screen == .home)
    }

    @Test @MainActor func validSelectionStartsAnalysis() {
        let model = AppModel()

        model.validateSelection(count: 10)

        #expect(model.selectionWarning == nil)
        #expect(model.screen == .analyzing)
    }
}
```

- [ ] **Step 2: Verify RED**

Expected: FAIL because `validateSelection(count:)` does not exist.

- [ ] **Step 3: Implement selection bridge**

`SelectedPhotoLoader` should load each `PhotosPickerItem` independently. A single failed item returns a failed record and does not abort the session.

```swift
import PhotosUI
import Foundation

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
                results.append(SelectedPhotoLoadResult(id: UUID(), filename: item.itemIdentifier, data: data, errorDescription: nil))
            } catch {
                results.append(SelectedPhotoLoadResult(id: UUID(), filename: item.itemIdentifier, data: nil, errorDescription: error.localizedDescription))
            }
        }
        return results
    }
}
```

- [ ] **Step 4: Verify GREEN**

Run app model tests, then full verification. Manual Photos picker behavior is validated on device or simulator with photo library content.

- [ ] **Step 5: Commit**

```bash
git add picwise/PhotoImport/SelectedPhotoLoader.swift picwise/AppShell/HomeView.swift picwise/AppShell/AppModel.swift picwiseTests/AppModelTests.swift
git commit -m "feat: load selected photos into sessions"
```

## Task 13: Override Actions and Keep List Sync

**Files:**
- Modify: `picwise/AppShell/AppModel.swift`
- Modify: `picwise/AppShell/GroupDetailView.swift`
- Modify: `picwise/AppShell/KeepListView.swift`
- Modify: `picwise/Domain/PickResultProjection.swift`
- Test: `picwiseTests/PickResultProjectionTests.swift`
- Test: `picwiseTests/AppModelTests.swift`

- [ ] **Step 1: Write failing tests**

```swift
import Testing
import Foundation
@testable import picwise

struct OverrideSyncTests {
    @Test @MainActor func setBestUpdatesKeepListProjection() {
        let oldBest = UUID()
        let newBest = UUID()
        let groupID = UUID()
        let model = AppModel()
        model.finishAnalysis(groups: [
            RankedGroup(
                id: groupID,
                group: PhotoGroup(id: groupID, assetIDs: [oldBest, newBest], groupType: .similar),
                assets: [
                    RankedAsset(assetID: oldBest, score: 0.9, decision: .keep, reasonCodes: []),
                    RankedAsset(assetID: newBest, score: 0.8, decision: .ignore, reasonCodes: [])
                ]
            )
        ])

        model.setBest(assetID: newBest, inGroupID: groupID)

        #expect(model.keepSummary.keepAssetIDs == [newBest])
    }
}
```

- [ ] **Step 2: Verify RED**

Expected: FAIL because override actions and keep summary do not exist.

- [ ] **Step 3: Implement override update**

```swift
enum PickOverride: Equatable, Codable {
    case setBest(groupID: UUID, assetID: UUID)
    case markBackup(groupID: UUID, assetID: UUID)
    case markIgnore(groupID: UUID, assetID: UUID)
}

struct PickSummary: Equatable {
    let groupCount: Int
    let keepAssetIDs: [UUID]
    let backupAssetIDs: [UUID]
}

extension AppModel {
    var keepSummary: PickSummary {
        PickResultProjection.project(groups: rankedGroups, overrides: overrides)
    }

    func setBest(assetID: UUID, inGroupID groupID: UUID) {
        overrides.removeAll { override in
            if case .setBest(let existingGroupID, _) = override { existingGroupID == groupID } else { false }
        }
        overrides.append(.setBest(groupID: groupID, assetID: assetID))
    }
}
```

- [ ] **Step 4: Verify GREEN**

Run focused tests, then full verification.

- [ ] **Step 5: Commit**

```bash
git add picwise/AppShell/AppModel.swift picwise/AppShell/GroupDetailView.swift picwise/AppShell/KeepListView.swift picwise/Domain/PickResultProjection.swift picwiseTests/PickResultProjectionTests.swift picwiseTests/AppModelTests.swift
git commit -m "feat: sync user overrides with keep list"
```

## Task 14: Manual Acceptance and Performance Gates

**Files:**
- Create: `docs/manual-test-plan.md`
- Modify only if needed: focused files from earlier tasks

- [ ] **Step 1: Document manual test sets**

Create a manual test plan with these exact rows:

```markdown
# Picwise Manual Test Plan

## Test Sets

| Set | Count | Expected |
| --- | ---: | --- |
| Portrait burst | 50 groups | Most burst shots form one or two groups; blurry or closed-eye shots are not best. |
| Landscape same scene | 30 groups | Same scene groups together or into nearby groups. |
| Food and venue | 20 groups | Similar compositions group together; normal exposure ranks above overexposed shots. |
| Mixed album | 20 groups | Different scenes are mostly singles or small groups. |
| Blur and exposure defects | 50 photos | Obvious blur, overexposure, and underexposure do not become keep. |

## Pass Criteria

- 20 photos analyze in 20 seconds or less.
- 50 photos analyze in 60 seconds or less.
- 80 photos analyze in 120 seconds or less.
- No known crash in select, analyze, cancel, override, keep-list flow.
- No photo upload, system photo edit, or system photo deletion occurs.
```

- [ ] **Step 2: Run full automated verification**

```bash
xcodebuild test -project picwise.xcodeproj -scheme picwise -destination 'platform=iOS Simulator,name=iPhone 17 Pro,OS=26.4'
```

Expected: PASS.

- [ ] **Step 3: Run one simulator smoke pass**

Open the app in the simulator, verify:

```text
Home -> Start Picking -> PhotosPicker opens
Cancel -> Home
Clear Local Data -> no crash
```

- [ ] **Step 4: Run one real-device smoke pass**

Use a local photo sample of at least 10 images and verify:

```text
Select photos -> Analysis progress appears -> Groups appear -> Set as Best updates keep list -> No system photo is modified or deleted
```

- [ ] **Step 5: Commit**

```bash
git add docs/manual-test-plan.md
git commit -m "test: document picwise mvp acceptance checks"
```

## Self-Review

- Spec coverage:
  - Home, privacy signal, and clear-local-data entry are covered by Tasks 9 and 11.
  - PhotosPicker selection, 10 minimum, 80 recommended maximum, cancel behavior, and per-item load failure are covered by Tasks 2 and 12.
  - Local analysis progress, cancellation, and foreground-first execution are covered by Task 8.
  - Similar grouping, single groups, ranking, backup, ignore, and reasons are covered by Tasks 5, 6, 7, and 8.
  - User override and keep-list sync are covered by Tasks 10 and 13.
  - JSON session storage, cache clearing, and preference event storage are covered by Task 9.
  - Manual performance and quality gates from `docs/MVP.md` are covered by Task 14.
- SwiftUI best-practice checks:
  - Use `@Observable` for app state and `@State private` for owned model instances.
  - Use `@Bindable` only when a view needs bindings into injected observable state.
  - Use `Button` and `PhotosPicker` for interactions, not `onTapGesture`.
  - Use `NavigationStack`, stable `ForEach` identity, and bounded thumbnail views.
  - Decode/downsample off the main actor and avoid full-size original caching.
- TDD checks:
  - Every production task starts with a focused failing test.
  - RED failure reason is named before implementation.
  - GREEN requires focused test pass plus full verification command.
  - No app feature is implemented without a behavior test or a UI smoke test first.
- Current known risk:
  - Full `xcodebuild test` is slow on the simulator. Keep pure domain tests focused during RED/GREEN and run the full suite before each commit.
