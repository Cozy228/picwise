# AI 挑片 App：Swift On-device Implementation Doc

目标：**纯 iOS、纯本地处理、无云端图片分析、无修图能力**。
核心任务：从一批照片里自动分组、排序、解释，帮用户决定：

```text
保留
备选
建议删除
值得精修
发布候选
```

---

# 1. 技术结论

## 1.1 主技术栈

| 层      | 技术                  | 选择理由                                                                                                                                         |
| ------ | ------------------- | -------------------------------------------------------------------------------------------------------------------------------------------- |
| UI     | SwiftUI             | 只做 iOS，原生即可                                                                                                                                  |
| 相册访问   | PhotosUI + PhotoKit | Photos picker 可在不申请完整相册权限的情况下让用户选择照片；PhotoKit 适合后续做相册级访问与受限权限处理。Apple 官方说明 PHPicker/Photos picker 可让用户选择照片而不要求完整照片库访问。([Apple Developer][1]) |
| 图像读取   | PHImageManager      | 从 PHAsset 请求缩略图 / 中等尺寸图 / 原图数据。Apple 的 PHImageManager 就是用于从 Photos 资源取图像。([Apple Developer][2])                                              |
| 图像相似度  | Vision FeaturePrint | Apple Vision 提供 `VNGenerateImageFeaturePrintRequest`，用于生成图像 feature print 并计算图像相似度。([Apple Developer][3])                                    |
| 人脸质量   | Vision Face APIs    | Vision 支持人脸 landmarks；Face Capture Quality 可产生人脸捕获质量分。([GitHub][4])                                                                          |
| 模型推理   | Core ML             | Core ML 是 Apple 平台的本地 ML 推理框架，支持把 PyTorch / TensorFlow 等模型转换为 Core ML 并集成到 App。([Apple Developer][5])                                        |
| 低级图像计算 | Accelerate / vImage | vImage 是 Apple 的高性能图像处理库，支持卷积、几何变换、直方图等图像操作。([Apple Developer][6])                                                                           |
| 本地存储   | SQLite + GRDB       | GRDB 是 Swift 的 SQLite toolkit，适合做可控 schema、批量写入、索引和并发读取。([GitHub][7])                                                                        |
| 后台补充处理 | BackgroundTasks     | Apple BackgroundTasks 可用于让 App 在后台更新内容或执行分钟级处理任务，但系统仍可能中断。([Apple Developer][8])                                                             |
iOS 26+：
优先使用 BGContinuedProcessingTask
用于用户显式发起的“分析这批照片”

iOS 17～25：
前台处理为主
beginBackgroundTask 做短时间收尾
BGProcessingTask 做非即时的补充索引
Live Activity 只做进度展示，不作为执行保障

## 1.2 不采用

| 技术                                | 不采用原因                                                                          |
| --------------------------------- | ------------------------------------------------------------------------------ |
| React Native                      | 核心能力全是 PhotoKit / Vision / Core ML / Accelerate，RN 只会变成壳                       |
| 云端推理                              | 产品隐私定位不允许                                                                      |
| OpenCV 作为 P0 依赖                   | 包体、编译、Swift 集成复杂；BRISQUE 可以后置                                                  |
| 直接跑 MUSIQ 大模型                     | Transformer + 多尺度输入，on-device 批量处理成本太高                                         |
| Core ML on-device training 作为 MVP | Apple 支持可更新模型和 MLUpdateTask，但工程复杂度高；MVP 用本地线性 ranker 更稳。([Apple Developer][9]) |

---

# 2. 产品工程原则

## 2.1 纯本地原则

```text
照片不上传
embedding 不上传
用户选择偏好不上传
分析结果不上传
模型推理全部本地完成
```

允许：

```text
App Store 下载 App 内置模型
后续版本通过 App 更新替换模型
可选：模型包随 App Bundle 发布
```

不做：

```text
远程图片分析
远程美学评分
远程人脸检测
远程相册索引
```

## 2.2 核心不是评分，而是组内决策

主输出不是：

```text
照片 A：87 分
照片 B：82 分
```

主输出是：

```text
这一组推荐保留第 6 张
第 4 张作为备选
第 1、2、3 张建议删除
```

分数只作为内部排序依据。

---

# 3. 总体架构

```text
App
├── Presentation
│   ├── SwiftUI Views
│   ├── ViewModels
│   └── Navigation
│
├── PhotoAccess
│   ├── PhotosPickerAdapter
│   ├── PhotoKitAssetProvider
│   ├── PHImageManagerClient
│   └── ThumbnailCache
│
├── AnalysisPipeline
│   ├── SessionBuilder
│   ├── PreflightAnalyzer
│   ├── FeatureExtractor
│   ├── GroupingEngine
│   ├── RankingEngine
│   ├── ExplanationEngine
│   └── ResultWriter
│
├── ML
│   ├── VisionFeaturePrintExtractor
│   ├── FaceAnalyzer
│   ├── TechnicalQualityAnalyzer
│   ├── AestheticScorer
│   ├── CompositionScorer
│   ├── MobileCLIPEncoder optional
│   └── PreferenceRanker
│
├── Persistence
│   ├── GRDB Database
│   ├── FeatureStore
│   ├── GroupStore
│   ├── PreferenceStore
│   └── ModelRegistry
│
└── System
    ├── BackgroundTaskScheduler
    ├── ThermalStateMonitor
    ├── BatteryPolicy
    └── PrivacyGuard
```

---

# 4. 推荐 iOS 版本策略

## MVP 建议

```text
Minimum iOS: 17
Target iOS: 18 / 19
```

原因：

```text
SwiftUI、PhotosUI、Vision、Core ML、BackgroundTasks 都足够成熟
iOS 17+ 可以减少兼容层
国内 iPhone 用户如果是愿意为 AI 工具付费的人，系统版本通常不会太旧
```

如果你特别在意覆盖率，可以降到 iOS 16，但会增加测试面。

---

# 5. 核心流程

## 5.1 用户流程

```text
用户选择照片
  ↓
创建 PickSession
  ↓
生成缩略图
  ↓
快速预分析
  ↓
特征提取
  ↓
相似照片分组
  ↓
组内排序
  ↓
生成推荐理由
  ↓
用户确认 / 改选
  ↓
记录 pairwise preference
  ↓
输出挑片结果
```

## 5.2 工程 pipeline

```text
PHAsset[]
  ↓
AssetSnapshot[]
  ↓
ThumbnailImage[]
  ↓
BasicFeature[]
  ↓
EmbeddingFeature[]
  ↓
PhotoGroup[]
  ↓
RankedGroup[]
  ↓
PickResult
```

---

# 6. 相册访问实现

## 6.1 MVP：PhotosPicker 优先

MVP 首页：

```text
开始挑片
选择照片
```

使用 PhotosUI 的 PhotosPicker / PHPicker 风格入口。Apple 官方说明 PHPicker 可以让用户选择照片/视频，而不用让 App 拿完整 Photos Library access。([Apple Developer][1])

优点：

```text
隐私友好
首次转化更高
不需要一上来吓用户：允许访问全部照片
```

缺点：

```text
不能后台自动索引整个相册
不能主动扫描最近照片
```

但 MVP 足够。

## 6.2 v0.2：PhotoKit 受限权限

后续增加：

```text
最近照片
按日期挑片
相册级挑片
```

此时引导用户授权 PhotoKit limited / full access。Apple 文档明确：App 只有在用户授权后才能访问 Photos library，iOS 14 起用户可以控制 App 能访问哪些照片。([Apple Developer][10])

---

# 7. 图像加载策略

## 7.1 不读取原图作为默认输入

不要一上来读取全尺寸图。

推荐尺寸：

| 用途                  |                     输入尺寸 |
| ------------------- | -----------------------: |
| 缩略图展示               |      256 px longest side |
| blur / exposure     |      512 px longest side |
| Vision FeaturePrint |               512～768 px |
| NIMA / aesthetic    | 224 / 299 / 384 px，取决于模型 |
| MobileCLIP          |       按模型要求，通常 224 / 336 |
| 人脸分析                |         1024 px 或人脸 crop |
| 最终预览                |               系统按需加载高质量图 |

## 7.2 缓存层

```text
Memory cache:
- 当前组缩略图
- 当前滑动窗口前后 2 组

Disk cache:
- normalized thumbnail JPEG/HEIF
- feature vectors
- model scores
```

不要缓存用户原图副本。
缓存只存分析用缩略图和 feature。

---

# 8. 数据库设计

推荐 SQLite + GRDB。GRDB 是 Swift 的 SQLite toolkit，并支持数据库观察、并发和迁移等能力。([The Swift Package Index][11])

## 8.1 表结构

### `assets`

```sql
CREATE TABLE assets (
  id TEXT PRIMARY KEY,
  local_identifier TEXT NOT NULL,
  creation_date REAL,
  width INTEGER,
  height INTEGER,
  media_subtype INTEGER,
  pixel_hash TEXT,
  imported_at REAL NOT NULL
);
```

### `features`

```sql
CREATE TABLE features (
  asset_id TEXT NOT NULL,
  model_version TEXT NOT NULL,

  blur_score REAL,
  exposure_score REAL,
  contrast_score REAL,
  overexposed_ratio REAL,
  underexposed_ratio REAL,

  face_count INTEGER,
  main_face_quality REAL,
  eye_open_score REAL,
  face_sharpness REAL,

  aesthetic_score REAL,
  composition_score REAL,
  color_score REAL,
  subject_score REAL,

  featureprint BLOB,
  clip_embedding BLOB,

  created_at REAL NOT NULL,

  PRIMARY KEY (asset_id, model_version)
);
```

### `pick_sessions`

```sql
CREATE TABLE pick_sessions (
  id TEXT PRIMARY KEY,
  title TEXT,
  mode TEXT NOT NULL,
  created_at REAL NOT NULL,
  completed_at REAL
);
```

### `groups`

```sql
CREATE TABLE groups (
  id TEXT PRIMARY KEY,
  session_id TEXT NOT NULL,
  group_type TEXT NOT NULL,
  created_at REAL NOT NULL
);
```

### `group_items`

```sql
CREATE TABLE group_items (
  group_id TEXT NOT NULL,
  asset_id TEXT NOT NULL,
  rank INTEGER,
  decision TEXT,
  confidence REAL,
  final_score REAL,
  reason_codes TEXT,

  PRIMARY KEY (group_id, asset_id)
);
```

### `preference_events`

```sql
CREATE TABLE preference_events (
  id TEXT PRIMARY KEY,
  session_id TEXT NOT NULL,
  group_id TEXT NOT NULL,
  winner_asset_id TEXT NOT NULL,
  loser_asset_id TEXT NOT NULL,
  context TEXT,
  created_at REAL NOT NULL
);
```

### `user_ranker`

```sql
CREATE TABLE user_ranker (
  id TEXT PRIMARY KEY,
  version TEXT NOT NULL,
  weights BLOB NOT NULL,
  updated_at REAL NOT NULL
);
```

---

# 9. 算法模块设计

# 9.1 相似照片分组

## 目标

把用户导入的照片分成：

```text
连拍人像组
同场景风景组
同一食物/探店组
宠物/孩子瞬间组
单独照片
```

## v0.1 分组策略

```text
Step 1：时间粗分组
Step 2：尺寸 / media subtype / burst 信息辅助
Step 3：Vision FeaturePrint 计算视觉距离
Step 4：小组内聚类
```

Vision FeaturePrint 是 Apple 官方提供的图像相似度路径；`VNGenerateImageFeaturePrintRequest` 用于生成图像 feature print，Apple 也有“Analyzing Image Similarity with Feature Print”的官方说明。([Apple Developer][3])

## 伪逻辑

```swift
struct AssetFeature {
    let assetID: String
    let creationDate: Date
    let featurePrint: VNFeaturePrintObservation
}

func groupAssets(_ assets: [AssetFeature]) -> [PhotoGroup] {
    let temporalBuckets = bucketByTime(assets, maxGap: 30)
    return temporalBuckets.flatMap { bucket in
        clusterByFeatureDistance(bucket, threshold: 0.35)
    }
}
```

## 阈值策略

不要写死一个全局阈值。

```text
人像连拍：距离阈值更严格
风景同场景：距离阈值更宽松
时间间隔短：阈值更宽松
时间间隔长：阈值更严格
```

## 注意点

`VNFeaturePrintObservation` 的距离值在不同 iOS Vision revision 下可能变化，所以数据库里必须记录：

```text
vision_revision
iOS_version
feature_version
```

换系统或模型版本后，旧 feature 需要重新计算或隔离。

---

# 9.2 技术质量评分

技术质量先做确定性指标，别一开始依赖大模型。

## 9.2.1 Blur score

输入：

```text
512 px longest side luminance image
```

算法：

```text
Laplacian variance
Tenengrad gradient
face crop sharpness
```

推荐组合：

```text
global_blur_score = normalize(laplacian_variance)
face_blur_score = normalize(face_crop_laplacian)
```

人像组里用：

```text
blur_score = 0.4 * global_blur + 0.6 * face_blur
```

非人像组：

```text
blur_score = global_blur
```

用 Accelerate / vImage 做卷积和灰度处理。Apple vImage 支持 convolution、histogram、几何变换等高性能图像操作。([Apple Developer][6])

## 9.2.2 Exposure score

输入：

```text
512 px luminance image
optional: main face crop
```

指标：

```text
mean_luma
p1 / p5 / p95 / p99
overexposed_ratio: luma > 0.98
underexposed_ratio: luma < 0.02
face_mean_luma
dynamic_range
```

规则：

```text
严重过曝：降权
严重欠曝：降权
人脸曝光异常：人像强降权
局部高光少量溢出：轻微降权
```

## 9.2.3 BRISQUE

BRISQUE 是 no-reference image quality assessment，也就是不需要参考图的图像质量评价。OpenCV 的 `QualityBRISQUE` 是一个现成实现。([ResearchGate][12])

但 v0.1 不建议引入 OpenCV。

建议：

```text
v0.1：自实现 blur / exposure / contrast / face sharpness
v0.2：训练一个 lightweight technical quality Core ML head
v0.3：如果确实需要，再评估 BRISQUE native 实现
```

原因：

```text
BRISQUE 对“手机挑片”未必比具体缺陷指标更直接
OpenCV iOS 包体和构建复杂度不值得 P0 承担
```

---

# 9.3 人像质量评分

人像是高频使用场景，必须 P0 做好。

## Vision 输入

```text
1024 px image
main face crop
```

Apple Vision 支持人脸 landmarks request；Face Capture Quality request 会输出一个浮点质量值，常用于判断人脸捕获质量。([GitHub][4])

## 指标

```text
face_count
main_face_area_ratio
main_face_centering
face_capture_quality
face_sharpness
eye_open_score
mouth_expression_score optional
head_cutoff_risk
body_cutoff_risk optional
```

## 初版规则

```text
闭眼 / 半闭眼：强降权
脸部不清晰：强降权
脸太小：中降权
多人照片里主脸不明确：中降权
头顶/下巴被切：中降权
```

## eye_open_score

v0.1 可用 landmarks 估算：

```text
eye_aspect_ratio = eye_height / eye_width
```

如果低于阈值：

```text
closed / half_closed
```

后续可以训练一个小型 eye-state classifier：

```text
input: eye crop
output: open / half_closed / closed
```

---

# 9.4 美学评分：NIMA-small

NIMA 的核心不是预测一个简单均值，而是预测人类评分分布。Google Research 说明 NIMA 会预测 human opinion score distribution，AVA 数据集中每张照片平均约 200 人评分，NIMA 的 aesthetic ranking 接近人类平均评分。([Google Research][13])

## 用法

NIMA 不做最终裁判，只做：

```text
aesthetic_baseline_score
```

推荐模型：

```text
MobileNetV2 / EfficientNet-Lite backbone
NIMA head: 10-bin rating distribution
output:
- mean_score
- std_score
```

## Core ML 转换

使用 coremltools。Apple/Core ML Tools 官方说明支持把 PyTorch、TensorFlow 等模型转换到 Core ML model package，并可读写、优化和验证 Core ML 模型。([GitHub][14])

## 训练方式

离线训练：

```text
AVA / 自有标注数据
input: 224 or 299 image
target: 1-10 distribution
loss: Earth Mover's Distance / KL / CE
```

端上推理：

```text
image -> NIMA Core ML -> aesthetic_mean, aesthetic_uncertainty
```

## 注意

NIMA 输出的是“大众审美 baseline”。
不要让它压过组内人脸清晰度、闭眼、曝光这些硬指标。

---

# 9.5 CLIP Aesthetic / MobileCLIP

CLIP Aesthetic 常见方式：

```text
image -> CLIP image embedding -> MLP / linear head -> aesthetic score
```

LAION 的 aesthetic predictor 就是这一类路线。Apple 的 MobileCLIP 是面向移动设备 runtime performance 优化的 image-text 模型，Apple 也提供了 MobileCLIP 研究和 Core ML 导出模型。([Apple Machine Learning Research][15])

## 本项目用法

不建议 v0.1 就强依赖 MobileCLIP。
建议作为 v0.2 的增强：

```text
MobileCLIP image encoder
  ↓
embedding
  ↓
multi-head scorer:
- aesthetic
- composition
- color harmony
- content interest
- user preference projection
```

## 为什么不是 P0

```text
模型包体更大
推理更慢
embedding 缓存更重
首次分析 100 张照片时容易发热
```

## v0.2 方案

```text
Vision FeaturePrint：继续负责相似分组
MobileCLIP：负责语义与审美 embedding
NIMA：可保留为 baseline
```

---

# 9.6 MUSIQ

MUSIQ 是 Google 的 Multi-scale Image Quality Transformer，优势是可以处理 full-size image、不同分辨率和不同长宽比；Google 介绍其目标就是在不固定裁剪/缩放破坏构图的情况下做图像质量/美学评价。([ACM Digital Library][16])

但不建议直接部署端上。

## 推荐定位

```text
MUSIQ = offline teacher model
not on-device runtime model
```

流程：

```text
离线：
MUSIQ / 大模型 teacher
  ↓
生成 technical / aesthetic / composition pseudo labels
  ↓
训练轻量 student model

端上：
student Core ML model
```

## 原因

```text
MUSIQ 成本高
端上批量跑 100 张不现实
Transformer 多尺度推理复杂
用户等待时间、发热、电量风险都高
```

---

# 9.7 CADB / PARA

CADB 是图像构图评价数据集，包含 9,497 张图像，每张由 5 位有美术背景的评分者给 1～5 的构图质量分。([GitHub][17])

PARA 是 personalized image aesthetics 数据集，包含 31,220 张图、438 名受试者标注、9 个图像客观属性和 4 个主观属性。([arXiv][18])

## 用法

不要把 CADB / PARA 作为端上资源。
它们用于离线训练：

```text
composition_score_head
lighting_score_head
color_score_head
subject_interest_head
personal_preference_pretrain
```

## 端上模型

```text
Lightweight Multi-head Image Scorer
input: resized image / embedding
output:
- composition_score
- lighting_score
- color_score
- subject_score
- aesthetic_score
```

---

# 9.8 用户 pairwise preference 个性化

## 核心思想

用户不打分，只做选择。

```text
AI 推荐 A
用户改选 B
=> B > A
```

```text
用户保留 A，删除 B
=> A > B
```

```text
用户标记 A 为“值得精修”
=> A 加正样本
```

## 特征向量

```text
x(photo) = [
  blur_score,
  exposure_score,
  contrast_score,
  face_quality,
  eye_open_score,
  aesthetic_score,
  composition_score,
  color_score,
  subject_score,
  main_face_area_ratio,
  background_clutter_score,
  scene_type_onehot,
  optional_clip_embedding_projection
]
```

## 本地 ranker

MVP 不用 Core ML update。
直接本地实现线性 pairwise ranker：

```text
score_user(photo) = w · x(photo)
```

pairwise loss：

```text
loss = -log sigmoid(score(winner) - score(loser))
```

更新：

```text
w = w - lr * gradient
```

## 为什么不用 Core ML on-device training 作为 P0

Apple Core ML 确实支持在设备上用 `MLUpdateTask` 更新可更新模型。([Apple Developer][9])
但 MVP 用线性 ranker 更可控：

```text
更容易 debug
更容易解释
不会引入可更新模型格式复杂度
不需要准备 Core ML training input pipeline
```

后续可以把 ranker 替换为：

```text
small MLP Core ML updatable model
```

但不是第一版。

---

# 10. 最终排序公式

## 10.1 通用模式

```text
final_score =
  0.30 * technical_score
+ 0.20 * subject_score
+ 0.20 * aesthetic_score
+ 0.15 * composition_score
+ 0.10 * user_preference_score
+ 0.05 * diversity_score
```

## 10.2 人像模式

```text
final_score =
  0.25 * face_quality
+ 0.20 * eye_open_score
+ 0.20 * technical_score
+ 0.15 * composition_score
+ 0.10 * aesthetic_score
+ 0.10 * user_preference_score
```

## 10.3 风景模式

```text
final_score =
  0.30 * composition_score
+ 0.25 * exposure_score
+ 0.20 * aesthetic_score
+ 0.15 * technical_score
+ 0.10 * user_preference_score
```

## 10.4 美食/探店模式

```text
final_score =
  0.25 * subject_score
+ 0.20 * color_score
+ 0.20 * exposure_score
+ 0.15 * composition_score
+ 0.10 * aesthetic_score
+ 0.10 * user_preference_score
```

## 10.5 删除候选规则

不是低分就删。删除候选必须更保守：

```text
delete_candidate if:
- same group has clearly better photo
- photo is duplicate or near duplicate
- severe blur
- closed eyes in portrait group
- severe exposure failure
```

避免：

```text
AI 觉得不好看就建议删除
```

这会伤害信任。

---

# 11. Explanation Engine

解释不要用 LLM。
纯本地、规则生成即可。

## 11.1 reason codes

```text
face_sharpest_in_group
best_expression
eyes_open
less_motion_blur
better_exposure
cleaner_background
better_composition
less_subject_cutoff
more_balanced_frame
more_distinct_from_others
duplicate_lower_quality
```

## 11.2 生成规则

```swift
func explain(winner: Photo, losers: [Photo]) -> [Reason] {
    var reasons: [Reason] = []

    if winner.faceSharpness > percentile(losers.faceSharpness, 80) {
        reasons.append(.faceSharpestInGroup)
    }

    if winner.eyeOpenScore > losers.averageEyeOpenScore + 0.2 {
        reasons.append(.eyesOpen)
    }

    if winner.exposureScore > losers.averageExposureScore + 0.15 {
        reasons.append(.betterExposure)
    }

    return Array(reasons.prefix(3))
}
```

## 11.3 用户文案

```text
推荐保留：
脸部最清晰，表情更自然，背景干扰更少。
```

```text
建议删除：
和第 6 张非常相似，但脸部略虚、眼睛半闭。
```

```text
备选：
构图不错，但曝光和清晰度略低于推荐图。
```

---

# 12. Performance Policy

## 12.1 单次处理目标

|   照片数 | 目标          |
| ----: | ----------- |
|  20 张 | 10～20 秒内出结果 |
|  50 张 | 30～60 秒     |
| 100 张 | 1～2 分钟      |
| 200 张 | 允许分批，显示进度   |

## 12.2 处理顺序

先快后慢：

```text
Phase 1：生成缩略图 + 基础质量
Phase 2：相似分组
Phase 3：组内排序
Phase 4：较慢模型补评分
Phase 5：用户查看时懒加载解释增强
```

用户不应该等所有模型跑完才看到结果。

## 12.3 调度策略

```text
低电量：降低并发
发热：暂停重模型
后台：只做缓存，不保证完成
前台：优先当前 session
```

可以用 `ProcessInfo.processInfo.thermalState` 作为本地调度依据。

---

# 13. 并发设计

## 13.1 Actor 分层

```swift
actor PhotoImageLoader { }
actor FeatureStore { }
actor ModelRunner { }
actor RankingEngine { }
```

## 13.2 Pipeline

```swift
func analyze(session: PickSession) async throws -> PickResult {
    let assets = try await assetProvider.loadAssets(session)
    let snapshots = try await snapshotBuilder.build(assets)

    let basicFeatures = try await withThrowingTaskGroup(of: BasicFeature.self) { group in
        for asset in snapshots {
            group.addTask {
                try await self.basicAnalyzer.analyze(asset)
            }
        }
        return try await group.collect()
    }

    let groups = try await groupingEngine.group(basicFeatures)
    let ranked = try await rankingEngine.rank(groups)

    return explanationEngine.buildResult(ranked)
}
```

## 13.3 并发限制

不要无限 TaskGroup。

```text
thumbnail loading: max 4
Vision requests: max 2
Core ML inference: max 1～2
database writes: single writer actor
```

---

# 14. Model Package 设计

## 14.1 Bundle 模型

```text
Models/
├── NIMA_MobileNet_v1.mlpackage
├── CompositionLite_v1.mlpackage
├── MobileCLIP_S0_Image_v1.mlpackage optional
└── ModelManifest.json
```

## 14.2 Manifest

```json
{
  "models": [
    {
      "name": "nima_mobilenet",
      "version": "1.0.0",
      "inputSize": [224, 224],
      "output": ["score_distribution"],
      "checksum": "..."
    },
    {
      "name": "composition_lite",
      "version": "1.0.0",
      "inputSize": [384, 384],
      "output": ["composition", "lighting", "color", "subject"]
    }
  ]
}
```

## 14.3 模型版本原则

所有 feature 必须绑定模型版本：

```text
feature_version = model_name + model_version + preprocessing_version
```

否则模型升级会污染历史数据。

---

# 15. MVP 模型取舍

## v0.1 必做

```text
Vision FeaturePrint
Vision face detection / landmarks / capture quality
blur score
exposure score
NIMA-small Core ML
rule-based composition
local pairwise ranker
```

## v0.1 不做

```text
MUSIQ runtime
full CLIP runtime
cloud VLM explanation
BRISQUE OpenCV dependency
Core ML on-device training
RAW / XMP / Lightroom workflow
```

## v0.2 加

```text
MobileCLIP image encoder
CLIP aesthetic MLP
CompositionLite multi-head model
better scene classifier
```

## v0.3 加

```text
MUSIQ teacher distillation
CADB/PARA fine-tuned student model
more stable personalized ranker
```

---

# 16. Rule-based Composition v0.1

不等模型成熟也可以先做一版构图评分。

## 输入

```text
主体框
人脸框
显著性区域 optional
边缘密度
亮度/色彩分布
```

## 指标

```text
subject_centering
rule_of_thirds_distance
headroom
edge_cutoff_risk
background_clutter
horizon_tilt
visual_balance
negative_space_ratio
```

## 简化实现

人像：

```text
main_face_position
face_area_ratio
top_margin
left_right_balance
head_cutoff
```

风景：

```text
horizon_tilt
sky_ground_ratio
central_subject_presence
edge_density_balance
```

美食：

```text
main_subject_area
color_saturation
table_clutter
cropping_completeness
```

这部分不需要一开始很准。
它主要服务 explanation：

```text
主体更完整
背景更干净
裁切更自然
```

---

# 17. 隐私与安全设计

## 17.1 用户可见声明

```text
所有照片分析均在本机完成。
照片不会上传。
个人挑片偏好只保存在本机。
```

## 17.2 数据最小化

保存：

```text
PHAsset localIdentifier
缩略图缓存 optional
feature vectors
scores
group decision
preference events
```

不保存：

```text
原图副本
人脸身份
人脸 embedding
用户真实姓名
地理位置明文 unless needed
```

## 17.3 删除

用户删除 App 数据时：

```text
删除所有 feature
删除所有 preference
删除 thumbnail cache
保留系统相册原图不受影响
```

---

# 18. UI 对工程的要求

## 18.1 结果页

每组卡片：

```text
推荐保留：大图
备选：小图
建议删除：折叠
理由：一句话
操作：确认 / 改选 / 跳过
```

## 18.2 不做危险删除

MVP 不直接删除系统相册照片。

只做：

```text
建议删除列表
导出列表
用户手动进入系统相册处理
```

后续如果做删除，必须二次确认，并使用 Photos 权限。

---

# 19. 测试方案

## 19.1 本地测试集

自己构建：

```text
人像连拍 500 组
旅行风景 300 组
美食探店 200 组
宠物/孩子 200 组
杂乱相册 100 组
```

每组人工标：

```text
best
backup
delete_candidate
reason tags
```

## 19.2 关键指标

```text
Top-1 命中率
Top-3 命中率
删除候选误伤率
平均处理耗时
峰值内存
机身发热
用户改选率
```

最重要的是：

```text
删除候选误伤率
```

宁可少建议删除，也不能错删好图。

---

# 20. 工程里程碑

## Milestone 1：Local Photo Session

```text
PhotosPicker 导入
PHAsset snapshot
缩略图展示
session 数据落库
```

## Milestone 2：Basic Quality

```text
blur score
exposure score
face detection
face quality
```

## Milestone 3：Similarity Grouping

```text
Vision FeaturePrint
时间 + 相似度聚类
组展示 UI
```

## Milestone 4：Ranking v0

```text
技术质量排序
人像特殊规则
保留 / 备选 / 删除候选
```

## Milestone 5：Aesthetic Model

```text
NIMA-small Core ML
aesthetic score 融入排序
```

## Milestone 6：Explanation

```text
reason codes
组内 A/B 对比理由
中文短文案
```

## Milestone 7：Preference Learning

```text
用户改选事件
pairwise preference
local linear ranker
```

---

# 21. 最终推荐实现路径

第一版不要追求论文模型全上。
正确顺序是：

```text
1. SwiftUI + PhotosPicker 跑通挑片 session
2. Vision FeaturePrint 做相似分组
3. blur / exposure / face quality 做硬质量排序
4. NIMA-small 做审美 baseline
5. rule-based composition 做解释增强
6. 用户改选数据做 pairwise preference
7. 后续再引入 MobileCLIP / CADB / PARA / MUSIQ distilled student
```

最小可用版本的核心能力应该是：

```text
我导入 80 张照片
App 自动分成 18 组
每组给我推荐 1 张最好
告诉我为什么
我可以快速改选
App 下次更懂我
```

这才是产品壁垒。
不是模型最先进，而是**本地、快、可信、能减少用户纠结**。

[1]: https://developer.apple.com/la/videos/play/wwdc2020/10652/?utm_source=chatgpt.com "Meet the new Photos picker - WWDC20 - Videos"
[2]: https://developer.apple.com/documentation/photos/phimagemanager?utm_source=chatgpt.com "PHImageManager | Apple Developer Documentation"
[3]: https://developer.apple.com/documentation/vision/vngenerateimagefeatureprintrequest?utm_source=chatgpt.com "VNGenerateImageFeaturePrintR..."
[4]: https://github.com/iamsingularity/WWDC-2019-Session-Notes/blob/master/README.md?utm_source=chatgpt.com "WWDC-2019-Session-Notes/README.md at master"
[5]: https://developer.apple.com/machine-learning/core-ml/?utm_source=chatgpt.com "Core ML - Machine Learning"
[6]: https://developer.apple.com/documentation/accelerate/vimage-library?utm_source=chatgpt.com "vImage | Apple Developer Documentation"
[7]: https://github.com/groue/GRDB.swift?utm_source=chatgpt.com "groue/GRDB.swift: A toolkit for SQLite databases, with a ..."
[8]: https://developer.apple.com/documentation/backgroundtasks?utm_source=chatgpt.com "Background Tasks | Apple Developer Documentation"
[9]: https://developer.apple.com/documentation/CoreML/personalizing-a-model-with-on-device-updates?utm_source=chatgpt.com "Personalizing a Model with On-Device Updates"
[10]: https://developer.apple.com/documentation/PhotoKit/delivering-an-enhanced-privacy-experience-in-your-photos-app?utm_source=chatgpt.com "Delivering an Enhanced Privacy Experience in Your ..."
[11]: https://swiftpackageindex.com/groue/GRDB.swift/v7.10.0/documentation/grdb?utm_source=chatgpt.com "GRDB | Documentation"
[12]: https://www.researchgate.net/publication/379379459_The_Inter-Relationship_Between_Photographic_Aesthetics_and_Technical_Quality?utm_source=chatgpt.com "The Inter-Relationship Between Photographic Aesthetics ..."
[13]: https://research.google/pubs/nima-neural-image-assessment/?utm_source=chatgpt.com "NIMA: Neural Image Assessment"
[14]: https://github.com/apple/coremltools/?utm_source=chatgpt.com "apple/coremltools: Core ML tools contain supporting ..."
[15]: https://machinelearning.apple.com/research/mobileclip?utm_source=chatgpt.com "MobileCLIP: Fast Image-Text Models through Multi-Modal ..."
[16]: https://dl.acm.org/doi/10.1145/3757377.3763896?utm_source=chatgpt.com "Cut2Next: Generating Next Shot via In-Context Tuning"
[17]: https://github.com/bcmi/Image-Composition-Assessment-Dataset-CADB?utm_source=chatgpt.com "bcmi/Image-Composition-Assessment-Dataset-CADB"
[18]: https://arxiv.org/abs/2203.16754?utm_source=chatgpt.com "Personalized Image Aesthetics Assessment with Rich Attributes"
