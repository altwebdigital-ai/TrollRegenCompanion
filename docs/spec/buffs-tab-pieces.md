# Buffs & Food tab — inherited pieces — behaviour spec
Replaces: `UI/Tabs/Buffs.lua` lines 80-83 (optional toggle), 141-146 (row status line and row hover), 162-165 (row icon state), 240-245 (refresh that rescans buffs); also the row status texts right after them (166-177), which carry inherited strings. Status: inherited from Troll Regen Meter (its Buffs page lived in `UI/Book.lua`; 141-146 and 240-245 match the original, and the TRM-old variant). The rest of the tab (layout, stats strip, goal zone, Bloodrage note, empty state, ordering) is Azr's and is described only as context.

## 1. Purpose
The Buffs & Food tab of the Companion window lists every visible buff category (Spirit buffs, foods, elixirs, Troll's Blood, optional ones) with its state (on with time left / on / not on with the best option to use), a hover tooltip with every option by level, an "Optional" toggle, and a stats strip (Spirit, HP5, combat hp/s from buffs). The inherited pieces are the toggle, the row texts and tooltip, the row icon, and the start of the refresh.

## 2. Behaviour

### 2.1 Optional toggle (80-83)
Triggered by the header button "Optional" and by the empty-state button (context). Steps:
1. Flip the account setting `showOptional`.
2. Mark buffs dirty (`TRM:MarkBuffsDirty()`).
3. Request a buff scan (`TRM:ScanBuffs()`).
4. Call `TRM:OnBuffsChanged()` explicitly (rebuilds the regen window's buff icons and refreshes this tab if it is open). This explicit call matters in combat, where the scan returns the cached state without notifying: the visible set must still change at once.

### 2.2 Row content (162-177)
Each list row shows one category (the list item). On fill:
1. Read the category's entry in `TRM.buffState`; "on" = entry exists and `have` is true.
2. Icon: the first matched aura's icon if any, else the category's icon; desaturated when not on.
3. Name column: the category label; optional categories get a dimmed suffix (colour `a09c92`) marking them as optional. The label passes through the skin's automatic EN/PT translation.
4. Status column (single line, no word wrap, fills the rest of the row; overflow is cut):
   - On with an aura: green (`3fe08a`) "on" word with colon, then the first aura's name, then, if that aura has an expiry, the time left (expiry minus now, add-on time format `m:ss` / `h:mm:ss`).
   - On without an aura (passive category): green "on" word, then the category note (raw).
   - Not on: red (`ff6e62`) "not on" word; then, if a best option exists (`TRM:BestOption`), an arrow `  ->  `, the option name, and the option effect translated, in parentheses, dimmed (`a09c92`).
   - The word always states the state (never colour alone).

### 2.3 Row hover (141-157)
1. Rows without a category do nothing.
2. Show the category tooltip (`TRM:BuffTooltip(category, row)`; see buffs.md 2.8).
3. If the category has options: add a blank line, a gold (1, 0.82, 0) header line "every option", then one two-column line per option in list order: left `name (minLevel)`, right the option effect translated in light green (0.6, 0.9, 0.6). Left colour white when the option's level is at or below the player's level, else grey (0.5). Show the tooltip again so it resizes.
4. Leaving the row hides the tooltip.

### 2.4 Refresh (238-294; inherited start 240-245)
Called when the tab is shown, on language change, and by `TRM:RefreshBuffsTab()` (from `OnBuffsChanged`, only when the Companion is open on this tab, through `Safe` label "buffs tab").
1. Apply language-dependent fixed texts if the language changed (context).
2. Request a buff scan (`TRM:ScanBuffs()`), then read `TRM.buffState` and `TRM:VisibleCategories()`.
3. Read Spirit (`TRM:GetSpirit()` -> total, base, positive buffs), HP5 (`TRM:GetHP5()` -> total, gear, buffs) and the current model (`TRM:Current()`).
4. Stats strip (context): Spirit total, HP5 total, "combat hp/s from buffs" = positive buff Spirit x the model's in-combat health per second per Spirit point (`hpsPerSpiritCombat`), shown as `+x.x` in green; detail line base / gear+enchants / buffs Spirit and gear / buff HP5; the guide goal zone.
5. Header subtitle "N of M active" counts visible categories that are on.
6. List order (context): missing first, then active, then optional, each group in guide order.
7. Empty list: show the empty state; its "show optional" button only when optional categories are hidden.

## 3. Inputs (WoW API and events)
| Input | Use |
|---|---|
| `TRM.buffState`, `TRM:ScanBuffs()`, `TRM:MarkBuffsDirty()`, `TRM:VisibleCategories()`, `TRM:BestOption()`, `TRM:BuffTooltip()` | Buffs.lua |
| `TRM:OnBuffsChanged()` | UI/HUD.lua |
| `TRM:GetSpirit()`, `TRM:GetHP5()`, `TRM:Current()`, `TRM.Health()`, `TRM:SpiritForCombatPct()` | Core.lua (stats strip, context) |
| `TRM:HP5ForHPS()` | Insights.lua (goal zone, context) |
| `UnitLevel("player")`, `GetTime()` | option colours, time left |
| `TRM.db.showOptional`, `TRM.db.lang` | toggle, language |

## 4. Outputs (frames, texts; EN / PT table)
Rows (icon 22 px, name column 260 px, status the rest), shared game tooltip.

| Where | Current EN | Current PT | Rewrite EN | Rewrite PT |
|---|---|---|---|---|
| status, on with aura | `Active: ` + name + ` - ` + time + ` left` | `Ativo: ` + name + ` - faltam ` + time | `On: ` + name + ` (` + time + ` to go)` | `Ligado: ` + name + ` (faltam ` + time + `)` |
| status, on without aura | `Active ` + note | `Ativo ` + note | `On ` + note | `Ligado ` + note |
| status, not on | `Missing` + `  ->  ` + option + ` (` + effect + `)` | `Faltando` + same | `Not on you` + `  ->  ` + option + ` (` + effect + `)` | `Você não tem` + same |
| label suffix | ` (optional)` | ` (opcional)` | ` (extra)` | ` (extra)` |
| hover header | All options: | Todas as opções: | Every choice, by level: | Todas as escolhas, por nível: |
| hover option line | `name (level)` / effect | same | keep (data + number) | keep |

All rows except the last are **(new wording; replaces inherited text)** (verbatim in both old add-ons' Book page). Use the same "On" / "Not on you" words as the buff tooltip (buffs.md section 4) so the two read alike. Colours stay: on green `3fe08a`, not-on red `ff6e62`, dim `a09c92`.

Out of these ranges but also inherited verbatim (flag for the owner; not rewritten by this spec): the Bloodrage foot note text "turns off ALL Spirit regen for 10 sec after each cast, before or mid pull. Only HP5 keeps ticking." and the empty-state button "Show optional". Suggested fresh EN/PT: "Bloodrage: every cast stops ALL Spirit regen for 10 seconds, before or during a pull. HP5 is the only regen left." / "Bloodrage: cada uso para TODA a regen de Espírito por 10 segundos, antes ou durante a luta. Só o HP5 continua." and "Show the extras" / "Mostrar os extras".

## 5. Public contract
This file defines no new public names for this range. Its exported page functions (`BuildBuffs`, `RefreshBuffs` on the Companion UI table) are Azr's and called by UI/Book.lua. It consumes the names listed in section 3. SpiritWatch: none.

## 6. Saved data
- `TrollRegenCompanionDB.showOptional` (boolean, default false): flipped by the toggle.
- `TrollRegenCompanionDB.lang`: read.
Nothing else.

## 7. Edge cases and guards
1. In combat the scan returns the last out-of-combat state; the tab still refreshes (time left keeps counting from the stored expiry).
2. A category with no entry in the state (before the first scan) shows as not on with its own icon.
3. Time left can go below zero between scans; the time format clamps to `0:00`.
4. Errors during refresh are reported once through `Safe` ("buffs tab") when triggered by `RefreshBuffsTab`.
5. `TRM.db` missing very early: strings fall back to English.

## 8. Notes for the rewrite
- MUST keep: the toggle sequence (flip, mark dirty, scan, explicit notify); first-aura icon/name/expiry as the row's source; desaturated icon when off; the word-carries-state rule; options listed in list order with level colouring.
- SAFE to change: wording (new wording above), the arrow glyph, column widths.
- Flag: the goal-zone tooltip of this tab names a real guide author ("KallTorak's guide ...") in visible text; Azr credits KallTorak deliberately (inspiration credit). Owner to confirm whether a guide author's public handle is acceptable or should read "public guide data" (not in the inherited ranges).
