<h1 align="center">PawHerd 🐾</h1>

<p align="center"><strong>把常用的 Mac 应用和 AI 编程助手养成像素桌宠。</strong></p>

<p align="center">
  <a href="../README.md">English</a> · <strong>简体中文</strong> · <a href="README.ja.md">日本語</a> · <a href="CHANGE.zh-CN.md">更新日志</a> · <a href="https://pawherd.xyz/">官网</a> · <a href="https://github.com/shinnnn65/pawherd/releases/latest"><strong>下载 Mac 版</strong></a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-13%2B-333333" alt="macOS 13+">
  <img src="https://img.shields.io/badge/Swift-AppKit-F05138" alt="Swift / AppKit">
  <a href="../LICENSE"><img src="https://img.shields.io/badge/license-MIT-287A55" alt="MIT"></a>
  <a href="https://github.com/shinnnn65/pawherd/releases/latest"><img src="https://img.shields.io/github/v/release/shinnnn65/pawherd" alt="最新版本"></a>
</p>

<p align="center">
  <img src="assets/pet-pinball.gif" width="820" alt="团子弹珠台演示。宠物在示例窗口之间反弹，落到移动的蹦床上。"><br>
  <sub>团子弹珠台 · 使用示例窗口离屏渲染 · <a href="assets/preview.png">查看桌宠静态图</a></sub>
</p>

刚开始，你只有一只宠物。平时用支持的应用或开启新的编程会话，就有机会遇到新伙伴。看到小木屋上方冒出感叹号，点进去看看是谁，再决定要不要收养。

## 在桌面上玩

右键点击小木屋，打开**玩具箱**。你正在用的窗口也能成为游戏的一部分。

**团子弹珠台** · 移动鼠标控制蹦床，接住从窗口弹回来的宠物。「全员护航」漏接一只就结束，「最后团子」可以靠高连击复活伙伴。

<details>
<summary><strong>弹弓守卫</strong> · 把宠物弹出去，守住零食（查看动图）</summary>

拉开屋顶的弹弓，松手发射宠物，守住三份零食。飞行中按住 Option 单击，还能发动空中特技。

<img src="assets/slingshot-defense.gif" width="820" alt="拉开屋顶的弹弓，宠物飞出去击中怪物，再跑回小屋。">

</details>

<details>
<summary><strong>窗口捉迷藏</strong> · 谁从窗口后面探出了头？（查看动图）</summary>

20 秒内找出所有宠物。拖开窗口，躲在后面的那只可能一溜烟跑去别处。

<img src="assets/window-hide-and-seek.gif" width="820" alt="鼠标先后点出躲在窗口后和草丛里的两只宠物。">

</details>

<details>
<summary><strong>红点激光笔</strong> · 带两只宠物追着红点跑（查看动图）</summary>

沿着窗口边缘移动红点。有的宠物直接往上爬，有的会绕过窗角来包抄。

<img src="assets/laser-pointer.gif" width="820" alt="红点沿着两个窗口的下边缘移动，两只宠物跟着跳起来追。">

</details>

小游戏中点 **?** 查看操作和规则。在「游戏」里查看战绩，在「成就」里收集 40 枚勋章，记录游戏、偶遇和成长。

## 平时怎么养

- **偶遇与成长**。备忘录、Chrome、Obsidian、Figma、微信、Claude、Codex、Cursor 等都有对应的伙伴。积累活跃日就能慢慢长大，等级不会掉。部分编程助手还可以在图鉴中查看本地会话数和 Token 统计。
- **桌面互动**。宠物会攀爬、倒挂、跳跃、叠罗汉。可以摸摸头，或把它们拖到另一块屏幕。它们有 12 种表情，眼睛会跟着光标和同伴转。
- **小屋与天气**。「森林木屋」和「冬日圣诞」两种主题都有昼夜变化。开启桌面天气后，宠物会踩水花、追落叶、打雪仗。

## 下载与安装

安装包适用于搭载 **Apple 芯片、运行 macOS 13 Ventura 或更高版本**的 Mac。从 1.3.2 起，正式版使用 Developer ID 签名并通过 Apple 公证。

1. 在[最新正式版](https://github.com/shinnnn65/pawherd/releases/latest)下载 **.dmg**，打开后将 PawHerd 拖入「应用程序」。
2. 启动后，点菜单栏爪印可查看图鉴、打开玩具箱或安排出行。右键点击爪印可进入宠物空间、检查更新或打开设置。
3. 界面默认跟随系统语言。在「设置 → 语言」里可直接切换简体中文、英语和日语，无需重启。

## 性能与隐私

PawHerd 使用 Swift、AppKit 和 Metal，根据活动情况在 4–60 Hz 间调整刷新频率，闲置或被遮挡时可跳过渲染。

- 无遥测。应用活跃记录和宠物名册保存在本机。只读访问支持的编程助手目录，提取计数、时间戳等统计信息，不保存或上传对话正文、代码、路径或密钥。
- 默认手动检查更新。可以在「设置 → 更新」中分别开启启动时检查或每日检查。正式版由本仓库源码构建。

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
