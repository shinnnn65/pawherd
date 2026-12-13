# PawHerd 发版与打包流程

本文档记录 **PawHerd** 从本地验证、版本号同步、构建打包到 Git 提交打 Tag 与 GitHub Release 发布的完整标准化流程。

---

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
4. 生成两份 GitHub Release 标准分发产物并输出 SHA-256 校验和：
   - `dist/PawHerd-<version>-macos.dmg`：用户双击拖拽安装镜像（内含 `Applications` 快捷方式）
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

## 4. Git 提交、打 Tag 与推送

使用 `git status` 核对工作区，只暂存本次发版文件。用 `git diff --cached` 检查暂存内容，再提交及推送对应的 tag。

```zsh
git commit -m "Release v<version>: <简要说明>"
git tag -a "v<version>" -m "Release v<version>"
git push origin main "v<version>"
```

---

## 5. 发布到 GitHub Releases

> [!IMPORTANT]
> 应用内热更新 [`AutoUpdater`](../Sources/PawHerd/App/Updater.swift) 会匹配最新 Release 中文件名固定为 **`PawHerd-macos.zip`** 的资产。因此上传时务必同时附带 `.dmg` 与 `PawHerd-macos.zip`（文件名不要附加版本号到 `.zip`）。

使用 GitHub CLI 创建发布（预发布版本加 `--prerelease`，正式版去掉即可）：

```zsh
gh release create "v<version>" \
  "dist/PawHerd-<version>-macos.dmg" \
  "dist/PawHerd-macos.zip" \
  --title "PawHerd v<version>" \
  --notes-file <(awk '/^## \[<version>\]/{flag=1} /^## \[/{if(seen && flag) exit; seen=1} flag' CHANGE.md) \
  --prerelease
```

也可在 GitHub 网页端手动从刚推送的 `v<version>` Tag 创建 Release，直接拖入 `dist/PawHerd-<version>-macos.dmg` 与 `dist/PawHerd-macos.zip`。

---

## 6. 常见问题与回滚指引

- **首次启动时 macOS 无法验证开发者**。当前安装包使用 ad-hoc 签名，未经过 Apple 公证。确认安装包来自项目的 GitHub Releases 后，可按 Apple 的说明在「系统设置 → 隐私与安全性」中选择「仍要打开」。[Apple 支持](https://support.apple.com/zh-cn/102445)
- **发布异常需撤回 Tag / Release**：
  ```zsh
  gh release delete "v<version>" --yes
  git tag -d "v<version>"
  git push origin ":refs/tags/v<version>"
  ```
