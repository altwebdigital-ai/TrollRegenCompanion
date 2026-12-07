# Minimap button — behaviour spec
Replaces: `Minimap.lua` lines 1-112 (whole file). Status: inherited from Troll Regen Meter (11-36, 55-66, 69-79, 82-95 match the original; 82-108 match the TRM-old variant). Azr's changes: the Companion right-click, EN/PT strings, the visible add-on name, the own icon art.

## 1. Purpose
A round button on the minimap edge for Troll Warrior Companion: left click shows/hides the regen window, right click opens/closes the Companion window, drag slides it around the minimap ring, hover shows the current regen. It can be hidden (Options, `/trm minimap`) and can be collected into the add-on's own minimap button bag (`MinimapButtons.lua`).

## 2. Behaviour

### 2.1 Creation (`TRM:InitMinimap()`)
1. Called once by Core at login, through the `Safe` wrapper (label "minimap button"), only on Warrior characters.
2. Does nothing if the button already exists or the game's `Minimap` frame is missing.
3. Creates a `Button` with the GLOBAL NAME `TrollRegenCompanionMinimapButton`, parent `Minimap`.
4. Size 31 x 31 px, strata `MEDIUM`, frame level 8.
5. Look (the game's standard minimap-button look, built from the client's own textures):
   - highlight: the game's minimap zoom-button highlight texture;
   - background layer: the game's round minimap background texture, 20 x 20, its top-left at (7, -5) from the button's top-left;
   - artwork: the add-on's icon `Interface\AddOns\TrollRegenCompanion\Art\MinimapIcon`, 22 x 22, top-left at (5, -4); exposed as the button's `icon` field;
   - overlay: the game's minimap tracking border ring, 53 x 53, anchored at the button's top-left.
6. Accepts left and right button releases as clicks; left button for drag.
7. Placed on the ring (2.2), then shown unless the account setting `minimapHidden` is true.

### 2.2 Ring placement
1. Ring radius = half the current minimap width + 10 px (minimap width treated as 140 if it cannot be read).
2. Angle = saved `minimapAngle` in degrees (default 200 when unset; 0 = right, counter-clockwise, as in standard trigonometry).
3. The button's centre is anchored to the minimap centre with offset (cos(angle) x radius, sin(angle) x radius). All previous anchors are cleared first.

### 2.3 Drag
1. On drag start (left button held and moved), the button follows the cursor every frame until the drag stops.
2. Each frame: take the cursor position, divide it by the minimap's effective scale, compute the angle from the minimap centre to that point (two-argument arctangent), convert to degrees, normalise to 0..360, SAVE it immediately as `minimapAngle`, and re-place the button (2.2). The button never leaves the ring.
3. On drag stop the per-frame follow ends. No other saving is needed (the angle is already saved).

### 2.4 Clicks
| Input | Action |
|---|---|
| Right click | `TRM:OpenBook()` with no tab: opens the Companion on the last tab used (Home when unset); if the Companion is already open, closes it |
| Left click (any other button release) | `TRM:ToggleHUD()`: show/hide the regen window and save that choice |
No modifier keys (Shift/Ctrl/Alt) change anything.

### 2.5 Tooltip (on hover; hidden on leave)
Shared game tooltip, anchored to the LEFT of the button. Lines in order:
1. Title: `Troll Warrior Companion` (default tooltip colour).
2. If the regen model can be read (`TRM:Current()` in a protected call succeeds), two two-column lines, value white:
   - in-fight label in soft red (1, 0.4, 0.35), value `x.x hp/s` (model `combatHPS`, one decimal);
   - resting label in green (0.25, 0.88, 0.54), value `x.x hp/s` (model `oocHPS`).
3. A blank line.
4. Three white lines, each starting with a gold (`ffd100`) action word: left click, right click, drag (texts in section 4).

### 2.6 Show/hide
1. `TRM:SetMinimapShown(on)`: save `minimapHidden = not on`; show/hide the button if it exists. No chat output. (Options checkbox "Minimap icon".)
2. `TRM:ToggleMinimapButton()`: flip `minimapHidden`; show/hide the button if it exists; print one chat line saying the new state (section 4). (`/trm minimap`.)

### 2.7 Interaction with the minimap button bag (`MinimapButtons.lua`, Azr's own module, not rewritten)
The bag ("master button") collects other add-ons' minimap buttons into a grid. It looks up this button BY ITS GLOBAL NAME `TrollRegenCompanionMinimapButton`:
1. This button is collected only while the bag setting `includeTWC` is on (default on) and the bag is enabled (default on); it skips the bag's "Blizzard/secure frame" filter but still must pass: not on the bag's blacklist, not protected, not forbidden, object type Button/Frame/CheckButton, width and height between 12 and 70 px.
2. It is collected at a rescan only if it is shown at that moment (or was already collected). Hidden buttons are not listed in the grid.
3. While collected, the bag re-parents it to the grid, sets strata `DIALOG`, its own scale, and REMOVES its drag-start script (no ring drag inside the grid); it re-applies its grid cell whenever anything calls the button's anchor or parent setters (so this module's own re-placing is harmless).
4. On release (bag off, `includeTWC` off, `/trc mmb release`), the bag restores the saved parent, anchors, scale, strata, level and the drag-start script.
Consequences for the rewrite: keep the global name; keep the button unprotected (no secure template); keep the size within 12-70 px; implement dragging through the standard drag-start / drag-stop scripts on the button itself (the bag saves and restores the drag-start script); position only through normal anchor calls.

## 3. Inputs (WoW API and events)
| Input | Use |
|---|---|
| `Minimap` (frame; width, centre, effective scale) | parent, radius, drag angle |
| `GetCursorPosition()` | drag |
| `TRM:Current()` (Core) | tooltip numbers |
| `TRM:ToggleHUD()` (UI/HUD.lua), `TRM:OpenBook()` (UI/Book.lua) | click actions |
| `TRM.db.minimapAngle`, `TRM.db.minimapHidden`, `TRM.db.lang` | saved state, language |
No game events: everything is driven by login init, mouse scripts and the per-frame drag update.

## 4. Outputs (frames, texts; EN / PT table)
Frame: `TrollRegenCompanionMinimapButton` (with field `icon`).

| Where | Current EN | Current PT | Rewrite EN | Rewrite PT |
|---|---|---|---|---|
| tooltip title | Troll Warrior Companion | same | keep | keep |
| tooltip, fight line label | In combat | Em combate | Fight regen | Regen em luta |
| tooltip, rest line label | Out of combat | Fora de combate | Rest regen | Regen em descanso |
| tooltip values | `%.1f hp/s` | same | keep (number + unit) | keep |
| tooltip, left click | `Left-click:` show or hide the regen window | `Clique esquerdo:` mostra ou esconde a janela de regeneração | `Click:` open or close the regen window | `Clique:` abre ou fecha a janela de regen |
| tooltip, right click | `Right-click:` open the Companion (/trc) | `Clique direito:` abre o Companion (/trc) | `Right-click:` the Companion window (/trc) | `Botão direito:` a janela do Companion (/trc) |
| tooltip, drag | `Drag:` move this button | `Arrastar:` move este botão | `Hold and drag:` slide it around the minimap | `Segure e arraste:` desliza em volta do minimapa |
| chat, now hidden | minimap button hidden (/trm minimap to show). | botão do minimapa escondido (/trm minimap para mostrar). | Minimap icon off. Type /trm minimap to bring it back. | Ícone do minimapa desligado. Digite /trm minimap para trazer de volta. |
| chat, now shown | minimap button shown. | botão do minimapa visível. | Minimap icon on. | Ícone do minimapa ligado. |

The action words before the colon are gold (`ffd100`), the rest white. Every rewrite row is **(new wording; replaces inherited text)**: the labels "In combat"/"Out of combat", the drag line and both chat lines are verbatim in the old add-ons, and the click lines follow the old "Left-click: show or hide the …" / "Right-click: open the …" sentences. Chat lines are printed through the add-on's prefix (`TRM:Print`, "Troll Warrior Companion:"). Also update the Options tooltip for the checkbox if wording should match (Options.lua, Azr's: "Left-click: regen window. Right-click: the Companion. Also: /trm minimap").

## 5. Public contract
| Name | Kind | Signature / effect | Used by |
|---|---|---|---|
| `TRM:InitMinimap()` | method | builds and places the button once; no return | Core.lua (login, `Safe`) |
| `TRM:SetMinimapShown(on)` | method | saves `minimapHidden = not on`, shows/hides; silent | Options.lua ("Minimap icon" checkbox) |
| `TRM:ToggleMinimapButton()` | method | flips, shows/hides, prints chat line | Core.lua (`/trm minimap`) |
| `TrollRegenCompanionMinimapButton` | global frame name | the button; field `icon` (texture) | MinimapButtons.lua (looks it up via `_G`, collects/releases it) |
SpiritWatch: uses none (no **[SW]** entries). No other add-on in the AddOns folder references the name, but generic minimap-bag add-ons find buttons by name patterns containing "minimap": keep "MinimapButton" in the name.

## 6. Saved data
Account-wide `TrollRegenCompanionDB` (`TRM.db`):
| Key | Type | Default | Notes |
|---|---|---|---|
| `minimapAngle` | number, degrees 0..360 (fractional allowed) | unset -> 200 | written continuously while dragging |
| `minimapHidden` | boolean | unset -> shown | written by `SetMinimapShown` and `ToggleMinimapButton` |
No per-character data. No migrations, no deleted keys.

## 7. Edge cases and guards
1. No `Minimap` frame (UI replaced by another add-on): nothing is built; `SetMinimapShown`/`ToggleMinimapButton` still save the setting.
2. Init is idempotent (second call does nothing).
3. Tooltip: the model call is protected; if it fails, the two regen lines are skipped and the rest still shows.
4. Not built on non-Warrior characters (Core stops before init); the toggles still only touch saved data.
5. In combat: the button is a plain unprotected frame, so moving/showing it is allowed; the bag defers its own re-parenting until combat ends.
6. `ToggleHUD` assumes the regen window exists; it does on Warriors after login (the button exists only then too).
7. Minimap shape is assumed round (radius rule); square minimaps put the button on a circle around them, which is acceptable.

## 8. Notes for the rewrite
- MUST keep: the global name; the saved keys and the 200 default; angle in degrees, 0 = right, counter-clockwise; left = regen window, right = Companion; drag via standard drag scripts on the button; unprotected button 12-70 px.
- SAFE to change: exact texture offsets/sizes (the 31/20/22/53 set is the game's conventional minimap-button geometry, practically the only natural way to build one with the client's textures), radius offset (keep the button just outside the minimap edge), tooltip wording (new wording above), tooltip anchor.
- Hard to make "different": the standard minimap-button construction (round background + icon + tracking border + zoom highlight, cos/sin placement around the minimap centre, atan2 of the cursor while dragging) is the common public pattern every minimap button uses; there is no other natural expression. Write it fresh from this description.
- Open question: the bag's master button uses the same icon texture as this button; when both are visible the player sees two identical icons. Owner may want a distinct art for one of them.
