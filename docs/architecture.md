# PawHerd 工程架构约定（Architecture Guide）

> status: active

本文档面向开发者与 Coding Agent，说明模块边界、核心数据流、渲染统一契约，以及常见扩展动作的标准修改路径。

---

## 1. 七大源码域与依赖方向

`Sources/PawHerd/` 按职责分为 7 个扁平子目录（由 `Package.swift` 统一编译）：

```text
App ──▶ CLI ──▶ Domain / Physics ──▶ Sprites ──▶ Rendering ──▶ UI
```

| 目录 | 职责边界 | 代表文件 |
| :--- | :--- | :--- |
| `App/` | 进程入口、菜单栏状态栏项、VSync 低功耗时钟、热更新 | `main.swift`, `DisplayClock.swift`, `Updater.swift` |
| `CLI/` | 无界面调试与离屏渲染命令（`--dump`, `--bench`, `--preview*`） | `PreviewCommands.swift`, `Benchmark.swift` |
| `Domain/` | 注册表、只读会话扫描、无权限前台活跃采集、宠物状态与性格/行为权重 | `WorldTheme.swift`, `Agents.swift`, `AppUsageTracker.swift`, `ScannerEngine.swift`, `Pet.swift`, `PetPersonality.swift`, `PetBehavior.swift` |
| `Physics/` | 跨屏移动、窗口边缘吸附、抓墙/吊顶/叠罗汉、键鼠交互 | `PetWorld.swift`, `PetWorld+Movement.swift`, `PetWorld+Windows.swift`, `PetWorld+Input.swift`, `WindowEdges.swift`, `NestRoute.swift` |
| `Sprites/` | 16-bit 字符网格（支持 `Sprite.pixelDensity` 高密度源图）、衣物/四肢运动帧生成、4 层基因合成、小木屋像素画 | `Sprites.swift`, `SpriteArtwork.swift`, `SpriteMotionArtwork.swift`, `PixelGeneSynthesizer.swift`, `NestArtwork.swift`, `RoomScene.swift` |
| `Rendering/` | 共享渲染快照（`PetRenderSnapshot`）与三套桌面覆盖层实现、桌面光标层、桌面天气氛围、Metal 2.5D 着色 | `PetRenderSnapshot.swift`, `DesktopCursorOverlay.swift`, `DesktopAtmosphere.swift`, `SpriteLayerOverlayView.swift`, `PetView.swift`, `MetalOverlayView.swift`, `MetalEngine.swift`, `MetalShaders.swift`, `MetalTypes.swift`, `MetalRoomRenderer.swift`, `RoomLighting.swift` |
| `UI/` | 2.5D 宠物空间窗口、图鉴页、设置页、环形菜单、像素控件主题 | `MainWindow.swift`, `PetSpace.swift`, `PetSpacePanels.swift`, `PetRoomCanvasView*.swift`, `PetDexViewController.swift`, `PetRadialMenu.swift`, `SettingsWindow.swift`, `PixelTheme.swift` |

---

## 2. 关键架构不变量

### 2.1 三套桌面覆盖层共享 `PetRenderSnapshot`
桌面渲染存在三个视图后端：
- `SpriteLayerOverlayView`（默认低开销 `CALayer` 贴图合批层）
- `PetView`（CoreGraphics / 离屏 `--preview` 使用的回退绘制层）
- `MetalOverlayView`（Metal 纹理图集批处理层）

三者关于“当前画哪一帧、缩放多少、是否闭眼、皇冠与悬浮徽章坐标、Cursor 闪烁态”的判定**必须全部收口到 [`PetRenderSnapshot`](../Sources/PawHerd/Rendering/PetRenderSnapshot.swift)**。共享展示字段变更时同步检查三端。动作帧内容在精灵层生成，沿用现有快照字段时由三端直接复用。

桌面鼠标光标由独立的 [`DesktopCursorOverlay`](../Sources/PawHerd/Rendering/DesktopCursorOverlay.swift) 绘制。PawHerd 处于前台且发生桌面交互时，它成对隐藏与恢复系统光标，并在鼠标穿透面板上绘制对应的 AppKit 光标图像。PawHerd 失去前台时清除覆盖层并恢复系统光标，避免与其他应用绘制的系统光标重叠。

### 2.2 16-bit 模块化像素与零穿模运动约定
- 普通素体提供光滑去臂版 **`withoutArms`** 与 **`armRow`**，分层素体通过 `LayeredPetArtwork` 提供躯干、部件与转轴。`SpriteMotionArtwork` 按体型预生成 `walk` / `climb` / `hang` / `held`。
- `Sprite.pixelDensity` 将源网格像素密度与宠物逻辑显示尺寸分开；桌面、图鉴、设置预览和 2.5D 小屋必须使用相同密度换算。
- 穿连体衣或上下分色的宠物通过 `SpriteBody(limbFill:limbShadow:)` 绑定四肢用色，避免白衣伸出紫手等错色。
- `SpriteMotionArtwork` 在覆盖躯干后会用严格内部 3×3 `blendJoint` 抹平肩髋交界黑线 `"K"`。
- 素体修改运行相关自动校验，并按[动作预览范围](specs/modular-pets.md)目检：
  1. `assertCleanFace`（`E` / `m` 与 `D` / `K` / `S` 在三体型下不粘连）；
  2. 普通素体检查 `withoutArms` 行宽平滑，分层素体检查部件接缝与遮挡。

### 2.3 只读采集与隐私边界
- `ScannerEngine` 严格只读访问 `~/.claude` 等目录，严禁写入、修改或触发 SQLite `-wal`/`-shm` 副作用。
- `AppUsageTracker` 仅基于 `NSWorkspace` 与 `CGEventSource.secondsSinceLastEventType` 累加有效前台秒数，严禁读取 `knowledgeC.db` 或保存窗口标题、路径、正文。

---

### 2.4 内容接入

[PetContentProvider](../Sources/PawHerd/Domain/PetContent.swift) 在编译时选择基础或官方实现。当前只提供 `additionalPets` 和 `encounterRules`。`CustomAppSprites.all` 合并基础与追加条目，检查 ID 和忽略大小写的 bundle ID 唯一性。新能力先用基础数据实现通用接口，官方内容按[联合构建流程](release-process.md)验收。

## 3. 依赖选型

引入第三方库时，用同一任务对比现有实现或可行的原生方案。收益可以是更好的视觉效果、更低的资源消耗、更可靠的行为，或减少长期维护的自研代码。选择与目标匹配的证据，例如同体型逐帧预览、性能数据或可删除的重复逻辑。在交付说明中简述收益和代价。

结合用途评估许可证、维护活跃度、升级难度和运行开销，遵守应用的隐私与联网约定。仅用于制作素材或调试的工具留在开发流程中。应用依赖须能复现版本，核对基础与官方构建的依赖解析、资源和打包结果。

## 4. 常见扩展变更地图

| 你想做的事 | 相关入口 | 完成前必跑 |
| :--- | :--- | :--- |
| **新增桌面展示视觉字段 / 状态表现** | `Rendering/PetRenderSnapshot.swift` → 同步检查 `SpriteLayerOverlayView` / `PetView` / `MetalOverlayView` | `swift test` + `--preview` |
| **通用动作与播放节奏** | `Sprites/MotionClip.swift` 定义循环序列，`PetRig.swift` 求解攀爬关节，`SpriteMotionArtwork.swift` 缓存姿态。`Physics/PetWorld.swift` 驱动每只宠物的 `MotionPlayer` | `swift test` + `--preview-motion` |
| **新增通用头饰 / 五官 / 衣物基因** | `Sprites/PixelGeneSynthesizer.swift`（若改素体同步更新 `Sprites/SpriteArtwork.swift`） | `swift test` + `--preview-genes` + `--preview-motion` |
| **调整基础 Coding Agent 宠物** | `Sprites/SpriteArtwork.swift` + `Sprites/Sprites.swift` + `Domain/Agents.swift` (`Catalog.all` & `AgentScanner`)；涉及专属美术/分支需先征得用户同意 | `swift test` + `--preview-motion` |
| **调整宠物自主行为权重 / 交互概率** | `Domain/PetPersonality.swift` / `Domain/PetBehavior.swift` / `Physics/PetWorld+Input.swift` → 同步更新 `docs/specs/pet-interactions.md` | `swift test` |
| **增加新的 CLI 调试预览命令** | `CLI/PreviewCommands.swift`（无需改动 `App/main.swift` 入口） | `--preview*` 实测出图并看图检查 |
