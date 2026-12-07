# Skin basics: texture constants, icon button, scrolling list — behaviour spec
Replaces: `UI/Skin.lua` lines 1-15 (file header, `Skin` table, `Skin.FLAT`, `Skin.BAR`) and 1479-1567 (`Skin.Icon`, `Skin.List`). Status: inherited from Troll Regen Meter (original and TRM-old both have Skin.Icon and Skin.List with the same shape; TRC added the height-driven row count, the scroll thumb, Portuguese footer and the empty-footer rule).

## 1. Purpose
1. Publish the add-on's skin namespace (`TRM.Skin`) and two game texture paths every UI file uses.
2. A square icon button with a thin dark frame (buff strip, paper doll, list rows).
3. A light virtual list: a fixed pool of row frames that shows a window of a long item array, scrolled with the mouse wheel, with a thin scroll indicator and an "x-y of n" count.

## 2. Behaviour

### 2.1 Namespace and texture constants
1. The skin namespace is a plain table published as `TRM.Skin` (TRM = the add-on's private table, which is also `_G.TrollRegenCompanion`). Every UI file reads it at load time, so it must exist before any of them loads (Skin.lua loads first among UI files; keep the .toc order).
2. `Skin.FLAT` = `Interface\Buttons\WHITE8X8` — the game's solid white 8 x 8 texture, tinted for solid fills, hairlines, highlights and flat status bars.
3. `Skin.BAR` = `Interface\TargetingFrame\UI-StatusBar` — the game's standard status-bar texture. No file reads `Skin.BAR` today (QuestXP.lua keeps its own copy of the same path). Keep the name for compatibility or drop it; nothing breaks either way.
4. Both are game file paths (facts); there is only one way to write them.

### 2.2 Icon button
`Skin.Icon(parent, size)` returns a Button:
1. Size `size` x `size`.
2. Field `.tex`: an ARTWORK texture filling the button, cropped to texture coordinates 0.08 .. 0.92 on both axes (hides the game icons' built-in border).
3. Field `.border`: a solid black (alpha 1) BACKGROUND texture 1 unit larger than the button on every side, so a 1-unit black frame shows around the icon. Callers recolour it (quality colour, "buff on" green) with SetVertexColor or SetColorTexture.
4. No scripts, no texture set: the caller sets `.tex`'s texture and the scripts (OnEnter / OnLeave / OnClick, RegisterForClicks).

### 2.3 Scrolling list
`Skin.List(parent, rowH, numRows, makeRow, fill)` returns a plain Frame (the list) child of `parent`, not yet anchored or sized (the caller anchors it).

Arguments:
| Arg | Meaning |
|---|---|
| rowH | height of one row in units |
| numRows | how many rows to show before the list has a height (rows created at once) |
| makeRow(list) | creates and returns one row frame, parented to the list |
| fill(row, item, index) | paints `row` for `item`, which is entry `index` of the item array |

Layout:
1. Rows sit 4 units apart: row i (from 1) has its top-left at (0, -(i-1) x (rowH + 4)) of the list and its right edge 5 units inside the list's right edge. Rows are created hidden.
2. Scroll indicator on the right edge, 2 units wide, full height: a track (white, alpha 0.05) and a thumb (theme BEIGE colour, alpha 0.55, drawn over the track).
3. Footer: a small right-aligned text (game font "GameFontDisableSmall", shown in the theme's dim beige BEIGE_DIM like every Skin text in a "disabled" font) anchored with its bottom-right 14 units below the list's bottom-right. Callers often move it (see 5).

Visible row count follows the height:
4. Whenever the list's size changes, the shown row count becomes max(1, floor((height + 4) / (rowH + 4))). If that differs from the current count, the count is updated and any missing row frames are created (rows are never destroyed: a shrink only hides extras). Then the list refreshes.
5. Before the first size change the count is `numRows`.

Refresh (`list:Refresh()`), using fields the caller sets:
6. n = number of entries in the item array; maxOffset = max(0, n - count). The offset is clamped into 0 .. maxOffset.
7. Row i (1 .. count) shows entry offset + i: `fill(row, entry, offset + i)` then the row is shown. Rows past the last entry, and rows beyond the current count, are hidden.
8. If n > count and the list has a positive height h: thumb height = max(12, h x count / n); thumb top sits (h - thumbHeight) x (offset / maxOffset) below the list's top; track and thumb shown; footer text = first shown index, last shown index, total, in the form below (section 4).
9. Otherwise (nothing to scroll, or no height yet): track and thumb hidden and the footer text is empty (no count line when everything fits).

Mouse wheel:
10. Wheel enabled on the list. One notch moves the offset by 3 rows (wheel up = towards the top); with Shift held, by one full page (the current row count). Then refresh (which clamps).

## 3. Inputs (WoW API and events)
1. CreateFrame, CreateTexture, font strings via the skin's text helper (it translates text to Portuguese and keeps the font choice).
2. Frame scripts: OnSizeChanged (row count), OnMouseWheel (scroll).
3. IsShiftKeyDown for page scrolling.
4. Language: `TrollRegenCompanionDB.lang` ("pt" = Portuguese) read at each refresh for the footer.

## 4. Outputs (frames, texts; EN / PT table)
| Where | EN | PT | Note |
|---|---|---|---|
| list footer | `rows %d-%d / %d` | `linhas %d-%d / %d` | (new wording; replaces inherited text). Current text is "%d-%d of %d" / "%d-%d de %d", nearly verbatim from Troll Regen Meter ("%d-%d of %d  (scroll)"). Arguments: first shown, last shown, total. Keep it short: several pages place it inside a header band. |

No other visible text. Visual: icon frame (2.2), rows, 2-unit thumb (2.3).

## 5. Public contract
| Name | Args / type | Returns | Used by |
|---|---|---|---|
| `TRM.Skin` (namespace) | table | — | every UI file, Markers.lua, MinimapButtons.lua, Options.lua, QoL2.lua, TrinketMenu.lua, Core.lua (theme apply), Wishlist.lua |
| `Skin.FLAT` | string path | — | Options.lua, Wishlist.lua, UI/Book.lua, UI/CalcWindow.lua, UI/HUD.lua, UI/QoL2Panel.lua, UI/Skin.lua, UI/Tabs/{Bis,Buffs,Calculator,Dungeons,Gear,Help,Talents,Wishlist}.lua |
| `Skin.BAR` | string path | — | nobody |
| `Skin.Icon(parent, size)` | frame, number | Button with `.tex` (Texture), `.border` (Texture) | UI/HUD.lua (buff strip, size 20), UI/Tabs/Buffs.lua (row icon, 22), UI/Tabs/Bis.lua (paper doll slots, 34) |
| `Skin.List(parent, rowH, numRows, makeRow, fill)` | see 2.3 | list Frame | see table below |
| `list.items` | array, written by caller before Refresh | — | all list callers |
| `list.offset` | number, first shown index minus 1; callers set 0 to jump to the top, or a value to jump to an entry (Dungeons, Talents) | — | Bis, Dungeons, Farm, Gear, Talents, Upgrades, Wishlist, QoL2Panel, Home |
| `list.numRows` | current visible row count (read) | — | UI/Tabs/Home.lua (own wheel handler) |
| `list.footer` | FontString; callers re-anchor it, hide it, or read its text | — | Dungeons, Gear, Home (hides it and copies its text into a band note), Upgrades, Wishlist, UI/Skin.lua (Section:TakeFooter re-parents it) |
| `list:Refresh()` | — | — | all list callers |
| list OnMouseWheel script | replaceable | — | UI/Tabs/Home.lua replaces it (scrolls the list only when it overflows, else scrolls the page) using `items`, `numRows`, `offset`, `Refresh` |

Every Skin.List caller (row height, initial rows):
| File | Row height | Initial rows |
|---|---|---|
| UI/QoL2Panel.lua | 40 | 9 |
| UI/Tabs/Bis.lua (slot picker) | 18 | 12 |
| UI/Tabs/Bis.lua (set list) | 36 | 7 |
| UI/Tabs/Buffs.lua | 26 | 12 |
| UI/Tabs/Calculator.lua | 30 | 12 |
| UI/Tabs/Dungeons.lua (link list window) | 36 | 10 |
| UI/Tabs/Dungeons.lua (dungeon list) | 36 | 13 |
| UI/Tabs/Dungeons.lua (boss loot) | 34 | 9 |
| UI/Tabs/Farm.lua (loot / queue) | 36 | 7 / 4 |
| UI/Tabs/Gear.lua (item list) | 36 | 8 |
| UI/Tabs/Help.lua | 26 | 17 |
| UI/Tabs/Home.lua (insights / steps) | 52 / 40 | 4 / 5 |
| UI/Tabs/Pulls.lua | 22 | 17 |
| UI/Tabs/Talents.lua | 20 | 15 |
| UI/Tabs/Upgrades.lua | 40 | 11 |
| UI/Tabs/Wishlist.lua | 44 | 10 |

Callers depend on the 4-unit row gap and the 5-unit right margin in their own arithmetic (e.g. the BiS picker sets its list height to 12 x 22 - 4; Gear's column offsets subtract 5). Keep both numbers.

SpiritWatch uses none of these.

## 6. Saved data
None written. Reads `TrollRegenCompanionDB.lang`.

## 7. Edge cases and guards
1. Empty item array: all rows hidden, no thumb, empty footer.
2. Offset out of range after the array shrank: clamped on refresh.
3. Height 0 (not laid out yet): rows still fill by `numRows`; no thumb, no footer.
4. A caller that sets `offset` beyond the end (Dungeons jumps by setting it to the entry count) relies on the clamp.
5. Language switch: the footer follows on the next refresh.
6. No combat restrictions (plain frames).

## 8. Notes for the rewrite
1. Must not change: field names `items`, `offset`, `numRows`, `footer`, method `Refresh`, the replaceable wheel script, `makeRow(list)` / `fill(row, item, index)` call shapes, row gap 4, right margin 5, thumb minimum 12, 3 rows per notch / page with Shift, the empty-footer rule, `.tex` / `.border` on icons, the 0.08-0.92 crop, the 1-unit black frame.
2. Safe to change: internal storage of rows, how rows are created on growth, the track/thumb names, `Skin.BAR` (unused), the footer wording (use the new wording above).
3. Open question: none.
