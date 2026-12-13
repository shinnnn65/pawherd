# PawHerd AI 驱动宠物自主行为方案（预留归档）

> status: archived（暂不实现；仅作未来可选 AI 层的预留方案，离线底座先完整跑顺）

## 定位与原则

- **不做聊天框**：AI 的职责是作为每只宠物的「自主大脑（导演层）」，驱动宠物的性格、行为意图与短台词表达。
- **慢大脑 + 快身体**：本地 Swift / AppKit 引擎负责 4–60Hz 实时物理、动作帧、寻路与渲染；AI 仅在低频节点输出结构化 JSON 指令，绝不逐帧调用。
- **离线优先与零隐私外泄**：不开 AI 时 100% 依赖本地性格原型与离线台词库完整运行；开启 AI 时仅传 App 名称、系统分类、性格、时间段、天气等脱敏状态，严禁上传对话正文、代码内容、窗口标题或本地路径。

---

## 三层驱动机制

### 1. 出生灵魂卡（`PetSoul`，每只宠物加入图鉴时调用 1 次）

新宠物加入图鉴时，基于 `App 名称 + LSApplicationCategoryType` 生成一张灵魂卡并缓存到本地 JSON。
- `personality`：性格原型标签（如社交达人、流量网红、精神小伙、干饭吃货、卷王极客、佛系乐手、摸鱼社恐）
- `behaviorWeights`：映射到 `PetBehavior` 的 7 项行为权重（`walk / nap / jump / stretch / lookAround / edgeLeap / work`）、移动速度倍率、社交贴贴倾向、摸头耐心值
- `visualGene`：推荐头饰、五官表情、随身小挂件
- `voicePack`：按场景分类的短台词池（上线、发呆、饿了、被摸头、被连戳、雨雪吐槽、碰面打招呼，每句 ≤12 字）

### 2. 情境意图心跳（事件触发 + 冷却节流）
每 15–30 分钟或遇到关键事件（天气切换、单一软件连续活跃超 1 小时、宠物升级、房间相遇）触发一次轻量决策，输出极简指令：

```json
{
  "mood": "excited",
  "intent": "approach_pet",
  "target": "meituan",
  "action": "jump_spin",
  "particle": "star",
  "line": "探店搭子走起✨"
}
```

### 3. 房间微型小剧场（多宠物互动）
在宠物空间内低频触发（如每小时 1–2 次），一次性生成 2–3 步双人动作与气泡脚本，交由本地房间动画依次演绎。

---

## 本地引擎预留的动作原语（Action Primitives）

离线底座开发时即统一通过以下原语驱动行为，未来接入 AI 可无缝对接、零返工：

- **位移意图**：`wander`、`approach(petID)`、`avoid(petID)`、`goToSpot(window | bowl | rug | door)`
- **动作姿态**：`nap`、`jumpSpin`、`climbEdge`、`stretch`、`faint`
- **表情反馈**：`say(text)`（≤12 字）+ `emit(heart | star | anger | sweat | zzz)`

---

## 模型后端分级（未来可选开启）

1. **Tier 0（默认离线）**：内置 7 套性格原型权重 + 本地台词库，零网络请求。
2. **Tier 1（本地免费模型，推荐）**：macOS 26+ 原生端侧模型 Apple `FoundationModels`（`SystemLanguageModel` 结构化输出，仅在用户主动点「认识一下」或开启开关后异步调用，超时或不可用时自动回退本地模板；附：成长纪念、双宠小插曲），或本机 Ollama / MLX（3B–8B 小模型）。
3. **Tier 2（云端轻量模型 BYOK）**：用户自填 API Key，直连 Flash / Mini / Haiku 级快模型，不经第三方中转。
