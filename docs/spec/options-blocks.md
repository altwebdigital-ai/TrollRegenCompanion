# Options pages: control builders, stat weight rows, opening a page — behaviour spec
Replaces: `Options.lua` lines 42-52 (after-change refresh, number formatting), 185-262 (tooltip helper, check box, number box), 564-571 (stat weight rows) and 1010-1047 (registration in the game's Settings panel, opening a page). Status: inherited from TRM-old additions (`TrollRegenMeter-old/Options.lua` 15-25, 67-136, 292-299, 400-422).

Note on line numbers: the audit's "950-968" block (older tree) is the registration + category-ID part. In 2.6.0 it sits at 1010-1032 (Azr added per-page guards and a memory measure, so it no longer matches line for line); the 8-line run that still matches is the "open to a category" part at 1039-1047. Both are covered here.

Out of scope (Azr's own, kept as they are): the page layout engine, the Appearance theme cards, the hosted Trinket menu / Minimap buttons pages, and the content of each page. Section 6 still lists every page and every saved key its controls write, because the rewritten builders must keep writing the same keys. Section 4.3 lists page strings that are verbatim copies of TRM-old and gives new wordings.

## 1. Purpose
The add-on has a set of pages in the game's Options panel (Options -> AddOns -> Troll Warrior Companion). Each page is built from a few standard controls: a section title, a note, a check box, a number box, a panel button, grids of check boxes or number boxes. This spec covers:
- the behaviour of those controls (load, save, validation, clamping, greying, hover help);
- the shared refresh that runs after any change;
- the Stat weights page and its twelve weight rows;
- how the pages are registered with the game and how another part of the add-on opens the panel on one page.

## 2. Behaviour

### 2.1 Shared refresh after a change ("after-change refresh")
Runs after a check box click, after a number box saves a NEW value, after a panel button click, and after a confirmed reset. In order:
1. Clear the add-on's gear index (`TRM.gearIndex = nil`), so every gear list is rebuilt on next use.
2. If the tank pre-BiS module exists (`TRM.TankBis`), reset it (`TRM.TankBis:Reset()`): leather / mail caps and the level estimate may have changed.
3. If the Companion window refresh exists (`TRM:RefreshBook()`), call it.

It does NOT clear the item tooltip cache or the equipped-gear cache; setters that need that call `TRM:InvalidateScores()` themselves (see section 6).

### 2.2 Number formatting (what a number box shows)
1. Take the stored value; anything that is not a number shows as `0`.
2. A whole number shows with no decimals (`1`, `3`, `120`).
3. Anything else shows rounded to exactly two decimals (`0.85` -> `0.85`, `0.2` -> `0.20`, `1.25` -> `1.25`, `0.333` -> `0.33`).
4. The decimal mark is always a dot, in both languages.

### 2.3 Page "reload"
Every page keeps the list of its controls. "Reloading" a page asks each control to read its value again (2.5 rule 1, 2.6 rule 6). A page reloads:
1. each time it is shown (after its layout is computed);
2. after any check box click or panel button click on that page;
3. after a confirmed reset on the Stat weights or Tank weights page.

### 2.4 Hover help (tooltip helper)
1. A control may carry a help text. When it has none, no hover help is attached.
2. Mouse enters the control: the game tooltip opens anchored to the right of the control and shows the help text in white, wrapping on long lines.
3. Mouse leaves: the game tooltip hides.
4. The help is ADDED to the control's existing enter/leave behaviour (hooked), it never replaces it.

### 2.5 Check box
Inputs: a label, optional help text, a getter, a setter, an optional "enabled" function.
1. Load: ticked when the getter returns any true-ish value. If an enabled function is given and returns false, the box is disabled and its label turns grey (0.5, 0.5, 0.5); otherwise the box is enabled and the label is white (1, 1, 1).
2. Click: call the setter with exactly `true` (ticked) or `false` (unticked). Then run the after-change refresh (2.1), then reload the page (2.3) so dependent boxes grey or un-grey at once.
3. Look: the game's standard check button, 24 x 24, label to its right (4 px gap) in the game's highlight font.
4. Width it needs (for grids): 24 + 4 + label text width.
5. A check box is either placed on its own row or handed to a grid; it is always registered with the page for reload.

### 2.6 Number box
Inputs: a label, optional help text, a getter, a setter, options: the narrowest label column (default 190; the weight pages use 120), an optional "enabled" function.
1. Look: a label in the game's highlight font, then the game's standard input box, 62 x 20, not focused automatically. The box sits to the right of the label column. The label column is the larger of (the narrowest label column) and (label text width + 12), so a long Portuguese label never runs into the box.
2. Save happens when the player presses Enter (then the box loses focus) and when the box loses focus for any other reason (clicking away, Tab, the page closing).
3. Save rule:
   1. Read the box text as a number with the plain Lua number reading (accepts `3`, ` 3 `, `0.5`, `1e1`; rejects `0,5`, `abc`, empty).
   2. If it is a number AND it differs from the current stored value (compared as numbers; a missing stored value always differs), call the setter with it, then run the after-change refresh (2.1). The setter applies the clamp of that setting (section 6).
   3. In every case (valid, invalid, unchanged), rewrite the box with the formatted stored value (2.2). So an invalid entry silently snaps back, and a clamped entry shows the clamped value.
4. Escape: rewrite the box with the formatted stored value (nothing saved) and drop focus.
5. Load: rewrite the box with the formatted stored value, UNLESS the box has keyboard focus (never overwrite what the player is typing). If an enabled function is given: enable or disable the box (using whichever enable call the frame offers), set its alpha to 1 when enabled or 0.6 when disabled, and colour the label white or grey (0.5).
6. A number box save does not reload the whole page (only check boxes and buttons do).

### 2.7 Panel button
1. The game's standard panel button, height 22, width = the larger of its minimum width and (text width + 24).
2. Click: run its action, then the after-change refresh (2.1), then reload the page.
3. Optional hover help (2.4).

### 2.8 Section title and note (labels)
1. Section title: one line in the Companion's "section" text role (fallback: the game's normal font).
2. Note: wrapping text in the Companion's "hint" text role (fallback: the game's small disabled font), left-justified, as wide as the page content.
3. The page description (under the page title) uses the "meta" text role (fallback: the game's small highlight font). It is the page's own description followed by two spaces and the hover hint sentence (4.1).
4. Role texts are recoloured from the current theme every time the page is laid out, so a theme picked on the Appearance page applies at once.

### 2.9 Page frame (context; layout is Azr's own)
1. Each page: a frame with a scrolling body; a 30 x 30 add-on logo at the top left (14, -12), the page title to its right in the game's large normal font, the description under the logo.
2. Title: the main page shows "Troll Warrior Companion"; a sub-page shows "Troll Warrior Companion", a dim separator `>` (colour a99b82), then the page name.
3. Layout runs every time the page is shown and every time its canvas changes size; content starts 12 px under the measured description. Row heights: title 16 above (not for the first item) + its height + 8 below; check row 26; number row 28; button row 30; note = max(16, text height + 4). Left margin 16 (number labels at 20). Check-box grids: 3 columns of max(210, widest need) only when the canvas is at least 660 wide and they fit; else 2 columns of max(widest need, min(300, half the width)); else 1. Number grids (weights): up to 2 columns, same 300 rule, every label column as wide as the widest in the grid.
4. Mouse wheel scrolls 40 px per notch; a 2 px beige marker (55% alpha) on the right edge shows the position while the page is taller than the canvas.
5. The page is built once (at login) in the language active then; a language switch reaches these pages only after `/reload` (the General page says so).

### 2.10 Stat weights page
1. Page name: "Stat weights" (key `weights`), a sub-page.
2. Top: a note (4.2), a small gap, then twelve number boxes in a two-column number grid (label column at least 120), a gap, then a "reset" panel button.
3. The twelve rows, each bound to one weight key (the key set is fixed; see 8 for order):

| Weight key (`db.weights[key]`) | Label EN | Label PT (from the shared Locale EXACT table) | Built-in value (owned by Gear.lua, `TRM.DEFAULT_WEIGHTS`) |
|---|---|---|---|
| `spi` | Spirit | Espírito | 1.0 |
| `hp5` | HP5 | HP5 | 2.0 |
| `sta` | Stamina | Vigor | 0.75 |
| `str` | Strength | Força | 0.6 |
| `agi` | Agility | Agilidade | 0.5 |
| `armor` | Armor | Armadura | 0 |
| `hit` | Hit rating | Índice de acerto | 0.5 |
| `crit` | Crit rating | Índice de crítico | 0.5 |
| `def` | Defense | Defesa | 0.3 |
| `hitPct` | % Hit | % de acerto | 6 |
| `critPct` | % Crit | % de crítico | 6 |
| `dps` | Weapon DPS | DPS da arma | 3.0 |

4. Labels are translated through the add-on's shared translator (`TRM.Translate`), so PT comes from the Locale EXACT dictionary.
5. Each box shows the effective weight: your saved value if present, else the built-in value (`TRM:Weights()[key]`).
6. Saving a box: create `db.weights` if missing, store the value clamped to 0..10 (inclusive) under its key, call `TRM:InvalidateScores()` (clears the weights cache, the tank weights cache, the gear index, the equipped-gear cache, the item tooltip cache, and resets the tank pre-BiS list).
7. Reset button: asks first through the add-on's yes/no dialog (`TRM:Confirm(text, onYes)`). On yes: `db.weights` becomes an empty table (every key back to built-in), `TRM:InvalidateScores()`, the after-change refresh, then the page reloads so the built-in values show at once. On no: nothing. (The button's own click also runs the after-change refresh and reload before the dialog answer; that is harmless.)
8. The same weights are changed by the slash command `/trm weight <stat> <value>` and `/trm weight reset` (Core.lua, other spec); the page shows them on its next show.

### 2.11 Registration with the game's Settings panel
Runs once (public `TRM:InitOptions()`; a second call does nothing).
1. Build the pages in this order (this is also the order in the game's add-on list): General (`general`, the main entry, named "Troll Warrior Companion"), Appearance (`appearance`), Gear list (`gearlist`), Weapons and armor (`weapons`), Stat weights (`weights`), Tank weights (`specweights`), Display (`display`), Quality of life (`qol`), Trinket menu (`trinkets`, only if the trinket menu module offers its options builder), Minimap buttons (`mmbuttons`, only if the minimap buttons module offers its options builder).
2. Lay every built page out once at the fallback width (640) so it is not empty before the canvas sizes it.
3. Store the Lua memory the build took (KB, never negative) in `TRM.memBuild.options` (read by the memory report, Optimize.lua).
4. Modern client (the Settings API offers canvas-layout category registration and add-on category registration):
   1. register the General page as a canvas-layout category named "Troll Warrior Companion";
   2. if sub-category registration exists, register every other built page, in the order above, as a canvas-layout sub-category with the page's own name, and remember each sub-category by its page key (internal map `TRM.Options.sub[key]`);
   3. register the main category as an add-on category.
5. Older client (only the legacy "add category" call exists): add every built page, in order; the sub-pages carry the parent name "Troll Warrior Companion" so the legacy panel nests them.
6. Neither API: pages are built but not registered (nothing errors).

### 2.12 Opening the panel on a page (public `TRM:OpenOptions(key, fromTab)`)
`key`: a page key (`general`, `appearance`, `gearlist`, `weapons`, `weights`, `specweights`, `display`, `qol`, `trinkets`, `mmbuttons`) or nothing. `fromTab`: optional key of the Companion window tab the player came from.
1. If the pages were never registered, register them now (2.11).
2. Remember `fromTab` as "the tab to reopen" (may be nothing).
3. Modern client (Settings "open to category" exists and the main category was registered):
   1. target = the sub-category of `key` if one was registered, else the main category (so an unknown key, `general`, or no key all open the main page);
   2. the call takes the category's numeric ID: use the category's ID getter if it has one, else its `ID` field;
   3. open to that ID inside a protected call; if that call fails, try once more, protected, with the main category's ID. Errors never reach the player.
4. Legacy client (only the legacy "open to category" call exists): open to the page frame of `key` (unknown or missing key: the General page). Call it TWICE in a row: a well-known quirk of the legacy panel is that the first call only opens the panel without selecting the page.
5. Return to the Companion (Azr's own, 1.9.5; kept): if `fromTab` was given,
   1. after 0.5 s, if the remembered tab is still this one and the game's Settings panel is not shown, forget it (the panel did not open, so a later close must not reopen the Companion);
   2. once per session (only if the Settings panel exists and can be hooked), hook the Settings panel's hide: on hide, take the remembered tab and forget it; if there was one, on the next frame reopen the Companion on that tab (`TRM:OpenBook(tab, true)` through the add-on's error-isolating wrapper `TRM:Safe`).
6. The General page's "Open the Companion window" button forgets the remembered tab first (it goes to the Companion itself), hides the Settings panel (protected), then opens the Companion on the last used tab.

## 3. Inputs (WoW API and events)
- Frames: plain frame, scroll frame, check button (game check-button template), edit box (game input-box template), button (game panel-button template). Game tooltip (owner, set text, show, hide).
- Settings API (modern): register canvas-layout category, register canvas-layout sub-category, register add-on category, open to category (by numeric ID). Category objects: ID getter or `ID` field. The Settings panel frame (shown state, hide hook, hide via the game's hide-panel call).
- Legacy: add category, open to category (by frame).
- Timer: run after 0.5 s; run next frame.
- Memory: Lua `collectgarbage("count")` before and after the build.
- No events are registered by this part. `InitOptions` is called by Core.lua at login (through `TRM:Safe("options", ...)`).

## 4. Outputs (frames, texts; EN / PT table)

### 4.1 Strings of the builders and the framework
| Where | EN | PT | Note |
|---|---|---|---|
| Description suffix on every page | Point at a setting for details. | Aponte para uma opção para ver detalhes. | (new wording; replaces inherited text "Hover a setting to see what it does.") |
| Sub-page title | Troll Warrior Companion  >  <page name> | same | add-on name; separator dim |
| Main category name | Troll Warrior Companion | same | add-on name |

### 4.2 Stat weights page strings
| Where | EN | PT | Note |
|---|---|---|---|
| Page name | Stat weights | Pesos dos atributos | generic name, kept (other pages and tooltips refer to "Stat weights page") |
| Description | The gear score adds up every stat times its weight (weights go from 0 to 10). For regen in combat, 1 HP5 is close to 2 Spirit. | A pontuação do equipamento soma cada atributo vezes o seu peso (pesos de 0 a 10). Para regeneração em combate, 1 de HP5 equivale a cerca de 2 de Espírito. | (new wording; replaces inherited text) |
| Note | Enter a number and press Enter to save. Slash command: /trm weight <stat> <value> | Digite um número e aperte Enter para salvar. Comando: /trm weight <stat> <value> | (new wording; replaces inherited text) |
| Reset button | Restore defaults | Restaurar padrão | (new wording; replaces inherited text "Reset values") |
| Reset button help | Puts every weight back to its built-in value. Slash command: /trm weight reset | Volta todos os pesos para o valor padrão. Comando: /trm weight reset | (new wording; replaces inherited text) |
| Reset question | Reset every stat weight to the built-in values? | Restaurar todos os pesos para os valores padrão? | Azr's, kept |
| Row labels | see 2.10 table | see 2.10 table | game stat names |

### 4.3 Page strings copied verbatim (or nearly) from TRM-old: new wordings
These live on Azr's pages but the EN text (and so the PT translation of it) came from the other add-on. The rewrite should use the new wording. Strings not listed here are Azr's and stay as they are.

| Page / control | Inherited EN (do not reuse) | New EN | New PT |
|---|---|---|---|
| General, description | (shares "for Spirit-stacking Troll warriors") | Helps Troll warriors who stack Spirit on WoW Forever. | Ajuda guerreiros Troll que acumulam Espírito no WoW Forever. |
| General, open button | Open the ... window | Open Troll Warrior Companion | Abrir o Troll Warrior Companion |
| General, check | Show the regen window | Regen window on screen | Janela de regeneração na tela |
| its help | The floating window with in-combat and out-of-combat regen. Also: /trm | Shows the small movable window with your regen in and out of combat. Slash command: /trm | Mostra a janelinha móvel com a sua regeneração em combate e fora dele. Comando: /trm |
| General, check | Lock its position | Keep it where it is (no dragging) | Manter no lugar (sem arrastar) |
| its help | Stops the window from being dragged. | On: the window can't be moved with the mouse. | Ligado: a janela não pode ser movida com o mouse. |
| General, number | Scale (0.5 - 2) | Window size (0.5 to 2) | Tamanho da janela (0,5 a 2) |
| its help | Size of the regen window. | 1 is normal size; 2 is twice as big. | 1 é o tamanho normal; 2 é o dobro. |
| General, number | Background opacity (0.2 - 1) | Background strength (0.2 to 1) | Intensidade do fundo (0,2 a 1) |
| its help | How see-through the window background is. | Lower numbers make the background more transparent. | Números menores deixam o fundo mais transparente. |
| General, title | Fold away in combat | Hide during combat | Esconder durante o combate |
| its note | These parts of the regen window fold up (like an accordion)... | Ticked parts of the regen window collapse while you are fighting and reopen once combat is over. | As partes marcadas da janela de regeneração se fecham enquanto você luta e reabrem quando o combate termina. |
| fold boxes' help | Hidden while you're in combat; back when combat ends. | Collapsed during combat, shown again afterwards. | Fechado durante o combate, volta a aparecer depois. |
| General, title | Buffs, pulls and the regen formula | Buffs, fight log and regen math | Buffs, registro de lutas e cálculo de regeneração |
| General, check | Show optional buff categories | Include optional buff types | Incluir tipos opcionais de buff |
| its help | Extra buff slots in the Buffs tab and the buff icons. Also: /trm optional | Adds the less common buff types to the Buffs tab and to the icon row. Slash command: /trm optional | Soma os tipos de buff menos comuns à aba Buffs e à fileira de ícones. Comando: /trm optional |
| General, number | Shortest pull saved (seconds) | Minimum fight length to log (seconds) | Duração mínima da luta para registrar (segundos) |
| its help | Fights shorter than this aren't saved in the pull log. | Shorter fights are left out of the pull history. | Lutas mais curtas ficam fora do histórico de lutas. |
| General, number | Troll regen bonus | Troll Regeneration multiplier | Multiplicador da Regeneração Troll |
| its help | Regeneration racial multiplier on Spirit regen (guide value 1.2)... | How much the Troll racial Regeneration raises Spirit regen (guide value 1.2). Every regen number follows it. | Quanto a Regeneração racial Troll aumenta a regeneração de Espírito (valor do guia: 1,2). Todos os números de regeneração seguem este valor. |
| General, number | In-combat fraction | Share kept in combat | Parte mantida em combate |
| its help | Share of Spirit regen that keeps going in combat (guide value 0.2)... | Part of Spirit regen that still works while fighting (guide value 0.2). Every regen number follows it. | Parte da regeneração de Espírito que continua durante a luta (valor do guia: 0,2). Todos os números de regeneração seguem este valor. |
| Gear list, description | How the ... and BiS Set tabs choose items. | Rules the Gear finder and BiS Set tabs use to pick items. | Regras que as abas Achar equipamento e Melhor conjunto usam para escolher itens. |
| Gear list, check | Estimate the level of quest rewards | Guess quest reward levels | Adivinhar o nível das recompensas de missão |
| its help | Rewards with no required level are listed about 6 levels under... | A reward with no level requirement is placed about 6 levels below its item level, near the quest's own level (for example Amberglow Talisman, item level 44, lists at ~38). Off: it lists at its item level. | Uma recompensa sem nível exigido fica cerca de 6 níveis abaixo do nível do item, perto do nível da própria missão (por exemplo Amberglow Talisman, nível de item 44, aparece em ~38). Desligado: aparece no nível do item. |
| Gear list, check | Spirit suffix hints (Whale / Boar) | Show Spirit suffixes (of the Whale, of the Boar) | Mostrar sufixos de Espírito (of the Whale, of the Boar) |
| its help | Shows which random suffixes carry Spirit... | In the gear tab and the BiS slot tooltips: which random suffixes add Spirit, and how much per slot at your level. | Na aba de equipamento e nas dicas dos espaços do Melhor conjunto: quais sufixos aleatórios somam Espírito, e quanto por espaço no seu nível. |
| Gear list, check | Include HP5 gear | Count HP5 items | Contar itens com HP5 |
| its help | 1 HP5 counts like 2 Spirit in the score. | In the score, each HP5 is worth two Spirit. | Na pontuação, cada HP5 vale dois de Espírito. |
| Gear list, check | Hide items above my level | Only items I can wear now | Só itens que posso usar agora |
| its help | The gear list only shows what you can wear now. | Items with a level above yours are left out of the gear list. | Itens com nível acima do seu ficam fora da lista de equipamento. |
| Gear list, check | Show items I hid | List hidden items too | Listar também os itens escondidos |
| its help | Items you right-clicked away in the gear list. | Brings back the items you removed from the gear list with a right-click. | Traz de volta os itens que você tirou da lista de equipamento com o botão direito. |
| Gear list, button | Rescan the game's item data | Rebuild the item database | Refazer o banco de itens |
| its help | Rebuilds the Spirit / HP5 gear database from scratch. Also: /trm rescan | Reads every Spirit and HP5 item from the game again. Slash command: /trm rescan | Lê de novo todos os itens de Espírito e HP5 do jogo. Comando: /trm rescan |
| its chat line (after the add-on prefix) | rebuilding the Spirit gear database in the background (pauses in combat). | item database rebuild started; it runs in the background and waits while you fight. | o banco de itens está sendo refeito em segundo plano; ele espera enquanto você luta. |
| Weapons and armor, description | What the gear lists and ... may suggest. Saved per character. Changes nothing in the game. | Which item types the gear lists and Spirit Watch can recommend. Kept per character; the game itself is not changed. | Quais tipos de item as listas de equipamento e o Spirit Watch podem recomendar. Guardado por personagem; o jogo em si não muda. |
| Cloth box help | Cloaks always count, whatever this says. | Cloaks are cloth but are always included. | Capas são de tecido mas sempre entram. |
| check (+ level number) | Leather only up to level N | Leather until level N | Couro até o nível N |
| its help | Past that, mail and plate win. | After that level, leather is left out. | Depois desse nível, couro fica de fora. |
| check (+ level number) | Mail only up to level N | Mail until level N | Malha até o nível N |
| its help | Warriors are in plate by then. | After that level, mail is left out (plate takes over). | Depois desse nível, malha fica de fora (as placas assumem). |
| button | Automatic | Defaults | Padrão |
| its help | Back to the defaults: every warrior weapon, no cloth, leather until 40, mail until 50. | Resets to: all warrior weapons on, cloth off, leather up to 40, mail up to 50. | Volta para: todas as armas de guerreiro ligadas, tecido desligado, couro até 40, malha até 50. |
| Display, description | Where ... shows its numbers. | Choose where Troll Warrior Companion puts its information. | Escolha onde o Troll Warrior Companion mostra as suas informações. |
| Display, check | Item tooltips: regen value and upgrade | Item tooltips: regen and upgrade score | Dicas de item: regeneração e pontuação de melhoria |
| its help | Spirit and HP5 as in-combat hp/s, and the gear score gained over what you wear in that slot. | Shows an item's Spirit and HP5 as hp/s in combat, and how much score it adds over what you wear in that slot. | Mostra o Espírito e o HP5 do item como hp/s em combate, e quanta pontuação ele soma sobre o que você usa naquele espaço. |
| Display, check help | Left-click: regen window. Right-click: ... Also: /trm minimap | Left-click opens the regen window, right-click the Companion. Slash command: /trm minimap | Clique esquerdo abre a janela de regeneração, clique direito o Companion. Comando: /trm minimap |
| Display, check | Chat alert for new upgrades in your bags | Chat message when an upgrade reaches your bags | Mensagem no chat quando uma melhoria chega às suas bolsas |
| its help | One line in chat when you loot or buy a Spirit / HP5 upgrade. | When you loot or buy a Spirit or HP5 item that beats your gear, one chat line names it. | Quando você pega ou compra um item de Espírito ou HP5 melhor que o seu equipamento, uma linha no chat mostra qual é. |
| Tank weights, note (derived from the inherited Stat weights note) | Type a value and press Enter. 0 = the stat doesn't count. ... | Enter a number and press Enter to save. 0 = the stat doesn't count. Slash command: /trm specweight prot str 1.2 | Digite um número e aperte Enter para salvar. 0 = o atributo não conta. Comando: /trm specweight prot str 1.2 |

Short generic labels that also match TRM-old but have one natural expression and are referenced by other texts ("Regen window", "Gear list", "Weapons and armor", "Weapons", "Armor", "Stat weights", "Display", "Item tooltips", "Minimap icon", the stat names): keep.

## 5. Public contract
| Name | Kind | Contract | Used by |
|---|---|---|---|
| `TRM.Options` | table | The options module table. | Optimize.lua (reads `.pages`) |
| `TRM.Options.pages` | table: page key -> page frame | Every built page frame (keys as in 2.11). Read-only for others; the memory report walks each frame's children. | Optimize.lua |
| `TRM.Options.sub` | table: page key -> Settings sub-category | Internal (no outside reader); exists after registration on the modern client. | Options only |
| `TRM:InitOptions()` | function, no return | Builds and registers the pages once (2.11). Safe to call again (no-op). | Core.lua (login, through `TRM:Safe("options", ...)`); `TRM:OpenOptions` |
| `TRM:OpenOptions(key, fromTab)` | function, no return | Opens the game's Settings panel on page `key` (2.12); `fromTab` = Companion tab to reopen when the panel closes. Never errors outward (Settings calls are protected). | Core.lua (`/trm options`, `/trm config`, `/trm opt` with the rest of the line as key, or none); MinimapButtons.lua (`"mmbuttons"`, protected, falls back to no key); UI/Book.lua (sidebar Settings tab: no key, current tab); UI/Guide.lua (`"qol"` or none, current tab); UI/HUD.lua (two places, no arguments); UI/Tabs/Gear.lua (`"weapons"`, current tab) |
| `TRM.memBuild.options` | number (KB) | Memory the page build took. | Optimize.lua (memory report) |
| `TRM.loadedFiles["Options.lua"] = true` | flag | Set at the end of the file; the "missing files" check (Core.lua) reads it. | Core.lua |
| `TRM.memMarks` entry | list item `{ label, KB }` | Memory mark after the UI files ("Optimize.lua to Options.lua (UI files)"). | Optimize.lua (memory report) |
| Hosted page builders (consumed, not defined here) | `TRM.Trinkets.BuildOptions(parent, y)` -> y under the last row; `TRM.MMB.BuildOptions(parent, y)` -> y, list frame | Options calls them into a plain container placed under the description; a builder error is caught and printed as "options page <key>: <error>". | TrinketMenu.lua, MinimapButtons.lua define them |

Consumed from other files (must exist with these meanings): `TRM.db`, `TRM.char`, `TRM:GearSettings()` (per-character gear settings table), `TRM:Weights()`, `TRM:InvalidateScores()`, `TRM:Confirm(text, onYes)`, `TRM.Translate(text)`, `TRM.Skin` (`RoleText`, `ROLES`, theme colours), `TRM.HUD_SECTIONS`, `TRM.TYPE_DEFS`, `TRM.LEATHER_MAX_LEVEL`, `TRM.MAIL_MAX_LEVEL`, `TRM.SpecCompare` (`STATS`, `Weights`, `SetWeight`, `ResetWeights`), `TRM.QoL.Get/Set`, `TRM.QuestXP:SetOn/SetAll`, `TRM:OpenBook`, `TRM:Safe`, `TRM:Print`.

SpiritWatch uses none of these names.

## 6. Saved data
`db` = `TrollRegenCompanionDB` (account-wide), `char` = `TrollRegenCompanionCharDB` (per character). "bool" means the control writes exactly `true` or `false`. "Read as" gives what the control shows when the key is missing.

| Page (key) | Control | Key written | Type / clamp | Read as when missing | Extra effect on change |
|---|---|---|---|---|---|
| General (`general`) | English / Português buttons | `db.lang` (via `TRM:SetLanguage`) | `"en"` / `"pt"` | — | windows switch; these pages after /reload |
| | Show the regen window | `db.hudShown` | bool | default true (Core defaults) | regen window shown / hidden at once |
| | Lock its position | `db.locked` | bool | false | `TRM:ApplyLayout()` |
| | Scale | `db.scale` | number, clamp 0.5..2 | 1 | `TRM:ApplyLayout()` |
| | Background opacity | `db.alpha` | number, clamp 0.2..1 | 0.85 | `TRM:ApplyLayout()` |
| | Fold-in-combat grid (one box per regen-window section: `regen`, `health`, `pull`, `stats`, `buffs`, `footer`, plus `solo`) | `char.combatCollapse[sectionKey]` (via `TRM:SetCombatCollapse`) | `true` or removed (nil) | HUD module's own defaults | — |
| | Show optional buff categories | `db.showOptional` | bool | false | `TRM:MarkBuffsDirty()` |
| | Shortest pull saved | `db.minPullSeconds` | number, clamp 0..120 (not rounded) | 3 | — |
| | Troll regen bonus | `db.trollBonus` | number, clamp 0..5 | 1.2 (Core defaults) | — |
| | In-combat fraction | `db.combatFraction` | number, clamp 0..1 | 0.2 (Core defaults) | — |
| Appearance (`appearance`) | Theme cards | `db.theme` (via `TRM:SetTheme`) | theme key | `"iron"` | both windows redrawn |
| | Use the game's font | `db.gameFont` | `true` or nil (off REMOVES the key) | off | theme re-applied |
| Gear list (`gearlist`) | Estimate quest reward levels | `db.estimateQuestLevel` | bool | on (anything but `false` is on) | — |
| | Spirit suffix hints | `db.showSuffixHints` | bool | on (anything but `false`) | — |
| | Include HP5 gear | `char.gear.hp5` | bool | true | — |
| | Hide items above my level | `char.gear.hideAbove` | bool | false | — |
| | Show items I hid | `char.gear.showHidden` | bool | false | — |
| | Rescan button | none (starts `TRM.Scanner:Start(true)` and prints one chat line) | | | |
| Weapons and armor (`weapons`) | one box per weapon / armor type in `TRM.TYPE_DEFS` | `char.gear.allow[typeKey]` (via `TRM:SetTypeEnabled`) | bool | the type's default (on, except cloth) | gear index cleared |
| | Leather cap | `char.gear.capLeather` | bool | true | — |
| | Mail cap | `char.gear.capMail` | bool | true | — |
| | Automatic button | `char.gear.allow` replaced by an empty table; `capLeather = true`; `capMail = true` | | | |
| Stat weights (`weights`) | 12 number boxes | `db.weights[key]` (keys in 2.10) | number, clamp 0..10 | built-in weight | `TRM:InvalidateScores()` |
| | Reset (after yes) | `db.weights` replaced by an empty table | | | `TRM:InvalidateScores()` |
| Tank weights (`specweights`) | Gear score: Spirit + Tank | `db.scoreTank` | bool | on (anything but `false`) | `TRM:InvalidateScores()` |
| | one number box per `TRM.SpecCompare.STATS` row (str, agi, sta, ap, critPct, hitPct, dps, armor, def, dodgePct, parryPct, blockPct, blockValue, hp5, spi) | `db.specWeights.prot[stat]` (via `SpecCompare:SetWeight`) | number, NO clamp (any number, negatives included) | built-in Protection weight; `spi`/`hp5` follow the Stat weights | `TRM:InvalidateScores()` |
| | Reset Tank (after yes) | `db.specWeights.prot` removed (nil) | | | `TRM:InvalidateScores()` |
| Display (`display`) | Item tooltips: regen value and upgrade | `db.tipUpgrade` | bool | on (anything but `false`) | — |
| | Item tooltips: Tank / Regen vs what you wear | `db.tipSpecs` | bool | on | — |
| | Item tooltips: worth it? | `db.tipSmart` | bool | on | — |
| | Item tooltips: quest that rewards it | `db.tipQuest` | bool | on | — |
| | Item tooltips: on the AH now | `db.tipAH` | bool | on | — |
| | Troll Regen tab on the character window | `db.charTab` | bool | on | places the tab (via `TRM:Safe`); hides the global frame `TrollRegenCompanionCharTab` when off |
| | Calculator window | `db.calcWindow` | bool | on | shows / hides the regen window's calculator button |
| | Minimap icon | `db.minimapHidden` (via `TRM:SetMinimapShown`; stored INVERTED) | bool | shown | button shown / hidden |
| | Wishlist alerts | `db.wishAlert` | bool | on | — |
| | Wishlist alerts: sound | `db.wishSound` | bool; greyed while `db.wishAlert` is off | on | — |
| | Chat alert for new upgrades in your bags | `db.chatAlert` | bool | on | read by the bag check (item-tooltip spec) |
| | Quest XP on the XP bar | `db.questXP.on` (via `TRM.QuestXP:SetOn`, else directly) | bool | on | `db.questXP` is created as `{ on = true, all = false }` when missing (on read) |
| | Quest XP: unfinished quests too | `db.questXP.all` (via `TRM.QuestXP:SetAll`, else directly) | bool; greyed while `on` is off | off | |
| Quality of life (`qol`) | Open the Quality of life window button | none (`TRM:ShowQoLPanel()`) | | | |
| | 12 boxes | `db.qol[key]` for `repair`, `sellJunk`, `quickLoot`, `bagWarn`, `autoQuest`, `questSellMark`, `vendorPrice`, `itemLevel`, `swapDiff`, `durability`, `coords`, `hideErrors` (via `TRM.QoL.Set`, else directly into `db.qol`) | bool | QoL module defaults | QoL module applies |
| | Durability warning at (%) | `db.qol.durabilityPct` | number, rounded to the nearest whole number, then clamped 0..100; greyed while `durability` is off | QoL default | |
| Trinket menu (`trinkets`) | rows built by TrinketMenu.lua | `db.trinket` (owned by that file) | | | |
| Minimap buttons (`mmbuttons`) | rows built by MinimapButtons.lua | `db.mmb` (owned by that file) | | | |

No migrations and no deletions happen in this part, apart from the deliberate removals noted (`gameFont` off, Tank reset, Stat weights reset to an empty table, `char.gear.allow` replaced).

## 7. Edge cases and guards
1. Number box with Portuguese decimal comma (`0,5`): not a number, rejected, the box snaps back. The PT labels show "0,5" in their ranges; this mismatch exists today (see 8, open question).
2. A stored value that is missing: the getter's fallback is shown (e.g. scale 1, opacity 0.85, pull 3 s). Formatting of a non-number shows `0`.
3. Typing the same value as stored: nothing is saved and no refresh runs.
4. A typed value outside the range: stored clamped, box shows the clamped value at once.
5. Focus: Load never overwrites a focused box. Losing focus saves (so switching pages mid-edit saves the typed value).
6. Greyed number box: the frame may offer a direct enable call or separate enable / disable calls; use whichever exists.
7. Settings calls are protected; a failure on a sub-category retries with the main category; never surfaces an error.
8. Legacy panel: the double "open to category" call is required.
9. Building a hosted page (trinkets, minimap buttons) is protected; on error it prints "options page <key>: <error>" in chat and the page shows an empty area.
10. Pages are built once; changing language does not rebuild them (needs /reload).
11. Combat: none of these controls touch protected frames; the Settings panel itself is the game's (it opens in combat on this client as the game allows). The "Open the Companion" button hides the Settings panel through a protected call.
12. Memory measure is clamped to not go below 0 (garbage collection during the build).

## 8. Notes for the rewrite
Must not change:
1. Every saved key, type, clamp and the "true/false vs nil" behaviour in section 6.
2. The page keys (`general`, `appearance`, `gearlist`, `weapons`, `weights`, `specweights`, `display`, `qol`, `trinkets`, `mmbuttons`): other files pass them to `TRM:OpenOptions`.
3. `TRM:OpenOptions(key, fromTab)` and `TRM:InitOptions()` names and argument meaning (or update all callers listed in 5 together), `TRM.Options.pages` (Optimize.lua), `TRM.memBuild.options`.
4. The main category name "Troll Warrior Companion" (players find it in the AddOns list).
5. The save-on-Enter-and-on-focus-lost, revert-on-Escape, never-overwrite-while-typing rules.

Safe to change:
1. The internal structure (how builders, controls and the page list are organised), all local names, the order of the twelve weight rows on screen (suggested fresh grouping: Spirit, HP5, Stamina, Armor, Defense, Strength, Agility, Hit rating, % Hit, Crit rating, % Crit, Weapon DPS), sizes within reason.
2. The inherited strings must change (4.1, 4.2, 4.3).
3. The number formatting may use a locale-aware display (comma in PT) as long as reading accepts both.

Open questions for the owner:
1. Accept a decimal comma in number boxes (read `0,5` as 0.5)? Today it is rejected.
2. Tank weights have no clamp (the Stat weights page says 0 to 10). Clamp them to 0..10 too?
3. The Weapons and armor reset help hard-codes "40" and "50"; build it from the level-cap constants instead?
4. The after-change refresh does not clear the item tooltip cache; changing the leather/mail caps leaves cached tooltip entries stale until the next weight change. Clear it there too? (See item-tooltip spec.)
