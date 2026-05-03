# Picwise v0.1 真机手动测试计划

本文档定义与 `docs/MVP.md` 对齐的真机手动测试用例。

## 当前准入状态

截至 2026-04-30：

| 检查项 | 结果 | 备注 |
| --- | --- | --- |
| 模拟器全量测试 | 通过 | `xcodebuild test -project picwise.xcodeproj -scheme picwise -destination 'platform=iOS Simulator,name=iPhone 17 Pro,OS=26.4'` |
| 通用 iOS 真机构建 | 阻塞 | 缺少 `com.ziyu.picwise` 对应的 iOS App Development provisioning profile。可以在 Xcode 中修复签名后运行；如果 Apple account 已配置，也可以使用 `xcodebuild ... -allowProvisioningUpdates`。 |
| 真机可用性 | 阻塞 | `xcrun xctrace list devices` 显示 `Ziyu's iPhone 14 PM (26.3)` 当前处于 offline。 |

解读：

- 修复签名和设备连接后，应用可以进入真机探索测试。
- 在下列功能、性能、内存和推荐质量 case 通过真实照片验证前，不应标记 v0.1 已验收。

## 签名与设备连接修复

当前通用 iOS 真机构建被 `com.ziyu.picwise` 缺少开发 provisioning 阻塞。开始 RD-00 前需要先解决。

### 推荐路径：Xcode 自动签名

1. 用 Xcode 打开 `picwise.xcodeproj`。
2. 选择 `picwise` project，再选择 `picwise` app target。
3. 打开 `Signing & Capabilities`。
4. 选择正确的 Team。
5. 保持 `Automatically manage signing` 开启。
6. 确认 Bundle Identifier 是 `com.ziyu.picwise`。
7. 连接并解锁测试 iPhone。
8. 打开 `Window > Devices and Simulators`，确认 iPhone 在线。
9. 从 Xcode 构建并运行到真机。

预期结果：

```text
Xcode creates or downloads an iOS App Development provisioning profile for com.ziyu.picwise, installs the app, and RD-00 can start.
```

### CLI 路径：让 Xcode 创建或更新签名资产

仅在 Apple account 已登录 Xcode 且允许管理签名时使用。

```bash
xcodebuild build \
  -project picwise.xcodeproj \
  -scheme picwise \
  -destination 'generic/platform=iOS' \
  -allowProvisioningUpdates
```

预期结果：

```text
** BUILD SUCCEEDED **
```

如果仍然失败，检查错误信息是否属于以下原因之一：

- Apple account 未登录 Xcode。
- 当前 Team 无权创建 App ID 或 profile。
- 设备离线或未注册。
- Bundle identifier 已被其他 Team 占用。

### 手动 App Store Connect / developer portal 路径

如果团队不允许自动签名，使用这条路径。

1. 创建或确认 `com.ziyu.picwise` 对应的 App ID / Bundle ID。
2. 创建或确认 iOS Development certificate。
3. 注册测试 iPhone 的 UDID。
4. 为 `com.ziyu.picwise` 创建 iOS App Development provisioning profile。
5. 在 profile 中包含开发证书和测试 iPhone。
6. 下载并安装 `.mobileprovision` 文件。
7. 重新构建到真机。

使用 `asc` 时，大致流程如下：

```bash
asc bundle-ids list --paginate
asc bundle-ids create --identifier "com.ziyu.picwise" --name "Picwise" --platform IOS
asc certificates list --certificate-type IOS_DEVELOPMENT
asc devices list --paginate
asc profiles create \
  --name "Picwise Dev Profile" \
  --profile-type IOS_APP_DEVELOPMENT \
  --bundle "BUNDLE_ID" \
  --certificate "CERT_ID" \
  --device "DEVICE_ID"
asc profiles download --id "PROFILE_ID" --output "./profiles/PicwiseDev.mobileprovision"
```

始终先运行 `asc ... --help`，确认当前安装的 CLI 接受的具体 enum 名称。

## 测试数据

在测试设备上准备以下相册或清晰标注的照片集合：

| 集合 | 最低数据量 | 目的 |
| --- | ---: | --- |
| 人像连拍 | 50 组 | 覆盖相似人像照片，包括模糊和闭眼样本。 |
| 同场景风景 | 30 组 | 覆盖构图角度或曝光略有差异的相似风景。 |
| 美食与探店 | 20 组 | 覆盖重复构图和曝光差异。 |
| 混合相册 | 20 组 | 覆盖不同场景，预期大多保持单图组或小组。 |
| 缺陷样本 | 50 张 | 覆盖明显模糊、过曝、欠曝、闭眼样本。 |
| 格式混合 | 20 张 | 覆盖 HEIC、JPEG、截图、竖图、横图和 iPhone 编辑过的照片。 |

做推荐质量检查时，为每组记录人工标注：

```text
最佳:
备选:
忽略:
理由:
```

## 通用通过标准

| 指标 | v0.1 目标 |
| --- | ---: |
| 20 张照片分析时间 | <= 20 秒 |
| 50 张照片分析时间 | <= 60 秒 |
| 80 张照片分析时间 | <= 120 秒 |
| 80 张照片稳定性 | 无崩溃或内存终止 |
| Top-1 推荐接受率 | 测试者认为合理的比例 >= 60% |
| 建议忽略中明显好图比例 | <= 10% |
| 核心流程崩溃数 | 0 个 known crash |

核心流程：

```text
选择照片
-> 本地分析
-> 查看分组
-> 改选 best / backup / ignore
-> 查看 Keep List
-> 恢复结果或清除本地数据
```

## 执行顺序

按分层顺序执行测试计划。P0 smoke 未通过前，不要开始推荐质量 benchmark。

### P0 Smoke Gate

这些 case 决定当前 build 是否足够稳定，可以进入更深层测试。

| Case | 关联 Case | 步骤 | 通过标准 |
| --- | --- | --- | --- |
| 安装与启动 | RD-00 | 安装到真机并启动。 | Home 无崩溃出现。 |
| 取消照片选择器 | RD-02 | 打开 Photos picker，然后取消。 | App 回到 Home，没有残留 warning、progress 或 result。 |
| 少于最低数量 | RD-03 | 选择 9 张照片。 | Home 显示最低数量 warning；不开始分析。 |
| 最小合法运行 | RD-04 | 选择正好 10 张普通照片。 | 分析完成并进入 Groups。 |
| 取消分析 | RD-10 | 开始 50 张照片分析，点击取消并确认。 | App 回到 Home，且可以正常开始新一轮。 |
| 推荐上限运行 | RD-06 | 选择正好 80 张照片。 | 无崩溃或内存终止；记录耗时。 |
| 超过推荐数量 warning | RD-07、RD-08 | 选择 81 到 100 张照片；分别测试 Choose Fewer 和 Continue。 | 分析前必须要求用户确认；确认后的运行进入 Groups，或记录明确失败。 |
| Keep List 基础 | RD-21、RD-22、RD-23 | 打开 Keep List，预览一张照片，再返回对应 group。 | 数量合理，预览按 fit 缩放，group navigation 可用。 |
| 恢复与清除 | RD-25、RD-26 | 完成一次运行，强退，恢复；然后清除本地数据。 | 结果可恢复；清除后 Resume 消失，且不影响 Photos library。 |

P0 通过条件：

```text
所有 P0 case 在一台真机上通过，崩溃数为 0。
```

### P1 Quality Gate

这些 case 决定推荐逻辑是否足够满足 MVP 验收。

| Case | 关联 Case | 数据集 | 通过标准 |
| --- | --- | --- | --- |
| 闭眼排序 | RD-12 | 同一人物连拍，包含睁眼和闭眼照片。 | 存在可比睁眼照片时，闭眼照片不应成为 keep。 |
| 模糊排序 | RD-13 | 同场景中包含清晰照片和明显模糊照片。 | 清晰照片排在模糊照片前；模糊照片为 backup 或 ignore。 |
| 曝光排序 | RD-14 | 同场景中包含正常曝光和明显曝光问题照片。 | 正常曝光照片排在曝光缺陷照片前。 |
| 多人脸主主体 | RD-11、RD-12 | 多人脸照片，其中小脸与主脸质量不同。 | 主脸质量影响排序；角落小脸不应主导排序。 |
| 不相似混合相册 | RD-15 | 20 张明显不同场景。 | 大多数照片保持单图组或小组；不应强行生成大型无关分组。 |
| 格式与方向混合 | RD-16 | HEIC、JPEG、截图、竖图、横图、编辑过的照片。 | 方向正确；失败图片被计数，且不会中断 session。 |
| Override 正确性 | RD-18、RD-19、RD-20 | 至少三张照片组成的相似组。 | Set Best、Mark Backup 和 Ignore 会一致更新 Groups 与 Keep List。 |
| 重复性 | RD-27 | 同一组 20 张照片连续运行两次。 | 分组和 top recommendation 基本稳定。 |

P1 通过条件：

```text
Top-1 推荐接受率 >= 60%，明显好图被 ignore 的比例 <= 10%，并且没有未分流的严重 P1 失败。
```

### P2 Performance and Resilience Gate

这些 case 决定当前实现是否可以进入更广泛的 beta 测试。

| Case | 关联 Case | 步骤 | 通过标准 |
| --- | --- | --- | --- |
| 20 张计时 | RD-04、RD-05 | 用秒表跑一次 20 张照片分析。 | <= 20 秒。 |
| 50 张计时 | RD-09 | 用秒表跑一次 50 张照片分析。 | <= 60 秒。 |
| 80 张计时 | RD-06 | 用秒表跑一次 80 张照片分析。 | <= 120 秒，且没有内存终止。 |
| 后台 / 前台 | RD-28 | 50 张分析过程中切到后台，再回到前台。 | App 不崩溃，不破坏状态。 |
| 隐私与照片库变更检查 | RD-29 | 完成一次运行，然后检查 Photos library。 | 无上传、编辑、删除、创建相册、账号或付费流程。 |

P2 通过条件：

```text
所有计时目标至少在一台代表性真机上通过；如果失败，必须记录设备、照片数量、耗时和内存观察。
```

## 真机测试用例

| ID | Case | 步骤 | 预期行为 | 证据 |
| --- | --- | --- | --- | --- |
| RD-00 | 安装与启动 smoke | 构建并安装到真机 iPhone。启动 Picwise。 | App 无崩溃进入 Home。`Select Photos`、`Privacy` 和 `Clear Local Data` 可见且可访问。 | 设备型号、iOS 版本、build number、截图。 |
| RD-01 | Home 范围符合 MVP | 检查 Home 和 Privacy sheet。 | 文案表达 on-device 挑片。页面不出现修图、滤镜、社交发布、账号、订阅、云端或删除承诺。 | Home 和 Privacy 截图。 |
| RD-02 | 取消 Photos picker | 点击 `Select Photos`，然后取消系统照片选择器。 | App 回到 Home。没有残留 warning、progress 或 partial result。 | 录屏或记录。 |
| RD-03 | 照片数量过少 | 选择 9 张照片。 | App 停留在 Home，并提示至少选择 10 张照片。不开始分析。 | warning 截图。 |
| RD-04 | 最小合法选择 | 选择正好 10 张普通照片。 | 开始分析，进度可见，最终无崩溃进入 Groups。 | 秒表耗时和截图。 |
| RD-05 | 普通导入 | 选择 20 张混合但有效的照片。 | 照片成功加载并分析。除非设备数据包含不支持或损坏图片，否则 failed-photo count 为 0。 | 耗时、group count、failed count。 |
| RD-06 | 推荐最大数量 | 选择正好 80 张照片。 | 120 秒内完成分析，App 保持响应，没有内存终止。 | 耗时、可用时记录内存观察、录屏。 |
| RD-07 | 超过推荐数量 warning | 选择 81 到 100 张照片，然后选择 fewer。 | App 显示 80 张推荐上限 warning。`Choose Fewer` 清除 warning，并回到 Home 选择状态。 | 截图。 |
| RD-08 | 超过推荐数量继续 | 选择 81 到 100 张照片，然后点击 `Continue`。 | 只有用户确认后才开始分析。App 不崩溃。结果可查看，但性能可能超过 v0.1 目标。 | 耗时和记录。 |
| RD-09 | 分析进度清晰度 | 在 50 张照片运行过程中观察进度。 | 每张照片分析过程中 progress count 增长。进入 Groups 前，阶段文案最终显示查找相似照片或排序。 | 录屏。 |
| RD-10 | 取消分析 | 开始 50 或 80 张照片分析，点击 `Cancel Analysis` 并确认。 | App 无崩溃回到 Home。没有 partial groups 或旧 thumbnail 残留。可以正常开始新一轮。 | 录屏。 |
| RD-11 | 人像连拍分组 | 从同一组人像连拍中选择 10 到 30 张照片。 | 大多数相似照片形成 1 到 2 个组。每个相似组有 1 张 keep、可选 backup、被 ignore 的低质量照片，并至少有 1 条可读理由。 | Group 截图和人工标注。 |
| RD-12 | 闭眼排序 | 包含一组连拍，其中至少一张人脸闭眼，另一张相似照片睁眼。 | 存在可比睁眼照片时，闭眼照片不应被选为 keep。理由不应与可见质量矛盾。 | 前后截图和标注。 |
| RD-13 | 模糊排序 | 包含一组明显模糊照片和清晰照片。 | 清晰照片应排在模糊照片前。模糊照片应为 backup 或 ignore，不应为 keep。 | Group 截图。 |
| RD-14 | 曝光排序 | 包含一组明显过曝或欠曝照片。 | 可比的正常曝光照片应排在曝光缺陷照片前。 | Group 截图。 |
| RD-15 | 不相似混合相册 | 选择 20 张明显不同场景照片。 | 大多数照片成为单图组或小组。App 不应把无关场景强行放入大型相似组。 | Group count 和截图。 |
| RD-16 | 格式与方向混合 | 选择 HEIC、JPEG、截图、竖图、横图和编辑过的照片。 | 支持的图片可加载。thumbnail、detail view 和 keep-list preview 中方向正确。失败图片被计数，但不终止 session。 | Grid 截图和 failed count。 |
| RD-17 | Group detail review | 打开一个相似组，检查推荐照片、全部缩略图、decision、score display 和 reasons。 | 推荐照片可见。组内所有照片可访问。decision 作为 keep、backup、ignore 或 single 可理解。 | Group detail 截图。 |
| RD-18 | Set as best override | 在相似组中用 `Set as Best` 选择另一张照片。 | 选中的照片成为该组 keep。原 keep 不再保持 keep。 | 前后截图。 |
| RD-19 | Mark backup override | 将一张非 keep 照片标记为 backup。 | 该照片成为该组唯一 backup，除非它同时是 keep 或已被 ignore。Keep List backup count 更新。 | 前后截图。 |
| RD-20 | Mark ignore override | 将一张 keep 或 backup 照片标记为 ignore。 | 该照片变为 ignore。如果原 keep 被 ignore，且还有其他非 ignore 照片，则另一张照片成为 keep。Keep List 更新。 | 前后截图。 |
| RD-21 | Keep List 汇总 | 分析后点击 `Keep List`。 | Keep count 等于每组一张 keep，包含单图组。Backup count 反映 backup decisions。 | Keep List 截图。 |
| RD-22 | Keep List 预览 | 在 Keep List 中点击一张照片。 | 打开大图预览，使用 fit scaling；不会因裁切导致无法 review。 | 截图。 |
| RD-23 | 从 Keep List 返回 group | 从 Keep List item 点击 `Group`。 | App 打开对应 group detail，并且后续 override 仍会更新 Keep List。 | 录屏。 |
| RD-24 | 返回 Groups 并新建挑片 | 从 Keep List 点击 `Groups`，再点击 `New Pick`。 | App 先回到 Groups，再回到 Home。旧结果从当前 active session 清除。 | 录屏。 |
| RD-25 | 恢复上次结果 | 完成一次运行，强退 Picwise，重新启动，点击 `Resume Last Result`。 | 上次完成的结果出现，并带有缓存的 thumbnail / review image 和当前 keep decisions。 | 录屏。 |
| RD-26 | 清除本地数据 | 完成一次运行，回到 Home，点击 `Clear Local Data` 并确认。重新启动。 | Resume 入口消失。缓存结果和偏好历史被清除。系统 Photos library 不被修改。 | 前后截图。 |
| RD-27 | 重复性 | 同一组 20 张照片运行两次。 | 分组和 top recommendation 基本稳定。允许轻微时序差异；不允许随机乱序。 | 对比 group 截图。 |
| RD-28 | 后台与前台 | 开始 50 张照片分析，短暂切到后台，然后返回前台。 | v0.1 不要求保证后台完成，但 App 不能崩溃或破坏状态。用户应能继续、取消或重新开始。 | 记录和录屏。 |
| RD-29 | 隐私和照片库变更检查 | 完成一次完整运行后检查 Photos。 | Picwise 不上传、不编辑、不删除、不创建相册、不修改系统照片。没有账号或付费流程。 | 测试者确认。 |

## 测试运行记录模板

每次运行填写一行。

| 日期 | 设备 | iOS | Build | 数据集 | 照片数量 | 耗时 | 失败数量 | 崩溃？ | 结果 |
| --- | --- | --- | --- | --- | ---: | ---: | ---: | --- | --- |
|  |  |  |  |  |  |  |  |  |  |

质量问题使用以下记录格式：

```text
Case ID:
Observed:
Expected:
Photo set:
Reproduction steps:
Screenshot or recording:
Severity:
```
