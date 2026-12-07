# Regen model — behaviour spec
Replaces: Core.lua 215-410 (Spirit reading, HP5 reading, the regen model, Bloodrage window, current regen, Spirit needed for a goal, the Spirit rate report) and Core.lua 803-828 (Bloodrage cast detection). Uses the coefficient table and the per-tick Spirit function in Data/Guide.lua (see data-guide.md).
Status: inherited from Troll Regen Meter (all of it). TRM-old additions: none in logic. Azr's own: gear HP5 re-read every 10 s and via the gear module's link reader; the level calibration factor; HP5 counted in the Spirit goal; PT strings.

## 1. Purpose
Turn the player's Spirit and HP5 into health-regeneration rates (per tick, per second, per minute; in and out of combat), the value of one extra Spirit point, and the Spirit needed to reach the guide's in-combat goal. Every regen number in the add-on (floating window, Companion tabs, tooltips, Spirit Watch's upgrade lines) comes from here.

## 2. Behaviour

### 2.1 Facts used (credited)
All coefficients are warrior regen measurements from combat logs by the WoWSims Forever team (github.com/wowsims/forever, pull request #655), as recorded in the add-on's data file. Values (field names of `TRM.Guide.Formula`):
| Fact | Field | Value |
|---|---|---|
| Regen tick length | tickSeconds | 2.02 s |
| Spirit up to which the low slope applies | firstSpirit | 50 |
| Health per tick per Spirit, first 50 Spirit | firstCoef | 0.9476 |
| Health per tick per Spirit past 50 | spiritCoef | 0.758 |
| Flat part of the tick past 50 Spirit | flatPerTick | 9.48 |
| Troll racial multiplier (default) | trollBonus | 1.2 |
| Share of Troll Spirit regen that continues in combat (default) | combatFraction | 0.2 |
| Bloodrage turns Spirit regen off for | bloodrageSeconds | 10 s |
| Guide goal: in-combat regen per minute as share of max health | targetPctPerMin | 0.25 (public guide data) |
HP5 rule: an HP5 point restores HP5 / 5 health per second, in and out of combat.
The live multipliers are the account settings `trollBonus` and `combatFraction` (defaults 1.2 and 0.2, changeable with /trc set and in Options). The Formula copies of those two are not read.

### 2.2 Spirit per tick (before the Troll bonus)
`TRM.SpiritTick(S)` (defined in Data/Guide.lua): nil counts as 0.
- If S <= 50: tick = 0.9476 x S
- If S > 50: tick = 9.48 + 0.758 x S
(The two pieces meet at S = 50: 47.38.)

### 2.3 Reading Spirit: `TRM:GetSpirit()`
1. Reads the player's Spirit stat (stat index 5) through a protected call. The game returns base, effective, bonus, malus.
2. If the call worked and effective, base and bonus (missing bonus counts as 0) are usable numbers (core-foundation 2.5), the four values are remembered.
3. Always returns the last remembered values in this order: effective Spirit, base Spirit, positive bonus, negative bonus. Before the first good read all four are 0.
4. So in combat, when the client protects stats, the last out-of-combat reading keeps being used.

### 2.4 Reading HP5: `TRM:GetHP5()`
Returns three numbers: total HP5, gear HP5, buff HP5.
1. Gear part.
   - Re-read when there is no cached value, or the cached value is older than 10 seconds, provided a reader exists. Otherwise the cached value is used.
   - Re-read = sum over equipped inventory slots 1 to 18 of the item's HP5. Preferred reader: the gear module's `TRM:LinkStats(link)` (its `hp5` field also counts "Equip: Restores N health per 5 sec." lines). Fallback: `TRM.API.GetItemStats(link)` and its health-regen entries (the first present of the short health-regen key, the short health-regeneration key, the long health-regen key; else 0).
   - Equipment change and level up clear the cache (core-events-and-slash.md).
2. Buff part.
   - Re-read only when auras are readable (out of combat, core-foundation 2.4) AND either the buff part was never read or the buff module marked auras changed (it sets `TRM.buffHP5Dirty` to true; reading clears it).
   - Re-read = sum over the player's helpful auras (index 1..40, stop at first empty) of a fixed HP5 by spell ID: 3219 -> 2, 3222 -> 6, 3223 -> 12, 24361 -> 20 (the four Troll's Blood elixir buffs; game facts, also in wowsims db.json consumables).
   - The result is kept in `TRM.buffHP5Cache` (QoL.lua reads it directly). In combat the last value is used.
3. Total = gear + buff.

### 2.5 The model: `TRM:Model(spirit, hp5, raw)`
Inputs: `spirit` (default: current effective Spirit from GetSpirit), `hp5` (default 0, NOT the current HP5), `raw` (truthy = skip calibration). Settings come from `TRM.db`, or from the built-in defaults if settings are not loaded yet.
Definitions:
- B (bonus) = trollBonus setting if the character is a Troll, else 1.
- C (combat fraction) = combatFraction setting if Troll, else 0.
- K (calibration) = 1 when `raw` is truthy or the calibration function is missing; else the first value returned by `TRM:RegenFactor()` (Smart.lua: the player's measured resting ticks at this level divided by the formula, clamped 0.3-1.5, or 1 with fewer than 15 measured ticks).
- T = 2.02 (tick length). S = spirit. H = hp5.
Output table fields (all numbers; rates are health per second unless noted):
| Field | Formula |
|---|---|
| spirit | S |
| hp5 | H |
| baseTick | SpiritTick(S) x K (health per tick, warrior, no Troll bonus) |
| oocTick | baseTick x B |
| combatTick | oocTick x C |
| oocSpiritHPS | oocTick / T |
| combatSpiritHPS | combatTick / T |
| hp5PerSec | H / 5 |
| oocHPS | oocSpiritHPS + hp5PerSec |
| combatHPS | combatSpiritHPS + hp5PerSec |
| oocPerMin | oocHPS x 60 |
| combatPerMin | combatHPS x 60 |
| calibration | K |
| hpsPerSpiritCombat | slope x B x C / T, where slope = (0.9476 if S < 50, else 0.758) x K |
| hpsPerSpiritOOC | slope x B / T |
Note the slope uses "S < 50" while the tick uses "S <= 50"; at exactly 50 Spirit the marginal value is the past-50 slope.
Worked example (Troll, defaults, K = 1, H = 0): S = 200 gives baseTick 161.08, oocTick 193.30, combatTick 38.66, oocHPS 95.69, combatHPS 19.14, hpsPerSpiritCombat 0.0901, hpsPerSpiritOOC 0.4503. S = 40 gives baseTick 37.90, combatHPS 4.50. Non-Troll: combat values are just H / 5.

### 2.6 Bloodrage
1. Detection (the buff cannot be read in combat, so the cast is watched): on a successful spell cast by the player, if the spell ID is usable (not secret) and is 2687, or the spell's name (via C_Spell.GetSpellName, else GetSpellInfo, protected; usable plain string) is exactly "Bloodrage": Bloodrage starts now and ends now + 10 s. If a fight is running, its Bloodrage count goes up by 1 (core-pull-tracking.md).
2. `TRM:BloodrageActive(t)` (t defaults to now): true when a Bloodrage start is known and start <= t < end. Otherwise false/nil.
3. While active, Spirit regen is zero; HP5 still ticks.

### 2.7 Current regen: `TRM:Current()`
1. Model with current Spirit (GetSpirit) and current total HP5 (GetHP5), calibrated.
2. If Bloodrage is active now: adds `bloodrage = true`; sets oocSpiritHPS and combatSpiritHPS to 0; oocHPS and combatHPS to hp5PerSec; oocPerMin and combatPerMin to those x 60. Tick fields and per-Spirit slopes are left as computed.

### 2.8 Spirit needed for a goal: `TRM:SpiritForCombatPct(maxHP, pct, hp5)`
Spirit needed so that in-combat regen restores `pct` (a share, e.g. 0.25) of `maxHP` per minute, counting `hp5` (default 0).
1. M = (trollBonus if Troll else 0) x combatFraction (settings, or defaults). If M <= 0, or maxHP is missing or <= 0: return nil (Spirit cannot regen in combat).
2. Needed health per tick from Spirit: P = maxHP x pct / (60 / T) - (hp5 / 5) x T.
3. If P <= 0: return 0 (HP5 alone reaches the goal).
4. Warrior tick needed: W = P / M.
5. If W <= 50 x 0.9476 (= 47.38): return W / 0.9476. Else return (W - 9.48) / 0.758. Never below 0.
6. No calibration factor is applied here (unlike the model).
Example: maxHP 3745, pct 0.25, hp5 0, Troll defaults: P = 31.52, W = 131.34, Spirit = 160.8. With 20 HP5: 116.3 Spirit (public guide data says every 20 HP5 saves about 44 Spirit).
Callers: Buffs tab, Home tab, CharacterPanel, Dungeons, /trc regen.

### 2.9 Spirit rate report: `TRM:SpiritRateReport()` (/trc spirit)
1. S = current effective Spirit. If S is missing or <= 0: print the "Spirit can't be read" line and stop.
2. B and C as in 2.5 (from settings). Expected % = SpiritTick(S) / S x B x 100 (no calibration).
3. If the client has GetHealthRegenFromSpirit and it returns (protected call) a usable number > 0 (call it G): the client may report per tick or per second, so compute both readings, per-tick % = G / S x 100 and per-second % = G x T / S x 100, and use the one closer to Expected (per-tick wins ties). Health per tick = G (per-tick reading) or G x T (per-second reading). Source = game.
4. Otherwise: % = Expected, health per tick = SpiritTick(S) x B, source = formula.
5. Verdict: % >= Expected - 2 -> match; else % >= Expected / B - 2 -> warrior part matches but the Troll bonus is not showing; else no match.
6. Prints (see section 4): headline with % (plus the "estimated" note when source = formula); out-of-combat line (S, health per tick, T with two decimals); in-combat line (% x C, health per tick x C); expected line (Expected, Expected / B, the Troll multiplier text only for Trolls, verdict).
Example: Troll, S = 200, no game value: 97% headline, 193.3 health per tick, in combat 19% (38.7 per tick), expected 97% (warrior 81% times 1.20).

## 3. Inputs (WoW API and events)
UnitStat (stat 5), GetInventoryItemLink (slots 1-18), GetTime, the aura reader (core-foundation), GetHealthRegenFromSpirit (may be missing), C_Spell.GetSpellName / GetSpellInfo, issecretvalue. Event UNIT_SPELLCAST_SUCCEEDED for the player (unit, cast GUID, spell ID). Settings `trollBonus`, `combatFraction`; flags `TRM.isTroll`.

## 4. Outputs (frames, texts; EN / PT table)
All lines below are (new wording; replaces inherited text). Colours: percentage in mint green (3fe08a) for out of combat / headline, red-orange (ff6e5f) for in combat; the "estimated" note in grey (9c9c9c); verdict colours: match green (3fe08a), partial yellow (ffd100), no match red (ff6e62).
| Case | EN | PT |
|---|---|---|
| no Spirit | Spirit can't be read yet. Try again in a moment. | O Espírito ainda não pode ser lido. Tente de novo em instantes. |
| headline | Spirit that comes back as health each tick: {pct, 0 decimals}% | Espírito que volta como vida a cada tick: {pct}% |
| headline note (formula) | (estimated from the formula; the game gives no number) | (estimado pela fórmula; o jogo não dá o número) |
| line 2 | Out of combat: {S} Spirit gives {perTick, 1 dec} health every {T, 2 dec} s | Fora de combate: {S} de Espírito dão {perTick} de vida a cada {T} s |
| line 3 | In combat: {pct x C, 0 dec}% of Spirit, {perTick x C, 1 dec} health per tick | Em combate: {pct x C}% do Espírito, {perTick x C} de vida por tick |
| line 4 | Formula says {expected, 0 dec}% (warrior base {expected / B, 0 dec}%{troll}). Match: {verdict} | A fórmula dá {expected}% (base de guerreiro {expected / B}%{troll}). Confere: {verdict} |
| {troll} (Trolls only) | " times {B, 2 dec} for Troll" | " vezes {B} por ser Troll" |
| verdict match | yes | sim |
| verdict partial | warrior part yes, Troll bonus missing | parte de guerreiro sim, falta o bônus Troll |
| verdict none | no | não |
Lines 2-4 are printed without the add-on prefix, indented two spaces.

## 5. Public contract
| Name | Signature | Used by |
|---|---|---|
| `TRM:GetSpirit()` | -> effective, base, bonus, malus | CharacterPanel, Insights, QoL, Smart, UI/HUD, UI/Tabs/Buffs, Gear, Home |
| `TRM:GetHP5()` | -> total, gear, buff | Insights, Smart, UI/Tabs/Bis (uses gear and buff), UI/Tabs/Buffs (all three), UI/Tabs/Home |
| `TRM.buffHP5Cache` | number or nil | QoL.lua reads |
| `TRM.buffHP5Dirty` | boolean | Buffs.lua sets true (MarkBuffsDirty) |
| `TRM:Model(spirit, hp5, raw)` | -> table of 2.5 | Insights, QoL, Smart (raw = true), Tooltip, UI/Tabs/Bis (third arg = plan-for-60 flag), UI/Tabs/Home; **[SW]** UI.lua calls it with no arguments and reads only `hpsPerSpiritCombat` and `hpsPerSpiritOOC` |
| Model fields read elsewhere | oocHPS, combatHPS, hpsPerSpiritCombat, hpsPerSpiritOOC, combatPerMin, oocPerMin, oocTick, combatTick, baseTick, spirit, hp5PerSec, bloodrage | many (HUD tooltip shows oocTick, combatTick) |
| `TRM:Current()` | -> model table (+ bloodrage) | CharacterPanel, Dungeons, Minimap, Smart, UI/HUD, UI/Tabs/Bis, Buffs, Gear tabs |
| `TRM:BloodrageActive(t)` | -> boolean | Core only (pull tracking) |
| `TRM:SpiritForCombatPct(maxHP, pct, hp5)` | -> number, 0 or nil | CharacterPanel, Dungeons, UI/Tabs/Buffs, UI/Tabs/Home, /trc regen |
| `TRM:SpiritRateReport()` | prints | /trc spirit |
| `TRM:OnSpellCast(unit, castGUID, spellID)` | Bloodrage detection | Core event handler |
| `TRM.isTroll` / `TRM.isWarrior` | booleans set at login | Buffs, Insights, UI/HUD / QuestXP |
| `TRM.SpiritTick(S)` | -> number | Core (defined in Data/Guide.lua) |
Hooks this module calls on other files: `TRM:LinkStats(link)` (Gear.lua; reads `.hp5`), `TRM:RegenFactor()` (Smart.lua; first return).

## 6. Saved data
None written. Reads account settings `trollBonus` and `combatFraction`.

## 7. Edge cases and guards
1. Protected stats in combat: Spirit keeps the last good reading; aura HP5 keeps the last out-of-combat sum.
2. Item data not cached at login: gear HP5 is re-read every 10 s until tooltips arrive.
3. Settings not loaded yet: defaults are used (B 1.2, C 0.2 for Trolls).
4. Secret spell ID or name in the cast event: ignored (no Bloodrage).
5. Bloodrage by name only matches the English name; the ID check covers other locales.
6. Non-Troll: C = 0 so all in-combat Spirit regen is 0 and SpiritForCombatPct returns nil.
7. SpiritRateReport reads the settings directly; it is only reachable after login.

## 8. Notes for the rewrite
- Must not change: the Formula numbers, the model field names and meanings (Spirit Watch reads two of them), GetSpirit/GetHP5 return order, nil/0 semantics of SpiritForCombatPct.
- Safe to change: caching mechanics (keep: gear HP5 refresh at most every 10 s or on equipment change; aura HP5 only out of combat).
- Open questions:
  1. SpiritForCombatPct ignores the calibration factor K while the model applies it; the goal and the shown regen can disagree by K. Decide whether to apply K.
  2. The "S < 50" vs "S <= 50" boundary difference (2.5) is harmless but could be unified.
  3. Troll racial values on WoW Forever are reported as 20%/20% by some public sources and 10% by others (see docs/solo-research.md); the defaults stay 1.2 / 0.2 as in the WoWSims-credited data until checked in game.
  4. The /trc regen goal line (core-events-and-slash.md) prints a fixed "25%" today; the rewrite prints targetPctPerMin x 100 instead.
