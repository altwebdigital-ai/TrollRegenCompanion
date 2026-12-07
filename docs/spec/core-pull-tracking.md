# Pull (fight) tracking — behaviour spec
Replaces: Core.lua 412-443 (new fight record), 657-801 (fight start, fight end, regen sampling), 830-863 (enemy tracking and naming), 874-893 (update loop). The getting-hit and damage-meter parts (Core.lua 445-655: hit counting, health before/after, damage taken) are Azr's own and are only listed here as fields and hooks the rewrite must keep feeding.
Status: inherited from Troll Regen Meter (record, sampling, naming, history, session totals). Azr's own: hit counts, health before/after, damage taken, Krol'dok pieces and Stronghold flag, the health cap on "effective", the light-mode refresh rate.

## 1. Purpose
Each time the player enters combat a "pull" (fight) record is opened. While it runs, the add-on adds the regen the model predicts for every 2.02-second tick, notes which enemies the player targeted, and counts Bloodrage casts. When combat ends the record is closed, named after the main enemy, saved to the character's fight log (newest first, at most 100) and added to the session totals. Other modules hang off the start and end of a fight.

## 2. Behaviour

### 2.1 Fight start (`TRM:StartPull()`)
Triggered by entering combat, or at login if the player is already in combat (core-events-and-slash.md).
1. Take the current regen model (core-regen-model 2.7, Bloodrage-aware).
2. Take the buff state last read out of combat by the buff module (`TRM.buffState[categoryKey].have`). For each buff category in data order (`TRM.Guide.BuffCategories`), if it is active and not marked passive, add its `label` (the English data label) to the fight's buff list and count it.
3. Open a new record (fields in 2.6) with: start time (game clock), date (server time), zone (real zone text, "" if unavailable), player level, Spirit, HP5 and in-combat hp/s from the model, buffs list and count, regen potential 0, regen effective 0, empty enemy map, enemy count 0.
4. If Bloodrage is active now, the fight's Bloodrage count starts at 1.
5. Azr's extensions run here (keep): a fresh hit counter (or the one collected in the 1.5 s before combat), start health and max health (last out-of-combat reading if newer than the last fight's end, else the current reading if readable), Krol'dok Battlegear pieces worn (`kdWorn`, only if > 0, via `TRM.Smart:SetWorn`), Stronghold flag (`strong`, when zone or subzone text contains "Stronghold").
6. The sampling clock starts now.
7. Credit the current target (2.4).
8. If a function `TRM:OnPullStart()` exists, call it with no arguments (no module defines it today; keep the hook).
9. A new start while a fight is open replaces the open record without saving it.

### 2.2 Regen sampling (`TRM:SampleRegen(now)`)
Runs on every update-loop tick while a fight is open (2.5) and once at fight end.
1. Time since the last sample is measured and the sample clock moves to `now`. If there is no open fight or no time passed: stop.
2. Due ticks = whole number of 2.02 s periods since the fight's start.
3. Health room: if current and max health are readable (usually only out of combat), room = max - current (never below 0); else unknown.
4. For each due tick not yet counted, in order:
   - Model = regen model with current Spirit and current total HP5, calibrated (computed once per sample, then reused for all ticks of that sample).
   - Amount = model in-combat hp/s x 2.02.
   - If Bloodrage was active at this tick's time (fight start + tick number x 2.02): amount = model HP5 per second x 2.02 instead, and the fight's "regen lost to Bloodrage" grows by model in-combat Spirit hp/s x 2.02.
   - Tick count +1; potential += amount.
   - Healed = amount, or the smaller of amount and the remaining room when room is known (room then shrinks by healed). Effective += healed.
   - The last tick's amount is remembered (in-memory only).
5. The model used is remembered as the latest model (in-memory, nobody reads it).
6. Credit the current target (2.4).
Result: `potential` = regen the model says happened; `effective` = the part that could have healed missing health (equals potential when health is hidden).

### 2.3 Fight end (`TRM:EndPull()`)
Triggered by leaving combat, and at logout while a fight is open. Does nothing if no fight is open.
1. Sample one last time at the current time, then mark no fight open.
2. Duration = now - start (seconds). Died = player is dead or a ghost. Average hp/s = potential / duration (0 if duration is 0). Tick count saved; the running tick counter and last-tick value are removed.
3. Azr's extensions (keep): end health (0 if died, else current health if readable) and remembering it as the next fight's start health; hit counts removed entirely if the hit event could not be registered, else every zero count except the total `n` removed.
4. Naming: the enemy with the largest targeted time becomes the name (strictly larger wins; on an exact tie the first one met in table iteration wins). The list of all enemy names is saved sorted by targeted time, largest first. With no enemy: "Fight in <zone>" when the zone is known, else "Unnamed fight" (both in the language active at that moment; stored as text).
5. The enemy time map and the start time are removed from the record.
6. The record becomes `TRM.lastPull` (even when it is too short to save).
7. Saving: if duration >= the `minPullSeconds` setting (default 3; missing counts as 0):
   - insert at the front of the character's fight log; drop entries from the end while more than 100;
   - fight counter +1 and stored on the record as `id` (ids keep growing; reset only by /trc wipe);
   - session totals: fights +1, time += duration, effective += effective, potential += potential.
8. Azr's extension (keep): try to read damage taken from the game's damage meter (with retries 0.5 / 1.5 / 3 / 6 s later) through Safe "damage taken".
9. If `TRM:OnPullEnd(record)` exists, call it with the record (saved or not). Today UI/HUD.lua defines it (refreshes the Companion), and Dungeons.lua hooks it with a secure post-hook to log boss attempts; Farm tab hooks the dungeon handler in turn. It is called directly (not through Safe).

### 2.4 Enemy tracking (`TRM:TrackTarget(record)`)
1. Only when the current target can be attacked (protected call) and its name is a readable, non-secret string.
2. Elapsed = now - the record's last-credit time (0 the first time). The last-credit time becomes now.
3. A name not seen before is added with 0 and the enemy count grows by 1.
4. The name's targeted time grows by elapsed + 0.01 s (so even a brief target registers).
5. Called at fight start, on every sample, and on target change.
6. On target change during a fight the last-credit time is first set to now, so the time since the previous credit is not given to anyone; the new target gets 0.01 s at once.
7. Enemies with the same name share one entry. No combat-log events are used (this client does not give them to add-ons).

### 2.5 Update loop
1. A hidden frame's per-frame update does nothing until the add-on is ready (after login on a Warrior).
2. Elapsed time accumulates; when it reaches the refresh interval the accumulator resets to 0 and one update runs. Interval = `TRM:RefreshInterval()` when Optimize.lua provides it (1 s out of combat when the `lightMode` setting is on and no fight is open; 0.25 s otherwise), else 0.25 s.
3. One update: if a fight is open, sample regen (Safe label "regen update"); then refresh the floating window if it is loaded (Safe label "floating window update").

### 2.6 Fight record shape
In memory while open (`TRM.pull`) and saved in `TrollRegenCompanionCharDB.pulls[i]` after end.
| Field | Type | Set by | Meaning |
|---|---|---|---|
| date | number (server epoch s) | start | When the fight began. |
| zone | string | start | Real zone text ("" if unknown). |
| level | number | start | Player level. |
| spirit | number | start | Effective Spirit at start. |
| hp5 | number | start | Total HP5 at start. |
| combatHPS | number | start | Model in-combat hp/s at start (0 Spirit part if Bloodrage was up). |
| buffs | list of strings | start | English labels of active buff categories. |
| buffCount | number | start | Number of those categories. |
| potential | number | ticks | Regen the model predicts over the fight. |
| effective | number | ticks | Part of potential that fit into missing health. |
| enemyCount | number | ticks | Distinct enemy names targeted. |
| bloodrages | number or nil | start/cast | Bloodrage casts in the fight (1 if it was up at start). |
| bloodrageLost | number or nil | ticks | Spirit regen lost to Bloodrage. |
| duration | number (s) | end | Fight length. |
| died | boolean | end | Ended dead or ghost. |
| avgHPS | number | end | potential / duration. |
| tickCount | number | end | Ticks counted. |
| enemyNames | list of strings | end | Sorted by targeted time, longest first (Optimize keeps 5 in old fights). |
| name | string | end | Main enemy or fallback text. |
| id | number | end (saved only) | Running fight number for this character. |
| lastTargetTime | number (game clock) | tracking | Left on the record and saved; nobody reads it (may be dropped). |
| start | number (game clock) | start | Removed at end. |
| enemies | name -> seconds | tracking | Removed at end. |
| ticks, lastTick | numbers | ticks | Removed at end. |
Fields other parts fill (keep the record open to them): hit counts `hit` { n, phys, dodge, parry, miss, block, blockPart, other, crit, crush }, `hpStart`, `maxHP`, `hpEnd`, `dmgTaken`, `healsSeen`, `kdWorn`, `strong` (Core, Azr's); `heals`, `blocks`, `dmgPhys`, `dmgMagic`, `dmgMeasured` (Smart.lua, while the fight is open); `target`, `targetResult` (Dungeons.lua, in its end hook).

### 2.7 Session totals (`TRM.session`, not saved)
{ pulls = saved fights this session, time = their total seconds, effective, potential = their sums, started = server time the session began }. Created at load; reset by /trc reset. Read by UI/HUD and the Pulls tab.

## 3. Inputs (WoW API and events)
GetTime, time, GetRealZoneText, GetSubZoneText, UnitLevel, UnitIsDeadOrGhost, UnitCanAttack("player","target"), UnitName("target"), issecretvalue, the frame OnUpdate. Events (wired in core-events-and-slash.md): PLAYER_REGEN_DISABLED, PLAYER_REGEN_ENABLED, PLAYER_TARGET_CHANGED, PLAYER_LOGOUT, UNIT_SPELLCAST_SUCCEEDED. Settings `minPullSeconds`, `lightMode`.

## 4. Outputs (frames, texts; EN / PT table)
No frames. Stored texts:
| Case | EN | PT | Note |
|---|---|---|---|
| no enemy, zone known | Fight in {zone} | Luta em {zone} | (new wording; replaces inherited text) |
| no enemy, no zone | Unnamed fight | Luta sem nome | (new wording; replaces inherited text) |
Old saved fights keep whatever name text they were saved with.

## 5. Public contract
| Name | Shape | Used by |
|---|---|---|
| `TRM.pull` | open record or nil | Optimize (fight open?), Smart (adds fields), UI/HUD (reads start and others), UI/Tabs/Pulls (name) |
| `TRM.lastPull` | last closed record | UI/HUD |
| `TRM.session` | 2.7 | UI/HUD, UI/Tabs/Pulls |
| `TRM.char.pulls` | list of records, newest first | Dungeons, Insights, Optimize, Smart, Home, Pulls, Dungeons tabs, HUD |
| `TRM.char.pullCounter` | number | Core |
| `TRM:StartPull()`, `TRM:EndPull()`, `TRM:SampleRegen(now)`, `TRM:TrackTarget(record)` | methods | Core only (keep names optional) |
| `TRM:OnPullStart()` | optional hook, no args | none defined today |
| `TRM:OnPullEnd(record)` | hook | defined in UI/HUD.lua; post-hooked by Dungeons.lua (`hooksecurefunc` on the namespace method, so it must be a method on the namespace table) |
| `TRM.eventFrame` | the hidden event frame | nobody else reads |
| `TRM.ready` | boolean | CharacterPanel, Optimize, Scanner, Smart, Tooltip, UI/QoL2Panel |
| `TRM:RefreshInterval()`, `TRM:RefreshHUD()`, `TRM.buffState`, `TRM:RefreshBook()` | called/read hooks | Optimize.lua, UI/HUD.lua, Buffs.lua, UI/Book.lua |
Record fields read by other files: see 2.6 (name, zone, level, date, spirit, hp5, combatHPS, buffs, buffCount, potential, effective, enemyNames, enemyCount, duration, died, avgHPS, tickCount, bloodrages, bloodrageLost, id, plus the Azr fields).

## 6. Saved data
`TrollRegenCompanionCharDB.pulls`: list (index 1 = newest) of records shaped as 2.6 after end, at most 100. `TrollRegenCompanionCharDB.pullCounter`: number, last id given. Load-time trim and /trc wipe: core-foundation 2.16 and core-events-and-slash.md.

## 7. Edge cases and guards
1. Every call from events and the loop goes through Safe; a failing sample does not stop the loop.
2. Health hidden in combat: no cap, effective = potential.
3. Target name secret or target friendly: no credit.
4. /reload in combat: a fight starts at login (the part before the reload is lost).
5. Logout during combat: the fight is closed and saved.
6. A fight shorter than `minPullSeconds` is not saved but still becomes the last fight and still reaches the end hook.
7. Samples can count several ticks at once (light mode, frame hitches); each tick checks Bloodrage at its own time.

## 8. Notes for the rewrite
- Must not change: record field names, types, units and the newest-first order (many tabs and Insights read them); the 100 cap; `id` numbering; hook names `OnPullStart`/`OnPullEnd` and that `OnPullEnd` is a namespace method (Dungeons post-hooks it); stored buff labels being the English data labels.
- Safe to change: internal timers, how the target time is measured (keep "longest targeted enemy names the fight"), dropping `lastTargetTime` from saved records.
- Open questions: should the end hook run through Safe? Should a second combat start while a fight is open save the first one instead of discarding it?
