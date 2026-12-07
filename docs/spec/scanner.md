# Item scanner — behaviour spec
Replaces: `Scanner.lua` lines 1-594 (whole file). Status: inherited from Troll Regen Meter (ID walk, evaluation, queue, probes, learning, `/trm why`), with TRM-old and TRC additions (tank stats in the record, rules version 12, class check last, chat caps, tooltip learning, memory-cache registration).

## 1. Purpose
Build and keep an account-wide list of every warrior-usable armor/weapon piece that has Spirit or HP5 of its own, read from the game client's item data. The list feeds the Gear finder, Easy upgrades, BiS, tooltips, Dungeons loot and, through SpiritWatch, the auction-house upgrade scan. The scanner works in the background, pauses in combat, survives reloads (progress is saved), re-checks itself when the game build or its own rules change, and also learns items the player sees (bags, equipped gear, loot, rolls, chat links, hovered tooltips).

## 2. Behaviour

### 2.1 What is walked (game facts)
1. Item IDs are walked as one continuous list of "positions" made of three ranges, in this order:
   | Order | First ID | Last ID | Count | Why |
   |---|---|---|---|---|
   | 1 | 270000 | 290000 | 20001 | newest WoW Forever items first, so they appear within the first minutes |
   | 2 | 200000 | 269999 | 70000 | rest of the WoW Forever range (Forever items run from about 220000 to 285000; the margin catches later additions) |
   | 3 | 1 | 24500 | 24500 | classic items |
2. Total positions = 114501. The first 90001 positions are the "Forever range" (ranges 1 and 2).
3. Position p maps to an ID by walking the ranges in order (p = 1 is ID 270000, p = 20002 is ID 200000, p = 90002 is ID 1).

### 2.2 Pacing and budget (per rendered frame, only while the scanner is running and the player is out of combat)
1. **Timeouts first.** Every outstanding server request older than **8 seconds** is resolved: the item is evaluated once more; if it is still not loaded, the request is dropped and the saved list is left unchanged for that ID (a re-check never deletes an item on timeout); otherwise the evaluation result is applied (2.5).
2. **Queue next.** Up to **20** queued jobs (2.4) are taken per frame, stopping early when **12** requests are outstanding.
3. **ID walk next.** If the walk is not done, up to **60** positions are checked per frame, stopping early when 12 requests are outstanding. For each position:
   - ask the client's instant item data (`GetItemInfoInstant`, or `C_Item.GetItemInfoInstant`) for equip location, class ID and subclass ID; IDs the client does not know are skipped with no server request;
   - if the slot rule (2.3 step 2) passes, evaluate the item (2.3); "not ready" → mark the ID outstanding (with the current time) and ask the server to load it (`C_Item.RequestLoadItemDataByID`, when present); any other answer is applied at once.
   - The walk ends when the position passes the last position, or, during a daily re-check (2.6 rule 3), when it passes position 90001. Ending the walk sets the saved `done` flag and queues the probes (2.4 rule 4).
4. **Redraw.** Elapsed time is accumulated; once more than **2 seconds** have passed, the counter resets and, if any item was added or removed since the last redraw or the walk is done, the gear index is invalidated (`TRM.gearIndex = nil`) and `TRM:RefreshGearTab()` is called when it exists.
5. **Completion.** When the walk is done, nothing is outstanding and the queue is empty: the scanner stops running, saves the current time as `foreverChecked`, clears `recheck`, prints the "list ready" message (section 4) only if it has not been printed yet this session, sets `Scanner.finished = true`, invalidates the gear index and calls `TRM:RefreshGearTab()`.

### 2.3 Evaluating one item (also used for auction and tooltip links)
Input: an item ID, and optionally a full item link (an auction or tooltip link keeps its random suffix such as "of the Whale"; the stats are then read from that link).
1. **Loaded?** Ask `TRM.API.GetItemInfo` (link if given, else ID). If there is no name, no link, or the name is a placeholder of the form "Item 12345" or "Item #12345" (WoW Forever answers like that until the real data arrives), the answer is **not ready**.
2. **Slot rule (warrior gear slot).** Equip location must be one of: Head, Neck, Shoulder, Cloak, Chest, Robe, Wrist, Hand, Waist, Legs, Feet, Finger, Trinket, Weapon (one-hand), Main-hand weapon, Two-hand weapon, Off-hand weapon, Shield, Ranged, Ranged (right), Thrown (the `INVTYPE_` names: HEAD, NECK, SHOULDER, CLOAK, CHEST, ROBE, WRIST, HAND, WAIST, LEGS, FEET, FINGER, TRINKET, WEAPON, WEAPONMAINHAND, 2HWEAPON, WEAPONOFFHAND, SHIELD, RANGED, RANGEDRIGHT, THROWN). Then by item class: weapons (class 2) pass unless subclass 19 (wand); armor (class 4) passes when subclass is missing or below 7 (miscellaneous 0, cloth 1, leather 2, mail 3, plate 4, shield 6; librams, idols, totems, sigils and relics 7-11 fail); any other class fails. All armor types are kept here; the player's type switches decide later what is shown (see gear-index.md). Fail → no record.
3. **Name filters.** Fail if `TRM.IsFakeItem(name)` (test/placeholder items) or `TRM.IsExcludedItem(name)` (items called out as not for warriors) is true.
4. **Stat table.** Read `TRM.API.GetItemStats(link)`. No table → no record. If any stat key contains "SPELL", "HEALING" or "MANA_REGEN" → no record (caster item).
5. **Tooltip "Equip:" lines.** Read the item's tooltip by ID (`C_TooltipInfo.GetItemByID`, called protected; missing API or failure = no tooltip data). Only lines whose left text starts with "Equip:" (case-insensitive) count; set-bonus lines are ignored. From each such line (lower-cased) read:
   - caster flag: the line mentions "spell", "healing done", "mana per", "mana every", or "ranged attack power" (hunter gear);
   - HP5: the number in "restores N health per 5", "restores N health every 5", "N health per 5 sec" or "N health every 5 sec" (first form found per line), summed over lines;
   - hit %: "chance to hit by X%"; crit %: "critical strike by X%"; defense: "increased defense +N" or "defense by N"; attack power: "+N attack power"; dodge %: "dodge an attack by X%"; parry %: "parry an attack by X%"; block %: "block attacks with a shield by X%"; block value: "block value of your shield by N". Each is summed over lines. (English client text.)
6. **Spirit and HP5.** Spirit = the stat table's Spirit (`ITEM_MOD_SPIRIT_SHORT`), 0 if absent. HP5 = the larger of the stat table's HP5 (`ITEM_MOD_HEALTH_REGEN_SHORT`, else `ITEM_MOD_HEALTH_REGENERATION_SHORT`) and the tooltip HP5 (they describe the same bonus; never add them). If Spirit ≤ 0 and HP5 ≤ 0 → no record.
7. **Caster check.** No record if Intellect > Strength + Agility + Stamina, or the tooltip caster flag is set, or the stat table has ranged attack power > 0.
8. **Class check last.** No record if `TRM.WarriorAllowed(id)` is false (the tooltip has a "Classes:" line without Warrior). It is last because it reads the tooltip again; Core caches its answer for the session.
9. **Record.** Build the 20-number record (section 6.2). Item level, required level and bind type come from a second `TRM.API.GetItemInfo` call on the same link/ID. Rating stats: hit = `ITEM_MOD_HIT_RATING_SHORT`, else `ITEM_MOD_HIT_SHORT`; crit = `ITEM_MOD_CRIT_RATING_SHORT`, else `ITEM_MOD_CRIT_SHORT`; defense = `ITEM_MOD_DEFENSE_SKILL_RATING_SHORT` plus the tooltip defense; armor = `RESISTANCE0_NAME`; weapon DPS = `ITEM_MOD_DAMAGE_PER_SECOND_SHORT`. Attack power = `ITEM_MOD_ATTACK_POWER_SHORT` + `ITEM_MOD_MELEE_ATTACK_POWER_SHORT`, and only if that is 0 the tooltip attack power. Block value = `ITEM_MOD_BLOCK_VALUE_SHORT`, and only if 0 the tooltip block value. Hit %, crit %, dodge %, parry %, block % come only from the tooltip. Missing values are 0.
10. Note: for a suffix link, the stat table comes from the link (suffix included) but the tooltip lines are read by item ID (base item).

### 2.4 Work queue (extra work besides the walk)
1. Three kinds of jobs share one first-in-first-out queue: re-checks of saved items (with a "replace" flag), probes around Forever items, and items learned from what the player sees.
2. An ID is never queued twice, and is not queued while its request is outstanding.
3. A job evaluates the item: not ready → outstanding + server load request, remembering the job's replace flag; otherwise the result is applied.
4. **Probes** (when the walk ends): for every saved item with ID ≥ 200000, each ID within ±25 of it that is not saved and that the client's instant item data does not know is queued (new Forever items of one dungeon are numbered together; the server can still describe hidden ones). Also every ID in `TRM.KnownItems` that is not saved is queued. Probes have no replace flag.

### 2.5 Applying a result
1. A record → stored in the saved list under the item ID (overwrites); counts as "added" when it was not there.
2. No record and the job had the replace flag (a re-check) and the item is saved → the item is removed from the saved list (counts as a change).
3. No record otherwise → nothing changes.
4. The outstanding mark for the ID is cleared in every case.

### 2.6 Start (`Scanner:Start(force)`)
1. If the client has no instant item-info API, print the "can't scan" message and stop (nothing else happens).
2. Read the game build number (second value of `GetBuildInfo()`). If `force` is true, or the saved build differs, or the saved rules version differs from **12**: save build and rules version 12, set position 1, `done` false, `recheck` cleared; then
   - `force`: empty the saved item list (start from nothing);
   - else if the rules version changed: queue every saved item as a re-check (replace flag on), so the list stays visible while it is re-validated;
   - else (only the build changed): the walk restarts and existing items are kept.
3. **Daily Forever re-check.** If the walk is done and more than **86400 seconds** (24 h) have passed since `foreverChecked` (missing = 0), set `done` false, position 1 and `recheck` true: only the Forever range (positions 1-90001) is walked again, so items revealed since (Forever reveals hidden items as players loot them) appear without a full rescan.
4. If the walk is done and the queue is empty: set `Scanner.finished = true` and stop (the scanner does not run, no events are registered).
5. Otherwise set `Scanner.finished = false`, register the item-load event (`ITEM_DATA_LOAD_RESULT` when the load-request API exists, else `GET_ITEM_INFO_RECEIVED`), register `PLAYER_REGEN_ENABLED` and `PLAYER_REGEN_DISABLED`, and start running unless the player is in combat.
6. Callers: Core at login (through its error-isolating wrapper), `/trm rescan` and the Options "rescan" button (both with `force` = true).

### 2.7 Item-load events
1. `ITEM_DATA_LOAD_RESULT` / `GET_ITEM_INFO_RECEIVED` with a numeric item ID: ignored unless that ID is outstanding. If the event says the load failed (success is exactly false), the ID is finished with no record (rule 2.5.2 applies: a failed re-check removes the item). Otherwise the item is evaluated; still not ready → keep waiting (timeout or a later event); else apply the result.
2. `PLAYER_REGEN_DISABLED` → stop running (pause). `PLAYER_REGEN_ENABLED` → run again unless `Scanner.finished`.

### 2.8 Progress (`Scanner:Progress()`)
Returns three values: percent (100 when `done`, else floor((position − 1) / 114501 × 100)), found (number of saved items), done (boolean). During a daily re-check the percent stops near 78 before `done` flips.

### 2.9 `/trm why <itemID or link>` (`Scanner:Explain(id)`)
Core parses the argument (number, or the first "item:N" in the text) and calls Explain with the numeric ID. Steps, each printing one chat line (section 4) and stopping:
1. Instant item data unknown → "unknown item" line.
2. Slot rule fails → "wrong slot/type" line, showing equip location, class ID and subclass ID.
3. Name not loaded or placeholder → request a server load, print "still loading".
4. Fake name → "test/placeholder"; excluded name → "not for warriors"; `TRM.WarriorAllowed` false → "class-restricted". (These lines start with the item name.)
5. Evaluate (2.3). No record → "doesn't qualify" line.
6. Record → store it in the saved list right away (even mid-scan), invalidate the gear index, refresh the gear tab, and print "qualifies" with Spirit (record position 1) and HP5 (position 6) plus: "already listed" if it was saved before; else "added now", with the scan percent when the walk is not done.

### 2.10 Learning from what the player sees
1. A learned ID is ignored when: the add-on is not active (`TRM.ready` false, e.g. not a warrior), the value is not a positive whole number, it is above **400000** (no real item is that high), it was already learned this session, or it is already saved. Otherwise it is queued (no replace flag) and, out of combat, the load event is registered and the scanner starts running.
2. The "seen this session" memory is registered in `TRM.memCaches` under the name "Items seen (scanner)" so the memory report can size it and the optimizer can empty it.
3. Sources:
   - `PLAYER_ENTERING_WORLD`, `BAG_UPDATE_DELAYED`, `PLAYER_EQUIPMENT_CHANGED`: debounced; one pass **2 seconds** after the first event (later events in the window are ignored) learns the item ID of inventory slots 1-18 and of every slot of bags 0-4 (`C_Container`, skipped if missing). The pass is error-isolated.
   - `LOOT_OPENED`, `LOOT_READY`: every loot slot's item link.
   - `START_LOOT_ROLL`: the roll's item link.
   - `CHAT_MSG_LOOT`: the message text (the player's own loot lines), uncapped.
   - Chat from others, capped: `CHAT_MSG_SAY`, `CHAT_MSG_YELL`, `CHAT_MSG_PARTY`, `CHAT_MSG_PARTY_LEADER`, `CHAT_MSG_RAID`, `CHAT_MSG_RAID_LEADER`, `CHAT_MSG_GUILD`, `CHAT_MSG_WHISPER`, `CHAT_MSG_CHANNEL`, `CHAT_MSG_INSTANCE_CHAT`.
   - Every item tooltip shown (via `TooltipDataProcessor.AddTooltipPostCall` for `Enum.TooltipDataType.Item`, when that API exists): the tooltip data's item ID, when it is a non-secret number.
4. Text handling: only strings that are not secret values; text longer than 1024 characters is cut to 1024; every "item:N" in it is learned in order.
5. Chat caps (anti-spam): at most **3** links per message and at most **30** per rolling window of **60 seconds** (the window restarts when more than 60 s have passed since it started). Once either cap is hit the rest of the message is ignored. Loot, rolls, bags, gear and tooltips are not capped.
6. Every event registration is attempted individually and a missing event is silently skipped; every handler is error-isolated.

## 3. Inputs (WoW API and events)
| Input | Use |
|---|---|
| `GetItemInfoInstant` / `C_Item.GetItemInfoInstant` | cheap local check of equip location, class, subclass; absent → scanning disabled |
| `TRM.API.GetItemInfo` (Core alias of `GetItemInfo` / `C_Item.GetItemInfo`) | name, link, item level, required level, equip location, class, subclass, bind type |
| `TRM.API.GetItemStats` | stat table (keys listed in 2.3) |
| `C_TooltipInfo.GetItemByID` | "Equip:" lines |
| `C_Item.RequestLoadItemDataByID` | ask the server for an item (optional) |
| `GetBuildInfo` (2nd value) | build number for rescans |
| `GetTime`, `time` | timeouts / chat window; daily re-check |
| `UnitAffectingCombat("player")` | do not start in combat |
| `GetInventoryItemID`, `C_Container.GetContainerNumSlots`, `C_Container.GetContainerItemID` | learning from gear and bags |
| `GetNumLootItems`, `GetLootSlotLink`, `GetLootRollItemLink` | learning from loot and rolls |
| `TooltipDataProcessor`, `Enum.TooltipDataType.Item` | learning from tooltips |
| `issecretvalue` | ignore secret text / IDs |
| `TRM.IsFakeItem`, `TRM.IsExcludedItem`, `TRM.WarriorAllowed`, `TRM.ready`, `TRM.KnownItems`, `TRM.db.lang` | Core helpers and data |
| Events | `ITEM_DATA_LOAD_RESULT` or `GET_ITEM_INFO_RECEIVED`, `PLAYER_REGEN_ENABLED`, `PLAYER_REGEN_DISABLED`; learning: the 17 events in 2.10 |

## 4. Outputs (frames, texts; EN / PT table)
No visible frame (one hidden driver frame runs the per-frame work; one hidden frame listens for learning events). Chat lines go through `TRM:Print` (add-on prefix). All scanner chat lines were inherited verbatim, so all have new wording:

| When | EN | PT |
|---|---|---|
| Scan complete (once per session); %d = saved items | Gear list built: %d warrior items with Spirit or HP5. (new wording; replaces inherited text) | Lista de equipamentos montada: %d itens de guerreiro com Espírito ou HP5. |
| No instant item API | Item scanning isn't available on this client; the gear lists will only show the built-in picks. (new wording; replaces inherited text) | Este cliente não permite varrer itens; as listas de equipamento só vão mostrar as escolhas embutidas. |
| why: unknown ID | Item %d is unknown to this client: it may not be released yet, or the ID is wrong. (new wording; replaces inherited text) | O item %d é desconhecido neste cliente: talvez ainda não tenha sido lançado, ou o ID está errado. |
| why: slot/type | Item %d can't be listed: its slot or type isn't warrior gear (%s, class %s/%s). (new wording; replaces inherited text) | O item %d não entra na lista: o espaço ou tipo não é de guerreiro (%s, classe %s/%s). |
| why: loading | Item %d is being fetched from the server; try the command again in a moment. (new wording; replaces inherited text) | O item %d está sendo buscado no servidor; tente o comando de novo em instantes. |
| why: fake (prefixed by item name) | : skipped, it looks like a test or placeholder item. (new wording; replaces inherited text) | : ignorado, parece item de teste ou provisório. |
| why: excluded | : skipped, this item is known not to suit warriors. (new wording; replaces inherited text) | : ignorado, este item é conhecido por não servir para guerreiros. |
| why: class list | : skipped, its class list doesn't include Warrior. (new wording; replaces inherited text) | : ignorado, a lista de classes dele não inclui Guerreiro. |
| why: no qualify | : not listed: it has no Spirit or HP5 of its own, or it carries caster stats (spell power, healing, mana regen, or more Intellect than its other main stats). (new wording; replaces inherited text) | : fora da lista: não tem Espírito nem HP5 próprios, ou traz atributos de conjurador (poder mágico, cura, regeneração de mana, ou mais Intelecto que os outros atributos principais). |
| why: qualifies; last %s = one of the three below | %s is listed (%d Spirit, %d HP5). %s (new wording; replaces inherited text) | %s está na lista (%d de Espírito, %d de HP5). %s |
| … was already saved | It was already there. (new wording; replaces inherited text) | Já estava lá. |
| … new, walk done | Added just now. (new wording; replaces inherited text) | Adicionado agora. |
| … new, walk running | Added just now (scan at %d%%). (new wording; replaces inherited text) | Adicionado agora (varredura em %d%%). |
| Memory report cache name (EN only, shown by `/trc mem`) | Items seen (scanner) | (same) |

The language is chosen per message from `TRM.db.lang` ("pt" → PT, anything else → EN).

## 5. Public contract
| Name | Shape | Users |
|---|---|---|
| `TRM.Scanner` | the module table | Core, Options, Tooltip, UI/Tabs/Gear; **[SW]** Ledger (presence check), Market |
| `TRM.Scanner:Start(force)` | force: boolean or nil. No return. Side effects in 2.6. | Core (login, `/trm rescan`), Options (rescan button) |
| `TRM.Scanner:Progress()` | returns `pct` (integer 0-100), `found` (integer), `done` (boolean) | Core (`/trm scan`, `/trm export`), UI/Tabs/Gear (status line) |
| `TRM.Scanner:Explain(id)` | id: number. Prints, may add to saved list. | Core (`/trm why`, `/trm check`) |
| `TRM.Scanner.EvaluateLink(link)` (plain function, no self) | link: string with "item:N". Returns `record` (6.2) or `nil`; when the item is not loaded returns `nil, "notready"`. Non-string / no ID → `nil`. Reads stats from the link (suffix kept). | Tooltip; **[SW]** Market (auction evaluation; SpiritWatch saves the record in its own saved data and later passes it to `TRM:MakeItem`) |
| `TRM.Scanner.WarriorSlotOK(equipLoc, classID, subclassID)` (plain function) | returns boolean, rule 2.3 step 2 | **[SW]** Market (filters auction rows before loading them) |
| `TRM.Scanner.finished` | boolean; true once the scan is complete this session | only this module (may become private) |
| `TRM.memCaches["Items seen (scanner)"]` | `{ getter, clearer }` pair, registry owned by Optimize | Optimize (`/trc mem`, Optimize) |
| Writes `TRM.gearIndex = nil`, calls `TRM:RefreshGearTab()` | cache invalidation | owned by gear-index / Gear tab |

## 6. Saved data

### 6.1 `TrollRegenCompanionDB` (account-wide, `TRM.db`)
| Key | Type | Meaning |
|---|---|---|
| `items` | table: item ID (number) → record (6.2) | the gear list; created empty when missing. Also written by Explain; entries deleted by the gear index when they fail name/class filters (gear-index.md). Read by Gear, Export, Dungeons, UI/Book, TankBis. |
| `scan` | table, created empty when missing | scan state: |
| `scan.build` | string | game build number of the last (re)start |
| `scan.rules` | number | rules version; current value **12** (raise it whenever the qualifying rules or record shape change: that triggers the re-check of rule 2.6.2) |
| `scan.pos` | number ≥ 1 | next position to check (missing = 1) |
| `scan.done` | boolean | the walk has finished |
| `scan.recheck` | true or nil | the current walk is the daily Forever-only re-check |
| `scan.foreverChecked` | number (Unix seconds from `time()`) | when the last walk completed |

### 6.2 The record (hard compatibility surface)
A Lua array of numbers, positions 1-20. SpiritWatch stores these arrays in its own saved data and hands them back to `TRM:MakeItem`; TRC stores them in `items`. Positions must never move.
| Pos | Field | Unit |
|---|---|---|
| 1 | Spirit | points |
| 2 | Stamina | points |
| 3 | Strength | points |
| 4 | Agility | points |
| 5 | Armor | total armor points |
| 6 | HP5 | health per 5 s |
| 7 | Hit rating (stat table) | rating points |
| 8 | Crit rating (stat table) | rating points |
| 9 | Defense (rating + tooltip defense) | points |
| 10 | Hit % (tooltip) | percent (1 = 1 %) |
| 11 | Crit % (tooltip) | percent |
| 12 | Item level | level (0 if unknown) |
| 13 | Required level | level (0 = none) |
| 14 | Bind type | game bind code: 0 none, 1 on pickup, 2 on equip, 3 on use, 4 quest |
| 15 | Weapon DPS | damage per second (decimal) |
| 16 | Attack power | points |
| 17 | Dodge % | percent |
| 18 | Parry % | percent |
| 19 | Block % | percent |
| 20 | Block value | points |
Records saved before rules version 12 have only positions 1-15; readers must treat missing positions as 0.

## 7. Edge cases and guards
1. Combat: the scanner never runs in combat (paused by `PLAYER_REGEN_DISABLED`, resumed by `PLAYER_REGEN_ENABLED`); `Start` and learning do not start it while `UnitAffectingCombat`. Known quirk: when `Start` returned early because everything was done, the combat events are not registered, so a later learned item processed while combat begins is not paused; harmless (at most 20 + 60 cheap checks per frame).
2. Not-yet-cached data: placeholder names "Item N"/"Item #N" mean not ready; requests time out after 8 s; a timeout never deletes a saved item; at most 12 requests outstanding.
3. Missing APIs: no instant item info → scanning disabled with a message (Explain also needs it: the rewrite should print the "unknown item" line instead of failing); no load-request API → fall back to `GET_ITEM_INFO_RECEIVED` and just re-evaluate; no tooltip API → tooltip stats are 0 and the class check passes; no `C_Container` → bags skipped; no `TooltipDataProcessor` → no tooltip learning.
4. Secret values: learned text and tooltip IDs that are secret are ignored.
5. Errors: tooltip reads are protected calls; every learning handler and event registration is error-isolated; Core calls `Start` through its `Safe` wrapper.
6. Learning after completion runs the completion step again: it re-stamps `foreverChecked` (delaying the daily re-check) but does not re-print the ready line. Keep or fix consciously (open question).
7. A failed server load (success = false) during a re-check removes the saved item, unlike a timeout.
8. The rules version is a saved number: a rewrite that changes any qualifying rule or the record must use a new number (13+) so existing lists are re-checked instead of wiped.
9. Language switch takes effect on the next message (no cached strings).

## 8. Notes for the rewrite
- Must not change: the record layout (6.2), the saved keys in 6.1, the return conventions of `EvaluateLink` (`nil, "notready"`), the plain-function call style of `EvaluateLink` and `WarriorSlotOK` (SpiritWatch calls them without self), `Start(force)` / `Progress()` / `Explain(id)` signatures.
- Game facts with one natural expression: the ID ranges, the `INVTYPE_*` locations, class/subclass numbers, the stat-table key names, the English tooltip phrases. These cannot be "reworded"; describe them as data.
- Safe to change: per-frame budgets (60 / 20 / 12), the 8 s timeout, the 2 s redraw cadence, probe span (±25), chat caps, the internal queue design, debounce delay.
- Suggested: seed the probe list from TRC's own item database (IDs ≥ 200000 in `Data/ItemDB.lua`) instead of `TRM.KnownItems` once that file is dropped (see data-known-items.md).
- Open questions: should a learned item after completion re-stamp `foreverChecked` (7.6)? Should a failed load on re-check delete (7.7)? Tooltip phrases only work on an English client; a localised rewrite could use the game's `ITEM_MOD_*` globals.
