# PawHerd Website (`pawherd.xyz`)

轻量纯静态官方下载页（HTML + CSS + 原生 JS，零打包依赖），直接放在主仓库 `site/` 目录下维护，不影响 `swift test` 与 `./scripts/build.sh`。

## 目录结构

- `index.html`：单页官网（支持简体中文 / English / 日本語自动识别与切换）
- `styles.css`：暖奶油 16-bit 像素木屋主题（含昼夜切换）
- `playground.js`：Hero 迷你 macOS 桌面交互舞台（抓拖、攀爬、摸头气泡、红点激光笔、天气切换、小木屋 `[!]` 偶遇）
- `app.js`：三语 i18n、8-bit 音效、GitHub Releases 最新版自动同步、玩具箱/图鉴/小屋/复制命令交互
- `assets/`：从 `Sources/` 与 `docs/assets/` 导出的真实精灵表、小屋场景、演示 GIF、像素勋章与分享封面
- `CNAME` / `robots.txt` / `sitemap.xml`：`pawherd.xyz` 域名与索引配置

## 本地预览

```zsh
python3 -m http.server 8080 -d site
```

浏览器打开 `http://127.0.0.1:8080/` 即可预览。

## 部署方式

### 方式 A：Cloudflare Pages（推荐，国内外访问均稳）

1. 在 Cloudflare Pages 中连接 GitHub 仓库 `shinnnn65/pawherd`。
2. 构建配置保持为空（无构建命令），**Build output directory** 填 `site`。
3. 绑定自定义域名 `pawherd.xyz`（`site/CNAME` 也已就绪）。

### 方式 B：GitHub Pages

仓库已提供手动触发的 `.github/workflows/pages.yml`：
1. 在 GitHub 仓库 **Settings → Pages → Source** 中选择 **GitHub Actions**。
2. 在 **Actions → Deploy Website to GitHub Pages** 手动运行即可部署 `site/`。
3. 在 **Settings → Pages → Custom domain** 填入 `pawherd.xyz` 并开启 **Enforce HTTPS**。
