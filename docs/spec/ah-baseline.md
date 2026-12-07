# Gear rows, worn baseline and the Spirit Watch bridge — behaviour spec
Replaces: `AH.lua` lines 1-15 and 31-141 (everything except the money formatter, lines 16-30, which has its own spec: money-format.md). Status: inherited from TRM-old additions for the gear rows and the first baseline rules (`TrollRegenMeter-old/AH.lua` 279-305; current lines 32-53). Azr's additions: the off-hand / shield baseline rule, the whole Spirit Watch bridge (deal, set pieces, open, deal text, open Spirit Watch), Portuguese.

## 1. Purpose
1. Publish the list of gear "rows" (slot pools) in paper-doll order, used to name slots and to know which pools exist.
2. Publish the "worn baseline" rule: the score an item must beat to be an upgrade for a given pool, given what the player wears. Shared by the item tooltip, the quest-source upgrades, and Spirit Watch's market.
3. Bridge to the sibling add-on Spirit Watch (which owns the auction house): ask it for a live deal on an item, for a watched set's pieces, open its window, and turn a deal into one coloured line of text.

## 2. Behaviour

### 2.1 Gear rows (`TRM.AH.ROWS`)
An ordered array of 17 rows. Each row has `pool` (the pool name used across TRC and Spirit Watch), `label` (English slot label) and `inv` (the game's inventory slot number for that slot; game fact). Order = the character sheet's order (left column top to bottom without shirt / tabard, then right column, then weapons):

| # | pool | label | inv |
|---|---|---|---|
| 1 | Head | Head | 1 |
| 2 | Neck | Neck | 2 |
| 3 | Shoulder | Shoulder | 3 |
| 4 | Back | Back | 15 |
| 5 | Chest | Chest | 5 |
| 6 | Wrist | Wrist | 9 |
| 7 | Hands | Hands | 10 |
| 8 | Waist | Waist | 6 |
| 9 | Legs | Legs | 7 |
| 10 | Feet | Feet | 8 |
| 11 | Finger | Rings | 11 (first ring slot) |
| 12 | Trinket | Trinkets | 13 (first trinket slot) |
| 13 | OneHand | One-Hand | 16 (main hand) |
| 14 | TwoHand | Two-Hand | 16 (main hand) |
| 15 | SecondaryHand | Off Hand | 17 (off hand) |
| 16 | Shield | Shield | 17 (off hand) |
| 17 | Ranged | Ranged | 18 |

Rules:
1. Pool names are a contract (Spirit Watch compares them; the gear database produces them).
2. Labels are English game slot names; Portuguese equivalents exist in the shared Locale EXACT dictionary (Cabeça, Pescoço, Ombros, Costas, Peito, Pulsos, Mãos, Cintura, Pernas, Pés, Anéis, Berloques, Uma mão, Duas mãos, Mão secundária, Escudo, À distância). Today only the item tooltip reads the labels (lower-cased, EN only; it has its own PT slot words).
3. `inv` is currently read by nobody; keep it (cheap, a game fact) or drop it after checking.

### 2.2 Worn baseline (`TRM.AH.Baseline(pool, equipped)`)
Inputs: a pool name and the equipped snapshot (shape in the item-tooltip spec 2.2: slot key -> `{ link, spi, score }`). "Score of X" = that slot entry's `score`, or 0 when the entry is missing. "X is worn" = that slot entry has a link.
Returns a number, by these rules, checked in order:
1. `Finger`: the LOWER score of the two ring slots (`Finger0`, `Finger1`). An empty ring slot scores 0, so any ring beats it.
2. `Trinket`: the LOWER score of `Trinket0` and `Trinket1`. Same empty-slot rule.
3. `TwoHand` when no two-hander is worn: score of `OneHand` + the HIGHER of `Shield` and `SecondaryHand` (a two-hander replaces both hands).
4. `OneHand` when no one-hander is worn: score of `TwoHand` (0 if none).
5. `Shield` or `SecondaryHand` (Azr's rule): if a two-hander is worn, its score (an off-hand item would replace it); else the HIGHER of `Shield` and `SecondaryHand` (both go in the same slot, so either must beat what is there).
6. Every other case (including `TwoHand` with a two-hander worn, and `OneHand` with a one-hander worn): the score of that pool's own slot key.
Pure function: no side effects, no caching, never errors with a valid table.

### 2.3 Spirit Watch bridge
Spirit Watch exposes the global `SpiritWatch` (table) with: `version` (string), `API` (table, Spirit Watch 1.8.0+), `UI` (its window controller with `Show()` and `SetPage(name)`), `Scan` and `Market`. The API table offers: `DealFor(itemRef)`, `SetPieces(setKey)`, `OpenSet(setKey)`, `Open(itemRef)`, `Invalidate(now)`, `version`.
"The API" below means: the global exists AND its `API` field is a table. Otherwise every bridge function returns its "nothing" value and shows nothing (no placeholder, no error).

1. `TRM:SWDeal(itemRef)` -> deal table or nil.
   - `itemRef`: an item link (that exact variant) or a numeric item ID (Spirit Watch picks its best variant for that ID).
   - nil when the API or its `DealFor` is missing, or `itemRef` is nil.
   - Calls `DealFor(itemRef)` inside a protected call. Returns the result only if the call succeeded, the result is a table, and it has a `price`; else nil.
   - Deal fields (Spirit Watch's, read by TRC): `price` (copper), `usual` (copper or nil), `verdict` (`"BUY"`, `"WAIT"`, `"PRICEY"`), `pct` (signed percent vs the usual price: negative = cheaper), `seller` (name or nil), `days` (whole days the seller has had it on the AH, or nil), `posts`, `forSale`, `cheapest` `{ price, seller, verdict }`, `source`, `scanned`, `key`, `link`, `gain`. For a watched-set piece the table has the set-piece fields instead (next item).
2. `TRM:SWSetPieces(setKey)` -> list, haveCount; or nil.
   - nil when the API or its `SetPieces` is missing.
   - Protected call of `SetPieces(setKey)`; returns (list, have) only if it succeeded and the list is a table; else nil.
   - Piece fields: `id`, `name`, `link`, `key`, `have` (bool), `boe` (bool: bind on equip, from trash), `boss` (boss name or nil), `price`, `usual`, `forSale`, `verdict` (`"BUY"` / `"WAIT"` / `"PRICEY"` / nil), `pct`, `seller`, `sellers` (count), `days`, `posts`, `searched`.
   - The only set key used today is `"kroldok"`.
3. `TRM:SWOpenSet(setKey)` -> boolean. If the API has `OpenSet`: protected call, return true when it did not error, false when it did. Else false. (Spirit Watch ignores the key and opens its set tab.) No caller today.
4. `TRM:SWOpen(itemRef)` -> boolean. If the API has `Open`: protected call with the link or item ID, true when no error, else false. Else false. Spirit Watch opens its window on that item's deal (or an info panel when there is no deal).
5. `TRM:SWDealText(deal)` -> text, r, g, b. Builds one line from a deal or a set piece:
   1. Verdict word and colour: `BUY` -> "BUY" / "COMPRAR", (0.50, 0.88, 0.60); `WAIT` -> "WAIT" / "ESPERAR", (1.00, 0.82, 0.30); `PRICEY` -> "PRICEY" / "CARO", (0.95, 0.52, 0.44). A missing or unknown verdict counts as `WAIT`.
   2. Versus-usual part: only when `pct` reads as a number. Round it to the nearest whole number, halves away from zero (12.4 -> 12, 12.5 -> 13, -12.4 -> -12, -12.5 -> -13, -29 -> -29). Show it with an explicit sign: ", +13% vs usual" / ", +13% do normal" (", -29% vs usual"; zero shows "+0%").
      BUG in the current code (do not reproduce): negative values are rounded one step too far (it subtracts a half and then rounds down), so -29 shows "-30%" and -12.3 shows "-13%". Positive values are correct.
   3. Seller part: only when `seller` is set: " · " + seller name; then, if `days` reads as a number >= 1: ", N day" (N = whole days, rounded down) with "s" when N > 1 / PT ", há N dia" with "s" when N > 1.
   4. Line: "On the AH now: <money> (<verdict><versus>)<seller part>" / "Na AH agora: <money> (<verdict><versus>)<seller part>". `<money>` = `TRM.Money(price)` (money-format spec).
   5. Returns the line and the verdict colour (the whole line takes that colour).
   6. Language: Portuguese when `db.lang` is `"pt"`, else English.
6. `TRM:OpenSpiritWatch()` -> boolean.
   - If the global `SpiritWatch` exists and has its `UI`: show the Spirit Watch window, switch it to its "upgrades" page, return true.
   - Else print one chat line through the add-on's print (4) and return false.

## 3. Inputs (WoW API and events)
None from the game directly. Reads the global `SpiritWatch` (and its `API`, `UI`). Reads `db.lang`. Uses `TRM.Money`, `TRM:Print`. No events, no timers.

## 4. Outputs (frames, texts; EN / PT table)
No frames. All strings below are Azr's (none came from TRM-old) and stay.

| Where | EN | PT | Colour |
|---|---|---|---|
| Deal line | On the AH now: %s (%s%s)%s | Na AH agora: %s (%s%s)%s | verdict colour |
| Versus part | , %+d%% vs usual | , %+d%% do normal | |
| Seller separator | " · " | " · " | |
| Days part | , %d day / , %d days | , há %d dia / , há %d dias | |
| Verdict BUY | BUY | COMPRAR | 0.50, 0.88, 0.60 |
| Verdict WAIT | WAIT | ESPERAR | 1.00, 0.82, 0.30 |
| Verdict PRICEY | PRICEY | CARO | 0.95, 0.52, 0.44 |
| Spirit Watch missing (chat, after the add-on prefix) | the auction house is in the Spirit Watch add-on now (SpiritWatch folder) - turn it on. | a casa de leilões agora fica no add-on Spirit Watch (pasta SpiritWatch) - ative ele. | default chat |
| Row labels (2.1) | game slot names | via Locale EXACT | |

Example (placeholder seller): "On the AH now: 42<silver icon> (BUY, -29% vs usual) · <seller>, 4 days". Seller names are live auction data, never hard-coded; do not put a real player's name in any comment or example.

## 5. Public contract
| Name | Kind | Contract | Used by |
|---|---|---|---|
| `TRM.AH` **[SW]** | table | Module table; its presence (with `Baseline`) is part of Spirit Watch's "is TRC usable" check. | SpiritWatch Ledger.lua (checks `TRM.AH and TRM.AH.Baseline`); TRC Tooltip.lua, QuestSource.lua |
| `TRM.AH.ROWS` **[SW]** | array of `{ pool, label, inv }` | 2.1. | Tooltip.lua (`pool`, `label` for slot names); **SpiritWatch** UI.lua (iterates and reads `row.pool` to know whether a pool is a TRC slot) |
| `TRM.AH.Baseline(pool, equipped)` **[SW]** | function (dot call) -> number | 2.2. | Tooltip.lua (best gain); QuestSource.lua (quest upgrades); **SpiritWatch** Market.lua (`gain = item.score - Baseline(pool, eq)`, `worn = Baseline(...)`), Ledger.lua (presence check) |
| `TRM:SWDeal(itemRef)` | method -> deal or nil | 2.3.1. | Tooltip.lua (link); UI/Tabs/Wishlist.lua (item ID: row price, and the "on the AH" source group) |
| `TRM:SWSetPieces(setKey)` | method -> list, have or nil | 2.3.2. | UI/Tabs/Dungeons.lua (`"kroldok"`: reads `id`, `have`, `boe`, `price`, `verdict`, then `SWDealText`) |
| `TRM:SWOpenSet(setKey)` | method -> boolean | 2.3.3. | no caller today |
| `TRM:SWOpen(itemRef)` | method -> boolean | 2.3.4. | UI/Tabs/Wishlist.lua (row click with item ID) |
| `TRM:SWDealText(deal)` | method -> text, r, g, b | 2.3.5. | Tooltip.lua; UI/Tabs/Dungeons.lua (set pieces with a verdict) |
| `TRM:OpenSpiritWatch()` | method -> boolean | 2.3.6. | Core.lua (`/trm ahscan`: then starts `SpiritWatch.Scan:Start(force)`), UI/Book.lua (2 places: the old "ah" tab redirects here), UI/Guide.lua |
| `TRM.loadedFiles["AH.lua"] = true` | flag | Missing-files check (shared with money-format). | Core.lua |

Spirit Watch API consumed (owned by SpiritWatch/UI.lua and Core.lua): `SpiritWatch.API.DealFor`, `.SetPieces`, `.OpenSet`, `.Open`; `SpiritWatch.UI:Show()`, `:SetPage("upgrades")`. Spirit Watch reads TRC through `_G.TrollRegenCompanion`.

## 6. Saved data
Reads `db.lang` only. Writes nothing. (Spirit Watch's own saved data is not touched.)

## 7. Edge cases and guards
1. Spirit Watch not loaded, too old (no `API`), or missing one API function: the bridge returns nil / false and shows nothing.
2. Any error inside Spirit Watch's API is contained by a protected call.
3. A deal without `price` is treated as no deal.
4. `pct` not a number: no versus part. `days` missing or below 1: no days part.
5. Baseline with an empty snapshot table: every rule returns 0 (everything is an upgrade). The snapshot must be a table (callers always pass one).
6. Baseline with a pool that is not in the rows: rule 6 reads that key and returns its score or 0.

## 8. Notes for the rewrite
Must not change (Spirit Watch depends on them, or other TRC files do):
1. `TRM.AH`, `TRM.AH.ROWS` with field `pool` and the 17 pool names, `TRM.AH.Baseline(pool, equipped)` as a dot call returning a number, and the six baseline rules.
2. Bridge method names and returns (TRC callers; rename together if needed).
3. The Spirit Watch API names it calls (they are Spirit Watch's contract).
Safe to change: internal layout, how the verdict table is stored, the order of checks inside the bridge (same results).
Cannot be "rewritten differently" in substance: the row list is game facts (slot names, inventory slot numbers, paper-doll order) and the ring / trinket "weaker of two" and two-hand vs one-hand + off-hand rules have one natural expression; the rewrite will necessarily look alike. That is fine: they are rules, not creative code.
Open question: drop `TRM:SWOpenSet` (no caller) and the unused `inv` field?
