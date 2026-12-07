# Regen window (HUD) — inherited pieces — behaviour spec
Replaces: `UI/HUD.lua` lines 459-470 (window frame creation, drag, position save), 574-579 (buff icon on/off look), 686-691 (health bar text and time to full), 839-855 (combat collapse getter/setter and section visibility), 870-881 (section choice and presets), 884-896 (combat fold switch), 968-978 (height animation). Status: inherited from Troll Regen Meter (459-470, 574-579, 686-691, 870-881 match the original) and from TRM-old additions (839-855, 884-896, 968-978 match only the TRM-old variant). Everything else in the file is Azr's and is NOT rewritten; it is described here only where these pieces depend on it.

## 1. Purpose
The regen window is the floating panel (global frame `TrollRegenCompanionHUD`, reachable as `TRM.hud`) that shows in-fight and resting regen, a health bar, the current fight, Spirit/today lines, buff icons and shortcuts. The pieces in this spec are: how the window frame is created, dragged and its position saved; how a buff icon shows on/off; the health bar text with "time to full"; which parts are shown (player choice, presets, fold-in-combat); and the eased height change when parts appear or disappear.

Context (not rewritten): the body is built by `TRM:BuildRegenBody` (shared with the Companion's Home page, which uses it non-foldable), laid out top-down by `TRM:LayoutRegenBody`, refreshed by `TRM:RefreshHUD` (every 0.25 s; every 1 s in light mode when no pull is running).

## 2. Behaviour

### 2.1 Window frame (459-470)
1. Created once by `TRM:InitHUD()` (called from Core at login through the `Safe` wrapper, label "window setup"; only for Warriors). Built through the add-on skin panel, global name `TrollRegenCompanionHUD`, parent `UIParent`, width 300, initial height 300 (the layout sets the real height right after).
2. Stored as the public field `TRM.hud` immediately after creation.
3. Frame strata `MEDIUM`; clamped to the screen; movable; mouse enabled.
4. Dragging: left mouse button. A drag starts moving the window only when the account setting `locked` is not true. When the drag stops: stop moving, then save the position.
5. Position save rule: the window is saved by its TOP-LEFT corner so folding (height change) keeps the top edge fixed. Save `point = "TOPLEFT"`, `relativePoint = "BOTTOMLEFT"`, `x = window left edge`, `y = window top edge` (both in the window's own coordinate space, as reported by the frame), anchored to `UIParent`. If either edge is unknown (frame not laid out yet), save nothing.
6. Applying the layout (`TRM:ApplyLayout`, Azr's code, context): scale = `scale` (default 1); background alpha = the larger of 0.6 and `alpha` (fallback 0.94 if unset); position from the saved point if any, else centred on `UIParent` 180 px above the centre; the lock icon state follows `locked`.
7. Migration (context, keep): at window creation, if a saved `point` exists and is not `"TOPLEFT"` (saved by an older version with another anchor), on the next frame re-save the position by the top-left rule and re-apply the layout.
8. Right mouse button released anywhere on the window opens the "what shows" menu (Azr's code).
9. Visibility at creation follows `hudShown` (default true). `TRM:ToggleHUD()` sets `hudShown` to "not currently shown" and shows/hides the window accordingly.

### 2.2 Buff icon on/off (574-579)
Context: the "Buffs" row holds one 20 px icon per visible buff category (`TRM:VisibleCategories()`, guide order), 5 px apart, starting 16 px from the left; only as many as fit in the body width (floor((width - 16) / 25)); extra categories are dropped from the END (optional ones are last). Hover = `TRM:BuffTooltip(category, icon)`; click = open the Companion on the Buffs tab.

On every icon refresh (`TRM:RefreshStrip`, after each buff scan via `OnBuffsChanged`):
1. Look up the category in `TRM.buffState`. "On" = the entry exists and its `have` is true.
2. Texture: the icon of the first matched aura of that category if there is one, else the category's own icon.
3. Off: desaturated (grey) and alpha 0.45. On: full colour, alpha 1.
4. Border: on = soft green (0.45, 0.92, 0.56) at alpha 0.9; off = dark grey (0.25, 0.25, 0.26) at alpha 1.
5. Counting (Azr's, context): categories that are neither optional nor passive count toward the total; those that are on count as "have". Stored on the body as `buffHave`/`buffTotal`; for the floating window also on `TRM.hud` as `buffHave`, `buffTotal` and `stripCount` (text `have/total`). The Buffs row header shows "have of total on" with `have` coloured green when have >= total, light red when have = 0, amber otherwise.

### 2.3 Health bar text and time to full (686-691)
1. "In a fight" for this line means a pull is being recorded (`TRM.pull` is set), not the game's combat flag. The rate used is the model's in-fight rate (`combatHPS`) during a pull, else the resting rate (`oocHPS`), both health per second from `TRM:Current()`.
2. The bar's range and value are set from the raw `UnitHealth`/`UnitHealthMax` values inside protected calls (the bar accepts secret values).
3. If `TRM.Health()` returns usable numbers (not secret): missing = max - current. If missing > 0 and rate > 0, a suffix is added: separator `"  -  "` then the "full in" text with the time `missing / rate` in the add-on time format (`m:ss`, `h:mm:ss` from an hour). Text = `current / max` + suffix (integers).
4. If the numbers are not usable: try to show `current / max` by passing the raw values to the font string's formatted-text setter in a protected call (the client may accept secret values there); if that fails, show an empty text. No time to full in that case.

### 2.4 Which parts show

Parts (public list `TRM.HUD_SECTIONS`, in this order; key -> label):
| key | label (EN, current) | folds (has a header row) |
|---|---|---|
| `regen` | Regen (in / out of combat) | no (inside the parchment card) |
| `health` | Health bar | no (inside the card) |
| `pull` | This fight | yes |
| `stats` | Spirit & today | yes |
| `buffs` | Buffs | yes |
| `footer` | Shortcuts | yes |
There is also a pseudo-part `solo` (the ready-to-solo line in the card), used only by the fold-in-combat setting.

Three independent controls decide what shows:

**A. Player choice per part (870-881)** — `TRM:SetSection(key, on)`
1. Stores `on` coerced to a strict boolean in the per-character table `sections[key]` (table created if missing).
2. Re-lays out the window WITHOUT animation.
3. `TRM:ApplyPreset(map)`: replaces `sections` with a new table holding, for each of the six keys, `true` if `map[key]` is truthy, else `false`; re-lays out without animation.
4. Presets offered in the menu (Azr's list): Everything (all six), Regen only (`regen`), Regen + health (`regen`, `health`), Regen + fight (`regen`, `health`, `pull`).
5. Reading (`TRM:SectionShown(key, ignoreCombat)`): if `ignoreCombat` is not set AND the window is folded for combat (2.4.C) AND the part is marked to fold in combat -> hidden. Otherwise the stored `sections[key]`; a missing entry means shown (true). The menu's check boxes read it with `ignoreCombat` set (they show the player's own choice).

**B. Open/closed rows** (Azr's, context): clicking a part's header row toggles `folded[key]` (true = closed, removed when open) and re-lays out WITH animation; `TRM:SectionOpen(key)` is true unless `folded[key]` is set.

**C. Fold in combat (839-855, 884-896)**
1. `TRM:CombatCollapse(key)` returns true if part `key` folds away while fighting.
   - First call ever for the character (no saved table): create the default `{ buffs, footer, pull, stats, solo }` all true (so in combat only regen + health show), save it, and set the one-time marker `combatCollapse195 = true`.
   - If a table exists but the marker is not set (saved by an older version): set the marker; if the saved table holds exactly two entries, `buffs` and `footer`, both true (the old default, never changed by the player), also turn on `pull`, `stats` and `solo`. Any other content is left as the player chose it.
   - Returns a strict boolean.
2. `TRM:SetCombatCollapse(key, on)`: ensure the table exists (call the getter first, so defaults/migration apply), then store `true` for on or REMOVE the key for off (never store `false`), then re-lay out WITH animation.
3. `TRM:SetHUDFolded(on)`: coerce to boolean; if it equals the current runtime flag `TRM.hudCollapsed`, do nothing; else set the flag and re-lay out WITH animation. The flag is NOT saved (always starts unset/false after a reload).
4. Automatic driver: a dedicated event listener for `PLAYER_REGEN_DISABLED` (fold = true) and `PLAYER_REGEN_ENABLED` (fold = false), registered at file load; ignored until the window exists; each call wrapped in the add-on's `Safe` error reporter with label "fold in combat". It follows the game's combat flag directly, so it works even when no pull is recorded.
5. Manual: `/trm fold` (Core) toggles the flag and prints a chat line (see section 4).
6. While folded, the `solo` line inside the card is hidden (the card shrinks 3 px instead of 25) if `solo` is marked to fold; the other parts follow `SectionShown`.

### 2.5 Height animation (968-978)
1. After a layout pass the window's target height = (distance from the window top to the bottom of the last placed part) + 8 px; the body starts 40 px below the window top.
2. `TRM:LayoutHUD(animate)`: without `animate`, cancel any running animation and set the height at once. With `animate`, ease to the target:
   - If the window is hidden, or the current height is within 1 px of the target: cancel any running animation and set the target at once.
   - Otherwise animate from the CURRENT height to the target over 0.18 s with a cubic ease-out: progress p = min(1, elapsed / 0.18); eased = 1 - (1 - p)^3; height = from + (target - from) * eased. Stop at p = 1 (height exactly the target).
   - Starting a new animation replaces any running one (it restarts from wherever the height is).
3. Because the position is saved by the top-left corner, the top edge stays put and the bottom edge moves.

## 3. Inputs (WoW API and events)
| Input | Use |
|---|---|
| `UIParent`, frame drag API (`StartMoving`, `StopMovingOrSizing`, `GetLeft`, `GetTop`) | window move and save |
| `UnitHealth("player")`, `UnitHealthMax("player")`; `TRM.Health()` (Core: plain numbers or nil when secret) | health bar |
| `TRM:Current()` (Core: `combatHPS`, `oocHPS`) | time to full |
| `TRM.pull` | in-a-fight flag for the rate |
| `TRM.buffState`, `TRM:VisibleCategories()`, `TRM:BuffTooltip()` | buff icons |
| `PLAYER_REGEN_DISABLED`, `PLAYER_REGEN_ENABLED` | fold in combat |
| per-frame update callback | height animation |
| `TRM.FormatTime`, `TRM:Safe`, `TRM.Translate` | helpers |

## 4. Outputs (frames, texts; EN / PT table)
Frames: `TrollRegenCompanionHUD` (window), its menu `TrollRegenCompanionSectionMenu` (Azr's, context).

Strings in or next to these pieces:
| Where | Current EN | Current PT | Rewrite EN | Rewrite PT |
|---|---|---|---|---|
| health bar, time to full (text key `fullIn`, `%s` = time) | full in %s | cheio em %s | %s to full | %s para encher | 
| health bar main text | `%d / %d` | same | keep (numbers only) | keep |
| part label `regen` (menu, Options) | Regen (in / out of combat) | Regeneração (em combate / fora de combate) | Regen numbers (fight / rest) | Números de regen (luta / descanso) |
| part label `health` | Health bar | Barra de vida | Health and time to full | Vida e tempo até encher |
| preset | Regen only | Só a regen | Just the regen | Só a regen |
| chat, `TRM:SetLocked(true)` | window locked. | janela travada. | Window pinned in place. | Janela fixada no lugar. |
| chat, `TRM:SetLocked(false)` | window unlocked. | janela destravada. | Window can be dragged again. | A janela pode ser arrastada de novo. |
| chat, `/trm fold` on (Core.lua) | window folded (as in combat). /trm fold again to unfold. | janela recolhida (como em combate). /trm fold de novo para abrir. | Window folded the way it is in a fight. Type /trm fold to open it again. | Janela recolhida como fica na luta. Digite /trm fold para abrir de novo. |
| chat, `/trm fold` off (Core.lua) | window unfolded. | janela aberta. | Window open again. | Janela aberta de novo. |

All rewrite rows except the "keep" one are **(new wording; replaces inherited text)** — they appear verbatim (or nearly: "full in") in the old add-ons. The PT side of the part labels and presets comes from `Data/Locale.lua` EXACT (the menu and Options pass labels through the translator); update those dictionary entries with the new EN keys. The `/trm fold` lines live in Core.lua; coordinate with the Core spec. Other part labels (This fight, Spirit & today, Buffs, Shortcuts) and the presets Everything, Regen + health, Regen + fight are Azr's and stay.

Visible title of the window today: "Troll Regen" (Azr's shortened form, not in these ranges; see 8).

## 5. Public contract
| Name | Kind | Signature / effect | Used by |
|---|---|---|---|
| `TRM.hud` | field (frame) | the window; also carries `calcBtn` (calculator button), `body`, `buffHave`, `buffTotal`, `stripCount` | Options.lua (`TRM.hud:SetShown`, `TRM.hud.calcBtn`), UI/Tabs/Calculator.lua (`calcBtn`), UI/Tabs/Home.lua (`IsShown`, guard before toggle), Optimize.lua (memory report) |
| `TrollRegenCompanionHUD` | global frame name | same frame | no external reader found; keep the name (layout managers / other add-ons may anchor to it) |
| `TRM:ToggleHUD()` | method | flips `hudShown` and the window's visibility; assumes the window exists | Core.lua (`/trm`, `/trm toggle|hud|window`), Minimap.lua (left click), UI/Guide.lua, UI/Tabs/Home.lua |
| `TRM.HUD_SECTIONS` | field (array) | `{ key, label, fold? }` x 6, order in 2.4 | Options.lua (fold-in-combat grid, adds the `solo` pseudo-part itself) |
| `TRM:CombatCollapse(key)` | method | -> boolean; creates defaults / runs the one-time migration | Options.lua |
| `TRM:SetCombatCollapse(key, on)` | method | saves, re-lays out animated | Options.lua |
| `TRM:SectionShown(key, ignoreCombat)` | method | -> boolean | HUD only (menu, layout) |
| `TRM:SetSection(key, on)` | method | saves, re-lays out | HUD only (menu check boxes) |
| `TRM:ApplyPreset(map)` | method | replaces the choice table | HUD only (menu buttons) |
| `TRM:SetHUDFolded(on)` | method | runtime fold, animated | Core.lua (`/trm fold`), HUD's own combat listener |
| `TRM.hudCollapsed` | field (boolean, runtime) | true while folded | Core.lua (`/trm fold` toggle and message) |
| `TRM:LayoutHUD(animate)` | method | re-lays out the window; height animated or not | HUD only |
| `TRM:SectionOpen(key)`, `TRM:ToggleSectionOpen(key)` | methods (context) | row open/closed | HUD only |
| `TRM:ApplyLayout()`, `TRM:SetLocked(on)` | methods (context) | scale/alpha/position; lock + chat line | Core.lua (`/trm lock|unlock|scale`), Options.lua |
| `TRM:RefreshStrip()`, `TRM:BuildStrip()`, `TRM:OnBuffsChanged()` | methods (context) | buff icon row | Buffs.lua (`OnBuffsChanged`), UI/Tabs/Buffs.lua |

SpiritWatch: uses none of these names (no **[SW]** entries).

## 6. Saved data
Account-wide (`TrollRegenCompanionDB`, runtime `TRM.db`):
| Key | Type | Default | Written by |
|---|---|---|---|
| `point` | string | unset (window centred, 180 px up) | drag stop, migration: always `"TOPLEFT"` |
| `relativePoint` | string | unset | always `"BOTTOMLEFT"` |
| `x`, `y` | number (window left and top edges, frame coordinates) | unset | drag stop |
| `locked` | boolean | false | `SetLocked`, Options |
| `hudShown` | boolean | true | `ToggleHUD`, Options |
| `scale` | number 0.5-2 | 1 | Options, `/trm scale` |
| `alpha` | number 0.2-1 | 0.85 | Options |

Per character (`TrollRegenCompanionCharDB`, runtime `TRM.char`):
| Key | Shape | Notes |
|---|---|---|
| `sections` | `{ [partKey] = boolean }` | missing key = shown; presets write all six keys |
| `folded` | `{ [partKey] = true }` | key removed when the row is open |
| `combatCollapse` | `{ [partKey or "solo"] = true }` | keys removed (never `false`) when off; default `{ buffs, footer, pull, stats, solo }` |
| `combatCollapse195` | boolean `true` | one-time migration marker (set with the default or after migrating) |

## 7. Edge cases and guards
1. `ToggleHUD` assumes the window exists; it is only built for Warriors (Core returns early for other classes, and the slash command refuses before `ready`). A rewrite should make it a no-op when the window is missing.
2. Position save skips when edges are unknown.
3. Health values may be secret: bar range/value in protected calls; no arithmetic unless `TRM.Health()` says the numbers are usable; formatted text tried in a protected call, else blank.
4. Rate 0 (e.g. non-Troll in a fight, Bloodrage with no HP5) -> no "full in" suffix (no division by zero).
5. The window frame is not protected: folding and layout are allowed in combat (no `InCombatLockdown` guard needed); keep it unprotected (no secure templates).
6. The combat fold listener ignores events until the window exists and isolates errors with `Safe`.
7. The animation never runs on a hidden window; repeated layout calls during an animation restart it smoothly from the current height.
8. Theme switch rebuilds the window (`TRM:RebuildHUD`, context): any running animation is cancelled first.

## 8. Notes for the rewrite
- MUST keep: global name `TrollRegenCompanionHUD` and field `TRM.hud` (+ `calcBtn`); the six part keys and their order; `solo` as the extra fold key; saved key names, types and the "missing = shown" / "remove instead of false" rules; the one-time `combatCollapse195` migration; top-left position saving and the non-TOPLEFT migration; the 0.18 s ease-out; folding driven by the game combat events, not by pull tracking; `hudCollapsed` runtime-only.
- SAFE to change: frame strata (MEDIUM is a reasonable default), exact border colours and the 0.45 alpha within the theme, how the height is computed internally, the easing curve shape (keep about 0.2 s), the visible strings (new wording above).
- Open questions / flags:
  1. Window title "Troll Regen" echoes the original add-on's name ("Troll Regen Meter"); consider "Troll Warrior Companion" or "Regen" to match `TRM.NAME`.
  2. The health line uses "a pull is being recorded" as "in a fight" while the fold uses the game's combat flag; they can disagree for a moment at the start and end of a fight. Keep unless the owner wants them unified.
  3. The Options checkbox "Show the regen window" sets `hudShown` and calls `TRM.hud:SetShown` directly instead of `ToggleHUD`; keep both paths working.
