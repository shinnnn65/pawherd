# PawHerd 文档总览与真相源索引

> status: active

本页索引列出架构约定、已实现规范、产品决策和任务计划。

## 分类导航

| 类别 | 文档 | 状态 | AI 读取原则 |
| :--- | :--- | :--- | :--- |
| **工程规范** | [`AGENTS.md`](../AGENTS.md) | `active` | 最高约束：零三方依赖、只读隐私、脱敏、变更影响护栏与验证命令 |
| **架构约定** | [`architecture.md`](./architecture.md) | `active` | 7 层源码域划分、三端渲染契约（`PetRenderSnapshot`）、扩展示例清单 |
| **真相源 Spec** | [`specs/pet-interactions.md`](./specs/pet-interactions.md) | `active` | 仅记录当前代码**已落地**的桌面互动、姿态、粒子与行为权重 |
| **真相源 Spec** | [`specs/desktop-weather.md`](./specs/desktop-weather.md) | `active` | 桌面天气粒子、积累位置、增长与生命周期 |
| **真相源 Spec** | [`specs/modular-pets.md`](./specs/modular-pets.md) | `active` | 仅记录当前代码**已落地**的零权限追踪、性格原型与 16-bit 4 层像素系统 |
| **美术规范** | [`specs/art-style.md`](./specs/art-style.md) | `active` | 16-bit 画风、皮肤融合式身份设计、可实施验收门槛、Prompt 模板与导入工作流 |
| **发版规范** | [`release-process.md`](./release-process.md) | `active` | 版本号同步、签名打包与脱敏自查流程 |
| **产品决策** | [`decisions/growth-and-encounter.md`](./decisions/growth-and-encounter.md) | `decided` | 初始伙伴、活跃日成长、慢节奏偶遇与出行上限 |
| **全局主题** | [`specs/world-themes.md`](./specs/world-themes.md) | `active` | 圣诞小屋、桌面外景与室内家具布局底座 |
| **计划路线** | [`plans/roadmap.md`](./plans/roadmap.md) | `active` | 已完成里程碑、可并行工程与远期预留 |
| **任务拆分** | [`plans/tasks.md`](./plans/tasks.md) | `active` | 当前可执行项和已完成事项 |
| **预留归档** | [`archive/ai-pet-director-spec.md`](./archive/ai-pet-director-spec.md) | `archived` | 远期 AI 导演层与 Apple Foundation Models 预研草案，当前不实现 |
