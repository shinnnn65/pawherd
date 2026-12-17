<h1 align="center">PawHerd 🐾</h1>

<p align="center"><strong>把常用的 Mac 应用与 AI 编程助手，变成会陪你玩耍与成长的像素桌宠。</strong></p>

<p align="center">
  <a href="../README.md">English</a> · <strong>简体中文</strong> · <a href="README.ja.md">日本語</a> · <a href="CHANGE.zh-CN.md">更新日志</a> · <a href="https://github.com/shinnnn65/pawherd/releases"><strong>下载安装包</strong></a>
</p>

<p align="center">macOS 13+ · 原生 Swift / AppKit · MIT · 1.2.9</p>

![PawHerd 桌面预览，两只像素伙伴在小木屋旁出行](assets/preview.png)

PawHerd 是一款原生 macOS 像素桌宠应用。日常使用的软件和手边的 Coding Agent，都会化作性格各异的像素伙伴常驻桌面。首次启动时，你会先遇见一位初始伙伴；随着每天打开常用软件或启动新的编程会话，更多伙伴会在不经意间悄然现身，等待你把它们收养进自己的牧群。

## 核心亮点

- **会攀爬、有表情的桌面伙伴**：伙伴可以沿着屏幕与窗口边缘走路、攀爬、悬挂、跳跃、叠罗汉，也能跨显示器自由拖拽。内置 12 种细腻表情与视线追踪——摸头时会开心地眯起眼，拎起时从惊讶变成紧张或委屈，视线还会悄悄追随你的鼠标与身边的同伴。
- **桌面玩具箱：红点激光笔 & 窗口捉迷藏**：
  - **红点激光笔**：从菜单栏或小木屋唤醒激光笔后，多只伙伴会按各自性格与体型冲刺、攀窗包抄或急刹转向，撞墙和追尾时还会压扁冒星。
  - **窗口捉迷藏**：20 秒跨全屏寻宠挑战。伙伴会藏在桌面窗口、台前调度小卡背后，或是像素草丛与雪松掩体中悄悄露馅；拖开或最小化窗口「掀盖子」，还能触发惊慌逃窜与二段躲藏。内置 3 档连胜难度与战绩成就系统。
- **2.5D 像素小屋与桌面天气互动**：进入「宠物空间」即可查看 2.5D 像素小屋，支持「森林木屋」与「冬日圣诞」双主题同步换装、昼夜光影以及晴、雨、风、雪变化。开启桌面天气氛围后，雨雪和风叶会落在桌面上，伙伴也能在雨天踩水花、风天追落叶、雪天打雪仗。
- **慢节奏偶遇与陪伴成长**：通过日常前台使用或 Coding Agent 本地新会话积累活跃日，陪伴宠物稳步长大且永不掉级；支持统计的 Agent 还可在图鉴里查看本地会话数与 Token 计数。点击小木屋、菜单栏爪印或右键宠物即可随时安排出行与居家。
- **内置三语界面（English / 简体中文 / 日本語）**：默认跟随 macOS 系统语言，也可在「设置 → 语言」中随时无重启切换。

## 支持的软件

- **精选日常应用**：覆盖多款常用的 Mac 日常工具与效率软件（如 Chrome、Obsidian、Figma、备忘录、微信等），更多隐藏在预置池中的伙伴将在日常使用中陆续偶遇解锁。
- **Coding Agent**：支持 Claude、Codex、Cursor 等主流 AI 编程助手。部分支持统计的 Agent 可直接展示本地会话与 Token 计数，其余则通过活跃会话或前台使用触发偶遇与成长。

## 原生轻量与本地隐私

- **纯原生低功耗**：基于 Swift / AppKit 与 Metal 构建，内置 4–60Hz 自适应变频调度，闲置与遮挡时自动降频跳过渲染，不打扰日常开发与办公。
- **严格只读与零遥测**：前台活跃时长与宠物名册仅保存在本机。访问支持的 Agent 目录时严格保持只读（不修改第三方文件，也不产生 SQLite `-wal` / `-shm` 文件），只提取会话数、修改时间与数值型 Token 等统计元数据，绝不读取、保存或上传正文、代码、本地路径与密钥。
- **默认离线运行**：无任何遥测。仅当你手动检查更新，或在设置中显式开启自动检查时，才会访问 GitHub Releases。

## 下载与安装

预构建安装包适用于搭载 **Apple 芯片**且运行 **macOS 13 Ventura 或更新版本**的 Mac。

1. 在 [GitHub Releases](https://github.com/shinnnn65/pawherd/releases) 下载最新正式版的 `.dmg`。
2. 打开镜像，将 `PawHerd.app` 拖入「应用程序」。
3. 启动后左键点击菜单栏爪印打开互动面板（含宠物图鉴、玩具箱与出行控制，点击面板外自动关闭）；右键点击菜单栏爪印打开系统菜单，可进入宠物空间、检查更新或打开设置。

GitHub 上的安装包使用临时签名，未经过 Apple 公证。若 macOS 提示无法验证开发者，请先确认安装包来自上面的 GitHub Releases，再按 Apple 的说明在「系统设置 → 隐私与安全性」中选择「仍要打开」（参考 [Apple 支持](https://support.apple.com/zh-cn/102445)）。

所有宠物、玩法和素材都随本仓库源码一起构建与发布。打开「设置 → 更新」可以手动检查更新，也可分别开启「启动时自动检查更新」或「每天自动检查更新」（两项默认关闭）。

## 从源码构建

需要包含 Swift 5.9 或更新版本的 Xcode Command Line Tools。

```bash
git clone https://github.com/shinnnn65/pawherd.git
cd pawherd
swift test
./scripts/build.sh
open dist/PawHerd.app
```

使用 `./scripts/package-release.sh` 可生成 `.dmg` 安装包与供应用内热更新使用的 `.zip` 产物。架构约定、互动规范、成长规则与发版流程详见 [项目文档](README.md)。

## 灵感来源与参考项目

- 环境音使用 [CC0 实地录音](../Sources/PawHerd/Resources/Sounds/Ambient/CREDITS.md) 和原创合成音效。
- [obsidian-prism](https://github.com/RMvdesi/obsidian-prism) 的像素伙伴与小景启发了 PawHerd 的多角色桌面设计。PawHerd 的代码、着色器和像素素材均为独立实现。
- [claude-web](https://github.com/claudenoshujin/claude-web) 启发了宠物叠罗汉。
- [Tauri Updater](https://v2.tauri.app/plugin/updater/) 和 [Sparkle](https://sparkle-project.org/documentation/publishing/) 的静态更新清单是备用更新渠道的设计参考。
- Codex 自定义宠物的逐帧预览与校验流程启发了 Motion Lab 的离屏动作验收。
- [agentpet](https://github.com/ntd4996/agentpet) 启发了将本地编程会话和使用统计融入养成的玩法。
- [OpenPets](https://github.com/OpenPetsHQ/openpets) 与 [Clyde](https://github.com/QingJ01/Clyde) 是本地桌面伙伴和活跃状态反馈的设计参考。
- Shimeji 桌宠启发了屏幕和窗口边缘攀爬。《宝可梦》系列启发了偶遇、收集和成长。

## 许可与贡献

PawHerd 采用 [MIT License](../LICENSE)，发布包由本仓库源码直接构建。应用名称及品牌标识归各自权利人所有。

欢迎通过 [Issues](https://github.com/shinnnn65/pawherd/issues) 反馈问题或分享想法，也欢迎提交 Pull Request。提交前请阅读 [AGENTS.md](../AGENTS.md) 并运行 `swift test`。
