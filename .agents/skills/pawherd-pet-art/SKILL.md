---
name: pawherd-pet-art
description: Design, import and visually verify dedicated PawHerd software pet artwork. Skip for shared motion, physics and playback changes.
---

# 专属软件宠物美术

按[工程约定](../../../AGENTS.md)确认专属设计范围和目标仓库。按现有材料选择起点，已有定稿从转码开始，已有精灵从相关的网格检查或验收开始。

## 从软件身份设计

按[美术规范 §1–2、§5](../../../docs/specs/art-style.md)核实软件名、bundle ID、主辅色、核心母题、五官模式与身份融入方式。用生图工具制作概念稿，目检后选取完整、无遮挡的正面中立站姿。按规范 §4 检查可实施性，至少两个独立线索体现身份，避免胸腹 Logo 贴纸。明确手脚与鳍、翼、尾的归属。

## 从定稿转码

在公开仓库根目录运行，替换图片路径和名称。固定五官可加 `--fixed-faces sample`。

```sh
swift scripts/import_pet_sprite.swift /tmp/concept.png --names sample \
  --height 46 --colors 10 --out-swift /tmp/imported_sprites.swift \
  --preview-dir /tmp/pawherd-import-qa
```

按[美术规范 §3](../../../docs/specs/art-style.md)对照原稿目检 `standing` 和 `without-arms` 图。修正杂点、眼口标记、残臂、断开的躯干描边或误删的纹理。保留原稿比例与色区。紧凑双足可用 `CompactPetLayout`，有遮挡的活动部件用 `LayeredPetArtwork` 标注图层与转轴，补全遮挡区。

## 接入与验收

- 已公开的基础角色沿原注册路径维护。新增官方 App 角色按内容仓库的 `docs/content.md` 注册到 `OfficialContent.additionalPets`。公开预览、分类和测试中禁止硬编码私有角色信息。
- 基础版按工程约定跑测试和动作预览。官方角色用联合构建验收。先核对预览是否包含目标角色与体型，详见[动作预览范围](../../../docs/specs/modular-pets.md)。
- 对照常规体型 Claude，在相同显示比例检查像素颗粒、描边、明暗与五官。检查站立、行走、双侧攀爬、交替悬挂、拎起时的关节、遮挡、裁切及眨眼残点。复核桌面 1:1、图鉴与小屋尺寸，修正问题后提交用户做视觉验收。
