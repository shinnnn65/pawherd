# PawHerd 发版与打包流程

本文档记录 **PawHerd** 从本地验证、版本号同步、构建打包到 Git 提交打 Tag 与 GitHub Release 发布的完整标准化流程。

---

## 构建版本

所有宠物、素材和玩法均从当前仓库构建。用 `./scripts/build.sh` 打包，`./scripts/release.sh` 演练，`./scripts/release.sh --publish` 发布。旧脚本参数 `--official` 兼容同一构建流程。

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
   rg -n '(/Users/|/home/)[A-Za-z0-9._-]+' Sources/ Tests/ scripts/ docs/ CHANGE.md README.md
   ```
4. **三语变更日志就绪**：确认 `CHANGE.md`、`docs/CHANGE.zh-CN.md` 与 `docs/CHANGE.ja.md` 已按倒序同步补充本次版本说明。每项新功能或改动**仅用一句话简短概括，不写技术细节与功能实现细节**；多语言 README 与 Changelog 统一放在 `docs/` 下，根目录仅保留英文 `README.md` 与 `CHANGE.md`。
5. **README 预览与当前构建一致**。使用 `--preview docs/assets/preview.png` 离屏生成桌面图，展示一只普通应用宠物和一只 Coding Agent 宠物。

---

## 2. 版本号同步清单

每次发版前需同步更新以下位置的版本号（语义化格式，应用内热更新 [`AppVersion.isNewer`](../Sources/PawHerd/App/Updater.swift) 按 `major.minor.patch[-prerelease]` 比对）：

1. [`scripts/build.sh`](../scripts/build.sh)：
   - `VERSION="<version>"`
   - `BUILD_NUMBER="<integer>"`（递增整数，对应 `CFBundleVersion`）
2. [`Sources/PawHerd/App/Updater.swift`](../Sources/PawHerd/App/Updater.swift)：
   - `AppVersion.current` 的兜底版本号字符串
3. [`README.md`](../README.md)、[`docs/README.zh-CN.md`](./README.zh-CN.md) & [`docs/README.ja.md`](./README.ja.md)：
   - 顶部版本徽章自动显示 GitHub 最新正式版，下载入口指向 `releases/latest`，发版时无需手动修改 README。
4. [`CHANGE.md`](../CHANGE.md)、[`docs/CHANGE.zh-CN.md`](./CHANGE.zh-CN.md) & [`docs/CHANGE.ja.md`](./CHANGE.ja.md)：
   - 顶部新增 `[<version>] - YYYY-MM-DD` 三语发布说明（每项功能仅用一句话概括，不写技术或功能细节）

---

## 3. 本地编译打包（生成 `.app` / `.dmg` / `.zip`）

仓库根目录执行一键打包脚本：

```zsh
./scripts/package-release.sh
```

脚本内部会依次完成：
1. 调用 `scripts/build.sh` 执行 `swift build -c release`；
2. 组装 `dist/PawHerd.app`（注入二进制、静态资源 `Resources/Props`、应用图标、`LICENSE` 与 `Info.plist`）；
3. 默认使用 ad-hoc 签名。加上 `--notarize` 后使用 Developer ID Application 重新签名，启用 Hardened Runtime 和时间戳。App 公证并附票后再打 ZIP，DMG 单独签名、公证和附票。两者通过门禁检查后生成更新清单。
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

首次发布前，在登录钥匙串中安装 Developer ID Application 证书和配套私钥。运行 `xcrun notarytool history --keychain-profile Apple-Notary` 检查公证授权。若尚未配置，运行 `xcrun notarytool store-credentials Apple-Notary --sync` 按提示输入凭据，跨设备同步需要开启 iCloud 钥匙串。多证书时用 `PAWHERD_SIGN_IDENTITY` 指定证书指纹。沿用原配置时设置 `PAWHERD_NOTARY_PROFILE=PawHerd`。

GitHub Actions 仅在面向 `main` 的 PR 上执行单测与脱敏检查。正式版由维护者在 Apple 芯片 Mac 上使用 GitHub CLI 发布。先完成版本与变更日志同步，提交并推送到 `origin/main`。

```zsh
# 本地演练，检查版本、运行测试与基准、打包并验证三份附件
./scripts/release.sh

# 向 Apple 提交公证并验收，跳过 GitHub 发布
./scripts/release.sh --notarize

# 正式发布自动执行签名与公证，任一步失败即停止
./scripts/release.sh --publish
```

发布模式要求工作区干净、当前提交与远端 main 一致、版本号和构建号均高于最新正式版。脚本从 CHANGE 首节提取说明，核对 ZIP 的版本、架构、签名和清单摘要，使用当前提交创建 GitHub Release 和标签。上传中断时，先检查远端标签和草稿，核对三份附件后再继续。

## 5. 更新验收

发布后用 `gh release view v<version> --json assets,tagName,isDraft` 核对附件，再用旧版副本检查更新。启动和每日检查分别授权，默认均关闭。启动检查在启动约 5 秒后执行。每日检查首次开启或已到期时约 5 秒后执行，此后按上次自动检查时间间隔约 24 小时，跨重启保留。两项同时开启时，启动检查也计入每日检查。GitHub 公开 API 最多返回 100 条记录，自动检查仅提示正式版，手动检查包含预发布版。用户确认后才下载并重启。

API 限流、超时或未返回有效版本时，应用读取 `releases/latest/download/latest.json`，仅覆盖最新正式版。应用根据标签拼出本仓库固定版本的 ZIP 地址，下载后校验摘要。清单与 ZIP 来自同一发布，摘要用于检测文件损坏或版本错配。清单返回 404 时，应用用 HEAD 跟随 `releases/latest` 跳转，仅根据本仓库正式版标签提示前往发布页。全部渠道失败时，自动检查静默结束，手动检查提供发布页入口。

一键安装依赖 GitHub 返回 ZIP 的 SHA-256、匹配的包标识与版本、有效签名和可写安装目录。ad-hoc 签名只可验证签名完整性。后台脚本在 `open` 命令失败时恢复旧包，无法检测启动后的崩溃。已发布的旧客户端仍沿用各自的更新逻辑。

## 6. 常见问题与回滚指引

- **首次启动时 macOS 无法验证开发者**。1.3.2 起的正式版须通过签名和公证验收，遇到警告请先核对下载来源、票据和签名。以下操作仅适用于 1.3.1 及以前的临时签名包。确认安装包来自项目的 GitHub Releases 后，可按 Apple 的说明在「系统设置 → 隐私与安全性」中选择「仍要打开」。[Apple 支持](https://support.apple.com/zh-cn/102445)
- **发布异常需撤回 Tag / Release**：
  ```zsh
  gh release delete "v<version>" --yes
  git tag -d "v<version>"
  git push origin ":refs/tags/v<version>"
  ```
