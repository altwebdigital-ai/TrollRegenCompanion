# Item tooltip lines and bag upgrade alert — behaviour spec
Replaces: `Tooltip.lua` lines 1-268 (whole file). Status: inherited from TRM-old additions (`TrollRegenMeter-old/Tooltip.lua`: the gear-entry cache, the best-gain rule, `ItemUpgradeFor`, the regen / upgrade lines, the bag check and `InitTooltip` match lines 18-61, 140-146, 216-264). Azr's additions: the bounded cache and memory hooks, pools as third return value, Portuguese, the pre-BiS rank line, the item level and vendor price lines, the Tank / Regen, worth-it, quest, reputation and Spirit Watch deal sections, the shared header.

## 1. Purpose
1. Add the add-on's lines to the game's item tooltips: how much regen an item gives, whether it beats what the player wears in that slot, plus hosted sections from other modules (tank comparison, worth-it analysis, quest / reputation source, a live auction deal from Spirit Watch) and two quality-of-life lines (item level, vendor price).
2. Offer one shared function, `TRM.ItemUpgradeFor(link)`, that answers "how much better than my worn gear is this item?" for any part of TRC and for Spirit Watch.
3. Print one chat line when a Spirit / HP5 upgrade lands in the player's bags.

## 2. Behaviour

### 2.1 Gear entry for a link (shared cache)
A "gear entry" is the add-on's description of an item as warrior Spirit / HP5 gear: the item table and its slot pools, produced by the gear database.
1. Input: an item link or any string containing `item:<id>` (callers also pass the bare form `item:12345`).
2. Look the link up in a per-session cache keyed by the exact string (each random-suffix variant is its own key). A cached answer is either the entry or a definitive "not regen gear".
3. Not cached:
   1. Before evaluating, if the cache has already received 400 evaluations since it was last emptied, empty it completely and restart the count. (The count goes up on every evaluation attempt, including attempts that end "not ready".)
   2. Ask the item scanner to evaluate the link (`TRM.Scanner.EvaluateLink(link)`): it returns the item's stat record, or nothing plus a reason.
   3. No record: if the reason is "not ready" (the client hasn't sent the item data yet), answer "no" WITHOUT caching (it will be asked again later); any other reason: cache "not regen gear" and answer "no".
   4. Record: build the item with the gear database (`TRM:MakeItem(nil, record, link)`), which returns the item table and its pool list, or nothing plus "not ready", or nothing (not usable by a warrior / filtered by the leather or mail cap). Same rule: "not ready" is not cached, anything else caches "not regen gear".
   5. Success: cache and return { item, pools }.
4. The cache table is exposed as `TRM.tooltipCache`; `TRM:InvalidateScores()` (Gear.lua) empties it after any weight change. It is also registered in the memory-cache registry under the name "Tooltip items" (getter returns the table; clearer empties it and resets the count) so the memory report and the Optimize command can count and empty it.

### 2.2 What you wear (equipped cache)
1. The comparison uses the add-on's equipped-gear snapshot, `TRM.equippedCache`. If it is empty, fill it with `TRM:EquippedSpirit()` (Gear.lua).
2. Shape: a table keyed by the add-on's slot keys (`Head`, `Neck`, `Shoulder`, `Back`, `Chest`, `Wrist`, `Hands`, `Waist`, `Legs`, `Feet`, `Finger0`, `Finger1`, `Trinket0`, `Trinket1`, `OneHand`, `TwoHand`, `SecondaryHand`, `Shield`, `Ranged`), each `{ link = worn link or nil, spi = number, score = number }`. The main-hand item is put under `TwoHand` if it is a two-hander, else under `OneHand`; the off-hand item under `Shield` if it is a shield, else under `SecondaryHand`.
3. It is cleared (set to nil) by others: a gear change (`TRM:MarkGearDirty`), any weight change (`TRM:InvalidateScores`), the Optimize command. Spirit Watch and Dungeons.lua also fill it the same way when empty.

### 2.3 Best gain over worn gear
For a gear entry:
1. For each pool of the item (a two-hand weapon has one pool; a one-hand weapon that can go in either hand has `OneHand` and `SecondaryHand`; rings `Finger`; trinkets `Trinket`; etc.), gain = item score - the worn baseline for that pool (`TRM.AH.Baseline(pool, equipped)`, see the ah-baseline spec).
2. The result is the LARGEST gain across the pools, and the pool that gave it (first pool wins a tie). Gains can be negative.
3. With no pools (cannot happen for a valid entry) the gain is 0 and the pool is nothing.

### 2.4 `TRM.ItemUpgradeFor(link)` (public)
1. Called with a plain dot (no self): `TRM.ItemUpgradeFor(link)`.
2. Not regen gear, or item data not ready yet: returns a single `nil`.
3. Otherwise returns three values: `gain` (number, best gain from 2.3, may be zero or negative), `item` (the gear entry's item table, the SAME table as cached: callers must not modify it), `pools` (the item's pool list, an array of pool names).
4. It applies NO level filter and NO weapon/armor type filter; callers decide (most call `TRM:ItemTypeAllowed(item)` and compare `item.level`).
5. It does not catch errors; every caller wraps it in a protected call.
6. Item fields callers read (owned by Gear.lua `MakeItem`): `id`, `name`, `link`, `quality`, `level` (required level, or an estimate), `estimated` (true when the level is an estimate), `iLevel`, `reqLevel`, `bind` (0-4), `bindText`, `icon`, `equipLoc`, `classID`, `subclassID`, `armorType`, `twoHand`, `score`, stats `spi`, `hp5`, `sta`, `str`, `agi`, `armor`, `hit`, `crit`, `def`, `hitPct`, `critPct`, `dps`, `ap`, `dodgePct`, `parryPct`, `blockPct`, `blockValue` (missing stats read as 0).

### 2.5 Tooltip hook
1. At init (`TRM:InitTooltip()`), if the client has the tooltip data processor with "add post call" and the item tooltip data type, register a post-call for item tooltips. The handler runs inside a protected call: any error is swallowed silently (a tooltip must never break).
2. Without that API, no tooltip lines are added at all (no legacy fallback).
3. The handler acts only on the game's main tooltip and on the item-link (chat link) tooltip; never on comparison / shopping tooltips or other add-ons' tooltips.
4. It does nothing until the add-on is ready (`TRM.ready`) and has its settings (`TRM.db`).
5. Get the item link from the tooltip (protected). Stop if the call failed, the link is not a string, or the link is a secret value.

### 2.6 Lines added, in order
Lines are appended under the game's own lines.

A. Directly under the game's lines (no header):
1. Pre-BiS rank (no setting; always when known): if the tank pre-BiS module has a guide entry for the item ID (`TRM.TankBis:GuideEntry(id)` with `RankName` available), one line: "Pre-BiS rank: " + the rank name (`TRM.TankBis:RankName(rank)`), plus " (offensive)" when the entry is flagged offensive. Colour grey (0.6, 0.6, 0.6). It names no site and no person.
2. Item level (QoL setting `itemLevel`, read through `TRM.QoL.Get`): if item info is available and the item level is a real number > 0 and the item has an equip location that is a non-empty string other than "non-equip, ignore": "Item level N", gold (1, 0.82, 0).
3. Vendor price (QoL setting `vendorPrice`): only when the game's merchant window is NOT shown (the game prints its own price there) and the sell price is a real number > 0: "Sell price: <money>", white. If the tooltip's owner frame has a numeric `count` above 1 (a stack in a bag slot), append "  (stack of N: <money for N>)". Money text is `TRM.Money` (money-format spec).

B. The add-on section. Before the first line of any part below, add a header ONCE: an empty line, then "Troll Warrior Companion" in the add-on green (0.25, 0.88, 0.54). Parts that add nothing add no header. Other modules receive a "header" callback so they can add it lazily too.

4. Regen and upgrade (`db.tipUpgrade` not `false`): only if the link has a gear entry (2.1) AND its weapon / armor type is switched on (`TRM:ItemTypeAllowed(item)`).
   1. Regen line, grey (0.8, 0.8, 0.8): the item's Spirit, HP5, and the in-combat hp/s they give. hp/s = Spirit x (per-Spirit in-combat regen rate) + HP5 / 5. The per-Spirit rate is the regen model's `hpsPerSpiritCombat` evaluated at 100 Spirit and 0 HP5 (`TRM:Model(100, 0)`), that is: (0.758 per Spirit past 50 Spirit) x the add-on's level calibration factor x the Troll Regeneration bonus (default 1.2) x the in-combat fraction (default 0.2) / 2.02 s per tick. For a non-Troll the bonus is 1 and the in-combat fraction is 0, so only HP5 counts. Coefficients: game measurements credited to the WoWSims Forever team (github.com/wowsims/forever PR #655) (regen-model spec). Numbers: Spirit and HP5 as whole numbers, hp/s with two decimals.
   2. Upgrade line: best gain and pool (2.3). If gain > 0.05: the upgrade text with "+gain" (no decimals) and the slot name, green (0.3, 1, 0.4). Else: the "no upgrade" text with the gain (no decimals, may show 0 or a negative number), grey (0.6, 0.6, 0.6).
   3. If the item's level is above the player's level: the level line with the level, prefixed with "~" when the level is an estimate; red (1, 0.4, 0.4).
5. Tank / Regen vs what you wear (`db.tipSpecs` not `false`, module `TRM.SpecCompare` present): `TRM.SpecCompare:AddLines(tooltip, link, header)`.
6. Worth it? (`db.tipSmart` not `false`, module `TRM.Smart` present): `TRM.Smart:AddLines(tooltip, link, header)`.
7. Quest reward (`db.tipQuest` not `false`, `TRM.Quest` present and `TRM.Quest:Available()`): quests = `TRM.Quest:ForItem(itemID)`. If there is at least one:
   1. "Quest reward: <first quest's name>", gold (1, 0.82, 0);
   2. if `TRM.Quest.Where(first)` gives a place: "Zone: <place>", grey 0.8, wrapping;
   3. if there are 2 quests: "+1 more quest rewards it"; if 3 or more: "+N more quests reward it" with N = count - 1; grey 0.6.
8. Reputation (`db.tipQuest` not `false`, `TRM.Rep` present and `TRM.Rep:Available()`): entry = `TRM.Rep:ForItem(itemID)`. If found, `TRM.Rep.Lines(entry)` gives (need text, vendor text, met flag):
   1. "Reputation: <need>", wrapping; green (0.5, 0.88, 0.6) when the player already has it, else gold (1, 0.82, 0);
   2. if there is a vendor text: "Sold by <vendor>", grey 0.8, wrapping.
9. Spirit Watch deal (`db.tipAH` not `false`, `TRM:SWDeal` present): deal = `TRM:SWDeal(link)` (exact variant). If there is one: one wrapping line from `TRM:SWDealText(deal)` in the colour it returns (ah-baseline spec).

C. If anything was added (A or B), call the tooltip's show again so it resizes.

### 2.7 Slot names in the upgrade texts
1. EN: the pool's label from `TRM.AH.ROWS`, lower-cased: head, neck, shoulder, back, chest, wrist, hands, waist, legs, feet, rings, trinkets, one-hand, two-hand, off hand, shield, ranged. Unknown pool: the pool name lower-cased; no pool: empty.
2. PT (written to sit inside a sentence): Head cabeça, Neck pescoço, Shoulder ombros, Back costas, Chest peito, Wrist pulsos, Hands mãos, Waist cintura, Legs pernas, Feet pés, Finger anéis, Trinket berloques, OneHand arma de uma mão, TwoHand arma de duas mãos, SecondaryHand mão secundária, Shield escudo, Ranged arma à distância. Unknown pool: EN rule.

### 2.8 Bag check (new upgrades in your bags)
1. Schedule:
   1. one check 5 s after `TRM:InitTooltip()` (login);
   2. on every `BAG_UPDATE_DELAYED`: if a check is already pending, ignore the event; else schedule one check 1.5 s later. So bursts of bag events give one check, at most one pending at a time.
   3. Each check runs through the error-isolating wrapper with the label "bag alert" (an error prints once per session: "error in bag alert: ...").
2. A check:
   1. clears the pending mark;
   2. if the add-on is not ready OR `db.chatAlert` is `false`: mark "seeded" and stop (nothing is recorded as seen);
   3. if the container API (`C_Container` number of slots and item link per slot) is missing: stop (not seeded);
   4. scan bags 0 to 4 (backpack and the four bag slots), every slot. For each link not yet in the session's "seen" set:
      - gear entry (2.1). If there is one: mark the link seen; if the check is not the first ("seeded") AND the item's level <= the player's level AND its type is switched on: compute the best gain (2.3); if gain > 0.05 print one chat line through the add-on's print (prefix "Troll Warrior Companion:" in green) naming the item link, "+gain" (no decimals, in green 3fe08a) and the slot name (2.7);
      - definitively not regen gear (cached "no"): mark seen;
      - not ready yet: leave unseen, it is tried again at the next check;
   5. mark "seeded".
3. So the first check after login records everything already in the bags silently; later checks announce only links not seen before. The seen set is per session (not saved) and keyed by the exact link: the same item variant is announced at most once per session, even if it leaves and comes back.

### 2.9 Init
`TRM:InitTooltip()` (called once by Core.lua at login through `TRM:Safe("item tooltips", ...)`): register the tooltip post-call (2.5), create a hidden event frame for `BAG_UPDATE_DELAYED` (2.8), schedule the first bag check in 5 s.

## 3. Inputs (WoW API and events)
- Tooltip data processor: add post-call for the item data type; tooltip `GetItem` (name, link), `GetOwner`, `AddLine`, `Show`; the game's main tooltip and item-link tooltip globals.
- `issecretvalue` (when present) on the link.
- Item info through the add-on's wrapper `TRM.API.GetItemInfo` (name, item level, equip location, sell price), protected.
- The merchant window's shown state.
- `UnitLevel("player")`.
- `C_Container` number of slots and item link per slot.
- Event `BAG_UPDATE_DELAYED`. Timers: 1.5 s and 5 s one-shot.
- From other modules: `TRM.Scanner.EvaluateLink`, `TRM:MakeItem`, `TRM:EquippedSpirit`, `TRM.AH.Baseline`, `TRM.AH.ROWS`, `TRM:ItemTypeAllowed`, `TRM:Model`, `TRM.QoL.Get`, `TRM.TankBis`, `TRM.SpecCompare`, `TRM.Smart`, `TRM.Quest`, `TRM.Rep`, `TRM:SWDeal`, `TRM:SWDealText`, `TRM.Money`, `TRM.IsNumber`, `TRM:Print`, `TRM:Safe`.

## 4. Outputs (frames, texts; EN / PT table)
One hidden event frame. Tooltip lines and chat lines below. `%d` whole number, `%.2f` two decimals, `%.0f` no decimals, `%s` text.

| Where | EN | PT | Colour | Note |
|---|---|---|---|---|
| Header | Troll Warrior Companion | same | 0.25, 0.88, 0.54 | after an empty line |
| Regen line | Regen in combat: %.2f hp/s (Spirit %d, HP5 %d) | Regeneração em combate: %.2f hp/s (Espírito %d, HP5 %d) | 0.8 grey | (new wording; replaces inherited text) |
| Upgrade | Better than your %s: +%.0f score | Melhor que o item de %s: +%.0f de pontuação | 0.3, 1, 0.4 | (new wording; replaces inherited text); %s = slot name 2.7 |
| No upgrade | Not an upgrade: %.0f score against your current gear | Não é melhoria: %.0f de pontuação contra o seu equipamento atual | 0.6 grey | (new wording; replaces inherited text) |
| Level | Needs level %s%d | Requer nível %s%d | 1, 0.4, 0.4 | (new wording; replaces inherited text); %s is "~" or empty |
| Bag chat line | %s in your bags is a regen upgrade: +%.0f score (%s) | %s nas suas bolsas é uma melhoria de regeneração: +%.0f de pontuação (%s) | "+N score" part in 3fe08a | (new wording; replaces inherited text); first %s = item link, last = slot name |
| Pre-BiS rank | Pre-BiS rank: <rank> | Classificação pré-BiS: <rank> | 0.6 grey | Azr's |
| Pre-BiS suffix | " (offensive)" | " (ofensiva)" | | Azr's |
| Item level | Item level %d | Nível do item %d | 1, 0.82, 0 | Azr's |
| Vendor price | Sell price: <money> | Preço de venda: <money> | white | Azr's |
| Stack suffix | "  (stack of %d: %s)" | "  (pilha de %d: %s)" | | Azr's |
| Quest | Quest reward: %s | Recompensa da missão: %s | 1, 0.82, 0 | Azr's |
| Zone | Zone: <place> | Zona: <place> | 0.8 grey | Azr's |
| More quests (2) | +1 more quest rewards it | +1 outra missão dá o item | 0.6 grey | Azr's |
| More quests (3+) | +%d more quests reward it | +%d outras missões dão o item | 0.6 grey | Azr's |
| Reputation | Reputation: <need> | Reputação: <need> | met 0.5, 0.88, 0.6 / else 1, 0.82, 0 | Azr's |
| Vendor | Sold by <vendor> | Vendido por <vendor> | 0.8 grey | Azr's |
| AH deal | from `TRM:SWDealText` | | verdict colour | ah-baseline spec |
| Memory report cache name | Tooltip items | (not translated today) | | internal label |
| Error label | bag alert / item tooltips | (not translated) | | shown in "error in <label>:" once |

The old file also had unused "N min ago / N h ago / N days ago" helper texts; nothing calls them. Do not rebuild them.

## 5. Public contract
| Name | Kind | Contract | Used by |
|---|---|---|---|
| `TRM.ItemUpgradeFor(link)` **[SW]** | function (dot call) | 2.4: `nil`, or `gain, item, pools`. | Craft.lua (2 places, with `"item:<id>"` strings: reads gain, item, pools; `item.level`, `item.score`, and passes `item` to `TRM:ItemTypeAllowed`), UI/Tabs/Dungeons.lua (gain, item), UI/Tabs/Farm.lua (gain, item); **SpiritWatch** Ledger.lua (wishlist rows: `gain`, `item`; reads `item.bind`), UI.lua twice (item list click and `API.Open`: `gain`, `item`; the deal panel then reads `item.equipLoc`, `item.level`, `item.quality`, `item.spi`, `item.hp5`). All callers use a protected call. |
| `TRM.tooltipCache` | table | The link cache (2.1). Others only empty it. | Gear.lua (`InvalidateScores` empties it) |
| `TRM.equippedCache` **[SW]** | table or nil | Shared equipped snapshot (2.2). Filled lazily; nil means stale. | Gear.lua, Optimize.lua (clear); Dungeons.lua (fill/read); **SpiritWatch** Market.lua and UI.lua (fill with `TRM:EquippedSpirit()` when nil, then read) |
| `TRM:InitTooltip()` | function | 2.9. Call once. | Core.lua (login) |
| `TRM.memCaches["Tooltip items"]` | `{ getter, clearer }` | Registry entry for the memory report / Optimize. | Optimize.lua (`TRM.ClearCaches`, memory report) |
| `TRM.loadedFiles["Tooltip.lua"] = true` | flag | Missing-files check. | Core.lua |
| Header callback passed to `SpecCompare:AddLines` and `Smart:AddLines` | function, no args | Calling it adds the shared header once per tooltip. | SpecCompare.lua, Smart.lua |

Names this file reads from other modules are listed in section 3.

## 6. Saved data
Reads only (no writes):
- `db.tipUpgrade`, `db.tipSpecs`, `db.tipSmart`, `db.tipQuest`, `db.tipAH`: booleans; only the value `false` turns a part off (missing = on).
- `db.chatAlert`: boolean; only `false` turns the bag check off.
- `db.qol.itemLevel`, `db.qol.vendorPrice` through `TRM.QoL.Get` (QoL defaults when missing).
- `db.lang` (`"pt"` = Portuguese, anything else English).
Nothing is saved: the link cache, the seen set and the equipped snapshot are per session.

## 7. Edge cases and guards
1. Item data not cached by the client: no line this time and no negative caching; the next hover (or next bag check) tries again.
2. Secret link (combat-protected value): handler returns at once.
3. Any error in the tooltip handler is swallowed (protected call); errors in the bag check are reported once per session via the wrapper.
4. Tooltips other than the main and item-link ones are ignored (no double lines on comparison tooltips).
5. Numbers from item info are checked with the add-on's secret-safe number test before comparing.
6. Owner `count` (stack size) is read protected and only used when it is a real number above 1.
7. The cache is bounded: at 400 evaluations it is emptied wholesale (not least-recently-used).
8. Cached gear entries keep the score computed at cache time; weight changes empty the cache. Changing the leather / mail level caps or `char.gear` settings does NOT empty it (stale until the next weight change, the 400 limit, or /reload). Type switches are safe because the type check runs live.
9. Equipped snapshot: if another file forgot to clear it after a gear swap, gains would be stale; Gear.lua clears it on equipment changes.
10. Bag check when the alert is off: nothing is recorded as seen, so turning the alert on later announces upgrades already sitting in the bags at the next bag event.
11. Bag check: an item not ready during the silent first pass may be announced later even though it was there at login.
12. Bag check covers bags 0-4 only (not bank, not keyring, not a reagent bag).
13. Non-Troll characters: the in-combat Spirit regen is 0, so the regen line shows HP5 / 5 only.
14. The bag check runs in combat too (it only reads containers and prints).

## 8. Notes for the rewrite
Must not change:
1. `TRM.ItemUpgradeFor` name, dot-call form and return shape (`nil` | `gain, item, pools`), and that `item` is the gear database's item table with the fields in 2.4 (Spirit Watch depends on it; SpiritWatch calls it in 3 places).
2. `TRM.equippedCache` name, shape and the "nil = stale, fill with `TRM:EquippedSpirit()`" rule (Spirit Watch fills and reads it).
3. `TRM.tooltipCache` (or update Gear.lua's `InvalidateScores` together).
4. The gain threshold 0.05 for "is an upgrade", the "largest gain over the item's pools" rule, and that `ItemUpgradeFor` applies no level / type filter.
5. Setting keys read (section 6) and their "only false turns off" meaning.
6. The order of the tooltip parts and the lazy shared header.

Safe to change:
1. Cache structure and size policy (an LRU or a higher limit is fine), as long as "not ready" is never cached.
2. The bag-check scheduling details (1.5 s coalescing, 5 s first pass) may be tuned; keep "silent first pass" and "once per link per session".
3. All inherited strings (section 4 marks them) must get the new wording.

Open questions:
1. Should the after-change refresh of the Options pages also empty the link cache (cap changes)? See options-blocks spec.
2. Should the bag check seed silently when the alert is turned on (to avoid announcing old bag items)?
