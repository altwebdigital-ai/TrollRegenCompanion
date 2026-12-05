# TRC layout spec (phase 2)

Why: every tab invented its own margins, header, toolbar, font sizes and spacing
(title at y -4, -6 or none; section titles in TitleFont 17 on Home and Farm, the
same size as a page title; control heights 18/20/22/24/28; gaps 4/6/8/10/12/14/16/18/20/22;
hand-summed y offsets like `30 + scH + 16 + 20 + 10`). Phase 1 added one shared
layout system to `UI/Skin.lua` (additions only). Phase 2 applies it tab by tab.

Nothing here was tested in game. Every height below is arithmetic on the
smallest page: **834 x 584** (Book.lua: `MIN_W 1080 - (SIDEBAR_W 196 + 32) - 18 = 834`,
`MIN_H 680 - (HEADER_H 52 + 12) - 32 = 584`). A bigger window only adds room:
lists grow (Skin.List follows its height), columns marked flexible widen.

---

## 1. The system (UI/Skin.lua, end of file)

### Measures
| Token | Value | Use |
|---|---|---|
| `Skin.PAD` | 12 | inner padding of a Section / card; text inside a box |
| `Skin.PAD_S` | 8 | inner padding of a dense strip (stats row) |
| `Skin.GAP` | 8 | between sibling controls, columns, stacked sections |
| `Skin.GAP_S` | 4 | inside one group (label to control, list rows already use 4) |
| `Skin.GAP_L` | 16 | between groups on a toolbar; title to subtitle |
| `Skin.ROW` | 22 | control height (buttons, search, segmented) |
| `Skin.ROW_S` | 20 | a control inside a list row or a section title band |
| `Skin.LINE_H` | 16 | one line of small text in a stack |
| `Skin.HEADER_H` | 28 | page header band |
| `Skin.CONTENT_TOP` | -36 | y where content starts under the header (= `header.bottom`) |
| `Skin.SECTION_HEAD` | 28 | a titled Section's title band |
| `Skin.EMPTY_W` | 440 | widest empty-state text |
| `Skin.TITLE_SIZE` / `NUMBER_SIZE` | 17 / 22 | page title, headline number |

The page frame already sits 12 px from the sidebar rule and ~11 px inside the
wood frame: **content starts at the page's own x = 0, no second page margin**
(a second 12 px margin would cost 24 of 834 px). Loose text that is not in a
box still starts at x = 0; text inside a box starts at PAD.

Vertical budget of a page: header 28 + GAP 8 = **36**; each toolbar 22 + 8 = **30**.
Room left: 548 (header only), 518 (header + 1 toolbar), 488 (2 toolbars).
A titled Section costs 28 (band) + 12 (bottom pad) = **40** px of height and 24 px of width.
List rows: `Skin.List` adds 4 px between rows, so rows fit = `floor((h + 4) / (rowH + 4))`.

### API
```lua
Skin.RoleText(parent, role [, justify])       -- role: title|section|label|body|small|meta|hint|number
Skin.TextWidth(fs)                            -- unbounded text width
Skin.FitButton(btn [, minW, maxW]) -> w       -- Skin.Button as wide as its text + 18
Skin.FitSegmented(seg [, minW, h]) -> w       -- each part of a Skin.Segmented fitted

local h = Skin.PageHeader(page, titleEN, titlePT [, subtitle])   -- subtitle: string or function() -> string
h:AddAction(btn [, minW])  h:SetTitle(en, pt)  h:SetSubtitle(text)  h:Refresh()  h.bottom (= -36)

local tb = Skin.Toolbar(parent, anchorBelow)  -- anchorBelow: header/toolbar (.bottom), a y number, or a frame
tb:Label(en, pt)  tb:Add(ctrl [, {flex=true, min=160, fixed=true}])  tb:Spacer([px])  tb:AddRight(ctrl [, opts])
tb:Layout()  tb.bottom                        -- buttons/segmented auto-fit; re-layout on text change, show/hide, resize

local s = Skin.Section(parent, titleEN, titlePT [, {flourish=true, padBottom=n}])  -- titleEN nil = no title band
s.content  s:SetTitle(en, pt)  s:SetNote(text)  s:AddAction(btn [, minW])  s:TakeFooter(skinList)

local cols = Skin.Columns(parent_or_nil, { 300, "*", { flex = 2, min = 120 }, gap = 12, inset = 0, width = 834 })
cols:Place(region, i, top [, bottom, lastCol])  cols:X(i) cols:W(i) cols:R(i)  cols:Layout([w])

local e = Skin.EmptyState(parent, textEN, textPT, { {en, pt, onClick, tipEN, tipPT, primary = true}, ... })
e:SetTitle(en, pt)  e:Set(en, pt)  e:SetIcon(tex)  e:SetShown(v)

Skin.Stat(parent, labelEN, labelPT [, w, tip])   -- .v number, .l label, .base label text; tip string or function(self)
Skin.HintLine(parent, en, pt)                    -- one dim line, hover reads it all
Skin.AddClickHint(GameTooltip, en, pt)           -- the last tooltip line: what a click does
```
Notes for users of the API:
- PageHeader, Toolbar and Columns watch their own frames for size changes, so a
  tab's `page:SetScript("OnSizeChanged", ...)` cannot break them.
- `Toolbar`/`PageHeader`/`Section:AddAction` wrap the button's `SetText` once to
  re-fit; keep calling `btn:SetText(L2(...))` in Refresh as today.
- A Section's `content` is a plain frame: anchor children to it, never to the
  section's edges. `s:TakeFooter(list)` moves a Skin.List's "1-12 of 40" into the
  title band (do not also use `SetNote` in that section unless the note is short).
- An untitled Section has no band: don't use its note.
- `Skin.Section` hides the Inset's gilded flourish (it hangs above the top edge
  onto the toolbar). Pass `{ flourish = true }` only for a box with 16+ px free above it.

---

## 2. Design rules (adapted from impeccable / ui-ux-pro-max)

TRC is an **Operate** surface: the player is in a task (regen, farming, gear).
The tool should disappear into the task. The Ascension world (warm wood, gold
ornaments, wine buttons) lends type, palette, density and one signature move
(the gilded frame and the parchment card); it never supplies layout or controls.
Standard WoW-style controls only: Skin.Button, Skin.Segmented, Skin.SearchBox,
Skin.List rows, check boxes in Options.

**Type scale (one role per job, sizes as rendered with the add-on fonts):**
| Role | Font object | Size | Colour | Where |
|---|---|---|---|---|
| `title` | TitleFont | 17 (Cinzel ~14) | BEIGE | page title, one per page, only in the header |
| `number` | ARIALN | 22 | TEXT (or GOOD) | headline numbers only (Stat) |
| `section` | GameFontNormal, bold | 13 | GOLD | Section titles, group headings |
| `body` | GameFontHighlight | 13 | TEXT | main text, row titles |
| `label` | GameFontNormalSmall | 11 | GOLD | toolbar group labels, column headers |
| `small` | GameFontHighlightSmall | 11 | TEXT | dense values |
| `meta` / `hint` | HighlightSmall / DisableSmall | 11 | BEIGE_DIM | subtitles, notes, click hints, counts |

- Never TitleFont for anything but the page title and window titles (CalcWindow,
  pop-ups: TitleFont 16). Section titles in TitleFont 17 (Home, Farm) are a defect.
- No `SetFont` with a new size outside RoleText / Stat. No ALL CAPS except the
  sidebar group labels (already) and short column headers.
- Text never wraps into a neighbour: one line + `SetWordWrap(false)` + HoverText, or a
  measured block (`GetStringHeight`) with room reserved.

**Spacing rhythm:** 4 inside a group, 8 between siblings, 16 between groups,
12 inside boxes. More space above a group than inside it. No other values
without a comment saying why (art insets in `Skin.lua` are the exception).

**Controls per row:** a toolbar holds at most **2 groups + 1 search box + 2 right-side
buttons**, ≤ 8 clickable things, and its fitted width in Portuguese must leave ≥ 160 px
for a flex search box. A header holds ≤ 3 actions. A list row holds ≤ 2 buttons.
If it does not fit in PT at 834 px, move a group to a second toolbar or into a
Section's title band; never let Toolbar shrink buttons (that is the fallback, not the design).

**Buttons:** height ROW (22) on pages and toolbars, ROW_S (20) in rows and section
bands; width = text + 18 (FitButton), minimum 48 (60 in the header). One **primary**
(wine, `SetPrimary(true)`) per page at most: the main action of that page. Toggles
use `SetSelected` (gold edge), not a label that flips between "Show"/"Hide" unless
the label names the action. Destructive actions ask first (`TRM:Confirm`) and sit
apart from safe ones (right end, or after a Spacer).

**Colour roles:** GOOD green (`|cff6fdc8c` via the canon map) = regen / have / gain;
BAD red = missing / lost / died; GOLD = labels, titles, the selected item; BEIGE =
accent edge (focus, selection, hover); BEIGE_DIM = secondary text; wine (RED) = the
one primary button and the close button. No red or green fills behind rows or bars
(Buffs' Bloodrage strip and row tints are defects): use a full border, a leading icon
or the coloured word. Never colour alone: missing/ok also carries a word or an icon.

**Contrast floor:** body and secondary text ≥ 4.5:1 on its surface (BEIGE_DIM on IRON
measures ~8:1 in Gold & Wine; on INSET ~6:1). Never use greys darker than BEIGE_DIM
(`|cff9d9d9d`, `|cff888888`, alpha < 0.8 on text). Disabled = the button's own
disabled paint, nothing custom. Check every theme by switching (`Options > Appearance`)
mentally: use theme colour names, never literal RGB for text.

**Empty states (Skin.EmptyState):** distinguish the kind:
- first use: title + what will be here + how to get it + 1-2 buttons (one may be primary);
- no results (filter/search): one line "Nothing matches "x"." + [Clear filter];
- not available (game gave no data): what happened + the command to report it.
Never "nothing here" alone. Place it centred in the area that would hold the content.

**Hover and click hints:** every clickable row's tooltip ends with
`Skin.AddClickHint(GameTooltip, "Click: X  -  Shift-click: link  -  Ctrl-click: try on  -  Right-click: Y")`
in that order and wording (PT: "Clique: X  -  Shift + clique: link  -  Ctrl + clique: provar  -  Botão direito: Y").
A list also shows the same text once as a `Skin.HintLine` (bottom of the list area
or a Section note), never per row. Buttons with a non-obvious result get a `tip`.
Text that may be cut gets HoverText. Hover highlight = BEIGE at 0.06-0.12 alpha.

**State and memory:** each tab remembers its sub-view, sort and grouping in
`TRM.db` (account) or `TRM.char` (character) as the data already does; never the
search text. A view that depends on data (selected fight, boss) falls back to the
first item when the saved one is gone.

**Pre-delivery checklist (each phase-2 agent, per tab):**
1. Arithmetic in the file's comment: every band's height adds up to ≤ 584 (≤ 548 under the header), and widths to ≤ 834, at the smallest window.
2. PT pass: longest PT label of every button measured (FitButton), no toolbar overflow.
3. Every text role from the table; no TitleFont outside the header; no new font sizes.
4. One primary button at most; toggles show state with SetSelected.
5. Empty, no-results and loading (item not cached: `BK.WaitItem`) states present.
6. Every clickable row has a tooltip ending in the click hint; cut text has HoverText.
7. No hard-coded y chains: positions come from header.bottom, toolbar.bottom, Columns, Section.content.
8. Language: local `L2(en, pt)` in that file; texts that Refresh changes are set in Refresh.
9. No global `GetItemInfo` (use `TRM.API.GetItemInfo`); no new globals (check `tools/globals.py`).
10. The three checks pass; line endings unchanged (all UI files are LF today).

---

## 3. Shell: Book window, sidebar, search (UI/Book.lua)

Problems seen:
- The footer tip strip changes every 20 s by a ticker: motion that conveys no state, next to the credit line.
- `/trc` always opens Home; the last tab is forgotten after the window closes for good (reload).
- Search results: Enter opens the first result but nothing shows which one; no arrow keys; "Item" results toggle the wishlist on click (surprising) with the hint only in grey after the name; the results panel is 380 px with a 110 px kind column, so labels with a sub-text are cut.
- The search placeholder ("Search everything: boss, enemy, item, buff...", PT longer) is cut at 280 px.
- Sidebar tabs have no hover description; ESC closes the Book together with the BiS picker (both are UISpecialFrames).
- The page has no shared header: each tab draws its own (or none).

Target:
- Header band (52), sidebar and page frame stay as they are (they already give the page its margins). No change to `TAB_H/TAB_STEP` (sidebar: 4 labels x 16 + 3 x 6 + 13 x 33 + 30 = 541 ≤ 584).
- Placeholder: "Search: boss, item, buff..." / "Buscar: chefe, item, buff..." (fits 280 - 42 insets).
- Results panel 420 wide (kind column 84: "MASMORRA" is the longest); row 24 step 25 as now; the first row (Enter target) gets the selected look (BEIGE 0.10 fill + gold edge); Up/Down move it (`OnArrowPressed` on the search box — verify the event fires on this client; if not, skip silently); Item rows: sub-text "Enter / click: add to wishlist" when not starred, "on wishlist - click: remove".
- Tip strip: change tip on tab open and on click only (keep the click), drop the 20 s ticker. Dim text (`hint` role) so it reads as a footer, "Tip" in gold.
- Remember the last tab: `TRM.db.bookLastTab` set in ShowTab; `TRM:OpenBook()` with no tab uses it (Home when unset). `/trc` keeps opening Home only if the user typed `/trc home`.
- Sidebar tab tooltip on hover: one line per tab (what it is for), from a small table in Book.lua next to TAB_PT.
- Not in phase 2 (needs Bis.lua too): ESC closing pop-ups before the window.

File: `UI/Book.lua` only.

---

## 4. Tabs

Each tab: problems, target skeleton with heights, QoL, file. "H" = PageHeader,
"TB" = Toolbar, "S" = Section, "C" = Columns.

### Home (`UI/Tabs/Home.lua`)
Problems: no page title; five section titles in TitleFont 17 with hand-drawn [-]/[+]
squares; `LIVE_W 336` and `x = LIVE_W + 30` by hand; the right column is a chain of
boxes whose total is guessed (`top = 30 + scH + 16 + 20 + 10 + optH ...`) so
"Getting started" shows or hides by a 44 px threshold and the insights shrink to 2
rows; the Optimize box (140 px, logo, 4-line text, two buttons, two result lines) is
the biggest block for a memory tool and holds the only primary button; the farm card
has 3 buttons and 3 lines of instructions when empty.

Target:
```
H  "Home" / "Início"   subtitle: farm target "Boss, Dungeon" or "No farm target"   actions: [Pop out regen] (toggle, selected when the HUD shows)
C  { 348, "*" } gap 12 -> left 348, right 474, both from y -36 to 0
left:  S "Your regen, live"   height = LayoutRegenBody result + 28 + 12; keep the body width 316 (as today, room 324)
       check: this section must stay <= 548 - 8 - 121 = 419, i.e. the regen body <= 379 px
       S "Target farm"        the rest of the column (>= 121: 28 band + 3 lines x 17 + 8 + 22 buttons + 12)
         band actions: [Clear] (only with a target)
         body: icon + name + grade line, 3 lines (HoverText), buttons [Open] [Easy upgrades]
         no target: EmptyState "No farm target yet" + [Pick a boss] (primary, opens Dungeons) [Wishlist]
right: S "Krol'dok set or more Spirit?"  folded: 28 (band only); open: 28 + verdict 18 + rows n x 22 + foot 16 + 12 (<= 184)
         band action: [Show] / [Hide] toggle (TRM.char.homeFold.set; default as today: folded while you wear none)
       S "Add-on memory"     64: band actions [Optimize] [Light mode]; one line "Using X KB / last run ..." + one result line (HoverText)
       S "What your fights say" | "Getting started"  the rest: 548 - 184 - 8 - 64 - 8 = 284 (worst case)
         band: Segmented [Insights | Getting started 3/5] fitted; remembered in TRM.char.homeRight;
         default "start" until every step is done, then "insights"
         content 284 - 40 = 244: insights rows 52 -> 4 rows (220); steps rows 40 -> 5 rows (216): all five steps fit
```
QoL: no row count thresholds left; the five fold squares go (only the Krol'dok
card folds, the one that is often irrelevant); insights empty state "Fight 3 more
times..." + [Open Pulls]; Optimize is not primary (Home has no primary unless the
farm card is empty); the welcome overlay keeps "Got it" and also hides on page hide.
Do not edit `UI/HUD.lua` (`BuildRegenBody` / `LayoutRegenBody` are used as they are).

### Buffs & Food (`UI/Tabs/Buffs.lua`)
Problems: headline box with numbers at fixed x 12/152/280; the toggle sits inside
the headline box; "Buffs" heading + count at hand y -74/-76 and a rule at -90;
11 fixed rows (`math.min(#cats, #page.rows)` silently drops categories past 11);
row label fixed at 260 px; row tints green/red and a red-filled Bloodrage bar
(traffic-light look); empty text at y -140.

Target:
```
H  "Buffs & Food" / "Buffs e comida"   subtitle "N of M active"   actions: [Optional] toggle (SetSelected = shown)
S  (no title) stats strip, 64: C { 150, 150, "*" } inside; Skin.Stat x3 (Spirit + goal, HP5 + goal, combat hp/s from buffs), tips as today;
   one detail line under them (HoverText)            y -36 .. -100
S  "Buffs" note = click/hover hint "Hover: every option"   y -108 .. -546  (438: content 398 -> Skin.List rows 26 -> (398 + 4) / 30 = 13 rows)
   rows: icon 22, label (C { "*", 300 } within the row: name | status), status words "Active"/"Missing" + best option;
   order: missing first, then active, then optional
S  Bloodrage note, 30, at the foot (y -554 .. -584): icon 20 + one line, full BAD-tinted border, no fill
```
QoL: the list scrolls (nothing dropped); empty state "No buffs to track at your
level." (+ [Show optional] when optional are hidden); status uses canon colours only.

### Pulls (`UI/Tabs/Pulls.lua`)
Problems: four headline cards (44 px, the "hero metric" template) above two control
rows, an average strip and a column header, all at hand y (-56, -84, -112, -140,
-156, -162); `listW 470`; the detail panel's blocks are placed by a y chain
(`y0 - 22 - 4 * 16 - 12`); today's summary sits only under the list; view, sort
and filter are file locals (forgotten on reload).

Target:
```
H  "Pulls" / "Lutas"   subtitle: today "5 fights / 3m 10s in combat / 12.3k healed / 140 saved"   no actions
TB [Each fight | By enemy | By zone | Records]  Spacer  Label "Sort"/"Ordem" [Recent | Most healed | Best hp/s | Longest]
   AddRight: filter SearchBox {flex, min 160}
   PT width: 4-part seg ~300 + 16 + label 40 + 4 + sort ~314 = 674 -> 834 - 674 - 8 = 152 < 160: move "Records" out of the seg
   and into the H actions as a toggle [Records] -> seg ~224, row = 598, filter 228 (ok)
C  { 470, "*" } gap 12 -> left 470, right 352, both y -66 .. 0 (518)
left:  S "Fights" / "Lutas"  note "12 of 140 match" (filter), TakeFooter(list)
       content 478: avg line (HintLine-sized, hover = TipAverage) 16 + 4; column header (label role) 16 + 4
       via C(nil, { "*", 56, 200 }) on the row width so header and rows share x; list rows 22 -> (478 - 40 + 4) / 26 = 17 rows
       Records view: the 4 records as rows (same row type, click opens the fight)
right: S (no title) detail, 518: name (body, gold) + sub (meta) 36; Stat x3 52; then blocks Regen (16+6+4x16=86),
       You at the pull (54), Getting hit (86), Enemies and buffs (rest, anchored above the actions); 12 between blocks;
       actions row at the foot: [All fights vs this enemy] left, [Delete pull] right (Confirm, as now)
       sum: 36+8+52+12+86+12+54+12+86+12 = 370; actions 22 + 8 -> Enemies gets 518 - 24 - 370 - 30 = 94 (5 lines)
```
QoL: save `TRM.db.pullsView` / `pullsSort` (not the filter); EmptyState first use
"No fights saved yet - each pull is saved when combat ends."; no results: "Nothing
matches "x"." + [Clear filter]; click hint "Click: details  -  Click a group: its fights".

### Talents (`UI/Tabs/Talents.lua`)
Problems: title + 330 px build button + "Fury or Prot?" + status on one row at hand
offsets; `about` fixed at 44 px (3 lines) above the trees; trees start at y -78;
right column `ORDER_W 250` with the next-point card at -30 and the plan bar / order
list chained below; the empty message is created in Refresh.

Target:
```
H  "Talents" / "Talentos"   subtitle: "Level 34 / 31 spent / 0 unspent"
   actions (right to left): [Fury or Prot?] [build picker: "Prot 1-60 - KallTorak"] (max 300, opens the menu)
HintLine "about" (one line, hover = full text + source)   y -36 .. -52
C  { "*", 250 } gap 12 -> trees 572 ((572 - 2 x 8) / 3 = 185 each), right 250; from y -60 to 0
   trees: 524 tall (was 502)
right: Card "Next point" 80 (the parchment card stays: it is the page's signature)
       plan bar (custom build only) 22 + 8
       S "Order" note "12 / 51" (+ "2 not found" in BAD) TakeFooter(list); rows 20 -> (524 - 80 - 8 - 30 - 40 + 4) / 24 = 15 rows
```
QoL: order row tooltip = the same tooltip as the tree button (`st.t`); the list
opens at the next point (already); the menu and advice pop-ups toggle from their
buttons and hide on page hide (already); empty state (no trees) via EmptyState
with the `/trc talentcheck` text, built once in Build.

### Dungeons (`UI/Tabs/Dungeons.lua`)
Problems: no page title; search + "My level" on a hand row at -2; the boss card's
blocks are anchored in a chain from the portrait; "Details" is a button that swaps
the loot list for a scroll frame (state not visible, `BK.dgDetails` session only);
selection (`BK.dgSelected/bossSelected/dgOpen`) is forgotten on reload; the empty
list text is a raw line; a plain click on a loot row does nothing.

Target:
```
H  "Dungeons" / "Masmorras"   subtitle: "34 dungeons, 6 near your level"   actions: [My level] (toggle)
C  { 300, "*" } gap 12 -> list 300, card 522, from y -36 to 0 (548)
left:  SearchBox 300 x 22 at y -36; list y -66 .. 0 (518): rows 36 -> 13 rows
       no results: EmptyState "Nothing matches." + [Clear search]; nothing near: + [Show all levels]
right: Inset card (untitled Section): portrait block (72 ring, boss name, sub, grade badge) 92,
       missing line 16, rule, then a band: "Loot" title (section role) + Segmented [Loot | Details] (TRM.db.dgView) + count note
       loot list rows 34: (548 - 12 - 92 - 18 - 10 - 28 - 40) / 38 = 9 rows; Details scroll in the same place
       foot: [Set as farm target] (primary) at y +12
```
Note: the boss name in the card may keep TitleFont 19 (it is the card's own title,
like a window title); everything else uses roles.
QoL: remember `TRM.char.dgSelected/bossSelected` and the open dungeon; Enter in the
search opens the first match; plain click on a loot row = farm this item (its boss
becomes the target: `TRM.Dungeon:SetTarget(d, b)` + `TRM.char.farmItem = id`),
same as Target farm, with the click hint; boss row tooltip ends with "Click: show its loot".

### Target farm (`UI/Tabs/Farm.lua`)
Problems: five section titles in TitleFont 17 with icons; `LEFT_W 404` and `INNER`
widths by hand; the target card packs 4 buttons (120 + 108 + 60 + 76 + 18 = 382 of
404) and PT labels are longer; the left column sums to 560 of 584; the queue
heading sits at `qy = -30 - 276 - 28`; the queue's empty text is two sentences.

Target:
```
H  "Target farm" / "Alvo de farm"   subtitle: "Boss, Dungeon - grade" or "No target"
   actions: [Pick a boss] (opens Dungeons) [Clear] (only with a target)
C  { 392, "*" } gap 12 -> left 392, right 430, from y -36 to 0 (548)
left:  S "Target" 164: portrait 58 + name/sub/grade, 2 lines (missing, tips), band actions [Boss page] [Read tips]
       S "Farmed item" 154: icon 36 + name/from, 3 lines, band actions [Clear item] [Wishlist]
       S "Session" the rest (548 - 164 - 154 - 16 = 214): band action [Start]/[Stop] (primary while a target is set),
         2 lines + 3 lines + money/XP line (hover: loot feed), all LINE_H 16
right: S "Boss loot" note = "Click: farm it" hint, TakeFooter; 344: content 304 -> rows 36 -> 7 rows
       S "Farm queue" band actions [Add current] [Next]; 196: content 156 -> 4 rows
```
QoL: no target = one EmptyState over the left column ("No farm target yet" + [Pick a
boss] primary + [Wishlist]) and the right column hides its lists; queue empty: "Empty.
Add current puts your target here."; loot tooltip keeps its click-hint line (AddClickHint).

### BiS Set (`UI/Tabs/Bis.lua`)
Problems: the right column is nine bands at hand y (-6, -28, -52, -80, -108, -116,
-188, -206, `LIST_TOP -244`, `LIST_BOTTOM 92`); the title is `BK.Header`
(GameFontNormal), not a page title; tier progress is a text button on the title
row; presets are fixed 138 px (PT names longer); notes (`picks`) and the click hint
fight for the foot; the paper doll runs the full height with no header above it.

Target:
```
H  "BiS Set" / "Melhor conjunto"   subtitle: preset name + level ("Gold farm - up to level 34")
   actions: [Reset swaps] (Confirm; right end) [Tier: T0 3/8] (hover = TierProgressTooltip, click = Gear finder tiers)
C  { 380, "*" } gap 12 -> doll 380, right 442, from y -36 to 0 (548)
left:  paper doll Inset 548 tall (was 576): left slots 6 x 42 = 252, right 8 x 38 = 304, weapons row at the foot: fits
right: presets grid C(nil, { "*", "*", "*", gap = 8 }) on 442 -> 142 each; 2 rows x 22 + 4 = 48
       row 3: Segmented [1H + Shield | Two-Hand] over columns 1-2, [Level 60] toggle in column 3: 22    (y -36 .. -110)
       totals block (no box): 4 stat lines x 17 + 2 regen lines (label | value via C(nil, { 148, "*" })) x 18 = 104 (y -118 .. -222)
       S "The set, slot by slot" note = swaps summary (HoverText); from y -230 to 22 px above the foot (332): content 292 -> rows 36 -> 7 rows
       HintLine at the foot (y -570): "Click a slot or line: swap  |  Right-click: undo  |  Ctrl: try on"
```
QoL: with the "Current gear" preset the hint reads "Your own gear: pick a set to
swap items" and the swap clicks stay off (as now, but said); the picker's rows end
their tooltip with "Click: use this item" (AddClickHint); preset buttons keep their
tip for cut PT names.

### Wishlist (`UI/Tabs/Wishlist.lua`)
Problems: title in GameFontNormalLarge (not the title role); progress bar at -32
and hint at -48 by hand; the "Obtained" fold is only a clickable header row; the
empty state is hand-built (good content, but its own layout); "Price: Spirit Watch
is off" line at the foot.

Target:
```
H  "Wishlist" / "Lista de desejos"   subtitle "3 of 12 obtained" (+ 120 x 6 progress bar right after it, inside the header)
TB Label "Group"/"Agrupar" [By slot | By source]   AddRight: [Hide obtained] toggle (TRM.db.wishHideDone, same as the fold row)
list y -66 .. -22 (496): rows 44 -> 10 rows; row right side via C(nil, { "*", 90, 64, 76 }) (price | Farm/Map | Wowhead)
HintLine foot (y -570): "Star items anywhere. Right-click: remove  -  Ctrl-click: try on  -  Shift-click: link"
  + " / Price: Spirit Watch is off" appended when it is off
EmptyState (first use): title "Your wishlist is empty", the current text, [Find Spirit gear] (primary) [Easy upgrades]
```
QoL: toolbar and hint hide when empty (as now); the fold row stays as a second way.

### Calculator tab (`UI/Tabs/Calculator.lua`)
Problems: title at -4, parchment card 96 with the primary button inside, log title
text carries the instruction "(click one to open it again)"; empty log = one dim line.

Target:
```
H  "Calculator" / "Calculadora"   subtitle "Worth swapping?"   actions: [Clear history] (Confirm; only with entries)
Card (parchment, the page's signature) 80: logo 48, head + 2-line text, [Open the window]/[Turn it on] (primary) right   y -36 .. -116
S "Your last comparisons" note "Click: open it again"   y -124 .. 0 (460): content 420 -> rows 30 -> 12 rows
EmptyState in the section: "No comparison yet." + "Drag an item into the window, or shift-click one while it is open." + [Open the window]
```

### Calculator window (`UI/CalcWindow.lua`)
Problems: 440 x 316 with the typed panel ending at -190 and the verdict card
starting at -194 (4 px); column x 170/228/330 by hand; the mode switch 6 px under
the title rule; the mode is a file local (forgotten).

Target: 440 x 324. Title band 32 (logo 24, TitleFont 16, close); rule at -32;
Segmented at -40 (22) centred; body -70 .. -194 (124): slots (drag mode) or the typed
grid C(nil, { 150, 96, 96, gap = 8, inset = 16 }) with 5 rows x 20 + head 18 = 118;
verdict card 110 at the foot (12 from the edges) -> top at -202, 8 px under the body.
QoL: remember `TRM.db.calcMode`; Enter in a typed box moves to the next box
(`OnTabPressed` and `OnEnterPressed` -> next field) and ESC clears focus (as now);
the slot tooltips keep "Right-click: empty".

### Options pages (`Options.lua`)
Problems: the description line can wrap to 2 lines in PT and run into `p.y = -70`;
`Number` labels get a fixed 190 px (PT labels longer collide with the box); `Grid`
uses 3 columns x 210 = 646 px, wider than the Settings canvas may be; step sizes
26/28/30/16/20 by hand.

Target: keep the Blizzard controls (the Settings panel is Blizzard's world: familiar
check boxes and buttons are right there). Apply the rhythm only:
- `p.y` starts under the measured description: `-(50 + sub:GetStringHeight() + 12)`.
- Header: 16 above, title (GameFontNormal), 8 below. Check rows 26, Number rows 28, Button rows 30 (keep), Note 16.
- Number label width = `max(190, label width + 12)`.
- Grid columns from the canvas width at OnShow: `cols = (p:GetWidth() >= 660) and 3 or 2`, colW 300 for 2.
- Theme cards: 3 x 210 only when the canvas is ≥ 660 wide, else 2 per row.

### Commands / Changelog (`UI/Tabs/Help.lua`)
Problems: titles drawn by hand; the Commands hint sits after the title on the same
line by hand; the changelog uses a scroll frame (fine, long text).
Target: H "Commands" subtitle = the hint ("Click one to put it in the chat box");
list from -36. H "Changelog"/"Novidades" subtitle "v2.4.3 - you are here"; scroll from -36.

### Later (after the other agent): Gear finder (`UI/Tabs/Gear.lua`), Easy upgrades (`UI/Tabs/Upgrades.lua`)
Seen problems: Gear has its own `FitButton`/`FlowRow`/`RowLabel` and four control rows
under `TOP -44` (a private toolbar); Upgrades has 4 hand rows (-4, -32, -60, -78)
and `COL_*` right offsets. Target: H + 1-2 Toolbars replace the private rows; the
Gear `FitButton` becomes `Skin.FitButton`; Upgrades' columns become `Skin.Columns(nil, ...)`
shared by the column labels and the rows. Spec these when the files are free.

---

## 5. Phase-2 work packages (no file overlap)

| Package | Files (the only ones it may write) | Notes |
|---|---|---|
| **A - Regen** | `UI/Tabs/Home.lua`, `UI/Tabs/Buffs.lua`, `UI/Tabs/Pulls.lua` | must not touch `UI/HUD.lua` (regen body) |
| **B - Play** | `UI/Tabs/Dungeons.lua`, `UI/Tabs/Farm.lua`, `UI/Tabs/Talents.lua` | Dungeons and Farm share `BK.dgDetails` / farm target: one owner |
| **C - Gear (minus finder)** | `UI/Tabs/Bis.lua`, `UI/Tabs/Wishlist.lua`, `UI/Tabs/Calculator.lua`, `UI/CalcWindow.lua` | |
| **D - Shell** | `UI/Book.lua`, `Options.lua`, `UI/Tabs/Help.lua` | Book's `RefreshBookUnsafe` and `TAB_DEFS` stay compatible |
| E - later | `UI/Tabs/Gear.lua`, `UI/Tabs/Upgrades.lua` | after the agent now editing them |

Frozen for all packages: `UI/Skin.lua` (report a helper bug to the coordinator, do
not patch it), `UI/HUD.lua`, `Core.lua`, `Data/*.lua`, the `.toc`. The coordinator
owns the version bump, `TRM.Changelog` (Data/Help.lua), HANDOFF.md and the commit.
New `TRM.db` / `TRM.char` keys: name them in the report (`pullsView`, `pullsSort`,
`homeRight`, `dgView`, `dgSelected`, `bossSelected`, `calcMode`, `bookLastTab`).
