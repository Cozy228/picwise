# Picwise UI 端到端串通计划

> 日期：2026-04-28
> 目标：将已有组件连通，使 App 能跑通完整流程并通过 App Store 审核
> 前置文档：`docs/superpowers/plans/2026-04-28-picwise-mvp.md`（原始 MVP 计划）

---

## 现状

MVP 计划的 14 个 Task 中，**所有组件文件已创建，单元测试已通过**，但 UI 层与分析层之间的数据流完全断开：

```
PhotosPicker ──✅──→ validateSelection(count:)
                         │
                         ╳  ← 断点：没有调用 SelectedPhotoLoader
                         │
              SelectedPhotoLoader ──╳──→ ImageDownsampler ──╳──→ 缩略图缓存
                         │
              AnalysisPipeline ──╳──→ finishAnalysis() ──╳──→ GroupListView
```

**结果：** App 启动后只能停在首页或卡在"Analyzing"空转，审核员看不到任何照片或分析结果。

---

## Task 列表

### T1: AppModel 接入照片加载和分析管线

**改动文件：** `picwise/AppShell/AppModel.swift`

- [ ] 添加 `thumbnails: [UUID: UIImage]` 属性，存储降采样后的缩略图
- [ ] 添加 `analysisTask: Task<Void, Never>?` 用于取消
- [ ] 实现 `runAnalysis(items: [PhotosPickerItem])` 方法：
  1. 调用 `SelectedPhotoLoader.load(items:)` 加载原始数据
  2. 用 `ImageDownsampler` 为每张照片生成缩略图，存入 `thumbnails`
  3. 构造 `PickAsset` 数组和 `imageDataByAssetID` 字典
  4. 调用 `AnalysisPipeline.run()` 并将 progress 回调更新到 `self.progress`
  5. 完成后调用 `finishAnalysis(groups:)`
- [ ] `cancelAnalysis()` 中调用 `analysisTask?.cancel()` 并清理状态

### T2: HomeView 连接照片加载

**改动文件：** `picwise/AppShell/HomeView.swift`

- [ ] `onChange(of: selectedItems)` 中，验证通过后调用 `model.runAnalysis(items: newItems)`
- [ ] 将 `selectedItems` 传入而非只传 count

### T3: PhotoThumbnailView 显示真实照片

**改动文件：** `picwise/AppShell/PhotoThumbnailView.swift`

- [ ] 入参改为 `image: UIImage?` + `assetID: UUID`
- [ ] 有图片时用 `Image(uiImage:)` 展示，无图片时保留灰色占位
- [ ] 支持不同尺寸（列表 72pt vs 详情大图）

### T4: GroupListView 添加照片预览

**改动文件：** `picwise/AppShell/GroupListView.swift`

- [ ] 接收 `thumbnails: [UUID: UIImage]` 参数
- [ ] 每行显示该组第一张（推荐）照片的缩略图
- [ ] 显示组类型图标（相似组 vs 单张）

### T5: GroupDetailView 显示真实照片和推荐理由

**改动文件：** `picwise/AppShell/GroupDetailView.swift`

- [ ] 接收 `thumbnails: [UUID: UIImage]` 参数
- [ ] 推荐位用大图展示（宽度撑满）
- [ ] 接入 `ExplanationEngine`，显示中文推荐理由
- [ ] 评分改为进度条或百分制，不再显示原始浮点数
- [ ] 给不同决策（keep/backup/ignore）添加颜色标识

### T6: KeepListView 移除 UUID，添加统计

**改动文件：** `picwise/AppShell/KeepListView.swift`

- [ ] 接收 `thumbnails: [UUID: UIImage]` 参数
- [ ] 用照片缩略图替代 UUID 字符串显示
- [ ] 顶部添加统计摘要（保留 X 张，备选 Y 张，共 Z 张）

### T7: Privacy 按钮实现

**改动文件：** `picwise/AppShell/HomeView.swift`

- [ ] Privacy 按钮弹出 Alert 或 Sheet，说明：
  - 所有分析在设备本地完成
  - 不上传照片，不需要账号
  - 不会修改或删除系统相册照片

### T8: Clear Local Data 接入 CacheStore

**改动文件：** `picwise/AppShell/HomeView.swift`, `picwise/AppShell/AppModel.swift`

- [ ] AppModel 添加 `clearLocalData()` 方法，调用 `CacheStore.clearAll()`
- [ ] HomeView 的 Clear Local Data 按钮接入 `clearLocalData()`
- [ ] 清理后显示确认反馈（如 Alert "已清除"）

### T9: ContentView 传递 thumbnails 到子视图

**改动文件：** `picwise/ContentView.swift`

- [ ] `AppShellView` 中各子视图传入 `model.thumbnails`
- [ ] GroupListView、GroupDetailView、KeepListView 都能访问到缩略图数据

---

## 验证标准

| 检查项 | 通过标准 |
|--------|---------|
| 端到端流程 | 选 10+ 张照片 → 看到分析进度 → 进入分组 → 看到真实照片 → 能覆盖推荐 → Keep List 显示照片 |
| 无占位内容 | 所有页面不出现灰色方块或 UUID 字符串 |
| 无空操作按钮 | Privacy 和 Clear Local Data 都有实际响应 |
| 取消流程 | 分析中取消能回到首页，无崩溃 |
| 性能 | 20 张照片分析 ≤ 20 秒 |
| 测试 | `xcodebuild test` 全部通过 |

---

## 依赖关系

```
T1 (AppModel 接入管线)
├── T2 (HomeView 连接加载)     ← 依赖 T1
├── T3 (PhotoThumbnailView)    ← 可独立
├── T7 (Privacy 按钮)          ← 可独立
└── T8 (Clear Local Data)      ← 可独立

T3 (PhotoThumbnailView)
├── T4 (GroupListView 预览)    ← 依赖 T1 + T3
├── T5 (GroupDetailView 详情)  ← 依赖 T1 + T3
└── T6 (KeepListView 统计)     ← 依赖 T1 + T3

T9 (ContentView 传递数据)      ← 依赖 T1 + T3，串通所有视图
```

**推荐执行顺序：** T1 → T3 → T7/T8（并行）→ T2 → T4/T5/T6（并行）→ T9

---

## 设计策略

MVP 阶段不建立完整设计系统，只做最小视觉基础。品牌强化留给 v0.2。

### 主色调

**琥珀橙** — 从 `#F2994A`（橙）到 `#F2C94C`（琥珀）的渐变区间。

选择理由：
- 竞品全在冷色系（SpectraSort 紫蓝、Picker AI 蓝、Photoscope 绿），暖色是品类空白
- 语义匹配"wise"（智慧、温暖、直觉判断）
- iOS 26 Liquid Glass 下表现好（Apple 建议 vibrant + good saturation）
- 暗色模式辨识度高，不和系统蓝（默认按钮色）冲突

应用范围：
- `AccentColor` 设为 `#F2994A`
- 按钮、进度条、推荐标识、toolbar 图标跟随 AccentColor
- 不额外定义色彩体系，依赖系统语义色（`.secondary`, `.quaternary` 等）

### App Icon

**方向：取景框中的光**

概念：一个简化的圆角取景框（相机/照片框），中间是一个发光的点或钻石形状，暗示"从众多照片中精准找到最好的那张"。背景用橙→琥珀渐变。

可执行流程：
1. 先生成或整理一个 1024x1024 的视觉方向稿，用于确认构图、留白和小尺寸识别度。
2. 将方向稿拆成 3 个源层：
   - `background`: 橙→琥珀渐变底色
   - `midground`: 圆角取景框
   - `foreground`: 发光点或钻石
3. 源层优先保留为 PNG；如果取景框或钻石需要继续调形，再保留 SVG 作为编辑源，最终导入 Icon Composer 前导出 PNG。
4. 在 Xcode 26 Icon Composer 中导入 3 层并保存为 `design/app-icon/AppIcon.icon`。
5. 用 Icon Composer 自带的 `ictool` 导出预览图，检查 Default / Dark / ClearLight / TintedLight 外观和 64px、128px、256px 小尺寸识别度。不要用 `xcrun ictool` 导出预览；当前 Xcode 26.4 下它不接受 Icon Composer 的 `--export-image` 参数。
6. 将 `AppIcon.icon` 同步到 `picwise/AppIcon.icon`，让 Xcode target 直接编译该 Icon Composer 文件，并确保 App Icon source 仍为 `AppIcon`。
7. 保留 `IPHONEOS_DEPLOYMENT_TARGET = 17.0`。不要为了 Liquid Glass 图标把 deployment target 升到 iOS 26；Xcode 26 会在构建时为旧系统生成兼容图标。

交付物：
- `design/app-icon/AppIcon.icon`
- `design/app-icon/layers/background.png`
- `design/app-icon/layers/midground.png`
- `design/app-icon/layers/foreground.png`
- `design/app-icon/previews/` 下的 `ictool` 导出预览图
- `picwise/AppIcon.icon` 作为 Xcode target 使用的 App Icon source

图标约束：
- 移除手动阴影和模糊，让系统加 Liquid Glass 效果。
- 色彩饱和但不荧光，避免纯白和深黑。
- 当前 `picwise/Assets.xcassets/AppIcon.appiconset/AppIcon.png` 可作为临时 1024x1024 fallback；正式接入 `.icon` 后，以 `AppIcon.icon` 为主源。

### 不做的事

- 不建立 Design Token / Theme Manager
- 不自定义字体（用系统 SF）
- 不做 Onboarding 教程流
- 不做启动画面动画
- 不做微交互动画库
