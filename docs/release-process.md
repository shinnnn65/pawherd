# PawHerd 发版与打包流程

本文档记录 **PawHerd** 从本地验证、版本号同步、构建打包到 Git 提交打 Tag 与 GitHub Release 发布的完整标准化流程。

---

## 构建版本

公开源码可独立编译。通用菜单、扫描、渲染和 v1.2.0 基础宠物在公开仓库维护。官方构建从同级 pawherd-content 读取 Sources 下的 Swift、Resources/Props 下的 PNG 和 LICENSE，在临时目录编译。仅使用可信的官方源码，私有 Swift 与应用在同一进程中运行。公开源码包仅对应基础版本。

- 基础版执行 `./scripts/build.sh`，官方版执行 `./scripts/build.sh --official`。两者共用 dist 输出路径，依次构建。
- 官方版由 `OfficialContent` 实现 `PetContentProvider`，向基础目录追加精选 App 宠物并提供偶遇参数。新增角色 ID、软件 bundle ID 和资源路径须唯一。仅编译时开启 `PAWHERD_OFFICIAL`。
- 演练执行 `./scripts/release.sh --official`。发布执行 `./scripts/release.sh --official --publish`，两仓库均需干净且与各自远端 main 一致。仅在公开仓库创建标签和 Release。发布说明仅写公开内容。

## 1. 发版前检查清单

在准备新版本前，依次确认以下事项全部通过：

1. **单元测试全绿**：
   ```zsh
   swift test
   ```
2. **性能基准回归验证**（确认无明显性能回退）：
   ```zsh
   swift build -c release && .build/release/PawHerd --bench
   ```
3. **开源脱敏与隐私边界自查**（必须满足 [AGENTS.md](../AGENTS.md) 硬性约束）：
   ```zsh
   # 检查源码、测试、脚本与文档中是否误含当前机器的用户目录
   rg -n '(/Users/|/home/)[A-Za-z0-9._-]+' Sources/ Tests/ scripts/ docs/ CHANGE.md README.md README.en.md
   ```
4. **变更日志就绪**：确认 `CHANGE.md` 已按倒序补充本次版本的清晰条目。
5. **README 预览与当前构建一致**。使用 `--preview docs/assets/preview.png` 离屏生成桌面图，展示一只普通应用宠物和一只 Coding Agent 宠物。

---

## 2. 版本号同步清单

每次发版前需同步更新以下位置的版本号（语义化格式，应用内热更新 [`AppVersion.isNewer`](../Sources/PawHerd/App/Updater.swift) 按 `major.minor.patch[-prerelease]` 比对）：

1. [`scripts/build.sh`](../scripts/build.sh)：
   - `VERSION="<version>"`
   - `BUILD_NUMBER="<integer>"`（递增整数，对应 `CFBundleVersion`）
2. [`Sources/PawHerd/App/Updater.swift`](../Sources/PawHerd/App/Updater.swift)：
   - `AppVersion.current` 的兜底版本号字符串
3. [`README.md`](../README.md) & [`README.en.md`](../README.en.md)：
   - 顶部源码版本号，下载入口指向 GitHub Releases 列表
4. [`CHANGE.md`](../CHANGE.md)：
   - 顶部新增 `[<version>] - YYYY-MM-DD` 发布说明

---

## 3. 本地编译打包（生成 `.app` / `.dmg` / `.zip`）

仓库根目录执行一键打包脚本：

```zsh
./scripts/package-release.sh
```

脚本内部会依次完成：
1. 调用 `scripts/build.sh` 执行 `swift build -c release`；
2. 组装 `dist/PawHerd.app`（注入二进制、静态资源 `Resources/Props`、应用图标、`LICENSE` 与 `Info.plist`）；
3. 使用 ad-hoc 签名 `codesign --force --sign - dist/PawHerd.app`；
4. 生成 GitHub Release 分发产物和更新清单并输出 SHA-256 校验和：
   - `dist/PawHerd-<version>-macos.dmg`：用户双击拖拽安装镜像（内含 `Applications` 快捷方式）
   - `dist/latest.json`：记录标签、CHANGE 中的本版说明和本次 ZIP 的 SHA-256，须与对应 ZIP 一起上传。
   - `dist/PawHerd-macos.zip`：固定文件名压缩包，供应用内 **一键检查更新 & 自动热更新** 下载使用

> [!TIP]
> 在沙盒或自定义构建路径下，可通过环境变量指定构建目录与参数：
> ```zsh
> SCRATCH_PATH=/tmp/pawherd-build SWIFT_BUILD_FLAGS="--disable-sandbox" ./scripts/package-release.sh
> ```

### 打包产物快速验机

```zsh
# 核对打包后的版本号与包结构
/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" dist/PawHerd.app/Contents/Info.plist

# 重启本地新包体验功能、观察活动监视器 CPU / GPU / 内存
pkill -f "dist/PawHerd.app/Contents/MacOS/PawHerd" || true
sleep 0.4
open dist/PawHerd.app
```

---

## 4. 在本地 Mac 发布

GitHub Actions 仅在面向 `main` 的 PR 上执行单测与脱敏检查。正式版由维护者在 Apple 芯片 Mac 上使用 GitHub CLI 发布。先完成版本与变更日志同步，提交并推送到 `origin/main`。

```zsh
# 本地演练，检查版本、运行测试与基准、打包并验证三份附件
./scripts/release.sh

# 需要发布时直接运行此命令，包含完整本地检查
./scripts/release.sh --publish
```

发布模式要求工作区干净、当前提交与远端 main 一致、版本号和构建号均高于最新正式版。脚本从 CHANGE 首节提取说明，核对 ZIP 的版本、架构、签名和清单摘要，使用当前提交创建 GitHub Release 和标签。上传中断时，先检查远端标签和草稿，核对三份附件后再继续。

## 5. 更新验收

发布后用 `gh release view v<version> --json assets,tagName,isDraft` 核对附件，再用旧版副本检查更新。启动自动检查默认关闭，开启后启动约 5 秒检查一次。手动和启动检查共用 GitHub 公开 API，在返回的最多 100 条记录中按版本选择，包含预发布版。用户确认后才下载并重启。

API 限流、超时或未返回有效版本时，应用读取 `releases/latest/download/latest.json`，仅覆盖最新正式版。应用根据标签拼出本仓库固定版本的 ZIP 地址，下载后校验摘要。清单与 ZIP 来自同一发布，摘要用于检测文件损坏或版本错配。清单返回 404 时，应用用 HEAD 跟随 `releases/latest` 跳转，仅根据本仓库正式版标签提示前往发布页。全部渠道失败时，启动检查静默结束，手动检查提供发布页入口。

一键安装依赖 GitHub 返回 ZIP 的 SHA-256、匹配的包标识与版本、有效签名和可写安装目录。ad-hoc 签名只可验证签名完整性。后台脚本在 `open` 命令失败时恢复旧包，无法检测启动后的崩溃。已发布的旧客户端仍沿用各自的更新逻辑。

## 6. 常见问题与回滚指引

- **首次启动时 macOS 无法验证开发者**。当前安装包使用 ad-hoc 签名，未经过 Apple 公证。确认安装包来自项目的 GitHub Releases 后，可按 Apple 的说明在「系统设置 → 隐私与安全性」中选择「仍要打开」。[Apple 支持](https://support.apple.com/zh-cn/102445)
- **发布异常需撤回 Tag / Release**：
  ```zsh
  gh release delete "v<version>" --yes
  git tag -d "v<version>"
  git push origin ":refs/tags/v<version>"
  ```
