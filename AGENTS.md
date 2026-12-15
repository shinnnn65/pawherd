# PawHerd 工程约定

## 维护边界

1. 允许引入第三方库。Agent 按[依赖选型](docs/architecture.md)自主评估，用实际任务验证收益能覆盖引入和长期维护成本。保持公开版独立构建与脚本打包。
2. 只读扫描，禁止修改第三方文件或产生 SQLite `-wal` / `-shm`。只提取会话文件数、修改时间、数值型 token 计数等统计元数据。禁止保存、打印或上传正文、代码、本地路径和密钥。禁止遥测。仅用户手动检查更新或显式开启启动检查时可查询 GitHub Releases API。
3. MIT 开源。物理、状态机、着色器和像素美术独立原创，禁止复制或移植参考项目的代码与素材。新增灵感来源同步登记到中英文 README。
4. 公开仓库维护 v1.2.0 基础内容、系统集成、通用交互与动作（含基础关键帧）、渲染、内容接口与基础测试。新增官方角色、专属动作与素材、隐藏触发条件和未披露规则归私有内容仓库。公开测试和预览使用基础数据。代码、文档、截图、产物与提交说明均须排除私有内容、内部工具名、内网域名、真实用户名和专有仓库名。
5. 优先复用通用机制。逐宠定制美术、动作帧或代码分支前，说明范围与做法并取得用户同意。未定产品规则由用户拍板。已授权的工程实现、验证和文档同步自主完成。

## 按改动查阅

只读相关章节。完整索引见 [文档目录](docs/README.md)，计划与归档不代表已实现行为。

- 通用动作开发与验收用[动作技能](.agents/skills/pawherd-motion/SKILL.md)。体型、衣物查 [模块化宠物 §3](docs/specs/modular-pets.md)，触发与状态查 [宠物互动](docs/specs/pet-interactions.md)。专属角色设计与转码使用 [美术技能](.agents/skills/pawherd-pet-art/SKILL.md)。
- 跨模块或桌面显示契约查 [架构与变更地图](docs/architecture.md)。新增共享显示字段由 `PetRenderSnapshot` 统一提供，检查三端调用方。仅改动作帧时从精灵生成和播放路径入手。
- 成长与偶遇查 [已定规则](docs/decisions/growth-and-encounter.md)。官方联合构建与发布查 [发版流程](docs/release-process.md)。

## 按影响验证

- 文档与指令核对链接、命令及实现，检查差异和脱敏。代码改动运行 `swift test`，打包用 `./scripts/build.sh`，发布按发版流程验收。
- 视觉改动先用对应 `--preview*` 离屏生成并目检，再交用户验收。禁止截取真实桌面。精灵改动运行 `swift run PawHerd --preview-motion /tmp/pawherd-qa`，检查无臂躯干、肢体配色和动作衔接。基因改动另查 `--preview-genes`。
