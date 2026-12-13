---
name: pawherd-pet-art
description: Design and convert implementable PawHerd 16-bit desktop pets from software identities or concept art into production Swift sprites with automated motion QA.
---

# PawHerd 宠物设计稿生成与转码 Skill

在为 PawHerd 新增专属高辨识度软件宠物时使用本流程：覆盖 **Logo 特征提取 → 概念图生成 → 纯 Swift 精灵转码 → 注册接入 → 全动作 QA 与视觉验收**。

## 1. 必读真相源

开始前先读取：
- [`docs/specs/art-style.md`](../../../docs/specs/art-style.md)（美术比例、描边、安全区与 Logo 拆解五步法）
- [`docs/specs/modular-pets.md`](../../../docs/specs/modular-pets.md)（7 大性格原型、16-bit 素体与运动适配规则）
- [`AGENTS.md`](../../../AGENTS.md)（Rule 1 零第三方依赖、Rule 4 脱敏、Rule 6 用户专注可视化验收）

## 2. 端到端执行流程

### Step A · 提取 Logo 关键信息（5 维度）
在调用生图或写精灵代码前，先列出目标软件的结构化拆解表：
1. **软件名 & `bundleID`**（本地可用 `/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' <App>/Contents/Info.plist` 查询）。
2. **主色 / 点缀色**：彩色提取主次色；纯黑白灰阶按白底 `#EAECEF` / 黑底 `#343844` 定调。
3. **核心视觉母题（1–2 个）**：提取最具代表性的图形符号（避免堆砌）。
4. **身份融入方式（先角色结构，后配件）**：先把软件身份转译成角色轮廓、身体色区、皮肤纹理、结构特征或五官。完整 Logo 原样印在胸口/腹部、做成贴纸或徽章，均视为未完成角色设计，不能以“皮肤纹理”为由通过；移除这块图形后若角色变成通用团子，必须退回重做。至少让两个彼此独立的身份线索进入角色结构（例如轮廓 + 色区，或面部形态 + 身体纹理）。只有品牌物件天然可穿戴、且它确实服务于角色造型时，才加一个主要头饰/配件；不要默认采用“团子换色 + Logo 头饰”。
5. **五官模式**：常规 `E`/`m` 可眨眼豆豆眼，还是还原图标符号的 `fixedFace: true`（并确认 `eyeBackground` 字符）。

### Step B · 生成可实施的概念设计稿（`image-generator`）
将步骤 A 的特征嵌入提示词，调用 `image-generator` 生成概念图。比较板可以展示多种方向；选定稿必须有一只完整、单独、正面的中立站姿，能独立裁切并进入转码：
- **必须声明的硬约束**：
  - `16-bit crisp pixel art, designed for a compact 32–48 by 42–55 logical pixel sprite, sharp edges, ZERO blur, ZERO 3D shading, ZERO anti-aliasing`
  - `match the original Claude sprite at the same display scale: one source pixel per logical pixel, compact eyes, single-pixel silhouette outline, connected highlight and shadow clusters on the main material`
  - `1px crisp high-contrast pixel outline (warm dark brown #32221D for light bodies; a consistent dark navy outline is allowed for dark/cool skin)`
  - `front-facing neutral standing pose, compact coherent silhouette suited to this software identity (do not force every character into the same dumpling shape), two short arms hanging along the left and right body edges with hands outside the belly silhouette, two tiny feet pointing down beneath the body, unobstructed front belly`
  - `integrate the software identity into the body's skin, surface pattern, color bands, or fitted shell first; accessories are optional and secondary, do not default to a logo hat`
  - `NO complete app logo, logo lockup, or icon reproduced as a centered chest/belly sticker, badge, patch, or printed graphic; reinterpret brand cues through the creature silhouette, anatomy, color blocking, face, and connected skin markings instead`
  - `NO hands in front of the chest or belly, NO crossed arms, NO reaching toward the viewer, NO holding props, NO crawling or climbing limbs`
  - `all defining marks must fit a finite pixel grid and limited palette, remain readable at desktop size, and keep a smooth separate torso area for shared arm animation`
  - `use about 10 flat colors including outline and facial features`
  - `completely flat uniform solid warm cream background (#F7EFE1), NO text labels, NO drop shadows on the floor`
- 生成后立即用 `read_file` 目检图像清晰度、轮廓完整性与角色特征是否准确；若出现糊边、文字或畸形，收紧提示词重新生成后再进入下一步。
- 若角色包含尾、鳍、触角等，标明它们是静态躯干像素还是独立配件。当前通用动作系统不会独立摆动这些部件；没有对应实现时，造型须能作为躯干网格随整体变形，并且不能与通用手脚重叠。

### Step C · 可实施性闸门

概念稿通过视觉审稿，不代表已经能落地。进入 Swift 前逐项确认：

- 主要身份特征能在逻辑像素尺寸和有限色板中表现；关键皮肤纹理位于躯干主区域，不只出现在静态手臂或微小光效中。
- 至少两个彼此独立的品牌线索融入轮廓、解剖结构、主色分布、面部或连续皮肤纹理；**禁止把完整 Logo 像素化后贴在胸腹上冒充融合设计**。遮掉单个标志形状后，角色仍须保留软件辨识度。
- 移除可选头饰后，角色仍尽量保留软件辨识度；头饰不能代替躯干设计。
- 基础站姿的手臂沿身体两侧下垂、腹部留空、双脚朝下；已经区分静态手臂和鳍、尾等躯干特征。
- 网格尺寸、调色板和五官可映射到当前 `Sprite` / `SpriteBody` 字符网格；无法表示的渐变、透明效果或独立运动部件，先从设计稿移除或明确列为需实现的引擎功能。
- 如果识别特征无法读清，或 `withoutArms` 无法形成连续躯干，退回修改设计稿；不能依赖概念图通过代替导入和动作验收。

### Step D · 一键转为 Swift 精灵网格 + 预览自检
运行仓库内置纯 Swift 转码工具（零第三方依赖）：

```zsh
swift scripts/import_pet_sprite.swift <concept-image-path> \
  --names <camelCaseNames,comma-separated> \
  --height 46 \
  --colors 10 \
  --fixed-faces <optionalNames> \
  --out-swift /tmp/imported_sprites.swift \
  --preview-dir /tmp/pawherd-import-qa
```

接着用 `read_file` 查看 `--preview-dir` 输出的每只宠物的 `<name>-standing.png` 与 `<name>-without-arms.png`：
- 若 JPEG 压缩导致局部杂点、眼睛漏标 `"E"`，或 `withoutArms` 仍残留静态手臂、手掌及其投影，手工/脚本微调对应字符行后再进入接入。`withoutArms` 必须只保留躯干，动作手脚交由通用动作系统生成。
- 识别角色侧脸、脸颊泡、羽冠、鳍或翅膀色带是否属于连续轮廓/皮肤结构；`withoutArms` 只移除确实承担手臂功能的下垂肢体，不能因为特征长在身体侧边就一并删掉。移除后若品牌轮廓或连续纹理断裂，必须手工重画无臂躯干。
- 核对主要纹理在 `standing` 和 `withoutArms` 中都留在正确位置；鳍、尾等躯干特征不能残留成额外手臂，也不能在裁切后消失。

- 已有明确目标稿时，保留原稿像素位置、长宽比和色区。参考飞书的 FeishuArtwork 分层表达手、足和翼，将遮挡处补入躯干。先比较中立站姿，再查看抓边接触、转轴连接及翼尖是否被裁切。

### Step E · 注册到 `CustomAppSprites` 并跑全动作 QA
1. 将校验后的 `SpriteBody` + `palette` + `Sprite(...)` 加入 `Sources/PawHerd/Sprites/CustomAppSprites.swift` 并绑定 `bundleIDs`（大小写不敏感匹配）。
2. 如属特定分类（如开发工具），同步确认 `Sources/PawHerd/Domain/AppUsageTracker.swift` 中 `knownBundleCategory` 分类准确。
3. 更新 `Sources/PawHerd/CLI/PreviewCommands.swift`（加入 `--preview-motion` 展示行）及 `Tests/PawHerdTests/PersonalityAndGeneTests.swift` 断言。
4. 运行本地完整验证与离屏 QA：
   ```zsh
   CLANG_MODULE_CACHE_PATH=/tmp/pawherd-mc TMPDIR=/tmp swift test --disable-sandbox --scratch-path /tmp/pawherd-build
   CLANG_MODULE_CACHE_PATH=/tmp/pawherd-mc TMPDIR=/tmp swift run --disable-sandbox --scratch-path /tmp/pawherd-build PawHerd --preview-motion /tmp/pawherd-qa
   ```
5. 用 `read_file` 目检生成的 `motion-qa.png`，确认 8 列姿态（站立 / 走路 / 爬墙 / 单手吊边 / 被拎起）均无穿模、截断或眨眼残点后，重新打包并提交给用户做最终可视化验收。
6. 以桌面 1:1 尺寸复核身份纹理和轮廓；若细节只在放大图里可辨认，退回调整像素图后重导入。只有概念稿、无臂预览、全动作预览和桌面尺寸都通过后，才提交最终验收。

- 生成后以同一显示比例并排检查 Claude 与新增宠物。核对眼口大小、像素颗粒、一像素外描边、亮面和暗面，保留品牌色。紧凑双足角色按 CompactPetLayout 标注手脚切区和接触点；展翼角色可独立定义 LayeredPetArtwork 图层。检查左右攀墙、交替悬挂和被拎起晃动时的关节连接及躯干遮挡。
