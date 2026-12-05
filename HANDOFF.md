# Troll Regen Companion — handoff

Made by **Azr** (inspired by KallTorak). Current version: **2.5.6** (see `Data/Help.lua` → `TRM.Changelog`, and `git log`).
Nothing below has been tested in-game by the assistant: every change was checked with the tools in `tools/` only.
The work board (what's next, what's waiting for an in-game test) is `docs/ROADMAP.md`; the audit is `docs/TRC-study.md`.

## (1.8.6 - 1.9.2) What changed in the code
- `TRM:Confirm(text, onYes)` (StaticPopup) before anything that can't be undone; `TRM:SetLanguage(lang)` is the one language switch (HUD pill, `/trm lang`, Options > General).
- `TRM.Money` = number + game coin icon, no "00" parts (same as Spirit Watch's `SW.Money`).
- Spirit Watch link (`AH.lua`): `TRM:SWDeal(itemRef)`, `TRM:SWOpen`, `TRM:SWDealText` on `SpiritWatch.API.DealFor / Open`; tooltip line (`db.tipAH`), Wishlist rows.
- `QuestSource.lua`: `Q:Chain` / `Q.ChainLine` (Questie preQuestSingle / preQuestGroup); `TRM.Rep` reads OneForAll's `ARMORY_REPUTATION` live (rank 0-7 there, game standing = rank + 1), used by tooltips, `TRM.SourceFor`, Wishlist and Easy upgrades (4th list from `TRM:EasyUpgrades`).
- `Craft:Guide()` (crafting by level, outlier = 20%+ over the best non-crafted item of the slot up to its level); Easy upgrades has two modes (`db.upgradeMode`). `TRM.ItemUpgradeFor` returns gain, item, pools.
- Changelog entries can carry `itemsPt`; `BK.ShowWhatsNew` shows the newest entry once per version (`db.newsSeen`, `/trc news`).
- Dungeons: Spirit / HP5 loot of your types first, the rest folded ("allloot"); `D:SolosFor` + `DD.solos` / `DD.dungeonSolos` (only numbers the source states) for "Regen to solo it".
- Pulls headline cards; talent icons masked round (TempPortraitAlphaMask); build list `use` / `usePt` lines.

## (2.5.6) What changed in the code
- Core OnUnitCombat counts `HEAL` on you per pull (`p.healsSeen`); StartPull saves `p.kdWorn` (Krol'dok pieces) and `p.strong` (zone/subzone has "Stronghold"). Smart `S:KrolHeal()` = healsSeen x 18 (x2 strong) / time over 4+ piece pulls; `MeasuredProc(14,22)` falls back to it; SetPlan adds it to procHPS. Pulls detail: Regen line 5 (Krol'dok heals), You line 3 (pieces), blocks in the Avoided line; record icons back.

## (2.5.4) What changed in the code
- QoL.lua section 13, gear swap: snapshot (Spirit, gear HP5 from LinkStats + buff HP5, Sta/Str/Agi, armor, TRM:Model regen) at login + 2 s and 0.5 s after UNIT_AURA; PLAYER_EQUIPMENT_CHANGED waits 0.6 s, diffs, prints. Setting `qol.swapDiff` (default on).

## (2.5.3) What changed in the code
- User rule: real players' numbers (videos, armories) are research only; never name or quote them in the add-on UI or changelog. Removed the Buffs player comparison (2.5.1/2.5.2 entries dropped from TRM.Changelog), the Home Krol'dok "Kungen" row and the Kami/Kungen changelog mentions.

## (2.5.1) What changed in the code
- Buffs Spirit/HP5 tooltip: reference players in `TRM:Model` (MetaGoblin sheet Spirit 61 + HP5 183, YouTube fClAXeLVhEg at 8:28; KallTorak: (2.5.2) his measured 37.1 hp/s in combat, YouTube c-epowtr3r8 at 17:16) with "to match" Spirit / HP5 via `SpiritForHPS` / `HP5ForHPS`. The old "Kami" line was really MetaGoblin's own video.

## (2.5.0) What changed in the code
- Shared layout system at the end of `UI/Skin.lua` (tokens PAD/GAP/ROW/HEADER_H/CONTENT_TOP, `RoleText`, `PageHeader`, `Toolbar`, `Section`, `Columns`, `EmptyState`, `Stat`, `HintLine`, `AddClickHint`, `FitButton`). Spec + design rules + per-tab plan: `docs/LAYOUT.md`. Every tab, Book.lua, Options.lua and Help.lua rebuilt on it.
- Gear finder Pre-BiS view (`T.MMONERDS_SLOTS` / `MMONERDS_SRC`, TankBis guide helpers `GuideSlots`, `GuideTag`, `AddGuideTooltip`...); Easy upgrades guide group.
- New saved keys: `db.bookLastTab`, `db.dgView`, `db.pullsView`, `db.pullsSort`, `db.pullsRecords`, `db.calcMode`, `char.dgSelected`, `char.bossSelected`, `char.dgOpen`, `char.homeRight`. Generic openers call `OpenBook()` (last tab).

## (2.4.3) What changed in the code
- The "MMONerds guide" preset is gone (user: no button for it). Bis.lua layout back to 2.4.1 (two preset rows, `LIST_TOP` -244); a saved `bisPreset == "guide"` becomes "raid". `T.MMONERDS` stays as a TankBis source + tooltip line.

## (2.4.2) What changed in the code
- `TankBis.lua` `T.MMONERDS` = the MMONerds Protection Warrior pre-raid list ({ id, rank 1-4, offensive, faction }, ids from the guide's Wowhead Forever links, read 5 Dec 2026). Labels "MMONerds BiS/Great/Good/Option"; `T:GuideKey`, `T:GuideText`; `ForPool` drops the other faction's rep items.
- Bis.lua: preset `guide` ("MMONerds guide", a TANK_MODE like raid) sorts by `GuideKey` then value; presets now 3 rows, everything under them 24 px lower (`LIST_TOP` -268). Tooltip.lua: "Pre-BiS: MMONerds ..." line.

## (2.4.1) What changed in the code
- This client gives add-ons no combat log: `Smart.lua` `S:DamageTaken()` falls back per pull to `FromCounts` (TRM:HitSummary: meter `dmgTaken` or health lost + regen; physical share = `hit.phys / hit.n`; blocks = block + blockPart). Krol'dok card and Insights use it. `SelfHeals` / measured proc heal still need the combat log (never filled here).
- Buffs headline: Spirit / HP5 "goal" from `Guide.Formula.targetPctPerMin` via `SpiritForCombatPct` / `HP5ForHPS`, tooltip lists the KallTorak and Kami references.
- New root file `QoL.lua` (`TRM.QoL`, settings `TRM.db.qol`): repair, sell junk, quick loot, durability, auto quest, quest sell mark, bag warn + delete offer, coords, hide errors; session money / XP / loot into `TRM.char.farmSession`. Options page `qol`; Tooltip.lua vendor price + item level; QuestXP.lua rested / XP/h; Farm session line. 35 new globals in the baseline. Concepts only: OneForAll / NaowhForever are never read.

## (2.4.0) What changed in the code
- No Tier 0 / 0.5 tab: `UI/Tabs/Tiers.lua` deleted, data + logic moved to the new root file `TierSets.lua` (`TRM.Tiers`: SETS, STAGE_OF, STAGES, Have, DropText, TankPct, Tag, ForSlot, ItemsForPool, AddTooltip, Click). New file = full game restart.
- Gear finder (UI/Tabs/Gear.lua rewritten): "Item list" / "Tier 0 / 0.5" view switch; tier tag on list rows; a "Tier:" chip line per armor slot; `BK.ShowGearTiers()`. Tier pieces are not injected into root `Gear.lua`'s ranked list.
- BiS Set: tank modes also try tier pieces (merged with TankBis), tier tags in list / picker / paper doll, "Tier: T0 x/8 ..." progress line, presets 2x3 at 138 px, 6 list rows.
- Wishlist: `W:SourceKind`, `W:State`, `W:StopFarm`; live refresh on BAG_UPDATE_DELAYED / PLAYER_EQUIPMENT_CHANGED while shown; Obtained group (`TRM.db.wishHideDone`), progress bar, By slot / By source (`TRM.db.wishGroup`), Farm / Stop button.
- Easy upgrades: right-anchored Slot / Gain / action columns, 4 header rows. Buffs: headline inset with 3 numbers, "N of M active" header. Pulls: grouped controls, detail panel in titled blocks, empty state.

## (2.3.2) What changed in the code
- Raid loot is never listed: `TRM:RaidHidden` ignores the setting, `D.RaidsOn()` returns false, the "Include raids" buttons (Bis, Gear) and the Options check are gone. TankBis lost the wowsims "P1" list and the `raidOnly` table; `ForPool` skips items whose `SourceFor` is a raid.

## (2.3.1) What changed in the code
- UI/UX pass, no new files. One-line labels + `Skin.HoverText` instead of wrapping text that overflowed; wider buttons for PT text.
- `TRM.Dungeon.DisplayName(b)` (Dungeons.lua, dot call) gives the shown boss name ("Trash drops" / "Drop de trash"); used in Dungeons, Farm and the Book.lua search (search still matches the English `b.name`).
- Ctrl-click = `DressUpItemLink` on item rows (Gear, Upgrades, Wishlist, Bis, Dungeons, Farm). `BK.dgDetails` set by "Read tips" / "Boss page".
- Home hides "Getting started" when it does not fit (`room >= 44`). Book: search results hide on focus lost (0.25 s, not while hovered), item results sorted then capped at 25, `SetBookScale` clamps to the screen. Talents advice panel anchored TOPRIGHT, `adv:Relayout()`, trees re-laid on `OnSizeChanged`.
- Farm: new session asks `TRM:Confirm` when the stopped one had solo + deaths > 0. Calculator history shows `date("%H:%M")`. `ChatEdit_GetActiveWindow` added to the globals baseline.

## (2.3.0) What changed in the code
- `UI/Tabs/Tiers.lua` (new file, tab key `tiers`, Gear group): Tier 0 (Valor 16730-16737) and the two WoW Forever Tier 0.5 warrior sets (Heroism, Tank 226865-226872 / Damage 226857-226864, ids from db.json) per slot; `STAGE_OF` maps each slot to the 4 exchange quests in `STAGES` (text from the warcrafttavern.com and guided.news Forever guides). Owned = worn or `GetItemCount(id, true)`; Tank % from `TRM.SpecCompare:Compare`. Book.lua builds it only when the file loaded.
- `QuestXP.lua`: `Scan()` also returns the ready quests `{ title, level, xp }`, most XP first; the XP bar tooltip lists up to `LIST_MAX` (15).
- Book sidebar `TAB_H, TAB_STEP = 30, 33` (was 32, 35) so 14 tabs + Settings fit the 680 px minimum height.

## (2.2.0) What changed in the code
- TRC reads no other add-on (no OneForAll, Questie, NaowhForever, DungeonJournal, Auctionator). Check: `grep -rnE "_G\.(OneForAll|ForeverDungeonJournal_NS|NaowhForever|Auctionator)|Questie|OneForAllCharDB" --include=*.lua .` must only hit Data/Help.lua.
- `Data/ItemDB.lua` (`TRM.ItemDB`): GENERATED by `python -I tools/gen_itemdb.py <wowsims db.json>`; MIT notice kept there and in THIRD_PARTY_LICENSES.txt. `ItemSource.lua` (`TRM.ItemSource`: Get, List, Kind, Text, ItemsForNpc, ItemsForZone...) reads it.
- `DropLog.lua` (`TRM.DropLog`, `TRM.db.dropLog`): own kill/loot log via LOOT_READY/LOOT_OPENED + GetLootSourceInfo; `Chance(npcId, itemId)`. Init from `TRM:InitDungeons`.
- `Markers.lua` + `Bindings.xml` (`TRM.Markers`, `TRM.db.markers`, `/trc marks`): secure macro buttons /tm, /wm, /cwm, /ping; named key buttons TrollRegenMark*.
- Marker ring (Markers.lua): secure header + invisible secure buttons (raidtarget / worldmarker / `/ping`), insecure visual layer; double-click via GLOBAL_MOUSE_DOWN/UP out of combat only (SetRaidTarget is protected on forever); in combat the "Marker wheel (hold)" key (`CLICK TrollRegenMarkWheel`) acts on the target. `/trc marks dclick | ring | reset`.
- Getting hit (Core.lua pull tracking, Insights.lua `HitSummary`/`HitAverage`/`SpiritForHPS`/`HP5ForHPS`, UI/Tabs/Pulls.lua): `UNIT_COMBAT` action counts (amount is secret), `p.hit`, `p.hpStart/hpEnd/maxHP`, `p.dmgTaken` from `C_DamageMeter` after combat.
- Dungeons: `DB.instances` in Data/ItemDB.lua (generator `WINGS` table splits LBRS/UBRS, SM, DM); hand entries in Data/Dungeons.lua win; levels from `C_LFGList` at runtime or none (`d.noLevel`). Dungeons tab = accordion list + boss card + Details view; icons `DD.icons`, boss icon = best drop's icon.
- `QuestXP.lua` (`TRM.QuestXP`, `TRM.db.questXP = { on, all }`, `/trc questxp`): overlay on the StatusTrackingBar XP bars, GetQuestLogRewardXP.
- New files: **full game restart** needed.

## (2.1.0) What changed in the code
- `TankBis.lua` (`TRM.TankBis`): wowsims Protection Warrior preset IDs + KallTorak guide IDs, plus live NaowhForever / OneForAll pre-raid lists; `T:ForPool(pool)` builds items via `MakeItem` + `LinkStatsRaw`, `T:LabelFor(id)`, `T:Reset()` (from `InvalidateScores` / `MarkGearDirty`).
- `UI/Tabs/Bis.lua`: presets `goldfarm` / `raid` (`TANK_MODES`: Spirit/HP5 and Defense multipliers over `TRM:TankWeights()`), the tank items join the candidates in those modes; presets in two rows.
- `UI/Tabs/Farm.lua`: Target farm tab (`BK.BuildFarm` / `BK.RefreshFarm`, `TRM:RefreshFarmTab`). Home's farm card Open goes there; `/trc farm`, `/trc target`.
- Tab "gear" renamed Gear finder / Achar equipamento. Home: list footer and progress text no longer collide, Krol'dok card `sc.Reflow()` hides empty rows.
- New files (TankBis.lua, UI/Tabs/Farm.lua): **full game restart** needed.

## How we work
- **Every change:** add a line to `TRM.Changelog` in `Data/Help.lua` (newest first), bump `TRM.version` in `Core.lua` **and** `## Version` in the `.toc`, then `git commit` (author Azr, azr@localhost).
- **No invented numbers.** Proc chances, uptimes and builds count only when measured in the player's fights or set by the player (`/trm assume`), or when a named source says so.
- **Style "Iron & Parchment":** dark body, parchment beige accent, rounded windows, simple corner ticks, no brown row fills. Five colour themes (`UI/Skin.lua` → `Skin.THEMES`), switched live.
- New files need a **full game restart**; edits to existing files only need `/reload`.

## Checks before every commit
Run from the addon folder (Python):
```
python tools/luacheck.py *.lua UI/*.lua UI/Tabs/*.lua Data/*.lua        # blocks and brackets balance
python tools/escapes.py  *.lua UI/*.lua UI/Tabs/*.lua Data/*.lua        # no bad "\x" escapes in strings
python tools/globals.py  *.lua UI/*.lua UI/Tabs/*.lua Data/*.lua         # global names; compare with tools/globals_baseline.txt
```
Also make sure no `.lua` file is empty. When a script edits a file: read it fully first, then write (never open for writing before reading).

## Layout of the code
- `Core.lua` regen model, pulls, slash commands (`/trc`, `/trm`) · `Smart.lua` damage taken, self heals, regen calibration, "worth it?" in hp/s, set bonuses (Krol'dok known set) · `SpecCompare.lua` Tank/Regen tooltip lines (user weights; Fury removed in 1.9.8) · `Insights.lua` "What your fights say" · `QuestSource.lua` Questie quests, Map waypoint, Easy upgrades · `Wishlist.lua` wishlist + alerts · `Craft.lua` recipes read live from OneForAll (`_G.OneForAll.PROFESSION_RECIPES`): recipe -> crafted item, crafted upgrades, recipe vendor on the map · `Optimize.lua`.
- `UI/Skin.lua` look + themes + translation hook · `UI/HUD.lua` floating regen window · `UI/Book.lua` the Companion window, search, shared helpers (`TRM.BookUI`) · `UI/Tabs/*.lua` one file per tab · `UI/CalcWindow.lua` "Worth swapping?" window.
- `Data/Talents.lua` sourced builds (KallTorak, Ahlaundoh, Kungen's armory) · `Data/Help.lua` commands + changelog · `Data/Locale.lua` Portuguese.

## Open items
- **In-game test of 1.1.1 → 1.8.0** (1.8.0: AH removed - UI/Tabs/AuctionHouse.lua deleted, AH.lua keeps only ROWS / Baseline / TRM.Money / TRM:OpenSpiritWatch; the AH lives in ../SpiritWatch (Market.lua), which migrates db.ah / ahHistory / ahLive / ah settings once; 1.7.0: new file Craft.lua - full game restart; crafted upgrades from OneForAll in Easy upgrades, level range button, Dungeons Recipes section folded; 1.6.1: AH tab / button open Spirit Watch (../SpiritWatch) when it is on, Spirit Scan button moved to the AH title bar; 1.6.0: full PT-BR, grouped sidebar + Settings, colour discipline, spacing; 1.5.9: five theme concepts - Gold & Wine, Troll, Horde, Alliance, Pirate; new Art needs a restart; 1.5.8: Dungeons ringed portraits, header, red only for main actions; 1.5.7: Dungeons accordion and icons, relief buttons; 1.5.6: contrast and line spacing; 1.5.5: wood / leather textures and vignettes, new Art/tex_*.tga needs a full restart; 1.5.4: wood browns; 1.5.3: ornaments - corners, flourish, ring icons; new Art/orn_*.tga needs a full restart; 1.5.2: Gold & Wine colours measured from the reference, see tools/design/ascension-reference.json; 1.5.1: Gold & Wine default theme; 1.5.0: pill buttons; 1.4.9: Spirit Gear filter column, hover to read cut lines; 1.4.8: contrast, row spacing, Dungeons header; 1.4.7: broken text fixes on Home, Buffs, Dungeons, BiS; 1.4.6: Spirit Gear armor switches on their own line; 1.4.5: every DungeonJournal dungeon in the list; 1.4.4: boss portraits, Loot table window, drop chances; 1.4.3: cheap items to Auctionator list; 1.4.2: Dungeons loot table; 1.4.1: Auctionator search prices / sold items; 1.4.0: new look - rounded art, Cinzel / Alegreya Sans fonts; needs a full game restart) (BiS Level 60 button, new tabs Upgrades and Calculator, calculator window, AH shopping total, Map waypoint, foldable Home, PT translation, welcome screen, talent trees drawn from the trait API).
- Tooltips (mouse-over) are still English with PT on; add strings to `Data/Locale.lua` as they show up.
