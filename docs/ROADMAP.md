# TRC + Spirit Watch — board

How we work (the orchestration idea from Studio Builder, adapted to addons):
- **One coordinator** (the main session) owns the brief, this board and the final answer. Helpers get a short contract: role, files they may write, files to leave alone, decisions already made, how to prove it works.
- **One owner per file.** Two helpers may build at once only on separate files (e.g. `UI/Tabs/Dungeons.lua` and `UI/Tabs/Talents.lua`); `Core.lua`, the `.toc`, `Data/Help.lua` (changelog) belong to the coordinator.
- **Brief before code**, one per round: what the player gets, concept (never a copy of another addon), data source with provenance, files, what "done" looks like.
- **Rules reviewer first, read-only:** before building, a short checklist from the user's rules (no invented numbers, official WoW sources, concept not copy, usability first, Gold & Wine look, changelog as player benefits, no global `GetItemInfo`); after building, an independent review of the diff. It never edits.
- **Milestones:** first the riskiest piece working end to end, then the rest. Re-check only what changed.
- **Evidence:** `tools/` checks, BugGrabber and SavedVariables. Anything not seen in game stays "NOT TESTED IN GAME" until the user tests it.
- **Provenance:** every number or data source named with where it came from (file, addon, URL, date).

Columns: **Waiting** (blocked) → **Next** → **Doing** → **Review** → **Test in game** (user) → **Done**.

## Test in game (user)
- TRC 2.8.0: Gear finder score switch (Regen / Spirit + Tank / Tank), Stat filter, Level row (All / Usable / Near / Range), tank row stats and header; BiS Set tank lines; Easy upgrades score switch; /trm score; item data of 2026-12-10. 2.7.0 (clean-room rewrite) is untested too.
- TRC 1.8.5 (dec8149, other session): character window side tabs (`/trc tabcheck`).
- TRC 1.8.6 (6d9c7fb) and 1.8.7 (ca848dc), Spirit Watch 1.8.0 / 1.8.1 — see Done.

## Next — fixes still open (P2 / P3 in `docs/TRC-study.md`)
- Done in 1.9.3 / 1.9.4: #8 #10 #11 #12 #13 #14 #15 (no Calculator badge: it would mislead) #20 #23 #24 #25 #26 #27 #28 #30 #31 #34 #40 #41.
- Done in 1.9.5: #9 #18 #32 #33 #35 #37 #38 #39.
- Still open: #16 (Home's main action), #21 (Dungeons boss panel at min width — check in game), #22 (Gear "Filters" menu), #29 (Buffs list scroll — check in game), #36 (unused "arcane" / "classic" themes: offer "Blizzard Classic" or delete — the user's call).

## Next — new things
5. **Spirit Watch link** (`SpiritWatch.API.DealFor` / `Open`, SW 1.8.0+): "on the AH now" in Spirit Gear, BiS, Easy upgrades, Wishlist rows and tooltips, with a button to open Spirit Watch; nothing shown without Spirit Watch.
6. **"Where do I get it" model** (one model behind three asks):
   - Upgrades sources + filter chips (All / Drops / Quests / Reputation / Crafted / AH).
   - Quest chains from Questie (`QuestSource.lua` already reads it): "step 2 of 4, start with X in Y".
   - Reputation from OneForAll `FLT.ARMORY_REPUTATION` (live, never copied): faction, standing needed (4 Friendly … 7 Exalted), yours now, vendor + map pin. E.g. Darkspear Raiders: rings/neck at Honored, Raider Gauntlets at Exalted, Creeg Bothunk, The Barrens 65, 34.4.
   - **Crafting tab** (asked before, missed): crafted items that carry you while levelling, by level band, outliers highlighted (e.g. a level-10 Blacksmithing piece), skill needed, recipe source, "you can make it now". Data: `Craft.lua` (OneForAll recipes, live).
   - **Mini item guide**: pick a slot, Top 1-3 for a regen warrior at your level (live score, not fixed lists — BiS-Tooltip studied: it uses hand-made lists and only one "Source" line), each with its how-to-get steps; tooltip line "Regen: #2 for Chest at your level · Honored Darkspear Raiders".
7. **Help / What's new** (concept from GuildOS, our own design): What's new card once per version; a "next steps" list that ticks itself (weights set, first wishlist item, first pull logged, first Spirit Watch scan, talents planned) with "Show me"; short guides per area; links to copy. Spirit Watch gets the What's new card too.
8. **Regen to solo it** (`docs/TRC-solo-regen-design.md`, `docs/solo-research.md`; Troll Regeneration 20 % / 20 % confirmed by the in-game tooltip and Wowhead Forever news 2026-10-15).

## Done
- TRC 1.9.5 (80c7694): dungeon tips / mechanics / general tips in Portuguese (search finds EN or PT words); HUD folds pull, stats, solo line, buffs and shortcuts in combat; closing Options / Types... reopens the Companion tab; bigger HUD buttons; Commands hover; Wishlist hint line; last PT strings; dead code removed — NOT TESTED IN GAME.
- TRC 1.9.4 (0886265): confirms before resets; Questie / OneForAll / DungeonJournal / Spirit Watch named when off; weights 0-10 (and /trm set limits); click hints; BiS units + header + "ordered by regen"; HUD shortcuts keep the tab open; Wishlist "still need it" (Shift+right-click) — NOT TESTED IN GAME.
- TRC 1.9.3 (da632ba): "~" estimate / "calibrated" on the HUD, "(estimated)" in Pulls; steady HUD label + timer only in combat; parchment and disabled-button contrast; gold "+N"; accents — NOT TESTED IN GAME.
- TRC 1.9.2 (60e8757): "Regen to solo it" on boss pages (The Questioner, Withermaw, Princess Theradras, Alcaz Prison) — your in-combat regen vs players who soloed it, gap as +HP5 / +Spirit, source links — NOT TESTED IN GAME. (Item 8 done.)
- TRC 1.9.1 (3b63d50): What's new card once per version (our concept from GuildOS's idea), changelog in Portuguese from 1.8.6 on, /trc news — NOT TESTED IN GAME. (Item 7: What's new done; the self-ticking "next steps" already exists as Home > First steps.)
- TRC 1.9.0 (364d985): Easy upgrades > "Crafting by level" — every crafted Spirit / HP5 piece of your types, level 1-60 in bands of 10, measured vs the best non-crafted item of its slot up to its level; * = 20%+ above it (or the only one); profession, skill, "you can make it", recipe source, Map — NOT TESTED IN GAME.
- TRC 1.8.9 (0042680): reputation rewards (OneForAll, live) in tooltips, Wishlist, Spirit Gear / BiS sources and an Easy upgrades group with Map to the quartermaster; quest chains (Questie) in tooltips and quest lines — NOT TESTED IN GAME.
  (Item 6 "where do I get it": quests + chains, reputation, crafting, boss drops and AH deals now all show where an item is seen; a separate per-slot "mini guide" screen was not built — Spirit Gear already lists a slot's items with these sources. Revisit after the user tests.)
- TRC 1.8.8 (98437b0): Spirit Watch link — "On the AH now" line in item tooltips (Options > Display can turn it off), Wishlist "Cheap on the AH now" with the seller's price, click opens the deal in Spirit Watch — NOT TESTED IN GAME. (Item 5 below: done for tooltips + Wishlist; Spirit Gear / BiS / Upgrades rows get it through the tooltip.)
- TRC 1.8.7 (ca848dc): boss pages lead with your Spirit / HP5 loot (all drops folded); Pulls headline cards; round talent icons; build list says what each build is for — NOT TESTED IN GAME.
- TRC 1.8.6 (6d9c7fb): audit P1 fixes — confirm before deleting pulls / wipe / replacing a talent plan; language from the pill, /trm lang or Options; coin prices; score line from your weights; right-click hides only; Home fits (Krol'dok folded until worn); stale "Farming" cleared; Calculator button turns the window on — NOT TESTED IN GAME.
- Spirit Watch 1.8.1 (f22d9d9): coin prices, A- / A+ text size, on-screen alert for big deals — NOT TESTED IN GAME.
- Spirit Watch 1.8.0 (3d3ebc7): only cheap strong upgrades for sale, seller history, TRC link API — NOT TESTED IN GAME.
