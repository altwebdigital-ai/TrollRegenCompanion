# Core foundation — behaviour spec
Replaces: Core.lua 1-236 (namespace, constants, API shims, aura reading, number guards, health, item-name filters, class check, error wrapper, print, defaults, time/number formatting), Core.lua 1010-1018 (loaded-file check), Core.lua 1314-1341 (confirm popup, language switch), and the saved-variable setup at Core.lua 896-919.
Status: inherited from Troll Regen Meter (namespace, constants, API shims, aura reading, number guard, health, item-name filters, error wrapper, print, defaults merge, formatting). TRM-old additions: the Warrior class check and the auction-house / tooltip / display defaults. Azr's own: memory-cache registry, language setting, theme migration, confirm popup, language switch, loaded-file check.

## 1. Purpose
The shared base every other file of the add-on (and the sibling add-on Spirit Watch) builds on: one global namespace table, a few constants, wrappers around game APIs that differ between client versions, safe readers for values the client may protect, item-name filters for the gear scanner, a crash-isolating call wrapper, the chat printer, the saved-settings defaults, and two small formatting helpers.

## 2. Behaviour

### 2.1 Namespace and global
1. The add-on uses the private table WoW passes to every file of an add-on as its namespace. Every file attaches its functions and data to it.
2. At the first line of Core it is also published as the global `_G.TrollRegenCompanion`. Spirit Watch finds the add-on only through this global. **[SW]**
3. The add-on folder name (`TrollRegenCompanion`) is what the load event is matched against.

### 2.2 Constants
| Name | Value | Meaning |
|---|---|---|
| `TRM.version` | "2.6.0" (string) | Must equal the `.toc` Version. Shown in the Companion footer and the Changelog / Help tab, and by the status command. |
| `TRM.color` | colour escape for RGB 3f e0 8a (mint green) | Colour of the add-on name in every chat line; reused by the character panel. |
| `TRM.MAX_PULLS` | 100 | Most fights kept in the saved fight log (see core-pull-tracking.md). |

### 2.3 API shim table `TRM.API`
Built once at file load. Each entry is the old global function when the client still has it, otherwise the namespaced modern one (`C_Item.*`), otherwise nil. Nothing is ever written to the game's own globals (writing them would taint Blizzard code).
| Entry | First choice | Fallback | Callers |
|---|---|---|---|
| `TRM.API.GetItemInfo` | global GetItemInfo | C_Item.GetItemInfo | 20+ TRC files; **[SW]** Market.lua (reads only the first return, the item name) |
| `TRM.API.GetItemStats` | global GetItemStats | C_Item.GetItemStats | Gear, Scanner, Tooltip, Core (HP5) and others |
| `TRM.API.GetItemQualityColor` | global GetItemQualityColor | C_Item.GetItemQualityColor | UI files |
Return values are exactly those of the underlying game function (pass-through). Callers must expect nil when item data is not cached yet.

### 2.4 Aura reading
1. `TRM.CanReadAuras()` returns true only when the player is not in combat lockdown AND not flagged as in combat. On this client an add-on cannot read buffs during combat; callers keep their last out-of-combat result instead.
2. `TRM.GetBuff(index)` returns, for the player's helpful aura number `index` (1-based): name, icon, duration, expiration time, spell ID, aura instance ID.
   - Modern path (C_UnitAuras.GetAuraDataByIndex exists): called protected; any error or no aura returns nothing (nil).
   - Old path (only UnitBuff exists): same six values, aura instance ID is nil.
   - Neither API: returns nil.
   - Callers loop index 1..40 and stop at the first nil name.

### 2.5 Number guard
`TRM.IsNumber(v)` is true when all of these hold: `v` has Lua type number; the client's secret-value test (if the client has one) says it is not secret; and adding 0 to it and comparing it raises no error. Infinity and NaN pass (only errors fail). Used everywhere a client value may be protected.

### 2.6 Health
`TRM.Health()` reads the player's current and maximum health. If both are usable numbers (2.5) it returns current, max; otherwise it returns nil, nil. In combat on this client the values are usually protected, so nil is a normal result.

### 2.7 Item-name filters (used by the gear scanner and gear index)
1. `TRM.IsFakeItem(name)` returns true for names that are not real player items. Rules, tested on the lower-cased name; any rule hit means fake:
   - name is not a string, or is empty;
   - the whole word "test", or a word starting "test" directly followed by a digit;
   - the whole word "qa", "dep", "old" or "dnd";
   - contains "deprecated", "placeholder", "[ph]", "(ph)", "unused", "dummy", "(old)", "debug", "do not use", "(dnd)", "template";
   - starts with "monster -", "npc ", "zz", "[", "dev ";
   - the whole name is one word of letters, a space and a number (for example "Sword 2");
   - starts with a number followed by a space.
   "Whole word" means bounded by non-letters or the start/end of the name.
2. `TRM.IsExcludedItem(name)` returns true for two real items the public guide data says are not for warriors: names starting "lei of" that contain "lil" later (the Lei of Lilies necklace) and names starting "hyper deluxe sniper rifle" (lower-cased). Non-strings return false.

### 2.8 Warrior class check
`TRM.WarriorAllowed(itemID)`:
1. If the client has no C_TooltipInfo.GetItemByID: return true.
2. A per-item answer, once known, is cached for the session and returned directly.
3. Otherwise read the item's tooltip data (protected call). If the call fails, or returns no lines: return true and do NOT cache (data not loaded yet; ask again later).
4. Find the first tooltip left-text line that matches the client's own "Classes: %s" format string (the global `ITEM_CLASSES_ALLOWED`; English "Classes: %s" if missing), anchored to the whole line. If found, the answer is whether that class list contains the client's localised male name for Warrior (`LOCALIZED_CLASS_NAMES_MALE.WARRIOR`, English "Warrior" if missing) as a plain substring. If no such line exists, the answer is true.
5. Cache and return the answer.
6. The cache is registered in the memory-cache registry (2.10) under the name "Warrior class check" so the Optimize command can count and clear it.

### 2.9 Error isolation: `TRM:Safe(label, fn, ...)`
1. Calls `fn(...)` in protected mode.
2. Returns only a boolean: true when the call did not error. The function's own return values are discarded.
3. On the first error for a given `label` in this session, prints one chat line (red label part): see the string table, "<label> failed: <error text>". Later errors with the same label are silent until /reload.
4. Every event handler, every init step and every refresh in the add-on runs through it so one broken part does not stop the rest.

### 2.10 Memory registries
1. `TRM.memCaches` is a table: display name -> a pair (a function that returns the cache table or nil; a function that empties it). Any file may register; Optimize.lua lists and clears them (`/trc mem`, `/trc optimize`).
2. `TRM.memMarks` is a list of { label, Lua memory in KB } taken while files load. Data/Guide.lua creates it (first file loaded) and adds "start"; other files add marks. Optimize.lua reports them.
Both must be created with "use the existing table if one exists" semantics because several files touch them.

### 2.11 Chat printer: `TRM:Print(...)`
Prints one chat line: the add-on's visible name "Troll Warrior Companion" in `TRM.color`, a colon, then all arguments separated by single spaces (as the game's print does). Extra lines of a multi-line report are printed with the plain game print (no prefix) and are indented with two spaces.

### 2.12 Confirm popup: `TRM:Confirm(text, onYes)`
1. If the game's popup system is missing, `onYes()` runs at once.
2. Otherwise one reusable popup is shown with the given text and the game's own "Yes" / "No" button labels. It never times out, can show while dead, closes on Escape, and uses the third popup slot preference. Any `%` in the text is shown literally.
3. Yes runs `onYes()`; No / Escape does nothing.
4. The popup is registered under a global popup key; keep one key for the whole add-on (currently `TROLLREGENCOMPANION_CONFIRM`).

### 2.13 Language switch: `TRM:SetLanguage(lang)`
1. Input is lower-cased. "pt-br", "ptbr", "português", "portugues" mean "pt"; "english" means "en"; "pt" and "en" are taken as is.
2. Anything else, including no argument, toggles: PT becomes EN, everything else becomes PT.
3. Stores the result in the account setting `lang`, then (each only if that part is loaded): re-applies the floating window's texts, refreshes the floating window, rebuilds the Companion (or just refreshes it when a rebuild function is missing).
4. Prints a confirmation in the NEW language (see table). Options pages are built once by the game, so they only change after /reload; the message says so.
5. Every visible string elsewhere is chosen at the moment it is shown: PT when `lang` is "pt", EN otherwise (including before settings load).

### 2.14 Formatting
1. `TRM.FormatTime(seconds)`: nil counts as 0; rounds to the nearest whole second; negatives become 0. Under one hour: "M:SS" (minutes not zero-padded, seconds always two digits). From 3600 s: "H:MM:SS". Examples: 5 -> "0:05", 75.4 -> "1:15", 3725 -> "1:02:05".
2. `TRM.FormatNumber(n)`: nil counts as 0. From 100000: thousands with no decimals plus "k" ("123k"). From 10000: thousands with one decimal plus "k" ("12.3k"). Below: rounded to the nearest whole number (round half up), no separators ("9999"). Negative numbers use the last rule.

### 2.15 Loaded-file check: `TRM:MissingFiles()`
1. Files that run to their end set `TRM.loadedFiles[<path>] = true` on their last line (a file with a Lua error never gets there).
2. Returns the list (in this fixed order) of the following paths that are NOT marked: AH.lua, Tooltip.lua, Dungeons.lua, Data/Dungeons.lua, Wishlist.lua, Craft.lua, Optimize.lua, Insights.lua, UI/Book.lua, Options.lua, Markers.lua, QuestXP.lua, Data/ItemDB.lua, ItemSource.lua, DropLog.lua, QoL.lua, Data/TankItems.lua, UI/Guide.lua, QoL2.lua, UI/QoL2Panel.lua, TrinketMenu.lua, MinimapButtons.lua.
3. Used at login and by the status command (core-events-and-slash.md).

### 2.16 Settings setup (on this add-on's ADDON_LOADED)
1. Create the saved tables if missing: `TrollRegenCompanionDB` (account) and `TrollRegenCompanionCharDB` (character). Expose them as `TRM.db` and `TRM.char`.
2. Fill account defaults (2.17): for every default key whose saved value is nil, write the default. A saved `false` or `0` is kept. Defaults are shallow (no nested tables in the list). The character table gets no default merge.
3. First run language: if `lang` is nil, set "pt" when the client locale is ptBR, else "en".
4. One-time theme switch (version 1.5.1): if the flag `goldWine` is not set, set it to true and set `theme` = "ascension". After that the player's theme choice is never touched again.
5. Apply the theme now (before any window is built): call the skin's theme function with `theme`, or "ascension" when unset. Skipped when the skin is not loaded.
6. Character fight log: `pulls` = empty list if missing.
7. Delete the obsolete account key `maxPulls`.
8. Trim the fight log to the newest `TRM.MAX_PULLS` entries (drop from the end; newest are first).
9. Create the session totals (not saved): fights 0, combat time 0, regen healed 0, regen potential 0, started = current server time. See core-pull-tracking.md.

### 2.17 Account defaults
| Key | Type | Default | Meaning / who reads it |
|---|---|---|---|
| locked | boolean | false | Floating window cannot be dragged (UI/HUD, Options, TrinketMenu). |
| scale | number | 1 | Floating window scale, 0.5-2 (UI/HUD, Options, MinimapButtons, TrinketMenu). |
| alpha | number | 0.85 | Floating window background opacity (UI/HUD, Options). |
| hudShown | boolean | true | Floating window visible (UI/HUD, Options). |
| lightMode | boolean | true | Panels refresh once a second out of combat instead of four times (Optimize). |
| showBuffStrip | boolean | true | No reader today (dead key). |
| showOptional | boolean | false | Show optional buff categories (Buffs, Options, Buffs tab). |
| minPullSeconds | number (s) | 3 | Shortest fight that is saved (Options clamps 0-120). |
| trollBonus | number | 1.2 | Troll regen multiplier used by the model (Options clamps 0-5). |
| combatFraction | number | 0.2 | Share of Spirit regen that continues in combat for Trolls (Options clamps 0-1). |
| estimateQuestLevel | boolean | true | Gear list estimates quest item levels (Gear). |
| showSuffixHints | boolean | true | Show random-suffix Spirit hints (UI/Book). |
| ahUseOther | boolean | true | No TRC reader. **[SW]** migrated once by Spirit Watch. |
| ahScanner | string | "self" | Dead key. |
| ahButton | boolean | true | Dead key. |
| ahAhead | boolean | false | No TRC reader. **[SW]** migrated once. |
| ahMaxPrice | number (gold) | 0 | No TRC reader. **[SW]** migrated once. |
| ahDealPct | number (%) | 40 | No TRC reader. **[SW]** migrated once. |
| ahSort | string | "value" | Dead key. |
| tipUpgrade | boolean | true | Upgrade line in item tooltips (Tooltip, Options). |
| tipPrice | boolean | true | Dead key. |
| chatAlert | boolean | true | Chat alert for upgrades (Tooltip, Options). |

Keys Core writes outside the defaults list: `lang` ("en"/"pt"), `goldWine` (true once set), `theme` (string, "ascension" default). Other account keys written by slash commands are listed in core-events-and-slash.md.

## 3. Inputs (WoW API and events)
- Game APIs: GetItemInfo / GetItemStats / GetItemQualityColor or their C_Item versions; C_UnitAuras.GetAuraDataByIndex or UnitBuff; InCombatLockdown, UnitAffectingCombat; issecretvalue (may be missing); UnitHealth, UnitHealthMax; C_TooltipInfo.GetItemByID; globals ITEM_CLASSES_ALLOWED, LOCALIZED_CLASS_NAMES_MALE; GetLocale; StaticPopupDialogs, StaticPopup_Show, YES, NO; print.
- Event: ADDON_LOADED for this add-on (settings setup).

## 4. Outputs (frames, texts; EN / PT table)
| Where | EN | PT | Note |
|---|---|---|---|
| Chat prefix | Troll Warrior Companion: | (same) | Add-on name, not translated. |
| Safe error (red label part) | `<label> failed:` `<error>` | `<label> falhou:` `<error>` | (new wording; replaces inherited text). Today EN only. |
| Language set to PT | — | idioma: português. As páginas das Opções mudam depois de /reload. | Printed in the new language. Azr's text. |
| Language set to EN | language: English. The Options pages follow after /reload. | — | Azr's text. |
| Confirm popup buttons | game's YES / NO | game's YES / NO | Client-localised. |

Labels passed to Safe by Core (shown inside the error line). Proposed fresh labels (new wording; replaces inherited text) where the old label was inherited:
| Event / step | Label today | Proposed label |
|---|---|---|
| per-tick regen sampling | regen sample | regen update |
| per-tick window refresh | window refresh | floating window update |
| floating window init | window setup | floating window build |
| character panel init | character panel | character panel tab |
| gear scan start | item scan | gear scan |
| minimap button init | minimap button | minimap icon |
| tooltip hooks init | item tooltips | tooltip lines |
| fight start / end | pull start / pull end | fight start / fight end |
Azr's labels (keep): options, damage meter, dungeons, wishlist, target, bloodrage, getting hit, health, damage taken, pull refresh.

## 5. Public contract
| Name | Signature / shape | Used by |
|---|---|---|
| `_G.TrollRegenCompanion` | the namespace table | **[SW]** Market.lua, Ledger.lua, UI.lua |
| `TRM.version` | string | UI/Book.lua, UI/Tabs/Help.lua, status command |
| `TRM.color` | colour escape string | CharacterPanel.lua |
| `TRM.MAX_PULLS` | number 100 | Core only |
| `TRM.API.GetItemInfo/GetItemStats/GetItemQualityColor` | pass-through functions | ~23 TRC files; **[SW]** Market.lua uses `TRM.API.GetItemInfo(link or id)` first return (name) |
| `TRM.CanReadAuras()` | -> boolean | Buffs.lua, Core |
| `TRM.GetBuff(i)` | -> name, icon, duration, expirationTime, spellId, auraInstanceID (or nil) | Buffs.lua, Core |
| `TRM.IsNumber(v)` | -> boolean | Dungeons, Insights, QoL, QoL2, Tooltip, UI/Tabs/Buffs, UI/Tabs/Home, Core |
| `TRM.Health()` | -> current, max or nil, nil | CharacterPanel, Dungeons, Smart, UI/HUD, UI/Tabs/Buffs, Core |
| `TRM.IsFakeItem(name)` | -> boolean | Gear.lua, Scanner.lua |
| `TRM.IsExcludedItem(name)` | -> boolean | Gear.lua, Scanner.lua |
| `TRM.WarriorAllowed(itemID)` | -> boolean | Gear.lua, Scanner.lua |
| `TRM.memCaches` | name -> { getter, clearer } | 12 files register; Optimize.lua reads |
| `TRM.memMarks` | list of { label, KB } | Data/Guide.lua (creates), Data/Locale, ItemSource, Optimize, Options |
| `TRM:Safe(label, fn, ...)` | -> boolean ok | ~20 TRC files |
| `TRM:Print(...)` | prints one prefixed line | ~24 TRC files |
| `TRM:Confirm(text, onYes)` | shows yes/no popup | Options, UI/Tabs/Bis, Calculator, Farm, Pulls, Talents, /trc wipe |
| `TRM:SetLanguage(lang)` | see 2.13 | Markers, Options, UI/Guide, UI/HUD, /trc lang |
| `TRM.FormatTime(s)` | -> string | Buffs, CharacterPanel, Dungeons, QuestXP, UI/HUD and 5 tabs |
| `TRM.FormatNumber(n)` | -> string | Insights, UI/HUD, Farm, Gear, Pulls tabs |
| `TRM:MissingFiles()` | -> list of path strings | Core (login, status) |
| `TRM.loadedFiles` | path -> true | written by 22+ files; read by MissingFiles |
| `TRM.db` | the account saved table | ~47 TRC files; **[SW]** Ledger.lua (presence check), Market.lua (`db.wishAlert`, a Wishlist setting, read as "false means off") |
| `TRM.char` | the character saved table | ~17 TRC files |

Other add-on parts Core calls during setup: the skin's theme function (`TRM.Skin.ApplyTheme(themeName)`, UI/Skin.lua).

## 6. Saved data
`TrollRegenCompanionDB` (= `TRM.db`):
- All keys of 2.17 (written only when nil).
- `lang` string "en" | "pt"; `goldWine` boolean marker; `theme` string.
- Deleted on every load: `maxPulls`.
- **[SW]** Spirit Watch reads, once (its own flag `migratedTRC`), `ah`, `ahHistory`, `ahCheapTold`, `ahLastScan`, `ahUseOther`, `ahAhead`, `ahMaxPrice`, `ahDealPct`, then sets `ah`, `ahHistory`, `ahLive`, `ahCheapTold`, `ahLastScan` to nil in this table.
`TrollRegenCompanionCharDB` (= `TRM.char`): `pulls` list created if missing and trimmed to 100 (shape in core-pull-tracking.md).

## 7. Edge cases and guards
1. Before ADDON_LOADED `TRM.db` is nil: every language choice falls back to EN; the regen model falls back to the default numbers (core-regen-model.md).
2. Secret values: IsNumber and Health never raise; they return false / nil.
3. Aura API errors are swallowed (nil result).
4. WarriorAllowed never caches an "unknown" answer; an item first seen before its tooltip loads is re-checked later.
5. Safe reports each label once per session to avoid chat spam in per-frame loops.
6. Confirm without the popup system acts immediately (no question).
7. Language switch while windows are closed is fine; each refresh function is optional.

## 8. Notes for the rewrite
- Must not change: the global name `_G.TrollRegenCompanion`; saved-variable names; every key name, type and default in 2.17 (Spirit Watch migration reads four `ah*` keys); `TRM.API` entry names; return shapes listed in section 5; `lang` values "en"/"pt"; theme value "ascension"; `TRM.loadedFiles` path spelling.
- Safe to change: internal structure, the Safe labels, the popup key name (only Core uses it), the fake-item rules' implementation (keep the same results).
- Open questions for the owner:
  1. The namespace is called `TRM` in every file (inherited name). Renaming the local alias is safe; the public global stays `_G.TrollRegenCompanion`.
  2. Dead default keys (`showBuffStrip`, `ahScanner`, `ahButton`, `ahSort`, `tipPrice`) can be dropped. `ahUseOther`, `ahAhead`, `ahMaxPrice`, `ahDealPct` are only read by Spirit Watch's one-time migration; dropping them only affects players who never ran Spirit Watch 1.8+ (their SW settings would start at SW defaults).
  3. The whole-word "old" rule in the fake-item filter also hides any real item whose name contains the word "Old"; check whether that is wanted.
  4. Safe discards return values; keep that (callers rely only on the boolean).
