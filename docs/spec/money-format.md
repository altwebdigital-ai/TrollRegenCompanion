# Money text (`TRM.Money`) — behaviour spec
Replaces: `AH.lua` lines 14-30 (the coin-icon table and the formatter). Status: the 4-line coin-icon table is an exact copy from the add-on OneForAll (`OneForAll/QoL.lua` 167-170, same table name and offsets); the formatting rule around it is Azr's (1.8.6). The same copied table is in `SpiritWatch/Core.lua` around line 129 (`SW.Money`) and needs the same fix in Spirit Watch's own session.

## 1. Purpose
Turn an amount of copper into the short money text the add-on shows everywhere: the number, then its coin icon, only the largest useful coins, no zero parts.

## 2. Behaviour
Input: an amount in copper (number) or nothing.
1. Missing amount counts as 0. The amount is rounded DOWN to a whole number of copper (current behaviour; see 8 for negatives).
2. Split: gold = amount / 10000 (whole part); silver = (amount / 100, whole part) modulo 100; copper = amount modulo 100.
3. If gold > 0: show gold; then, only if silver > 0, a space and the silver. Copper is NEVER shown next to gold.
4. Else if silver > 0: show silver; then, only if copper > 0, a space and the copper.
5. Else: show copper, even when it is 0 ("0" + copper icon).
6. Each part = the number in plain digits (no thousands separator, no leading zeros, no colour codes), immediately followed (no space) by that coin's icon. Parts are separated by exactly one space.
7. Coin icon = the game's own coin textures `Interface\MoneyFrame\UI-GoldIcon`, `...\UI-SilverIcon`, `...\UI-CopperIcon`, inline in the text, sized to the line's font height, nudged 2 px to the right of the number.

Examples (G, S, C = the coin icons):
| copper | text |
|---|---|
| nil or 0 | 0C |
| 7 | 7C |
| 100 | 1S |
| 4205 | 42S 5C |
| 4200 | 42S |
| 10000 | 1G |
| 10099 | 1G (copper dropped, silver 0 not shown) |
| 123456 | 12G 34S (56 copper dropped) |
| 12345678 | 1234G 56S |
| 99.9 | 99C (rounded down) |

## 3. Inputs (WoW API and events)
None today (pure string building with inline texture markup). See 8 for the recommended game API.

## 4. Outputs (frames, texts; EN / PT table)
A string. No words, so nothing to translate; the same output in EN and PT.

## 5. Public contract
| Name | Kind | Contract | Used by |
|---|---|---|---|
| `TRM.Money(copper)` | function (dot call) -> string | Section 2. Never errors for a number or nil. | Tooltip.lua (vendor sell price and stack total); AH.lua (`TRM:SWDealText`, the deal price); QoL.lua and QoL2.lua (their money helper: uses `TRM.Money` when present, else plain "<copper>c"; repair cost, junk total, etc.); UI/Tabs/Dungeons.lua (set-piece price when there is no verdict); UI/Tabs/Farm.lua (session money "+/-" and per hour, always passes the absolute value); UI/Tabs/Wishlist.lua (deal or scan price) |

Spirit Watch does NOT call `TRM.Money`; it has its own `SW.Money` (same copied table, slightly different rules: nil shows a grey "?", amounts are rounded to the nearest copper instead of down).

## 6. Saved data
None.

## 7. Edge cases and guards
1. nil -> "0" copper.
2. Fractions are rounded down (Farm.lua's per-hour figure is fractional).
3. Negative amounts are NOT supported by the current rule (it gives wrong parts, e.g. -150 copper shows as "98S 50C"). No caller passes a negative today (Farm.lua formats the absolute value and adds its own sign).
4. Very large amounts: no thousands separator ("1234567G").
5. Secret values: callers only pass plain numbers (sell price checked with the add-on's secret-safe number test).

## 8. Notes for the rewrite
Must not change: the name `TRM.Money`, the dot call, nil = 0, the visible result in section 2 (largest coins only, no zero parts, copper dropped next to gold, number then icon, one space between parts).

Recommended fresh implementation (do not recreate the copied 3-entry icon table):
1. Preferred: let the game draw the coins. On this client the game's coin-text function is available as `C_CurrencyInfo.GetCoinTextureString(amount, fontHeight)` (the WoW Forever folder of the installed add-on WhatsTraining calls it with no guard; Questie and RXPGuides use it with a fallback to the older global `GetCoinTextureString`). Neither TRC nor Spirit Watch uses it today. Steps:
   1. trim the amount first so the game shows only the wanted coins: if gold > 0, drop the copper (amount = gold x 10000 + silver x 100); otherwise keep it;
   2. pick the function: `C_CurrencyInfo.GetCoinTextureString` if it is a function, else the global `GetCoinTextureString` if it is a function;
   3. call it in a protected call with the trimmed amount and a font height of 0 (0 = follow the text size, as today); if it fails or returns something that is not a non-empty string, use the fallback in 2.
   4. The game's function already omits zero coins and puts one space between parts, so the visible result matches section 2. Check in game: (a) whether it inserts a thousands separator in large gold amounts (acceptable, but note it in the changelog), (b) the icon offset (the game uses its own small offset; acceptable).
2. Fallback (and acceptable as the only implementation): build each part as the number followed by an inline texture tag for the game's coin texture. Write it fresh, for example from the game's own global format strings for coin amounts (`GOLD_AMOUNT_TEXTURE`, `SILVER_AMOUNT_TEXTURE`, `COPPER_AMOUNT_TEXTURE`, which take the number and the icon size) when they exist, or with the add-on's own tag using different size / offset arguments (for example a fixed 12 x 12 icon with a 1 px offset). Any of these gives "number then coin icon".
3. Do not add colour codes (the old TRM-old formatter used coloured "g/s/c" letters; the current look is icons).
4. Optional improvement (owner decision): accept negative amounts by formatting the absolute value with a leading "-".

Spirit Watch: `SpiritWatch/Core.lua` (the coin-icon table and `SW.Money`, around lines 125-145) has the same copied table. It must be replaced the same way in a Spirit Watch session (keep its own nil -> grey "?" and round-to-nearest rules). TRC cannot edit it.
