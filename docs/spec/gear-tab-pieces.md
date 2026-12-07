# Gear finder tab: item row tooltip, slot rows, item rows, refresh — behaviour spec
Replaces: `UI/Tabs/Gear.lua` lines 176-239 (item row tooltip), 921-934 (slot row creation and click), 1070-1154 (item row tooltip/click and row fill), 1266-1295 (`TRM:RefreshGearTab`, weapon-row equip locations and stand-in icons), 1326-1463 (`TRM:RefreshGearTabUnsafe`, list view part: header line, slot rows, item list, notes). Status: inherited from Troll Regen Meter (TRM-old `UI/Book.lua` 334-591; the original 314-560); TRC added PT strings, the score-name and "comes from" lines, tank stats in the tooltip, tier / pre-BiS tags, the source and level columns, the gain column, and the IsBuilt / IsVisible guard.

Out of scope (Azr's own, specified elsewhere or kept): the page header and view switch, the toolbars (Sort, From, Spirit + Tank, Filters menu), the column sort headers and list sorting by header, the tier strip under the list, the Tier 0 / 0.5 and Pre-BiS views, `TRM:ScoreName` / `TRM:ScoreFormulaText` (except the inherited string flagged in 4).

## 1. Purpose
Show, for each equipment slot, how the worn item scores against the best item TRC knows for the player's level; list every known item for the selected slot with its score, level, source and stats; let the player set a slot's target item or hide items; explain an item on hover.

## 2. Behaviour

### 2.1 Slot rows (left column)
1. One row per entry of the gear module's slot list `TRM.Slots`, in its order (Head, Neck, Shoulder, Back, Chest, Wrist, Hands, Waist, Legs, Feet, Ring 1, Ring 2, Trinket 1, Trinket 2, One-Hand, Two-Hand, Off Hand, Shield, Ranged), grouped under three captions (Azr's layout).
2. Each row is a bar row (skin bar-row: a status bar behind a left text and a right text) with a 20 x 20 icon to its left (4 units gap), icon cropped 0.08 .. 0.92.
3. Click a row: it becomes the selected slot (session only, not saved; Head at login), then the tab refreshes.

Refresh of every slot row (player level L, worn score W = the gear module's score of what is worn in that slot, best B = the gear module's best item for the slot at L with the From filter applied (`TRM:BestForSlot(slot, L, true)`), B score = 0 when none):
4. Bar fill = min(1, W / Bscore) when Bscore > 0; else 1 if W > 0, else 0.
5. Bar colour: selected slot gold (0.95, 0.75, 0.20, alpha 0.55); else upgrade available (Bscore > W + 0.5) wine red (0.55, 0.09, 0.12, alpha 0.75); else theme green ACCENT at alpha 0.45.
6. Left text: the slot label translated (Data/Locale.lua), plus a ready-check tick icon (`Interface\RaidFrame\ReadyCheck-Ready`, 11 px) when the slot has a target chosen by the player.
7. Right text: worn score and best score rounded to whole numbers, as "W / B"; when an upgrade is available, followed by two spaces and "(+D)" in gold (|cffffd100), D = Bscore - W rounded.
8. Icon (2.4).

### 2.2 Item rows (right column list)
The list (skin scrolling list, row height 36) shows `TRM:GearList(<selected slot>, true)` (filters, hidden items when "Show hidden" is on, and the toolbar sort are the gear module's), then re-sorted by a column header when one is chosen (Azr's).

Row fill (item, player level L, top score M = max(1, highest score in the list), the slot's target = the slot's best item from 2.1 (the player's target if set, else automatic), worn score W of the selected slot):
1. Bar fill = item score / M.
2. Bar colour: hidden item grey (0.3, 0.3, 0.3, alpha 0.12); else the slot's target gold (0.95, 0.75, 0.20, alpha 0.28); else level <= L theme ACCENT green at alpha 0.16; else (above the player's level) grey (0.4, 0.4, 0.4, alpha 0.12).
3. Quality colour from the game (`GetItemQualityColor(quality or 1)`: r, g, b and colour code), white if unavailable. Hidden items use grey code ff777777 for the name.
4. Icon = item icon (fallback `Interface\Icons\INV_Misc_QuestionMark`), desaturated when hidden; icon frame tinted with the quality colour.
5. Name line: a ready-check tick (14 px) and a space when the item is the slot's target, then the name in its colour ("?" if unknown).
6. Second line, parts separated by two spaces: tier tag (if a Tier 0 / 0.5 piece), pre-BiS tag (if on the pre-raid list), weapon DPS with one decimal + " dps" (if > 0), Spirit (always, green |cff3fe08a), HP5 (green, if > 0), Stamina (if > 0), Defense (if > 0), the armor type word when Mail or Leather (translated), and the word for hidden when hidden. Words in 4.
7. Level column (centred): "~" prefix when the level is estimated from the item level, then the level; white when level <= L, light red (1, 0.48, 0.42) above.
8. Source column: top line the source kind (Quest, Craft, Drop, BoE / AH, Other — the From filter's words — or the tier tag for a tier piece without a source) in the theme GOLD colour; bottom line the place (item source, else the tier piece's short source, else the pre-BiS list's source text, else empty) in dim beige.
9. Score column: top the score rounded, gold; bottom the gain over the worn item d = item score - W: d > 0.5 -> "+d" green (|cff6fdc8c); d < -0.5 -> "d" (negative) grey (|cffa09c92); else "=" grey.
10. Star button (wishlist) on the row: the skin item row's own; right-click on the row does not star (the row's right-click hides instead).

Item row click (left and right buttons registered):
11. Shift-click (game "chat link" modifier) and the item has a link: put the link in the chat box; stop.
12. Ctrl-click (game "dress up" modifier): try the item on (its link, else "item:<id>"); stop.
13. Right-click: toggle hidden for that item ID (`hidden[id]` = true, or removed); if that item was the slot's target, clear the target.
14. Left-click: if the item is already the slot's target, clear the target; else make it the target (`targets[slotKey] = id`).
15. Then refresh the tab and show the row's tooltip again (so the click hint shows the new state).

### 2.3 Item row tooltip
Anchored to the right of the row.
1. Item the game has not sent yet (`static`, stats from TRC's list), a hand-built tooltip:
   a. name in its quality colour (game quality colour of quality, default 3 (rare); rare blue 0, 0.44, 0.87 if the API is missing);
   b. bind-on-pickup line when the item binds on pickup (bind = 1);
   c. two-column line: the equip slot name (the game's global string named by the item's equip location, e.g. the text the game shows for INVTYPE_HEAD) and the armor type;
   d. armor value line (if > 0);
   e. "+N <stat>" lines for Strength, Agility, Stamina, Spirit (each if > 0), white;
   f. hit chance line (if hit % > 0) and HP5 line (if > 0), in equip-effect green (0.12, 1, 0);
   g. required-level line (if > 0);
   h. a grey note that the stats come from TRC's list.
2. Otherwise: the game's item tooltip for "item:<id>".
3. Then, for both: a blank line; the source as a two-column line (gold label, white translated source) when known; the score name (`TRM:ScoreName()`) and the score with one decimal; "comes from" and the source kind (From filter word).
4. A grey summary line of the stats the score counts, joined by ", ": DPS with one decimal and the DPS weight ("x" + one decimal) for weapons; Spirit; HP5 with its Spirit equivalent at 2 Spirit per HP5; Stamina; Strength; Agility; the word Hit when the item has any hit; armor; Defense; dodge %, parry %, block %; block value (each only if > 0).
5. If the level is estimated: a grey note explaining it.
6. Tier 0 / 0.5 lines (`TRM.Tiers:AddTooltip`), pre-BiS lines (rank only for a static item, where it comes from) — Azr's.
7. A blank line and the click hint (Azr's wording, with "unhide"/"hide" by state).

### 2.4 Slot row icon (worn item texture; game facts)
1. Start from the texture of the item worn in that slot's inventory slot.
2. Weapon rows share inventory slots (One-Hand and Two-Hand use 16, Off Hand and Shield use 17). For these rows the worn texture is kept only if the worn item's equip location (4th return of the game's instant item info, `GetItemInfoInstant`, falling back to `C_Item.GetItemInfoInstant`) belongs to the row:

| Row (slot key) | Equip locations that belong to it |
|---|---|
| OneHand | INVTYPE_WEAPON, INVTYPE_WEAPONMAINHAND |
| TwoHand | INVTYPE_2HWEAPON |
| SecondaryHand | INVTYPE_WEAPON, INVTYPE_WEAPONOFFHAND |
| Shield | INVTYPE_SHIELD |

3. If no worn texture is kept: the best item's icon, else a stand-in icon for weapon rows (One-Hand `Interface\Icons\INV_Sword_04`, Two-Hand `INV_Sword_39`, Off Hand `INV_Sword_05`, Shield `INV_Shield_06`; free to change), else `Interface\PaperDoll\UI-Backpack-EmptySlot`.
4. The icon is desaturated whenever it is not the worn item's own texture.

### 2.5 Refresh
`TRM:RefreshGearTab()`:
1. Do nothing unless the gear page exists, is visible on screen (not merely "shown" inside a closed window) and was built without error (`TRM.BookUI.IsBuilt("gear")`). Reason: scans call this every couple of seconds; a closed window must cost nothing.
2. Run `TRM:RefreshGearTabUnsafe()` through the error wrapper (label in 4).

`TRM:RefreshGearTabUnsafe()` (also called directly by the window's refresh when the open tab is `gear`):
3. Build or reuse the gear index (`TRM:BuildGearIndex()`, 2nd return = number of item names still loading), the worn scores (`TRM:EquippedSpirit()`: per-slot worn entries with `score`, and total Spirit from gear), the player's Spirit and the current regen model (`TRM:Current()`).
4. Header subtitle (one line): a status prefix, then Spirit from gear, total Spirit, combat regen per minute (`TRM.FormatNumber`), and the score name. Status prefix: while the game-data scanner (`TRM.Scanner:Progress()` -> percent, found, done) is not done, the scanning text with percent and found count; else if names are still loading, the loading text with the count; else nothing. Texts in 4. The score formula text (`TRM:ScoreFormulaText()`) is kept for the subtitle's hover.
5. If the Tier or Pre-BiS view is selected, refresh that view instead and stop (Azr's).
6. Toolbar states, filter count, captions (Azr's).
7. Slot rows (2.1).
8. Selected slot: best item (with From filter) and whether it is the player's own target, the next upgrade, worn score, the list (2.2) and its top score M; slot title (translated label) and info line (item count, worn score; Azr's text); the list's empty state when the list is empty (Azr's); the "Best for level" button shows selected when the slot has no player target.
9. Notes under the list, one line each (no wrapping; full text on hover):
   a. when there is a best item: target line — "(your pick)" marker if it is the player's target; name; score rounded; Spirit; ", N hp5" if HP5 > 0; level with "~" if estimated; then the source in dim beige if known;
   b. when there is a next upgrade (gear module: the lowest-level item above the player's level, up to 10 levels above, scoring higher than the best): its name, score rounded (recomputed), level with "~";
   c. when the slot has a Spirit suffix roll at the player's level (`TRM.BookUI.SuffixRoll(slot key, level)`, see book-pieces.md): the suffix line with the suffix names line and the Spirit range;
   d. when the data lists Spirit enchants for the slot (`TRM.Guide.Enchants[slot key]`): "Enchants:" and each enchant as "<name> +<Spirit>" joined by ", ".

## 3. Inputs (WoW API and events)
1. UnitLevel("player"); GetInventoryItemTexture / GetInventoryItemLink ("player", inventory slot); GetItemInfoInstant (or C_Item.GetItemInfoInstant).
2. GameTooltip (SetOwner, SetHyperlink, AddLine, AddDoubleLine), IsModifiedClick("CHATLINK"/"DRESSUP"), ChatEdit_InsertLink, DressUpItemLink.
3. Game global strings for equip locations (looked up by the item's equip-location name).
4. Add-on modules: `TRM.Slots`, `TRM:GearSettings`, `TRM:BuildGearIndex`, `TRM:EquippedSpirit`, `TRM:GetSpirit`, `TRM:Current`, `TRM:BestForSlot`, `TRM:GearList`, `TRM:ItemScore`, `TRM:Weights`, `TRM:ScoreName`, `TRM:ScoreFormulaText`, `TRM.SourceKind`, `TRM.GEAR_FROM`, `TRM.Scanner`, `TRM.FormatNumber`, `TRM.Translate`, `TRM.Tiers`, `TRM.TankBis`, `TRM.Guide.Enchants`, `TRM.BookUI.SuffixRoll` / `SUFFIX_NAMES`.
5. No events of its own; refreshed by the window, the gear module, the scanner and Core.

## 4. Outputs (frames, texts; EN / PT table)
Strings of the inherited pieces. "(new wording)" = replaces text that came verbatim or nearly verbatim from Troll Regen Meter.

| Where | EN | PT | Note |
|---|---|---|---|
| Static tooltip: bind line | the game's bind-on-pickup text (global ITEM_BIND_ON_PICKUP: "Binds when picked up") | Vinculado quando coletado | game text; use the game's global string so it matches the client |
| Static tooltip: armor | `%d Armor` (game ARMOR_TEMPLATE) | `%d de Armadura` | game text |
| Static tooltip: stat lines | `+%d Strength` / `+%d Agility` / `+%d Stamina` / `+%d Spirit` | `+%d de Força` / `+%d de Agilidade` / `+%d de Vigor` / `+%d de Espírito` | game tooltip form |
| Static tooltip: hit | `Equip: Improves your chance to hit by %s%%.` | `Equipado: Aumenta em %s%% a sua chance de acerto.` | the game's own item text (fact) |
| Static tooltip: HP5 | `Equip: Restores %s health per 5 sec.` | `Equipado: Restaura %s de vida a cada 5 segundos.` | the game's own item text (fact) |
| Static tooltip: level | `Requires Level %d` (game ITEM_MIN_LEVEL) | `Requer nível %d` | game text |
| Static tooltip: note | (The game has not loaded this item yet: these stats are from TRC's item list.) | (O jogo ainda não carregou este item: estes atributos vêm da lista de itens do TRC.) | (new wording; replaces inherited text) |
| Source line label | Where from | Origem | (new wording; replaces inherited text "Source"); see bis-selection.md for the same label |
| Score name (from `TRM:ScoreName`) | Spirit + Tank score / Regen score | Pontuação Espírito + Tanque / Pontuação de regen | second one: (new wording; replaces inherited text "Regen warrior score" / "Pontuação de regen do guerreiro"); the first is Azr's |
| "Comes from" line | Comes from | Vem de | Azr's |
| Stat summary parts | `%.1f DPS (weight %.1f)`, `Spirit %d`, `HP5 %d (as %d Spirit)`, `Stamina %d`, `Strength %d`, `Agility %d`, `Hit`, `Armor %d`, `Defense %d`, `Dodge %s%%`, `Parry %s%%`, `Block %s%%`, `Block value %d` | `%.1f DPS (peso %.1f)`, `Espírito %d`, `HP5 %d (como %d de Espírito)`, `Vigor %d`, `Força %d`, `Agilidade %d`, `Acerto`, `Armadura %d`, `Defesa %d`, `Esquiva %s%%`, `Aparar %s%%`, `Bloqueio %s%%`, `Valor de bloqueio %d` | (new wording; replaces inherited text "12 Spi, 3 HP5 (= 6 Spi), 8 Sta, ...": the first seven parts were verbatim) |
| Estimated level note | No level requirement on this item (often a quest reward): the level shown is estimated from its item level. | Este item não exige nível (muitas vezes é recompensa de missão): o nível mostrado é estimado pelo nível do item. | (new wording; replaces inherited text). Also more accurate: the level is item level minus 6 unless the option turns the estimate off. |
| Item row second line | `%.1f dps`, `%d Spirit`, `%d HP5`, `%d Sta`, `%d Def`, Mail / Leather, hidden | `%.1f dps`, `%d de Espírito`, `%d HP5`, `%d de Vigor`, `%d de Defesa`, Malha / Couro, escondido | (new wording; replaces inherited text "45.2 dps  12 spi  3 hp5  8 sta ... hidden") |
| Slot row right text | `%.0f / %.0f` and `(+%.0f)` | same | numbers only; keep or restyle freely |
| Header subtitle | `Gear Spirit %d   ·   Spirit in total %d   ·   In-combat regen %s / min   ·   <score name>` | `Espírito do equipamento %d   ·   Espírito total %d   ·   Regen em combate %s / min   ·   <score name>` | (new wording; replaces inherited text "Spirit from gear: ... Total Spirit: ... Combat regen: ... per minute"). Gear Spirit in green, totals white, score name grey (keep the colours). |
| Header status: scanning | Reading game data: %d%% (%d items so far) | Lendo os dados do jogo: %d%% (%d itens até agora) | (new wording; replaces inherited text "Scanning game data: %d%% (%d found)"); gold |
| Header status: names loading | waiting for %d item names... | aguardando %d nomes de itens... | (new wording; replaces inherited text "loading %d item names..."); gold |
| Note: target | `Aim for%s:` %s (score %.0f, %d Spirit%s, level %s%d)%s with "%s" = " (your choice)" | `Mirar em%s:` %s (pontuação %.0f, %d de Espírito%s, nível %s%d)%s with " (sua escolha)" | (new wording; replaces inherited text "Target now ... (your pick) ... (score %.0f, %d spi..., lvl ...)"); label green |
| Note: next upgrade | `Later:` %s (score %.0f, level %s%d) | `Depois:` %s (pontuação %.0f, nível %s%d) | (new wording; replaces inherited text "Next upgrade:"); label gold |
| Note: suffixes | `Green Spirit items:` %s, %s Spirit on this slot at your level | `Itens verdes de Espírito:` %s, %s de Espírito neste espaço no seu nível | (new wording; replaces inherited text "Spirit suffixes: %s  ->  %s Spirit on this slot at your level"); the BiS tab's suffix line should get the same label |
| Note: enchants | `Spirit enchants:` | `Encantamentos de Espírito:` | (new wording; replaces inherited text "Enchants:"); label dim |
| Error label (chat, via the wrapper) | error in Gear finder tab: <error> | (wrapper prints English) | (new wording; replaces inherited label "gear tab") |

Adjacent inherited string outside these ranges (for whoever specs the toolbar): the "Best for level" button and its tooltip "Clear your pick for this slot and use the best item for your level" are verbatim from Troll Regen Meter -> new "Automatic" / "Automático" with tooltip "Forget your choice for this slot and follow the best item for your level" / "Esquece a sua escolha neste espaço e segue o melhor item para o seu nível".

## 5. Public contract
| Name | Args | Returns | Side effects | Used by |
|---|---|---|---|---|
| `TRM:RefreshGearTab()` | — | — | repaints the gear page if visible and built | Core.lua, Gear.lua (MarkGearDirty, item-info timer), Scanner.lua, UI/Book.lua (ArmorToggles), UI/Tabs/Gear.lua |
| `TRM:RefreshGearTabUnsafe()` | — | — | repaints (no guard) | UI/Book.lua (window refresh for tab `gear`), UI/Tabs/Gear.lua |
| `TRM.BookUI.BuildGear` | page frame | — | builds the tab | UI/Book.lua (registry) |
| `TRM.BookUI.ShowGearTiers()` | — | — | opens the tab on the Tier view | UI/Tabs/Bis.lua (Azr's) |
| `TRM:ScoreName()`, `TRM:ScoreFormulaText()` | — | strings | — | defined here (Azr's), used by this tab and others |

Settings written (see 6): `hidden`, `targets`. Item fields read: `id`, `name`, `link`, `quality`, `icon`, `level`, `estimated`, `reqLevel`, `static`, `known.loc`, `armorType`, `armor`, `str`, `agi`, `sta`, `spi`, `hp5`, `hit`, `hitPct`, `dps`, `def`, `dodgePct`, `parryPct`, `blockPct`, `blockValue`, `score`, `source`, `bind`, `hidden` (set by GearList), `kind` (via SourceKind). Worn entries (`TRM:EquippedSpirit()` 1st return, keyed by slot key) read: `score`.

SpiritWatch does not call these directly; it only depends on the gear module (MakeItem, SourceFor, EquippedSpirit), specified elsewhere.

## 6. Saved data
`TrollRegenCompanionCharDB.gear` (per character; table created by the gear module with `hidden = {}`, `targets = {}`):
| Key | Shape | Written here |
|---|---|---|
| hidden | { [itemID] = true } | right-click toggles; removing writes nil |
| targets | { [slot key] = itemID } | left-click sets / clears; right-click on the target item clears; "Best for level" clears |

Slot keys for targets: Head, Neck, Shoulder, Back, Chest, Wrist, Hands, Waist, Legs, Feet, Finger0, Finger1, Trinket0, Trinket1, OneHand, TwoHand, SecondaryHand, Shield, Ranged. The selected slot and the view are not saved (session only).

## 7. Edge cases and guards
1. Refresh while the window is closed, the tab not built, or built with an error: nothing happens.
2. Item names not cached: rows show "?" and the header says how many names are loading; the gear module refreshes again when item info arrives.
3. Static items (not yet sent by the game): own tooltip; no hyperlink call (a hyperlink for an unknown item shows nothing).
4. Worn weapon of another kind than the row (a shield worn, Off Hand row): the row shows a stand-in, desaturated.
5. The top score M is never below 1 (no division by zero); best score 0 handled (2.1 rule 4).
6. Missing quality colour API: white names / rare blue static names.
7. Shift-click on an item without a link (static item) is treated as a plain click (sets or clears the target, or hides with the right button). Keep, or ignore the click; either is acceptable.
8. No combat restrictions; no secret values (inventory and item info are plain).

## 8. Notes for the rewrite
1. Must not change: `TRM:RefreshGearTab` guard and name (many callers), `TRM:RefreshGearTabUnsafe` name (window refresh), saved `hidden` / `targets` shapes, click meanings (left = target toggle, right = hide toggle, shift = link, ctrl = try on), the 0.5 upgrade threshold, colour meanings (gold = selected / target, wine = upgrade available, green = usable, grey = above level or hidden, red level text above the player), weapon-row equip-location table (game facts), gain thresholds ±0.5.
2. Safe to change: stand-in icons, exact colours within the same meaning, text formats (use the new wordings), layout.
3. Cannot be cleanly rewritten: the game's own item-tooltip lines (bind, armor, stat, equip effects, required level) — use the client's global strings where they exist; INVTYPE_* names.
4. Open question: HP5 is shown "as 2 Spirit" in the tooltip (fixed ratio, the Regen score's default weight); the BiS tab uses the model's ratio (~2.22). Keep 2 here unless the owner wants the weight from the player's settings.
