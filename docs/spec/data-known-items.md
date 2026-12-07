# Static known items (`Data/KnownItems.lua`) — behaviour spec
Replaces: `Data/KnownItems.lua` lines 1-24 (whole file). Status: inherited from Troll Regen Meter. Apart from the copyright line, lines 2-24 are byte-identical to the original add-on's file (and TrollRegenMeter-old's). **This file must not be kept**; section 9 says what replaces it.

## 1. Purpose
Let a few WoW Forever items appear in the gear lists before the player's client has received their data (Forever used to hide new items from the client until someone looted them), using hand-entered stats.

## 2. Behaviour
1. One global table `TRM.KnownItems`: item ID → entry. Loaded before Core (TOC order: Guide, **KnownItems**, Sources, ...). No code, no events.
2. Entry fields: `name` (string), `loc` (`INVTYPE_*` equip location), `type` (armor type name: Cloth/Leather/Mail/Plate/Shield), `q` (quality), `ilvl`, `req` (required level), `bind` (1 BoP, 2 BoE), stat fields using the item-table names (`spi`, `sta`, `str`, `agi`, `armor`, `hp5`, `hit`, `crit`, `def`, `hitPct`, `critPct`, `dps`, `ap`, `dodgePct`, `parryPct`, `blockPct`, `blockValue`; absent = 0), `source` (free text "Boss, Dungeon").
3. Current content: 2 entries, both plate, rare, bind on pickup:
   | ID | Item | Slot | ilvl / req | Stats | Source text |
   |---|---|---|---|---|---|
   | 280073 | Burnished Pridescales | chest | 61 / 56 | Spirit 19, Stamina 16, Strength 16, hit 1 %, armor 637 | a boss of Blackmaw Hold |
   | 280010 | Gargantuan Wristguards | wrist | 58 / 58 | Spirit 5, Stamina 11, hit 0.8 %, armor 287 | a boss of The Shaper's Terrace (marked as reported) |

## 3. Inputs (WoW API and events)
None.

## 4. Outputs (frames, texts; EN / PT table)
Only through the gear lists: the item name (game data) and, as a last fallback, the source text. No translated strings.

## 5. Public contract
`TRM.KnownItems[id] → entry or nil`. Readers (grep of TRC and SpiritWatch; SpiritWatch does not read it):
| Reader | Use |
|---|---|
| Scanner.lua | after the ID walk, every known ID not yet saved is queued for evaluation (probe) |
| Gear.lua `BuildGearIndex` | saved items still loading are not counted as pending when they are known; known items not otherwise listed become static item tables (`static = true`, `known = entry`), subject to the mail/leather caps; `source` fallback |
| Gear.lua `SourceKind` | `item.known.source` or the entry's `source` → kind "drop" (any text other than Quest/Crafted/PvP) |
| TankBis.lua | passed to `TankBis:IndexItems`; `source` fallback for tank items |

## 6. Saved data
None.

## 7. Edge cases and guards
1. Readers treat a missing table as empty.
2. Static entries skip the fake-name and other-faction filters and the `keepMail` option (gear-index.md 7.3).
3. Static entries have no link: tooltips and the auction house cannot use them; icon comes from `C_Item.GetItemIconByID` or the question-mark icon.

## 8. Notes for the rewrite
- Do not keep or re-type this table.
- What must keep working if a replacement is built: the scanner's probing of Forever IDs, the "not pending" exemption, and the static stand-in item shape (`static`, `known`, gear-index.md 5.3).

## 9. Data provenance and regeneration
1. **Both items are in wowsims db.json and in TRC's `Data/ItemDB.lua`:**
   - 280073: db.json gives plate chest, required level 56, item level 61, quality 3, Strength 16, Stamina 16, Spirit 19, hit index 17 = 10 (observed scale: 10 = 1 %), armor 637; dropped by the NPC "Unbound Spirit" in zone 16554 (Blackmaw Hold). Matches the hand entry. ItemDB: one drop source (NPC 247231, zone 16554). Not in `Data/TankItems.lua`.
   - 280010: db.json gives plate wrist, required level 58, **item level 63** (the hand entry says 58), quality 3, Stamina 11, Spirit 5, **attack power 20** (index 14; index 15 also 20, likely ranged attack power) which the hand entry lacks, hit index 17 = 8 (0.8 %), armor 287; dropped by "Titanosaur" in zone 16667 (The Shaper's Terrace). ItemDB: one drop source (NPC 253201, zone 16667). Also in `Data/TankItems.lua`, so TankBis already lists it with live game data.
   - db.json has no bind type; the game supplies it at run time.
2. Both IDs lie in the scanner's first walk range (270000-290000) and both are also in `Data/Sources.lua`; the hand-entered `source` texts are never shown today because `SourceFor` finds the Sources label first.
3. **Recommendation: drop `Data/KnownItems.lua` with no replacement data file.**
   - The scanner's probe step should take its extra IDs from `TRM.ItemDB` (every item ID ≥ 200000 that is not saved and unknown to the client's instant item data), which covers these two and every other Forever item wowsims knows (436 warrior Spirit/HP5 Forever items in the current db.json).
   - Items appear when the client can describe them (live game data, correct item level and stats), as all other items do.
4. **If static stand-ins are still wanted** for items the client cannot describe yet, generate them instead of typing them: a script reads db.json, keeps Forever IDs (≥ 200000) that are warrior-usable gear with Spirit (stat 13) or HP5 (stat 39) > 0, and writes ID → { name, loc from `type`/`handType`/`weaponType`, type from `armorType` (1 Cloth, 2 Leather, 3 Mail, 4 Plate; weaponType 7 = Shield), q = `quality`, ilvl = `scalingOptions["0"].ilvl`, req = `reqLvl`, stats mapped from `scalingOptions["0"].stats` (0 Str, 1 Agi, 2 Sta, 13 Spirit, 14 Attack Power, 17 hit (÷10 = %), 22 Defense, 24 Block Value, 27 Armor, 39 HP5; verify the percent scales against in-game tooltips before trusting them) }, no bind (unknown → treat as 0), with the MIT notice; expected size: up to 436 entries. This costs memory for every player, so the probe approach in 3 is preferred.
