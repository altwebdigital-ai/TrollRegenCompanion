# Troll Regen Companion — handoff

Made by **Azr** (inspired by KallTorak). Current version: **2.1.0** (see `Data/Help.lua` → `TRM.Changelog`, and `git log`).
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
