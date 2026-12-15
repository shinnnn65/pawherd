---
name: pawherd-motion
description: Design, debug and validate shared PawHerd pixel-pet motions, playback timing, and climbing poses with Motion Lab. Use pawherd-pet-art for new character art.
---

# PawHerd 动作开发

按[工程约定](../../../AGENTS.md)处理通用动作与专属内容。先在同一宠物、体型和方向复现，再按表现定位。

- 动作目标和步幅查 `ClimbStep`。手脚长度、重心位移和接触点查 `PetRig`。接缝、描边查 `SpriteMotionArtwork`。分层图先求解再镜像和缩放，辅助线用 `ClimbPose.project` 对齐最终网格。
- 进入条件与打断查 `PetBehavior`、`PetWorld`。区分按距离推进的侧墙步态、按时间推进的行走，以及按抓取时间取帧的拎起动作。
- 设计分镜时明确支撑点、发力帧和收势。循环要检查末帧回首帧，单次动作检查结束姿态。先用预览调整节奏，桌面速度与状态切换另行验证。

## 在仓库根目录验收

```sh
swift run PawHerd --preview-action climb-left-up antigravity /tmp/pose.gif
swift run PawHerd --preview-action climb-left-up antigravity /tmp/rig.gif skinny --debug-rig
swift run PawHerd --validate-motion climb antigravity
swift run PawHerd --validate-motion all
```

替换为目标 ID 和动作。用[动作规范 §3](../../../docs/specs/modular-pets.md)核对参数与覆盖范围。按报告中的体型、方向和帧号对照普通图及辅助图，检查抬手遮脸、关节黑线、轮廓粗细和贴墙位置。用普通 GIF 给用户验收，必要时附辅助图。官方内容用联合构建的可执行文件运行同一组命令。
