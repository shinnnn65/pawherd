# Changelog

所有针对 **PawHerd** 的重要功能新增、性能优化、架构调整与问题修复均记录于此。
版本格式遵循 [Semantic Versioning](https://semver.org/)。

---

## [1.0.0] - 2026-12-13

PawHerd 首个公开版本。安装包适用于搭载 Apple 芯片且运行 macOS 13 或更新版本的 Mac。

- **普通应用也会成为桌宠**。加入 Chrome、微信、备忘录、Obsidian 等精选应用宠物。首次启动获得一只初始伙伴，使用对应软件会逐渐遇见更多伙伴，再从图鉴收养。
- **活跃日成长与出行控制**。依据前台使用时长或 Agent 新会话累计活跃日，等级保存在本机。图鉴支持查看出行和居家状态，设置提供同时出行上限和偶遇提示开关。
- **桌面天气和像素动作**。新增可选的桌面天气氛围，支持窗口避让与积雪。更新宠物像素造型和动作适配，改善 Retina 像素显示，并同步桌面小木屋和宠物空间的光照。
- **安装与维护**。修复 macOS 应用激活，安装包内加入应用图标与 MIT 许可证。更新中英文 README 和离屏预览。

## [0.1.0-alpha.3] - 2026-12-08

### 性能与资源占用重构
- **桌面零 GPU 常驻渲染层（`SpriteLayerOverlayView`）**：桌面覆盖层默认采用直接复用 `CALayer` 位图槽位的最近邻像素通道与全屏 Diff 脏跳过机制，空屏幕维持 0 个子图层；在双 5K（`5120×2880`）环境下，物理内存从 `617 MB` 降至 `~28 MB`，GPU 占比降至 `0.0%`，并保留 `MetalEngine` 按需延迟初始化。
- **统一主时钟与四档自适应变频（`DisplayClock`）**：移除宠物空间独立的 60Hz `Timer`，合并由统一的 `DisplayClock` 分档驱动（静止 4Hz / 桌面空闲 12Hz / 走动或开窗 30Hz / 拖拽掉落 60Hz VSync，带 1.5s 防抖回落），并在宠物空间窗口隐藏、最小化或被完全遮挡时自动跳过渲染，闲置唤醒由 `131` 降至 `0`～`13`。
- **消除主线程阻塞与高频轮询**：移除 3 秒周期的同步 LaunchServices XPC（`NSRunningApplication.isTerminated`），改由 `NSWorkspace` 启停通知 + 异步兜底刷新；非窗口吸附状态下，窗口几何扫描自动降频至 1Hz。
- **本地只读扫描器百倍加速（`ScannerEngine` / `Agents`）**：新增零拷贝流式字节 Token 扫描（`ByteTokenScanner`）、文件 inode/size/offset 增量索引缓存（`ScanIndexStore`）、路径级 `FSEvents` 聚合防抖监听，以及基于 POSIX `opendir`/`readdir` 与工作区 mtime 缓存的快速目录扫描，消除高会话量下的后台 CPU 扫描风暴。

### 原生 Metal 2D 引擎底座（面向百宠 / 小游戏扩展）
- **新增 Metal 渲染核心（`MetalEngine` / `MetalShaders` / `MetalTypes`）**：支持 `ShelfAtlasPacker` 纹理图集打包与 GPU Instancing 合批渲染。
- **2.5D 宠物空间 GPU 着色管线（`MetalRoomRenderer`）**：将 96 档昼夜天光、窗格投影光斑、空气体积光束、台灯/传送门辉光及雨/风/雪粒子移至片段着色器，并加入签名级脏跳过机制。
- **稀疏分块桌面合批能力（`MetalOverlayView` / `DesktopTileBinner`）**：支持 `256×256` 稀疏分块与单 `CommandBuffer` 合批提交、惰性调色板求值及 CoreText 排版尺寸缓存。

### 架构模块化与稳定性
- **核心模块解耦拆分**：按单一职责重构 `PetWorld`（主状态、运动物理、窗口边缘、输入交互 4 文件）与 `PetSpace`（主控制器、房间画布、等距背景、UI 面板 4 文件），为后续拓展小游戏与家园系统提供清晰底座。
- **原子热更新**：优化 [Updater.swift](Sources/PawHerd/App/Updater.swift) 应用内替换脚本，采用备份目录原子替换并在失败时自动回滚，杜绝路径插值风险。
- **测试与基准工程化**：新增 `--bench` 内置性能基准套件（[Benchmark.swift](Sources/PawHerd/CLI/Benchmark.swift)）以及 39 项单元测试覆盖物理行为、增量扫描、缓存驱逐与 Metal 管线。
- **规范与文档**：新增 `CHANGE.md` 与 `docs/release-process.md` 标准化发版打包流程。

---

## [0.1.0-alpha.2] - 2026-12-07

### 新增特性
- **2.5D 宠物空间**：新增可切换的满画幅等距像素小屋、昼夜/自动 96 档时段光影与晴/雨/风/雪动态天气窗景。
- **桌面宠物右键像素环形菜单**：支持快捷触发交互、开关自动/溜达/补觉状态以及一键唤醒对应 Agent 软件。
- **交互与行为完善**：新增软件关闭后小跑回小窝的动画、宠物互动表情粒子，以及屏幕/窗口四周边框攀爬与边缘跳跃物理。

---

## [0.1.0-alpha.1] - 2026-12-03

### 首个 Alpha 版本
- **一 Agent 一宠同台互动**：自动检测 Claude、Codex、Antigravity、Cursor、CodeBuddy、WorkBuddy、Trae 并孵化对应像素宠物。
- **多屏漫游与养成**：多显示器穿透置顶面板、会话与 Token 等级曲线、24h 活跃胖瘦三态、右下角像素小窝展开交互、开机自启与一键打包脚本。
