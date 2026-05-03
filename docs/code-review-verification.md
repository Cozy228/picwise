# Picwise v0.1 Code Review Verification

> Generated: 2026-04-29
> Method: 逐条对照源码 + `docs/MVP.md` spec，独立验证每条 review 意见是否真实存在。

## 验证结论总览

| # | 级别 | 标题 | 存在? | 备注 |
|---|------|------|:-----:|------|
| 1 | 🔴 Critical | eyeOpenScore 始终为 nil | ✅ 确认 | Vision API 用法错误 |
| 2 | 🔴 Critical | 状态机单向死胡同 | ✅ 确认 | Groups/KeepList 无法返回 |
| 3 | 🔴 Critical | 分析失败的照片静默消失 | ✅ 确认 | 但测试覆盖说法需修正 |
| 4 | 🟠 Spec | 构图分数硬编码 0.5 | ✅ 确认 | 与 MVP §6.7 不符 |
| 5 | 🟠 Spec | 理由是绝对值而非组内对比 | ✅ 确认 | 实际问题存在，spec 引用略偏 |
| 6 | 🟠 Spec | Blur/exposure 用 128px 而非 512px | ✅ 确认 | 与 MVP §5.2/§6.3 不符 |
| 7 | 🟠 Spec | 只计算相邻照片的距离 | ✅ 确认 | 与 MVP §6.6 bucket 内全量不符 |
| 8 | 🟠 Spec | Pipeline 完全串行 | ✅ 确认 | 与 MVP §8.1/§6.2 性能目标相关，需用 20/50/80 张验证 |
| 9 | 🟠 Spec | 分组阶段无进度信号 | ✅ 确认 | 标题措辞有小误差 |
| 10 | 🟡 Quality | 主脸按质量选而非大小/位置 | ✅ 确认 | 与 MVP §6.4 不符 |
| 11 | 🟡 Quality | 取消延迟无限制 | ✅ 确认 | 用户取消后 Vision 请求仍可能继续数秒 |
| 13 | 🟡 Quality | PhotoThumbnailView 每次渲染解码 | ✅ 确认 | 80 张 grid 滚动有明确卡顿风险 |
| 14 | 🟡 Quality | 进度页缩略图取值不确定 | ✅ 确认 | |
| 15 | 🟡 Quality | nil creationDate 全部坍缩到 distantPast | ✅ 确认 | |
| 16 | 🟡 Quality | cancelAnalysis 未完整重置临时状态 | ✅ 确认 | 可能残留旧 session 缩略图 / warning |
| 19 | 🔴 Critical | 结果保存没有真正实现 | ✅ 确认 | 只保存 session metadata，未保存完整 pick result |
| 20 | 🔴 Critical | 加载/降采样失败会错误中止合法 session | ✅ 确认 | 选 10 张但 1 张失败会被重新判为 tooFew |
| 21 | 🟠 Spec | 超过 80 张没有继续/重新选择确认 | ✅ 确认 | warning 被分析页切走，用户没有决策 |
| 22 | 🟠 Spec | 同一批照片重复分析稳定性不足 | ✅ 确认 | 随机 UUID 参与 identity 和 tie-break |
| 23 | 🟠 Spec | Keep List 缺查看大图/回到对应分组 | ✅ 确认 | MVP §5.6 操作未完成 |
| 24 | 🟡 Quality | Mark Backup 对当前 Keep 照片操作混乱 | ✅ 确认 | 投影层不允许 keep 同时成为 backup |
| 26 | 🟡 Quality | 分组阈值硬编码导致调参不可控 | ✅ 确认 | 与 MVP §6.6 可调参目标相关，但不要求复杂配置系统 |
| 27 | 🟠 Spec | 缺 20/50/80 张性能和人工测试集验收 | ✅ 确认 | 属于发布前验收缺口 |
主表只保留 concrete、solid 的风险或缺陷：能直接映射到 MVP 验收失败、用户可见错误、数据丢失/无法恢复、真实照片质量风险，或可验证的性能/稳定性风险。优化项如果有明确用户影响或 MVP 指标风险，仍然保留。

以下原条目不作为独立缺陷处理：
- **#12 PreferenceEventStore O(N) 写入**：MVP 场景是 80 张照片和少量 override，JSON 原子重写是简单可靠的实现；没有性能证据前改 append-log/数据库是过度工程。
- **#17 JSON schema version**：未来迁移保护，不是当前功能缺陷；第一次破坏性 schema 变更前补即可。
- **#18 AppIcon.appiconset 为空**：发布 checklist，不是业务源码缺陷；只有 iOS 17/18/26 验证失败才升级为 bug。
- **#25 simpleCompositionScore 数据结构缺失**：这是 #4 的根因证据，合并到 #4 处理，不单独算一项。

## MVP 完整性判断

【核心判断】当前代码能跑通一个 happy path 原型，但**没有完整实现 `docs/MVP.md` 定义的 v0.1 MVP**。

已经具备的闭环：
- `PhotosPicker` 选图入口
- 本地降采样和本地分析管线
- 基础质量、FaceAnalyzer、FeaturePrint、SimilarityGrouping、Ranking、Explanation 的初版模块
- 分组列表、分组详情、Keep List
- 用户 set best / backup / ignore override
- 偏好事件本地记录
- Privacy / Clear Local Data 入口
- 未发现主 app 源码中存在网络、账号、付费或云端分析依赖

未达到 MVP 的关键点：
- M3 人脸分析不达标：闭眼检测链路错误，脸虚/最大主脸也未完整实现
- M4 相似分组不达标：只比较相邻照片，不是 bucket 内完整相似度分组
- M5/M6 推荐与理由不达标：评分有硬编码构图项，理由不是组内对比
- M7 用户改选与结果页不完整：Keep List 不能回到对应分组，也不能真正保存/恢复本次结果
- 本地存储不完整：没有持久化完整 analysis scores、group result、decision、reason、thumbnail/feature cache
- 错误处理不完整：加载/分析失败照片会静默丢失或导致 session 被错误终止
- 性能验收缺失：没有 20/50/80 张真实照片性能、内存、质量测试证据

因此，当前状态应视为“UI + 管线初版已接通”，不是“v0.1 MVP 完成”。

---

## 🔴 Critical Bugs

### Bug #1: `eyeOpenScore` 始终为 nil — 闭眼惩罚从不生效

**状态：✅ 确认存在**

**代码证据：**

`FaceAnalyzer.swift` 只执行 `VNDetectFaceCaptureQualityRequest`：

```swift
// FaceAnalyzer.swift:21
let request = VNDetectFaceCaptureQualityRequest()
```

然后尝试从结果读取 landmarks：

```swift
// FaceAnalyzer.swift:30-35
let eyeOpenScore = mainFace.flatMap { observation in
    EyeOpenEstimator.score(
        leftEye: observation.landmarks?.leftEye?.normalizedPoints,
        rightEye: observation.landmarks?.rightEye?.normalizedPoints
    )
}
```

**Apple 文档确认**：`VNDetectFaceCaptureQualityRequest` **不填充** `landmarks` 属性。只有 `VNDetectFaceLandmarksRequest` 才会填充 landmarks（包含 leftEye、rightEye 等）。因此 `observation.landmarks` 始终为 nil，`EyeOpenEstimator` 永远不被调用。

**影响链路：**

1. `eyeOpenScore` 始终为 nil
2. `RankingEngine.score()` 中 `(feature.eyeOpenScore ?? 1.0) < 0.25` 永远为 false
3. 闭眼惩罚 -0.4 永远不触发
4. MVP M3 验收标准 "闭眼图降权 / 闭眼图不应成为 best" **不工作**

**测试缺口**：`FaceAnalyzerTests` 直接调用 `EyeOpenEstimator.score(points:)`，绕过了 Vision API 集成层，无法发现此问题。

---

### Bug #2: 状态机单向 — 用户完成分析后无法返回

**状态：✅ 确认存在**

**代码证据：**

`AppModel` 的所有状态转换：

| 方法 | 转换 |
|------|------|
| `startAnalyzing()` | `.home → .analyzing` |
| `finishAnalysis()` | `→ .groups` |
| `showKeepList()` | `.groups → .keepList` |
| `cancelAnalysis()` | `.analyzing → .home` |
| `clearLocalData()` | `→ .home`（仅 HomeView 可访问）|

**缺失的转换：**
- `.groups → .home`（无 "新分析" 入口）
- `.keepList → .groups`（无返回按钮）
- `.keepList → .home`

`ContentView` 通过 `switch model.screen` 切换根视图，不是 NavigationStack push/pop，所以没有自动的返回按钮。

**违反的 spec 条目：**
- MVP §5.6："回到对应分组" — KeepList 的 v0.1 操作之一
- MVP M7："可回到分组详情"

---

### Bug #3: 分析失败的照片静默消失

**状态：✅ 确认存在（测试覆盖说法需修正）**

**代码证据：**

```swift
// AnalysisPipeline.swift:50-54
} catch is CancellationError {
    throw CancellationError()
} catch {
    continue  // asset silently dropped
}
```

`continue` 使该 asset 不进入 `features` 数组，后续被 `analyzedAssets` 过滤掉，不出现在任何分组中。用户选了 N 张照片，可能只看到 N-k 张，无任何提示。

**违反的 spec 条目：**
- MVP §9："照片加载失败 → 标记 failed，继续分析其他照片"
- MVP §9："图片格式异常 → 跳过并提示"

**关于测试覆盖的修正：** review 称 "Tests don't cover this case"，但 `AnalysisPipelineTests.basicQualityFailureSkipsOnlyThatAsset()` **确实存在**，只是它验证的是当前的静默跳过行为（assert bad asset is excluded），而非验证失败是否被通知给用户。Review 中 "No test asserts selectedCount == groupedAssetCount + ignoredCount" 这个具体描述是准确的。

---

## 🟠 Spec Deviations

### #4: 构图分数硬编码为常量 0.5

**状态：✅ 确认存在**

```swift
// RankingEngine.swift:63
+ 0.05 * 0.5
```

MVP §6.7 公式：`+ 0.05 * simpleCompositionScore`。代码中无任何构图计算（rule-of-thirds、主脸位置等），5% 权重完全是死权重。

---

### #5: Reason codes 基于绝对阈值而非组内对比

**状态：✅ 确认存在（spec 引用略偏）**

```swift
// RankingEngine.swift:79-93
if feature.blurScore >= 0.65 { codes.append(.sharper) }
if feature.exposureScore >= 0.65 { codes.append(.betterExposure) }
// ...
```

所有 reason 判断基于单张照片的绝对分值，与组内其他照片无关。同组两张 blur 0.9 和 0.85 的照片都会标 "更清晰"。

Review 称 MVP §6.8 要求 "组内对比"。实际 §6.8 的原文是 "理由和分数逻辑一致，不能说清晰但实际 blurScore 更低"——更多是一致性要求而非明确的组内对比要求。但实际问题（两张都标 "更清晰" 导致用户困惑）确实存在。

---

### #6: Blur/exposure 分析用 128px 而非 MVP 规定的 512px

**状态：✅ 确认存在**

```swift
// BasicQualityAnalyzer.swift:18
let samples = LumaSampler.sample(cgImage: image, maxDimension: 128)
```

MVP §5.2 明确规定：`Blur / exposure → 512 px longest side`。MVP §6.3 输入也写 `512 px longest side image`。当前 128px 在检测轻微运动模糊时精度不足。

---

### #7: 只计算时间相邻照片的 feature distance

**状态：✅ 确认存在**

```swift
// AnalysisPipeline.swift:109-111
for lhsIndex in sortedAssets.indices {
    let rhsIndex = sortedAssets.index(after: lhsIndex)
    guard rhsIndex < sortedAssets.endIndex else { break }
```

只比较连续的 (i, i+1) 对。MVP §6.6 策略第 3 步："bucket 内计算 feature distance"——暗示 bucket 内应全量计算。后果：burst 中间如果有一张偏差照片，会将整个 burst 断裂为两个组。

---

### #8: Pipeline 完全串行，违反并发规格

**状态：✅ 确认存在**

```swift
// AnalysisPipeline.swift:44-81
for asset in assets {
    // sequential: await basicQuality → await face → await featurePrint
}
```

每张照片三个分析器串行 await。MVP §8.1 规定：`image loading max concurrency: 4, face analysis max concurrency: 2, feature print max concurrency: 2`。当前实现对 80 张照片的性能影响显著。

风险校准：这不是“必须立刻并发重写”的结论。它应绑定 #27 的 20/50/80 张性能验收；如果串行实现已经满足目标，保持简单更好。如果不满足，再引入受限并发。

---

### #9: 分组/排名阶段无进度信号

**状态：✅ 确认存在（标题措辞需修正）**

Review 标题写 "Progress only updates after BasicQualityAnalyzer"，实际代码中 `onProgress` 在 **三个分析器全部完成后** 调用一次，不仅是 BasicQualityAnalyzer 之后。标题有误导，但 review body 的描述准确。

准确描述：每张照片三个分析器全部完成后才发一次 `onProgress`。循环结束后的分组 + 排名阶段完全无进度信号，进度条会停在 100% 后卡住直到界面跳转。

---

## 🟡 Quality Risks

### #10: 主脸按 capture quality 选取而非面积/中心性

**状态：✅ 确认存在**

```swift
// FaceAnalyzer.swift:27-29
let mainFace = observations.max { lhs, rhs in
    (lhs.faceCaptureQuality ?? 0) < (rhs.faceCaptureQuality ?? 0)
}
```

MVP §6.4 验收标准："多人人像 → 至少能提取最大主脸"。当前按 quality 最高选主脸，小而锐利的背景人脸可能胜过大而稍软的主体人脸。

注意：由于 Bug #1 导致 landmarks 为 nil，当前主脸选择只影响 `faceQuality` 取值（已经取 max），对 `eyeOpenScore` 无效。修复 Bug #1 后此问题才实际显现。

---

### #11: 取消延迟不可控

**状态：✅ 确认存在**

- `FaceAnalyzer.analyzeFace()` — 无 `Task.checkCancellation()`
- `FeaturePrintExtractor.extractFeaturePrint()` — 无 `Task.checkCancellation()`
- `BasicQualityAnalyzer.analyze()` — 仅顶部有一次检查

用户点取消后，当前照片的 face + featurePrint Vision 请求仍会跑完（在热节流设备上可能数秒）。

---

### #13: PhotoThumbnailView 每次渲染重新解码 JPEG

**状态：✅ 确认存在**

```swift
// PhotoThumbnailView.swift:24
if let imageData, let image = UIImage(data: imageData) {
```

`UIImage(data:)` 在 `body` 内调用，SwiftUI 每次 re-evaluate 都会重新解码。在 LazyVGrid 滚动场景下会导致滚动卡顿。

---

### #14: 进度页缩略图取值顺序不确定

**状态：✅ 确认存在**

```swift
// AnalysisProgressView.swift:81
thumbnailDataByAssetID.values.first
```

`Dictionary.values.first` 返回值由哈希实现决定，不保证是最新加载的照片。每次 progress 更新时可能随机切换显示的缩略图。

---

### #15: nil creationDate 全部坍缩到 .distantPast

**状态：✅ 确认存在**

截图/下载的照片通常无 EXIF 日期，`creationDate` 为 nil。排序和分组时 fallback 到 `.distantPast`，所有无日期照片的时间差为 0，全部通过 timeBucketGap 检查，分组完全依赖 FeaturePrint 距离。

---

### #16: cancelAnalysis 未完整重置临时状态

**状态：✅ 确认存在**

`cancelAnalysis()` 未重置 `currentSessionID`、`selectionWarning`、`thumbnailDataByAssetID` 和 `reviewImageDataByAssetID`（对比 `clearLocalData()` 会清理这些状态）。用户取消后马上开始新分析时，分析页可能短暂显示上一轮缩略图，属于可见状态污染。

---

## 🔵 补充：MVP 未完整实现 / 不达标项

### #19: 结果保存没有真正实现

**状态：✅ 确认存在**

MVP §5.6 写明 Keep List 的 v0.1 操作包含“保存本次结果”，MVP §7 写明本地保存范围包含：

- session metadata
- asset id
- analysis scores
- group result
- user override event
- thumbnail cache

当前 `SessionStore` 只保存 `PickSession`：

```swift
struct PickSession: Identifiable, Codable, Equatable, Sendable {
    let id: UUID
    let createdAt: Date
    var status: PickSessionStatus
    var assetIDs: [UUID]
}
```

没有持久化：

- `PhotoFeature`
- `RankedGroup`
- keep / backup / ignore 决策
- reason codes
- thumbnail disk cache
- feature binary cache

用户退出 app 后无法恢复一次完整挑片结果。这比 `PreferenceEventStore` 的 O(N) 写入更接近 MVP 核心交付，应该列为 P0/P1。

---

### #20: 加载/降采样失败会错误中止合法 session

**状态：✅ 确认存在**

`analyzeSelectedItems()` 先按用户选择数量校验，但 `analyzePreparedPhotos()` 又按成功准备的照片数重新校验：

```swift
private func analyzePreparedPhotos(
    _ preparedPhotos: [PreparedPhoto],
    sessionID: UUID
) async throws {
    validateSelection(count: preparedPhotos.count)
    guard screen == .analyzing else { return }
```

如果用户选了 10 张，其中 1 张加载或降采样失败，`preparedPhotos.count == 9`，代码会回首页并提示 “Select at least 10 photos.”。

这违反 MVP 的“单张失败不影响整个 session”。正确行为应是记录失败照片、继续分析成功照片，并提示失败数量。

---

### #21: 超过 80 张没有“继续 / 重新选择”的确认

**状态：✅ 确认存在**

`SelectionPolicy` 能识别超过 80 张：

```swift
if count > recommendedMaximumCount {
    return .tooManyRecommended(maximum: recommendedMaximumCount)
}
```

但 `AppModel.validateSelection()` 收到 `.tooManyRecommended` 后直接进入分析：

```swift
case .tooManyRecommended:
    selectionWarning = result
    startAnalyzing()
```

warning 只在 HomeView 展示，马上切到分析页后用户无法看到或处理。MVP 功能测试写明“提示建议最多 80 张，可继续或重新选择”，当前没有这个决策点。

---

### #22: 同一批照片重复分析稳定性不足

**状态：✅ 确认存在**

MVP §5.4 要求“同一批照片重复分析，结果基本一致”。当前存在随机 identity 进入结果的风险：

- `SelectedPhotoLoader` 每次加载都生成 `UUID()`
- `SimilarityGroupingEngine` 每次分组都生成 `UUID()`
- `RankingEngine` 分数相等时用 `assetID.uuidString` 作为 tie-break

因此，同一批照片在分数相等或近似时可能出现不同排序；group id 也无法稳定映射到历史结果。应尽量基于 `PhotosPickerItem.itemIdentifier`、filename、creationDate、尺寸等建立稳定 identity，至少不要让随机 UUID 影响排序。

---

### #23: Keep List 缺“查看大图 / 回到对应分组”

**状态：✅ 确认存在**

MVP §5.6 写明 Keep List 的 v0.1 操作：

```text
查看大图
回到对应分组
保存本次结果
```

当前 `KeepListView` 只是展示 keep/backup 照片 grid，没有点击进入大图，也没有从 keep photo 回到对应 `RankedGroup` 的映射。`PickResultSummary` 只包含 `[UUID]`，丢掉了 group 上下文：

```swift
struct PickResultSummary: Equatable, Sendable {
    let groupCount: Int
    let keepAssetIDs: [UUID]
    let backupAssetIDs: [UUID]
}
```

这不是单纯“缺返回按钮”，而是结果页数据结构也不够支持 MVP 操作。

---

### #24: Mark Backup 对当前 Keep 照片操作混乱

**状态：✅ 确认存在**

`GroupDetailView.actionButtons()` 对当前 keep 照片仍会显示 Mark Backup，因为只判断：

```swift
if asset.decision != .backup {
    Button { markBackup(asset.assetID, group.id) } label: {
        Image(systemName: "tray")
    }
}
```

但 `PickResultProjection.preferredBackupAssetID()` 明确拒绝 `backup == keepAssetID`：

```swift
if let backup = overrides.compactMap(\.backupAssetID).last,
   backup != keepAssetID,
   !ignoredAssetIDs.contains(backup) {
    return backup
}
```

所以用户点当前 best 的 Mark Backup 基本不会产生符合预期的 UI 变化，还可能记录意义不清的 preference event。应隐藏 keep/single 的 backup 按钮，或先定义“keep 降为 backup”的明确语义。

---

### #26: 分组阈值硬编码导致调参不可控

**状态：✅ 确认存在**

MVP §6.6 写明“阈值可通过配置调整”。当前参数硬编码在 `AnalysisPipeline`：

```swift
let groupingEngine = SimilarityGroupingEngine(timeBucketGap: 30, featureDistanceThreshold: 0.35)
```

这会阻碍用人工测试集调参。风险校准：这不是要求上复杂配置系统；最小修法可以只是把阈值集中成一个清晰的 `AnalysisConfiguration` 或常量入口，方便跑测试集时调整。

---

### #27: 缺 20/50/80 张性能和人工测试集验收

**状态：✅ 确认存在**

MVP §6.2 要求：

- 20 张分析时间 ≤ 20 秒
- 50 张分析时间 ≤ 60 秒
- 80 张分析时间 ≤ 120 秒
- 峰值内存不因 80 张照片崩溃
- 推荐可接受率 ≥ 60%
- 删除误伤率 ≤ 10%

MVP §6.3 还要求至少准备人像、风景、美食、混合、模糊/曝光异常人工测试集。当前仓库有单元测试和 UI smoke tests，但没有看到真实照片性能、内存、质量验收证据。

这不一定是源码 bug，但如果判断“是否完整满足 MVP”，它必须列为未完成验收项。

---

## 测试缺口验证

| Review 声称 | 验证结果 |
|-------------|----------|
| 无 FaceAnalyzer 真实图像集成测试 | ✅ 确认。`FaceAnalyzerTests` 仅直接测试 `EyeOpenEstimator.score(points:)` |
| 无状态机 round-trip 测试 | ✅ 确认。`AppModelTests.movesThroughAnalysisFlow` 只覆盖 home→analyzing→groups→cancel→home |
| 无 selectedCount vs groupedAssetCount 断言 | ✅ 确认。`basicQualityFailureSkipsOnlyThatAsset` 只验证跳过行为，不验证计数一致性 |
| 无保存/恢复完整结果测试 | ✅ 确认。当前只测试 session metadata 和 preference events |
| 无 10 张选中但 1 张加载失败仍继续分析测试 | ✅ 确认。当前 preparedPhotos 会被二次 tooFew 校验拦截 |
| 无 Keep List 点击回分组详情测试 | ✅ 确认。当前 UI 和 summary model 都缺 group mapping |
| 无重复分析稳定性测试 | ✅ 确认。随机 UUID 仍参与 identity/tie-break |
| 无 20/50/80 张真实性能和内存测试 | ✅ 确认。没有 MVP §6.2 目标的自动化或人工验收记录 |

---

## "Working correctly" 清单验证

Review 声称以下功能正确，均已验证：

- ✅ PhotosPicker 选择 + 10/80 验证（`HomeView` + `SelectionPolicy`）
- ✅ 纯本地无网络（全项目无 networking import）
- ✅ FeaturePrint 相似度分组（有 #7 caveat）
- ✅ 组内 keep/backup/ignore 决策（`RankingEngine.decision`）
- ✅ 用户 override + 投影（`PickResultProjection` 逻辑正确完整）
- ✅ 偏好事件记录（`preferencePair` 上下文处理正确）
- ✅ 本地数据清除（`CacheStore.clearAll`）
- ✅ 隐私说明（`PrivacyInfoView`）

---

## 建议修复优先级

### P0 — 阻塞发布

1. **Bug #1**: 改用 `VNDetectFaceLandmarksRequest`（或双 request 链式执行），加真实图像集成测试
2. **Bug #2**: 加 `startNewPick()`（→ .home）和 `backToGroups()`（→ .groups），在 GroupListView / KeepListView toolbar 加按钮
3. **Bug #3**: 记录失败 asset，在 KeepList 或进度页显示 “N photos could not be analyzed”
4. **#19**: 保存完整 pick result，而不只是 `PickSession` metadata
5. **#20**: 加载/降采样失败不能让合法选择被二次校验为 tooFew

### P1 — 发布前应修

6. **#6**: `LumaSampler.sample` maxDimension 改为 512，并改进 blur 算法到可用水平
7. **#5**: reason 生成移入 `RankingEngine.rank(group:features:)` 做组内对比
8. **#7**: bucket 内全量计算 feature distance（≤80 张 worst case 约 3160 对，可接受）
9. **#21**: 超过 80 张时给“继续 / 重新选择”明确确认
10. **#22**: 建立稳定 asset identity 和 deterministic tie-break
11. **#23**: Keep List 支持查看大图、回到对应分组、保存结果
12. **#27**: 补 20/50/80 张性能、内存、人工测试集验收

### P2 — 首版可延后

13. **#8**: 先跑 20/50/80 张性能验收；若不达标，再用受限并发优化 pipeline
14. **#4**: 实现简单构图分数（人脸中心度 + 面积占比）并加入 `PhotoFeature`，或去掉该权重
15. **#9**: 分组阶段追加一个 “Finding similar photos...” / “Ranking groups...” 进度信号
16. **#10**: 主脸选择改为面积/中心性优先，并补 faceSharpness
17. **#13**: 缓存解码后的 UIImage，避免滚动时重复解码
18. **#24**: 隐藏或重新定义当前 keep 的 Mark Backup 操作
19. **#26**: 把 timeBucketGap / featureDistanceThreshold 集中到一个最小配置入口，方便测试集调参

### P3 — 跟踪即可

20. **#11**: 增加 Vision 分析前后的 cancellation check，降低取消延迟
21. **#14**: 进度页缩略图改为显式 latest asset，而不是 dictionary first
22. **#15**: nil creationDate 使用选择顺序或稳定 fallback，避免全部坍缩到 distantPast
23. **#16**: `cancelAnalysis()` 清理 `currentSessionID`、`selectionWarning` 和临时 image state

---

## 最终结论

`code-review-verification.md` 原 1–18 条整体可信，但需要风险校准：#12、#17、#18 不应作为当前 MVP 缺陷；#25 合并进 #4。补上 #19–#24、#26、#27 后，才能覆盖 `docs/MVP.md` 的完整交付标准。

当前代码不是“v0.1 MVP 完成”，而是“核心 UI 和分析管线初版已接通”。真正阻塞发布的不是小的代码洁癖问题，而是：

1. 闭眼检测不生效
2. 失败照片处理错误
3. 状态/导航闭环不完整
4. 结果不能完整保存/恢复
5. Keep List 缺回分组和查看大图
6. 相似分组、质量评分、推荐理由还没有达到 MVP 的真实照片可用性
7. 缺少性能和人工测试集验收
