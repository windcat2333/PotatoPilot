# Brotato 本地数据库交叉核验报告

日期：2026-12-15（Asia/Shanghai）｜数据库：D:\game\brotato_tools\brotato.db

## 一、数据源

- Wiki：brotato.wiki.spellsandguns.com 的 MediaWiki API，2026-12-15 快照。主命名空间共 519 个内容页：道具 288、武器 96、角色 75、敌人 38、属性说明 22。每条的 pageid、revid、url 已存入数据库。
- 游戏：D:\steam\steamapps\common\Brotato\Brotato.pck（281,847,328 bytes）解析出的资源数据与 translations.zh.translation。游戏设置 version 1.2.0.6；翻译对 1,790 条。

## 二、匹配与核验口径

1. 名称匹配：先把英文名去标点小写后对齐；中文名来自本机游戏翻译。普通同名之外，只接受有数值/文本证据的同物异名（下面列出），不因数量相同猜配。
2. 道具（235 条已关联 = 228 精确 + 7 别名）：比 Wiki 的 Tier 与游戏 tier（预期 Wiki Tier = 游戏 tier + 1）和 Price 与游戏 value。价格 235/235 一致；tier 234/235 成立，唯一例外 Tumor。
3. 武器（95 条已关联 = 90 精确 + 5 别名）：按 4 个等级档逐档比 6 项游戏 stats：damage、max_range、knockback、crit_damage、crit_chance、lifesteal。317/317 个等级档的六项数值全部一致；0 失败。Wiki 的 Lifesteal 百分数按 /100 换算为小数；DPS 是 Wiki 的派生计算值、Attack Speed 与游戏 cooldown 不是同一量纲，二者未直接比较。
4. 角色（74 条已关联 = 73 精确 + 1 别名）：只做了名称对齐，没有自动逐项比对全部效果文本（数据库 checks 里明确写 仅名称匹配）。
5. 未匹配：115 条 match_type=none；另有 2 条 game_only。所有 521 条不论来源都可通过同一接口查，不会把仅 Wiki 的内容冒充成已核验。

### 已确认的 13 个同物异名（alias）

- 道具 7：Resting Goldfish → item_goldfish_used；Regeneration Potion → item_potion；Incendiary Turret → item_turret_flame；Medical Turret → item_turret_healing；Laser Turret → item_turret_laser；Explosive Turret → item_turret_rocket；Will-o'-Wisp → item_will_o_the_wisp。
- 武器 5：Dagger → Thief Dagger；Hiking Stick → Hiking Pole；Molotov → Molotov Cocktail；Plasma Sledgehammer → Plasma Sledge；Fighting Stick → Quarterstaff。
- 角色 1：One Arm → One Armed。
- 依据：tier/price 对上、所在等级伤害与射程等数值逐档对上或效果文本 key 对应；5 个武器别名四档伤害/暴击/射程/击退一致；One Armed 去连字符同名。没有可信 Wiki 页的 Brass Knuckles 未强配 Cactus Mace（该页是损坏页）；Builder's Turret 4 条分层数据未强配。

## 三、数量总账（数据库 521 条）

| 类别 | 条目 | 精确 | 同物异名 | 仅 Wiki | 仅游戏 | Wiki坏页 | 部分不一致 |
|---|---:|---:|---:|---:|---:|---:|---:|
| 道具 item | 289 | 228 | 7 | 52 | 1 | 1 | 1 |
| 武器 weapon | 97 | 90 | 5 | 0 | 1 | 1 | 0 |
| 角色 character | 75 | 73 | 1 | 0 | 0 | 1 | 0 |
| 敌人 enemy | 38 | 0 | 0 | 38 | 0 | 0 | 0 |
| 属性说明 stat | 22 | 0 | 0 | 22 | 0 | 0 | 0 |
| 合计 | 521 | 391 | 13 | 112 | 2 | 3 | 1 |

verification 状态：verified 390（其中 道具227 + 武器90 = 317 条有数值核验；另有 角色73 只名称匹配）；alias_verified 13（道具7+武器5 有数值核验，角色1 只名称匹配）；wiki_only 112；wiki_broken 3；partial 1；game_only 2。
所有检查都通过的已关联道具/武器 = 234 道具（227 exact verified + 7 alias）+ 95 武器（90 exact verified + 5 alias）= 329 条。

## 四、例外与未匹配名单

- 部分不一致（1）：item:tumor（肿瘤）。Wiki 原文 Tier 0 / Price 1 / Limit 0 / Stats 空，游戏 tier=0、value=1。价格一致，tier 不满足其他道具的 +1 规律（它是 1.2.0.0 新增）。数据库保留原值并标记 partial。
- Wiki 页面损坏（3）：item:slasher（斩击者）、weapon:cactus-mace、character:brave。Wiki 模板关键字段只是 “Item/Weapon/Character name not found”，不可当数据。
- 仅游戏（2）：item:game-builderturret（Builder's Turret / 建造者的炮塔，游戏 4 个 tier 记录）、weapon:game-brassknuckles（Brass Knuckles / 黄铜指虎）。Wiki 快照无对应普通页。
- 仅 Wiki（112）：道具 52、敌人 38、属性说明 22。多数像新 DLC/新版本内容或尚未装机；未做猜测性匹配。注意 60 条（敌人+属性说明）是整个类别只有 Wiki 侧数据，不代表游戏里不存在。

## 五、数据库与复现

- D:\game\brotato_tools\brotato.db：entries 表 521 行，含 payload_json 原文；meta 记录 built_at=2026-12-15T18:10:32+08:00、来源和口径。
- D:\game\brotato_tools\brotato_db_build.py：从 wiki_parsed.json、game_extracted.json、translation_pairs.json 重建。
- D:\game\brotato_tools\brotato_query.py：即时查询入口，纯读本地库，无需联网。
- D:\game\brotato_tools\crosscheck_summary.json：总计统计。

示例：python brotato_query.py 酸液 --full 可看到 Tier Wiki 2 → 游戏 1、Price 65 → 65、+8 Max HP / -2 % Dodge / -2 Knockback，以及 checks 两条 match true。

限制：Wiki 是 12-15 快照；游戏内实时文本只作为对照，不是在线 API。角色效果、敌人资料未逐项数值对比。stat 页是长篇说明而非数值表。