# Buff tracker — behaviour spec
Replaces: `Buffs.lua` lines 1-202 (whole file). Status: inherited from Troll Regen Meter (lines 10-59, 63-176, 178-189 match the original; the TRM-old variant matches 10-176 and 178-189). Azr's additions: the in-combat guard, the HP5 dirty flag hand-off, EN/PT strings, translated labels.

## 1. Purpose
Reads the player's helpful auras (out of combat only), sorts each one into the buff categories defined in `Data/Guide.lua` (`TRM.Guide.BuffCategories`), and publishes a per-category "have / missing" state that the regen window's buff icons, the Buffs & Food tab, the pull recorder and the slash commands read. It also builds the hover tooltip for one category and picks the best option to suggest at the player's level.

## 2. Behaviour

### 2.1 Dirty flag and when a scan runs
1. The module keeps one "dirty" flag. It starts dirty at load.
2. Marking dirty (public `MarkBuffsDirty`) sets the flag AND sets the add-on field `buffHP5Dirty = true` (the regen model's HP5-from-buffs cache, see 2.7).
3. Dirty is set by (callers live in other files): the player's `UNIT_AURA`; `PLAYER_REGEN_ENABLED` (leaving combat); toggling the optional categories (Options checkbox, `/trm optional`, the Buffs tab "Optional" button).
4. A scan request (public `ScanBuffs`) does a real read only when BOTH: the flag is dirty, AND auras may be read now (`TRM.CanReadAuras()` is true: not `InCombatLockdown()` and not `UnitAffectingCombat("player")`). Otherwise it returns the current state table unchanged (in combat this is the last out-of-combat read; the flag stays dirty so the first request after combat reads again).
5. There is no timer throttle: scan requests come from the regen window refresh (every 0.25 s, or every 1 s in light mode out of a pull) and from the Buffs tab refresh; the dirty flag makes all but the first request after a change free.
6. The flag is cleared BEFORE the read starts and before listeners are notified, so a listener that asks for a scan again gets the cached state (no recursion loop).

### 2.2 Reading the auras
1. Buff slots 1..40 of the player, helpful filter, in index order, through the add-on's shared reader `TRM.GetBuff(index)` (Core.lua; returns name, icon, duration, expiration time, spell ID, aura instance ID; nil at the first empty slot or on error). Stop at the first slot with no name.
2. For each aura, read its tooltip body text: all left-side tooltip lines from the SECOND line to the last (line 1 is the aura name), joined with a newline. Empty string when nothing is readable.
   - Preferred path (modern client): the tooltip-data API, protected call. If the aura instance ID is known and the by-instance-ID getter exists, use it; else, if the by-index getter exists, use that with the slot index. If the call succeeded, use its lines (no data = empty string).
   - Fallback (tooltip-data API missing, neither getter present, or the call failed): a hidden scanning tooltip frame created once, on first need, from the game's standard tooltip template, parented to `UIParent`, owned by `WorldFrame` with no anchor. Clear it, load the player buff by slot index, read its left text lines 2..last.
   - The fallback frame currently has the global name `TRMScanTooltip` (an inherited name: it comes from the original add-on). No other file or add-on reads that global. **The rewrite must give it a new, TRC-owned name** (for example `TrollRegenCompanionScanTip`) or no name at all if the line reading can be done through the frame's own regions.
3. Each aura becomes a record: name, icon, duration, expires (absolute expiration time, 0 for no expiry), spell ID, text (tooltip body), index (slot).

### 2.3 Matching an aura to categories
Categories are processed in guide order. A category (schema owned by `Data/Guide.lua`) may carry: `key`, `label`, `icon`, `ids` (set of spell IDs), `names` (set of exact aura names), `text` (Lua pattern searched in the tooltip body), `foodText` (Lua pattern, food only), `camp` (plain lower-case substrings), `campText` (Lua patterns on lower-case text), `options`, `optional`, `passive`, `catchAll`, `note`.

A category MATCHES an aura when any of these holds, checked in this order:
1. the aura's spell ID is in `ids`;
2. the aura's name is in `names` (exact, case-sensitive);
3. `foodText` is set, the aura's name is exactly `Well Fed`, and the tooltip body contains the `foodText` pattern;
4. `text` is set and the tooltip body contains the `text` pattern.

Assignment rules for one aura:
1. **Camp Benefits aura**: if the aura name is exactly `Camp Benefits`, or the lower-cased body contains `camp benefits`, the aura is "claimed" (it never goes through rules 2-3 below, even if no line matches). Each non-empty line of its tooltip body is tested separately:
   - Lower-case the line. Walk the categories in guide order; a category hits when the line contains any of its `camp` strings (plain substring), or, failing that, matches any of its `campText` patterns.
   - The FIRST category hit receives one synthetic entry; then go to the next line (a line feeds at most one category).
   - Synthetic entry: name = camp prefix + label, where label is the text before the first colon at the start of the line (or the word for "Camp" when the line has no colon) — see section 4 for the visible wording; icon, duration, expires, spell ID, index = those of the Camp Benefits aura; text = that single line (original case).
2. **Normal categories**: walk categories in guide order, skipping `catchAll` ones; the first category that matches gets the aura; stop.
3. **Catch-all**: only if no normal category took it, the aura is added to EVERY `catchAll` category that matches (today there is one: "Other Spirit Buffs", any tooltip mentioning Spirit).
4. An aura that matches nothing is ignored.

### 2.4 The published state
After the read, the module replaces the public state table (see 5) with a fresh table keyed by category key. Every category in the guide has an entry, even when empty. For each entry, `have` is true when it holds at least one aura, OR when the category is `passive` and the player is a Troll (`TRM.isTroll`); otherwise false (never nil). Then, if the add-on defines `OnBuffsChanged` (UI/HUD.lua does), it is called once. The new table is returned.

Before the first successful scan the state table is an empty table (no keys); every reader must treat a missing key as "not have".

### 2.5 Best option for a category
Input: a category. If it has no `options`, the answer is nothing (nil). Otherwise walk `options` in list order (each option = name, minimum level, effect text) and keep the LAST one whose minimum level is at or below the player's current level (`UnitLevel("player")`). If none qualifies, answer the FIRST option. Note: the lists are ordered "weakest to strongest" by the guide author, not by level, so "last qualifying in list order" is the rule — do not sort by level.

### 2.6 Visible categories
Returns a new list of categories in guide order containing each category that is NOT optional, OR is optional and the account setting `showOptional` is on, OR is optional and currently `have` (an optional buff you actually have always shows).

### 2.7 Contribution to the regen model (contract only; the code lives in Core.lua)
1. Spirit from buffs is NOT computed here. The model reads total Spirit from the game's Spirit stat (stat index 5), whose positive-buff part is what every panel shows as "Spirit from buffs". The tracker only explains which buffs are up.
2. HP5 from buffs: Core keeps a cached sum `buffHP5Cache` (add-on field, number). It recomputes it only when `buffHP5Dirty` is true (or the cache is still empty) AND auras may be read; it then clears `buffHP5Dirty`, scans buff slots 1..40 the same way, and adds a fixed HP5 per known Troll's Blood spell ID: 3219 = 2, 3222 = 6, 3223 = 12, 24361 = 20 (game data: the four Troll's Blood elixirs, Minor/Lesser/normal/Major, matching their item tooltips; the same numbers appear in the guide's options list). In combat the last value is kept.
3. The tracker's only duty toward this cache is to set `buffHP5Dirty = true` whenever it marks itself dirty. Readers of `buffHP5Cache`: Core (`GetHP5`, third return value = buff HP5), `QoL.lua` (gear-swap chat line), `UI/Tabs/Bis.lua` and the Buffs tab (via `GetHP5`).

### 2.8 Category tooltip
Input: a category and the frame that owns the tooltip. Uses the shared game tooltip, anchored bottom-right of the owner.
1. Title: the category label, passed through the add-on translator (EN/PT), gold (1, 0.82, 0).
2. If the category holds auras: for each aura, in the order they were matched, a two-column line:
   - left: the aura icon at 14 px inline, a space, the aura name; green (0.3, 1, 0.4);
   - right: when the aura has an expiry (> 0), two spaces then the time left (expires minus now) in the add-on time format (`m:ss`, or `h:mm:ss` from one hour; negative clamps to 0:00); otherwise empty; light grey (0.8).
   - then, if the aura's tooltip body is not empty, the body as a wrapped line indented by three spaces, grey (0.75).
3. Else, if the category is passive: one green (0.3, 1, 0.4) line, the "racial active" text when the player is a Troll, else the "not a Troll" text (both green today — see 8).
4. Else: the "missing" line in red (1, 0.3, 0.3); then, if a best option exists (2.5), a two-column line: left the "use" prefix + option name, white; right the option's effect text translated, light green (0.6, 1, 0.6).
5. Finally, if the category has a `note`, the translated note, wrapped, grey (0.6).
6. Show the tooltip. Callers may append lines afterwards and call show again (the Buffs tab does).

## 3. Inputs (WoW API and events)
| Input | Use |
|---|---|
| `TRM.GetBuff(i)` (Core; wraps `C_UnitAuras.GetAuraDataByIndex("player", i, "HELPFUL")` in a protected call, falls back to `UnitBuff`) | aura list |
| `TRM.CanReadAuras()` (Core) | combat guard |
| `C_TooltipInfo.GetUnitBuffByAuraInstanceID`, `C_TooltipInfo.GetUnitBuff` | tooltip body (modern) |
| hidden `GameTooltip`-template frame, `SetUnitBuff`, `NumLines`, left text regions | tooltip body (fallback) |
| `UnitLevel("player")` | best option |
| `GetTime()` | time left in the tooltip |
| `TRM.Guide.BuffCategories` | category definitions |
| `TRM.isTroll` | passive categories |
| `TRM.db.showOptional`, `TRM.db.lang` | visibility, language |
| Events (registered by Core, not here) | `UNIT_AURA` (player), `PLAYER_REGEN_ENABLED` -> mark dirty |

## 4. Outputs (frames, texts; EN / PT table)
Frames: one hidden scanning tooltip (fallback only). Tooltip lines on the shared game tooltip.

| Where | Current EN | Current PT | Rewrite EN | Rewrite PT |
|---|---|---|---|---|
| tooltip, passive + Troll | Active (racial passive) | Ativo (passiva racial) | On: Troll racial, always active | Ligado: racial de Troll, sempre ativo | 
| tooltip, passive + not Troll | Not a Troll | Você não é Troll | Troll racial only (this character isn't a Troll) | Só para Troll (este personagem não é Troll) |
| tooltip, nothing found | Missing | Faltando | Not on you | Você não tem |
| tooltip, suggestion prefix | `Use: ` + name | `Usar: ` + name | `Best for your level: ` + name | `Melhor para o seu nível: ` + name |
| synthetic camp entry name | `Camp: ` + label (EN only) | (none) | `Campsite: ` + label | `Acampamento: ` + label |
| camp label when the line has no colon | Camp | (none) | Campsite | Acampamento |

All five rewrite rows are **(new wording; replaces inherited text)**: these strings appear verbatim in both old add-ons. Category labels, notes and option effects are data from `Data/Guide.lua` translated through `Data/Locale.lua` (EXACT/PHRASES); they are another spec's concern. The camp prefix is part of an aura NAME stored in the state (shown by the HUD tooltip and the Buffs tab "active" status); build it in the current language at scan time, or (better) store the plain label and add the prefix when displaying.

## 5. Public contract
| Name | Kind | Signature / shape | Used by |
|---|---|---|---|
| `TRM.buffState` | field (table) | `[categoryKey] = { cat = <category table>, auras = { <aura>... }, have = boolean }`; `<aura>` = `{ name, icon, duration, expires, spellId, text, index }` (camp entries have the same fields). Empty table before the first scan. Replaced (new table) on every real scan. | Core.lua (pull start: categories with `have` and not `passive` -> pull's `buffs` list of labels and `buffCount`), UI/HUD.lua (`RefreshStrip`: `have`, `auras[1].icon`, `cat`), UI/Tabs/Buffs.lua (`have`, `auras[1].icon/.name/.expires`) |
| `TRM:MarkBuffsDirty()` | method | no args, no return; sets the dirty flag and `TRM.buffHP5Dirty = true` | Core.lua (UNIT_AURA, PLAYER_REGEN_ENABLED, `/trm optional`), Options.lua (optional checkbox), UI/Tabs/Buffs.lua |
| `TRM:ScanBuffs()` | method | no args; returns the state table (fresh or cached); side effect: may replace `TRM.buffState` and call `TRM:OnBuffsChanged()` | UI/HUD.lua (`InitHUD`, `RefreshHUD`), UI/Tabs/Buffs.lua |
| `TRM:BestOption(cat)` | method | returns an option triple `{ name, minLevel, effect }` or nil | UI/Tabs/Buffs.lua |
| `TRM:VisibleCategories()` | method | returns a new array of category tables, guide order | UI/HUD.lua (`BuildStrip`, buff icon row), UI/Tabs/Buffs.lua |
| `TRM:BuffTooltip(cat, owner)` | method | fills and shows `GameTooltip`; no return | UI/HUD.lua (buff icons), UI/Tabs/Buffs.lua (rows) |
| `TRM.buffHP5Dirty` | field (boolean) | set true here; read and cleared by Core `GetHP5` | Core.lua |
| `TRM:OnBuffsChanged()` | method, CONSUMED (defined in UI/HUD.lua) | called after each real scan if defined | defined by HUD; also called by UI/Tabs/Buffs.lua |
| `TRMScanTooltip` | global frame | inherited name, no external reader | none (rename) |

Consumed from elsewhere: `TRM.GetBuff`, `TRM.CanReadAuras`, `TRM.FormatTime`, `TRM.Translate`, `TRM.Guide.BuffCategories`, `TRM.isTroll`, `TRM.db`.

SpiritWatch: uses none of these names (no **[SW]** entries).

## 6. Saved data
- Reads `TrollRegenCompanionDB.showOptional` (boolean, default `false`, default set by Core). Never writes it (writers: Options, Core slash, Buffs tab).
- Reads `TrollRegenCompanionDB.lang` (`"en"`/`"pt"`) for strings.
- Indirect: Core stores, in each saved pull record of `TrollRegenCompanionCharDB.pulls[i]`, `buffs` (array of category `label` strings, English, as in the guide) and `buffCount` (number), taken from this state at pull start. Today only `buffCount` is read back (`Insights.lua`: fights with and without buffs); the `buffs` label list is stored but unread. Keep both fields and keep the labels as the English guide labels so old and new records stay comparable.
- Nothing else is saved; the state is rebuilt each session.

## 7. Edge cases and guards
1. **Combat / secret values**: auras are never read while `InCombatLockdown()` or the player is affecting combat; the last out-of-combat state is kept. This also avoids comparing or pattern-searching aura names and tooltip texts that this client returns as secret values in combat. The rewrite should additionally skip any name or text for which `issecretvalue` is true (treat as unreadable, not as a match) in case the client starts protecting auras out of combat too.
2. `GetBuff` errors are swallowed (protected call -> no aura -> scan stops). The tooltip-data call is protected; the fallback tooltip path is not — wrap it in the rewrite (a failure should give empty text, not abort the scan).
3. Missing tooltip lines (no data, or a line without left text) are skipped.
4. Category with no `ids`/`names`/`text`/`foodText` simply never matches through that rule.
5. Name-based rules (`Well Fed`, `Camp Benefits`, category `names`) are English. On a Portuguese game client only spell IDs and the English tooltip patterns work; the camp aura is still found if its body says "camp benefits". Keep this behaviour; extending it with localized names is allowed.
6. `OnBuffsChanged` may itself request a scan; the flag is already clean so no loop.
7. Errors in callers are isolated by Core's `Safe` wrapper ("window refresh", "buffs tab"); the tracker itself has no wrapper.
8. `TRM.db` may be absent very early: the language helper falls back to English.

## 8. Notes for the rewrite
- MUST keep: the public names and state shape in section 5; `have` always boolean; every guide category present as a key after a scan; the combat guard; setting `buffHP5Dirty`; the matching ORDER (ids, names, food, text; normal before catch-all; camp aura claimed and split per line; first category wins per line); "last qualifying option in list order" for the suggestion; the optional-but-active rule in visible categories.
- SAFE to change: the scanning tooltip's name (must change), how tooltip lines are read, internal storage of the dirty flag, the visible strings (use the new wording above), tooltip colours within the theme.
- Open questions / flags:
  1. The "not a Troll" line is green like the "active" line; a neutral or red colour would read better. No guide category is `passive` today, so the branch is currently unreachable; keep it for data compatibility.
  2. The synthetic camp name is built in English and stored in the state; prefer building the visible prefix at display time so the EN/PT switch applies.
  3. Category `label` values in `Data/Guide.lua` (e.g. "Divine Spirit / Faction Banner") and the camp/option strings come from the original add-on's data file; they belong to the Guide data spec.
