# SpectraSort UI/UX 研究 & Picwise UI 审核

> 日期：2026-04-28
> 目标：学习 SpectraSort 的 UI/UX 设计模式，对比评估 Picwise 当前 UI 是否能通过 App Store 审核

---

## Part 1: SpectraSort UI/UX 设计分析

### 概览

SpectraSort 是一款 iOS AI 照片筛选 App，由独立开发者 XIAOXI LU 开发。核心卖点是 **本地 AI 分析 + 个性化品味学习**。App Store 定价模型：免费试用 7 天 → Premium $4.99/月 | $29/年 | $49 买断。

- App 大小：899.2 MB（包含 on-device ML 模型）
- 最低要求：iOS 18.5
- 上架时间：~2026 年 3 月

### 核心流程（3 步）

```
1. Select Photos → 2. AI Analysis → 3. Pick & Action
```

| 步骤 | 交互方式 | 关键设计 |
|------|---------|---------|
| 选择照片 | 系统 Photo Picker + 筛选器（日期/位置/相册） | 支持多重筛选叠加 |
| AI 分析 | 自动处理，12张/秒，500张<1分钟 | 两种模式切换：AI Sort / My Sort |
| 审阅&操作 | 网格视图 + 滑动卡片 + Autopick | 保存到相册/分享/删除 |

### 两种排序模式

#### AI Sort（立即可用）
- 基于客观质量评分：清晰度、曝光、构图、色彩和谐度、噪点
- **Technical ↔ Artistic 滑块**：用户可调节技术性 vs 艺术性的权重
- 人脸检测 + 人像加分

#### My Sort（30 次选择后解锁）
- 从用户的 pick/skip 行为中学习
- 构建 **Sort Style Profile**：一个可视化的"摄影品味指纹"
- 六维雷达图：清晰度、曝光、构图、对比度、色彩、平衡
- 可分享给朋友

### UI 设计亮点

#### 1. 审阅交互
- **网格视图（Grid View）**：照片按质量评分排列的网格浏览
- **滑动卡片（Swipe Interface）**：逐张滑动选择，类 Tinder 交互
- **Autopick**：AI 自动推荐选择，一键完成

#### 2. 视觉反馈
- 每张照片显示质量评分
- 六维质量指标可视化
- Sort Style Profile 雷达图
- 顶部摄影主题偏好展示

#### 3. 隐私与信任设计
- 醒目的"100% On-Device AI"标识
- "Photos Never Leave Device"提示
- "No Account Required"零门槛
- 无需注册即可使用

#### 4. 商业模式 UI
- 7 天免费试用（全功能开放）
- 试用期后基础排序永久免费
- Premium 解锁：保存到相册、分享、删除丢弃的照片
- 价格方案清晰对比展示

### 关键设计模式总结

| 设计模式 | 描述 |
|---------|------|
| 渐进式引导 | 3 步简洁流程，不需要教程 |
| 双模式切换 | AI Sort（客观）+ My Sort（主观），满足不同需求 |
| 多审阅方式 | Grid + Swipe + Autopick，适应不同使用习惯 |
| 可调参数 | Technical-Artistic 滑块，增加控制感 |
| 个性化反馈 | Sort Style Profile，增加粘性和分享动力 |
| 隐私优先 | 全程强调 on-device，降低信任门槛 |
| 免费增值 | 核心功能免费，操作类功能（保存/分享/删除）收费 |

---

## Part 2: Picwise 当前 UI 实现审核

### 现有屏幕

| 屏幕 | 文件 | 状态 |
|------|------|------|
| Home | `HomeView.swift` | 基础骨架 |
| Analysis Progress | `AnalysisProgressView.swift` | 基础骨架 |
| Group List | `GroupListView.swift` | 基础骨架 |
| Group Detail | `GroupDetailView.swift` | 基础骨架 |
| Keep List | `KeepListView.swift` | 基础骨架 |
| Photo Thumbnail | `PhotoThumbnailView.swift` | 占位符 |

### 逐屏审核

#### HomeView（首页）

```swift
// 当前实现：纯文本 + 一个按钮
Text("Picwise").font(.largeTitle.weight(.bold))
Text("Select photos...")
PhotosPicker("Start Picking")
Button("Privacy") {}  // 空操作
Button("Clear Local Data")
```

**问题：**
- ❌ 没有 App Logo 或品牌元素
- ❌ 没有引导图或功能说明
- ❌ Privacy 按钮是空操作
- ❌ 没有任何视觉吸引力（无图片、无图标、无动画）
- ❌ 布局过于线性，像开发者调试页面

#### AnalysisProgressView（分析进度）

```swift
// 当前实现：标题 + 进度条 + 取消按钮
Text("Analyzing")
ProgressView(value:total:)
Text(progressText)
Button("Cancel")
```

**问题：**
- ❌ 使用系统默认 ProgressView，无品牌感
- ❌ 没有预览正在分析的照片
- ❌ 没有动画或趣味性（用户等待时无事可看）
- ❌ 没有预计剩余时间

#### GroupListView（分组列表）

```swift
// 当前实现：标准 List + NavigationLink
List(groups) { group in
    NavigationLink { ... }
}
```

**问题：**
- ❌ 纯文本列表，没有照片缩略图预览
- ❌ 没有分组封面图
- ❌ 组标题只有"Similar Photos"或"Single Photo"，信息量不足
- ❌ 没有质量评分或推荐标识

#### GroupDetailView（分组详情）

```swift
// 当前实现：ScrollView + 竖排照片列表
ForEach(group.assets) { asset in
    HStack { PhotoThumbnailView ... Button("Set as Best") }
}
```

**问题：**
- ❌ 使用占位符方块代替真实照片
- ❌ 没有照片对比功能
- ❌ 没有全屏预览
- ❌ 交互方式单一（只有"Set as Best"按钮）
- ❌ 评分显示为原始浮点数（如 0.85），用户无法理解

#### KeepListView（保留列表）

```swift
// 当前实现：分段 List，显示 UUID
Text(assetID.uuidString)  // 直接显示 UUID！
```

**问题：**
- ❌ **直接显示 UUID 字符串**，这是最明显的"开发者工具"感
- ❌ 没有导出/分享功能
- ❌ 没有操作按钮（保存到相册等）
- ❌ 没有统计摘要（保留 X 张，丢弃 Y 张）

#### PhotoThumbnailView（缩略图）

```swift
// 当前实现：灰色方块 + UUID 前4位
RoundedRectangle(cornerRadius: 8).fill(.quaternary)
Text(assetID.uuidString.prefix(4))
```

**问题：**
- ❌ **完全是占位符**，没有显示真实照片
- ❌ 72×72 固定尺寸，太小

### 整体 UI 评分

| 维度 | 评分 (1-10) | 说明 |
|------|:-----------:|------|
| 视觉设计 | 1 | 无品牌、无色彩、无图形，纯系统默认样式 |
| 信息架构 | 4 | 流程完整但信息呈现粗糙（显示 UUID） |
| 交互设计 | 2 | 只有基础点击，无滑动/手势/动画 |
| 功能完整性 | 3 | 核心流程框架在，但照片未真正显示 |
| 品牌感 | 0 | 零品牌设计 |
| 可用性 | 2 | 用户无法从界面理解如何使用 |

---

## Part 3: App Store 审核评估

### Apple 审核关键条款

根据 [App Store Review Guidelines](https://developer.apple.com/app-store/review/guidelines/) 2026 版：

| 条款 | 要求 | Picwise 当前状态 |
|------|------|-----------------|
| **2.1 App Completeness** | 功能完整，无占位内容 | ❌ 缩略图全是占位方块 |
| **2.1 App Completeness** | 无崩溃、无失效链接 | ⚠️ Privacy 按钮无操作 |
| **4.0 Design** | 遵循 Apple HIG | ❌ 基本未遵循 |
| **4.2 Minimum Functionality** | 提供有意义的价值 | ⚠️ 核心逻辑在但 UI 未承载 |
| **Guideline 2.1** | 40%+ 拒审原因 | ❌ 高风险 |

### 结论：当前 UI **不能**通过 App Store 审核

**核心原因：**

1. **App Completeness 违规（Guideline 2.1）**
   - PhotoThumbnailView 是灰色占位方块，不是真实照片
   - KeepListView 显示 UUID 字符串而非照片
   - Privacy 按钮是空操作

2. **Minimum Functionality 风险（Guideline 4.2）**
   - 审核员会看到一个选择照片后只显示灰色方块和 UUID 的 App
   - 无法体现"AI 照片分析"的核心价值

3. **Design 质量不达标（Guideline 4.0）**
   - 界面看起来像开发者原型/调试工具
   - 没有任何品牌设计或视觉层次
   - 对比 SpectraSort 这类同品类 App 差距极大

---

## Part 4: 建议改进方向

### P0 — 审核必过（最低要求）

| # | 改进项 | 说明 |
|---|--------|------|
| 1 | **PhotoThumbnailView 显示真实照片** | 替换占位方块，从 PhotosPickerItem 加载实际缩略图 |
| 2 | **KeepListView 移除 UUID 显示** | 用照片缩略图替代，添加统计摘要 |
| 3 | **Privacy 按钮实现** | 至少跳转到隐私说明页面或 Alert |
| 4 | **HomeView 添加基本引导** | 简洁的功能说明，让审核员理解 App 价值 |
| 5 | **AnalysisProgressView 体现照片处理** | 至少显示正在处理的照片预览 |

### P1 — 竞争力提升（上架后体验）

| # | 改进项 | 参考 SpectraSort |
|---|--------|------------------|
| 1 | 品牌设计（Logo、配色、字体） | SpectraSort 有完整品牌标识 |
| 2 | GroupListView 照片封面预览 | SpectraSort Grid View |
| 3 | GroupDetailView 照片对比+全屏预览 | SpectraSort Swipe Interface |
| 4 | 质量评分可视化（进度条/星级） | SpectraSort 六维评分 |
| 5 | 分析进度动画 | SpectraSort 分析速度展示 |
| 6 | 隐私信任徽标 | SpectraSort "100% On-Device" 标识 |

### P2 — 差异化竞争（长期）

| # | 特性 | Picwise 可切入角度 |
|---|------|-------------------|
| 1 | 相似照片对比 | SpectraSort 无直观对比功能，Picwise 分组对比是核心优势 |
| 2 | 推荐理由解释 | SpectraSort 只给评分，Picwise 可解释为什么推荐 |
| 3 | 用户覆盖记录 | Picwise 已有 override 机制，可作为偏好学习基础 |

---

## 附录：SpectraSort 关键参数

- 分析速度：12 张/秒
- 品味学习门槛：30 次选择
- 质量维度：6 维（清晰度、曝光、构图、对比度、色彩、平衡）
- 定价：Free → $4.99/月 | $29/年 | $49 买断
- 技术栈：Apple Neural Engine on-device
- 免费功能：AI Sort, My Sort, Swipe & Grid, Autopick, Sort Style Profile
- 付费功能：保存到相册、分享、删除
