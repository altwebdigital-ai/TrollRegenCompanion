# BiS set selection (settings, item value, candidates, set builder, hit cap, paper doll fill) — behaviour spec
Replaces: `UI/Tabs/Bis.lua` lines 11-26 and 40-55 (paper-doll slot lists, empty-slot textures, inventory map, set presets' keys, settings), 63-114 (plan level, item value, slot-to-list mapping), 110-235 (candidates, current gear as a set, set builder), 237-334 (hit-cap search, manual pick), 609-619 (slot picker row tooltip head), 693-699 (quality colour of a picker row), 935-944 (paper-doll slot click), 1262-1290 (paper-doll fill), and `TRM:RefreshBisTab` (1452-1456). Status: inherited from Troll Regen Meter (original `UI/Book.lua` ~610-1123, TRM-old `UI/Book.lua` ~637-1168); TRC added the two tank presets, the level-60 plan, tank/tier extra items, the faction filter for tank items, and the mail rule for tank presets.

Out of scope (Azr's own code, specified elsewhere or kept): set-bonus planning over the set, the picker window layout/sorting/columns, the right-hand column (totals, regen lines, notes), the set list rows, the model dressing, the tier progress button.

## 1. Purpose
Pick, for every equipment slot of a warrior, the best item TRC knows of for the chosen goal (regen in combat, gold-farm tanking, group tanking, no epics, 6% hit, or "what I wear"), at the player's level or for a level-60 plan; let the player override any slot by hand; show the result on a paper doll. Other code (SpiritWatch's cheap-item alert, Dungeons' hit check) reuses the builder.

## 2. Behaviour

### 2.1 Slots (game facts)
Paper-doll slot keys and their character inventory slot numbers (WoW inventory slot IDs):

| Key | Inventory slot | Empty-slot texture (`Interface\PaperDoll\UI-PaperDoll-Slot-<name>`) | Doll position |
|---|---|---|---|
| Head | 1 | Head | left 1 |
| Neck | 2 | Neck | left 2 |
| Shoulder | 3 | Shoulder | left 3 |
| Back | 15 | Chest (the game's own character frame uses the Chest texture for the back slot) | left 4 |
| Chest | 5 | Chest | left 5 |
| Wrist | 9 | Wrists | left 6 |
| Hands | 10 | Hands | right 1 |
| Waist | 6 | Waist | right 2 |
| Legs | 7 | Legs | right 3 |
| Feet | 8 | Feet | right 4 |
| Finger0 | 11 | Finger | right 5 |
| Finger1 | 12 | Finger | right 6 |
| Trinket0 | 13 | Trinket | right 7 |
| Trinket1 | 14 | Trinket | right 8 |
| MainHand | 16 | MainHand | bottom 1 |
| OffHand | 17 | SecondaryHand | bottom 2 |
| Ranged | 18 | Ranged | bottom 3 |

Unknown key -> Chest texture. Display order of the set (list, dressing): the left column, then the right column, then MainHand, OffHand, Ranged.

Slot labels come from the gear module's slot list (`TRM.Slots`: "Head", ..., "Ring 1", "Ring 2", "Trinket 1", "Trinket 2"); MainHand / OffHand / Ranged, which are not in that list, are labelled with the game's slot names Main Hand, Off Hand, Ranged (PT via Data/Locale.lua: Mão principal, Mão secundária, À distância).

Which item list a doll slot draws from (gear index pool) and which gear-tab slot it corresponds to:

| Doll key | Pool | Gear-tab slot |
|---|---|---|
| Finger0 / Finger1 | Finger | Finger0 / Finger1 |
| Trinket0 / Trinket1 | Trinket | Trinket0 / Trinket1 |
| MainHand, weapon setting "1h" | OneHand | OneHand |
| MainHand, weapon setting "2h" | TwoHand | TwoHand |
| OffHand | Shield | Shield |
| every other key | same as key | same as key |

### 2.2 Presets (the six sets offered, in button order)
| Preset key (saved) | Ranking used | EN label / description | PT label / description |
|---|---|---|---|
| goldfarm | tank weights, Spirit / HP5 x2, Defense x2 | Gold farm / Solo gold farm, room after room: Spirit, HP5 and Defense count double on top of your Tank weights | Farm de ouro / Farm de ouro solo, sala após sala: Espírito, HP5 e Defesa contam em dobro sobre os seus pesos de tanque |
| raid | tank weights, Spirit / HP5 x0.25, Defense x1 | Raid / Dungeon / Tanking a group: your Tank weights (Stamina, armor, Defense, avoidance, block); Spirit and HP5 count a quarter | Raide / Masmorra / Tanquear em grupo: os seus pesos de tanque (Vigor, armadura, Defesa, esquiva, bloqueio); Espírito e HP5 contam um quarto |
| current | none: the equipped items | (new wording) What I wear / Your equipped items, as the baseline to compare the other sets with | O que eu uso / Os seus itens equipados, como base para comparar os outros conjuntos |
| combat | in-combat regen | (new wording) In-combat regen / The most health regained while fighting; HP5 is weighed by what it gives in combat | Regen em combate / A maior recuperação de vida lutando; o HP5 pesa pelo que rende em combate |
| noepic | in-combat regen, epics excluded | (new wording) Rares and below / The most in-combat regen without any epic item | Até raros / A maior regen em combate sem nenhum item épico |
| hit | in-combat regen, then reach 6% hit | (new wording) 6% hit / The most in-combat regen that keeps 6% hit, what level 62 dungeon bosses require | 6% de acerto / A maior regen em combate mantendo 6% de acerto, o que os chefes de masmorra de nível 62 exigem |

The "current", "combat", "noepic", "hit" labels and descriptions came verbatim from Troll Regen Meter: use the new wording. "Gold farm" and "Raid / Dungeon" are Azr's. The keys stay as they are (saved data).

### 2.3 Settings (`TRM:BisSettings()`)
Returns the character's gear settings table (`TrollRegenCompanionCharDB.gear`, the same table `TRM:GearSettings()` returns, created with its own defaults by the gear module), after normalising the BiS keys in place (so they are saved):

| Key | Type / values | Default | Rule |
|---|---|---|---|
| bisWeapon | "1h" or "2h" | "1h" | set if missing |
| bisPreset | one of the six preset keys | "combat" | set if missing; legacy value "guide" (2.4.2 button, removed in 2.4.3) becomes "raid" |
| bisMode | "goldfarm", "raid" or "combat" | — | derived on every call: the preset if it is goldfarm or raid, else "combat". (A "score" mode — rank by the overall gear score — is still understood by the value and pick rules but is never produced; may be dropped.) |
| bisNoEpic | true or nil | — | derived: true only for preset noepic, else removed |
| bisHitCap | 6 or nil | — | derived: 6 (percent) only for preset hit, else removed |
| bisLevel60 | true or nil | nil | the "Level 60" switch (toggled by the tab; turning it on while preset is current switches preset to combat) |
| bisPicks | table: pick key -> item ID (number) | created as empty table by the builder | the player's manual picks. Pick key = the doll key, except MainHand which is stored per weapon setting: "MainHand1h" or "MainHand2h" |

Also read from the same table (owned by the gear module): `hidden` (item ID -> true: items the player hid), `capLeather` (boolean, default true), `allow` (weapon/armor type switches, via `TRM:ItemTypeAllowed`).

Plan level (`TRM:BisLevel()`): the player's level, or, with bisLevel60 on, max(player level, 60). `TRM.BIS_PLAN_LEVEL` = 60.

### 2.4 Value of one item for the chosen mode
Model numbers come from `TRM:Model(100, 0)` (regen model at 100 Spirit, no HP5, including the player's measured calibration factor): per point of Spirit, in-combat hp/s and out-of-combat hp/s.

Regen modes (combat; also noepic and hit, which use mode combat):
1. value = Spirit + HP5 x W + 0.001 x (overall gear score of the item, `TRM:ItemScore`), where W = 0.2 / (in-combat hp/s per Spirit).
2. Why 0.2: 1 HP5 gives 1/5 = 0.2 hp/s in and out of combat. W converts HP5 into "Spirit worth".
3. If the per-Spirit value is 0 (a non-Troll gets no Spirit regen in combat), W = 2.
4. The 0.001 x score term only breaks ties between items of equal regen in favour of the stronger item.
5. Worked figure (game measurements, WoWSims Forever team, github.com/wowsims/forever PR #655): above 50 Spirit each Spirit adds 0.758 health per tick before racial; Troll Regeneration x1.2; 20% continues in combat; one tick every 2.02 s. So per Spirit in combat = 0.758 x 1.2 x 0.2 / 2.02 ≈ 0.0901 hp/s, and W ≈ 2.22 (with calibration factor 1). Out of combat per Spirit = 0.758 x 1.2 / 2.02 ≈ 0.450 hp/s.

Tank modes (goldfarm, raid):
6. If the player's tank weights are unavailable, value = overall gear score.
7. Else value = DPS x (Regen DPS weight) + sum over every tank weight except DPS of (item's stat x weight x multiplier), multiplier = Spirit factor for Spirit and HP5 (goldfarm 2, raid 0.25), Defense factor for Defense (goldfarm 2, raid 1), 1 for every other stat.

### 2.5 Candidates for a doll slot (`TRM:BisCandidates(key)`)
Returns an array of item tables, best first (value descending); each returned item gets its value stored on it as `bisValue` (the item tables are shared with the gear index: the value is overwritten on each call).
1. OffHand with weapon setting "2h": empty array.
2. Source list: the gear index list for the slot's pool (`TRM:BuildGearIndex()`).
3. Tank modes only: append the tank item list's items for that pool (`TRM.TankBis:ForPool(pool)`, which also returns how many are still loading -> stored as `TRM.tankBisPending`) and the Tier 0 / 0.5 pieces for that pool (`TRM.Tiers:ItemsForPool(pool)`, loading count added to `TRM.tierBisPending`). Duplicates by item ID are dropped, gear-index entries first.
4. Keep an item only if all hold (level = plan level, 2.3):
   a. not hidden by the player;
   b. item level requirement (`level`) <= plan level;
   c. not (noepic and quality >= 4 (epic));
   d. not raid loot (`TRM:RaidHidden`: raid drops are not revealed on WoW Forever, always hidden);
   e. not (plan level >= 40 and armor type Mail and the mode is not a tank mode) — warriors go plate at 40 for regen sets; tank sets keep mail (tank staples such as Savage Gladiator Chain are mail);
   f. not (plan level >= 40 and armor type Leather and capLeather on) (40 = `TRM.LEATHER_MAX_LEVEL`);
   g. its weapon/armor type is allowed (`TRM:ItemTypeAllowed`);
   h. its name does not contain the other faction's Alterac Valley faction name: "Stormpike" for a Horde player, "Frostwolf" for an Alliance player (plain substring);
   i. the tank item list does not mark it as the other faction's (`TRM.TankBis:WrongFaction(id)`).
5. Sort by value, highest first.

### 2.6 What the player wears, as a set (`TRM:CurrentGearSet()`)
For each doll key with an item in its inventory slot: an item table from the item link's stats (`TRM:LinkStats(link)`), plus `id` (from the link), `link`, `name` (or "?" if not cached), `quality`, `icon` (the inventory texture), `source` (the gear index's known source for that ID, else `TRM.SourceFor(id)`), and `current = true`. Totals: Spirit, HP5, hit % summed over those items. Returns (set, spi, hp5, {}, hit) — same shape as the builder (2.7) with an empty manual-pick table.

### 2.7 Building the set (`TRM:BuildBisSet()`)
1. Reset `TRM.tierBisPending` to 0.
2. Read settings (2.3). Preset current: return `TRM:CurrentGearSet()`.
3. Ensure `bisPicks` exists.
4. Picking one slot (key, and an item ID to avoid):
   a. candidates = 2.5 for the key;
   b. if the player has a manual pick for this pick key and that ID is among the candidates, take it and mark the slot "mine" (the avoid rule does not apply to a manual pick);
   c. (mode "score" only, never produced today: take the gear module's best for the matching gear-tab slot at the plan level if it is not the avoided ID);
   d. else take the first candidate whose ID is not the avoided one;
   e. else the slot stays empty.
5. Order: Head, Neck, Shoulder, Back, Chest, Wrist, Hands, Waist, Legs, Feet, Ranged; Finger0; Finger1 avoiding Finger0's ID; Trinket0; Trinket1 avoiding Trinket0's ID; MainHand; OffHand only with weapon setting "1h". (So two rings or two trinkets are never the same item unless the player picked it by hand in both.)
6. Preset hit: run the hit-cap search (2.8) over the set.
7. Totals over the final set: Spirit, HP5, hit % (missing stats count 0).
8. Returns five values:

| # | Value | Shape |
|---|---|---|
| 1 | set | table keyed by doll key string ("Head", ..., "Finger0", "Trinket1", "MainHand", "OffHand", "Ranged") -> item table. Empty slots are absent. |
| 2 | spi | number, Spirit summed over the set |
| 3 | hp5 | number, HP5 summed |
| 4 | mine | table doll key -> true for slots filled by a manual pick (empty for preset current) |
| 5 | hit | number, hit % summed |

Item table fields callers read: `id` (number, always present) **[SW]**, `link` (may be absent: use "item:<id>"), `name`, `quality`, `icon`, `level`, `estimated` (level estimated from item level), `spi`, `hp5`, `sta`, `def`, `armor`, `blockValue`, `hitPct`, `dps`, `source`, `static` (stats from TRC's list, game has not sent the item), `bisValue`, `current` (preset current only). Stats that are 0 may be missing and read as 0.

SpiritWatch (Market.lua) calls it through pcall with the add-on table as self, at most once per 60 s, takes only the first return, accepts it only if it is a table, iterates all its values and collects every value that is a table with an `id` field, as the IDs of the player's BiS items (for "BiS item cheap on the AH" alerts). It also works with the preset current (returns worn items).

Dungeons.lua calls `TRM:CurrentGearSet()` and reads the 5th return (hit %).

### 2.8 Hit-cap search (preset hit)
Goal: reach the hit target (bisHitCap, 6%) losing the least total value; if unreachable, take the most hit possible.
1. Groups of choices:
   a. Single slots, in this order: Head, Neck, Shoulder, Back, Chest, Wrist, Hands, Waist, Legs, Feet, Ranged, MainHand, and OffHand when "1h". A slot with no current item and no candidates is skipped. A slot filled by a manual pick has one choice: that item. Else the choices are the current item plus every candidate with hit > 0 (no ID twice).
   b. Rings (Finger0 + Finger1) and trinkets (Trinket0 + Trinket1) as pairs: if either slot of the pair is a manual pick, both are treated as single slots (a.). Else candidates = the first 4 of the slot's ranked list plus every other candidate with hit > 0 (no ID twice); choices = every unordered pair of two different candidates (first of the pair to slot 0, second to slot 1); if there are no pairs but one candidate exists, the choice is that one item alone (slot 0).
2. Hit of an item in tenths of a percent = round(hit % x 10). Totals above 200 (20%) count as 200.
3. Search: keep, for every reachable hit total, the best value sum; go through the groups in order, combining each kept total with each choice of the group. For equal value at the same total keep the first found (any deterministic tie rule is acceptable).
4. Pick the best value among totals >= target x 10 (60); if none reaches it, the state with the highest hit total.
5. Write the chosen items back into the set (pairs: first to slot 0, second to slot 1). The manual-pick flags are not changed. Totals (2.7 step 7) are computed after this.
6. Value of an item = its stored bisValue (computed if missing).
Known quirk to keep or fix (owner choice): when one ring is a manual pick, the other ring's single-slot choices may include the same item ID (a unique ring twice).

### 2.9 Manual pick (`TRM:SetBisPick(key, id)`)
Store `id` (nil clears) under the pick key (2.3), then refresh the BiS tab if it is open. Only Bis.lua calls it (picker row click, picker "Auto" button, right-click on a doll slot or a list row).

### 2.10 Refresh entry (`TRM:RefreshBisTab()`)
If the Companion window is shown and its current tab is `bis`, repaint the BiS page through the error wrapper (label: "BiS tab", see 4). Otherwise nothing. Called after every settings change of the tab.

### 2.11 UI pieces in scope
Paper-doll slot click:
1. Shift-click (the game's "chat link" modifier): put the item's link in the chat box (link, else the cached link for the ID). Ctrl-click (the game's "dress up" modifier): try the item on in the dressing room. Either one ends the click.
2. Preset current: plain clicks do nothing (it is the player's own gear).
3. Right-click: clear the slot's manual pick (back to automatic).
4. Left-click: open the slot picker next to the slot (top-left of the picker at the slot's top-right, 6 units right); clicking the slot whose picker is already open closes it.
5. Slots accept left and right button clicks.

Paper-doll fill (on every refresh, for every doll slot):
6. The slot remembers its item (or none). A small check mark (game texture `Interface\Buttons\UI-CheckBox-Check`, 12 x 12, at the top-right corner, 4 units outside) shows when the slot is a manual pick.
7. OffHand at alpha 0.35 when the weapon setting is "2h"; every slot else alpha 1.
8. With an item: icon = item icon (fallback `Interface\Icons\INV_Misc_QuestionMark`), not desaturated; frame colour = the item's quality colour (game `GetItemQualityColor(quality or 1)`; dark grey 0.3/0.3/0.3 if the API is missing), solid.
9. Without: icon = the slot's empty-slot texture (2.1); frame solid black.
10. (Tier 0 / 0.5 tag on the icon: Azr's, out of scope.)

Slot picker row (tooltip head and name colour):
11. Tooltip anchored to the right of the row. An item the game has not sent yet (`static`): its name only, in rare blue (0, 0.44, 0.87). Else the game's item tooltip for "item:<id>".
12. If the item has a source: a two-column line, label (gold 1, 0.82, 0) and the source text translated to the current language (white). Label text in 4.
13. (The rest of the tooltip — tier lines, set-bonus lines, click hint — is Azr's, out of scope.)
14. Name colour on the row: the item quality's colour code from the game (`GetItemQualityColor(quality or 1)`, 4th return), white if unavailable. The item icon is shown inline at 14 x 14, cropped 5..59 of 64 px.

## 3. Inputs (WoW API and events)
1. UnitLevel("player"), UnitFactionGroup("player").
2. GetInventoryItemLink / GetInventoryItemTexture ("player", slot).
3. Item info through the add-on's API table (`TRM.API.GetItemInfo`, `TRM.API.GetItemQualityColor`, which falls back to `Item.GetItemQualityColor` on clients without the global).
4. IsModifiedClick("CHATLINK"/"DRESSUP"), ChatEdit_InsertLink, DressUpItemLink.
5. Add-on modules: `TRM:GearSettings`, `TRM:BuildGearIndex`, `TRM:Model`, `TRM:ItemScore`, `TRM:TankWeights`, `TRM:Weights`, `TRM:RaidHidden`, `TRM:ItemTypeAllowed`, `TRM:LinkStats`, `TRM.SourceFor`, `TRM.gearIndexById`, `TRM:BestForSlot` (score mode only), `TRM.TankBis` (ForPool, WrongFaction), `TRM.Tiers` (ItemsForPool).
6. No events of its own; the tab refreshes through the window.

## 4. Outputs (frames, texts; EN / PT table)
| Where | EN | PT | Note |
|---|---|---|---|
| Preset labels and descriptions | see 2.2 | see 2.2 | four presets: (new wording; replaces inherited text) |
| Picker row tooltip: source label | Where from | Origem | (new wording; replaces inherited text "Source" / "Fonte"). If the owner prefers one word everywhere, the Gear finder's column header "Source" (Azr's) may stay. |
| Slot labels Main Hand / Off Hand / Ranged | Main Hand, Off Hand, Ranged | Mão principal, Mão secundária, À distância | game slot names (the game's own words; best taken from the game's global strings for the slot types). Cannot be reworded meaningfully. |
| Error label of the tab refresh (chat, through the wrapper) | error in BiS tab: <error> | (wrapper prints English) | (new wording; replaces inherited label "bis tab") |

Adjacent inherited strings in Bis.lua outside these ranges (for whoever specs the picker / tooltip / header; listed so none is missed): "Auto (best)" -> new "Automatic" / "Automático"; "<slot>: pick an item" -> new "<slot>: choose an item" / "<slot>: escolha um item"; "Nothing found for this slot at your level yet." -> new "No item known for this slot at your level so far." / "Nenhum item conhecido para este espaço no seu nível até agora."; "Reset swaps" -> new "Undo my picks" / "Desfazer escolhas"; "1H + Shield" -> new "One-hand + shield" / "Uma mão + escudo"; "Two-Hand" is the game's slot name (keep); "Equip: Restores %s health per 5 sec." is the game's own tooltip line for HP5 (keep, or use the game's global string); "BiS Set" page title (see book-pieces.md).

## 5. Public contract
| Name | Args | Returns | Side effects | Used by |
|---|---|---|---|---|
| `TRM:BuildBisSet()` | — | set, spi, hp5, mine, hit (2.7) | normalises settings; resets/updates `tierBisPending`, `tankBisPending`; writes `bisValue` on items; may create `bisPicks` | **[SW]** SpiritWatch/Market.lua (first return; reads `.id`); UI/Tabs/Bis.lua |
| `TRM:CurrentGearSet()` | — | set, spi, hp5, {}, hit | — | Dungeons.lua (5th return), UI/Tabs/Bis.lua |
| `TRM:BisSettings()` | — | the character gear settings table (2.3) | normalises BiS keys in place | UI/Tabs/Bis.lua only |
| `TRM:BisLevel()` | — | number | — | UI/Tabs/Bis.lua only |
| `TRM.BIS_PLAN_LEVEL` | — | 60 | — | UI/Tabs/Bis.lua only |
| `TRM:BisCandidates(key)` | doll key | array of items, value descending | writes `bisValue`; may set `tankBisPending`, add to `tierBisPending` | UI/Tabs/Bis.lua only |
| `TRM:ApplyHitCap(set, mine, g)` | set, manual-pick flags, settings | nothing (changes `set`) | — | UI/Tabs/Bis.lua only (may become private) |
| `TRM:SetBisPick(key, id)` | doll key, number or nil | — | saves pick; refreshes tab | UI/Tabs/Bis.lua only |
| `TRM:RefreshBisTab()` | — | — | repaints | UI/Tabs/Bis.lua only |
| `TRM.tankBisPending`, `TRM.tierBisPending` | — | numbers (items still loading) | — | UI/Tabs/Bis.lua (loading note) |
| `TRM.BookUI.BuildBis`, `TRM.BookUI.RefreshBis` | page frame | — | — | UI/Book.lua (tab registry) |
| `TRM.BookUI.picker` | the picker frame | — | — | UI/Book.lua hides it |
| item field `bisValue` | number | — | — | UI/Tabs/Bis.lua (picker bar, sorting) |

## 6. Saved data
`TrollRegenCompanionCharDB.gear` (per character):
| Key | Type | Default | Written by |
|---|---|---|---|
| bisWeapon | "1h" / "2h" | "1h" | settings normaliser; weapon switch |
| bisPreset | "goldfarm" / "raid" / "current" / "combat" / "noepic" / "hit" | "combat" | normaliser (migrates "guide" -> "raid"); preset buttons; Level 60 switch (current -> combat); empty-state button |
| bisMode | "goldfarm" / "raid" / "combat" | derived | normaliser (every call) |
| bisNoEpic | true / absent | derived | normaliser (deletes when not noepic) |
| bisHitCap | 6 / absent | derived | normaliser (deletes when not hit) |
| bisLevel60 | true / absent | absent | Level 60 switch (deletes when off); empty-state "plan level 60" button |
| bisPicks | { [pickKey] = itemID } | {} | builder creates; SetBisPick; "Reset" empties it |

Pick keys: Head, Neck, Shoulder, Back, Chest, Wrist, Hands, Waist, Legs, Feet, Finger0, Finger1, Trinket0, Trinket1, MainHand1h, MainHand2h, OffHand, Ranged. Read-only here: `hidden`, `capLeather`, `allow`.

A rewrite may stop writing the derived keys, but must accept tables that contain them and must keep "guide" -> "raid".

## 7. Edge cases and guards
1. Item data not cached: candidates come from the gear index and tank/tier lists, which only hold items the game has sent (or stored `static` items); the loading counts tell the tab to say "Loading n...". The builder never waits.
2. A manual pick that is no longer a candidate (level, filters, faction, hidden) is ignored silently; the automatic choice is used and the slot is not marked mine. The saved pick stays.
3. Weapon setting switch keeps separate main-hand picks per setting.
4. OffHand never filled with "2h"; the hit search adds OffHand only with "1h".
5. Non-Troll (no regen in combat): HP5 worth falls back to 2 Spirit.
6. Tank weights missing (spec-compare module absent): tank presets rank by the overall gear score.
7. Preset current with an empty inventory: empty set, totals 0.
8. Errors: the tab refresh runs through the add-on's error wrapper; SpiritWatch wraps the builder in pcall.
9. No combat restrictions; no secret values involved (inventory links and levels are plain).

## 8. Notes for the rewrite
1. Must not change: `TRM:BuildBisSet()` name, no-argument call with the add-on table as self, first return = table keyed by slot whose values are item tables with numeric `id` **[SW]**; the five-value return order; `TRM:CurrentGearSet()` 5th return = hit %; the saved keys and values in 6 (including MainHand1h / MainHand2h and the "guide" migration); the filters in 2.5; the value formulas in 2.4 and their factors (2, 2, 0.25, 1, 0.2, 0.001, fallback 2); the slot order and the ring/trinket no-duplicate rule; the hit target 6% and the 20% cap of the search; inventory slot numbers and empty textures (game facts).
2. Safe to change: internal helpers and their names, the search algorithm (any method that returns the same optimum: best value at >= target, else most hit), tie rules among equal values, whether `ApplyHitCap` / `BisCandidates` stay public (only Bis.lua uses them).
3. Cannot be cleanly rewritten: inventory slot IDs, empty-slot texture names, game slot names, "Stormpike"/"Frostwolf" (game faction names), the regen coefficients (game measurements).
4. Open question: should the ring/trinket duplicate quirk with manual picks (2.8) be fixed? Not visible in normal use.
