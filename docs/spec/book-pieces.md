# Companion window: tab/page registry, open and refresh, suffix-roll helper — behaviour spec
Replaces: `UI/Book.lua` lines 28-56 (tab and page registries, Spirit-suffix roll lookup and its names line, small header-text helper, their export), plus the contract of `TRM:OpenBook`, `TRM:RefreshBook`, `TRM:RefreshBookUnsafe` and the tab build/refresh hooks (lines 126-223, 955-1058). Status: the registries, the suffix lookup, the names line and the header helper are inherited from Troll Regen Meter (TRM-old, `UI/Book.lua` 9-33; the original had the registries and the header helper); OpenBook / RefreshBook keep the inherited call shape with Azr's additions (keepOpen, last tab, lazy build, "ah" redirect). The window shell (header, sidebar drawing, search, resize, tips strip) is Azr's and is not part of this spec except where it touches the registry.

## 1. Purpose
1. One window (the "Companion") with a sidebar of tabs; each tab owns one page frame. Tab files (UI/Tabs/*.lua) register how to build and refresh their page; the window builds a page the first time it is shown.
2. One entry point to open the window on a tab (used by slash commands, the HUD, buttons across the add-on, and SpiritWatch), and one to repaint the open tab.
3. A shared lookup: the Spirit range that random-suffix green items ("of the Whale", "of the Boar") roll on a slot at a level.

## 2. Behaviour

### 2.1 Tab keys (registry)
Tabs in sidebar order, grouped (group label shown in capitals above each group):

| Key | EN label | PT label | Icon (game texture) | Group |
|---|---|---|---|---|
| home | Home | Início | Interface\Icons\Spell_Nature_Regenerate | Regen / Regen |
| pulls | Pulls (see 4: new wording "Fights") | Lutas | Interface\Icons\INV_Misc_PocketWatch_01 | Regen |
| buffs | Buffs & Food | Buffs e comida | Interface\Icons\Spell_Nature_Regeneration | Regen |
| gear | Gear finder | Achar equipamento | Interface\Icons\INV_Chest_Plate06 | Gear / Equipamento |
| bis | BiS Set (see 4: new wording "Best set") | Melhor conjunto | Interface\Icons\INV_Misc_Book_09 | Gear |
| upgrades | Easy upgrades | Melhorias fáceis | Interface\Icons\INV_Misc_Bag_10 | Gear |
| wishlist | Wishlist | Lista de desejos | Interface\Icons\INV_Misc_Note_01 | Gear |
| calc | Calculator | Calculadora | Interface\Icons\INV_Misc_Gear_01 | Gear |
| dungeons | Dungeons | Masmorras | Interface\Icons\INV_Misc_Map_01 | Dungeons & talents / Masmorras e talentos |
| farm | Target farm | Alvo de farm | Interface\Icons\INV_Misc_Coin_02 | Dungeons & talents |
| talents | Talents | Talentos | Interface\Icons\Ability_Warrior_DefensiveStance | Dungeons & talents |
| tips | Tips & analysis | Dicas e análises | Interface\Icons\INV_Misc_Book_09 | Help / Ajuda |
| commands | Commands | Comandos | Interface\Icons\INV_Misc_Book_11 | Help |
| changelog | Changelog | Novidades | Interface\Icons\INV_Scroll_03 | Help |

Pseudo keys:
1. `ah` — never a page: any request to show it opens SpiritWatch instead (`TRM:OpenSpiritWatch()`), and the Companion is not touched.
2. `settings` — the sidebar's pinned Settings entry (not a page; it closes the window and opens the options on the current tab). It only has a sidebar tooltip.
3. Any other unknown key shows `home`.

### 2.2 How a tab file registers its page
1. When the window is first created, it creates one empty, hidden page frame per tab key (all the same rectangle: right of the sidebar, under the header). The set of page frames is shared as `TRM.BookUI.pages` (key -> frame) and also published as `TRM.bookPages`. Tab buttons are kept in `TRM.BookUI.tabs` (key -> button).
2. A tab file publishes two functions on `TRM.BookUI` (the shared window table):
   - a builder, called once with the empty page frame, that creates the page's contents;
   - a refresher, called with the page frame whenever the tab must repaint.
3. Builder / refresher names per key (the window looks them up by these names):

| Key | Builder | Refresher |
|---|---|---|
| home | BuildHome | RefreshHome |
| pulls | BuildPulls | RefreshPulls |
| buffs | BuildBuffs | RefreshBuffs |
| gear | BuildGear | (none: the window calls `TRM:RefreshGearTabUnsafe()`) |
| bis | BuildBis | RefreshBis |
| upgrades | BuildUpgrades | RefreshUpgrades |
| wishlist | BuildWishlist | RefreshWishlist |
| calc | BuildCalculator | RefreshCalculator |
| dungeons | BuildDungeons | RefreshDungeons |
| farm | BuildFarm | RefreshFarm (optional: skipped when absent) |
| talents | BuildTalents | RefreshTalents |
| tips | BuildTips | RefreshTips |
| commands | BuildCommands | RefreshCommands |
| changelog | BuildChangelog | RefreshChangelog |

Lazy build (`TRM.BookUI.EnsureTab(key)` -> true when the page is built and usable):
4. No window or no key: false. Already attempted: true unless that attempt failed.
5. First attempt: mark it attempted, measure Lua memory before, then:
   a. no builder published (the tab's file did not load — a file added by an update needs a full game restart, /reload does not read new files): mark broken and show an empty-state message on the page (strings in 4);
   b. else run the builder through the add-on's error wrapper with label "<key> tab"; if it errors, mark broken and show the error empty state raised 20 frame levels above the page (over whatever was half built);
   c. record the memory used (KB, never below 0) in `TRM.BookUI.buildKB[key]` (read by Optimize.lua's memory report).
6. `TRM.BookUI.IsBuilt(key)`: true only when attempted and not broken.
7. The attempted / broken / memory tables are reset whenever the window is rebuilt (theme change), so the new window builds lazily again.

### 2.3 Showing a tab
Showing tab `key` (from a sidebar click, OpenBook, or rebuild):
1. `ah` -> open SpiritWatch; stop.
2. Unknown key -> `home`.
3. Hide the BiS slot picker unless the key is `bis`; hide the search results.
4. Build the page if needed (2.2).
5. Show only that page; mark only that tab button selected; that tab's group label at full opacity, other group labels at 0.8.
6. Remember it as the window's current tab; save it account-wide (`bookLastTab`); mark it visited for this character (`visited[key] = true`, read by Home's getting-started steps).
7. Pick the footer tip for that tab (next tip in rotation for the tab; hidden when the tab has none).
8. Refresh (2.5).

### 2.4 `TRM:OpenBook(tab, keepOpen)`
| Arg | Type | Meaning |
|---|---|---|
| tab | string key or nil | tab to show; nil = "where it was" |
| keepOpen | boolean or nil | true: never toggle the window closed |

1. `tab == "ah"`: open SpiritWatch, return (the Companion stays as it is).
2. First call ever (this session): create the window, then apply the saved text scale (`bookScale`, default 1).
3. Toggle: if keepOpen is not true AND the window is shown AND (tab is nil OR tab is already the current tab) -> hide the window and return.
4. Otherwise show the window, raise it, and show tab = `tab`, else the window's current tab, else the last tab saved account-wide if it is a known page key, else `home`.
5. Then, once per add-on version, show the "what's new" card over the window (if the Help tab file published it), through the error wrapper.
6. No return value.

Who calls it and how:
| Caller | Call |
|---|---|
| SpiritWatch `UI.lua` ("Open in Troll Regen" button on an item) | **[SW]** `OpenBook("wishlist", true)` when the item is on the TRC wishlist, else `OpenBook("gear", true)`; called through SpiritWatch's own error wrapper; SpiritWatch shows the button only when `OpenBook` exists. Result: the Companion opens (or stays open) on that tab; never closes. |
| Core.lua `/trc` with no argument, `/trc companion`, `/trc open`; Minimap.lua click; UI/HUD.lua book icon | `OpenBook()` (toggle, last tab) |
| Core.lua `/trc news` (clears `newsSeen` first so the what's-new card shows again) | `OpenBook("home", true)` |
| Core.lua `/trc <tab>` (pulls, log->pulls, buffs, gear, bis, ah, dungeons, dungeon->dungeons, target->farm, home, wishlist, wish->wishlist, talents, talent->talents, commands, help->commands, changelog, upgrades, farm) | `OpenBook(tab)` (toggles if that tab is already open) |
| CharacterPanel.lua tab, Options.lua button | `OpenBook(nil, true)` |
| Options.lua on close (reopen where you were), UI/Guide.lua links | `OpenBook(tab, true)` |
| UI/HUD.lua shortcut icons | `OpenBook("home"/"pulls"/"buffs"/"gear"/"bis"/"dungeons", true)`; buff icons `OpenBook("buffs")` |
| Insights.lua actions, Wishlist.lua toast, Wishlist tab empty state | `OpenBook("buffs")`, `OpenBook("gear")`, `OpenBook("wishlist")`, `OpenBook("upgrades")` |
| Tabs (Home, Farm, Gear, Help, Pulls, Dungeons via ShowBoss) | `OpenBook(key, true)` |
| Book search results | `OpenBook(key, true)` |

### 2.5 `TRM:RefreshBook()` and `TRM:RefreshBookUnsafe()`
1. RefreshBook: if the window does not exist or is hidden, do nothing. Else run RefreshBookUnsafe through the error wrapper with label "Companion window" (see 4).
2. RefreshBookUnsafe:
   a. apply the language to the shell (tab labels EN/PT, header tag line, search placeholder);
   b. make sure the current tab is built (2.2); if it is broken or cannot build, stop (its message stays; refreshing would only fail again);
   c. call the current tab's refresher with its page (gear: `TRM:RefreshGearTabUnsafe()`; farm: only if published).
3. Callers fire RefreshBook freely (settings changes, scans, pulls ending, wishlist changes, talent events): it must stay cheap when the window is closed.
4. Talent events: on CHARACTER_POINTS_CHANGED and PLAYER_TALENT_UPDATE (the latter registered only if the client knows it), refresh when the open tab is `talents`.
5. `TRM:RefreshBuffsTab()`: refresh the buffs page only when the window is shown on `buffs` (error label "buffs tab").

### 2.6 Spirit-suffix roll lookup (`TRM.BookUI.SuffixRoll(key, level)`)
Returns the Spirit range text random-suffix items roll on a slot at a level, or nil.
1. If the account option "suffix hints" is off (`showSuffixHints == false`), return nil.
2. Slot key mapping: BiS paper keys `MainHand` -> `OneHand`, `OffHand` -> `Shield`; every other key is used as is (gear-tab slot keys, and `TwoHand` which the BiS tab passes for a two-hander).
3. Slot size class (data `TRM.Guide.SuffixSize`): big = Head, Chest, Legs, TwoHand; medium = Shoulder, Hands, Waist, Feet, OneHand, SecondaryHand, Shield; small = Wrist, Back, Finger0, Finger1, Neck. Keys not listed (Trinket0/1, Ranged) -> nil.
4. Level band (data `TRM.Guide.SuffixRolls`, public guide data): the first band whose min <= level <= max gives the text for that size class. A "-" entry, or a level in no band (below 5, above 60), -> nil.
5. Band table (Spirit per size class; source: public guide data, stored in `Data/Guide.lua`):

| Levels | big | medium | small |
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

(The table lives in the data file and is not part of this module; it is shown so the behaviour is checkable.)

6. `TRM.BookUI.SUFFIX_NAMES`: one coloured line naming the two suffix families, shown after "Spirit suffixes:" in the Gear finder notes and the BiS slot tooltips. Item suffix names are game item names and stay English in both languages; the stat names are translated. New wording in 4.

### 2.7 Header-text helper (`TRM.BookUI.Header(parent, text, x, y)`)
Creates a normal-size game-font text (skin text, so it translates) at the parent's top-left offset (x, y) and returns it. No file uses it today; the rewrite may drop it.

## 3. Inputs (WoW API and events)
1. CreateFrame / Skin builders for the window and page frames; UISpecialFrames (Escape closes the window, frame name `TrollRegenCompanionBook`).
2. collectgarbage("count") for the per-tab build memory.
3. Events: CHARACTER_POINTS_CHANGED, PLAYER_TALENT_UPDATE (pcall-registered).
4. Saved settings read: `lang`, `showSuffixHints`, `bookLastTab`, `bookScale`.

## 4. Outputs (frames, texts; EN / PT table)
| Where | EN | PT | Note |
|---|---|---|---|
| Spirit suffix names line (Gear notes, BiS tooltips) | green `"of the Whale"` items (Stamina, Spirit) and green `"of the Boar"` items (Strength, Spirit) — the two quoted names in item-green (`|cff1eff00`), the rest in the surrounding colour | itens verdes `"of the Whale"` (Vigor, Espírito) e itens verdes `"of the Boar"` (Força, Espírito) | (new wording; replaces inherited text). Current text came verbatim from Troll Regen Meter. Today the PT comes from `Data/Locale.lua` PHRASES (two phrase pairs); the rewrite may build both languages inline instead. |
| Tab label `pulls` | Fights | Lutas | (new wording; replaces inherited text "Pulls"). Key stays `pulls`. Also update Data/Locale.lua and any other place that shows the tab's English name, if any. |
| Tab label `bis` | Best set | Melhor conjunto | (new wording; replaces inherited text "BiS Set"). Key stays `bis`. The BiS page title and Home's "BiS Set" button use the same words: change together (owner decision; see 8). |
| Error message prefix for the refresh wrapper (chat) | error in Companion window: <error> | (same; the wrapper prints in English) | (new wording; replaces inherited label "log window"). The wrapper itself is Core's. |
| Empty state: tab file not loaded — title | Not loaded | Não carregou | Azr's |
| Empty state: tab file not loaded — text | This tab's file didn't load. Close the game and open it again (a /reload doesn't load new files); /trc status lists what is missing. | O arquivo desta aba não carregou. Feche o jogo e abra de novo (um /reload não carrega arquivos novos); /trc status lista o que falta. | Azr's |
| Empty state: tab build error — title | This tab didn't open | Esta aba não abriu | Azr's |
| Empty state: tab build error — text | This tab hit an error while it was built (the error is in the chat). /reload tries again; /trc status lists the files that loaded. | Esta aba deu um erro ao ser montada (o erro está no chat). /reload tenta de novo; /trc status lista os arquivos que carregaram. | Azr's |
| Other tab labels and group labels | as in 2.1 | as in 2.1 | Azr's |

The tab icons for pulls, buffs, gear and bis are the same game icons Troll Regen Meter used; they are game textures (facts) but the choice may be changed freely.

## 5. Public contract
| Name | Args | Returns / shape | Side effects | Used by |
|---|---|---|---|---|
| `TRM:OpenBook(tab, keepOpen)` | string or nil, boolean or nil | nothing | creates / shows / hides window, switches tab, saves last tab | **[SW]** SpiritWatch/UI.lua; Core.lua; CharacterPanel.lua; Insights.lua; Minimap.lua; Options.lua; Wishlist.lua; UI/Guide.lua; UI/HUD.lua; UI/Tabs/{Farm,Gear,Help,Home,Pulls,Wishlist}.lua; UI/Book.lua |
| `TRM:RefreshBook()` | — | nothing | repaints open tab | Core.lua, Dungeons.lua, Options.lua, Wishlist.lua, UI/CalcWindow.lua, UI/HUD.lua, UI/Tabs/{Dungeons,Gear,Home,Pulls,Talents,Upgrades,Wishlist}.lua |
| `TRM:RefreshBookUnsafe()` | — | — | — | UI/Book.lua only (through the wrapper) |
| `TRM:RefreshBuffsTab()` | — | — | — | UI/HUD.lua (after a buff scan) |
| `TRM.BookUI` | table | — | — | every UI/Tabs file, Optimize.lua, UI/Guide.lua |
| `TRM.BookUI.pages` / `TRM.bookPages` | key -> page frame | — | — | UI/Tabs/{Bis,Gear}.lua (pages), UI/Tabs/Farm.lua (`pages.farm`), Optimize.lua (iterates), UI/Tabs/Pulls.lua (`TRM.bookPages.pulls`) |
| `TRM.BookUI.tabs` | key -> tab button | — | — | nobody outside Book.lua |
| `TRM.BookUI.Build<Name>` / `Refresh<Name>` | page frame | — | — | written by each tab file (2.2 table), read by Book.lua |
| `TRM.BookUI.EnsureTab(key)` | string | boolean | builds | UI/Book.lua |
| `TRM.BookUI.IsBuilt(key)` | string | boolean | — | UI/Tabs/Gear.lua |
| `TRM.BookUI.built`, `.broken`, `.buildKB` | key -> true / true / number KB | — | — | Optimize.lua (memory report) |
| `TRM.BookUI.book` | the window frame (nil until first opened); its `current` field (open tab key) is read elsewhere; Help.lua parents its what's-new card to it; Optimize.lua walks its children | — | — | Optimize.lua, UI/Guide.lua, UI/Tabs/{Bis,Farm,Gear,Help,Wishlist}.lua |
| `TRM.BookUI.picker` | the BiS slot picker frame (set by the BiS tab) | — | hidden on tab switch and window hide | UI/Tabs/Bis.lua, UI/Book.lua |
| `TRM.BookUI.ShowWhatsNew` | function | — | — | set by UI/Tabs/Help.lua, called by OpenBook |
| `TRM.BookUI.SuffixRoll(key, level)` | string, number | string range like "14-16", or nil | — | UI/Tabs/Bis.lua, UI/Tabs/Gear.lua |
| `TRM.BookUI.SUFFIX_NAMES` | string (coloured line) | — | — | UI/Tabs/Bis.lua (passes it through the translator), UI/Tabs/Gear.lua (formats it into a translated note line) |
| `TRM.BookUI.Header(parent, text, x, y)` | frame, string, number, number | FontString | — | nobody |
| `TRM:OpenSpiritWatch()` | — | boolean | — | defined in AH.lua; called for key `ah` |

## 6. Saved data
| Key | Where | Type | Meaning |
|---|---|---|---|
| `bookLastTab` | TrollRegenCompanionDB | string tab key | last tab shown; written on every tab show; ignored if not a current page key (a removed tab) -> home |
| `bookScale` | TrollRegenCompanionDB | number 0.8 .. 1.5 (step 0.1), default 1 | window scale, applied when the window is created (written by the A+/A- buttons, shell) |
| `bookW`, `bookH`, `bookPoint` = {point, relativePoint, x, y} | TrollRegenCompanionDB | numbers / array | window size and position (shell; read at creation) |
| `showSuffixHints` | TrollRegenCompanionDB | boolean, default true (Core defaults) | false turns SuffixRoll off |
| `lang` | TrollRegenCompanionDB | "pt" or other | language |
| `visited` | TrollRegenCompanionCharDB | table key -> true | tabs this character has opened |

No migrations, no deletions.

## 7. Edge cases and guards
1. Unknown or removed tab key (from saved `bookLastTab`, a slash command, or a caller) never shows a blank page: falls back to home.
2. `ah` never creates or shows the Companion.
3. A tab whose file failed to load or whose builder errored shows its message; RefreshBook skips its refresher (no error spam). Errors are reported once per label by the wrapper.
4. RefreshBook with the window closed: no work (callers call it from scans and events).
5. Window not yet created: EnsureTab returns false; OpenBook creates it.
6. Not combat-locked: the window and pages are non-secure; OpenBook works in combat. (Theme switching, outside this spec, refuses in combat.)
7. SpiritWatch calls through pcall-style wrappers and checks `OpenBook` exists: keep the name and the two-argument shape.
8. SuffixRoll with levels outside 5..60 or trinket/ranged keys returns nil (callers then add no line).

## 8. Notes for the rewrite
1. Must not change: tab keys (they are saved in `bookLastTab`, typed in slash commands, and passed by SpiritWatch), `TRM:OpenBook(tab, keepOpen)` semantics (toggle rule, keepOpen, nil = last tab, "ah" redirect), `TRM:RefreshBook()` cheapness when closed, the builder/refresher names (or change every tab file at once), `TRM.bookPages`, `TRM.BookUI.pages`, `IsBuilt`, `built`/`buildKB` (Optimize.lua), `SuffixRoll` return format (a range string), saved keys in 6.
2. Safe to change: internal tables and functions, the lookup mechanism from key to builder, `BookUI.tabs` and `Header` (unused), tab icons.
3. Owner decision: renaming the visible tab labels "Pulls" and "BiS Set" (inherited) touches several files (page titles, Home buttons, Locale entries, slash help text). Keys stay the same either way.
4. Open question: none.
