# Rounded box dressing (Skin.Nine, Skin.Hand, Skin.Rounded, Skin.SP) — behaviour spec
Replaces: `UI/Skin.lua` lines 386-496 (spacing scale, rounded art table, nine-piece box, backdrop hand-over, rounded box helper). Status: Skin.Nine and Skin.Hand adapted from GuildOS (MIT licence, `Core/Style.lua`, Style:Nine / Style:Hand); Skin.SP reuses GuildOS key names with TRC's own values; Skin.Rounded is Azr's.

The rewrite must use a different internal structure from GuildOS. Only the visual result and the call contract below are binding.

## 1. Purpose
1. Draw a box with soft round corners on any frame, at any size, from small white art files tinted in game (no masks, no backdrop borders).
2. Let every screen keep colouring such a box with the game's familiar backdrop calls (set body colour, set border colour), so the many callers never need to know how the box is drawn.
3. Hold one spacing scale (Skin.SP) that the rounded helper reads for its default corner radius.

## 2. Behaviour

### 2.1 Art files (facts)
All files are white shapes on transparent ground (32-bit TGA, power-of-two sides), drawn by `tools/make_art.py`, tinted in game by vertex colour. Folder: `Interface\AddOns\TrollRegenCompanion\Art\`.

| Kind (name argument) | File | File size | Shape | Corner region (share of the file's side) |
|---|---|---|---|---|
| `card` | `Art\card.tga` | 32 x 32 | filled rounded rectangle, 8 px corner radius | 0.25 (8 of 32 px) |
| `line` | `Art\line.tga` | 32 x 32 | the same rectangle's 1 px outline only | 0.25 (8 of 32 px) |
| `shadow` | `Art\shadow.tga` | 64 x 64 | rounded box (radius 10) inset 12 px in the file, Gaussian blur radius 7 out to the edges | 0.375 (24 of 64 px) |
| any other name | (texture path resolves to nothing or to the art table entry) | — | — | 0.25 default |

The add-on's art table (published as `Skin.ART`) also lists `grain`, `orn_corner`, `orn_flourish`, `orn_ring`, `tex_wood`, `tex_leather`, `tex_iron`, `tex_marble`, `tex_planks` (keys `grain`, `corner`, `flourish`, `ring`, `wood`, `leather`, `iron`, `marble`, `planks`). No caller passes these to the nine-piece box; only `card`, `line`, `shadow` are used with it. `Skin.ART.grain` is read by the parchment card (Skin.Card) as a tiled texture, and the theme frame / body textures are looked up by key from the same table.

### 2.2 Nine-piece box: what it draws
`Skin.Nine(frame, name, size, layer, sub, inset)` draws one box made of nine textures, all created on `frame` itself (so they show and hide with it):

1. Every piece uses the art file of kind `name`.
2. Draw layer: `layer` (default `"BACKGROUND"`), texture sublevel `sub` (integer, may be negative; nil = 0). Callers use sublevels -8 .. -4 to stack several boxes on one frame (lower number = further back).
3. Four corner pieces, each exactly `size` x `size` screen units, pinned to the four corners of the frame, each showing the matching corner region of the file (the corner share from the table above, e.g. the top-left 8 x 8 px of `card.tga`).
4. Four edge pieces fill the space between neighbouring corners: top and bottom stretch horizontally, left and right stretch vertically; each shows the file's middle strip along that edge (between the two corner regions).
5. One centre piece fills the rectangle between the four corners, showing the file's middle region.
6. Result: corners keep their round shape at any frame size. For card / line the file's corner region is exactly the 8 px rounded corner, so the corner radius on screen equals `size` (a `size` of 6 gives a 6-unit round corner). For shadow the corner region holds the blurred corner, spread over `size` units.
7. `inset` is an optional list of four numbers {left, top, right, bottom} (missing entries = 0). Positive values pull the box inward from that frame edge by that many units; negative values make the box hang outside the frame by that many units (used for shadows that spill out, and for a card edge that shows under the bottom).
8. New pieces have no tint: until the box is coloured it shows as opaque white. Every caller colours its boxes right after creating them (directly or through the backdrop hand-over).

Returned object (a "box"), methods callers use:

| Method | Effect |
|---|---|
| `box:SetRGBA(r, g, b, a)` | Tints all nine pieces with that colour; `a` defaults to 1. |
| `box:SetShown(v)` | Shows (truthy) or hides (falsy) all nine pieces. No current caller uses it; keep it for completeness (cheap). |

Memory rule (2.5.7, keep): thousands of boxes exist (every list row has two). A box must not carry per-instance closures or a keyed table of nine fields; methods are shared. Any light representation is fine.

### 2.3 Backdrop hand-over
`Skin.Hand(f, fill, line)` makes frame `f` route the game's backdrop colour calls to two boxes. `fill` and `line` are boxes from Skin.Nine (either may be nil). Returns `f`.

After the call:

| Call on `f` | Behaviour |
|---|---|
| `f:SetBackdrop(anything)` | Does nothing (ignored, so old code that sets a backdrop cannot bring back a square border). |
| `f:SetBackdropColor(r, g, b, a)` | Remembers (r, g, b, a or 1) as the body colour and tints the `fill` box with it (if present). |
| `f:SetBackdropBorderColor(r, g, b, a)` | Remembers (r, g, b, a or 1) as the border colour and tints the `line` box with it (if present). |
| `f:GetBackdropColor()` | Returns the four remembered body values, or nothing if never set. |
| `f:GetBackdropBorderColor()` | Returns the four remembered border values, or nothing if never set. |

Rules:
1. Rows repaint often (hover, selection; refreshes up to 4 times a second): remembering a colour must not allocate a new table on every call; reuse the frame's stored colour.
2. The frame is marked as "dressed" so the rounded helper can tell it was already done. No other file reads that mark or the stored colours; how they are stored is free.
3. The getters have no caller today in TRC or SpiritWatch; keep them (cheap, and they mirror the game API).

### 2.4 Rounded box helper
`Skin.Rounded(f, radius)` gives any frame a rounded body with a 1 px rounded outline. Returns `f`.

1. If the frame is already dressed (2.3 rule 2), return it unchanged (safe to call twice).
2. If the frame has the game's backdrop API, clear any backdrop it had.
3. `radius` defaults to `Skin.SP.RADIUS` (6).
4. Draw a `card` box of corner size `radius` on BACKGROUND sublevel -6 (the body), then a `line` box of the same size on BACKGROUND sublevel -5 (the outline, over the body), no inset.
5. Hand the frame's backdrop calls to them (body = card box, border = line box).
6. The caller then sets colours with SetBackdropColor / SetBackdropBorderColor. Frames created without the backdrop template still get the colour methods from step 5.

### 2.5 Spacing scale
`Skin.SP` is a table of spacing numbers on a 4-unit grid. Keys reuse GuildOS's names; values are TRC's own:

| Key | Value | Meaning |
|---|---|---|
| UNIT | 4 | base unit |
| PAD | 12 | padding inside a card |
| GAP | 10 | gap between two cards |
| SECTION | 16 | gap between sections |
| TITLE_GAP | 6 | section title to its content |
| ROW | 28 | list row height |
| FIELD | 22 | input / form button height |
| HIT | 20 | smallest click target |
| RADIUS | 6 | default corner radius |

Only `Skin.SP.RADIUS` is read anywhere (by Skin.Rounded, as its default). The page layout system uses separate flat constants (`Skin.PAD`, `Skin.GAP`, `Skin.ROW`, ...; defined later in Skin.lua, Azr's) — not this table. Renaming the table or its keys is optional; if renamed, keep the default radius 6.

## 3. Inputs (WoW API and events)
1. Frame:CreateTexture(name, layer, template, sublevel), Texture:SetTexture, SetSize, SetPoint, SetTexCoord, SetVertexColor, SetShown.
2. Frame:SetBackdrop (only to clear it, when present: BackdropTemplate frames).
3. No events. No saved data.

## 4. Outputs (frames, texts; EN / PT table)
No visible text. Visual output only (rounded boxes). Exact looks the callers must keep — every Skin.Nine call in the add-on today:

| Caller (all in `UI/Skin.lua`) | Kind | Corner size | Layer / sublevel | Inset {l, t, r, b} | Colour set right after |
|---|---|---|---|---|---|
| Skin.Rounded (body) | card | radius (default 6) | BACKGROUND -6 | none | caller's SetBackdropColor |
| Skin.Rounded (outline) | line | radius | BACKGROUND -5 | none | caller's SetBackdropBorderColor |
| Skin.Panel (window): soft shadow | shadow | 24 | BACKGROUND -8 | {-14, -10, -14, -18} | black, alpha 0.6 |
| Skin.Panel: outer frame | card | 8 | BACKGROUND -7 | none | border colour (theme EDGE, alpha 1) via SetBackdropBorderColor |
| Skin.Panel: body | card | 7 | BACKGROUND -6 | {fw, fw, fw, fw} | body colour (theme IRON, alpha given, default 0.97) via SetBackdropColor |
| Skin.Panel: dark inner line | line | 7 | BACKGROUND -5 | {fw, fw, fw, fw} | black, alpha 0.7 |
| Skin.Panel, bevel themes only: gold line inside the wood | line | 6 | BACKGROUND -4 | {fw+1, fw+1, fw+1, fw+1} | theme ORN colour, alpha 0.45 |
| Skin.Card: soft shadow | shadow | 16 | BACKGROUND -8 | {-8, -4, -8, -12} | black, alpha 0.45 |
| Skin.Card: edge (sheet thickness) | card | 6 | BACKGROUND -7 | {0, 2, 0, -2} | theme CARD_EDGE via SetBackdropBorderColor |
| Skin.Card: paper | card | 6 | BACKGROUND -6 | none | theme BEIGE_DEEP via SetBackdropColor |

`fw` = frame width: 7 in bevel themes (wood frame), else 2. In Skin.Panel the hand-over is body = the inset card box, border = the outer card box (so "border colour" paints the whole outer plate, which shows as a `fw`-wide frame around the body). In Skin.Card body = paper, border = edge box.

Every Skin.Rounded call and its radius (the look to keep):

| File | What | Radius |
|---|---|---|
| UI/Skin.lua | Skin.Backdrop helper (any frame given a body + edge colour) | 5 |
| UI/Skin.lua | Skin.CloseButton, bevel themes | 3 |
| UI/Skin.lua | Skin.Button: bevel themes / other themes | 3 / half the button height (pill) |
| UI/Skin.lua | Skin.Tab (sidebar entry) | 7 |
| UI/Skin.lua | Skin.SearchBox | 6 |
| UI/Skin.lua | Skin.Inset | 6 |
| UI/Book.lua | search result row | 4 |
| UI/Book.lua | header A+ / A- / ? buttons | 6 |
| UI/CalcWindow.lua | number boxes | 6 |
| UI/Tabs/Buffs.lua | note band | 6 |
| UI/Tabs/Calculator.lua | log rows | 6 |
| UI/Tabs/Dungeons.lua | grade badge (pill) | 10 |
| UI/Tabs/Gear.lua | pre-BiS boxes | 6 |
| UI/Tabs/Home.lua | insight rows | 6 |
| UI/Tabs/Talents.lua | tree panels; next-point card | 6; 6 |
| Options.lua | theme cards | 8 |
| QoL2.lua | movable box; small strip | 6; 4 |

## 5. Public contract
| Name | Args | Returns | Side effects | Used by |
|---|---|---|---|---|
| `Skin.Nine(frame, name, size, layer, sub, inset)` | frame; kind string; number; draw layer string or nil; integer or nil; {l,t,r,b} or nil | box object with `SetRGBA(r,g,b,a)`, `SetShown(v)` | creates 9 textures on frame | UI/Skin.lua only (Rounded, Panel, Card) |
| `Skin.Hand(f, fill, line)` | frame; box or nil; box or nil | `f` | replaces f's SetBackdrop / SetBackdropColor / SetBackdropBorderColor / GetBackdropColor / GetBackdropBorderColor | UI/Skin.lua only (Rounded, Panel, Card) |
| `Skin.Rounded(f, radius)` | frame; number or nil (6) | `f` | as 2.4 | UI/Skin.lua, UI/Book.lua, UI/CalcWindow.lua, UI/Tabs/{Buffs,Calculator,Dungeons,Gear,Home,Talents}.lua, Options.lua, QoL2.lua |
| `f:SetBackdropColor / f:SetBackdropBorderColor` on dressed frames | r, g, b, a | — | tint | nearly every UI file (rows, buttons, fields, cards) |
| `Skin.SP` | — | table (2.5) | — | UI/Skin.lua (RADIUS only) |
| `Skin.ART` | — | table kind -> texture path | — | UI/Skin.lua (grain, frame/body textures) |

Indirect contract: many callers test `if frame.SetBackdrop then ... Skin.Rounded(frame, r) ...` or `if r.SetBackdropColor then` before painting. After Skin.Rounded the frame must answer to SetBackdropColor and SetBackdropBorderColor.

SpiritWatch uses none of these names (it has its own skin).

## 6. Saved data
None.

## 7. Edge cases and guards
1. Calling Skin.Rounded twice on one frame must not stack a second pair of boxes.
2. A frame without the backdrop template (client without BackdropTemplateMixin) still gets rounded and colourable.
3. SetBackdrop calls after dressing are ignored silently.
4. Alpha omitted in a colour call means 1.
5. Very small frames (smaller than two corner sizes) may show overlapping corners; current callers never do this (smallest: 3-radius close button 20 x 20). No guard needed.
6. Not combat-sensitive: these are plain textures on non-secure frames.

## 8. Notes for the rewrite
1. Must not change: the art files and their corner shares (0.25 / 0.25 / 0.375), the per-caller sizes, sublevels, insets and colours in section 4, the white-until-tinted behaviour being covered by callers, the backdrop colour routing (body -> fill, border -> line), alpha default 1, idempotent Skin.Rounded, default radius 6.
2. Safe to change: internal representation of the box, how pieces are stored, field names on dressed frames, the Skin.SP table name and its unused keys, whether the box offers SetShown.
3. Must differ from GuildOS: do not reproduce GuildOS's piece-construction code or its way of storing and dispatching the pieces; any approach that produces the same nine-slice picture (for example a corner-and-strip builder written from scratch, or the client's own nine-slice utility if present) is fine, as long as the public calls above keep working.
4. Open question: none.
