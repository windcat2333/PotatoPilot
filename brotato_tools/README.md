# Brotato 本地查询数据库

建库时间：2026-12-15（Asia/Shanghai）｜主库：D:\game\brotato_tools\brotato.db｜521 条

这是一个只读、离线、毫秒级的中英文查询库：把 Brotato Wiki（brotato.wiki.spellsandguns.com）的 519 个条目，和本机游戏 1.2.0.6 的 Packed 数据/中文翻译对照合并后，用 SQLite 提供即时查询。不需要联网。

## 马上查

在 PowerShell 里：

    cd D:\game\brotato_tools
    python brotato_query.py 酸液
    python brotato_query.py 酸液 --full
    python brotato_query.py 炮塔 --limit 5
    python brotato_query.py Anchor --kind weapon
    python brotato_query.py 攻击速度 --kind stat
    python brotato_query.py --stats

输出示例（默认摘要）：

    酸液 / Acid · 道具 · 游戏 tier 1 · 65 金 · 已核验
       +8 Max HP · -2 % Dodge · -2 Knockback
       https://brotato.wiki.spellsandguns.com/wiki/Acid  [item:acid]

常用参数：

- 查询词：中文名、英文名、slug（如 item:acid），或关键词。默认返回最相关的 8 条；名称精确命中排最前，名称包含查询词的也保留，纯正文提到的噪音不混入。
- --kind item|weapon|character|enemy|stat：按类别过滤（也可用中文 道具/武器/角色/敌人）。
- --tier N：按游戏内 0-based tier 过滤。
- --limit N：调整结果数。
- --full：打印完整 Wiki 字段、核验明细、游戏原始数据（首次选物品看全属性时用）。
- --json：机器可读 JSON（含完整 payload），方便别的脚本使用。
- --stats：查看 521 条的分类/核验统计。
- --list --kind item --limit 30：列名字；--random：随机抽一条。

从 Python 里直接调用（不启动子进程）：

    import sys; sys.path.insert(0, r'D:\game\brotato_tools')
    from brotato_query import search_entries, get_payload
    hits = search_entries('酸液', limit=3)   # [(row_dict, score), ...]
    payload = get_payload(hits[0][0]['slug'])  # wiki 字段 + game 原始数据 + checks

## 数据内容

总 521 条：道具 289、武器 97、角色 75、敌人 38、属性说明 22。

- 条目表 entries：slug / kind / name_en / name_zh / aliases / game_tier / wiki_tier / price / wiki_url / pageid / revid / match_type / verification / summary / search_text / payload_json。
- payload_json 里是完整内容：wiki 的 title、pageid、revid、url、summary、text、fields；game 的原始提取记录；checks 核验结果；notes 说明。
- 名称都支持中英文（name_zh 来自本机游戏翻译文件）。中文关键词（如 炮塔、暴击、攻速）可搜到相关条目。
- 索引：kind、name_en、name_zh；search_text 存小写检索文本。

## 核验状态怎么看

数据不是把 Wiki 抄进来就算：按普通名 + 已确认的同物异名合并后，逐项对过游戏文件里的数值。

- verified / alias_verified：数值核验通过（道具：tier 关系和价格；武器：逐档 6 个数值）；已列在同物异名里的别名也通过了同样的检查。对 character，这两类只表示名称已对齐，不等于逐项效果文本全核。
- partial：只有 1 条道具 Tumor——价格一致，Wiki 把 Tier 写成 0，而游戏 tier 也是 0（其他道具的 Wiki Tier 都比游戏 tier 大 1）。原页已保留。
- wiki_only：Wiki 有页面但本机游戏数据没匹配（可能是新版本、DLC、未安装内容或命名差异），不硬配。其中 60 条是整个 敌人/属性说明 类别（没有做游戏侧提取）。
- game_only：游戏里有、Wiki 快照没有对应页面（Builder's Turret、Brass Knuckles）。
- wiki_broken：Wiki 页面模板坏了（Slasher、Cactus Mace、Brave），不采信其字段。

完整交叉核验数字、例外和口径见同目录 CROSSCHECK_REPORT.md；机器可读总数字典是 crosscheck_summary.json。

## 文件

- brotato.db —— 主库（4,882,432 bytes，SQLite）。
- brotato_query.py —— 即时查询 CLI（纯标准库，只读打开数据库）。
- brotato_db_build.py —— 建库脚本；输入 wiki_parsed.json、game_extracted.json、translation_pairs.json。
- CROSSCHECK_REPORT.md —— 详细交叉核验报告。
- crosscheck_summary.json —— 汇总计数。
- wiki_parsed.json、wiki_pages.json、game_extracted.json、translation_pairs.json —— 抓取/解析的中间数据，便于重建。

重建（会覆盖 brotato.db）：

    cd D:\game\brotato_tools
    python brotato_db_build.py

数据来源：https://brotato.wiki.spellsandguns.com/api.php（2026-12-15 快照，逐页 pageid/revid 存于 entries） + 本机 D:\steam\steamapps\common\Brotato\Brotato.pck（settings version 1.2.0.6）。