# Character window additions — behaviour spec
Replaces: `CharacterPanel.lua` lines 1-326 (whole file; rewritten as one unit). Status: lines 7-17, 44-82 and 316-321 inherited from Troll Regen Meter (Spirit stat tooltip lines, stat frame search, init ticker; identical in the TRM-old variant). The side tabs (Companion tab, Spirit Watch tab, column search, `/trm tabcheck`) are Azr's (1.8.2 / 1.8.5) and are specified here because the file is rewritten whole.

## 1. Purpose
Two additions to the game's character window (C):
1. Extra regen lines at the end of the Spirit stat's hover tooltip (what your Spirit gives in health per second, resting and in a fight, and how far you are from the guide goal).
2. A Troll Warrior Companion side tab in the column of round tabs outside the character window's right edge (click: open the Companion), and right under it a Spirit Watch tab when that add-on is loaded (click: open Spirit Watch).

## 2. Behaviour

### 2.1 Start-up (`TRM:InitCharacterPanel()`)
1. Called once by Core at login through `Safe` (label "character panel"), Warriors only.
2. Runs the Spirit stat frame search (2.2) immediately.
3. If the client has a repeating timer API: every 2 seconds, forever, IF the character window exists and is shown: run the Spirit stat frame search again and place the side tabs (2.4) inside `Safe` (label "character tab"). Nothing runs while the window is closed.

### 2.2 Finding the Spirit stat frame
Rules (no hook on the character window itself or on any game function — only the stat frames' own hover script is post-hooked, which avoids the "add-on blocked from an action" taint popup):
1. Always hook the game frame named `CharacterStatFrame5` if it exists (stat 5 = Spirit).
2. Then check the frames named `<prefix><n>` for prefixes `CharacterStatFrame`, `PlayerStatFrameLeft`, `CharacterAttributesFrameStat` and n = 1..6. For each existing, not-yet-hooked frame: find its label (the frame's `Label` field, else the global named `<frameName>Label`); if the label text contains the game's localized Spirit word (global `SPELL_STAT5_NAME`, plain substring), hook it.
3. Each frame is hooked at most once (remember hooked frames for the session).
4. The hook (runs after the game's own hover script): read the label text again; if a label text exists, the Spirit word is known, and the text does NOT contain it, do nothing (the frame now shows another stat). Otherwise, if the shared game tooltip is owned by this frame, append the regen lines (2.3).

### 2.3 Regen lines on the Spirit tooltip
Only when the add-on is ready (`TRM.ready`). Data: model = `TRM:Current()`; Spirit total, base and positive buffs = `TRM:GetSpirit()`; max health = `TRM.Health()` (treated as 0 if unusable/secret). Lines appended, in order (two-column lines unless noted):
| # | Shown when | Left (colour) | Right (colour) |
|---|---|---|---|
| 1 | always | blank line | |
| 2 | always | add-on name in the add-on accent green `3fe08a` (single line) | |
| 3 | always | Spirit label (white) | `total` + two spaces + dim (`9c9c9c`) breakdown base / gear / buffs, where gear = max(0, total - base - buffs) (white) |
| 4 | always | resting label (green 0.25, 0.88, 0.54) | resting hp/s (1 decimal), resting per 5 s (= hp/s x 5, integer), resting per minute (integer) (white) |
| 5 | always | fight label (soft red 1, 0.4, 0.35) | same three numbers for the in-fight rate (white) |
| 6 | always | regen tick label (grey 0.8) | resting tick and in-fight tick, health per tick, 1 decimal (white) |
| 7 | model HP5 > 0 | HP5 label (grey 0.8) | HP5 integer (white) |
| 8 | max health > 0 | fight regen as % of max health per minute label (grey 0.8) | in-fight per minute / max health x 100, 1 decimal + `%` (white) |
| 9 | max health > 0 and resting hp/s > 0 | empty-to-full label (grey 0.8) | max health / resting hp/s in the add-on time format (white) |
| 10 | max health > 0 and the goal Spirit is known | goal label (grey 0.8) | if goal - Spirit > 0: goal Spirit and how many more, amber (1, 0.8, 0.3); else goal Spirit "reached", green (0.3, 1, 0.3) |
| 11 | always | "+10 Spirit" label (grey 0.6) | in-fight hp/s gained by 10 Spirit and resting hp/s gained by 10 Spirit, 2 decimals (grey 0.6) |
Then the tooltip is re-shown so it resizes.

Numbers (all from the shared regen model in Core.lua / `Data/Guide.lua`, game measurements credited to the WoWSims Forever team, github.com/wowsims/forever PR #655):
- one regen tick every 2.02 s; tick from Spirit = 0.9476 x Spirit up to 50 Spirit, else 9.48 + 0.758 x Spirit; Troll racial x1.2 (resting); in a fight 20 % of the Troll tick continues (0 for non-Trolls); HP5 adds HP5 / 5 per second in and out of a fight; Bloodrage zeroes the Spirit part for 10 s. The model's own calibration factor (from your measured resting ticks) is already inside `TRM:Current()`.
- "+10 Spirit" = 10 x the model's per-Spirit rates (`hpsPerSpiritCombat`, `hpsPerSpiritOOC`).
- Goal: Spirit needed so the in-fight regen restores 25 % of max health per minute (`TRM.Guide.Formula.targetPctPerMin` = 0.25; public guide data), from `TRM:SpiritForCombatPct(maxHealth, 0.25)`. That function returns nothing for non-Trolls (then line 10 is skipped). NOTE: this tooltip calls it WITHOUT the player's HP5, so here the goal ignores HP5, while the Buffs tab, Home and Dungeons pass HP5 (see 8).

### 2.4 Side tabs
**Creation** (first placement, out of combat):
1. If the account setting `charTab` is `false`: hide both tabs (if made) and stop. Unset or true = on.
2. Companion tab, made once: a `Button` named `TrollRegenCompanionCharTab`, parent the character window, from the game's large side-tab template. Icon = `Interface\AddOns\TrollRegenCompanion\Art\Logo`; the template's own tooltip title = "Troll Warrior Companion"; mouse enabled; starts unchecked and hidden. If the template cannot be created (client without it), there is no tab and placement stops.
3. Spirit Watch tab, made once, only if Spirit Watch is loaded with a UI toggle available (`_G.SpiritWatch.UI.Toggle`): `Button` named `TrollRegenCompanionSpiritWatchTab`, same template, icon `Interface\AddOns\SpiritWatch\Art\Icon`, title "Spirit Watch".
4. Click behaviour (both): the tab unchecks itself (it never stays "selected" like a game panel tab), then acts. If the template offers a custom mouse-up handler, act on a LEFT button release inside the tab; otherwise on a normal click.
   - Companion tab: `TRM:OpenBook(nil, true)` — open the Companion on the last tab used, never closing it.
   - Spirit Watch tab: Spirit Watch's UI `Toggle` (opens or closes its window).
5. Hover (post-hook after the template's own tooltip): if the template did not already take the tooltip, own it (anchor right of the tab) and add the title in gold (1, 0.82, 0). Then:
   - Companion tab: the click hint (grey 0.8); if the add-on is ready: a blank line, then the in-fight and resting rate lines exactly as on the minimap button (labels soft red / green, values `x.x hp/s` white).
   - Spirit Watch tab: its click hint (grey 0.8).

**Placement** (`TRM.PlaceCharacterTab`, every 2 s while the character window is shown, and when the Options checkbox changes):
1. Do nothing if the character window is missing or `InCombatLockdown()` is true (tabs are never created, moved or re-parented in combat).
2. Find the bottom tab of the side column:
   - Needs the character window's left, right, top and bottom edges; otherwise no column.
   - A candidate is a VISIBLE frame that is not one of our two tabs and not anchored to one of them, with: left edge at or right of the window's horizontal middle and at most 340 px right of the window's right edge; width and height each 24-70 px; width/height ratio 0.6-1.6; top at most 4 px above the window top; bottom at most 40 px below the window bottom.
   - Search first the character window's children down to three levels. Group candidates whose left edges are within 3 px of each other. A column is a group of 2 or more whose left edge is at least (window right - 12). Pick the LEFTMOST such column.
   - If no column was found and the client can enumerate all frames, and the last full search was more than 10 s ago: check every frame in the UI the same way and pick again (at most once every 10 s).
   - In the picked column, order tabs from top to bottom; starting at the top one, step to the next tab while (previous tab's bottom - next tab's top) <= previous tab's height + 6 px (tab gap 2 + 4 tolerance); stop at the first tab that fails. The last tab reached is the anchor (a tab after a large gap does not belong to the stack).
3. If an anchor was found: put the Companion tab under it (rule below). If none was found and the Companion tab's current anchor is missing or no longer visible: hide the Companion tab (never float it over nothing). Otherwise leave it where it is.
4. Spirit Watch tab: if the Companion tab is shown, put it under the Companion tab; else hide it.
5. "Put under" rule: when the anchor differs from the last one used: move the tab to the anchor's parent (if different), give it the anchor's frame strata and the anchor's frame level + 1, anchor the tab's top-left to the anchor's bottom-left with a 2 px gap; remember the anchor. Then show the tab.

### 2.5 Diagnostics (`TRM:CharTabCheck()`, `/trm tabcheck`)
1. If the character window is not shown: print the "open the character window first" line (section 4) and stop.
2. Reset the 10 s full-search timer, run the column search in report mode, printing: a summary line (window left-right x, number of candidates, column found as "N tabs at x X" or "none"), then one line per column tab (or per candidate if there is no column) with frame name (or `?`), x and top.
3. Print the tab state ("shown" / "hidden" / "not made") and the raw `charTab` option value.
4. For each existing tab: one line with name, visible, width x height, effective alpha, strata and level, x and top, parent name, anchor name with its strata and level; then a line with the icon texture.
These lines are developer diagnostics, English only.

## 3. Inputs (WoW API and events)
| Input | Use |
|---|---|
| `CharacterFrame` (edges, children, shown state) | tab search and placement, ticker condition |
| stat frames `CharacterStatFrame1..6`, `PlayerStatFrameLeft1..6`, `CharacterAttributesFrameStat1..6`, their `Label` / `<name>Label` | Spirit tooltip hook |
| `SPELL_STAT5_NAME` (game global, localized "Spirit") | identify the Spirit frame |
| `GameTooltip` (`IsOwned`, lines) | tooltips |
| `LargeSideTabButtonTemplate` (game template), its `Icon`, `SetFillToInterior`, `SetChecked`, `SetCustomOnMouseUpHandler`, `tooltipText` | side tabs |
| `EnumerateFrames` | wide column search |
| `InCombatLockdown()` | placement guard |
| repeating timer (`C_Timer.NewTicker`, 2 s) | polling |
| `TRM:Current()`, `TRM:GetSpirit()`, `TRM.Health()`, `TRM:SpiritForCombatPct()`, `TRM.Guide.Formula.targetPctPerMin`, `TRM.FormatTime`, `TRM.ready`, `TRM.color` | Core / Guide |
| `TRM:OpenBook()` (UI/Book.lua) | Companion tab click |
| `_G.SpiritWatch.UI.Toggle` **[SW]** (provided by SpiritWatch) | Spirit Watch tab |
No game events are registered; everything is polling + hover scripts.

## 4. Outputs (frames, texts; EN / PT table)
Frames: `TrollRegenCompanionCharTab`, `TrollRegenCompanionSpiritWatchTab`; lines on the game tooltip.

Spirit tooltip (all rows below are **(new wording; replaces inherited text)** — every current string appears verbatim in both old add-ons, except the add-on name):
| Row | Current EN | Current PT | Rewrite EN | Rewrite PT |
|---|---|---|---|---|
| 2 | Troll Warrior Companion | same | keep (Azr's name) | keep |
| 3 label | Spirit | Espírito | keep (the game's stat name) | keep |
| 3 value | `%d  (base %d, gear %d, buffs %d)` | `%d  (base %d, equipamento %d, buffs %d)` | `%d  (%d base + %d gear + %d buffs)` | `%d  (%d base + %d equipamento + %d buffs)` |
| 4 label | Out of combat | Fora de combate | Resting | Descansando |
| 5 label | In combat | Em combate | In a fight | Em luta |
| 4/5 value | `%.1f hp/s  -  %.0f /5s  -  %.0f /min` | same | `%.1f hp/s, %.0f per 5 s, %.0f per min` | `%.1f hp/s, %.0f a cada 5 s, %.0f por min` |
| 6 label | Regen tick (every 2s) | Tick de regeneração (a cada 2 s) | Each regen tick (about 2 s) | Cada tick de regen (cerca de 2 s) |
| 6 value | `%.1f OOC / %.1f combat` | `%.1f fora de combate / %.1f em combate` | `%.1f resting, %.1f in a fight` | `%.1f descansando, %.1f em luta` |
| 7 label | HP5 (works in combat) | HP5 (funciona em combate) | HP5 (also heals in a fight) | HP5 (também cura em luta) |
| 8 label | Combat regen % max HP / min | Regeneração em combate, % da vida máxima / min | Fight regen a minute, % of max health | Regen em luta por minuto, % da vida máxima |
| 9 label | Empty to full out of combat | De vazio a cheio fora de combate | Resting from empty to full | Descansando do zero até cheio |
| 10 label | Guide goal (25%/min) | Meta do guia (25%/min) | `Goal: %d%% of max health a minute` (percent from the Guide constant) | `Meta: %d%% da vida máxima por minuto` |
| 10 value, short | `%.0f Spirit (%.0f more)` | `%.0f de Espírito (faltam %.0f)` | `%.0f Spirit, %.0f to go` | `%.0f de Espírito, faltam %.0f` |
| 10 value, reached | `%.0f Spirit - reached` | `%.0f de Espírito - alcançado` | `%.0f Spirit, done` | `%.0f de Espírito, atingida` |
| 11 label | Each +10 Spirit | Cada +10 de Espírito | Every 10 more Spirit | A cada 10 de Espírito a mais |
| 11 value | `+%.2f hp/s combat, +%.2f OOC` | `+%.2f hp/s em combate, +%.2f fora de combate` | `+%.2f hp/s in a fight, +%.2f resting` | `+%.2f hp/s em luta, +%.2f descansando` |

Side tabs and diagnostics (Azr's; keep, except the two rate labels which reuse the new words for consistency with the minimap button):
| Where | EN | PT |
|---|---|---|
| Companion tab title | Troll Warrior Companion | same |
| Companion tab hint | Click: open the Companion | Clique: abrir o Companion |
| Companion tab rate lines | In combat / Out of combat (current) -> Fight regen / Rest regen | Em combate / Fora de combate -> Regen em luta / Regen em descanso |
| Spirit Watch tab title | Spirit Watch | same |
| Spirit Watch tab hint | Click: open Spirit Watch (auction house) | Clique: abrir o Spirit Watch (casa de leilões) |
| `/trm tabcheck`, window closed | open the character window (C) first | abra a janela do personagem (C) primeiro |
| `/trm tabcheck` report lines | `tabcheck: window %d-%d, %d candidates, column: %s`; `%d tabs at x %d`; `none`; `  %s  x %d  top %d`; `tab: %s, option %s`; `shown`/`hidden`/`not made`; per-tab detail line; `  icon: %s` | English only (debug) |

## 5. Public contract
| Name | Kind | Signature / effect | Used by |
|---|---|---|---|
| `TRM:InitCharacterPanel()` | method | hooks the Spirit frame now and starts the 2 s ticker | Core.lua (login, `Safe`) |
| `TRM.PlaceCharacterTab` | function FIELD (called without self, takes no arguments) | creates/places/hides the side tabs; no-op in combat | Options.lua (character-tab checkbox, via `TRM:Safe("character tab", TRM.PlaceCharacterTab)`) |
| `TRM:CharTabCheck()` | method | prints the diagnostics | Core.lua (`/trm tabcheck`) |
| `TrollRegenCompanionCharTab` | global frame name | the Companion tab | Options.lua (reads `_G.TrollRegenCompanionCharTab` to hide it when unticked) |
| `TrollRegenCompanionSpiritWatchTab` | global frame name | the Spirit Watch tab | none found; keep |
| consumed: `_G.SpiritWatch.UI` with method `Toggle` | **[SW]** | SpiritWatch must keep exposing `SpiritWatch.UI:Toggle()` | this file |
SpiritWatch does not call any name defined here.

## 6. Saved data
| Key | Where | Type | Default | Notes |
|---|---|---|---|---|
| `charTab` | `TrollRegenCompanionDB` | boolean or unset | unset = on | only `false` turns the tabs off; written by Options |
Reads `lang` for strings. Nothing per character. No migrations.

## 7. Edge cases and guards
1. Combat lockdown: tab creation, re-parenting, strata/level changes and anchoring happen only out of combat; the ticker simply skips while fighting. The Spirit tooltip lines are allowed in combat (plain tooltip text).
2. Secret values: max health comes through `TRM.Health()` (nil when secret -> treated as 0, so lines 8-10 are skipped). Spirit comes from Core's cached reader (last usable value).
3. Never hook `CharacterFrame` scripts or game functions (taint popup); only `HookScript` on stat frames' hover and on our own tabs.
4. Stat frames may be reused for another stat: the hover hook re-checks the label each time.
5. Missing template, missing `CharacterFrame`, missing timer API, missing `EnumerateFrames`: each degrades to "no tab" / "no polling" / "child search only" without errors. All tab work runs inside `Safe`.
6. Frame geometry may be unknown (nil edges) for hidden or unanchored frames: such frames are skipped.
7. No column found: the tab stays at its last visible anchor, or hides if that anchor is gone.
8. Spirit Watch loaded after the first placement: its tab is created on a later placement pass (every 2 s while the window is open).
9. The wide frame enumeration is costly: at most once per 10 s, only when the child search failed.

## 8. Notes for the rewrite
- MUST keep: global tab names; `TRM.PlaceCharacterTab` as a self-less function field; `charTab` semantics (only `false` disables); no taint-prone hooks; no work in combat lockdown; Spirit Watch tab only when `SpiritWatch.UI.Toggle` exists and only under a shown Companion tab; Companion tab click never closes the Companion.
- SAFE to change: the exact candidate thresholds if the same tabs are found (keep them documented), polling interval (2 s is fine), tooltip colours, the new wording above.
- Open questions / flags:
  1. Line 10 calls the goal WITHOUT HP5, unlike every other screen (Buffs tab, Home, Dungeons, `/trm regen`), so the character tooltip can disagree with them. Recommend passing the model HP5 in the rewrite; owner to confirm.
  2. The goal label hard-codes "25%"; the rewrite should print the percentage from `targetPctPerMin`.
  3. The "every 2s" tick label: the model uses 2.02 s; the new wording says "about 2 s".
  4. The column-search approach mirrors how another Forever add-on places its side tab (an idea only, no code): keep it as a description of rules, as above.
