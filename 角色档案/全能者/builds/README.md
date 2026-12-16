# 全能者 Build 参考库（10 套）

面向后续代码与模型调用的流派参考文件。每套一份 JSON，包含**武器递进序列、终局配装、属性优先级、道具优先级、避坑道具、商店规则与来源**。按需求暂不计算材料费用（道具的 `price` 与 `tier` 仍保留在数据里，供后续经济模块使用）。

> 本目录是静态参考资料，不会改变 Mod 运行时读取的 `mods-unpacked/Local-PotatoPilot/builds/well_rounded.json`。接入模型/商店决策时再按 `routes` / `synergies` / 道具评级转换。

## 一览

| # | 文件 | 流派 | 定位 | 终局武器（目标 4 级） | 套装 | 主属性 | 难度 |
|---|---|---|---|---|---|---|---|
| 01 | [01_ranged_gun_smg.json](01_ranged_gun_smg.json) | 枪械弹幕（SMG 连射） | 远程·枪械 | 4×冲锋枪 + 2×双管霰弹枪（可选激光枪） | 枪械 6（+50 范围） | 远程伤害、攻速、吸血、前期收获 | 容易 |
| 02 | [02_melee_stick_swarm.json](02_melee_stick_swarm.json) | 六树枝·原始叠伤 | 近战·原始 | 6×树枝（每根 62 基础伤害） | 原始 6（+15 最大生命） | 攻速、近战伤害 | 中等（看商店同款） |
| 03 | [03_melee_ethereal_ghost.json](03_melee_ethereal_ghost.json) | 虚灵成长（幽魂三件套） | 近战为主·虚灵 | 2×幽魂斧 + 2×幽魂燧石 + 2×幽魂节杖 | 虚灵 6（+30% 闪避，-5 护甲） | 攻速、近战、闪避、最大生命 | 中等 |
| 04 | [04_elemental_burn.json](04_elemental_burn.json) | 燃烧扩散（魔杖/火把/喷火器） | 元素·燃烧 | 2×喷火器 + 2×冰锥 + 2×魔杖（或 2×雷剑/火球） | 火焰 6（+5 元素） | 元素伤害、攻速、吸血 | 中等 |
| 05 | [05_engineering_turret.json](05_engineering_turret.json) | 工程炮塔（扳手 + 部署物） | 工程·工具 | 4×扳手 + 战锤 + 电锯（或 6×扳手） | 工具 6（+5 工程） | 工程、护甲、生命再生、最大生命 | 容易 |
| 06 | [06_explosive_aoe.json](06_explosive_aoe.json) | 爆炸轰炸（榴弹/火箭/火球） | 远程·爆炸 | 2×榴弹发射器 + 2×火箭筒 + 2×火球 | 爆炸 6（+25% 范围）、重型 4（+15% 伤害） | 远程伤害、攻速、最大生命/护甲 | 中等 |
| 07 | [07_precise_shuriken.json](07_precise_shuriken.json) | 手里剑暴击流（精准弹射） | 远程·精准 | 6×手里剑（暴击 45%，弹射 4 次） | 精准 6（+15% 暴击率） | **近战伤害**、暴击率、攻速 | 中等（属性易喂错） |
| 08 | [08_melee_medieval_blade.json](08_melee_medieval_blade.json) | 剑与中世纪（剑/尖刺盾/雷剑） | 近战·剑/中世纪 | 2×剑 + 2×斩首剑 + 2×尖刺盾 | 刀刃 4（+3 近战/+3% 吸血）、中世纪 6（+3 护甲/+6% 闪避） | 近战伤害、攻速、护甲、吸血 | 容易 |
| 09 | [09_support_harvest_sickle.json](09_support_harvest_sickle.json) | 收获镰刀（辅助经济流） | 近战·辅助 | 4×镰刀 + 2×琉特琴（或电击枪/修枝剪刀） | 辅助 6（+25 收获）、音乐 2（+5 幸运） | 收获、近战伤害、攻速 | 中等（前期清怪弱） |
| 10 | [10_unarmed_fist.json](10_unarmed_fist.json) | 徒手连击（拳/强拳/利爪） | 近战·徒手 | 4×拳 + 2×强拳（4 级拳 64 伤/0.03 秒） | 徒手 6（+15% 闪避）、爆炸 2（+5% 爆炸范围） | 近战伤害、攻速、闪避、暴击 | 中等（手短怕远程） |

## 全能者（Well Rounded）基准

- 角色加成（数据库 `character_well_rounded` 确认）：**+5 最大生命、+5% 速度、+8 收获**，无任何负面词条。
- 数据口径：本机 Brotato 1.2.0.6 对应的 `brotato_tools/brotato.db`。武器/道具的 `id`、中文名、品质 `tier`（1–4）、`price` 与效果 `stats` 均由数据库自动回填，生成时逐条校验 `id` 存在性。
- 套装加成表来自 Brotato Wiki / JustGameGuides 的 17 类表（已写入各文件 `sets[].ladder`）。游戏内部 `set_fire` 对应 Wiki 的 **Elemental** 套装。
- 未考虑材料费用与刷新花费；各文件内的 `shop_rules` 只是玩法层面的购买/刷新时机建议。

## 文件结构（`schema_version: 1`）

完整约束见 [schema.json](schema.json)。核心字段：

| 字段 | 含义 |
|---|---|
| `id` / `name` / `archetype` / `tags` / `difficulty` | 构筑标识、名称、主类型（ranged/melee/elemental/engineering/hybrid）、标签、上手难度 |
| `summary` / `core_idea` | 一句话构筑概括 + 机制说明（为什么这些武器/道具成立） |
| `stat_priorities[]` | 属性优先级：`stat` 使用游戏内键名（如 `stat_ranged_damage`），含 `priority`、`phase`、`target`、`note`；`stat_notes` 可列出“不要主动堆”的属性 |
| `sets[]` | 目标武器套装：`set`、`target_count`、`bonus_at_target`、`ladder` |
| `weapon_progression[]` | 分阶段武器递进：`phase`、`weapons[{id, zh, tier, count, role, note}]`、`note` |
| `final_loadout[]` | 终局 6 格目标：含 `id`、`tier`、`count`、`role`，以及对应阶级的 `tier_stats`（伤害/冷却/缩放/价格）与 `sets` |
| `variants[]` | 备选变体：替换哪些武器与适用情境（如雷剑需要先赢一局 Mage 解锁） |
| `item_priorities[]` | 道具分档（`S`/`A`/`B`）：`id`、`zh`、`tier`、`price`、`stats`（数据库原文）、`why`（选择理由） |
| `avoid_items[]` | 应避开或慎拿的道具与原因（已与推荐列表互斥） |
| `shop_rules[]` | 各阶段商店/刷新/合成策略 |
| `sources[]` | 攻略、Wiki 与 Botato 参考来源（本地文件来源使用绝对路径） |

## 使用与后续接入提示

1. **模型/决策提示**：可把单份 JSON 直接作为结构化上下文（武器序列 + 道具优先级 + 避坑项）。若要接 `economy.gd` 的评分接口，需要把 `weapon_progression` 转成 `routes` 目标家族列表，把 `item_priorities` 的 S/A/B 转成 `ratings` 分值，并保留 `avoid_items` 的负分。
2. **属性键名**：`stat_priorities[].stat` 采用 Mod `economy.gd` 的 `STAT_KEYS`（`stat_melee_damage`、`stat_ranged_damage`、`stat_elemental_damage`、`stat_engineering`、`stat_harvesting` 等），可直接映射。
3. **特别提醒**：手里剑（07）是远程武器但吃 **近战伤害**（`stat_melee_damage`，缩放 0.25→0.5）；工程流（05）不要给 `stat_percent_damage` / `stat_attack_speed` 权重；树枝（02）只认同家族 `weapon_stick` 的叠伤，短木棍/刺棍/火把不算。
4. **解锁条件**：雷剑（`weapon_thunder_sword`）需先赢一局 Mage 才解锁；涉及雷剑/船长之剑/大镰的变体已在对应 `note` 中标注。部分 DLC 武器/道具（海军、音乐套装等）取决于账号内容。

## 来源总览

- Brotato Builds：Well Rounded、Engineer、Ghost、Mage、Farmer、Sickle 页面
- GamerJournalist：Best Build for Well Rounded
- MetaBrotato：Well Rounded Elemental Fury / Max Damage Potato Overload / Harvesting Machine、Artificer/Ranger/Multitasker 爆炸流、Shuriken/Sword 武器页
- Brotato Build：Burning Spread、Engineering Structures、Sickle Harvesting 指南
- Brotato Wiki（Weapon Classes、Thunder Sword、Harvesting、Sickle 等）与 JustGameGuides 套装表
- Botato（GitHub `boardengineer/botato`）：Well Rounded 计划（远程向、收获上限 40、无利息要花钱、拒绝错误伤害类型武器）与商店决策逻辑
- 本地：`brotato_tools/brotato.db`、`角色档案/全能者/构筑指南.md`、`角色档案/全能者/待研究问题.md`