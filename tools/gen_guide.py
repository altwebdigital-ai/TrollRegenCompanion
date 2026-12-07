"""Writes Data/Guide.lua: the regen formula, Spirit suffix hints, Spirit
enchants and the buff categories the Buffs tab and the fight log use.

Where each part comes from:
  * enchants, consumable names, amounts and buff spell ids: wowsims db.json
    (github.com/wowsims/forever, assets/database/db.json, MIT License,
    Copyright (c) 2022 wowsims team; notice kept in the output and in
    THIRD_PARTY_LICENSES.txt). Stat indexes used: 0 Strength, 2 Stamina,
    3 Intellect, 13 Spirit, 29 Health, 38 bonus armor, 39 HP5.
  * regen coefficients: the warrior regen numbers the WoWSims Forever team
    measured from combat logs (pull request #655).
  * required levels, durations, class buffs, camp objects and every label:
    the hand-checked tables below (db.json's "lvl" is not the required level).
  * suffix Spirit bands: hand-checked table below; db.json lacks the item
    points for most low-level items, so it is only used for a cross-check
    that the script prints (it never overrides the table).

Usage:  python -I tools/gen_guide.py path/to/db.json   (writes Data/Guide.lua)
"""
import json
import os
import sys

BS = chr(92)
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "Data", "Guide.lua")

HEADER = "-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt."

SPI, STA, INT, STR, HEALTH, ARMOR, HP5 = 13, 2, 3, 0, 29, 38, 39

# --------------------------------------------------------------------------
# Regen formula (WoWSims Forever PR #655). Only the fields the add-on reads.
# --------------------------------------------------------------------------
FORMULA = [
    ("tickSeconds", "2.02", "seconds between two regen ticks"),
    ("firstSpirit", "50", "Spirit covered by the low slope"),
    ("firstCoef", "0.9476", "health per tick for each Spirit point up to firstSpirit"),
    ("spiritCoef", "0.758", "health per tick for each Spirit point past firstSpirit"),
    ("flatPerTick", "9.48", "fixed health per tick once Spirit is past firstSpirit"),
    ("bloodrageSeconds", "10", "Bloodrage switches Spirit regen off this long"),
    ("targetPctPerMin", "0.25", "guide goal: in-combat regen of 25% of max health a minute"),
]

# --------------------------------------------------------------------------
# Whale / Boar Spirit by required level: (from, to, big, medium, small);
# each size is (low, high) or None when no item rolls there.
# --------------------------------------------------------------------------
SUFFIX_BANDS = [
    (5, 7, (1, 1), (1, 1), None),
    (8, 10, (1, 2), (1, 2), (1, 1)),
    (11, 13, (2, 3), (2, 3), (1, 2)),
    (14, 16, (3, 4), (2, 3), (2, 2)),
    (17, 19, (4, 5), (3, 4), (2, 3)),
    (20, 22, (5, 6), (4, 5), (3, 4)),
    (23, 25, (6, 7), (5, 6), (3, 4)),
    (26, 28, (7, 8), (5, 6), (4, 5)),
    (29, 31, (8, 9), (6, 7), (4, 5)),
    (32, 34, (9, 10), (7, 8), (5, 6)),
    (35, 37, (10, 11), (8, 9), (6, 6)),
    (38, 40, (11, 12), (8, 9), (6, 7)),
    (41, 43, (12, 13), (9, 10), (7, 8)),
    (44, 46, (13, 14), (10, 11), (7, 8)),
    (47, 52, (14, 16), (11, 12), (8, 9)),
    (53, 55, (16, 17), (12, 13), (9, 10)),
    (56, 58, (17, 18), (13, 14), (9, 10)),
    (59, 60, (18, 19), (13, 14), (10, 11)),
]
SLOT_SIZE = [
    ("big", ["Head", "Chest", "Legs", "TwoHand"]),
    ("medium", ["Shoulder", "Hands", "Waist", "Feet", "OneHand", "SecondaryHand", "Shield"]),
    ("small", ["Wrist", "Back", "Finger0", "Finger1", "Neck"]),
]
# db.json item types (proto ItemType) -> size, for the cross-check only
ITEM_TYPE_SIZE = {1: "big", 5: "big", 9: "big", 3: "medium", 7: "medium", 8: "medium",
                  10: "medium", 2: "small", 4: "small", 6: "small", 11: "small"}

# --------------------------------------------------------------------------
# Enchant slots: db.json "type" (proto ItemType) and "enchantType".
# --------------------------------------------------------------------------
ENCHANT_TYPE_SLOTS = {1: ["Head"], 5: ["Chest"], 6: ["Wrist"], 9: ["Legs"], 10: ["Feet"]}
WEAPON_SLOTS_BY_KIND = {
    None: ["OneHand", "SecondaryHand", "TwoHand"],  # any melee weapon
    0: ["OneHand", "SecondaryHand", "TwoHand"],
    1: ["TwoHand"],                                 # two-hand only
    2: ["Shield"],                                  # shields
    5: ["SecondaryHand"],                           # "Enchant Off-Hand - ...": held-in-off-hand items
}
ENCHANT_SLOT_ORDER = ["Head", "Chest", "Wrist", "Legs", "Feet", "OneHand", "SecondaryHand", "Shield", "TwoHand"]

# --------------------------------------------------------------------------
# Effect texts (EN, PT). {n} = amount read from db.json, {d} = duration.
# --------------------------------------------------------------------------
EFFECTS = {
    "spi": ("Spirit +{n}", "Espírito +{n}"),
    "staspi": ("Stamina and Spirit +{n}", "Vigor e Espírito +{n}"),
    "spiint": ("Spirit and Intellect +{n}", "Espírito e Intelecto +{n}"),
    "sunfruit": ("Spirit +{n}, needs Argent Dawn Revered", "Espírito +{n}, pede Argent Dawn Reverenciado"),
    "wicked": ("Spirit +{n} and 5% more kill XP (the best)", "Espírito +{n} e 5% a mais de XP por abate (o melhor)"),
    "whale": ("Spirit +{n} and crit +2%", "Espírito +{n} e crítico +2%"),
    "kreeg": ("Spirit +{n}, Intellect {i}", "Espírito +{n}, Intelecto {i}"),
    "hp5": ("HP5 +{n}", "HP5 +{n}"),
    "health": ("Health +{n}", "Vida +{n}"),
    "phalanx": ("Health +{n} and armor +{a}", "Vida +{n} e armadura +{a}"),
}
STAT_OF = {"spi": SPI, "staspi": SPI, "spiint": SPI, "sunfruit": SPI, "wicked": SPI, "whale": SPI,
           "kreeg": SPI, "hp5": HP5, "health": HEALTH, "phalanx": HEALTH}
DURATION_PT = {"30 min": "30 min", "1 h": "1 h", "2 h": "2 h", "15 min": "15 min"}
TAIL = {"kreeg": (" (Dire Maul)", " (Dire Maul)")}

# Consumable options, in preference order (the add-on suggests the LAST one
# your level allows): (item id, required level, effect kind, duration or None)
ITEM_OPTIONS = {
    "food": [
        (11584, 1, "staspi", None), (249872, 5, "spi", None), (249873, 15, "spi", None),
        (249874, 25, "spi", None), (249875, 35, "spi", None), (16971, 40, "staspi", None),
        (13813, 45, "sunfruit", None), (249876, 45, "wicked", None),
    ],
    "elixir": [
        (1181, 1, "spi", None), (250344, 5, "spi", "30 min"), (250345, 25, "spi", "30 min"),
        (1712, 15, "spi", None), (4424, 30, "spi", None), (10306, 45, "spi", None),
        (13447, 38, "spiint", "1 h"), (250347, 55, "spi", "30 min"), (8424, 45, "spi", "1 h"),
        (250348, 55, "whale", "30 min"), (18284, 55, "kreeg", "15 min"),
    ],
    "trollsblood": [
        (3382, 6, "hp5", "1 h"), (3388, 15, "hp5", "1 h"), (3826, 26, "hp5", "1 h"), (20004, 53, "hp5", "1 h"),
    ],
    "fortitude": [
        (2458, 2, "health", None), (3825, 25, "health", None), (250334, 45, "health", None),
        (13510, 50, "health", "2 h"), (250335, 55, "health", None), (250329, 55, "phalanx", None),
    ],
}

# Options that are not items: (EN name, PT name, level, EN effect, PT effect)
HAND_OPTIONS = {
    "priest": [
        ("Faction Banner camp object (Tailoring)", "Faction Banner no acampamento (Alfaiataria)", 1,
         "Spirit while you camp", "Espírito enquanto acampa"),
        ("Divine Spirit from a Discipline Priest", "Divine Spirit de um Sacerdote de Disciplina", 30,
         "Spirit, up to +40", "Espírito, até +40"),
    ],
    "druid": [
        ("Enchanted Lute camp object (Enchanting)", "Enchanted Lute no acampamento (Encantamento)", 1,
         "Armor, all stats and resistances", "Armadura, todos os atributos e resistências"),
        ("Mark of the Wild from a Druid", "Mark of the Wild de um Druida", 1,
         "All stats, Spirit too", "Todos os atributos, Espírito também"),
    ],
    "kings": [
        ("Fish Bowl camp object (Fishing)", "Fish Bowl no acampamento (Pesca)", 1,
         "All stats +8%, Spirit too", "Todos os atributos +8%, Espírito também"),
        ("Blessing of Kings from a Paladin", "Blessing of Kings de um Paladino", 20,
         "All stats +10%, Spirit too", "Todos os atributos +10%, Espírito também"),
    ],
    "world": [
        ("Songflower Serenade, Felwood", "Songflower Serenade, Felwood", 1,
         "All stats +15", "Todos os atributos +15"),
        ("Spirit of Zandalar", "Spirit of Zandalar", 1, "All stats +15%", "Todos os atributos +15%"),
    ],
}

# Which consumables feed a category's buff ids / aura names from db.json.
def is_food(c):
    return c.get("type") == 3


CONSUMABLE_GROUPS = {
    "elixir": lambda c: c["stats"][SPI] > 0 and not is_food(c),
    "trollsblood": lambda c: c["stats"][HP5] > 0 and not is_food(c),
    "fortitude": lambda c: c["stats"][HEALTH] > 0 and not is_food(c),
}

# Category list, display order = matching priority. Class buffs, camp
# objects, aura names and text patterns are hand-checked game facts.
CATEGORIES = [
    {
        "key": "priest", "icon": "Spell_Holy_DivineSpirit",
        "label": ("Spirit buff: Divine Spirit or Faction Banner", "Buff de Espírito: Divine Spirit ou Faction Banner"),
        "ids": [14752, 14818, 14819, 27841, 27681],
        "names": ["Divine Spirit", "Prayer of Spirit"],
        "camp": ["faction banner", "spinning wheel", "loom"],
        "campText": ["spirit increased", "increases spirit", "increased spirit"],
    },
    {
        "key": "druid", "icon": "Spell_Nature_Regeneration",
        "label": ("Wild buff: Mark of the Wild or Enchanted Lute", "Buff selvagem: Mark of the Wild ou Enchanted Lute"),
        "ids": [1126, 5232, 6756, 5234, 8907, 9884, 9885, 21849, 21850],
        "names": ["Mark of the Wild", "Gift of the Wild"],
        "camp": ["enchanted lute", "arcane salvager", "arcane forge"],
    },
    {
        "key": "kings", "icon": "Spell_Magic_MageArmor",
        "label": ("All-stats buff: Kings or Fish Bowl", "Buff de todos os atributos: Kings ou Fish Bowl"),
        "ids": [20217, 25898],
        "names": ["Blessing of Kings", "Greater Blessing of Kings"],
        "camp": ["fish bowl", "fishing rack", "fishing hut"],
        "campText": ["all stats increased by %d+%%"],
        "text": "stats increased by %d+%%",
    },
    {
        "key": "food", "icon": "INV_Misc_Food_15",
        "label": ("Food with Spirit", "Comida com Espírito"),
        "names": ["Blessed Sunfruit Juice"],
        "foodText": "[Ss]pirit",
    },
    {
        "key": "elixir", "icon": "INV_Potion_06",
        "label": ("Spirit elixir or scroll", "Elixir ou pergaminho de Espírito"),
        "names": ["Elixir of the Sages", "Elixir of Sages", "Elixir of the Whale", "Elixir of Greater Spirit",
                  "Elixir of Spirit", "Elixir of Lesser Spirit", "Elixir of Minor Spirit", "Greater Spirit",
                  "Lesser Spirit", "Minor Spirit", "Spiritual Domination", "Gizzard Gum",
                  "Kreeg's Stout Beatdown", "Spirit"],
    },
    {
        "key": "trollsblood", "icon": "INV_Potion_12",
        "label": ("HP5 elixir (Troll's Blood)", "Elixir de HP5 (Troll's Blood)"),
        "text": "[Hh]ealth every 5",
    },
    {
        "key": "fortitude", "icon": "INV_Potion_44",
        "label": ("Max health elixir", "Elixir de vida máxima"),
        "names": ["Elixir of Minor Fortitude", "Elixir of Lesser Fortitude", "Elixir of Greater Fortitude",
                  "Elixir of Fortitude", "Flask of the Titans", "Elixir of the Phalanx", "Health II", "Greater Health"],
        "optional": True,
        "note": ("Optional. A bigger health pool needs more Spirit for the same regen %.",
                 "Opcional. Mais vida máxima pede mais Espírito para a mesma % de regen."),
    },
    {
        "key": "world", "icon": "Spell_Holy_MindVision",
        "label": ("World buffs", "Buffs de mundo"),
        "ids": [15366, 24425],
        "names": ["Songflower Serenade", "Spirit of Zandalar"],
        "optional": True,
    },
    {
        "key": "other", "icon": "Spell_Holy_PrayerOfSpirit",
        "label": ("Any other Spirit aura", "Qualquer outra aura de Espírito"),
        "text": "[Ss]pirit",
        "optional": True, "catchAll": True,
        "note": ("Catches any other buff whose tooltip mentions Spirit.",
                 "Pega qualquer outro buff cuja descrição fala de Espírito."),
    },
]


def lua_str(s):
    s = str(s).replace(chr(92), chr(92) * 2).replace('"', chr(92) + '"').replace("\n", " ")
    return '"' + s + '"'


def lua_list(items):
    return "{ " + ", ".join(lua_str(x) for x in items) + " }"


def band_text(pair):
    if pair is None:
        return "-"
    lo, hi = pair
    return str(lo) if lo == hi else "%d-%d" % (lo, hi)


def effect_texts(kind, item, duration):
    stats = item["stats"]
    fields = {"n": stats[STAT_OF[kind]], "i": stats[INT], "a": stats[ARMOR]}
    en, pt = (t.format(**fields) for t in EFFECTS[kind])
    if duration:
        en, pt = en + ", for " + duration, pt + ", por " + DURATION_PT[duration]
    tail = TAIL.get(kind)
    if tail:
        en, pt = en + tail[0], pt + tail[1]
    return en, pt


def build_enchants(db):
    slots = {}
    for e in db["enchants"]:
        spirit = e["stats"][SPI]
        if spirit <= 0 or e.get("phase", 1) > 1:
            continue
        if e.get("type") == 13:
            targets = WEAPON_SLOTS_BY_KIND.get(e.get("enchantType"))
            if targets is None:
                raise SystemExit("unknown enchantType %r on %s" % (e.get("enchantType"), e["name"]))
        else:
            targets = []
            for t in [e.get("type")] + list(e.get("extraTypes") or []):
                targets += ENCHANT_TYPE_SLOTS.get(t, [])
        for slot in targets:
            row = (e["name"], spirit)
            if row not in slots.setdefault(slot, []):
                slots[slot].append(row)
    for rows in slots.values():
        rows.sort(key=lambda r: (r[1], r[0]))
    return slots


def check_suffixes(db):
    """Prints db.json's Whale/Boar Spirit next to the hand table (high levels only match well)."""
    alloc = {s["id"]: s["stats"][SPI] for s in db["randomSuffixes"] if s["name"] in ("of the Whale", "of the Boar")}
    seen = {}
    for it in db["items"]:
        opts = [o for o in it.get("randomSuffixOptions") or [] if o in alloc]
        points = ((it.get("scalingOptions") or {}).get("0") or {}).get("randPropPoints")
        if not opts or not points:
            continue
        if it.get("type") == 13:
            size = "big" if it.get("handType") == 4 else "medium"
        else:
            size = ITEM_TYPE_SIZE.get(it.get("type"))
        if not size:
            continue
        for o in opts:
            seen.setdefault((it.get("reqLvl", 1), size), []).append(int(points * alloc[o] / 10000.0 + 0.5))
    for lo, hi, big, med, small in SUFFIX_BANDS:
        found = []
        for size in ("big", "medium", "small"):
            vals = [v for (lv, s), vs in seen.items() if lo <= lv <= hi and s == size for v in vs]
            found.append("%d-%d" % (min(vals), max(vals)) if vals else "?")
        print("suffix %2d-%2d table %-6s %-6s %-6s db.json %s" % (
            lo, hi, band_text(big), band_text(med), band_text(small), " ".join(found)))



# Groups of Formula fields written on one line each, with what they mean.
FORMULA_LINES = [
    (["firstSpirit", "firstCoef"], "up to firstSpirit, each Spirit point gives firstCoef health per tick"),
    (["flatPerTick", "spiritCoef"], "past it: flatPerTick plus spiritCoef per Spirit point"),
    (["tickSeconds"], "seconds between two regen ticks"),
    (["bloodrageSeconds"], "Bloodrage switches Spirit regen off this long"),
    (["targetPctPerMin"], "guide goal: in-combat regen of 25% of max health a minute"),
]


def emit_formula(w):
    values = {name: value for name, value, _ in FORMULA}
    placed = [n for names, _ in FORMULA_LINES for n in names]
    if sorted(placed) != sorted(values):
        raise SystemExit("FORMULA_LINES and FORMULA disagree")
    w("-- Regen formula (health per tick for a warrior, before the Troll bonus).")
    w("Guide.Formula = {")
    for names, why in FORMULA_LINES:
        w("    -- " + why)
        w("    " + " ".join("%s = %s," % (n, values[n]) for n in names))
    w("}")
    w("")


def emit_spirit_tick(w):
    w("-- Health per regen tick from Spirit: one slope up to firstSpirit, a flatter one past it.")
    w("function TRM.SpiritTick(spirit)")
    w("    local f = Guide.Formula")
    w("    local s = spirit or 0")
    w("    if s > f.firstSpirit then")
    w("        return f.flatPerTick + f.spiritCoef * s")
    w("    end")
    w("    return f.firstCoef * s")
    w("end")
    w("")


def emit_suffixes(w):
    # bands must be back to back so only their first levels need writing
    for (_, hi, *_), (lo, *_) in zip(SUFFIX_BANDS, SUFFIX_BANDS[1:]):
        if lo != hi + 1:
            raise SystemExit("suffix bands are not contiguous at level %d" % lo)
    starts = [band[0] for band in SUFFIX_BANDS]
    w("-- Spirit from \"of the Whale\" / \"of the Boar\" by required level. Bands start")
    w("-- at the levels in `starts` and run to the next start (the last one to")
    w("-- `lastLevel`); each size lists the roll per band, false = nothing rolls.")
    w("Guide.SuffixRolls = {")
    w("    starts = { %s }, lastLevel = %d," % (", ".join(str(s) for s in starts), SUFFIX_BANDS[-1][1]))
    for column, size in ((2, "big"), (3, "medium"), (4, "small")):
        cells = []
        for band in SUFFIX_BANDS:
            pair = band[column]
            cells.append("false" if pair is None else lua_str(band_text(pair)))
        w("    %s = { %s }," % (size, ", ".join(cells)))
    w("}")
    w("")
    w("-- Slot key -> roll size, filled from one list of slot keys per size.")
    w("Guide.SuffixSize = {}")
    w("do")
    w("    local bySize = {")
    for size, keys in SLOT_SIZE:
        w("        %s = %s," % (size, lua_list(keys)))
    w("    }")
    w("    for size, slots in pairs(bySize) do")
    w("        for i = 1, #slots do Guide.SuffixSize[slots[i]] = size end")
    w("    end")
    w("end")
    w("")
    w("-- The Spirit text (\"14-16\") a slot key rolls at a level, or nil.")
    w("function Guide.SuffixSpirit(slotKey, level)")
    w("    local size = Guide.SuffixSize[slotKey]")
    w("    local rolls = Guide.SuffixRolls")
    w("    if not size or type(level) ~= \"number\" or level > rolls.lastLevel then return nil end")
    w("    local band")
    w("    for i, first in ipairs(rolls.starts) do")
    w("        if level < first then break end")
    w("        band = i")
    w("    end")
    w("    return band and rolls[size][band] or nil")
    w("end")
    w("")


def emit_enchants(w, enchants):
    w("-- Spirit enchants by slot key: { game name, Spirit }, weakest first.")
    w("Guide.Enchants = {")
    for slot in ENCHANT_SLOT_ORDER:
        if slot in enchants:
            w("    %s = {" % slot)
            for name, spirit in enchants[slot]:
                w("        { %s, %d }," % (lua_str(name), spirit))
            w("    },")
    w("}")
    w("")


def lua_words(items):
    for x in items:
        if ";" in x:
            raise SystemExit("';' inside %r would split it" % x)
    return lua_str(";".join(items))


def category_ids_and_names(cat, db):
    ids = list(cat.get("ids", []))
    names = list(cat.get("names", []))
    pick = CONSUMABLE_GROUPS.get(cat["key"])
    if pick:
        for c in db["consumables"]:
            if not pick(c):
                continue
            for eff in c.get("itemEffects") or []:
                b = eff.get("buffId")
                if b and b not in ids:
                    ids.append(b)
            if c["name"] not in names:
                names.append(c["name"])
    return sorted(ids), names


def category_offers(key, items):
    """Rows (level, EN name, EN effect, PT effect, PT name or None when the same)."""
    rows = []
    for en_name, pt_name, level, en, pt in HAND_OPTIONS.get(key, []):
        rows.append((level, en_name, en, pt, None if pt_name == en_name else pt_name))
    for item_id, level, kind, duration in ITEM_OPTIONS.get(key, []):
        item = items.get(item_id)
        if not item:
            raise SystemExit("consumable %d (%s) is missing from db.json" % (item_id, key))
        en, pt = effect_texts(kind, item, duration)
        rows.append((level, item["name"], en, pt, None))
    return rows


CATEGORY_LUA_HELPERS = [
    "local CATEGORY_ICONS = \"Interface" + BS + BS + "Icons" + BS + BS + "\"",
    "",
    "local function Words(packed, asSet)",
    "    if not packed then return nil end",
    "    local out = {}",
    "    for word in packed:gmatch(\"[^;]+\") do",
    "        if asSet then out[word] = true else out[#out + 1] = word end",
    "    end",
    "    return out",
    "end",
    "",
    "local function IdSet(list)",
    "    if not list then return nil end",
    "    local set = {}",
    "    for i = 1, #list do set[list[i]] = true end",
    "    return set",
    "end",
    "",
    "local function Category(key, icon, spec)",
    "    local cat = { key = key, icon = CATEGORY_ICONS .. icon }",
    "    cat.label, cat.labelPT = spec.label[1], spec.label[2]",
    "    if spec.note then cat.note, cat.notePT = spec.note[1], spec.note[2] end",
    "    cat.ids, cat.names = IdSet(spec.ids), Words(spec.names, true)",
    "    cat.camp, cat.campText = Words(spec.camp), Words(spec.campText)",
    "    cat.text, cat.foodText = spec.text, spec.foodText",
    "    cat.optional, cat.catchAll = spec.optional, spec.catchAll",
    "    if spec.offers then",
    "        cat.options = {}",
    "        for i, o in ipairs(spec.offers) do",
    "            cat.options[i] = { o[2], o[1], o[3], o[4], o[5] or o[2] }",
    "        end",
    "    end",
    "    local all = Guide.BuffCategories",
    "    all[#all + 1] = cat",
    "end",
]


def emit_categories(w, db, items):
    w("-- Buff categories, in display and matching order. Each Category() call below")
    w("-- turns its compact spec into the shape the Buffs code reads: ids and names")
    w("-- become sets, camp / campText lists (words packed with ';'), label and note")
    w("-- pairs become label/labelPT and note/notePT, and each offer")
    w("-- { level, name, effect, effect PT, name PT or nil } becomes an option")
    w("-- { name, level, effect, effect PT, name PT }.")
    w("Guide.BuffCategories = {}")
    for line in CATEGORY_LUA_HELPERS:
        w(line)
    w("")
    for cat in CATEGORIES:
        key = cat["key"]
        ids, names = category_ids_and_names(cat, db)
        flags = [f for f in ("optional", "catchAll") if cat.get(f)]
        head = "Category(%s, %s, {" % (lua_str(key), lua_str(cat["icon"]))
        if flags:
            head += " " + " ".join("%s = true," % f for f in flags)
        w(head)
        w("    label = { %s, %s }," % (lua_str(cat["label"][0]), lua_str(cat["label"][1])))
        if cat.get("note"):
            w("    note = { %s, %s }," % (lua_str(cat["note"][0]), lua_str(cat["note"][1])))
        patterns = [(f, cat[f]) for f in ("text", "foodText") if cat.get(f)]
        if patterns:
            w("    " + " ".join("%s = %s," % (f, lua_str(v)) for f, v in patterns))
        packed = [(f, cat[f]) for f in ("camp", "campText") if cat.get(f)]
        for field, words in packed:
            w("    %s = %s," % (field, lua_words(words)))
        if names:
            w("    names = %s," % lua_words(names))
        if ids:
            w("    ids = { %s }," % ", ".join(str(i) for i in ids))
        offers = category_offers(key, items)
        if offers:
            w("    offers = {")
            for level, name, en, pt, pt_name in offers:
                cells = [str(level), lua_str(name), lua_str(en), lua_str(pt)]
                if pt_name is not None:
                    cells.append(lua_str(pt_name))
                w("        { %s }," % ", ".join(cells))
            w("    },")
        w("})")
    w("")


def main(path):
    db = json.load(open(path, encoding="utf-8"))
    items = {c["id"]: c for c in db["consumables"]}

    out = []
    w = out.append
    w(HEADER)
    w("-- GENERATED by tools/gen_guide.py: do not edit by hand (change the script, run it again).")
    w("-- Regen numbers: warrior regen measured from combat logs by the WoWSims Forever team")
    w("-- (github.com/wowsims/forever, pull request #655). Enchants, consumables and buff ids:")
    w("-- wowsims db.json (assets/database/db.json). MIT License, Copyright (c) 2022 wowsims team.")
    w("-- Permission is hereby granted, free of charge, to any person obtaining a copy of this")
    w("-- software and associated documentation files, to deal in the Software without restriction")
    w("-- (full notice: THIRD_PARTY_LICENSES.txt). Levels are required levels.")
    w("local _, TRM = ...")
    w("TRM.memMarks = TRM.memMarks or {}")
    w('TRM.memMarks[#TRM.memMarks + 1] = { "start", collectgarbage("count") }')
    w("")
    w("local Guide = {}")
    w("TRM.Guide = Guide")
    w("")
    emit_formula(w)
    emit_spirit_tick(w)
    emit_suffixes(w)
    emit_enchants(w, build_enchants(db))
    emit_categories(w, db, items)

    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(out) + "\n")
    print("wrote", os.path.normpath(OUT))
    check_suffixes(db)


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit(__doc__)
    main(sys.argv[1])
