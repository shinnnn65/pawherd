# AGENTS.md

在 `pawherd` 仓库中工作的 Coding Agent 工程与开源维护规范。

## 核心不变量（硬性约束）

1. **零第三方依赖（纯原生 Swift / AppKit）**
   - `Package.swift` 不引入外部第三方依赖，仅使用 macOS 系统框架（`AppKit`、`CoreGraphics`、`Foundation`、`ServiceManagement`）。
   - 保持轻量可执行产物与脚本一键打包（`./scripts/build.sh` -> `dist/PawHerd.app`，`./scripts/package-release.sh` -> `.dmg` + `.zip`）。

2. **严格只读与本地隐私边界**
   - 扫描本地 Agent 目录（如 `~/.claude`、`~/.codex`、`~/.cursor`、`~/.codebuddy`、`~/.workbuddy`、`~/.gemini/antigravity` 等）时，**必须只读**，严禁写入、修改或删除第三方应用文件，也严禁在第三方 SQLite 目录产生 `-wal`/`-shm` 副作用。
   - **只提取统计元数据**（会话文件数、最后修改时间、数值型 token 计数字段），严禁持久化、打印或上传用户的对话正文、代码内容、本地路径或密钥。
   - 严禁发起任何遥测上报；除用户主动触发「检查更新」或显式开启「启动时自动检查更新」查询 GitHub Releases API 外，默认不发起外网请求。

3. **许可证与 Clean-Room 独立实现边界**
   - 本仓库采用 **MIT License** 开源。
   - 灵感来源项目（如 `RMvdesi/obsidian-prism`，GPL-3.0）的任何源码、着色器或像素精灵素材**严禁直接复制或衍生移植**到本仓库；所有物理逻辑、状态机与字符网格像素画必须保持独立原创实现（Clean-Room Implementation）。
   - 新增参考项目或借鉴交互创意时，必须在 `README.md` 与 `README.en.md` 的「灵感来源与参考项目 / Inspiration & Credits」章节如实登记。

4. **开源脱敏边界**
   - 严禁在代码、测试、文档、提交说明或截图中提交公司内部工具名、内网域名、真实个人用户名（如本机主目录绝对路径）或专有仓库名。
   - 预览图统一通过离屏渲染命令（`--preview`）生成，避免截取真实桌面内容。

5. **宠物互动通用优先与个性化改动确认边界**
   - 新增宠物互动与状态表现时，优先采用全员复用的通用机制（统一物理形变、通用粒子/道具与数据配置）。
   - 如果方案涉及到需要为宠物做**个性化设计**（如逐个定制像素帧/专属外观）或**按宠物单独编写代码逻辑**时，**必须先向用户明确说明涉及的范围与改动方式，并在征得用户同意后才能开始实施**。

6. **协作与验收分工（Agent 工程自决，用户专注可视化验收）**
   - **纯工程工作由 Coding Agent 端到端闭环负责**：架构拆分、模块解耦、单测补充、CI 配置、文档真相源同步、非视觉 Bug 修复与打包验证，Agent 直接决策推进并用 `swift test` / `./scripts/build.sh` / 脱敏检查自行验收，无需频繁打断用户确认实现细节。
   - **用户只负责可视化改动与未定产品规则拍板**：新宠物外观/服饰/头饰美术、UI 排版、桌面与 2.5D 小屋视觉调整，Agent 必须先通过 `--preview*` 离屏渲染自检后再提交给用户做可视化验收；涉及未定方案（如成长/偶遇规则）仍先等用户拍板。

## 官方内容边界

公开仓库维护 v1.2.0 基础内容、隐私与系统集成、通用渲染和交互（含菜单栏左右键）、内容接口与基础测试。新增官方角色、限定美术、未披露的规则和事件设计在同级私有内容仓库维护。公开测试用基础数据，避免在文档、预览、提交说明或构建产物中意外提交私有内容。官方构建见 docs/release-process.md。

## 文档真相源矩阵（先分状态，再动手）

总索引见 [`docs/README.md`](docs/README.md)。修改需求相关代码前必须按状态区分文档职责：

| 分类 | 文档 | 约束说明 |
| :--- | :--- | :--- |
| **架构约定** | [`docs/architecture.md`](docs/architecture.md) | 7 域目录边界、三端桌面渲染契约（`PetRenderSnapshot`）与变更地图 |
| **已实现 Spec** | [`docs/specs/pet-interactions.md`](docs/specs/pet-interactions.md) · [`docs/specs/desktop-weather.md`](docs/specs/desktop-weather.md) · [`docs/specs/modular-pets.md`](docs/specs/modular-pets.md) · [`docs/specs/art-style.md`](docs/specs/art-style.md) | 唯一已落地行为、桌面天气氛围、16-bit 模块化像素/衣物系统与宠物美术设计规范真相源 |
| **成长与偶遇规则** | [`docs/decisions/growth-and-encounter.md`](docs/decisions/growth-and-encounter.md) | `decided`：活跃日+溢出成长、1 只初始宠+慢节奏统一偶遇、手动出行上限 |
| **计划与任务** | [`docs/plans/roadmap.md`](docs/plans/roadmap.md) · [`docs/plans/tasks.md`](docs/plans/tasks.md) | 按「当前可执行 / 阻塞于决策」拆分的任务板 |
| **发版与归档** | [`docs/release-process.md`](docs/release-process.md) · [`docs/archive/ai-pet-director-spec.md`](docs/archive/ai-pet-director-spec.md) | 发版清单与远期归档（AI 导演层暂不实现） |

## 目录结构（7 个领域子目录 + 资源）

- `Package.swift` — Swift Package 定义（macOS 13+，自动递归编译 `Sources/PawHerd/`）
- `Sources/PawHerd/App/` — `main.swift`、`DisplayClock.swift`（4/12/30Hz 变频）、`Updater.swift`（`SMAppService` 与原子热更新）
- `Sources/PawHerd/CLI/` — `PreviewCommands.swift`（`--dump` / `--preview*`）、`Benchmark.swift`（`--bench`）
- `Sources/PawHerd/Domain/` — `Agents.swift`、`AppUsageTracker.swift`、`PetRosterStore.swift`、`ScannerEngine.swift`、`Pet.swift`、`PetPersonality.swift`、`PetBehavior.swift`
- `Sources/PawHerd/Physics/` — `PetWorld*.swift`、`WindowEdges.swift`、`NestRoute.swift`
- `Sources/PawHerd/Sprites/` — `Sprites.swift`、`SpriteArtwork.swift`、`SpriteMotionArtwork.swift`、`CustomAppSprites.swift`、`PixelGeneSynthesizer.swift`、`NestArtwork.swift`
- `Sources/PawHerd/Rendering/` — `PetRenderSnapshot.swift`（三端共享桌面快照）、`SpriteLayerOverlayView.swift`、`PetView.swift`、`MetalOverlayView.swift`、`MetalEngine.swift`、`MetalShaders.swift`、`MetalTypes.swift`、`MetalRoomRenderer.swift`、`RoomLighting.swift`
- `Sources/PawHerd/UI/` — `MainWindow.swift`、`PetSpace.swift`、`PetSpacePanels.swift`、`PetRoomCanvasView*.swift`、`PetDexViewController.swift`、`PetRadialMenu.swift`、`SettingsWindow.swift`、`PixelTheme.swift`
- `Sources/PawHerd/Resources/` — 内置像素房间静态 Props 资源
- `scripts/` — `build.sh`（打包 `dist/PawHerd.app`）、`package-release.sh`（`.dmg` + `.zip`）、`install.sh`

## 变更防漏护栏与常用验证命令

- **改动桌面宠物呈现**：统一先改 `Rendering/PetRenderSnapshot.swift`，再同步检查 `SpriteLayerOverlayView` / `PetView` / `MetalOverlayView` 三端。
- **改动像素素体 / 衣物 / 精灵**：必须保持 `withoutArms` 无臂躯干光滑与 `limbFill/limbShadow` 配色完整，跑通单测并用 `--preview-motion` 目检全动作无穿模。
- **常用本地验证命令**（沙箱下可附加 `CLANG_MODULE_CACHE_PATH=/tmp/pawherd-mc TMPDIR=/tmp` 与 `--disable-sandbox --scratch-path /tmp/pawherd-build`）：
  ```zsh
  swift test
  swift run PawHerd --preview-motion /tmp/pawherd-qa
  swift run PawHerd --preview-genes /tmp/pawherd-qa/genes.png
  ./scripts/build.sh
  grep -rnE "/Users/|/home/" Sources/ Tests/ scripts/ docs/ AGENTS.md README.md README.en.md .github/ || true
  ```
