#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""即时查询 Brotato 本地数据库。

用法（在本目录）:
  python brotato_query.py 酸液
  python brotato_query.py "attack speed" --kind item
  python brotato_query.py 炮塔 --limit 10
  python brotato_query.py item:acid --full
  python brotato_query.py --stats
也可从别的目录用绝对路径运行，DB 始终取脚本旁边的 brotato.db。
"""
from __future__ import annotations

import argparse
import json
import random
import re
import sqlite3
import sys
from pathlib import Path

DB_PATH = Path(__file__).resolve().with_name("brotato.db")
KIND_ZH = {"item": "道具", "weapon": "武器", "character": "角色", "enemy": "敌人", "stat": "属性说明"}
VERIFY_ZH = {
    "verified": "已核验",
    "alias_verified": "已核验(同物异名)",
    "partial": "部分不一致",
    "name_only": "仅名称匹配",
    "wiki_only": "仅 Wiki",
    "game_only": "仅游戏",
    "wiki_broken": "Wiki 页面损坏",
}
# 中文常用属性词 -> 英文检索同义词 (Wiki 正文是英文)
ZH_SYN = {
    "暴击": "crit", "暴击率": "crit", "攻速": "attack speed", "攻击速度": "attack speed",
    "生命": "hp", "血量": "max hp", "回血": "hp regeneration", "恢复": "regeneration",
    "护甲": "armor", "闪避": "dodge", "吸血": "lifesteal", "击退": "knockback",
    "伤害": "damage", "射程": "range", "范围": "range", "元素": "elemental",
    "工程": "engineering", "炮塔": "turret", "召唤": "spawn", "宠物": "pet",
    "移速": "speed", "幸运": "luck", "收获": "harvesting", "冷却": "cooldown",
}


def connect():
    con = sqlite3.connect("file:" + str(DB_PATH) + "?mode=ro", uri=True)
    con.row_factory = sqlite3.Row
    return con


def norm(s):
    return re.sub(r"[^a-z0-9]", "", str(s).lower())


def _row_brief(r):
    return {
        "slug": r["slug"], "kind": r["kind"], "name_en": r["name_en"], "name_zh": r["name_zh"],
        "game_tier": r["game_tier"], "wiki_tier": r["wiki_tier"], "price": r["price"],
        "match_type": r["match_type"], "verification": r["verification"], "wiki_url": r["wiki_url"],
    }


def search_entries(q, kind=None, tier=None, limit=8):
    """Return [(row_dict, score)] for a name/keyword query. Pure local, milliseconds."""
    con = connect()
    sql = "SELECT rowid AS _rid, slug, kind, name_en, name_zh, aliases, game_tier, wiki_tier, price, match_type, verification, summary, wiki_url, search_text FROM entries"
    where = []; args = []
    if kind:
        if kind in KIND_ZH: kind = {"道具": "item", "武器": "weapon", "角色": "character", "敌人": "enemy"}.get(kind, kind)
        where.append("kind = ?"); args.append(kind)
    if tier is not None:
        where.append("game_tier = ?"); args.append(tier)
    if where: sql += " WHERE " + " AND ".join(where)
    rows = con.execute(sql, args).fetchall()
    con.close()

    q0 = str(q).strip()
    if not q0: return []
    ql = q0.casefold(); qn = norm(q0)
    terms = [t for t in ql.split() if t]
    alt = ZH_SYN.get(q0) or ZH_SYN.get(q0.replace(" ", ""))
    out = []
    for r in rows:
        ne = (r["name_en"] or "").casefold(); nz = (r["name_zh"] or "").casefold()
        an = (r["aliases"] or "").casefold(); hay = (r["search_text"] or "")
        sl = (r["slug"] or "").casefold(); nn_e = norm(ne); nn_z = norm(nz); nn_a = norm(an)
        score = 0
        if ql == ne or ql == nz or qn and (qn == nn_e or qn == nn_z or qn == nn_a or qn == norm(sl)):
            score = 1000
        elif ql and (ql in ne or ql in nz or ql in an):
            score = 700 - min(100, len(ne))
        elif len(terms) > 1 and all(t in hay for t in terms):
            score = 300
        elif ql in hay:
            score = 200
        elif alt and alt.casefold() in hay:
            score = 100
        if score:
            out.append((dict(r), score))
    out.sort(key=lambda x: (-x[1], x[0]["kind"] != "item", len(x[0]["name_en"] or ""), x[0]["name_en"] or ""))
    # 有名称级命中时，只保留名称级命中（精确 + 名称包含），去掉正文顺带提到的噪音
    if out and out[0][1] >= 600:
        out = [x for x in out if x[1] >= 600]
    return out[:limit]


def get_payload(slug):
    con = connect()
    row = con.execute("SELECT payload_json FROM entries WHERE slug = ?", (slug,)).fetchone()
    con.close()
    if not row: raise KeyError(slug)
    return json.loads(row[0])


def _facts_preview(row_dict, maxlen=260):
    """A one-line readable fact snippet for search results."""
    try:
        p = get_payload(row_dict["slug"])
        f = (p.get("wiki") or {}).get("fields") or {}
        k = row_dict["kind"]
        if k == "item":
            x = " · ".join(f.get("stats") or [])
            return (x or (p.get("wiki") or {}).get("summary") or "")[:maxlen]
        if k == "weapon":
            t = f.get("weapon_table") or {}
            bits = []; ti = row_dict.get("game_tier")
            for lab in ("Damage", "Attack Speed", "Range"):
                if t.get(lab):
                    parts = t[lab][0].split(" / ")
                    v = parts[ti] if isinstance(ti, int) and ti < len(parts) else parts[-1]
                    bits.append(lab + ": " + v.strip())
            h = f.get("header_lines") or []
            return ((h[1] + " | ") if len(h) > 1 else "") + " · ".join(bits)[:maxlen]
        if k == "character":
            return " · ".join((f.get("stats") or [])[:4])[:maxlen]
        if k == "enemy":
            return " · ".join((f.get("stats") or [])[:4])[:maxlen]
        return (p.get("wiki") or {}).get("summary", "")[:maxlen]
    except Exception:
        return (row_dict.get("summary") or "")[:maxlen]


def _format_one(row_dict, idx=None):
    name = row_dict["name_en"] or ""
    zh = row_dict.get("name_zh") or ""
    kind = KIND_ZH.get(row_dict["kind"], row_dict["kind"])
    tag = ("[%d] " % idx) if idx is not None else ""
    tier = ("" if row_dict.get("game_tier") is None else " · 游戏 tier %s" % row_dict["game_tier"])
    price = ("" if row_dict.get("price") is None else " · %s 金" % row_dict["price"])
    st = VERIFY_ZH.get(row_dict.get("verification"), row_dict.get("verification") or "")
    return "%s%s / %s · %s%s%s · %s" % (tag, zh or "—", name, kind, tier, price, st)


def print_result(row_dict, full=False):
    print(_format_one(row_dict))
    print("   " + _facts_preview(row_dict))
    if full:
        p = get_payload(row_dict["slug"]); f = (p.get("wiki") or {}).get("fields") or {}
        print("    slug:", row_dict["slug"], "| match:", row_dict.get("match_type"), "| verification:", row_dict.get("verification"))
        if p.get("wiki"):
            print("    Wiki:", (p["wiki"].get("url") or ""), "| pageid", p["wiki"].get("pageid"), "| revid", p["wiki"].get("revid"))
            k = p["kind"]
            if k == "item":
                for line in f.get("stats", []): print("      •", line)
                print("      Tier: Wiki %s → 游戏 %s；Price: Wiki %s → 游戏 %s" % (f.get("tier"), row_dict.get("game_tier"), f.get("price"), row_dict.get("price")))
            elif k == "weapon":
                print("      " + " / ".join((f.get("header_lines") or [])[1:]))
                for lab, v in (f.get("weapon_table") or {}).items(): print("      • %s: %s" % (lab, v[0] if v else ""))
            elif k == "character":
                for line in f.get("stats", []): print("      •", line)
                print("      解锁:", f.get("unlocked_by"), "| 解锁物品:", f.get("unlocks"), "| 标签:", f.get("item_tags"))
            elif k == "enemy":
                for line in f.get("stats", []): print("      •", line)
                print("      最低危险度:", f.get("minimum_danger"), "| 奖励:", f.get("reward"))
            else:
                print("    " + (p["wiki"].get("summary") or ""))
            print("    Wiki摘要:", (p["wiki"].get("summary") or "")[:500])
            print("    完整Wiki正文:", (p["wiki"].get("text") or "")[:2000].replace("\n", " ⏎ "))
        if p.get("game"):
            print("    游戏数据: %d 条记录；name_key=%s" % (len(p["game"]), p["game"][0].get("name_key")))
            print("      " + json.dumps(p["game"][0], ensure_ascii=False)[:1600])
        if p.get("checks"): print("    核验:", json.dumps(p["checks"], ensure_ascii=False)[:700])
        if p.get("notes"): print("    备注:", "；".join(p["notes"])[:500])
    else:
        print("   " + (row_dict.get("wiki_url") or "") + ("  [" + row_dict["slug"] + "]"))
        print("   用 --full 看完整属性，或 --json 取机器可读数据。")


def print_stats():
    con = connect()
    print("Brotato 本地查询数据库 |", DB_PATH)
    print(con.execute("SELECT value FROM meta WHERE key='built_at'").fetchone()[0])
    print("\n类别:")
    for r in con.execute("SELECT kind, count(*) n FROM entries GROUP BY kind ORDER BY n DESC"):
        print("  %s(%s): %d" % (KIND_ZH.get(r["kind"], r["kind"]), r["kind"], r["n"]))
    print("\n匹配/核验:")
    for r in con.execute("SELECT verification, count(*) n FROM entries GROUP BY verification ORDER BY n DESC"):
        print("  %s: %d" % (VERIFY_ZH.get(r["verification"], r["verification"]), r["n"]))
    print("\n核验分布（kind × verification）:")
    for r in con.execute("SELECT kind, verification, count(*) n FROM entries GROUP BY kind,verification ORDER BY kind,n DESC"):
        print("  %s | %s | %d" % (KIND_ZH.get(r["kind"], r["kind"]), VERIFY_ZH.get(r["verification"], r["verification"]), r["n"]))
    print("\n说明: 道具/武器的已核验=数值已对过；角色只做名称匹配，不等于效果文本全核。")
    print("示例: python brotato_query.py 酸液 --full")
    con.close()


def main(argv=None):
    try:
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    except Exception:
        pass
    ap = argparse.ArgumentParser(description="Brotato 本地数据库即时查询 (SQLite)")
    ap.add_argument("query", nargs="?", help="名称或关键词，例如 酸液 / acid / 炮塔")
    ap.add_argument("--kind", help="item/weapon/character/enemy/stat 或 道具/武器/角色/敌人")
    ap.add_argument("--tier", type=int, help="按游戏 0-based tier 过滤")
    ap.add_argument("--limit", type=int, default=8)
    ap.add_argument("--full", action="store_true", help="显示完整 Wiki 字段与游戏核验数据")
    ap.add_argument("--json", action="store_true", help="输出 JSON")
    ap.add_argument("--stats", action="store_true", help="打印数据库统计")
    ap.add_argument("--list", action="store_true", help="列出条目（可与 --kind 同用）")
    ap.add_argument("--random", action="store_true", help="随机抽取一条")
    a = ap.parse_args(argv)
    if a.stats: print_stats(); return 0
    if a.random:
        con = connect(); r = con.execute("SELECT slug FROM entries ORDER BY RANDOM() LIMIT 1").fetchone(); con.close()
        a.query = r[0]
    if a.list and not a.query:
        con = connect(); sql = "SELECT slug,name_en,name_zh,kind,game_tier,price,verification FROM entries"
        if a.kind: sql += " WHERE kind=?"; rows = con.execute(sql + " AND 1=1 ORDER BY kind,name_en LIMIT ?", (a.kind, a.limit)).fetchall()
        else: rows = con.execute(sql + " ORDER BY kind,name_en LIMIT ?", (a.limit,)).fetchall()
        con.close()
        for i, r in enumerate(rows, 1): print("%4d. %-22s %-30s %s %s" % (i, r["slug"], r["name_en"], r["name_zh"] or "", r["verification"]))
        return 0
    if not a.query:
        ap.print_help(); return 2
    hits = search_entries(a.query, a.kind, a.tier, a.limit)
    if a.json:
        out = []
        for r, s in hits:
            d = _row_brief(r); d["score"] = s; d["payload"] = get_payload(r["slug"]); out.append(d)
        print(json.dumps(out, ensure_ascii=False, indent=2)); return 0 if out else 1
    print("查询: %r%s — 命中 %d 条（显示前 %d）" % (a.query, ("｜类别=" + str(a.kind)) if a.kind else "", len(hits), a.limit))
    if not hits:
        print("没有命中。试试 --stats 看数据库概况，或换个中文/英文名。"); return 1
    for i, (r, s) in enumerate(hits, 1):
        print()
        print_result(r, full=a.full)
    print("\n提示: --json 可给程序读；--kind item/weapon/character 过滤；--full 看完整属性。")
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
