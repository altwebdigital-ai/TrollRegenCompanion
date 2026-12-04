"""Builds Data/ItemDB.lua (where each item comes from) from wowsims' item database.

Source: https://github.com/wowsims/forever  assets/database/db.json  (MIT License,
Copyright (c) 2022 wowsims team; the notice is kept in Data/ItemDB.lua and
THIRD_PARTY_LICENSES.txt). Field meanings: proto/ui.proto (UIItemSource,
DropSource, QuestSource, SoldBySource, RepSource, CraftedSource, RepLevel) and
proto/common.proto (Profession, Faction).

Usage:  python -I tools/gen_itemdb.py path/to/db.json   (writes Data/ItemDB.lua)
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "Data", "ItemDB.lua")


def lua_str(s):
    s = str(s).replace("\\", "\\\\").replace('"', '\\"').replace("\n", " ").replace("\r", " ")
    return '"' + s + '"'


# Instances listed in the Dungeons tab, by the zone id db.json gives them (each
# name is checked against db.json below, so a renamed zone stops the script).
# Classic dungeons in the order players meet them, then the WoW Forever ones,
# then the raids (flagged: hidden unless the gear settings include raids).
DUNGEONS = [
    (2437, "Ragefire Chasm"), (1581, "The Deadmines"), (718, "Wailing Caverns"),
    (209, "Shadowfang Keep"), (719, "Blackfathom Deeps"), (717, "The Stockade"),
    (721, "Gnomeregan"), (491, "Razorfen Kraul"), (796, "Scarlet Monastery"),
    (722, "Razorfen Downs"), (1337, "Uldaman"), (1176, "Zul'Farrak"), (2100, "Maraudon"),
    (1477, "The Temple of Atal'Hakkar"), (1584, "Blackrock Depths"), (1583, "Blackrock Spire"),
    (2557, "Dire Maul"), (2017, "Stratholme"), (2057, "Scholomance"),
    # WoW Forever
    (16919, "The Hall of Thanes"), (16611, "Ruins of Lordaeron"), (16732, "Excavation Site: Wetlands"),
    (16544, "City of Dalaran"), (16550, "The Drowned City"), (16842, "Krol'dok Stronghold"),
    (16620, "Alcaz Prison"), (16554, "Blackmaw Hold"), (16667, "The Shaper's Terrace"),
]
RAIDS = [
    (1977, "Zul'Gurub"), (2717, "Molten Core"), (2159, "Onyxia's Lair"), (2677, "Blackwing Lair"),
    (3429, "Ruins of Ahn'Qiraj"), (3428, "Ahn'Qiraj"), (3456, "Naxxramas"),
]

# Wings: db.json files these as one zone, players run them as separate
# dungeons. zoneId -> [(wing id, list name, boss names in that wing)]. Which
# boss lives in which wing is public game knowledge (no numbers here). Names
# match loosely (case, punctuation, a trailing space, "The"). An NPC of the
# zone that matches no wing is put in the trash list of every wing, so its
# drops still show under each wing's "Trash drops" without guessing its wing.
WINGS = {
    1583: [
        ("lbrs", "Lower Blackrock Spire", [
            "Highlord Omokk", "Shadow Hunter Vosh'gajin", "War Master Voone", "Mother Smolderweb",
            "Urok Doomhowl", "Quartermaster Zigris", "Halycon", "Gizrul the Slavener",
            "Overlord Wyrmthalak", "Bannok Grimaxe", "Spirestone Butcher", "Spirestone Battle Lord",
            "Spirestone Lord Magus", "Crystal Fang", "Ghok Bashguud", "Burning Felguard"]),
        ("ubrs", "Upper Blackrock Spire", [
            "Pyroguard Emberseer", "Solakar Flamewreath", "Jed Runewatcher", "Goraluk Anvilcrack",
            "Warchief Rend Blackhand", "Gyth", "The Beast", "General Drakkisath", "Lord Valthalak",
            "Mor Grayhoof"]),
    ],
    796: [
        ("gy", "Scarlet Monastery: Graveyard", [
            "Interrogator Vishas", "Bloodmage Thalnos", "Azshir the Sleepless", "Fallen Champion",
            "Ironspine"]),
        ("lib", "Scarlet Monastery: Library", ["Houndmaster Loksey", "Arcanist Doan"]),
        ("arm", "Scarlet Monastery: Armory", ["Herod"]),
        ("cath", "Scarlet Monastery: Cathedral", [
            "High Inquisitor Fairbanks", "Scarlet Commander Mograine", "High Inquisitor Whitemane"]),
    ],
    2557: [
        ("east", "Dire Maul: East", [
            "Pusillin", "Zevrim Thornhoof", "Hydrospawn", "Lethtendris", "Alzzin the Wildshaper",
            "Isalien"]),
        ("west", "Dire Maul: West", [
            "Tendris Warpwood", "Illyanna Ravenoak", "Magister Kalendris", "Immol'thar",
            "Prince Tortheldrin", "Tsu'zee"]),
        ("north", "Dire Maul: North", [
            "Guard Mol'dar", "Stomper Kreeg", "Guard Fengus", "Guard Slip'kik", "Captain Kromcrush",
            "Cho'Rush the Observer", "King Gordok", "Tribute", "Knot Thimblejack's Cache"]),
    ],
}


def norm(s):
    s = "".join(c for c in str(s).lower().strip() if c.isalnum() or c == " ")
    s = s[4:] if s.startswith("the ") else s
    return s.replace(" ", "")


def wing_of(zid, npc_name):
    """The wing id an NPC belongs to (exact loose name, else one name starts the other), or None."""
    n = norm(npc_name)
    for exact in (True, False):
        for wid, _, names in WINGS.get(zid, []):
            for b in names:
                k = norm(b)
                if n == k or (not exact and min(len(n), len(k)) >= 4 and (n.startswith(k) or k.startswith(n))):
                    return wid
    return None


def instances(db):
    """[(zoneId, name, (wingId, zoneName) or None, isRaid, [(npcId, notableItemId)], [trash npcIds])] in list order.

    In a dungeon a boss is an NPC that drops 2+ different items in that zone; an
    NPC with one drop (mostly trash or a rare) goes to the zone's trash list.
    In a raid every NPC that drops something there, or that db.json places in
    the zone, is a boss (raid drops are mostly not listed by NPC).
    The notable drop (the boss icon) is its best-quality item, lowest id first.
    """
    zones = {z["id"]: z["name"] for z in db["zones"]}
    npcs = {n["id"]: n for n in db["npcs"]}
    drops = {}          # zoneId -> npcId -> [(quality, itemId)]
    for it in db["items"]:
        for s in it.get("sources") or []:
            d = s.get("drop")
            if d and d.get("npcId"):
                z = drops.setdefault(d.get("zoneId", 0), {})
                lst = z.setdefault(d["npcId"], [])
                if all(i != it["id"] for _, i in lst):
                    lst.append((it.get("quality", 0), it["id"]))
    out = []
    for zid, name, raid in [(z, n, False) for z, n in DUNGEONS] + [(z, n, True) for z, n in RAIDS]:
        if zones.get(zid) != name:
            raise SystemExit("zone %d is %r in db.json, expected %r" % (zid, zones.get(zid), name))
        bosses, trash = [], []
        zdrops = drops.get(zid, {})
        for npc, items in sorted(zdrops.items()):
            if len(items) >= 2 or raid:
                best = sorted(items, key=lambda qi: (-qi[0], qi[1]))[0][1]
                bosses.append((npc, best))
            else:
                trash.append(npc)
        # raids: every NPC db.json places there is a boss (most drops are not listed by NPC)
        if raid:
            for n in sorted(npcs):
                if npcs[n].get("zoneId") == zid and n not in zdrops:
                    bosses.append((n, 0))
            bosses.sort()
        if zid not in WINGS:
            out.append((zid, name, None, raid, bosses, trash))
            continue
        # split into wings; NPCs of no wing go to every wing's trash list
        shared = [n for n, _ in bosses if wing_of(zid, npcs[n]["name"]) is None]
        shared += [n for n in trash if wing_of(zid, npcs[n]["name"]) is None]
        for wid, wname, _ in WINGS[zid]:
            wb = [(n, i) for n, i in bosses if wing_of(zid, npcs[n]["name"]) == wid]
            wt = sorted([n for n in trash if wing_of(zid, npcs[n]["name"]) == wid] + shared)
            out.append((zid, wname, (wid, name), raid, wb, wt))
        print("%s: no wing for %s" % (name, ", ".join(npcs[n]["name"] for n in sorted(shared)) or "-"))
    return out


def main(path):
    db = json.load(open(path, encoding="utf-8"))
    out = []
    w = out.append
    w("-- Troll Regen Companion - item sources. GENERATED by tools/gen_itemdb.py: do not edit by hand.")
    w("-- Data: wowsims (github.com/wowsims/forever, assets/database/db.json), read 2026-12-04.")
    w("-- MIT License, Copyright (c) 2022 wowsims team. Permission is hereby granted, free of charge,")
    w("-- to any person obtaining a copy of this software and associated documentation files, to deal")
    w("-- in the Software without restriction (full notice: THIRD_PARTY_LICENSES.txt).")
    w("--")
    w("-- items[id] = flat list of sources, each a kind letter and its fields:")
    w("--   \"d\", npcId, zoneId        dropped by an NPC (boss) in a zone")
    w("--   \"w\", zoneId, name         dropped by something that is not one NPC (\"Trash\", \"World Drop\")")
    w("--   \"q\", questId, name, zoneId, side   quest reward (side: 0 both, 1 Alliance, 2 Horde)")
    w("--   \"v\", npcId, name, zoneId, side     sold by a vendor")
    w("--   \"c\", profession, spellId  crafted (profession: see professions)")
    w("--   \"r\", factionId, level, side       reputation reward (level 5 Friendly ... 8 Exalted)")
    w("--   \"p\"                       PvP reward")
    w("local _, TRM = ...")
    w("local DB = {}")
    w("TRM.ItemDB = DB")
    w('DB.professions = { "Alchemy", "Blacksmithing", "Enchanting", "Engineering", "Herbalism", "Inscription", "Jewelcrafting", "Leatherworking", "Mining", "Skinning", "Tailoring" }')
    w('DB.repLevels = { "Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honored", "Revered", "Exalted" }')
    w("DB.zones = {")
    for z in sorted(db["zones"], key=lambda z: z["id"]):
        w("    [%d] = %s," % (z["id"], lua_str(z["name"])))
    w("}")
    w("DB.factions = {")
    for f in sorted(db["factions"], key=lambda f: f["id"]):
        w("    [%d] = %s," % (f["id"], lua_str(f["name"])))
    w("}")
    w("-- npcs[id] = { name, zoneId }")
    w("DB.npcs = {")
    for n in sorted(db["npcs"], key=lambda n: n["id"]):
        w("    [%d] = { %s, %d }," % (n["id"], lua_str(n["name"]), n.get("zoneId", 0)))
    w("}")
    w("DB.items = {")
    count = 0
    for it in sorted(db["items"], key=lambda i: i["id"]):
        parts = []
        for s in it.get("sources") or []:
            if "drop" in s:
                d = s["drop"]
                if d.get("npcId"):
                    parts += ['"d"', str(d["npcId"]), str(d.get("zoneId", 0))]
                else:
                    parts += ['"w"', str(d.get("zoneId", 0)), lua_str(d.get("otherName") or "World Drop")]
            elif "quest" in s:
                q = s["quest"]
                parts += ['"q"', str(q.get("id", 0)), lua_str(q.get("name", "")), str(q.get("zoneId", 0)), str(q.get("faction", 0))]
            elif "soldBy" in s:
                v = s["soldBy"]
                parts += ['"v"', str(v.get("npcId", 0)), lua_str(v.get("npcName", "")), str(v.get("zoneId", 0)), str(v.get("faction", 0))]
            elif "crafted" in s:
                c = s["crafted"]
                parts += ['"c"', str(c.get("profession", 0)), str(c.get("spellId", 0))]
            elif "rep" in s:
                r = s["rep"]
                parts += ['"r"', str(r.get("repFactionId", 0)), str(r.get("repLevel", 0)), str(r.get("factionId", 0))]
            elif "pvp" in s:
                parts += ['"p"']
        if parts:
            w("    [%d] = { %s }," % (it["id"], ", ".join(parts)))
            count += 1
    w("}")
    w("-- instances[i] = { zone = zoneId, name, raid = true for a raid, bosses = { npcId, notableItemId, ... },")
    w("--   trash = { npcId, ... } }: the dungeons and raids of the Dungeons tab (list: tools/gen_itemdb.py).")
    w("-- Dungeon boss: drops 2+ items there (a 1-drop NPC is trash); raid: every NPC there. notableItemId 0 = no drop known.")
    w("-- wing / area: one wing of a zone db.json files as one dungeon (area = the zone's name; split: WINGS).")
    w("DB.instances = {")
    insts = instances(db)
    for zid, name, wing, raid, bosses, trash in insts:
        b = ", ".join("%d, %d" % (n, i) for n, i in bosses)
        t = ", ".join(str(n) for n in trash)
        wg = " wing = %s, area = %s," % (lua_str(wing[0]), lua_str(wing[1])) if wing else ""
        w("    { zone = %d, name = %s,%s%s bosses = { %s }, trash = { %s } }," % (zid, lua_str(name), wg, " raid = true," if raid else "", b, t))
    w("}")
    w("TRM.loadedFiles = TRM.loadedFiles or {}")
    w('TRM.loadedFiles["Data/ItemDB.lua"] = true')
    w("")
    open(OUT, "w", encoding="utf-8", newline="\r\n").write("\n".join(out))
    print("items with a source:", count)
    print("instances:", len(insts))


if __name__ == "__main__":
    main(sys.argv[1])
