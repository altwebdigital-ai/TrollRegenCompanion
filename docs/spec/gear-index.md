# Gear index and item scoring — behaviour spec
Replaces: `Gear.lua` lines 1-705 (whole file). Status: inherited from Troll Regen Meter (slots, pools, index, list filters, sorts, equipped reading, link stats, target/next upgrade), TRM-old additions (weapon/armor type switches, mail/leather level caps, quest-level estimate), TRC additions (Spirit + Tank score, source kinds and the "From:" filter, reputation sources, slim items, TankBis integration, `keepMail`, bounded link-stat cache).

## 1. Purpose
Turn the scanner's saved records (scanner.md 6.2) into "item tables" grouped by gear slot ("pools"), score every item with one number, filter and sort the list the player sees per slot, read the stats of any item link (equipped gear, tooltips, auctions) and describe what the player wears now. It is the item model every other TRC module and SpiritWatch use.

## 2. Behaviour

### 2.1 Slots (`TRM.Slots`) — ordered list, game facts
Each entry has `key`, `label`, `inv` (inventory slot ID), optional `pool` (the list an entry reads; default = its key), optional `weapon` ("1H"/"2H") or `offhand` ("weapon"/"shield").
| # | key | label | inv | pool | extra |
|---|---|---|---|---|---|
| 1 | Head | Head | 1 | Head | |
| 2 | Neck | Neck | 2 | Neck | |
| 3 | Shoulder | Shoulder | 3 | Shoulder | |
| 4 | Back | Back | 15 | Back | |
| 5 | Chest | Chest | 5 | Chest | |
| 6 | Wrist | Wrist | 9 | Wrist | |
| 7 | Hands | Hands | 10 | Hands | |
| 8 | Waist | Waist | 6 | Waist | |
| 9 | Legs | Legs | 7 | Legs | |
| 10 | Feet | Feet | 8 | Feet | |
| 11 | Finger0 | Ring 1 | 11 | Finger | |
| 12 | Finger1 | Ring 2 | 12 | Finger | |
| 13 | Trinket0 | Trinket 1 | 13 | Trinket | |
| 14 | Trinket1 | Trinket 2 | 14 | Trinket | |
| 15 | OneHand | One-Hand | 16 | OneHand | weapon = 1H |
| 16 | TwoHand | Two-Hand | 16 | TwoHand | weapon = 2H |
| 17 | SecondaryHand | Off Hand | 17 | SecondaryHand | offhand = weapon |
| 18 | Shield | Shield | 17 | Shield | offhand = shield |
| 19 | Ranged | Ranged | 18 | Ranged | |

### 2.2 Pools by equip location (`TRM.PoolsForLoc(loc)`)
Returns a list of pool names, or nil for any other location.
- One-hand weapon → OneHand **and** SecondaryHand (warriors dual wield); main-hand weapon → OneHand; two-hand weapon → TwoHand; off-hand weapon → SecondaryHand; shield → Shield.
- Head, Neck, Shoulder → same name; Cloak → Back; Chest and Robe → Chest; Wrist; Hand → Hands; Waist; Legs; Feet; Finger → Finger; Trinket → Trinket; Ranged, Ranged (right), Thrown → Ranged.
- Held-in-off-hand, tabard, shirt, bags, etc. → nil.

### 2.3 Weapon and armor type switches (`TRM.TYPE_DEFS`, `TRM:TypeEnabled`, `TRM:SetTypeEnabled`, `TRM:ItemTypeAllowed`)
1. `TRM.TYPE_DEFS` has two ordered groups; each entry: `key`, `label`, `class`, `sub`, optional `default`.
   - weapons (class 2): axe1 "One-Handed Axes" sub 0; mace1 "One-Handed Maces" 4; sword1 "One-Handed Swords" 7; axe2 "Two-Handed Axes" 1; mace2 "Two-Handed Maces" 5; sword2 "Two-Handed Swords" 8; polearm "Polearms" 6; staff "Staves" 10; dagger "Daggers" 15; fist "Fist Weapons" 13; bow "Bows" 2; crossbow "Crossbows" 18; gun "Guns" 3; thrown "Thrown" 16.
   - armor (class 4): cloth "Cloth" sub 1 **default off**; leather "Leather" 2; mail "Mail" 3; plate "Plate" 4; shield "Shields" 6.
2. `TypeEnabled(def)`: the saved switch `char.gear.allow[def.key]` if set (boolean); unset → on, except entries with `default = false` (cloth) → off.
3. `SetTypeEnabled(key, on)`: saves `allow[key]` as a strict boolean and invalidates the gear index.
4. `ItemTypeAllowed(item)`: true when the item is a cloak (cloaks are cloth in the item data but always pass), or has no `classID` (necks, rings, trinkets from static data), or its (class, subclass) pair is not in `TYPE_DEFS` (e.g. miscellaneous armor subclass 0, fishing poles); otherwise `TypeEnabled` of the matching entry.

### 2.4 Warrior usability and level caps
1. Item class rules in `MakeItem`: weapons with subclass 19 (wands) are refused; armor with subclass 7 or higher (librams, idols, totems, sigils, relics) is refused. Cloth and leather are not refused here.
2. Level caps (design defaults, per-character switches):
   - `TRM.MAIL_MAX_LEVEL` = **50**: with `capMail` on, mail armor whose listing level (2.5) is above 50 is refused (warriors are in plate by then), unless `keepMail` is passed.
   - `TRM.LEATHER_MAX_LEVEL` = **40**: with `capLeather` on, leather armor whose listing level is above 40 is refused (leather only while it competes with mail).
   - Caps apply to armor class only and never to cloaks.

### 2.5 Listing level (`TRM.EstimateLevel(iLevel, reqLevel)`)
1. Required level > 0 → that level.
2. Otherwise (mostly quest rewards, which have no required level): item level − 6, clamped to 1..60. The offset is 0 (item level itself, clamped) when `TRM.db.estimateQuestLevel` is false (Options → Gear list). The 6 is a design value: a quest usually sits a few levels under its reward's item level.

### 2.6 Sources
1. `TRM.SourceFor(id, bind)` — short "where from" label, first match wins:
   1. `TRM.Sources[id]` (static label: an instance short name such as "BRD", or "Quest", "Crafted", "PvP"; see data-sources.md);
   2. reputation reward from TRC's item database (`TRM.Rep:ForItem(id)`): "<faction name or ?>, <standing name>" where the standing name comes from `TRM.Rep.StandingName(rank)` (game's localised label, English fallback), e.g. "Darkspear Trolls, Honored";
   3. bind == 2 → "BoE";
   4. nil.
2. `TRM.RAID_SOURCES` = { MC, Ony, ZG, BWL, AQ20, AQ40, Naxx, World Boss, Hyjal }. `TRM:RaidHidden(item)` is true when `item.source` is one of them (raid drops are not revealed on WoW Forever yet, so they are always hidden), else false.
3. `TRM.SourceKind(item)` — one of "quest", "craft", "drop", "pvp", "rep", "boe", "other"; cached on the item as `item.kind`:
   1. If a static label exists (`TRM.Sources[id]`, else `item.known.source`, else `TRM.KnownItems[id].source`): "Quest" → quest, "Crafted" → craft, "PvP" → pvp, any other text → drop.
   2. Else, with TRC's item database (`TRM.ItemSource:Kind(id)`, priority quest > craft > rep > drop > vendor > pvp, other faction's entries ignored): a drop that binds on equip (bind 2) and whose every drop is a world drop (`TRM.ItemSource:WorldDropOnly(id)`) → boe; vendor → other; else the kind.
   3. Else bind 1 → drop; bind 2 → boe; else other.
4. `TRM.GEAR_FROM`: the "From:" filter buttons, ordered, each `{ key, EN label, PT label, EN tooltip, PT tooltip }` (texts in section 4). Keys: all, quest, craft, drop, boe, other.
5. `TRM:FromOK(item)`: saved `from` missing or "all" → true; "other" → kind is pvp, rep or other; else kind equals `from`.

### 2.7 Scoring
All weights are design defaults of the gear score (user-tunable, clamped to 0..10 by `/trm weight` and Options), not game measurements. They have been the add-on's defaults since the first version; "1 HP5 = 2 Spirit" approximates their in-combat regen equivalence (public guide data puts it near 2.2).
1. `TRM.DEFAULT_WEIGHTS` (Regen weights): spi 1.0, hp5 2.0, sta 0.75, str 0.6, agi 0.5, hit 0.5 (rating), crit 0.5 (rating), def 0.3, hitPct 6, critPct 6, armor 0, dps 3.0 (weapons: damage matters most, Spirit breaks ties).
2. `TRM:Weights()`: a table with every default key, each replaced by `TRM.db.weights[key]` when set (creates `db.weights` as an empty table when missing). Cached in `TRM.weightsCache` until invalidated.
3. `TRM:RegenScore(item)` = spi·w.spi + hp5·w.hp5 + sta·w.sta + str·w.str + agi·w.agi + hit·w.hit + crit·w.crit + def·w.def + hitPct·w.hitPct + critPct·w.critPct + armor·w.armor + dps·w.dps (missing stats = 0).
4. `TRM:ScoreTank()`: true unless `TRM.db.scoreTank` is exactly false ("Spirit + Tank" score is on by default).
5. `TRM:TankWeights()`: nil when `TRM.SpecCompare` (or its `Weights`) is missing; else `TRM.SpecCompare:Weights("prot")` (the Tank profile; its Spirit and HP5 follow the Regen weights unless set; stats: str, agi, sta, ap, critPct, hitPct, dps, armor, def, dodgePct, parryPct, blockPct, blockValue, hp5, spi — see the SpecCompare spec). Cached in `TRM.tankWeightsCache`.
6. `TRM:ItemScore(item)`: if `ScoreTank()` and tank weights exist: score = dps · (Regen dps weight) + Σ over every tank-weight stat k except dps of item[k] · tankWeight[k]. Otherwise `RegenScore(item)`.
7. `TRM:InvalidateScores()`: clears the Regen and Tank weight caches, the gear index, `TRM.equippedCache`, empties `TRM.tooltipCache` (Tooltip module) if present, and calls `TRM.TankBis:Reset()` if present.

### 2.8 Per-character settings (`TRM:GearSettings()`)
Returns `TrollRegenCompanionCharDB.gear`, creating and repairing it (section 6.2).

### 2.9 Change notifications
1. `TRM:MarkGearDirty()` (gear or level changed): clears `TRM.equippedCache`, calls `TRM.TankBis:Reset()` if present (mail/leather caps depend on level) and `TRM:RefreshGearTab()` if present. (The current file also sets an internal flag that nothing reads; drop it.)
2. `TRM:OnItemInfo()` (Core calls it on `GET_ITEM_INFO_RECEIVED`): only when the last index build counted items still loading (pending > 0): invalidate the gear index and schedule one `TRM:RefreshGearTab()` 1 second later (further calls inside that second do not schedule another).

### 2.10 Item table (`TRM:MakeItem(id, record, itemRef, keepMail)`)
Arguments: `id` (number or nil), `record` (a scanner record table, may be empty `{}`, must not be nil), `itemRef` (item ID or link; a link keeps a random suffix so the name says e.g. "of the Whale"), `keepMail` (true = skip the mail cap; TankBis uses it for tank staples that are mail).
1. Read `TRM.API.GetItemInfo(itemRef or id)`. No name, placeholder name ("Item N"/"Item #N"), or no/empty equip location → return `nil, "notready"`.
2. `id` missing → parse it from the returned link ("item:N").
3. No pools for the equip location, or the class rule 2.4.1 fails → return nil.
4. Compute the listing level (2.5) from item level and required level (both default 0); apply the caps (2.4.2) → nil.
5. Build the item (field list in 5.3) taking stats from the record: spi ← 1, sta ← 2, str ← 3, agi ← 4, armor ← 5, hp5 ← 6, hit ← 7, crit ← 8, def ← 9, hitPct ← 10, critPct ← 11, dps ← 15, ap ← 16, dodgePct ← 17, parryPct ← 18, blockPct ← 19, blockValue ← 20 (missing = 0). Record positions 12-14 are not used: item level, required level, quality, icon and bind come from the game.
6. Make it slim (2.11), set `score = ItemScore(item)`, return `item, pools`.

### 2.11 Slim items (`TRM.SlimItem(src)`)
Returns a new table with every field of `src` except: stat fields equal to 0 (spi, sta, str, agi, armor, hp5, hit, crit, def, hitPct, critPct, dps, ap, dodgePct, parryPct, blockPct, blockValue) and `twoHand` / `estimated` equal to false. Reading any of those stat names on the result gives 0 (not nil); reading the dropped flags gives nil. Callers rely on this (they compare `item.spi > 0` without nil checks). Purpose: memory (most items carry 3-6 stats).

### 2.12 Building the index (`TRM:BuildGearIndex()`)
Returns `index` (pool name → list of item tables) and `pending` (number of items still loading). Cached in `TRM.gearIndex` until someone sets it to nil; a cached call returns the cached index and the pending count of that build.
1. For every saved record in `TRM.db.items`:
   - item info not loaded (rules of 2.10.1) → pending + 1, unless the ID is in `TRM.KnownItems`;
   - name fails `TRM.IsFakeItem` / `TRM.IsExcludedItem`, or `TRM.WarriorAllowed(id)` is false → **the record is deleted from the saved list**;
   - name contains the other faction's Alterac Valley word ("Frostwolf" for Alliance players, "Stormpike" for everyone else) → skipped (kept saved for alts);
   - else `MakeItem(id, record)`; if an item results, `item.source = SourceFor(id, bind) or KnownItems[id].source`, and the item is appended to each of its pools.
2. TankBis items: if `TRM.TankBis.IndexItems` exists, call it with the saved items and the known items; it returns extra items (each with a `pools` list) and a waiting count, which is always added to pending. Each extra item not already added is appended to its pools when (Spirit + Tank score is on, or it has Spirit > 0 or HP5 > 0), its name passes the fake/excluded filters and does not contain the other faction's word.
3. Known items (`TRM.KnownItems`) not already added become static items: pools from their `loc`; refused when type "Mail" with `capMail` and listing level > 50, or "Leather" with `capLeather` and > 40. Fields as 5.3 plus `static = true`, `known = <the known entry>`, `link = nil`, quality = `q` or 3, icon from `C_Item.GetItemIconByID(id)` or the question-mark icon (`Interface\Icons\INV_Misc_QuestionMark`), `armorType = type`, classID 4 and subclass Cloth 1 / Leather 2 / Mail 3 / Plate 4 / Shield 6 when `type` is one of those (else no class), `estimated` = no required level, `source = SourceFor(id, bind) or known source`. Slimmed and scored.
4. Ranked insignia: in each pool, among items whose name is "<base> Rank <n>" and whose base contains "Insignia" (Stormpike/Frostwolf Insignia), only the highest rank of each base stays (first one kept on equal ranks); all other items stay.
5. List order inside a pool is build order (not sorted); the saved-items loop order is not defined.

### 2.13 The list for a slot (`TRM:GearList(slot, forDisplay)`)
1. Source list: `index[slot.pool or slot.key]` (empty if none).
2. An item is kept when all hold: (`hp5` setting on, or item Spirit > 0); (`hideAbove` off, or item level ≤ player level); not `RaidHidden`; `ItemTypeAllowed`; `FromOK`; not hidden by the player, unless `forDisplay` and `showHidden` are both on.
3. Each kept item gets `item.hidden` = the player's hidden mark (true or nil).
4. Sorted by the saved `sort` (unknown values → score):
   | key | label | order |
   |---|---|---|
   | score | Score | score high→low, then level low→high |
   | spirit | Spirit | Spirit high→low, then score high→low |
   | level | Level | level high→low, then score high→low |
   | bind | BoE first | bind-on-equip (bind 2) first, then score high→low |
   `TRM.GEAR_SORTS` lists them in that order as `{ key, EN label }`.

### 2.14 Target and next upgrade (`TRM:BestForSlot(slot, level, useFrom)`)
Returns `best, nextUp, manual`; nil when the pool has no list.
1. Manual target: if `targets[slot.key]` holds an item ID present in the pool list (no other filter), that item is `best` and `manual` = true.
2. Otherwise `best` = the highest score among items that are not hidden, pass the HP5 setting, have level ≤ `level`, are not raid-hidden, pass `ItemTypeAllowed`, and (when `useFrom`) pass `FromOK`; first one wins ties.
3. `nextUp` = among items passing the same filters with level in (`level`, `level` + 10] and score strictly above best's score (0 when no best), the one with the lowest level (first on ties).

### 2.15 Stats of a link (`TRM:LinkStatsRaw(link)`, `TRM:LinkStats(link)`)
1. `LinkStatsRaw(link)` reads `TRM.API.GetItemStats(link)` (empty when the link or API is missing) into: spi, sta, str, agi (main stats); hp5 (`ITEM_MOD_HEALTH_REGEN_SHORT`, else `..._REGENERATION_SHORT`); hit (`ITEM_MOD_HIT_RATING_SHORT`), crit (`ITEM_MOD_CRIT_RATING_SHORT`), def (`ITEM_MOD_DEFENSE_SKILL_RATING_SHORT`); dps; armor (`RESISTANCE0_NAME`); ap (attack power + melee attack power); blockValue (`ITEM_MOD_BLOCK_VALUE_SHORT`); hitPct, critPct, dodgePct, parryPct, blockPct start at 0.
2. Then the link's tooltip (`C_TooltipInfo.GetHyperlink`, protected call) "Equip:" lines (case-insensitive start): HP5 from "N health per 5" or "N health every 5" (summed); hit % "chance to hit by X%"; crit % "critical strike by X%"; dodge %, parry %, block % (same phrases as the scanner), all summed; attack power "+N attack power" and block value "block value of your shield by N" only when the stat table gave 0 (the first such line sets it). Tooltip defense is not read here.
3. hp5 = max(stat-table HP5, tooltip HP5); `score = ItemScore(result)`. Returns the table (fields in 5.4).
4. `LinkStats(link)`: nil link → `LinkStatsRaw(nil)` (all zeros). Otherwise the stats of each link are read once and kept (a link's stats never change); at most **500** links are kept: when full, the whole cache is emptied before adding. The score is recomputed on every call (weights can change) and written into the returned (shared) table. The cache is registered in `TRM.memCaches` as "Item link stats (LinkStats)".

### 2.16 What is worn (`TRM:EquippedSpirit()`)
1. For every entry of `TRM.Slots` read `GetInventoryItemLink("player", inv)`.
2. Weapon rows: the main-hand item shows only on the row that matches it (Two-Hand row only for a two-hand weapon, One-Hand row only otherwise). Off-hand rows: a shield shows only on the Shield row, anything else only on the Off Hand row. (Requires the instant item-info API; without it both rows get the link.)
3. Each row: `{ link, spi, score }` from `LinkStats(link)`; no link → `{ link = nil, spi = 0, score = 0 }`.
4. Total Spirit = sum of `spi` over rows with a link, each inventory slot counted once.
5. Returns `byKey` (slot key → row) and `total`. Callers keep the first value in `TRM.equippedCache` (see 5).

### 2.17 `TRM:ItemSpirit(link)`
Spirit from the link's stat table, 0 when the link, API or table is missing. No caller uses it (may be dropped).

## 3. Inputs (WoW API and events)
| Input | Use |
|---|---|
| `TRM.API.GetItemInfo`, `TRM.API.GetItemStats` (Core aliases) | item info and stats |
| `GetItemInfoInstant` / `C_Item.GetItemInfoInstant` | weapon/off-hand row split |
| `C_TooltipInfo.GetHyperlink` | "Equip:" lines of links |
| `C_Item.GetItemIconByID` | icon of static known items |
| `GetInventoryItemLink("player", inv)` | worn gear |
| `UnitLevel("player")`, `UnitFactionGroup("player")` | level filter; other faction's AV gear |
| `C_Timer.After` | 1 s refresh after item info |
| Core: `TRM.IsFakeItem`, `TRM.IsExcludedItem`, `TRM.WarriorAllowed`; data: `TRM.Sources`, `TRM.KnownItems`; `TRM.ItemSource`, `TRM.Rep`, `TRM.SpecCompare`, `TRM.TankBis`, `TRM.RefreshGearTab` | other modules |
| Saved: `db.weights`, `db.scoreTank`, `db.estimateQuestLevel`, `db.items`, `char.gear` | settings and data |
No events are registered here (Core forwards `PLAYER_EQUIPMENT_CHANGED` / `PLAYER_LEVEL_UP` → `MarkGearDirty`, `GET_ITEM_INFO_RECEIVED` → `OnItemInfo`).

## 4. Outputs (frames, texts; EN / PT table)
No frames. Labels shown by the Gear finder, Options, BiS and tooltips (PT comes from `Data\Locale.lua` EXACT unless inline):
| Text | EN | PT | Note |
|---|---|---|---|
| slot labels | Head, Neck, Shoulder, Back, Chest, Wrist, Hands, Waist, Legs, Feet, Ring 1, Ring 2, Trinket 1, Trinket 2, One-Hand, Two-Hand, Off Hand, Shield, Ranged | Cabeça, Pescoço, Ombros, Costas, Peito, Pulsos, Mãos, Cintura, Pernas, Pés, Anel 1, Anel 2, Berloque 1, Berloque 2, Uma mão, Duas mãos, Mão secundária, Escudo, À distância | game slot vocabulary (also in the old add-on; one natural expression) |
| weapon types | One-Handed Axes, One-Handed Maces, One-Handed Swords, Two-Handed Axes, Two-Handed Maces, Two-Handed Swords, Polearms, Staves, Daggers, Fist Weapons, Bows, Crossbows, Guns, Thrown | Machados de uma mão, Maças de uma mão, Espadas de uma mão, Machados de duas mãos, Maças de duas mãos, Espadas de duas mãos, Armas de haste, Cajados, Adagas, Armas de punho, Arcos, Bestas, Armas de fogo, Armas de arremesso | game skill names (also in TRM-old) |
| armor types | Cloth, Leather, Mail, Plate, Shields (switch); armorType values Cloth, Leather, Mail, Plate, Shield | Tecido, Couro, Malha, Placas, Escudos / Escudo | game terms |
| sort labels | Score, Spirit, Level | Pontuação, Espírito, Nível | single generic words |
| sort label | BoE on top (new wording; replaces inherited text "BoE first") | BoE no topo | add the new key to Locale |
| bind text (`bindText`) | BoP, BoE, BoU, Quest (empty for none) | BoP, BoE, BoU, Missão | standard abbreviations |
| source labels | "BoE"; "<faction>, <standing>"; static labels (data-sources.md) | translated by `TRM.Translate` where Locale has them (Quest → Missão, Crafted → Fabricado, World Boss → Chefe mundial) | |
| From: all | All — tooltip "Every source" | Todos — "Todas as fontes" | TRC text |
| From: quest | Quest — "Quest rewards (TRC's item database)" | Missão — "Recompensas de missão (banco de itens do TRC)" | TRC text |
| From: craft | Craft — "Crafted by a profession (TRC's item database)" | Craft — "Feitos por profissão (banco de itens do TRC)" | TRC text |
| From: drop | Drop — "Dungeon, raid and boss drops" | Drop — "Drops de masmorra, raide e chefe" | TRC text |
| From: boe | BoE / AH — "Bind on equip with no known source: world drops, buy them on the auction house" | BoE / AH — "Vincula ao equipar sem fonte conhecida: drops do mundo, compre na casa de leilões" | TRC text |
| From: other | Other — "PvP, reputation, vendors and unknown sources" | Outros — "PvP, reputação, vendedores e fontes desconhecidas" | TRC text |
| memory report cache name | Item link stats (LinkStats) | (EN only) | `/trc mem` |

## 5. Public contract

### 5.1 Names
| Name | Args → returns | Users |
|---|---|---|
| `TRM.Slots` | ordered list (2.1) | QuestSource, TierSets, UI/Tabs/Bis, UI/Tabs/Gear, UI/Tabs/Home, UI/Tabs/Upgrades |
| `TRM.PoolsForLoc(loc)` | equip location → list of pool names or nil | UI/Tabs/Home |
| `TRM.TYPE_DEFS` | 2.3 | Craft, Options, UI/Book, UI/Tabs/Upgrades |
| `TRM:TypeEnabled(def)` | def entry → boolean | Craft, Options, UI/Book, UI/Tabs/Upgrades |
| `TRM:SetTypeEnabled(key, on)` | saves switch, clears index | Options, UI/Book |
| `TRM:ItemTypeAllowed(item)` | item table → boolean | Craft, QuestSource, Tooltip, UI/Tabs/Bis, UI/Tabs/Dungeons, UI/Tabs/Farm; **[SW]** Market |
| `TRM.SourceFor(id, bind)` (plain function) | → label string or nil | TankBis, TierSets, Wishlist, UI/Tabs/Bis; **[SW]** Ledger, Market |
| `TRM:RaidHidden(item)` | reads `item.source` → boolean | TankBis, UI/Tabs/Bis |
| `TRM.RAID_SOURCES` | label set | this module only |
| `TRM.MAIL_MAX_LEVEL` (50), `TRM.LEATHER_MAX_LEVEL` (40) | numbers | Options, TankBis / Options, UI/Tabs/Bis |
| `TRM.EstimateLevel(iLevel, reqLevel)` (plain) | → integer level | UI/Tabs/Wishlist |
| `TRM.DEFAULT_WEIGHTS` | weight table (2.7.1) | Core (`/trm weight` key check), UI/Tabs/Gear (custom-weights hint) |
| `TRM:Weights()` | → weight table | Core, Options, SpecCompare, UI/Tabs/Bis, UI/Tabs/Gear |
| `TRM.weightsCache`, `TRM.tankWeightsCache` | caches; set to nil to invalidate | Optimize |
| `TRM:InvalidateScores()` | no return | Core, Options, SpecCompare, UI/Tabs/Gear |
| `TRM:RegenScore(item)` | → number | SpecCompare |
| `TRM:ScoreTank()` | → boolean | Options, UI/Tabs/Gear, UI/Tabs/Home, UI/Tabs/Upgrades |
| `TRM:TankWeights()` | → table or nil | UI/Tabs/Bis, UI/Tabs/Gear |
| `TRM:ItemScore(item)` | → number | Export, TankBis, TierSets, UI/CalcWindow, UI/Tabs/Bis, UI/Tabs/Gear, UI/Tabs/Home |
| `TRM.SourceKind(item)` (plain) | → kind string; caches `item.kind` | Wishlist, UI/Tabs/Gear, UI/Tabs/Wishlist |
| `TRM.GEAR_FROM`, `TRM:FromOK(item)` | 2.6.4-5 | UI/Tabs/Gear / this module |
| `TRM:GearSettings()` | → the per-character table (6.2) | Options, TankBis, UI/Tabs/Bis, UI/Tabs/Gear |
| `TRM:MarkGearDirty()` | no return | Core, Dungeons |
| `TRM:OnItemInfo()` | no return | Core |
| `TRM.SlimItem(src)` (plain) | → slim copy | TankBis, TierSets |
| `TRM:MakeItem(id, record, itemRef, keepMail)` | → `item, pools` / `nil, "notready"` / `nil` | TankBis (`keepMail` true), TierSets, Tooltip; **[SW]** Market (`MakeItem(nil, savedRecord, savedLink)`), Ledger (presence check) |
| `TRM:BuildGearIndex()` | → `index, pending` | Craft, QuestSource, TankBis, UI/Tabs/Bis, UI/Tabs/Gear, UI/Tabs/Home |
| `TRM.gearIndex` | cache; set to nil to invalidate | Scanner, Optimize, Options, UI/Tabs/Gear |
| `TRM.GEAR_SORTS` | `{ key, label }` list | UI/Tabs/Gear |
| `TRM:GearList(slot, forDisplay)` | → sorted list | Options, UI/Tabs/Gear |
| `TRM:BestForSlot(slot, level, useFrom)` | → `best, nextUp, manual` | UI/Tabs/Bis, UI/Tabs/Gear |
| `TRM:LinkStats(link)` | → stat table (5.4) | Core, QoL, Smart, SpecCompare, UI/CalcWindow, UI/Tabs/Bis, UI/Tabs/Farm, UI/Tabs/Home; **[SW]** UI |
| `TRM:LinkStatsRaw(link)` | → fresh stat table | TankBis, TierSets |
| `TRM:EquippedSpirit()` | → `byKey, total` (5.5) | Dungeons, QuestSource, Tooltip, UI/Tabs/Bis, UI/Tabs/Gear, UI/Tabs/Home; **[SW]** Market, UI |
| `TRM.equippedCache` | holds `EquippedSpirit()`'s first value; filled lazily by callers, cleared (nil) by `MarkGearDirty`, `InvalidateScores`, Optimize | Dungeons, Optimize, Tooltip; **[SW]** Market, UI (read and fill) |
| `TRM:ItemSpirit(link)` | → number | none |
| `TRM.memCaches["Item link stats (LinkStats)"]` | `{ getter, clearer }` | Optimize |
SpiritWatch also uses `TRM.Scanner.EvaluateLink` and `TRM.Scanner.WarriorSlotOK` (scanner.md).

### 5.2 Item pools
Pool names are a contract: Head, Neck, Shoulder, Back, Chest, Wrist, Hands, Waist, Legs, Feet, Finger, Trinket, OneHand, TwoHand, SecondaryHand, Shield, Ranged. SpiritWatch iterates `pools` and passes each name to TRC's auction baseline.

### 5.3 Item table fields
| Field | Type | Meaning |
|---|---|---|
| `id` | number | item ID **[SW]** |
| `name` | string | name (with suffix when built from a link) **[SW]** |
| `link` | string or nil | item link (nil for static known items) **[SW]** |
| `quality` | number | game quality (default 1; static default 3) **[SW]** |
| `iLevel`, `reqLevel` | number | item level, required level (0 = none) |
| `level` | number | listing level (2.5) **[SW]** |
| `estimated` | true or nil | level was estimated (no required level) |
| `icon` | texture ID/path | |
| `bind` | number | 0 none, 1 BoP, 2 BoE, 3 BoU, 4 quest **[SW]** |
| `bindText` | string | "BoP", "BoE", "BoU", "Quest" or "" |
| `spi`, `sta`, `str`, `agi`, `armor`, `hp5`, `hit`, `crit`, `def`, `hitPct`, `critPct`, `dps`, `ap`, `dodgePct`, `parryPct`, `blockPct`, `blockValue` | number (0 when absent) | stats, units as the record (scanner.md 6.2) **[SW reads spi, hp5]** |
| `armorType` | string or nil | "Cloth", "Leather", "Mail", "Plate", "Shield" for armor other than cloaks |
| `twoHand` | true or nil | two-hand weapon |
| `classID`, `subclassID` | number or nil | game item class / subclass |
| `equipLoc` | string | `INVTYPE_*` **[SW]** |
| `score` | number | `ItemScore` at build time **[SW]** |
| `source` | string or nil | set by the index builder and by callers (SpiritWatch writes it from `SourceFor`) **[SW]** |
| `kind` | string | cached `SourceKind` |
| `hidden` | true or nil | set by `GearList` |
| `static`, `known` | true / table | static known items only |
| `pools` | list | on TankBis items only |

### 5.4 Link stat table (`LinkStats` / `LinkStatsRaw`)
Fields: spi, sta, str, agi, hp5, hit, crit, def, hitPct, critPct, dps, armor, ap, dodgePct, parryPct, blockPct, blockValue, score — all numbers. `LinkStats` returns a shared cached table: callers must not modify it.

### 5.5 `EquippedSpirit` result
`byKey[slotKey] = { link = string or nil, spi = number, score = number }` for all 19 slot keys of 2.1; `total` = number. SpiritWatch reads `link` and `score` of Finger0/Finger1, Trinket0/Trinket1, OneHand, TwoHand, SecondaryHand, Shield and the other pool-named keys.

## 6. Saved data

### 6.1 `TrollRegenCompanionDB` (`TRM.db`)
| Key | Type | Read/written here |
|---|---|---|
| `items` | ID → record | read; entries failing name/class filters are **deleted** by `BuildGearIndex` |
| `weights` | stat key → number (0..10) | read; created as `{}` by `Weights()`; written by Core / Options |
| `scoreTank` | boolean or nil | read (nil = on) |
| `estimateQuestLevel` | boolean | read (default true in Core; false = no −6 offset) |
| `lang` | "en"/"pt" | read indirectly for PT labels |

### 6.2 `TrollRegenCompanionCharDB.gear` (`TRM.char.gear`)
Created on first use with: `sort` = "score", `hideAbove` = false, `hp5` = true, `showHidden` = false, `hidden` = {}, `targets` = {}. Repaired on every call: `hidden`, `targets`, `allow` created when missing; `hp5` nil → true; `capLeather` nil → true; `capMail` nil → true. Migration: a legacy `leather` = false becomes `allow.leather` = false when `allow.leather` is unset; the `leather` key is then always deleted.
| Key | Type | Meaning |
|---|---|---|
| `sort` | string | score / spirit / level / bind (the Gear tab may also store header sort keys) |
| `hideAbove` | boolean | hide items above the player's level |
| `hp5` | boolean | show HP5-only items (false = only items with Spirit) |
| `showHidden` | boolean | show the player's hidden items (marked) |
| `hidden` | item ID → true | items the player hid |
| `targets` | slot key → item ID | manual target per slot |
| `allow` | type key → boolean | weapon/armor type switches (2.3) |
| `capMail`, `capLeather` | boolean | level caps (2.4) |
| `from` | string or nil | "From:" filter key (nil = all) |
Other modules keep their own keys in the same table (`sortDesc` by the Gear tab; `bisPreset`, `bisWeapon`, `bisMode`, `bisPicks`, `bisHitCap`, `bisLevel`, `bisNoEpic` by BiS); `GearSettings` must not remove unknown keys.

## 7. Edge cases and guards
1. Not-yet-cached items: `MakeItem` returns `nil, "notready"`; the index counts them as pending (except known items, which have a static stand-in) and `OnItemInfo` rebuilds once data arrives.
2. `MakeItem` with a nil record errors: callers pass `{}` when they have no record.
3. Static known items skip the fake-name and other-faction filters and ignore `keepMail`.
4. Without the instant item-info API, `EquippedSpirit` puts the main-hand link on both weapon rows and the off-hand link on both off-hand rows.
5. Without `TRM.SpecCompare`, the score falls back to the Regen score even when Spirit + Tank is on.
6. Tooltip reads are protected calls; a failure means no tooltip stats.
7. The link-stat cache is bounded to 500 entries (emptied wholesale when full).
8. Faction unknown (rare at login) is treated as Horde for the AV filter.
9. Language switching: labels are translated at display time by the UI; nothing here caches translated text.

## 8. Notes for the rewrite
- Must not change: every name in 5.1 marked [SW] and their argument order and return conventions; item field names (5.3); pool names (5.2); slot keys (2.1); the `EquippedSpirit` shape; the plain-function (no self) style of `SourceFor`, `SourceKind`, `EstimateLevel`, `PoolsForLoc`, `SlimItem`; the "zero stat reads as 0" behaviour; saved keys (6).
- Game facts with one natural expression: slot IDs, `INVTYPE_*` names, class/subclass numbers, stat-table keys, the game's slot and weapon-type names (better: read them from the client's own global strings so PT clients see the game's words).
- Safe to change: internal caching, the 500-link bound, the insignia de-duplication method (keep the rule), sort tie-breaks if documented, removal of `ItemSpirit` and of the unused dirty flag.
- Weights and the 50/40 caps and the −6 offset are design defaults, not measurements: they may be retuned, but changing them changes every score shown.
- Open questions: `BestForSlot` ties and index order depend on table iteration order (not deterministic); consider a stable tie-break (lower ID). `SourceFor` depends on `TRM.Sources`, which is to be removed (data-sources.md 9): its first step should become a label derived from TRC's item database.
