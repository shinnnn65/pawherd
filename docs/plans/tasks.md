# PawHerd 当前任务清单（Task Breakdown）

> status: active

所有任务按「**可立即开干**」与「**等待成长决策拍板**」分组，方便人类或 Coding Agent 一次认领一个独立切片。

---

## A. 当前可执行（不依赖成长方案拍板）

### T1. 拆分 `Domain/Agents.swift` 为单一职责注册表 + 扫描器（中）
- **目标**：避免 `Agents.swift` 混装配置目录、等级曲线、运行时检测与本地文件扫描器。
- **改动范围**：`Domain/Agents.swift` → 拆出 `CatalogRegistry.swift` / `AgentScanner.swift` / `LevelCurve.swift`（保留兼容符号，测试无需大改）。
- **验收标准**：`swift test` 全绿；新增一只 Agent 只需声明式填写元数据结构体。

### T2. 通用宠物独立衣物图层调研与设计确认（中，需先过图确认）
- **目标**：复用已验证的 `withoutArms` + `limbFill/limbShadow` 机制，为通用软件宠物设计 2–3 套不挑配色的纯代码模块化服饰（如背带裤、连帽卫衣、领巾）。
- **前置门禁**：按 `AGENTS.md` 第 5 条，先产出方案或 `--preview-genes` 样张给用户确认，再合入正式基因系统。
- **验收标准**：通过 `assertCleanFace`、`withoutArms` 宽平滑测试与 `--preview-motion` 全姿态目检。

### T3. 图鉴与宠物空间体验打磨（小–中）
- **目标**：优化 `UI/PetDexViewController.swift` 筛选/排序与统计说明，明确标注统计来源为本地会话与前台活跃（暂不强绑定最终升级公式）。
- **验收标准**：`--preview-ui` 浅色与深色截图完整通过目检，`swift test` 全绿。

---

## B. 已完成（模块 4 已拍板并落地）

### T4. 落地最终成长曲线与状态口径 ✅
### T5. 实现新软件与 Coding Agent 统一偶遇状态机与本地持久化档案 ✅
### T6. 实现手动桌面出行上限与 `#if DEBUG` 调试菜单 ✅
