# Clean-room rewrite specs (phase 1)

These specs describe how every inherited part of Troll Warrior Companion (TRC 2.6.0) behaves: the parts the 2026-12-05 originality audit traced to Troll Regen Meter (the original and the "-old" variant), GuildOS and OneForAll. A new author writes the replacement code from these specs alone and never opens the old code.

Every spec uses the same sections:
1. Purpose
2. Behaviour
3. Inputs
4. Outputs: visible strings in EN and PT. A string the old add-on had word for word is marked "(new wording; replaces inherited text)".
5. Public contract
6. Saved data
7. Edge cases
8. Notes for the rewrite

The data specs add a section 9 on where the data comes from and how to regenerate it.

`[SW]` marks a name that Spirit Watch uses.

Line ranges refer to the 2.6.0 tree (commit c449cff).

## 1. Spec list

| Spec | Replaces | Origin |
|---|---|---|
| [core-foundation.md](core-foundation.md) | Core.lua 1-236: namespace, constants, API shims, aura/number/secret guards, Health, item-name filters, WarriorAllowed, Safe/Print/Confirm/SetLanguage, FormatTime/Number, defaults and their merge | TRM, TRM-old |
| [core-regen-model.md](core-regen-model.md) | Core.lua 215-410, 803-828: Spirit/HP5 reading, the regen model, Bloodrage, Current, SpiritForCombatPct, SpiritRateReport | TRM |
| [core-pull-tracking.md](core-pull-tracking.md) | Core.lua 412-443, 657-801, 830-863, 874-893: pull lifecycle (StartPull/EndPull, ticks, SampleRegen, TrackTarget), saved fight records | TRM |
| [core-events-and-slash.md](core-events-and-slash.md) | Core.lua 865-1008, 1020-1312, 1343-1355: event frame, init order, combat start/end, the complete `/trc` (`/trm`, `/regencompanion`) command set and help | TRM, TRM-old |
| [data-guide.md](data-guide.md) | Data/Guide.lua: Formula, SpiritTick, SuffixRolls/Size, Enchants, BuffCategories, plus a generator plan | TRM (byte copy) |
| [scanner.md](scanner.md) | Scanner.lua (whole file): item walk, evaluation, the 20-number record, learning, `/trc why` | TRM, TRM-old |
| [gear-index.md](gear-index.md) | Gear.lua (whole file): slots/pools, type rules, scores and weights, MakeItem, gear index, LinkStats, EquippedSpirit, BestForSlot | TRM, TRM-old |
| [export.md](export.md) | Export.lua (whole file) | TRM |
| [data-sources.md](data-sources.md) | Data/Sources.lua: drop it; the label comes from ItemDB at run time (generator as an alternative) | TRM (byte copy) |
| [data-known-items.md](data-known-items.md) | Data/KnownItems.lua: drop it; probe ItemDB's Forever IDs instead | TRM (byte copy) |
| [buffs.md](buffs.md) | Buffs.lua (whole file): aura scan, category matching, `buffState`, buff tooltip | TRM |
| [hud-pieces.md](hud-pieces.md) | UI/HUD.lua 459-470, 574-579, 686-691, 839-855, 870-881, 884-896, 968-978 | TRM, TRM-old |
| [buffs-tab-pieces.md](buffs-tab-pieces.md) | UI/Tabs/Buffs.lua 80-83, 141-146, 162-165, 240-245 | TRM (old UI/Book.lua) |
| [minimap-button.md](minimap-button.md) | Minimap.lua (whole file) | TRM |
| [character-panel.md](character-panel.md) | CharacterPanel.lua (whole file) | TRM |
| [skin-nine-hand.md](skin-nine-hand.md) | UI/Skin.lua 386-496: `Skin.Nine`, `Skin.Hand`, the corner table, `Skin.SP` (also covers `Skin.Rounded`, which sits in the same block) | GuildOS (MIT) |
| [skin-icon-list.md](skin-icon-list.md) | UI/Skin.lua 1-15, 1479-1561: `Skin.FLAT`/`BAR`, `Skin.Icon`, `Skin.List` | TRM, TRM-old |
| [book-pieces.md](book-pieces.md) | UI/Book.lua 28-53: tab/page registry, `OpenBook`, `RefreshBook` | TRM-old |
| [bis-selection.md](bis-selection.md) | UI/Tabs/Bis.lua 18-26, 42-55, 92-114, 158-333, 610-619, 693-699, 938-949, 1262-1290 | TRM (old UI/Book.lua) |
| [gear-tab-pieces.md](gear-tab-pieces.md) | UI/Tabs/Gear.lua 176-184, 927-933, 1070-1122, 1284-1294, 1326-1333, 1397-1406 | TRM, TRM-old |
| [options-blocks.md](options-blocks.md) | Options.lua 42-52, 185-262, 564-571, 1010-1047 (control builders, weight rows, settings registration and page opening); section 6 lists every option page's keys | TRM-old |
| [item-tooltip.md](item-tooltip.md) | Tooltip.lua (whole file): upgrade lines, `ItemUpgradeFor`, bag alert | TRM-old |
| [ah-baseline.md](ah-baseline.md) | AH.lua (except the coin table): `AH.ROWS`, `AH.Baseline`, Spirit Watch bridge | TRM-old |
| [money-format.md](money-format.md) | AH.lua 14-30: `TRM.Money` and the coin-icon table | OneForAll (4 lines) |

## 2. Rewrite packages (no file overlap)

Each package owns its files outright. A package that replaces only pieces of a file still owns the whole file, and no other package may edit it.

| # | Package | Files it replaces (only it may edit them) | Specs it needs (write from) | Specs it only reads (contracts of others) |
|---|---|---|---|---|
| P1 | Core and guide data | `Core.lua` (all but Azr's hit/damage-meter code at 445-655, which stays), `Data/Guide.lua` (rebuilt by the new `tools/gen_guide.py`) | core-foundation, core-regen-model, core-pull-tracking, core-events-and-slash, data-guide | gear-index (LinkStats), buffs (buffHP5Dirty), hud-pieces (OnPullEnd, SetHUDFolded), book-pieces (OpenBook) |
| P2 | Item engine | `Scanner.lua`, `Gear.lua`, `Export.lua`, delete `Data/Sources.lua` and `Data/KnownItems.lua` (optional `tools/gen_sources.py`) | scanner, gear-index, export, data-sources, data-known-items | core-foundation (API shims, WarriorAllowed, name filters), core-regen-model |
| P3 | Buffs and regen window | `Buffs.lua`, `UI/HUD.lua` (pieces), `UI/Tabs/Buffs.lua` (pieces) | buffs, hud-pieces, buffs-tab-pieces | data-guide (BuffCategories shape), core-foundation (GetBuff, CanReadAuras), core-regen-model, skin-icon-list |
| P4 | Shell, skin and character frame | `UI/Skin.lua` (pieces), `UI/Book.lua` (pieces), `Minimap.lua`, `CharacterPanel.lua` | skin-nine-hand, skin-icon-list, book-pieces, minimap-button, character-panel | core-regen-model (Current, SpiritForCombatPct), hud-pieces (ToggleHUD) |
| P5 | Gear and BiS tabs | `UI/Tabs/Bis.lua` (pieces), `UI/Tabs/Gear.lua` (pieces) | bis-selection, gear-tab-pieces | gear-index, scanner (Progress), core-regen-model, skin-icon-list, book-pieces |
| P6 | Options, tooltip, AH | `Options.lua` (pieces), `Tooltip.lua`, `AH.lua` | options-blocks, item-tooltip, ah-baseline, money-format | gear-index (MakeItem, EquippedSpirit, ItemTypeAllowed), hud-pieces (CombatCollapse) |

**Integration pass (after the packages, one owner).** This pass owns the files that every package needs to touch, so it is not a rewrite package:
- `Data/Locale.lua`: add the EXACT/PHRASES entries for the new wordings that are shown through the skin. Each package hands over its list.
- `TrollRegenCompanion.toc`:
  - remove `Data\Sources.lua` and `Data\KnownItems.lua` from the file list;
  - change Author, X-Credits and X-Website.
- `LICENSE.txt` and `THIRD_PARTY_LICENSES.txt`.
- The file headers.
- The changelog in `Data/Help.lua`, the version bump and the commit.

**Name rule during the rewrite.** Every package keeps all the public names listed in its specs' section 5 exactly as they are: method versus dot-call form, argument order, return values and returned-table fields. Each file's local alias for the namespace (`TRM`) belongs to that file alone, so a package may rename it inside its own files. Renaming the shared public names (`TRM:*`, `/trm`, `TRMScanTooltip`) happens later, in one pass, with the old names kept as aliases until Spirit Watch is updated (section 4).

## 3. Dependency order

1. **P1 Core**: everything calls `Safe`, `Print`, `TRM.API.*`, the defaults, `Model` and `Guide.*`.
2. **P2 Item engine**: needs P1. P5, P6 and Spirit Watch consume its records, item tables and scores.
3. **P3, P4 and P6 in parallel**: each needs P1, and P6 also needs P2.
4. **P5 Gear and BiS tabs**: needs P2, plus P4's `Skin.List` and `OpenBook`.
5. **Integration pass**, then one in-game test of the whole add-on with BugGrabber and the SavedVariables checked.

The contracts are fixed in the specs, so the packages can be written at the same time. The order above is the order to merge and test them in. Keep each package's saved-data keys unchanged (section 6 of each spec), so that a character's old SavedVariables load into the new code with no migration.

## 4. Spirit Watch compatibility surface (must keep working)

Spirit Watch reaches TRC through `_G.TrollRegenCompanion`. Its readiness check needs these names to exist: `AH`, `AH.Baseline`, `Scanner`, `MakeItem` and `db`. Keep every name below, with the same call form, until the Spirit Watch session updates.

| Name (call form) | Returns / shape Spirit Watch relies on | Spec |
|---|---|---|
| `_G.TrollRegenCompanion` | the namespace table | core-foundation |
| `.db`, `.db.wishAlert` | the account settings table; `wishAlert == false` turns alerts off | core-foundation |
| `TrollRegenCompanionDB.ah`, `.ahHistory`, `.ahCheapTold`, `.ahLastScan`, `.ahUseOther`, `.ahAhead`, `.ahMaxPrice`, `.ahDealPct`, `.ahLive` | Spirit Watch reads these once to migrate them, then sets them to nil. Never reuse these keys. | core-foundation |
| `.API.GetItemInfo(link)` (dot) | the game's GetItemInfo returns (name first) | core-foundation |
| `.Scanner.EvaluateLink(link)` (dot) | a 20-number record, or `nil, "notready"`. **The record is saved inside SpiritWatchDB, and its positions must never move.** Old records have 15 positions. | scanner |
| `.Scanner.WarriorSlotOK(equipLoc, classID, subclassID)` (dot) | boolean | scanner |
| `:MakeItem(nil, record, link)` | `item, pools`, or `nil, "notready"`. Fields read: `id, name, link, level, bind, score, quality, equipLoc, spi, hp5`. Spirit Watch writes `source`. | gear-index |
| `:ItemTypeAllowed(item)` | boolean | gear-index |
| `.SourceFor(id, bind)` (dot) | a label string, or nil | gear-index, data-sources |
| `:EquippedSpirit()` | a table keyed by slot key (`Finger0/1`, `Trinket0/1`, `TwoHand`, `OneHand`, `Shield`, `SecondaryHand`, ...). Each entry is `{ link, spi, score }`. | gear-index |
| `.equippedCache` | Spirit Watch reads it and fills it with `EquippedSpirit()`. TRC clears it to nil when gear or weights change. | gear-index |
| `:LinkStats(link)` | a table with `spi` and `hp5` (and the other stats) | gear-index |
| `:Model()` (no args) | a table with `hpsPerSpiritCombat` and `hpsPerSpiritOOC` | core-regen-model |
| `.AH.ROWS` | an array of `{ pool, label, inv }` in paper-doll order. Spirit Watch reads `.pool`, and the pool names are part of the contract. | ah-baseline |
| `.AH.Baseline(pool, equipped)` (dot) | number: the score of what you wear for that pool | ah-baseline |
| `.ItemUpgradeFor(link)` (dot) | `gain, item, pools`, or nil (Spirit Watch calls it through pcall) | item-tooltip |
| `:BuildBisSet()` | first return: a table keyed by slot, each entry an item table with `.id` | bis-selection |
| `:OpenBook(tab, keepOpen)` | opens the Companion on `"wishlist"` or `"gear"`. The tab keys are fixed. | book-pieces |
| `.Wish` `:Has(id)`, `:List()`, `:Toggle(id)`, `:Alert(id, kind, text)`, `:DropFor(id)` | Wishlist.lua is Azr's own and is not rewritten; listed so that no package breaks it | (Wishlist.lua) |
| `.Quest:ForItem(id)` and optional `:Available()`; `.Craft:ForItem(id)` | QuestSource.lua and Craft.lua are Azr's own and are not rewritten | (not rewritten) |

TRC also calls Spirit Watch, and Spirit Watch must keep exposing these:
- `_G.SpiritWatch.UI:Toggle()`, `:Show()` and `:SetPage("upgrades")`
- `SpiritWatch.API.DealFor`, `.SetPieces`, `.OpenSet` and `.Open`
- `SpiritWatch.Scan:Start(force)`
- `SpiritWatch.version`

Spirit Watch also has its own copy of the OneForAll coin-icon table (`SpiritWatch/Core.lua` around line 130, `SW.Money`). It needs the same fix as money-format.md in its own session.

## 5. Parts that cannot be cleanly rewritten (or need an owner decision)

1. **Game facts with only one natural form.** A rewrite will look similar here because these are facts, not authorship:
   - item ID ranges
   - `INVTYPE_*` names
   - class and subclass numbers
   - inventory slot IDs
   - paper-doll textures
   - stat keys
   - the game's tooltip phrases
   - spell and item IDs
   - the minimap-button idiom (ring placement and atan2 dragging)
   - the weaker-ring/trinket baseline rule
   - the regen coefficients (WoWSims Forever PR #655)
2. **Names kept for compatibility.** These inherited public names must stay until a coordinated rename: `TRM:Model`, `MakeItem`, `EvaluateLink`, `WarriorSlotOK`, `SourceFor`, `BuildBisSet`, `OpenBook`, `AH.*`. Also kept:
   - the slash table key `TROLLREGENCOMPANION` (MinimapButtons.lua wraps it);
   - the `OnPullEnd` hook (Dungeons.lua post-hooks it);
   - `TrollRegenCompanionMinimapButton` (MinimapButtons.lua finds it by name).
3. **Inherited names to decide on.** The owner decides on `/trm` and the `TRM` alias. The hidden tooltip `TRMScanTooltip` has no outside reader, so the rewrite renames it.
4. **Saved data carrying inherited text.** Saved fights store the English buff-category labels, so fights saved before the relabel keep the old text. The 20-number scanner record layout is fixed by Spirit Watch's saved data.
5. **Data files.**
   - **Data/Sources.lua and Data/KnownItems.lua: drop them.** ItemDB/db.json covers 202 of the 327 Sources labels exactly, and both KnownItems entries. The KnownItems entry for 280010 is wrong.
   - **Data/Guide.lua: regenerate it from db.json** plus a short hand-checked class-buff list, with new labels.
   - **Low-level suffix-roll bands cannot be fully rebuilt** from db.json. Prefer computing them at run time from scanned items.
   - **Errors found in Guide.lua:**
     - spell 10692 is the wrong buff;
     - the chest "Minor Stats" enchant gives +1, not +2;
     - the name of the +8 Spirit head/legs enchant is wrong.
6. **Owner decisions flagged in the specs:**
   - **Proposed relabels:** tab "Pulls" to "Fights", "BiS Set" to "Best set", and the HUD title "Troll Regen".
   - **Credits in visible text:** the guide author is credited in visible tooltips (Buffs tab goal, HUD regen tooltip). Keep or neutralise.
   - **`SpiritForCombatPct`:** it ignores the calibration factor, and the character-panel goal leaves out HP5.
   - **Bugs to fix in the rewrite:**
     - `SWDealText` rounds negative percentages one step too far;
     - the number boxes reject a decimal comma;
     - Tank weights have no 0..10 clamp;
     - with a ring or trinket picked by hand, the BiS hit search can put the same unique item in both slots.
