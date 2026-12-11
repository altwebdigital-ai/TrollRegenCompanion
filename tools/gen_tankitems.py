"""Builds Data/TankItems.lua (TRC's own warrior tank item list) from wowsims' item database.

Source: https://github.com/wowsims/forever  assets/database/db.json  (MIT License,
Copyright (c) 2022 wowsims team; full notice in THIRD_PARTY_LICENSES.txt).
Only item IDs (and a side for faction-only items) are written: names, stats and
slots come from the game at run time (TankBis.lua builds them like its other lists).

Usage:  python -I tools/gen_tankitems.py path/to/db.json   (writes Data/TankItems.lua)

db.json fields used (enum values as db.json uses them, checked against its own
data: random suffix names such as "of the Whale" = Stamina + Spirit, "of
Defense", "of Regeneration", and items such as Blackskull Shield):
  type          1 Head, 2 Neck, 3 Shoulder, 4 Back, 5 Chest, 6 Wrist, 7 Hands,
                8 Waist, 9 Legs, 10 Feet, 11 Finger, 12 Trinket, 13 Weapon, 14 Ranged
  armorType     1 Cloth, 2 Leather, 3 Mail, 4 Plate
  weaponType    1 Axe, 2 Dagger, 3 Fist, 4 Mace, 5 held off hand, 6 Polearm, 7 Shield, 8 Staff, 9 Sword
  handType      1 Main hand, 2 One-hand, 3 Off hand, 4 Two-hand
  rangedWeaponType  1 Bow, 2 Crossbow, 3 Gun, 4 Thrown (5+ wands, idols, librams, totems)
  classAllowlist    game class ids (1 = Warrior; Diamond Flask 20130 is [1])
  quality       2 Uncommon, 3 Rare, 4 Epic, 5 Legendary
  drop.difficulty   2 = raid
  scalingOptions["0"].stats: 0 Str, 1 Agi, 2 Sta, 13 Spirit, 14 Attack Power,
                17 Hit, 18 Crit, 22 Defense, 23 Block, 24 Block Value, 25 Dodge,
                26 Parry, 27 Armor (all of it), 28 Bonus armor, 39 HP5
"""
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "Data", "TankItems.lua")

WARRIOR = 1
KEEP_PER_BAND = 4       # best items kept per slot and per 5-level band
MUST = (11726, 20130)   # Savage Gladiator Chain, Diamond Flask: always in (user's examples)

# Raid zones (db.json zone ids, names checked below). Any drop with difficulty 2
# is a raid drop too, whatever its zone.
RAID_ZONES = {
    1977: "Zul'Gurub", 2159: "Onyxia's Lair", 2677: "Blackwing Lair", 2717: "Molten Core",
    3428: "Ahn'Qiraj", 3429: "Ruins of Ahn'Qiraj", 3456: "Naxxramas", 3478: "Gates of Ahn'Qiraj",
    16076: "Temple of Ahn'Qiraj",
}
# World bosses are raid encounters too (TRM.RAID_SOURCES "World Boss"); matched by NPC name.
WORLD_BOSSES = {"Azuregos", "Lord Kazzak", "Ysondre", "Lethon", "Emeriss", "Taerar"}
# Quests handed in with a raid boss's head (Onyxia, Nefarian): raid loot (names checked below).
RAID_QUESTS = {7491: "For All To See", 7496: "Celebrating Good Times",
               7782: "The Lord of Blackrock", 7784: "The Lord of Blackrock"}

ARMOR_SLOTS = {1: "Head", 3: "Shoulder", 5: "Chest", 6: "Wrist", 7: "Hands", 8: "Waist", 9: "Legs", 10: "Feet"}
OTHER_SLOTS = {2: "Neck", 4: "Back", 11: "Finger", 12: "Trinket"}
ONE_HAND_WEAPONS = {1, 2, 3, 4, 9}      # axe, dagger, fist, mace, sword
ONE_HAND = {1, 2, 3}                    # main hand, one-hand, off hand
RANGED_OK = {1, 2, 3, 4}                # bow, crossbow, gun, thrown

STR, AGI, STA, SPI, AP, HIT, CRIT, DEF, BLOCK, BLOCKV, DODGE, PARRY, ARMOR, BONUSARMOR, HP5 = (
    0, 1, 2, 13, 14, 17, 18, 22, 23, 24, 25, 26, 27, 28, 39)
TANK_STATS = (STA, DEF, BONUSARMOR, BLOCK, BLOCKV, DODGE, PARRY, SPI, HP5)
# The score: one point per Stamina, Spirit or tank rating point (about 10-15
# rating = 1% dodge / parry / block), Defense 1.5, HP5 2 (TRC's 1 HP5 = 2 Spirit),
# Strength / Agility 0.5, hit / crit 0.5, Block Value 0.5, Attack Power 0.2,
# bonus armor 0.1 and all armor 0.02 (plate edges out mail of the same stats).
WEIGHTS = {
    STA: 1.0, SPI: 1.0, DEF: 1.5, HP5: 2.0, STR: 0.5, AGI: 0.5, HIT: 0.5, CRIT: 0.5,
    BLOCK: 1.0, DODGE: 1.0, PARRY: 1.0, BLOCKV: 0.5, AP: 0.2, BONUSARMOR: 0.1, ARMOR: 0.02,
}
SCORE_TEXT = ("score = Sta + Spirit + 1.5 Defense + 2 HP5 + 0.5 (Str + Agi + Hit + Crit + Block Value)"
              " + Block + Dodge + Parry (rating points) + 0.2 AP + 0.1 bonus armor + 0.02 armor")


def stats_of(it):
    raw = (it.get("scalingOptions") or {}).get("0", {}).get("stats") or {}
    return {int(k): v for k, v in raw.items()}


def score(st):
    return sum(st.get(k, 0) * w for k, w in WEIGHTS.items())


# (2.8.0) The pure tank score: the same weights without Spirit and HP5, so the
# list also holds the best plain tank pieces (Gear finder's Tank score).
TANK_WEIGHTS = {k: w for k, w in WEIGHTS.items() if k not in (SPI, HP5)}


def tank_score(st):
    return sum(st.get(k, 0) * w for k, w in TANK_WEIGHTS.items())


def ilvl_of(it):
    return (it.get("scalingOptions") or {}).get("0", {}).get("ilvl", 0)


def level_of(it):
    """reqLvl, else the item level less 6 (TRC's own estimate for quest rewards, TRM.EstimateLevel)."""
    req = it.get("reqLvl") or 0
    return req if req > 0 else max(1, min(ilvl_of(it) - 6, 60))


def slot_of(it):
    """TRC gear pool for a warrior tank, or None."""
    t = it.get("type")
    if t in ARMOR_SLOTS:
        return ARMOR_SLOTS[t] if it.get("armorType") in (3, 4) else None
    if t in OTHER_SLOTS:
        return OTHER_SLOTS[t]           # cloaks are cloth in the data: fine
    if t == 13:
        wt, ht = it.get("weaponType"), it.get("handType")
        if wt == 7:
            return "Shield"
        if wt in ONE_HAND_WEAPONS and ht in ONE_HAND:
            return "OneHand"
        return None
    if t == 14:
        return "Ranged" if it.get("rangedWeaponType") in RANGED_OK else None
    return None


def is_raid(it, boss_ids):
    for s in it.get("sources") or []:
        d = s.get("drop")
        if d and (d.get("difficulty") == 2 or d.get("zoneId") in RAID_ZONES or d.get("npcId") in boss_ids):
            return True
        q = s.get("quest")
        if q and (q.get("zoneId") in RAID_ZONES or q.get("id") in RAID_QUESTS):
            return True
    return False


def side_of(it):
    """'Alliance' / 'Horde' when only one side can get the item, else None."""
    fr = it.get("factionRestriction")
    if fr in (1, 2):
        return ("Alliance", "Horde")[fr - 1]
    name = it.get("name", "")
    if re.search(r"\bAlliance\b", name) or "Stormpike" in name:
        return "Alliance"
    if re.search(r"\bHorde\b", name) or "Frostwolf" in name:
        return "Horde"
    srcs = it.get("sources") or []
    sides = set()
    for s in srcs:
        if "drop" in s or "crafted" in s:
            return None             # anyone can get it
        for k, f in (("quest", "faction"), ("soldBy", "faction"), ("rep", "factionId")):
            if k in s and s[k].get(f) in (1, 2):
                sides.add(s[k][f])
    if len(sides) == 1:
        return ("Alliance", "Horde")[sides.pop() - 1]
    return None


def main(path):
    db = json.load(open(path, encoding="utf-8"))
    zones = {z["id"]: z["name"] for z in db["zones"]}
    for zid, name in RAID_ZONES.items():
        if zones.get(zid) != name:
            raise SystemExit("zone %d is %r in db.json, expected %r" % (zid, zones.get(zid), name))
    boss_ids = {n["id"] for n in db["npcs"] if n["name"] in WORLD_BOSSES}
    items = {it["id"]: it for it in db["items"]}
    for it in db["items"]:
        for s in it.get("sources") or []:
            q = s.get("quest")
            if q and q.get("id") in RAID_QUESTS and q.get("name") != RAID_QUESTS[q["id"]]:
                raise SystemExit("quest %d is %r in db.json, expected %r" % (q["id"], q.get("name"), RAID_QUESTS[q["id"]]))
    for i in MUST:
        if i not in items:
            raise SystemExit("item %d is not in db.json" % i)

    bands = {}          # (slot, band) -> [(score, id)]
    always = set()      # warrior-only items, and MUST
    why_out = {}
    for it in db["items"]:
        iid = it["id"]
        allow = it.get("classAllowlist") or []
        slot = slot_of(it)
        if allow and WARRIOR not in allow:
            continue
        if not slot:
            continue
        if it.get("phase") != 1:
            why_out[iid] = "phase"
            continue
        if not it.get("sources"):
            why_out[iid] = "no source"
            continue
        if is_raid(it, boss_ids):
            why_out[iid] = "raid"
            continue
        if all("pvp" in s for s in it["sources"]):
            why_out[iid] = "PvP rank"       # honor rank gear: no PvE source, side unknown
            continue
        lvl = level_of(it)
        if lvl < 10 and allow != [WARRIOR]:
            continue                    # (warrior-only: the PvP Insignia trinkets are item level 1)
        if it.get("quality", 0) < 2:
            continue
        st = stats_of(it)
        # warrior-only items (Diamond Flask: an on-use, no stats) skip the stat test and the cut
        if allow == [WARRIOR] or iid in MUST:
            always.add(iid)
            continue
        if not any(st.get(k, 0) > 0 for k in TANK_STATS):
            continue
        bands.setdefault((slot, min(lvl, 60) // 5), []).append((score(st), tank_score(st), iid))

    keep = set(always)
    for key, lst in bands.items():
        lst.sort(key=lambda si: (-si[0], si[2]))
        keep.update(e[2] for e in lst[:KEEP_PER_BAND])
        lst.sort(key=lambda si: (-si[1], si[2]))
        keep.update(e[2] for e in lst[:KEEP_PER_BAND])
    for i in MUST:
        if i not in keep:
            raise SystemExit("item %d was filtered out (%s)" % (i, why_out.get(i, "?")))

    ids = sorted(keep)
    per_slot = {}
    for i in ids:
        s = slot_of(items[i])
        per_slot[s] = per_slot.get(s, 0) + 1
    sides = {i: side_of(items[i]) for i in ids if side_of(items[i])}

    out = []
    w = out.append
    w("-- Troll Regen Companion - TRC tank list. GENERATED by tools/gen_tankitems.py: do not edit by hand.")
    w("-- Data: wowsims (github.com/wowsims/forever, assets/database/db.json), read 2026-12-10.")
    w("-- MIT License, Copyright (c) 2022 wowsims team (full notice: THIRD_PARTY_LICENSES.txt).")
    w("--")
    w("-- Item IDs a warrior tank can use, for BiS Set's tank sets, Gear finder and Easy upgrades")
    w("-- (TankBis.lua builds them; names, stats and slots come from the game). Picked from db.json:")
    w("--   * warrior allowed (no class list, or one with Warrior), phase 1, Uncommon or better,")
    w("--     required level 10+ (no required level: item level - 6; warrior-only items skip this),")
    w("--     at least one source;")
    w("--   * plate or mail armor, cloaks, necks, rings, trinkets, one-hand axes / daggers / fists /")
    w("--     maces / swords, shields, bows / crossbows / guns / thrown; no cloth or leather armor;")
    w("--   * no raid loot: raid zones, raid difficulty drops, world bosses, raid-zone quests and the")
    w("--     Onyxia / Nefarian head quests; no PvP rank gear (items whose only source is PvP);")
    w("--   * at least one tank stat (Stamina, Defense, bonus armor, Block, Block Value, Dodge,")
    w("--     Parry, Spirit, HP5); then per slot and per 5-level band the best %d by" % KEEP_PER_BAND)
    w("--     " + SCORE_TEXT + ";")
    w("--     (2.8.0) plus the best %d by the same score without Spirit and HP5 (plain tank pieces);" % KEEP_PER_BAND)
    w("--   * always in: every warrior-only item (class list = Warrior), Savage Gladiator Chain")
    w("--     (11726) and Diamond Flask (20130).")
    w("-- %d items: %s." % (len(ids), ", ".join("%s %d" % (k, per_slot[k]) for k in sorted(per_slot))))
    w("local _, TRM = ...")
    w("")
    w("TRM.TankItems = {")
    for n in range(0, len(ids), 10):
        w("    " + ", ".join(str(i) for i in ids[n:n + 10]) + ",")
    w("}")
    w("")
    w("-- only one side can get these: the other side never sees them (TankBis WrongFaction)")
    w("TRM.TankItemsSide = {")
    for i in sorted(sides):
        w('    [%d] = "%s",' % (i, sides[i]))
    w("}")
    w("TRM.loadedFiles = TRM.loadedFiles or {}")
    w('TRM.loadedFiles["Data/TankItems.lua"] = true')
    w("")
    open(OUT, "w", encoding="utf-8", newline="\n").write("\n".join(out))
    print("tank items:", len(ids), "(always in: %d)" % len(always))
    for k in sorted(per_slot):
        print("  %-9s %d" % (k, per_slot[k]))
    print("one side only:", len(sides))
    for i in MUST:
        print("  %d %s: %s" % (i, items[i]["name"], "in" if i in keep else "OUT"))


if __name__ == "__main__":
    main(sys.argv[1])
