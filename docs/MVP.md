# Picwise v0.1 MVP PRD + Tech Doc

## 0. 产品定义

**Picwise 是一个纯本地 AI 挑片 App。**

v0.1 只解决一个问题：

> 用户选择一组照片后，Picwise 自动找出相似照片组，并推荐每组最值得保留的一张。

不做修图。
不做滤镜。
不做云端分析。
不做社交媒体发布助手。
不做完整相册清理。
不做专业摄影师工作流。

---

# Part 1：PRD

## 1. 产品目标

### 1.1 核心目标

让用户完成一次完整闭环：

```text
选择照片
→ 本地分析
→ 自动分组
→ 每组推荐最佳照片
→ 用户确认 / 改选
→ 得到推荐保留列表
```

### 1.2 MVP 成功判断

v0.1 只要证明：

```text
用户拍了很多相似照片时，Picwise 能帮他更快选出该保留的照片。
```

不是证明：

```text
AI 有高级审美
AI 懂小红书
AI 会学习用户偏好
AI 会修图
```

---

## 2. 产品边界

## 2.1 In Scope

| 功能     | 是否包含 | 说明                |
| ------ | ---: | ----------------- |
| 手动选择照片 |    是 | 使用系统照片选择器         |
| 本地分析   |    是 | 不上传照片             |
| 相似照片分组 |    是 | 按时间 + 图像相似度       |
| 每组推荐最佳 |    是 | 推荐 1 张最佳          |
| 每组备选   |    是 | 可给 1 张 backup     |
| 建议忽略   |    是 | 只标记，不删除系统照片       |
| 简单理由   |    是 | 更清晰 / 曝光更好 / 人脸更好 |
| 用户改选   |    是 | 用户可以把另一张设为最佳      |
| 结果汇总   |    是 | 展示所有推荐保留照片        |
| 本地数据清除 |    是 | 清除分析记录和缓存         |

## 2.2 Out of Scope

| 功能                    | v0.1 不做原因                      |
| --------------------- | ------------------------------ |
| 修图 / 滤镜 / 美颜          | 会偏离核心挑片                        |
| 删除系统照片                | 风险高，先只做建议                      |
| 云端分析                  | 不符合纯本地 MVP                     |
| NIMA / CLIP / MUSIQ   | 先用轻量规则和 Apple 原生 Vision 能力验证闭环 |
| 用户偏好学习                | v0.1 先记录行为，不影响排序               |
| 小红书首图 / 朋友圈九宫格        | 后续扩展，不进入 v0.1                  |
| 后台完整处理                | v0.1 以前台分析为主                   |
| 账号系统                  | 没必要                            |
| 订阅 / 付费               | 没必要                            |
| RAW / XMP / Lightroom | 专业工作流，后置                       |

---

## 3. 用户画像

## 3.1 v0.1 目标用户

| 用户           | 场景         | 痛点              |
| ------------ | ---------- | --------------- |
| 普通 iPhone 用户 | 旅行、聚会、日常拍照 | 拍了很多相似照片，不想一张张看 |
| 给伴侣拍照的人      | 连拍人像       | 不知道哪张表情/清晰度最好   |
| 轻摄影用户        | 风景、街拍、探店   | 想快速筛出值得保留的照片    |
| 相册整理用户       | 一堆重复照片     | 怕删错，不知道哪张该留     |

## 3.2 非目标用户

| 用户       | 原因                      |
| -------- | ----------------------- |
| 商业摄影师    | 需要更复杂的 RAW / XMP / 批量导出 |
| 重修图用户    | 需求在编辑，不在挑片              |
| 单纯清理空间用户 | 需求是释放容量，不是选好图           |

---

## 4. 核心使用流程

```text
打开 Picwise
  ↓
点击 Start Picking
  ↓
选择 10～80 张照片
  ↓
Picwise 本地分析
  ↓
显示相似照片组
  ↓
每组展示推荐图、备选图、建议忽略图
  ↓
用户确认或改选
  ↓
生成“推荐保留”列表
```

---

## 5. 页面与功能

## 5.1 首页

### 目标

让用户明确知道 Picwise 是挑片工具，不是修图工具。

### 内容

```text
主按钮：Start Picking
副说明：Select photos. Picwise finds similar shots and recommends the best ones on your device.
入口：Privacy / Clear Local Data
```

### 验收标准

| 项     | 标准                             |
| ----- | ------------------------------ |
| 主流程入口 | 用户 1 次点击进入照片选择                 |
| 无误导   | 页面不出现修图、滤镜、发帖等能力暗示             |
| 隐私感知  | 用户能看到“on-device / no upload”含义 |

---

## 5.2 照片选择

### 目标

让用户手动选择一批照片进行挑片。

### 约束

```text
最少：10 张
建议最多：80 张
超过 80 张：提示本版建议分批处理
```

### 实现方向

使用 SwiftUI `PhotosPicker`。Apple PhotosUI 提供 Photos picker，让用户从照片库选择图片或视频供 App 使用；它适合 v0.1 的“用户主动选择一批照片”场景。([Apple Developer][1])

### 验收标准

| 项         | 标准                |
| --------- | ----------------- |
| 可选多张照片    | 支持 10～80 张        |
| 取消选择      | 用户取消后回到首页         |
| 图片加载失败    | 单张失败不影响整个 session |
| 不要求完整相册权限 | v0.1 不主动索引用户整个相册  |

---

## 5.3 分析进度页

### 目标

让用户知道正在本地分析，并展示可理解进度。

### 内容

```text
Analyzing on device...
Processed 24 / 63
Finding similar photos...
```

### 验收标准

| 项    | 标准              |
| ---- | --------------- |
| 进度可见 | 显示已处理 / 总数      |
| 可取消  | 用户可以中止当前分析      |
| 中止行为 | 已生成的临时数据可以清理    |
| 前台优先 | v0.1 不承诺退后台继续完成 |

---

## 5.4 分组结果页

### 目标

展示所有相似照片组，并给出明确推荐。

### 结构

每个组显示：

```text
Group 1 / 12
推荐保留：1 张
备选：0～1 张
建议忽略：其余相似低质照片
推荐理由：一句话
```

### 示例

```text
推荐保留
这张更清晰，曝光更稳定，人脸状态更好。
```

### 验收标准

| 项      | 标准                       |
| ------ | ------------------------ |
| 每组有推荐图 | 对于 size >= 2 的组必须有 1 张推荐 |
| 单图组    | 标记为 Single，不强行推荐删除       |
| 组内排序稳定 | 同一批照片重复分析，结果基本一致         |
| 用户可理解  | 每组至少有 1 条理由              |
| 不直接删除  | “建议忽略”不等于系统删除            |

---

## 5.5 分组详情页

### 目标

允许用户查看同组照片并手动改选。

### 内容

```text
大图：当前推荐
下方：同组缩略图
操作：
- Keep This
- Set as Best
- Mark as Ignore
```

### 验收标准

| 项       | 标准                                  |
| ------- | ----------------------------------- |
| 用户可改选   | 任意同组照片都能设为 best                     |
| 改选后状态更新 | 推荐保留列表同步变化                          |
| 行为记录    | 记录 winner / loser pair，但 v0.1 不用于训练 |
| 不破坏原图   | 不修改系统照片内容                           |

---

## 5.6 推荐保留列表

### 目标

用户最终得到一组“Picwise 推荐保留”的照片。

### 内容

```text
Recommended Keeps
- 12 groups
- 12 recommended photos
- 3 backup photos
```

### v0.1 操作

```text
查看大图
回到对应分组
保存本次结果
```

暂不做：

```text
创建系统相册
批量删除
批量导出
```

### 验收标准

| 项    | 标准                |
| ---- | ----------------- |
| 汇总完整 | 每个相似组最多 1 张主推荐    |
| 改选同步 | 用户改选后结果列表更新       |
| 可回看  | 当前 session 内可回看结果 |

---

# 6. 可测试结果

## 6.1 功能测试

| 测试项   | 输入           | 期望结果                 |
| ----- | ------------ | -------------------- |
| 普通导入  | 20 张照片       | 成功进入分析               |
| 最少数量  | 9 张照片        | 提示至少选择 10 张          |
| 超量选择  | 100 张照片      | 提示建议最多 80 张，可继续或重新选择 |
| 相似连拍  | 10 张同场景人像    | 分为 1～2 组             |
| 不相似照片 | 20 张不同场景     | 多数为单图组或小组            |
| 模糊照片  | 同组中一张明显模糊    | 模糊图不应成为推荐            |
| 闭眼照片  | 同组中一张闭眼      | 闭眼图不应成为推荐            |
| 取消分析  | 分析中点击取消      | 返回首页或选择页，无崩溃         |
| 用户改选  | 用户设另一张为 best | 结果页同步更新              |

## 6.2 质量测试

| 指标       |               v0.1 目标 |
| -------- | --------------------: |
| 20 张分析时间 |                ≤ 20 秒 |
| 50 张分析时间 |                ≤ 60 秒 |
| 80 张分析时间 |               ≤ 120 秒 |
| 峰值内存     |           不因 80 张照片崩溃 |
| 推荐可接受率   | 内测用户认为 Top-1 合理 ≥ 60% |
| 删除误伤率    |   “建议忽略”中明显好图比例 ≤ 10% |
| 崩溃率      |    核心流程 0 known crash |

## 6.3 人工测试集

v0.1 至少准备：

| 测试集       |   数量 |
| --------- | ---: |
| 人像连拍组     | 50 组 |
| 风景同场景组    | 30 组 |
| 美食/探店组    | 20 组 |
| 混合相册组     | 20 组 |
| 模糊/曝光异常样本 | 50 张 |

每组人工标注：

```text
best
backup
ignore
reason
```

---

# Part 2：Tech Doc

# 1. 技术目标

v0.1 技术目标：

```text
Swift 原生
纯本地
无云端
无账号
无付费
无修图
前台分析为主
80 张以内稳定处理
```

---

# 2. 技术栈

| 模块      | 技术                                           |
| ------- | -------------------------------------------- |
| UI      | SwiftUI                                      |
| 照片选择    | PhotosUI / PhotosPicker                      |
| 图像读取    | Transferable / UIImage / CGImage             |
| 图像相似度   | Vision FeaturePrint                          |
| 人脸检测    | Vision Face Detection / Face Capture Quality |
| 模糊 / 曝光 | Accelerate / vImage / Core Image             |
| 本地状态    | Swift Observable / ViewModel                 |
| 本地持久化   | SQLite / GRDB 或 v0.1 先用 JSON + file cache    |
| 并发      | Swift Concurrency                            |
| 模型      | v0.1 不引入自定义 Core ML 模型                       |

Core ML 是 Apple 的本地机器学习框架，后续可用于 NIMA-small、MobileCLIP 或自训练 scorer；但 v0.1 为了降低复杂度，先不依赖自定义模型。([Apple Developer][2])

---

# 3. 系统架构

```text
Picwise
├── AppShell
│   ├── HomeView
│   ├── PhotoSelectionView
│   ├── AnalysisProgressView
│   ├── GroupListView
│   ├── GroupDetailView
│   └── KeepListView
│
├── PhotoImport
│   ├── PhotoPickerService
│   ├── SelectedPhotoLoader
│   └── ImageDownsampler
│
├── Analysis
│   ├── AnalysisPipeline
│   ├── BasicQualityAnalyzer
│   ├── FaceAnalyzer
│   ├── FeaturePrintExtractor
│   ├── SimilarityGroupingEngine
│   ├── RankingEngine
│   └── ExplanationEngine
│
├── Storage
│   ├── SessionStore
│   ├── CacheStore
│   └── PreferenceEventStore
│
└── Domain
    ├── PickSession
    ├── PickAsset
    ├── PhotoFeature
    ├── PhotoGroup
    ├── PickDecision
    └── PickResult
```

---

# 4. Domain Model

## 4.1 PickSession

```swift
struct PickSession: Identifiable {
    let id: UUID
    let createdAt: Date
    var status: PickSessionStatus
    var assetIDs: [UUID]
}
```

## 4.2 PickAsset

```swift
struct PickAsset: Identifiable {
    let id: UUID
    let sourceIdentifier: String?
    let originalFilename: String?
    let width: Int
    let height: Int
    let creationDate: Date?
}
```

## 4.3 PhotoFeature

```swift
struct PhotoFeature {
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
```

## 4.4 PhotoGroup

```swift
struct PhotoGroup: Identifiable {
    let id: UUID
    var assetIDs: [UUID]
    var groupType: PhotoGroupType
}
```

## 4.5 PickDecision

```swift
enum PickDecision: String {
    case keep
    case backup
    case ignore
    case single
}
```

## 4.6 RankedAsset

```swift
struct RankedAsset {
    let assetID: UUID
    let score: Float
    let decision: PickDecision
    let reasonCodes: [ReasonCode]
}
```

---

# 5. Analysis Pipeline

## 5.1 Pipeline 总览

```text
Selected Photos
  ↓
Load thumbnail / medium image
  ↓
Basic quality analysis
  ↓
Face analysis
  ↓
FeaturePrint extraction
  ↓
Similarity grouping
  ↓
Group ranking
  ↓
Reason generation
  ↓
Pick result
```

## 5.2 处理尺寸

| 任务              |                    输入尺寸 |
| --------------- | ----------------------: |
| UI 缩略图          |     256 px longest side |
| Blur / exposure |     512 px longest side |
| FeaturePrint    | 512～768 px longest side |
| Face analysis   |    1024 px longest side |
| 大图预览            |                    按需加载 |

约束：

```text
不一次性加载所有原图。
不在主线程解码大图。
不缓存原图副本。
```

---

# 6. 子功能实现与目标

## 6.1 Photo Import

### 目标

从用户选择的照片生成可分析的本地 session。

### 实现

使用 `PhotosPicker` 多选。PhotosUI 的 Photos picker 让用户浏览并选择照片，适合这种“用户主动选择后 App 处理”的流程。([Apple Developer][1])

### 验收标准

| 项     | 目标                 |
| ----- | ------------------ |
| 选择数量  | 10～80 张            |
| 加载成功率 | 正常 iPhone 照片 ≥ 98% |
| 单张失败  | 不影响其余照片            |
| 加载耗时  | 50 张缩略图 ≤ 10 秒     |

---

## 6.2 Image Downsampling

### 目标

把输入照片转为分析尺寸，控制内存。

### 实现

```text
CGImageSourceCreateThumbnailAtIndex
或 UIImage downsample
```

### 验收标准

| 项         | 目标      |
| --------- | ------- |
| 不加载全尺寸进内存 | 是       |
| 80 张处理    | 不 OOM   |
| 方向修正      | 输出图方向正确 |
| HEIC/JPEG | 均可处理    |

---

## 6.3 Basic Quality Analyzer

### 目标

识别明显低质量照片，避免模糊/过曝图被推荐。

### 输入

```text
512 px longest side image
```

### 输出

```swift
struct BasicQuality {
    let blurScore: Float        // 0...1
    let exposureScore: Float    // 0...1
    let contrastScore: Float    // 0...1
    let overexposedRatio: Float
    let underexposedRatio: Float
}
```

### 算法方向

| 指标                | 算法                                      |
| ----------------- | --------------------------------------- |
| blurScore         | Laplacian variance / Tenengrad gradient |
| exposureScore     | 亮度直方图                                   |
| contrastScore     | luminance std / local contrast          |
| overexposedRatio  | luma > 0.98                             |
| underexposedRatio | luma < 0.02                             |

Accelerate / vImage 适合做卷积、直方图、几何变换等图像处理，Apple 文档也明确 vImage 是高性能图像处理框架。([Apple Developer][3])

### 验收标准

| 测试项    | 标准                |
| ------ | ----------------- |
| 明显模糊照片 | blurScore 显著低于清晰图 |
| 明显过曝照片 | exposureScore 降低  |
| 明显欠曝照片 | exposureScore 降低  |
| 正常照片   | 不被误判为严重缺陷         |
| 性能     | 50 张 ≤ 10 秒       |

---

## 6.4 Face Analyzer

### 目标

在人像相似组里，避免闭眼、脸虚、脸部状态差的照片被推荐。

### 输入

```text
1024 px longest side image
```

### 输出

```swift
struct FaceFeature {
    let faceCount: Int
    let mainFaceBox: CGRect?
    let faceQuality: Float?
    let eyeOpenScore: Float?
    let faceSharpness: Float?
}
```

### 算法方向

| 指标            | 实现                                |
| ------------- | --------------------------------- |
| faceCount     | Vision face detection             |
| faceQuality   | VNDetectFaceCaptureQualityRequest |
| eyeOpenScore  | Face landmarks eye aspect ratio   |
| faceSharpness | main face crop blur score         |
| face position | main face box                     |

Apple Vision 提供 `VNDetectFaceCaptureQualityRequest`，用于产生代表照片中人脸 capture quality 的浮点值；Apple 也有“Selecting a selfie based on capture quality”的官方示例方向。([Apple Developer][4])

### 验收标准

| 测试项    | 标准        |
| ------ | --------- |
| 单人人像   | 检测到主脸     |
| 多人人像   | 至少能提取最大主脸 |
| 明显闭眼   | 不推荐为 best |
| 脸部明显模糊 | 不推荐为 best |
| 无人脸照片  | 不影响非人像排序  |

---

## 6.5 FeaturePrint Extractor

### 目标

为每张照片生成图像相似度特征，用于分组。

### 实现

使用 Vision `VNGenerateImageFeaturePrintRequest`。Apple Vision 的 Feature Print 能用于分析图像相似度，`VNFeaturePrintObservation` 支持计算不同图像 feature print 的距离。([Apple Developer][5])

### 输出

```swift
struct SimilarityFeature {
    let assetID: UUID
    let featurePrint: VNFeaturePrintObservation
}
```

### 验收标准

| 测试项     | 标准            |
| ------- | ------------- |
| 同一连拍    | 距离更近          |
| 不同场景    | 距离更远          |
| 同场景不同角度 | 可聚为同组或相邻组     |
| 性能      | 50 张 ≤ 20 秒   |
| 稳定性     | 同一图片重复生成可比较结果 |

---

## 6.6 Similarity Grouping Engine

### 目标

把用户选择的照片分为相似组。

### v0.1 策略

```text
1. 按拍摄时间排序
2. 根据时间间隔做 coarse bucket
3. bucket 内计算 feature distance
4. 距离低于阈值则合并为同组
5. size = 1 的组标记 single
```

### 分组参数初始值

```text
timeBucketGap = 30 秒
featureDistanceThreshold = 经验阈值，需要测试集调参
minGroupSize = 2
```

### 输出

```swift
struct PhotoGroup {
    let id: UUID
    let assetIDs: [UUID]
    let groupType: PhotoGroupType
}
```

### 验收标准

| 测试项      | 标准          |
| -------- | ----------- |
| 人像连拍     | 大部分应聚为同组    |
| 风景同场景    | 应聚为同组或少量相邻组 |
| 完全不同照片   | 不应强行聚为一组    |
| 80 张混合照片 | 结果可读，组数量合理  |
| 可调参      | 阈值可通过配置调整   |

---

## 6.7 Ranking Engine

### 目标

在每个相似组内给出推荐保留、备选、建议忽略。

### v0.1 排序公式

```text
base_score =
  0.40 * blurScore
+ 0.25 * exposureScore
+ 0.20 * faceScore
+ 0.10 * contrastScore
+ 0.05 * simpleCompositionScore
```

### faceScore 规则

```text
如果检测到人脸：
  faceScore = 0.6 * faceQuality + 0.4 * eyeOpenScore

如果没有人脸：
  faceScore = neutral = 0.5
```

### hard penalty

```text
严重模糊：-0.4
严重过曝：-0.3
严重欠曝：-0.3
闭眼：-0.4
脸部区域明显虚：-0.3
```

### 决策规则

```text
组内最高分：keep
第二名且分差不大：backup
其余：ignore
单图组：single
```

### 验收标准

| 测试项        | 标准        |
| ---------- | --------- |
| 同组清晰 vs 模糊 | 清晰图排名更高   |
| 睁眼 vs 闭眼   | 睁眼图排名更高   |
| 正常曝光 vs 过曝 | 正常曝光排名更高  |
| 低质重复图      | 标为 ignore |
| 单图组        | 不标 ignore |

---

## 6.8 Explanation Engine

### 目标

用短句解释为什么推荐这张。

### 不使用 LLM

v0.1 纯规则生成。

### reason codes

```swift
enum ReasonCode {
    case sharper
    case betterExposure
    case betterFaceQuality
    case eyesOpen
    case lessBlur
    case betterContrast
    case similarButLowerQuality
}
```

### 文案规则

```text
sharper → 这张更清晰
betterExposure → 曝光更稳定
betterFaceQuality → 人脸状态更好
eyesOpen → 眼睛状态更自然
similarButLowerQuality → 和推荐图相似，但质量略低
```

### 验收标准

| 项           | 标准                    |
| ----------- | --------------------- |
| 每组 keep 有理由 | 至少 1 条                |
| 理由不超过 3 条   | 避免噪音                  |
| 理由和分数一致     | 不能说清晰但实际 blurScore 更低 |
| 中文自然        | 用户能直接理解               |

---

## 6.9 User Override

### 目标

用户可以纠正 AI 结果。

### 操作

```text
Set as Best
Mark as Backup
Mark as Ignore
```

### 数据记录

```swift
struct PreferenceEvent {
    let sessionID: UUID
    let groupID: UUID
    let winnerAssetID: UUID
    let loserAssetID: UUID
    let eventType: PreferenceEventType
    let createdAt: Date
}
```

### v0.1 约束

```text
只记录，不训练。
不改变全局模型。
只影响当前 session 的结果。
```

### 验收标准

| 项      | 标准 |
| ------ | -- |
| 改选即时生效 | 是  |
| 结果页同步  | 是  |
| 可重复改选  | 是  |
| 不崩溃    | 是  |
| 行为可落库  | 是  |

---

# 7. 本地存储

## 7.1 v0.1 推荐

为了快，可以先不用复杂数据库：

```text
Session JSON
Thumbnail disk cache
Feature binary cache
```

如果你预计很快进入 v0.2，可以直接上 SQLite + GRDB。GRDB 是 Swift 的 SQLite toolkit，适合 App 本地数据库、迁移和并发访问。([pointfree.co][6])

## 7.2 数据保存范围

保存：

```text
session metadata
asset id
analysis scores
group result
user override event
thumbnail cache
```

不保存：

```text
原图副本
人脸身份
云端副本
地理位置明文
通讯录/账号信息
```

---

# 8. 并发与性能

## 8.1 并发限制

```text
image loading max concurrency: 4
feature print max concurrency: 2
face analysis max concurrency: 2
database write: serial
```

## 8.2 前台处理为主

v0.1 不承诺后台完成。
分析中用户离开 App，可以暂停或保存已完成进度。

## 8.3 断点策略

每张照片完成后写入：

```text
basic feature
face feature
feature print
```

每组完成后写入：

```text
group ranking
decision
reason code
```

这样即使任务被打断，也能恢复。

---

# 9. Error Handling

| 错误              | 处理                            |
| --------------- | ----------------------------- |
| 照片加载失败          | 标记 failed，继续分析其他照片            |
| 图片格式异常          | 跳过并提示                         |
| Vision 请求失败     | 降级为 basic quality 排序          |
| 人脸检测失败          | 按非人像照片处理                      |
| FeaturePrint 失败 | 该照片不参与相似分组，单独成组               |
| 用户取消            | 清理临时任务，保留可恢复 session optional |
| 内存压力            | 降低并发，清理 image cache           |

---

# 10. MVP 不使用的模型能力

## 10.1 NIMA

后续用于大众美学 baseline。
v0.1 不用，避免模型训练/转换/包体复杂度。

## 10.2 CLIP Aesthetic / MobileCLIP

后续用于语义审美和更强 embedding。
v0.1 不用，避免推理慢和调参复杂。

## 10.3 MUSIQ

后续可作为离线 teacher model。
v0.1 不上端。

## 10.4 CADB / PARA

后续用于训练 composition / aesthetic scorer。
v0.1 不接入。

## 10.5 用户偏好 Ranker

v0.1 只记录用户 override。
v0.2 再用 pairwise preference 学习权重。

---

# 11. Milestone

## M1：照片选择与 Session

目标：

```text
用户能选择 10～80 张照片，并进入分析 session。
```

验收：

```text
可选择照片
可取消
可展示缩略图
可创建 session
```

---

## M2：基础质量分析

目标：

```text
每张照片生成 blur / exposure / contrast 分数。
```

验收：

```text
明显模糊图得分低
明显过曝图得分低
50 张处理不崩溃
```

---

## M3：人脸分析

目标：

```text
人像照片能识别人脸状态，避免闭眼/脸虚图成为推荐。
```

验收：

```text
单人人像可检测主脸
闭眼图降权
脸虚图降权
无人脸图不报错
```

---

## M4：相似分组

目标：

```text
连拍/同场景照片能自动聚为组。
```

验收：

```text
人像连拍多数聚为同组
不同场景不强行合并
每组可进入详情
```

---

## M5：组内推荐

目标：

```text
每组给出 keep / backup / ignore。
```

验收：

```text
每组 1 张 keep
低质图不成为 keep
用户可理解结果
```

---

## M6：推荐理由

目标：

```text
每组至少给出一句可理解理由。
```

验收：

```text
理由和分数逻辑一致
中文自然
不超过 3 条
```

---

## M7：用户改选与结果页

目标：

```text
用户可以纠正 AI 推荐，并得到最终推荐保留列表。
```

验收：

```text
改选即时生效
结果页同步
可回到分组详情
```

---

# 12. v0.1 最终交付标准

Picwise v0.1 完成时，应满足：

```text
用户选择 10～80 张照片。
Picwise 在本机分析照片。
Picwise 自动找出相似照片组。
每组推荐 1 张最值得保留的照片。
每组最多给 1 张备选。
明显模糊、闭眼、过曝照片不会被优先推荐。
用户可以手动改选。
Picwise 生成推荐保留列表。
整个过程不上传照片，不修改原图，不删除系统照片。
```

---

# 13. 一句话约束

v0.1 只做这个：

```text
Picwise helps you choose the best shot from similar photos.
```

其他所有东西都后置。

[1]: https://developer.apple.com/documentation/PhotosUI/PhotosPicker?utm_source=chatgpt.com "PhotosPicker | Apple Developer Documentation"
[2]: https://developer.apple.com/documentation/coreml/mlcomputedeviceprotocol?utm_source=chatgpt.com "MLComputeDeviceProtocol"
[3]: https://developer.apple.com/documentation/accelerate/vimage-library?utm_source=chatgpt.com "vImage | Apple Developer Documentation"
[4]: https://developer.apple.com/documentation/vision/vndetectfacecapturequalityrequest?utm_source=chatgpt.com "VNDetectFaceCaptureQualityRe..."
[5]: https://developer.apple.com/documentation/vision/vngenerateimagefeatureprintrequest?utm_source=chatgpt.com "VNGenerateImageFeaturePrintR..."
[6]: https://www.pointfree.co/collections/livestreams/livestreams/ep313-point-free-live-sqlitedata?utm_source=chatgpt.com "Video #313: Point-Free Live: SQLiteData"
