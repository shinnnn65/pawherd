# PawHerd 研发路线图（Roadmap）

> status: active

本文件只记录模块级里程碑与状态归属，具体可认领开发任务见 [`tasks.md`](./tasks.md)。

---

## 1. 已完成里程碑（✅ Merged on `main`）

- **基础桌面物宠引擎 & Metal 2.5D 宠物空间**：多屏穿透物理、窗口边缘吸附/爬升、叠罗汉、VSync 自适应变频调度、2.5D 小木屋动态昼夜与天气。
- **模块 1 · 零权限使用追踪底座**：`AppUsageTracker` 前台切换 + 60s AFK 防挂机统计。
- **模块 2 · 离线性格原型引擎**：7 大桌面端性格原型 + 基于 `bundleID` 的 `±10%` 确定性微调。
- **模块 3 · 16-bit 模块化像素与衣物系统**：`42×48` 通用梨形底座、7 只 Coding Agent 16-bit 升级、连体衣/分色四肢运动融合、`--preview-motion` 姿态抽样与侧墙逐帧预览、桌面手掌抓取光标。
- **模块 4 · 统一慢节奏偶遇、图鉴收养与手动出行上限**：1 只初始伙伴、小木屋 `[!]` 徽章跳转、图鉴 Wild 队列、活跃日成长曲线（永不掉级）、设置页控制项与 `#if DEBUG` 调试菜单。
- **AI Coding 友好化底座**：真相源 / 架构约定 / 未定决策 / 计划任务分离，源码按 7 域分组与 `PetRenderSnapshot` 三端逻辑收口。

---

## 2. 可随时并行的工程演进（🟢 Unblocked）

- **通用独立衣物基因（`OutfitGene`）扩展**：在已有的 `withoutArms` + `limbFill/limbShadow` 引擎基础上为通用软件宠物增加可选服饰（如背带裤、连帽卫衣等），需先确认美术设计稿。
- **`Agents.swift` 职责进一步拆分 & 新手单测完善**：把 `Catalog` 声明与 `AgentScanner`、通用 App 工厂解耦，补充 `Updater` / `PetDexViewController` 轻量单测。
- **发版验证与安装包制作**：按 [`../release-process.md`](../release-process.md) 验证目标版本构建、性能基准（`--bench`）与 `.dmg` / `.zip` 产物。

---

## 3. 远期蓝图（🧭 Planned）

- **AI 导演层与通用互动底座**：[`./ai-pet-director.md`](./ai-pet-director.md)（先落地离线通用物理道具、动作原语、剧本播放器与多宠交互底座，再按需热插拔端侧/云端 AI 能力）。
