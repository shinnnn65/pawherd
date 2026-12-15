# PawHerd 通用软件宠物与 16-bit 模块化像素规范（真相源）

> status: active（已完整涵盖模块 1–4 已落地能力；成长与偶遇规则已定案，见 [`../decisions/growth-and-encounter.md`](../decisions/growth-and-encounter.md)）

关联文档：[工程架构约定](../architecture.md) · [宠物交互规范](./pet-interactions.md) · [成长与偶遇规则](../decisions/growth-and-encounter.md)

---

## 1. 模块 1：零权限软件活跃度采集（已实现）

- **核心文件**：`Domain/AppUsageTracker.swift`、`Domain/Agents.swift`、`Domain/Pet.swift`、`UI/PetSpacePanels.swift`
- **零权限边界**：
  - 严禁读取系统 `knowledgeC.db`；仅监听 `NSWorkspace.didActivateApplicationNotification` 与系统/屏幕休眠唤醒通知，过滤自身及非 `.regular` 后台进程。
  - 每 5 秒低功耗采样（`tolerance = 1.0`），结合 `CGEventSource.secondsSinceLastEventType` **60 秒防挂机阈值**累加有效活跃秒数，维护 14 天按日分桶与 48 小时滚动分桶，30 秒防抖原子写入 `~/Library/Application Support/PawHerd/app-usage.json`。
  - 严格只存 `bundleID`、应用名、系统分类、累计/近期秒数与激活次数，绝不存储窗口标题、URL、路径或内容。
- **成长与体型规则**（`Domain/PetRosterStore.swift`、`Domain/Pet.swift`，详见 [`../decisions/growth-and-encounter.md`](../decisions/growth-and-encounter.md)）：
  - **永久名册成长（只增不减）**：当日累计有效前台 ≥ 3 分钟或 Coding Agent 有新会话写入即计 `+1` 活跃日（`+100 XP`）；同日每满 15 分钟再加成 `+10 XP`（日溢出封顶 `+50 XP`），全部新收养从 `Lv.1` 起步并持久化在 `pet-roster.json`。
  - **体型判定（`Pet.refreshTimeDerived`）**：近 24h 活跃 ≥ 20 分钟或近期有 token → `chubby`；新收养 24h 内享受保护至少为 `normal`；>3 天无活跃或零记录 → `skinny`；其余 → `normal`。

---

## 2. 模块 2：macOS 离线性格原型引擎（已实现）

- **核心文件**：`Domain/PetPersonality.swift`、`Domain/PetBehavior.swift`
- **七大性格原型（`PetArchetype`）**：

| 性格原型 | 典型 macOS 软件 | 行为权重与交互倾向 |
| :--- | :--- | :--- |
| `geek`（卷王极客） | IDE / 终端 / Coding Agents | 高专注、爱爬窗监工、极少打盹 |
| `extrovert`（社交话痨） | 微信 / Slack / 飞书 / 钉钉 / Discord | 爱找附近宠物贴贴/叠罗汉（相遇冷却更短）、爱冒泡 |
| `explorer`（冲浪探险家） | Chrome / Arc / Safari / Firefox / 游戏 | 移速快、高频跳边与跨屏巡逻 |
| `artist`（像素艺术家） | Figma / Photoshop / Sketch / Blender / 剪映 | 跳跃轻盈、摸头耐心高、爱发呆找灵感 |
| `scholar`（效率学霸） | Notion / Obsidian / Mail / Office / Linear | 步态沉稳、爱蹲角落、专注提醒 |
| `chillDJ`（佛系乐手） | Spotify / 网易云 / Apple Music / IINA / B站 | 移速慢、最爱打盹、摸头耐心最高 |
| `butler`（摸鱼管家） | Finder / Raycast / Docker / Postman / 实用工具 | 性格均衡、低调待命 |

- **确定性个体微变异**：基于 `bundleID` 的 FNV-1a 哈希在原型基准值上叠加 `±10%` 确定性微调，并预留 `PersonalityOverride` 扩展钩子。

---

## 3. 模块 3：16-bit 模块化像素宠物与衣物系统（已实现）

- **核心文件**：`Sprites/PixelGeneSynthesizer.swift`、`Sprites/SpriteArtwork.swift`、`Sprites/Sprites.swift`、`Sprites/SpriteMotionArtwork.swift`
- **动作生成与播放**：`MotionClip` 保存离散循环序列，侧墙关键帧由 `ClimbStep` 描述。`PetRig` 在生成缓存时结合当前轮廓、肢体尺寸和像素密度求解抓握与落脚点，`SpriteMotionArtwork` 负责着色与接缝。分层素材在生成姿态后按体型缩放宽度。桌面行进由每只宠物的 `MotionPlayer` 累积帧进度，侧墙按步长推进，其他行进按时间推进。切换表面、朝向或状态时清零。拎起动作单独按抓取时间取帧。
- **统一画布与取色**：
  - 通用软件宠物采用 **`42×48` 16-bit 基础画布**（`SpriteArtwork.universalBase` / `universalBaseWithoutArms`）。专属宠物可按主题调整轮廓，当前网格宽度约 `32–48`、高度约 `42–55`；`Sprite.pixelDensity` 支持高密度源网格按比例缩小绘制。DeepSeek 皮肤纹理试点当前使用 `34×46` 网格，保留窄长鲨鱼皮肤轮廓。
  - `AppIconColorExtractor` 采样目标 `.app` 图标（16×16 色相分桶）提取主色、点缀色与设计类双色分色；缺省时按 `AppCategory` 回退和谐色板。
  - 五官支持自定义底色 `eyeBackground` 与深色体自动反白（明度 `V < 0.45` 切换奶白五官，浅色体用深棕五官）。
- **四层确定性基础要素**：
  1. **Layer 1 · 素体与衣物 / 衣身层（Body & Outfit）**：
     - **侧墙攀爬**：普通素体和分层素体共用 8 帧抓握、蹬墙循环。从站姿去臂差异和脚部行数或分层素材估算手脚长度。按各体型脚底对齐后的五官下沿和肩点限制抬手高度，短身宠物根据脚部可及位置缩小抓握行程。身体随伸手和发力横移、起伏，手脚在可及范围内抓墙、蹬墙，外侧肢体随动作收放。斜向爪子补足像素宽度，肩、胯与爪子交叠处使用肢体填色连接，保留外轮廓与内部纹理。同侧上下行共享缓存，下行逆序播放。每累计 2 个逻辑像素的边缘步长推进一帧。通过 `--preview-motion` 输出 `climb-{left,right}-{up,down}.png`，逐帧检查贴墙位置与肢体轮廓。
     - **引擎能力**：`SpriteBody` 支持 `standing` + `withoutArms`（去除静态手臂的光滑躯干）+ `armRow` / `footRows` + **`limbFill` / `limbShadow`**，配合 `SpriteMotionArtwork` 的严格内部 3×3 `blendJoint`，使连体衣与分色下装在 `walk` / `climb` / `hang` / `held` 中伸出匹配色系的衣袖与袜子。静态设计稿采用双臂沿身体两侧下垂、腹部无遮挡、双脚朝下的正面站姿；动作帧从 `withoutArms` 生成一对肢体，不能让原手臂残留。
     - **身份设计优先级**：先将软件识别特征融入身体底色、皮肤纹理、色带、分区或贴身外壳；头饰是可选层，仅在品牌特征适合可穿戴物件时使用。关键纹理留在躯干主区域。当前通用动作系统不提供独立尾巴/配件动画；静态附加特征可以并入像素网格，但须经全动作预览确认不与通用手脚重叠。
     - **当前已实现衣物与衣身**：
       - Coding Agents：`CodeBuddy` / `WorkBuddy` 带袋鼠兜白色猫耳连体衣（`limbFill: "W"`, `limbShadow: "H"`）、`Claude` 橙色螃蟹连体衣（`eyeBackground: "F"`）、`Codex` 蓝紫分层渐变衣身（`limbFill: "M"`, `limbShadow: "V"`）。
       - 通用软件宠物：`42×48` 基础素体，支持纯色 5 阶着色（`K/D/S/B/L`）及**上下双色分身衣物渐层**（`dualToneHex` 在 `y >= 27` 自动映射为 `U/u/h/s/d` 且四肢同步绑定 `"U"` / `"s"`）。专属网格可承载更复杂的皮肤与贴身造型；独立的通用 `OutfitGene` 基因枚举暂未新增，引擎已可直接使用。
  2. **Layer 2 · 可选头饰层（Headgear）**：
     - 通用 8 款（均不遮挡五官）：`goggles`、`headset`、`beret`、`headphones`、`coffeeCup`、`mortarboard`、`antenna`、`crown`。这些是可选装饰，不是专属宠物表达品牌身份的默认方式。
     - Coding Agent 保留 7 款经典头饰/套装：蟹壳头套、软云朵、虹光冠、3D 魔方帽、猫耳连帽、荧光像素眼镜；新设计按品牌特征决定是否使用。
  3. **Layer 3 · 五官表情层（Faces）**：
     - 通用 6 款：`dotEyes`、`sparkle`、`cheerful`、`sleepy`、`focused`、`shyBlush`，均保证在 `normal` / `chubby` / `skinny` 及转头、眨眼下不与轮廓线粘连。
  4. **Layer 4 · 独立悬浮身份徽章层（Badges + Shiny）**：
     - 7 款：`globe`、`chatBubble`、`palette`、`terminal`、`openBook`、`musicNotes`、`compass`；脱离素体独立悬浮绘制（睡眠/拖拽/冒泡自动收起），约 3% 概率触发 `isShiny`（宝石皇冠 + 暖金高光）。
- **离线 QA 验证入口**：
  - `swift run PawHerd --preview-expressions /tmp/paw-faces` 为六只样本按三种体型生成 `faces-<size>.png`（12 种表情）与同名循环 GIF。预览在站姿网格上定位眼口，分别控制眼形、眨眼与嘴型。桌面由 `PetRenderSnapshot` 根据动作阶段选取表情，表情参与三端缓存键。缺少眼口标记时回退到原动作帧。
  - `swift run PawHerd --preview-weather-motion deepseek /tmp/weather` 在隔离场景中点击天气按钮并推进桌面物理，生成鼠标跟随与转身的 `gaze.gif`、摸头、拎起和落地的 `touch.gif`、`rain.gif`、`wind.gif`、`sunny.gif`、单宠追球 `snow.gif` 和双宠对战 `snow-duel.gif`。可替换目标宠物 ID。
  - Motion Lab 用 `swift run PawHerd --preview-action climb-left-up antigravity /tmp/climb.gif` 从当前构建的 `Catalog.all` 或 `CustomAppSprites.all` 按 ID 导出循环 GIF。默认从左至右为瘦身、正常、圆润，可在路径后追加 `skinny`、`normal` 或 `chubby` 单独查看。动作支持 `walk`、`hang`、`held`、`climb-{left,right}-{up,down}`。预览默认按每帧 120 ms 原地循环播放，桌面移动速度由物理系统决定。部分角色的正常和圆润体型共用原图。
  - `--debug-rig` 仅用于侧墙动作，标出靠墙侧的肩肘手（青色）、胯膝脚（橙色）和手脚的循环轨迹。`--once` 导出单次播放，`--frame-ms 120,80,120,280` 为四帧示例，按播放顺序每帧一个时长，取 20 至 655350 ms 的 10 ms 整数倍。两项时序参数仅影响导出的 GIF。桌面拎起由 `MotionTiming` 按每帧 90 ms 循环取帧。
  - `--validate-motion all` 检查当前构建注册的全部角色、三种体型和上述七种动作的默认姿态。可将 `all` 换成 `climb` 或单个动作，末尾可指定宠物 ID。检查空帧、画布与色板；攀爬另检查靠墙侧肢体可达距离、手脚间距、关节落点、肢体与眼口像素重叠、相邻帧和首尾帧的接触点纵向跳变及躯干偏移。异常时报告从 1 开始的帧号并以非零码退出。描边接缝、手脚触墙质感和过渡仍需目检。
  - `--preview-genes <file.png>` 生成通用软件宠物放大图及与 Coding Agent 同屏的 `1:1` 对比图。
  - `--preview-motion <dir>` 输出姿态抽样表 `motion-qa.png` 和四张侧墙逐帧图。当前 [runPreviewMotion](../../Sources/PawHerd/CLI/PreviewCommands.swift) 使用固定名单，绘制 `sprite.normal`。新增角色须确认实际入图。改动体型、锚点或动作约束时，用测试或补充离屏预览覆盖受影响的 `skinny` / `chubby` 变体，检查抬手遮脸、肩胯断线与贴墙距离。

---

## 4. 模块 4：统一慢节奏偶遇、图鉴收养与手动出行上限（已实现）

- **核心文件**：`Domain/PetRosterStore.swift`、`UI/PetDexViewController.swift`、`UI/SettingsWindow.swift`、`UI/MainWindow.swift`、`Rendering/*`、`App/main.swift`
- **统一初始伙伴 + 系统预置宠物偶遇**：首次启动随机初始化 1 只初始伙伴；被动偶遇只从 `Catalog.all` 的 Coding Agent 与 `CustomAppSprites.all` 的精选 App 宠物中触发，遵循 10 分钟活跃门槛 / 新会话写入与 2 小时触发间隔。初始伙伴收录当天最多触发 3 只，次日累计最多触发到 5 只，之后每天最多触发 1 只；Wild 队列最多保留 3 只，8 小时后过期。未登记通用软件的动态识别与基因拼装偶遇暂时停用。
- **桌面小木屋 `[!]` 提示（无探头占位）**：小木屋右上角跳动金色像素 `[!]` 徽章，点击直接跳转图鉴「偶遇」页执行「收养 / 跳过」（跳过仅代表本次跳过，该系统预置宠物冷却 48 小时后继续活跃仍可再次偶遇）。
- **手动出行上限**：设置页提供从 **1 只到无限**的滑块，默认 **5 只**，另有野生偶遇提示开关。达到有限上限时，提示用户手动安排宠物居家，空出名额后再出行。
- **纯本地 `#if DEBUG` 菜单**：仅 Debug 构建在菜单栏右键系统菜单的「Debug 调试」子菜单提供随机偶遇、一键偶遇全部系统预置宠物、+1 活跃日升级与重置名册工具，Release 构建彻底编译剔除。
