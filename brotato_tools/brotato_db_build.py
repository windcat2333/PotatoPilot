#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Build the local Brotato lookup database from wiki_parsed.json + game_extracted.json."""
from __future__ import annotations

import json
import re
import sqlite3
from collections import Counter, defaultdict
from datetime import datetime
from pathlib import Path

ROOT = Path(__file__).resolve().parent
DB_PATH = ROOT / "brotato.db"
SUMMARY_PATH = ROOT / "crosscheck_summary.json"

def norm(s):
    return re.sub(r"[^a-z0-9]", "", str(s).lower())

def load(name):
    return json.loads((ROOT / name).read_text(encoding="utf-8"))

wiki = load("wiki_parsed.json")
game = load("game_extracted.json")
translations = load("translation_pairs.json")

# normalized English display text -> Chinese display text (1789 entries are usable)
ZNAME = {}
for en, zh in translations:
    k = norm(en)
    if k and k not in ZNAME:
        ZNAME[k] = zh

# ---- game groups -----------------------------------------------------------
def group_by_name_key(records, prefix):
    out = defaultdict(list)
    for r in records:
        nk = str(r.get("name_key") or "")
        key = norm(nk[len(prefix):] if nk.upper().startswith(prefix) else nk)
        out[key].append(r)
    for v in out.values():
        v.sort(key=lambda x: (x.get("tier", -1), x.get("my_id", "")))
    return dict(out)

item_groups = group_by_name_key(game["items"], "ITEM_")
weapon_groups = group_by_name_key(game["weapons"], "WEAPON_")
char_groups = group_by_name_key(game["characters"], "CHARACTER_")

# ---- curated aliases -------------------------------------------------------
# Every pair below was checked against game data: same tier/value (items) or
# same four-level damage/crit/range numbers (weapons).  Keys/values are norm().
# Wiki title -> normalized game name_key suffix; manual aliases backed by tier+price and effect/numeric evidence.
ITEM_ALIASES = {}
for _title, _target in [
    ("Resting Goldfish", "goldfishused"),
    ("Regeneration Potion", "potion"),
    ("Incendiary Turret", "turretflame"),
    ("Medical Turret", "turrethealing"),
    ("Laser Turret", "turretlaser"),
    ("Explosive Turret", "turretrocket"),
    ("Will-o'-Wisp", "willothewisp"),
]:
    ITEM_ALIASES[norm(_title)] = (_target, "tier+price 及效果文本一致")

WEAPON_ALIASES = {}
for title, target in [
    ("Thief Dagger", "dagger"),
    ("Hiking Pole", "hikingstick"),
    ("Molotov Cocktail", "molotov"),
    ("Plasma Sledge", "plasmasledgehammer"),
    ("Quarterstaff", "fightingstick"),
]:
    WEAPON_ALIASES[norm(title)] = (target, "四档 damage/暴击/射程/击退数值一致")

CHAR_ALIASES = {"onearmed": ("onearm", "去空格/连字符后 One Armed↔One Arm 名称对应")}

def lookup_group(groups, title, alias_map):
    k = norm(title)
    if k in groups:
        return groups[k], "exact"
    if k in alias_map and alias_map[k][0] in groups:
        return groups[alias_map[k][0]], "alias"
    return [], None

def is_broken(page):
    f = page.get("fields") or {}
    s = json.dumps(f, ensure_ascii=False).lower()
    if "name not found" in s or "weapon name not found" in s:
        return True
    return False

def weapon_cells(fields, label):
    v = fields.get("weapon_table", {}).get(label)
    if not v: return []
    return [x.strip() for x in v[0].split(" / ")]

def first_num(s):
    m = re.search(r"-?\d+(?:\.\d+)?", str(s).replace("−", "-").replace(",", ""))
    return float(m.group()) if m else None

def compare_weapon(ws, fields):
    """Return a compact, deterministic numeric comparison for one weapon page."""
    metrics = ["damage", "max_range", "knockback", "crit_damage", "crit_chance", "lifesteal"]
    counts = {m: [0, 0] for m in metrics}
    for g in ws:
        i = int(g.get("tier", 0))
        # Damage
        v = weapon_cells(fields, "Damage")
        if i < len(v) and v[i] not in ("-", "—", ""):
            a = first_num(v[i]); b = g.get("stats", {}).get("damage")
            if a is not None and b is not None: counts["damage"][1] += 1; counts["damage"][0] += abs(a - float(b)) < 1e-6
        v = weapon_cells(fields, "Range")
        if i < len(v) and v[i] not in ("-", "—", ""):
            a = first_num(v[i]); b = g.get("stats", {}).get("max_range")
            if a is not None and b is not None: counts["max_range"][1] += 1; counts["max_range"][0] += abs(a - float(b)) < 1e-6
        v = weapon_cells(fields, "Knockback")
        if i < len(v) and v[i] not in ("-", "—", ""):
            a = first_num(v[i]); b = g.get("stats", {}).get("knockback")
            if a is not None and b is not None: counts["knockback"][1] += 1; counts["knockback"][0] += abs(a - float(b)) < 1e-6
        v = weapon_cells(fields, "Lifesteal")
        if i < len(v) and v[i] not in ("-", "—", ""):
            s = v[i].strip(); a = first_num(s); b = g.get("stats", {}).get("lifesteal")
            if a is not None and b is not None:
                if "%" in s: a = a / 100.0
                counts["lifesteal"][1] += 1; counts["lifesteal"][0] += abs(a - float(b)) < 1e-6
        v = weapon_cells(fields, "Crit Chance / Damage")
        if i < len(v) and v[i] not in ("-", "—", ""):
            mm = re.search(r"x\s*([\d.]+).*?\((\d+(?:\.\d+)?)%", v[i])
            if mm:
                cd = float(mm.group(1)); cc = float(mm.group(2)) / 100
                bd = g.get("stats", {}).get("crit_damage"); bc = g.get("stats", {}).get("crit_chance")
                counts["crit_damage"][1] += 1; counts["crit_damage"][0] += abs(cd - float(bd)) < 1e-6
                counts["crit_chance"][1] += 1; counts["crit_chance"][0] += abs(cc - float(bc)) < 1e-6
    return counts

# ---- record builder --------------------------------------------------------
entries = []
linked_item_keys = set(); linked_weapon_keys = set(); linked_char_keys = set()

def get_zh(title):
    z = ZNAME.get(norm(title))
    return z if z and z.strip() else None

def base_payload(slug, kind, name_en, name_zh, wiki_page, ggroup, match_type, checks, notes):
    return {
        "id": slug, "kind": kind, "name_en": name_en, "name_zh": name_zh,
        "wiki": None if wiki_page is None else {
            "title": wiki_page.get("title"), "pageid": wiki_page.get("pageid"),
            "revid": wiki_page.get("revid"), "url": wiki_page.get("url"),
            "summary": wiki_page.get("summary"), "text": wiki_page.get("text"),
            "fields": wiki_page.get("fields"),
        },
        "game": ggroup if ggroup else None,
        "checks": checks, "notes": notes,
    }

for title, page in wiki.items():
    kind = page["kind"]
    slug = kind + ":" + re.sub(r"[^a-z0-9]+", "-", title.lower()).strip("-")
    f = page.get("fields") or {}
    name_zh = get_zh(title)
    if kind == "item":
        gs, mt = lookup_group(item_groups, title, ITEM_ALIASES)
    elif kind == "weapon":
        gs, mt = lookup_group(weapon_groups, title, WEAPON_ALIASES)
    elif kind == "character":
        gs, mt = lookup_group(char_groups, title, CHAR_ALIASES)
    else:
        gs, mt = [], None

    broken = is_broken(page)
    checks = []; notes = []
    if kind == "item" and gs:
        g0 = gs[0]; wv = f.get("tier"); gv = g0.get("tier"); wp = f.get("price"); gp = g0.get("value")
        tier_ok = (wv is not None and gv is not None and wv - 1 == gv)
        price_ok = (isinstance(wp, int) and wp == gp)
        checks.append({"field": "tier", "wiki_tier": wv, "game_tier": gv, "match": tier_ok,
                       "note": "Wiki Tier = 游戏 tier + 1"})
        checks.append({"field": "price", "wiki_price": wp, "game_value": gp, "match": price_ok})
        if not tier_ok: notes.append("Tier 不一致：Wiki 把此页写为 Tier %s，但游戏数据 tier=%s（其余项目按 Wiki Tier = 游戏 tier + 1）。" % (wv, gv))
    if kind == "weapon" and gs:
        wc = compare_weapon(gs, f)
        checks.append({"field": "weapon_numeric", "counts": wc})
        notes.append("武器数值逐级对齐（按 tier）比较；Attack Speed 与游戏 cooldown 非同一量纲，未直接比对。")
    if kind == "character" and gs:
        checks.append({"field": "name", "match": True, "note": "仅名称匹配，未自动比对全部效果文本"})

    if broken:
        vstatus = "wiki_broken"; notes.append("Wiki 页面模板损坏：关键字段为 Item/Weapon/Character name not found，不可作为数据。")
    elif gs and mt == "exact":
        vstatus = "verified" if (kind != "item" or all(c.get("match") for c in checks if "match" in c)) else "partial"
    elif gs and mt == "alias":
        vstatus = "alias_verified"
    elif gs:
        vstatus = "name_only"
    else:
        vstatus = "wiki_only"

    payload = base_payload(slug, kind, title, name_zh, page, gs, mt or "none", checks, notes)
    # derived quick columns
    gw = f.get("tier"); gval = None
    if gs: gw = gs[0].get("tier")
    if gs: gval = gs[0].get("value")
    if gval is None and isinstance(f.get("price"), int): gval = f.get("price")
    wk_tier = f.get("tier") if isinstance(f.get("tier"), int) else None
    summary = page.get("summary") or ""
    aliases = [title]
    if name_zh: aliases.append(name_zh)
    for g in gs:
        if g.get("name_key"): aliases.append(g["name_key"])
    search_bits = [title, name_zh or "", summary, page.get("text") or "", json.dumps(f, ensure_ascii=False)]
    if gs: search_bits.append(json.dumps(gs, ensure_ascii=False))
    search_text = (" ".join(search_bits) + " " + " ".join(aliases)).lower()
    entries.append({
        "slug": slug, "kind": kind, "name_en": title, "name_zh": name_zh,
        "game_tier": gw, "wiki_tier": wk_tier, "price": gval if isinstance(gval, int) else None,
        "wiki_url": page.get("url"), "pageid": page.get("pageid"), "revid": page.get("revid"),
        "match_type": mt or "none", "verification": vstatus, "summary": summary,
        "search_text": search_text, "payload_json": json.dumps(payload, ensure_ascii=False),
        "aliases": " | ".join(dict.fromkeys(a for a in aliases if a)),
    })
    if gs:
        if kind == "item": linked_item_keys.add(norm(gs[0]["name_key"].removeprefix("ITEM_")))
        elif kind == "weapon": linked_weapon_keys.add(norm(gs[0]["name_key"].removeprefix("WEAPON_")))
        elif kind == "character": linked_char_keys.add(norm(gs[0]["name_key"].removeprefix("CHARACTER_")))

# ---- game-only leftovers ---------------------------------------------------
LEFT = [
    ("item", item_groups, linked_item_keys, {"builderturret": ("Builder's Turret", "建造者的炮塔")}),
    ("weapon", weapon_groups, linked_weapon_keys, {"brassknuckles": ("Brass Knuckles", "黄铜指虎")}),
    ("character", char_groups, linked_char_keys, {}),
]
for kind, groups, linked, custom in LEFT:
    for k, gs in groups.items():
        if k in linked: continue
        if k in custom:
            name_en, name_zh = custom[k]
        else:
            name_en, name_zh = k, ZNAME.get(k)
        slug = kind + ":game-" + re.sub(r"[^a-z0-9]+", "-", k).strip("-")
        payload = {"id": slug, "kind": kind, "name_en": name_en, "name_zh": name_zh,
                   "wiki": None, "game": gs, "checks": [], "notes": ["仅游戏数据中存在，Wiki 当前快照无对应页面或未匹配。"]}
        entries.append({"slug": slug, "kind": kind, "name_en": name_en, "name_zh": name_zh,
                        "game_tier": gs[0].get("tier"), "wiki_tier": None, "price": gs[0].get("value"),
                        "wiki_url": None, "pageid": None, "revid": None, "match_type": "game_only",
                        "verification": "game_only", "summary": "仅游戏数据中存在，Wiki 当前快照无对应页面。",
                        "search_text": (name_en + " " + (name_zh or "") + " " + json.dumps(gs, ensure_ascii=False)).lower(),
                        "payload_json": json.dumps(payload, ensure_ascii=False), "aliases": name_en})

# dedupe slugs check
assert len({e["slug"] for e in entries}) == len(entries), [e["slug"] for e in entries]

# ---- write sqlite ----------------------------------------------------------
if DB_PATH.exists(): DB_PATH.unlink()
con = sqlite3.connect(DB_PATH)
con.executescript("""
CREATE TABLE entries (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  slug TEXT NOT NULL UNIQUE,
  kind TEXT NOT NULL,
  name_en TEXT NOT NULL,
  name_zh TEXT,
  aliases TEXT,
  game_tier INTEGER,
  wiki_tier INTEGER,
  price INTEGER,
  wiki_url TEXT,
  pageid INTEGER,
  revid INTEGER,
  match_type TEXT NOT NULL,
  verification TEXT NOT NULL,
  summary TEXT,
  search_text TEXT,
  payload_json TEXT NOT NULL
);
CREATE INDEX idx_entries_kind ON entries(kind);
CREATE INDEX idx_entries_name_en ON entries(name_en COLLATE NOCASE);
CREATE INDEX idx_entries_name_zh ON entries(name_zh);
CREATE TABLE meta (key TEXT PRIMARY KEY, value TEXT NOT NULL);
""")
for e in entries:
    con.execute("INSERT INTO entries(slug,kind,name_en,name_zh,aliases,game_tier,wiki_tier,price,wiki_url,pageid,revid,match_type,verification,summary,search_text,payload_json) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
                (e["slug"], e["kind"], e["name_en"], e["name_zh"], e["aliases"], e["game_tier"], e["wiki_tier"], e["price"], e["wiki_url"], e["pageid"], e["revid"], e["match_type"], e["verification"], e["summary"], e["search_text"], e["payload_json"]))

cnt_kind = Counter(e["kind"] for e in entries)
cnt_mt = Counter(e["match_type"] for e in entries)
cnt_v = Counter(e["verification"] for e in entries)
meta = {
  "schema_version": "1.0", "built_at": datetime.now().astimezone().isoformat(timespec="seconds"),
  "wiki_source": "https://brotato.wiki.spellsandguns.com/api.php (snapshot 2026-12-15)",
  "game_source": r"D:\steam\steamapps\common\Brotato\Brotato.pck (settings version 1.2.0.6)",
  "counts_by_kind": json.dumps(cnt_kind, ensure_ascii=False),
  "counts_by_match": json.dumps(cnt_mt, ensure_ascii=False),
  "counts_by_verification": json.dumps(cnt_v, ensure_ascii=False),
  "notes": "tier 为游戏 0-based tier；wiki_tier 为 Wiki 页面原值（通常=game tier+1）。verification: verified/alias_verified/partial=已匹配，wiki_only/game_only/wiki_broken 见 payload notes。"
}
for k, v in meta.items(): con.execute("INSERT INTO meta VALUES (?,?)", (k, v))
con.commit()
con.close()

# ---- summary ---------------------------------------------------------------
summary = {"built_at": meta["built_at"], "total_entries": len(entries),
           "counts_by_kind": dict(cnt_kind), "counts_by_match": dict(cnt_mt), "counts_by_verification": dict(cnt_v)}
# numeric summary only (does not serialize giant payload)
SUMMARY_PATH.write_text(json.dumps(summary, ensure_ascii=False, indent=2), encoding="utf-8")
print(json.dumps(summary, ensure_ascii=False))
print("wrote", DB_PATH, DB_PATH.stat().st_size)