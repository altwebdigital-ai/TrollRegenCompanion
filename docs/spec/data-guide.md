# Guide data (Data/Guide.lua) — behaviour spec
Replaces: Data/Guide.lua 1-243 (whole file).
Status: inherited from Troll Regen Meter: the data file is byte-identical to the original apart from its header line, and its first two lines of code (the memory mark) are Azr's (2.5.7). Every value is a game fact or public guide data, but the selection, order, labels and option texts are the original author's, so the file must be rebuilt (section 9).

## 1. Purpose
Static reference data the rest of the add-on reads: the regen coefficients, the Spirit-per-tick function, random-suffix Spirit hints by level, Spirit enchants by slot, and the buff / consumable categories shown in the Buffs tab, the floating window's buff strip, search, and each saved fight's buff list. It is the first file in the `.toc`, so it also starts the load-time memory marks.

## 2. Behaviour
1. Load-time memory mark: create `TRM.memMarks` if missing and append { "start", current Lua memory in KB } (core-foundation 2.10).
2. Create `TRM.Guide` (a fresh table) holding the five data sets below, and define `TRM.SpiritTick`.
3. The file holds no logic beyond `TRM.SpiritTick` (core-regen-model 2.2).

### 2.1 `TRM.Guide.Formula` (table of named numbers)
| Field | Value | Meaning | Read by |
|---|---|---|---|
| firstSpirit | 50 | Spirit up to which the low slope applies | Core |
| firstCoef | 0.9476 | health per tick per Spirit up to 50 | Core, SpiritTick |
| spiritCoef | 0.758 | health per tick per Spirit past 50 | Core, SpiritTick |
| flatPerTick | 9.48 | flat health per tick past 50 Spirit | Core, SpiritTick |
| trollBonus | 1.2 | Troll racial multiplier (reference only; the live value is the setting) | nobody |
| combatFraction | 0.2 | in-combat share for Trolls (reference only) | nobody |
| tickSeconds | 2.02 | seconds between regen ticks | Core, Smart, UI/HUD, UI/Tabs/Home |
| bloodrageSeconds | 10 | seconds Bloodrage stops Spirit regen | Core |
| nakedSpirit60 | 46 | Spirit of a level-60 Troll warrior with no gear (meaning inferred from the name; nothing reads it) | nobody (dead) |
| targetPctPerMin | 0.25 | guide goal: in-combat regen of 25% of max health per minute | Core, CharacterPanel, Dungeons, UI/Tabs/Buffs, UI/Tabs/Home |
Source: tick length and all coefficients, the Troll values, HP5 and Bloodrage: warrior regen measured from combat logs by the WoWSims Forever team (github.com/wowsims/forever PR #655). The 25%-per-minute goal and the naked-Spirit figure: public guide data (the Regen Troll Warrior Spirit-stacking guide linked in the `.toc` X-Website field).

### 2.2 `TRM.SpiritTick(spirit)`
Health per regen tick from Spirit for a warrior before the Troll bonus: S <= 50 -> 0.9476 S; S > 50 -> 9.48 + 0.758 S; nil counts as 0. Read by Core only.

### 2.3 `TRM.Guide.SuffixRolls` (list, in level order)
Each entry is a positional list: [1] lowest required level, [2] highest required level, [3] Spirit text for big slots, [4] for medium slots, [5] for small slots. Text is a range "a-b", a single number "a", or "-" (no roll). Facts (public guide data):
| Levels | Big | Medium | Small |
|---|---|---|---|
| 5-7 | 1 | 1 | - |
| 8-10 | 1-2 | 1-2 | 1 |
| 11-13 | 2-3 | 2-3 | 1-2 |
| 14-16 | 3-4 | 2-3 | 2 |
| 17-19 | 4-5 | 3-4 | 2-3 |
| 20-22 | 5-6 | 4-5 | 3-4 |
| 23-25 | 6-7 | 5-6 | 3-4 |
| 26-28 | 7-8 | 5-6 | 4-5 |
| 29-31 | 8-9 | 6-7 | 4-5 |
| 32-34 | 9-10 | 7-8 | 5-6 |
| 35-37 | 10-11 | 8-9 | 6 |
| 38-40 | 11-12 | 8-9 | 6-7 |
| 41-43 | 12-13 | 9-10 | 7-8 |
| 44-46 | 13-14 | 10-11 | 7-8 |
| 47-52 | 14-16 | 11-12 | 8-9 |
| 53-55 | 16-17 | 12-13 | 9-10 |
| 56-58 | 17-18 | 13-14 | 9-10 |
| 59-60 | 18-19 | 13-14 | 10-11 |
The suffixes meant are "of the Whale" (Stamina + Spirit) and "of the Boar" (Strength + Spirit).

### 2.4 `TRM.Guide.SuffixSize` (slot key -> column index into a SuffixRolls entry)
3 (big): Head, Chest, Legs, TwoHand. 4 (medium): Shoulder, Hands, Waist, Feet, OneHand, SecondaryHand, Shield. 5 (small): Wrist, Back, Finger0, Finger1, Neck. Slots not listed (trinkets, ranged) get no hint. Slot keys are those of `TRM.Slots` (Gear.lua); the BiS panel maps MainHand -> OneHand and OffHand -> Shield before looking up.
Reader: UI/Book.lua (a helper used by the Gear tab and the BiS tab): when the `showSuffixHints` setting is not false, find the band containing the player's (or plan) level and show the text of the slot's column unless it is "-".

### 2.5 `TRM.Guide.Enchants` (slot key -> list of { name, Spirit, enchanting skill })
Reader: UI/Tabs/Gear.lua shows "name +Spirit" for each entry, joined with commas. The third value is never read.
Facts:
| Slot key | Entries (name, Spirit, skill) |
|---|---|
| Wrist | Minor Spirit 3 (60); Lesser Spirit 4 (120); Spirit 5 (165); Greater Spirit 7 (220); Superior Spirit 9 (270) |
| SecondaryHand | Mighty Spirit, any melee weapon, 22 (300) |
| Shield | Lesser Spirit 3 (130); Spirit 5 (180); Greater Spirit 7 (230); Superior Spirit 9 (280) |
| OneHand | Mighty Spirit, any melee, 22 (300) |
| TwoHand | 2H Lesser Spirit 5 (110); 2H Major Spirit 9 (300); Mighty Spirit 22 (300) |
| Chest | Minor Stats 2 (150); Lesser Stats 2 (200); Stats 3 (245); Greater Stats 4 (300) |
| Feet | Lesser Spirit 4 (190); Spirit 5 (275) |
| Head, Legs | Lesser Arcanum of Voracity (Dire Maul; may not exist on Forever) 8 (0) |

### 2.6 `TRM.Guide.BuffCategories` (ordered list)
Order matters: it is the display order everywhere and the matching priority (first matching non-catch-all category claims an aura).
Entry fields (all optional except key and label):
| Field | Type | Meaning | Read by |
|---|---|---|---|
| key | string | stable id; key into `TRM.buffState` | Buffs, Core, UI/HUD, UI/Book, UI/Tabs/Buffs |
| label | string (EN) | category name; translated on display; saved into each fight's `buffs` list | Buffs, Core, UI/Book, UI/Tabs/Buffs |
| icon | texture path | icon when no aura is active | UI/HUD, UI/Book, UI/Tabs/Buffs |
| ids | spell ID -> true-ish | aura spell IDs that count | Buffs |
| names | aura name -> true | exact aura names that count | Buffs |
| foodText | text pattern | a "Well Fed" aura counts when its tooltip text matches | Buffs |
| text | text pattern | any aura counts when its tooltip text matches | Buffs |
| camp | list of lower-case words | object names on lines of the "Camp Benefits" aura that light this category | Buffs |
| campText | list of text patterns | same, matched as patterns | Buffs |
| options | list of { name, required level, effect text } | what to use when missing; picked = the LAST option whose level <= player level, else the first; all are listed in the Buffs tab tooltip as "name (level)" + effect | Buffs, UI/Tabs/Buffs |
| optional | boolean | hidden unless the `showOptional` setting is on or the buff is active | Buffs, UI/HUD, UI/Tabs/Buffs |
| catchAll | boolean | only gets auras no other category claimed (and may share them with other catch-alls) | Buffs |
| note | string (EN) | extra tooltip line, translated | Buffs, UI/Tabs/Buffs |
| passive | boolean | always active for Trolls, never counted in a fight's buff list (no category uses it today) | Buffs, Core, UI/HUD |
Matching order inside one category (Buffs.lua): spell ID, then exact name, then "Well Fed" + food pattern, then tooltip pattern. Camp lines are matched first, word list then pattern list, each line lighting the first category it fits.

Facts per category (game spell IDs and names; levels and effects are public guide data):
| key | label today | ids | names | camp words / patterns | text / foodText | flags |
|---|---|---|---|---|---|---|
| priest | Divine Spirit / Faction Banner | 14752, 14818, 14819, 27841 (Divine Spirit ranks), 27681 (Prayer of Spirit) | Divine Spirit, Prayer of Spirit | faction banner, spinning wheel, loom / "spirit increased", "increases spirit", "increased spirit" | — | — |
| druid | Mark of the Wild / Enchanted Lute | 1126, 5232, 6756, 5234, 8907, 9884, 9885 (Mark ranks), 21849, 21850 (Gift ranks) | Mark of the Wild, Gift of the Wild | enchanted lute, arcane salvager, arcane forge | — | — |
| kings | Kings / Fish Bowl | 20217, 25898 | Blessing of Kings, Greater Blessing of Kings | fish bowl, fishing rack, fishing hut / "all stats increased by N%" | tooltip "stats increased by N%" | — |
| food | Spirit Food | — | Blessed Sunfruit Juice | — | Well Fed whose tooltip has "Spirit"/"spirit" | — |
| elixir | Spirit Elixir / Scroll | 17535, 10692, 8112, 8113, 8114, 12177 | Elixir of the Sages, Elixir of Sages, Elixir of the Whale, Elixir of Greater Spirit, Elixir of Spirit, Elixir of Lesser Spirit, Elixir of Minor Spirit, Greater Spirit, Lesser Spirit, Minor Spirit, Spiritual Domination, Gizzard Gum, Kreeg's Stout Beatdown, Spirit | — | — | — |
| trollsblood | Troll's Blood (HP5) | 3219, 3222, 3223, 24361 | — | — | tooltip "Health every 5"/"health every 5" | — |
| fortitude | Max Health Elixir | — | Elixir of Minor/Lesser/Greater Fortitude, Elixir of Fortitude, Flask of the Titans, Elixir of the Phalanx, Health II, Greater Health | — | — | optional, note |
| world | World Buffs | 15366, 24425 | Songflower Serenade, Spirit of Zandalar | — | — | optional |
| other | Other Spirit Buffs | — | — | — | tooltip "Spirit"/"spirit" | optional, catchAll, note |
Icons (game texture paths): priest Spell_Holy_DivineSpirit, druid Spell_Nature_Regeneration, kings Spell_Magic_MageArmor, food INV_Misc_Food_15, elixir INV_Potion_06, trollsblood INV_Potion_12, fortitude INV_Potion_44, world Spell_Holy_MindVision, other Spell_Holy_PrayerOfSpirit (all under Interface\Icons).
Options (name, required level, effect) per category, in list order:
- priest: Faction Banner camp object (Tailoring) 1, Spirit while camping; Divine Spirit from a Discipline Priest 30, Spirit up to +40.
- druid: Enchanted Lute camp object (Enchanting) 1, armor, all stats, resistances; Mark of the Wild from a Druid 1, all stats incl. Spirit.
- kings: Fish Bowl camp object (Fishing) 1, all stats +8%; Blessing of Kings from a Paladin 20, all stats +10%.
- food: Cactus Apple Surprise 1 (Sta & Spi +2); Slimy Smoothie 5 (Spi +3); Mrrggl Smrrthle 15 (+5); Calcified Smoothie 25 (+10); Spicy Smoothie 35 (+15); Clamlette Surprise 40 (Sta & Spi +12); Blessed Sunfruit Juice 45 (Spi +10, Argent Dawn Revered); Wicked Smoothie 45 (Spi +20, +5% kill XP, best).
- elixir (preference order, weakest to strongest): Scroll of Spirit 1 (+3); Elixir of Minor Spirit 5 (+3, 30 min); Elixir of Lesser Spirit 25 (+6, 30 min); Scroll of Spirit II 15 (+7); Scroll of Spirit III 30 (+11); Scroll of Spirit IV 45 (+15); Elixir of the Sages 38 (Spi & Int +18, 1 h); Elixir of Greater Spirit 55 (+18, 30 min); Gizzard Gum 45 (+25, 1 h); Elixir of the Whale 55 (+25 and 2% crit, 30 min); Kreeg's Stout Beatdown 55 (+25 Spi, -5 Int, 15 min, Dire Maul).
- trollsblood: Minor Troll's Blood Elixir 6 (HP5 +2, 1 h); Lesser 15 (+6); Troll's Blood Elixir 26 (+12); Major 53 (+20).
- fortitude: Elixir of Minor Fortitude 2 (health +27); Elixir of Lesser Fortitude 25 (+120); Elixir of Fortitude 45 (+200); Flask of the Titans 50 (+1200, 2 h); Elixir of Greater Fortitude 55 (+400); Elixir of the Phalanx 55 (+400 health, +500 armor).
- world: Songflower Serenade (Felwood) 1 (all stats +15); Spirit of Zandalar 1 (all stats +15%).
- other: no options.

## 3. Inputs (WoW API and events)
None at load except the Lua memory counter. All matching inputs (aura names, IDs, tooltip text) are read by Buffs.lua.

## 4. Outputs (frames, texts; EN / PT table)
Visible texts in this file are category labels, notes and option texts; they are shown through the add-on's translator (Data/Locale.lua exact-text table), so each EN text below needs its PT entry there (or the new data should carry EN and PT side by side). Item, spell and object names stay as the game shows them. All rows are (new wording; replaces inherited text).
| Item | EN (new) | PT (new) |
|---|---|---|
| label priest | Spirit buff: Divine Spirit or Faction Banner | Buff de Espírito: Divine Spirit ou Faction Banner |
| label druid | Wild buff: Mark of the Wild or Enchanted Lute | Buff selvagem: Mark of the Wild ou Enchanted Lute |
| label kings | All-stats buff: Kings or Fish Bowl | Buff de todos os atributos: Kings ou Fish Bowl |
| label food | Food with Spirit | Comida com Espírito |
| label elixir | Spirit elixir or scroll | Elixir ou pergaminho de Espírito |
| label trollsblood | HP5 elixir (Troll's Blood) | Elixir de HP5 (Troll's Blood) |
| label fortitude | Max health elixir | Elixir de vida máxima |
| label world | World buffs | Buffs de mundo |
| label other | Any other Spirit aura | Qualquer outra aura de Espírito |
| note fortitude | Optional. A bigger health pool needs more Spirit for the same regen %. | Opcional. Mais vida máxima pede mais Espírito para a mesma % de regen. |
| note other | Catches any other buff whose tooltip mentions Spirit. | Pega qualquer outro buff cuja descrição fala de Espírito. |
| option names (non-item) | Faction Banner camp object (Tailoring); Enchanted Lute camp object (Enchanting); Fish Bowl camp object (Fishing); Divine Spirit from a Discipline Priest; Mark of the Wild from a Druid; Blessing of Kings from a Paladin; Songflower Serenade, Felwood | Faction Banner no acampamento (Alfaiataria); Enchanted Lute no acampamento (Encantamento); Fish Bowl no acampamento (Pesca); Divine Spirit de um Sacerdote de Disciplina; Mark of the Wild de um Druida; Blessing of Kings de um Paladino; Songflower Serenade, Felwood |
| effect pattern Spirit | Spirit +N[, for D] | Espírito +N[, por D] |
| effect pattern two stats | Stamina and Spirit +N / Spirit and Intellect +N | Vigor e Espírito +N / Espírito e Intelecto +N |
| effect camp priest | Spirit while you camp | Espírito enquanto acampa |
| effect priest | Spirit, up to +40 | Espírito, até +40 |
| effect lute | Armor, all stats and resistances | Armadura, todos os atributos e resistências |
| effect druid | All stats, Spirit too | Todos os atributos, Espírito também |
| effect fish bowl / paladin | All stats +8%, Spirit too / All stats +10%, Spirit too | Todos os atributos +8%, Espírito também / +10% |
| effect sunfruit | Spirit +10, needs Argent Dawn Revered | Espírito +10, pede Argent Dawn Reverenciado |
| effect wicked smoothie | Spirit +20 and 5% more kill XP (the best) | Espírito +20 e 5% a mais de XP por abate (o melhor) |
| effect whale | Spirit +25 and crit +2%, for 30 min | Espírito +25 e crítico +2%, por 30 min |
| effect kreeg | Spirit +25, Intellect -5, for 15 min (Dire Maul) | Espírito +25, Intelecto -5, por 15 min (Dire Maul) |
| effect troll's blood | HP5 +N, for 1 h | HP5 +N, por 1 h |
| effect fortitude | Health +N[, for 2 h] / Health +400 and armor +500 | Vida +N[, por 2 h] / Vida +400 e armadura +500 |
| effect world | All stats +15 / All stats +15% | Todos os atributos +15 / Todos os atributos +15% |
| enchant names | use the game's own enchant names (e.g. "Enchant Bracer - Minor Spirit") instead of the shortened ones | same (game names) |
Durations are written "30 min", "1 h", "2 h", "15 min".
Saved fights store the EN label at fight start, so fights saved before the rename keep the old label (shown untranslated).

## 5. Public contract
| Name | Shape | Used by |
|---|---|---|
| `TRM.Guide` | table | 10 files |
| `TRM.Guide.Formula` | 2.1 | Core, CharacterPanel, Dungeons, Smart, UI/HUD, UI/Tabs/Buffs, UI/Tabs/Home |
| `TRM.SpiritTick(S)` | -> number | Core |
| `TRM.Guide.SuffixRolls` | 2.3 positional | UI/Book.lua |
| `TRM.Guide.SuffixSize` | 2.4 | UI/Book.lua |
| `TRM.Guide.Enchants` | 2.5 positional | UI/Tabs/Gear.lua |
| `TRM.Guide.BuffCategories` | 2.6 | Buffs, Core, UI/Book (search), UI/HUD, UI/Tabs/Buffs |
| `TRM.memMarks` | list | created here (core-foundation 2.10) |
Spirit Watch reads none of these directly; it receives regen numbers through `TRM:Model` (**[SW]**, core-regen-model).

## 6. Saved data
None. Indirect: category `label` strings end up in `TrollRegenCompanionCharDB.pulls[i].buffs`.

## 7. Edge cases and guards
1. Positional entries (SuffixRolls, Enchants, options) must keep their element order; readers index by position.
2. A band text "-" means "no hint"; a slot key missing from SuffixSize or Enchants means nothing is shown.
3. Options are not sorted by level: the "best you can use" is the last usable one in list order, so the list order is a preference order.
4. Tooltip patterns are plain text patterns tested on the aura's tooltip lines after the first; the Kings and Camp patterns contain "a number followed by %".

## 8. Notes for the rewrite
- Must not change: table and field names in section 5 and 2.6 (several readers), category keys, column numbering 3/4/5, the Formula numbers.
- Safe to change: labels and texts (use section 4 and update Locale), the option lists' content after re-checking (section 9), adding EN/PT pairs to the data.
- Data problems found while checking (fix during regeneration):
  1. Spell ID 10692 in the elixir category is the Cerebral Cortex Compound buff (Intellect) in wowsims db.json; Gizzard Gum's buff is 10693. The name "Spiritual Domination" currently covers Gizzard Gum.
  2. Chest "Minor Stats" gives +1 to all stats in db.json, not +2.
  3. Head/legs +8 Spirit: db.json lists it as "Lesser Arcane Amalgamation" (effect 1510, quest source), not "Lesser Arcanum of Voracity".
  4. db.json has Spirit enchants the list lacks: "Enchant Off-Hand - Excellent Spirit" (+12), "Enchant Off-Hand - Wisdom" (+5 Spirit), "Enchant Chest - Living Stats" (+4 all).
  5. WoW Forever elixirs in db.json the options lack: "Elixir of Spirit" (+10), "Elixir of Sages" (+25, Forever version); their buff IDs are Forever-specific (1250974, 1250976, 1250978, 1250979, 1250941, 1250981 for Minor, Lesser, normal, Greater Spirit, Sages, Whale) and only match today by name.
  6. Elixir of the Whale shows only Spirit +25 in db.json (no crit).
  7. Enchanting skill numbers are never shown; drop them.
  8. `nakedSpirit60`, Formula `trollBonus` and `combatFraction` are unread.

## 9. Data provenance and regeneration
| Data | Independent source | How to re-derive |
|---|---|---|
| Formula coefficients, tick, Troll values, Bloodrage | WoWSims Forever, github.com/wowsims/forever PR #655 (warrior regen from combat logs) | Read the PR / the merged sim code for the warrior health-regen constants; cross-check in game with the character sheet's "health regen while not in combat" tooltip (docs/solo-research.md shows the formula about 3.5-3.9% above two in-game readings) and with Smart.lua's measured resting ticks. |
| Goal 25%/min, naked Spirit 46 | public guide data (guide in the `.toc` X-Website) | Re-read the guide; naked Spirit can be read in game (base Spirit at 60). |
| Suffix Spirit rolls | wowsims db.json: `randomSuffixes` (Whale/Boar allocations, stat index 13 = Spirit) and each item's `randomSuffixOptions`, `reqLvl`, `scalingOptions["0"].randPropPoints` | Spirit = round(randPropPoints x allocation / 10000). A quick check reproduces the high-level bands (e.g. 59-60: big 19, small 11; 53-55: big 17) but db.json lacks points for many low-level items, so low bands cannot be fully rebuilt from it alone. |
| Enchants | db.json `enchants`: name, `stats[13]` (Spirit), `type` (1 head, 5 chest, 6 wrist, 9 legs, 10 feet, 13 weapon), `extraTypes`, `enchantType` (1 two-hand, 2 shield, 5 off-hand) | Filter enchants with Spirit > 0, map type/enchantType to slot keys, keep the game name. |
| Buff spell IDs and names | game facts | db.json `consumables[].itemEffects[].buffId` gives the buff of every elixir, scroll and food (with `stats`: 13 Spirit, 39 HP5, 29 health, 2 Stamina, 3 Intellect); db.json `spellIcons` has some class buffs (9885, 25898, 27681) but not all ranks; the rest in game: look up each spell ID's name (C_Spell.GetSpellName) and confirm the aura name by casting / receiving it, or with the in-game spell tooltip. |
| Option levels and effects | game facts | Required level at runtime from the item (GetItemInfo min level) for consumables; db.json `consumables[].lvl` is not the required level (e.g. Scroll of Spirit 10, Gizzard Gum 1) and must not be used for it. |
| Camp object words | game text of the WoW Forever "Camp Benefits" aura | Read the aura's tooltip lines in game with each camp object placed. |

Recommendation per data set:
1. Formula: keep (facts with a public, credited source); restate in the new file in the developer's own words; remove the unread fields.
2. SpiritTick: keep (trivial, from the formula).
3. SuffixRolls / SuffixSize: replace. Preferred: compute the hint at runtime from items the gear scanner actually found with a Whale/Boar suffix at the player's level (it already reads real Spirit). Alternative: generate from db.json with a script and validate against in-game items; keep the slot-size mapping only as derived from the item slot.
4. Enchants: regenerate from db.json with a script (it is MIT-licensed data already credited in THIRD_PARTY_LICENSES.txt and used by tools/gen_itemdb.py).
5. BuffCategories: rebuild. Spell IDs and item names are game facts; the category grouping (class buff and its camp equivalent sharing a slot) is a game rule (the camp buff and the class buff do not stack). Regenerate the consumable parts (elixir, troll's blood, fortitude, food options and IDs) from db.json; keep the class-buff IDs as a short hand-checked list; write new labels and effect texts (section 4).

Generator script (suggested `tools/gen_guide.py`, run with `python -I tools/gen_guide.py <db.json>`, writes a generated data file with the MIT notice like Data/ItemDB.lua):
- Inputs: wowsims db.json (items, randomSuffixes, enchants, consumables, spellIcons).
- Enchants: every enchant with stats[13] > 0; output slot key -> list of { game name, Spirit } sorted by Spirit, using the mapping above (weapon enchants without enchantType go to OneHand, SecondaryHand and TwoHand; enchantType 1 TwoHand only; 2 Shield; 5 SecondaryHand and Shield; check enchantType 5's exact meaning in wowsims proto/common.proto); skip phase > 1 unless wanted.
- Consumables: those with stats[13] > 0 (Spirit), stats[39] > 0 (HP5) or stats[29] > 0 (max health), grouped: food (type 3, or Well Fed food), elixir/scroll (Spirit), troll's blood (HP5), fortitude (health). Output per category: ids = all buffIds, names = item names, options = list of { itemID, game name, Spirit/HP5/health amount, duration if known }, ordered by amount then item id. Required level is not written; the add-on reads it from the game at runtime.
- Suffix ranges (if kept static): per required-level band and slot size, min-max of round(randPropPoints x allocation / 10000) over Whale and Boar items; write "-" where no item exists.
- Output shape: the same field names as section 2 so readers do not change (or update the readers in the same change). Class buffs, camp words and labels come from a small hand-written table in the script, not from the old file.
