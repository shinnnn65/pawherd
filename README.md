<h1 align="center">PawHerd 🐾</h1>

<p align="center"><strong>把常用的 Mac 应用变成会长大的像素桌宠。</strong></p>

<p align="center">
  <strong>简体中文</strong> · <a href="README.en.md">English</a> · <a href="CHANGE.md">更新日志</a> · <a href="https://github.com/shinnnn65/pawherd/releases"><strong>下载安装包</strong></a>
</p>

<p align="center">macOS 13+ · 原生 Swift / AppKit · MIT · 1.2.6</p>

![PawHerd 桌面预览，两只像素伙伴在小木屋旁出行](docs/assets/preview.png)

PawHerd 是一款 macOS 像素桌宠应用。Chrome、微信、备忘录、Obsidian 等日常应用，可以和 Claude、Codex、Cursor 等编程助手一起成为你的伙伴。首次启动会选出一只初始伙伴，日常使用软件时可以偶遇更多宠物，在图鉴里收养。

## 玩法

- **偶遇与收养**。常用的预置应用达到活跃门槛后，有机会出现在图鉴的「偶遇」页。符合条件的 Coding Agent 也可通过新的本地会话活动触发偶遇。桌面小木屋会用感叹号提示，可以选择收养或跳过。
- **陪伴与成长**。每天有效使用对应 App，或让 Coding Agent 产生新会话，都可以积累活跃日。持续使用有少量额外经验，宠物会逐步长大，等级会保留。支持统计的 Agent 可在图鉴里查看会话数和 Token。
- **桌面出行**。宠物沿屏幕和窗口边缘走路、攀爬、悬挂和跳跃，可以跨显示器拖拽，也会打盹、打招呼和叠罗汉。点击小木屋、猫爪菜单或右键宠物可以安排出行和居家。默认最多 5 只同时出行，可在设置里调整。
- **像素小屋**。「宠物空间」里有一间 2.5D 像素小屋，支持昼夜光影和晴、雨、风、雪。开启「桌面天气氛围」后，天气效果也会出现在桌面，可以设置是否覆盖应用窗口。

## 支持哪些软件

- **精选普通应用**包括 Chrome、Obsidian、微信、企业微信、飞书、备忘录、照片、日历、天气、时钟、提醒事项和股市，也包括 Gemini 和 DeepSeek。偶遇池由应用内的预置列表决定。
- **Coding Agent** 包括 Claude、Codex、Antigravity、Cursor、CodeBuddy、WorkBuddy 和 Trae。Claude、Codex、CodeBuddy、WorkBuddy 可统计本地会话和 Token，Antigravity 的 Token 是估算值，Cursor 支持会话统计，Trae 依靠桌面应用活跃度。

## 下载与安装

预构建安装包适用于搭载 **Apple 芯片**且运行 **macOS 13 Ventura 或更新版本**的 Mac。

1. 在 [GitHub Releases](https://github.com/shinnnn65/pawherd/releases) 下载已发布版本的 `.dmg`。
2. 打开镜像，将 `PawHerd.app` 拖到「应用程序」。
3. 启动后左键点击菜单栏爪印打开宠物互动面板，点击面板外任意位置会自动关闭。右键点击打开系统菜单，提供宠物空间、不可点击的版本号、检查更新、设置和退出；Debug 构建另有「Debug 调试」子菜单。宠物图鉴与出行操作在左键面板中。

GitHub 上的安装包使用临时签名，未经过 Apple 公证。若 macOS 提示无法验证开发者，请先确认安装包来自上面的 GitHub Releases，再按 Apple 的说明在「系统设置 → 隐私与安全性」中选择「仍要打开」。[Apple 支持](https://support.apple.com/zh-cn/102445)

所有宠物、玩法和素材都在本仓库，随应用一起更新。打开「设置 → 更新」可以手动检查，也可以分别开启「启动时自动检查更新」和「每天自动检查更新」。两项默认关闭。自动检查发现新正式版时会显示更新说明，确认后才会从 GitHub Releases 下载、校验并重启应用。

## 本地隐私

应用前台活跃时长和宠物名册保存在本机。支持的 Agent 目录以只读方式访问，应用只提取会话数、更新时间、数值型 Token 等统计元数据。PawHerd 无遥测，应用默认离线运行。手动检查更新或开启自动检查后，应用才访问 GitHub Releases。

## 从源码构建

需要包含 Swift 5.9 或更新版本的 Xcode Command Line Tools。

```bash
git clone https://github.com/shinnnn65/pawherd.git
cd pawherd
swift test
./scripts/build.sh
open dist/PawHerd.app
```

使用 `./scripts/package-release.sh` 生成 `.dmg` 和供应用内更新使用的 `.zip`。开发入口、互动规范、成长规则和发版流程见 [项目文档](docs/README.md)。

## 灵感来源与参考项目

- [obsidian-prism](https://github.com/RMvdesi/obsidian-prism) 的像素伙伴与小景启发了 PawHerd 的多角色桌面设计。PawHerd 的代码、着色器和像素素材均为独立实现。
- [claude-web](https://github.com/claudenoshujin/claude-web) 启发了宠物叠罗汉。
- [Tauri Updater](https://v2.tauri.app/plugin/updater/) 和 [Sparkle](https://sparkle-project.org/documentation/publishing/) 的静态更新清单是备用更新渠道的设计参考。
- Codex 自定义宠物的逐帧预览与校验流程启发了 Motion Lab 的离屏动作验收。
- [agentpet](https://github.com/ntd4996/agentpet) 启发了将本地编程会话和使用统计融入养成的玩法。
- [OpenPets](https://github.com/OpenPetsHQ/openpets) 与 [Clyde](https://github.com/QingJ01/Clyde) 是本地桌面伙伴和活跃状态反馈的设计参考。
- Shimeji 桌宠启发了屏幕和窗口边缘攀爬。《宝可梦》系列启发了偶遇、收集和养成。

## 许可与贡献

PawHerd 采用 [MIT License](LICENSE)，发布包由本仓库源码直接构建。应用名称及品牌标识归各自权利人所有。

欢迎通过 [Issues](https://github.com/shinnnn65/pawherd/issues) 反馈问题或讨论想法，也欢迎提交 Pull Request。提交前请阅读 [AGENTS.md](AGENTS.md) 并运行 `swift test`。
