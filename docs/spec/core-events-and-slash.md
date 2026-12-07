# Core events and slash commands — behaviour spec
Replaces: Core.lua 865-1008 (event frame, login sequence, event reactions) and Core.lua 1020-1312 plus 1343-1355 (chat help, slash command dispatcher, /trc entry).
Status: inherited from Troll Regen Meter (event frame, login class/race check, combat start/end, aura/equipment reactions, the dispatcher and the commands toggle, lock, unlock, fold, options, scale, why, weight, export, spirit, regen, minimap, scan, rescan, reset, wipe, optional, set, and the chat help). TRM-old additions: ah tab, ahscan, options. Azr's own: everything else (the /trc entry, the other commands, health/hit/damage events, init steps after the HUD, the loaded-file report, PT texts).

## 1. Purpose
Wire the add-on to the game: set up saved data when the add-on loads, decide at login whether it runs on this character, start every module, react to combat, target, aura, equipment, spell, health and item-data events, and offer the chat commands.

## 2. Behaviour

### 2.1 Load order
1. The `.toc` loads the data files first (Data/Guide.lua first of all), then Core.lua, then the logic and UI files. Core therefore runs before most modules exist: it only calls their functions later, at login, and only if they are present.
2. At file load Core creates one hidden frame and registers ADDON_LOADED and PLAYER_LOGIN only.

### 2.2 ADDON_LOADED (this add-on only)
Settings setup, exactly as core-foundation 2.16 (saved tables, defaults, language, theme, fight log trim, session totals).

### 2.3 PLAYER_LOGIN
1. Read class and race. `TRM.isWarrior` = class token is WARRIOR. `TRM.isTroll` = race file "Troll", or race ID 8, or race name "Troll". Also stored (no reader today): race file, player GUID.
2. Not a Warrior: print the "Warriors only" line and stop. The add-on stays idle: not ready, no other events, no modules started.
3. Warrior but not detected as Troll: print the "not Troll" line (shows the race file) and continue.
4. Register: PLAYER_REGEN_DISABLED, PLAYER_REGEN_ENABLED, PLAYER_TARGET_CHANGED, UNIT_AURA (player only when the client supports per-unit registration, else all units), PLAYER_EQUIPMENT_CHANGED, PLAYER_LEVEL_UP, GET_ITEM_INFO_RECEIVED, PLAYER_LOGOUT, UNIT_SPELLCAST_SUCCEEDED (player only, else all; failure ignored), UNIT_COMBAT (player only, else all; remember whether either worked), UNIT_HEALTH and UNIT_MAXHEALTH (player only, else all; failures ignored). Every registration is done in protected mode.
5. Note the current health (out of combat; Azr's).
6. Mark the add-on ready (`TRM.ready` = true).
7. Start modules, each only if present, each through Safe with its label, in this order: floating window, character panel tab, gear scan, minimap icon, tooltip lines, options, damage meter seeding (Azr's), dungeons, wishlist.
8. Loaded-file report: if any checked file did not finish loading (core-foundation 2.15), print the "didn't load" line with the list.
9. If the player is already in combat (for example after /reload in a fight), start a fight now.

### 2.4 Event reactions (after login)
| Event | Reaction |
|---|---|
| PLAYER_REGEN_DISABLED | Start a fight (Safe "fight start"). |
| PLAYER_REGEN_ENABLED | End the fight (Safe "fight end"); then tell the buff module auras changed (`TRM:MarkBuffsDirty()`, if present). |
| PLAYER_TARGET_CHANGED | If a fight is open: its last-credit time = now, then credit the new target (Safe "target"). See core-pull-tracking 2.4. |
| UNIT_AURA | If the unit is the player: `TRM:MarkBuffsDirty()` if present. |
| PLAYER_EQUIPMENT_CHANGED, PLAYER_LEVEL_UP | Drop the cached gear HP5 (re-read next time); `TRM:MarkGearDirty()` if present. |
| UNIT_SPELLCAST_SUCCEEDED | Bloodrage detection with (unit, cast GUID, spell ID) (Safe "bloodrage"). |
| UNIT_COMBAT | If unit is the player: hit counting (Azr's, Safe "getting hit"). |
| UNIT_HEALTH, UNIT_MAXHEALTH | If unit is the player and no fight is open: note health (Azr's, Safe "health"). |
| GET_ITEM_INFO_RECEIVED | `TRM:OnItemInfo()` if present (Gear.lua), then `TRM:OnBookItemInfo(itemID, success)` if present (Wishlist tab). |
| PLAYER_LOGOUT | If a fight is open: end it (saved like any other). |
The per-frame update loop is specified in core-pull-tracking 2.5.

### 2.5 Slash entry points
| Typed | Behaviour |
|---|---|
| `/trc` alone (or only spaces) | Not ready: idle line. Ready: open the Companion on its default page (`TRM:OpenBook()`). |
| `/trc <words>` | Exactly the same as `/trm <words>` (passes the text to the main handler, looked up at call time so wrappers apply). |
| `/trm [words]`, `/regencompanion [words]` | Main handler (2.6). |
The main handler is registered under the slash key `TROLLREGENCOMPANION` (globals `SLASH_TROLLREGENCOMPANION1` = "/trm", `SLASH_TROLLREGENCOMPANION2` = "/regencompanion"); /trc under `TROLLREGENCOMPANIONTRC`. MinimapButtons.lua replaces the main handler with a wrapper that handles the word `mmb` itself (`mmb`, `mmb release`, `mmb rescan`, `mmb list`) and passes everything else on; the rewrite must keep the handler reachable as the `TROLLREGENCOMPANION` entry of the game's slash table (or give MinimapButtons another way in).
**Owner decision:** `/trm` (and the `TRM` namespace alias) are inherited names from Troll Regen Meter. `/trc` already accepts every word. Options: (a) keep `/trm` as an alias (alone it toggles the floating window), or (b) drop it; then `/trc hud` is the way to toggle the floating window and `/trc` alone keeps opening the Companion. Data/Help.lua's Commands list and several printed hints mention `/trm` and must follow the decision.

### 2.6 Main handler
1. The whole text is lower-cased and trimmed. The first word is the command, the rest (may be empty) is the argument. Note: arguments are lower-cased too (search text, options page key, item links still work because only the `item:<id>` part is used).
2. Not ready: print the idle line and stop.
3. Commands, checked in this order (first match wins):

| Command (aliases) | Argument | Behaviour | Output |
|---|---|---|---|
| (empty), toggle, hud, window | — | `TRM:ToggleHUD()`: show/hide the floating regen window. | — |
| calc, calculator | — | `TRM:OpenCalculator()`. | — |
| wishtest | — | Preview the wishlist alert with the first item on the wishlist, or item 6948 (Hearthstone) if empty: `TRM.Wish:Alert(id, "loot")`. | the alert |
| talentcheck | — | Debug: read talents via `TRM:ReadTalents()` (protected). | EN-only debug lines (table 4.3) |
| companion, open | — | `TRM:OpenBook()`. | — |
| tabcheck | — | `TRM:CharTabCheck()` if present (debug of the character side tabs). | its own |
| mem, memory, memoria | — | `TRM:MemReport()` if present. | its own |
| optimize, otimizar | — | `TRM:Optimize()`. | its own |
| marks, mark, marcas | rest of text | Marker bar (if loaded): text contains "dclick" or "double" -> `DoubleClick()`; "ring" or "anel" -> `Wheel()`; "reset" -> `Reset()`; else `Toggle()` on `TRM.Markers`. Not loaded -> message. | not-loaded line |
| questxp, xp | "all"/"todas" or nothing | Quest XP overlay (if loaded). Ensure setting `questXP` = { on = true, all = false } exists. With all/todas: `SetAll(not all)` and print the "all" state; else `SetOn(not on)` and print on/off. | lines 4.2 |
| light | — | `TRM:SetLightMode(not lightMode)` (Optimize.lua prints). | its own |
| search, find, buscar | text | `TRM:OpenSearch(text)`. | — |
| lock / unlock | — | `TRM:SetLocked(true / false)`. | its own |
| wish, wishlist — only when the text contains an item link | item link | Toggle the item on the wishlist (`TRM.Wish:Toggle(id)`), then print added/removed with the item link (`TRM.API.GetItemInfo` second return) or "item <id>". | lines 4.2 |
| pulls, log, buffs, gear, bis, ah, dungeons, dungeon, target, home, wishlist, wish, talents, talent, commands, help, changelog, upgrades, farm | — | Open the Companion on a tab: log -> pulls, dungeon -> dungeons, target -> farm, wish -> wishlist, talent -> talents, help -> commands, others as typed. `TRM:OpenBook(tab)`. | — |
| guide, guia | optional topic | `TRM:ShowGuide(topic or nil)` if present ("How it works" window). | — |
| status, debug | — | Print version and the loaded-file result, then the Spirit Watch line. | lines 4.2 |
| fold | — | `TRM:SetHUDFolded(not TRM.hudCollapsed)`; print folded/unfolded. | lines 4.2 |
| options, config, opt | optional page key | `TRM:OpenOptions(key or nil)`. | — |
| ahscan | "force" or nothing | `TRM:OpenSpiritWatch()`; if that returns true and Spirit Watch has a scanner: `SpiritWatch.Scan:Start(argument == "force")`. | AH.lua prints when SW is missing |
| scale | number | 0.5 <= n <= 2: set `scale`, `TRM:ApplyLayout()`. Else message. | line 4.2 |
| why, check | item ID or link | ID = the number, or the `item:<id>` of a link anywhere in the text: `TRM.Scanner:Explain(id)`. None: usage line. | line 4.2 |
| assume | "chance N" or "uptime N" | Ensure `assume` table. If the word is chance/uptime and 0 <= N <= 100: store `assume[word] = N` (percent) and print. Else print current values from `TRM.Smart:Assumptions()` (shares 0-1, shown x100 with "%", or "not set"). | lines 4.2 |
| specweight, specweights | "prot\|protection\|tank" [stat value \| reset] | Spec must be one of the three words (all mean prot). reset -> `TRM.SpecCompare:ResetWeights("prot")`. stat + number -> stat matched case-insensitively against `TRM.SpecCompare.STATS` keys -> `SetWeight("prot", key, n)`; unknown stat -> list. Spec only -> print non-zero weights in STATS order ("key value" with 2 decimals). No spec -> usage. | lines 4.2 |
| weight, weights | "stat value" \| "reset" \| nothing | stat + number: aliases hitpct -> hitPct, critpct -> critPct; stat must be a key of `TRM.DEFAULT_WEIGHTS`; value clamped 0-10; store `weights[stat]`; `TRM:InvalidateScores()`; print; `TRM:RefreshGearTab()` if present. "reset": `weights` = empty table, InvalidateScores, print. Else print current `TRM:Weights()` (spi, hp5, sta, str, agi, hit, crit, def with 2 decimals; hit%, crit%, dps with 1). | lines 4.2 |
| export | — | Export module missing: message. Else if `TRM.Scanner:Progress()` third value (done) is false: warning line; then `TRM:ExportItems()`. | lines 4.2 |
| spirit, rate | — | `TRM:SpiritRateReport()` (core-regen-model 2.9). | — |
| regen, pct | optional max health | Model = `TRM:Current()`. Max health = the number typed, else readable max health. Print header (level, Spirit, HP5 as whole numbers). With max health > 0: out-of-combat line (hp/s 1 dec, per minute 0 dec, % of max per minute 1 dec, green), in-combat line (same, red), and, when `SpiritForCombatPct(max, targetPctPerMin, model HP5)` is not nil, the goal line with "N to go" when needed > current Spirit, else "reached". Without: one combined line and the hint to type max health. | lines 4.2 |
| minimap | — | `TRM:ToggleMinimapButton()` (Minimap.lua prints). | its own |
| scan | — | If the scanner exists: `Progress()` -> percent, found, done; print finished or progress. | lines 4.2 |
| rescan | — | `TRM.Scanner:Start(true)`; print. | line 4.2 |
| reset | — | Session totals = new zero totals with started = now; print. | line 4.2 |
| wipe | — | `TRM:Confirm(question with current count)`; on Yes: empty the character's fight log, fight counter = 0, print, refresh the Companion if present. | lines 4.2 |
| lang, language, idioma | optional en/pt | `TRM:SetLanguage(arg or nil)` (core-foundation 2.13). | its own |
| news, novidades | — | Clear setting `newsSeen`; `TRM:OpenBook("home", true)` (shows the What's new card again). | — |
| optional | — | Flip `showOptional`; print; `TRM:MarkBuffsDirty()` if present. | lines 4.2 |
| set | "trollbonus N" \| "combatfraction N" | Key (lower-case) maps to trollBonus / combatFraction. Value clamped: trollBonus 0-5, combatFraction 0-1. Store and print "key = value". Otherwise print both current values (2 decimals). | lines 4.2 |
| anything else | — | Print the chat help (4.1). | |
(`mmb ...` never reaches this table: MinimapButtons.lua takes it first.)

## 3. Inputs (WoW API and events)
UnitClass, UnitRace, UnitGUID, UnitAffectingCombat, UnitLevel, GetLocale, CreateFrame, RegisterEvent / RegisterUnitEvent, strtrim, SlashCmdList, time. Events listed in 2.2-2.4. Module functions listed in section 5.

## 4. Outputs (frames, texts; EN / PT table)

### 4.1 Chat help (printed by an unknown command)
All lines printed under one prefixed header, each line indented two spaces. Lines marked "new" are (new wording; replaces inherited text); the others are Azr's and stay. Lines use `/trc` (every word works on both entries).
| # | EN | PT | Status |
|---|---|---|---|
| header | commands (/trc and /trm take the same words): | comandos (/trc e /trm aceitam as mesmas palavras): | new |
| 1 | /trc - open the Companion (Home: regen panel, Optimize, search) | /trc - abre o Companion (Início: painel de regeneração, Otimizar, busca) | keep |
| 2 | /trm or /trc hud - the small floating regen window, on or off | /trm ou /trc hud - liga ou desliga a pequena janela flutuante de regen | new |
| 3 | /trc optimize - trim saved data and free memory | /trc optimize - limpa dados salvos e libera memória | keep |
| 4 | /trc search <text> - search the whole add-on | /trc search <texto> - busca no addon inteiro | keep |
| 5 | /trc wish [item] - shift-click an item after it: add it to the wishlist | /trc wish [item] - Shift+clique em um item depois: adiciona à lista de desejos | keep |
| 6 | /trc talents - recommended leveling talents (Fury or Protection) | /trc talents - talentos recomendados para subir de nível (Fúria ou Proteção) | keep |
| 7 | /trc pulls \| buffs \| gear \| ah \| dungeons - open the Companion on that tab | /trc pulls \| buffs \| gear \| ah \| dungeons - abre o Companion nessa aba | new |
| 8 | /trc options - the settings pages (also under the game's Options -> AddOns) | /trc options - as páginas de opções (também em Opções -> AddOns do jogo) | new |
| 9 | /trc fold - see how the regen window shrinks in combat | /trc fold - veja como a janela de regen encolhe em combate | new |
| 10 | /trm status - which parts of the addon loaded (for bug reports) | /trm status - quais partes do addon carregaram (para relatar erros) | keep (prefix may become /trc) |
| 11 | /trm ahscan - open Spirit Watch and hunt Spirit upgrades on the auction house (AH open) | /trm ahscan - abre o Spirit Watch e caça melhorias de Espírito na casa de leilões (com o leilão aberto) | keep (prefix may become /trc) |
| 12 | /trc lock \| unlock - pin the floating window or let it move | /trc lock \| unlock - prende a janela flutuante ou deixa mover | new |
| 13 | /trc scale <0.5-2> - size of the floating window | /trc scale <0.5-2> - tamanho da janela flutuante | new |
| 14 | /trc reset - start this session's numbers from zero | /trc reset - zera os números desta sessão | new |
| 15 | /trc rescan - build the Spirit gear list again from the game's item data | /trc rescan - monta de novo a lista de equipamento de Espírito com os dados de itens do jogo | new |
| 16 | /trc minimap - minimap button on or off | /trc minimap - liga ou desliga o botão do minimapa | new |
| 17 | /trc regen [max health] - your regen per minute as a share of max health | /trc regen [vida máxima] - sua regen por minuto como parte da vida máxima | new |
| 18 | /trc spirit - how much of your Spirit comes back as health each tick | /trc spirit - quanto do seu Espírito volta como vida a cada tick | new |
| 19 | /trc bis - the best-in-slot set, on a character panel where you can swap pieces | /trc bis - o melhor conjunto, num painel de personagem onde você pode trocar peças | new |
| 20 | /trc scan - how far the gear scan has got | /trc scan - até onde a varredura de equipamento chegou | new |
| 21 | /trc export - write every Spirit item found into the saved-variables file | /trc export - grava todos os itens de Espírito achados no arquivo de dados salvos | new |
| 22 | /trc why <item ID or shift-click> - why an item is listed or left out | /trc why <ID do item ou Shift+clique> - por que um item aparece ou fica de fora | new |
| 23 | /trc weight [stat value] - see or change the regen score weights (spi hp5 sta str agi hit crit def dps) | /trc weight [atributo valor] - vê ou muda os pesos da pontuação de regen (spi hp5 sta str agi hit crit def dps) | new |
| 24 | /trc wipe - erase this character's whole fight log (asks first) | /trc wipe - apaga todo o histórico de lutas deste personagem (pergunta antes) | new |
| 25 | /trc set trollBonus <n> \| set combatFraction <n> - adjust the regen formula | /trc set trollBonus <n> \| set combatFraction <n> - ajusta a fórmula de regen | new |
| 26 | /trc optional - optional buff rows on or off | /trc optional - liga ou desliga as linhas opcionais de buffs | new |

### 4.2 Command and login messages
"P:" = printed with the add-on prefix; "L:" = plain line, two-space indent. Colours: green 3fe08a, red ff6d6d (errors), red-orange ff6e5f (in-combat figures).
| Where | EN | PT | Status |
|---|---|---|---|
| login, not Warrior (P) | Warriors only: nothing runs on this character. | Só para Guerreiros: nada roda neste personagem. | new |
| login, not Troll (P) | Race read as {raceFile}, not Troll: Spirit gives no health regen in combat here (HP5 still does). | Raça lida como {raceFile}, não Troll: o Espírito não dá regeneração de vida em combate aqui (o HP5 ainda dá). | new |
| login, files missing (P) | (red) didn't load: {list}. Type /console scriptErrors 1 then /reload to see the error, and send it over. | (red) não carregou: {list}. Digite /console scriptErrors 1 e depois /reload para ver o erro, e mande para nós. | keep |
| not ready (P) | Not available: this character is not a Warrior. | Indisponível: este personagem não é Guerreiro. | new |
| marks, not loaded (P) | Markers.lua isn't loaded: close the game and open it again. | Markers.lua não carregou: feche o jogo e abra de novo. | keep |
| questxp, not loaded (P) | QuestXP.lua isn't loaded: close the game and open it again. | QuestXP.lua não carregou: feche o jogo e abra de novo. | keep |
| questxp all on (P) | Quest XP: unfinished quests shown too (dimmer). | XP de missões: as não concluídas também aparecem (mais fracas). | keep |
| questxp all off (P) | Quest XP: only quests ready to turn in. | XP de missões: só as prontas para entregar. | keep |
| questxp on / off (P) | Quest XP on the XP bar: on. / Quest XP on the XP bar: off. | XP de missões na barra de XP: ligado. / ...: desligado. | keep |
| wish toggle (P) | added to your wishlist: {link} / removed from your wishlist: {link} | adicionado à sua lista de desejos: {link} / removido da sua lista de desejos: {link} | keep |
| status (P) | version {v} - (green) every file loaded / (red) didn't load: {list} | versão {v} - (green) todos os arquivos carregaram / (red) não carregou: {list} | keep |
| status (L) | auction house: Spirit Watch {version} / auction house: Spirit Watch not loaded | casa de leilões: Spirit Watch {version} / casa de leilões: Spirit Watch não carregado | keep EN; PT is proposed (today EN only) |
| fold on (P) | Regen window folded to its in-combat size. Type /trc fold again to open it. | Janela de regen recolhida como em combate. Digite /trc fold de novo para abrir. | new |
| fold off (P) | Regen window open again. | Janela de regen aberta de novo. | new |
| scale bad (P) | Scale goes from 0.5 to 2 (example: /trc scale 1.2). | A escala vai de 0.5 a 2 (exemplo: /trc scale 1.2). | new |
| why usage (P) | Give an item: /trc why 12345, or type /trc why and shift-click the item. | Informe um item: /trc why 12345, ou digite /trc why e dê Shift+clique no item. | new |
| assume set (P) | assumed {proc chance \| armor proc uptime}: {N}% | valor assumido de {chance do proc \| tempo ativo do proc de armadura}: {N}% | keep |
| assume show (P) | proc chance {x}, armor proc uptime {y} (not set = not counted). Set: /trm assume chance 15  \|  /trm assume uptime 30 ; unset value text "not set" | chance do proc {x}, tempo ativo do proc de armadura {y} (sem valor = não conta). Defina: /trm assume chance 15  \|  /trm assume uptime 30 ; "sem valor" | keep |
| specweight reset (P) | {spec} weights reset. | pesos de {spec} restaurados. | keep |
| specweight set (P) | {spec} {stat} weight = {v, 2 dec} | {spec}: peso de {stat} = {v} | keep |
| specweight unknown (P) | unknown stat. Stats: str agi sta ap critPct hitPct dps armor def dodgePct parryPct blockPct blockValue hp5 spi | atributo desconhecido. Atributos: (same list) | keep |
| specweight show (P) | {spec} weights: {key v, ...} | pesos de {spec}: {key v, ...} | keep |
| specweight usage (P) | usage: /trm specweight prot [stat value \| reset] | uso: /trm specweight prot [atributo valor \| reset] | keep |
| weight set (P) | Regen weight for {stat} set to {v, 2 dec}. | Peso de regen de {stat} agora é {v}. | new |
| weight reset (P) | Regen weights back to defaults. | Pesos de regen voltaram ao padrão. | new |
| weight show (P) | Regen weights now: spi {..}, hp5 {..}, sta {..}, str {..}, agi {..}, hit {..}, crit {..}, def {..}, hit% {..}, crit% {..}, dps {..}. Change one: /trc weight <stat> <value>. Defaults: /trc weight reset. | Pesos de regen agora: spi ..., dps {..}. Mudar um: /trc weight <atributo> <valor>. Padrão: /trc weight reset. | new (today EN only except the first word) |
| export missing (P) | Export is missing: quit the game completely and start it again (a /reload is not enough after an update). | A exportação não está carregada: saia do jogo e abra de novo (depois de atualizar, /reload não basta). | new |
| export early (P) | Gear scan not finished yet (the Gear tab shows progress): exporting the items found so far. | A varredura de equipamento ainda não terminou (a aba Equipamento mostra o progresso): exportando os itens achados até agora. | new |
| regen header (P) | Level {lvl} \| Spirit {S} \| HP5 {H} | Nível {lvl} \| Espírito {S} \| HP5 {H} | new |
| regen ooc (L) | Out of combat: {hps} health/s, {perMin} a minute, (green){pct}%(end) of max health a minute | Fora de combate: {hps} de vida/s, {perMin} por minuto, (green){pct}%(end) da vida máxima por minuto | new |
| regen combat (L) | In combat: {hps} health/s, {perMin} a minute, (red-orange){pct}%(end) of max health a minute | Em combate: {hps} de vida/s, {perMin} por minuto, (red-orange){pct}%(end) da vida máxima por minuto | new |
| regen goal (L) | Guide target of {targetPctPerMin x 100}% a minute in combat needs {need} Spirit: {N to go \| reached} | A meta do guia de {..}% por minuto em combate pede {need} de Espírito: {faltam N \| alcançada} | new |
| goal parts | {N} to go / reached | faltam {N} / alcançada | new |
| regen no max (L) | Out of combat {hps} health/s ({perMin} a minute), in combat {hps} health/s ({perMin} a minute) | Fora de combate {hps} de vida/s ({perMin} por minuto), em combate {hps} de vida/s ({perMin} por minuto) | new |
| regen hint (L) | Max health is hidden from add-ons right now. Type it in to get percentages, for example /trc regen 3745. | A vida máxima está escondida dos addons agora. Digite o valor para ver as porcentagens, por exemplo /trc regen 3745. | new |
| scan done (P) | Gear scan done: {n} items a warrior can use. | Varredura de equipamento pronta: {n} itens que um guerreiro pode usar. | new |
| scan running (P) | Gear scan at {pct}%, {n} items so far. It waits while you are in combat. | Varredura de equipamento em {pct}%, {n} itens até agora. Ela espera enquanto você está em combate. | new |
| rescan (P) | The Spirit gear list is being rebuilt in the background. It waits while you are in combat. | A lista de equipamento de Espírito está sendo refeita em segundo plano. Ela espera enquanto você está em combate. | new |
| reset (P) | This session's numbers start again from zero. | Os números desta sessão começam do zero de novo. | new |
| wipe question (popup) | Delete all {n} saved pulls? This can't be undone. | Apagar todas as {n} lutas salvas? Não tem volta. | keep |
| wipe done (P) | Every saved fight of this character is gone. | Todas as lutas salvas deste personagem foram apagadas. | new |
| optional (P) | Optional buff rows: shown. / Optional buff rows: hidden. | Linhas opcionais de buffs: visíveis. / ...: escondidas. | new |
| set done (P) | {key} is now {value}. | {key} agora é {value}. | new |
| set show (P) | Formula: trollBonus {b, 2 dec}, combatFraction {c, 2 dec} (change: /trc set trollBonus 1.2) | Fórmula: trollBonus {b}, combatFraction {c} (mudar: /trc set trollBonus 1.2) | new |
The regen goal line today hard-codes "25%"; print `targetPctPerMin` x 100 instead (same result with today's data).

### 4.3 Debug output (EN only, Azr's, keep)
talentcheck: "talent check failed: {error}" or "talents read through the {traits|classic} API: {n} talents in {m} trees, {unspent} unspent." then one line per tree "  {i}. {name} - {n} talents, {spent} points".

## 5. Public contract
| Name | Used by |
|---|---|
| Slash table key `TROLLREGENCOMPANION` (handler) | MinimapButtons.lua wraps it; /trc calls it |
| `SLASH_TROLLREGENCOMPANION1/2`, `SLASH_TROLLREGENCOMPANIONTRC1` | game |
| `TRM.ready`, `TRM.isWarrior`, `TRM.isTroll` | see core-pull-tracking / core-regen-model |
| `TRM.eventFrame` | nobody else (optional) |
Module functions this file calls (must exist under these names or the calls be updated): ToggleHUD, OpenCalculator, Wish:List/Alert/Toggle/Has, ReadTalents, OpenBook(tab, keepOpen), CharTabCheck, MemReport, Optimize, Markers:DoubleClick/Wheel/Reset/Toggle, QuestXP:SetAll/SetOn, SetLightMode, OpenSearch, SetLocked, ShowGuide, SetHUDFolded + `hudCollapsed`, OpenOptions, OpenSpiritWatch, ApplyLayout, Scanner:Explain/Progress/Start, Smart:Assumptions, SpecCompare:ResetWeights/SetWeight/Weights + STATS, DEFAULT_WEIGHTS, InvalidateScores, Weights, RefreshGearTab, ExportItems, ToggleMinimapButton, RefreshBook, MarkBuffsDirty, MarkGearDirty, OnItemInfo, OnBookItemInfo, InitHUD, InitCharacterPanel, InitMinimap, InitTooltip, InitOptions, InitDungeons, InitWishlist, SeedMeter, Skin.ApplyTheme; global `_G.SpiritWatch` (version, Scan:Start).
**[SW]** Spirit Watch does not call any slash command; it opens the Companion through `TRM:OpenBook(tab, true)` (UI/Book.lua).

## 6. Saved data
Account (`TRM.db`) keys written by commands: `scale` (0.5-2), `weights` (stat -> 0-10; reset to empty table), `assume` { chance, uptime } (percent 0-100), `questXP` { on, all } (booleans; created with on = true, all = false), `newsSeen` (cleared), `showOptional` (boolean), `trollBonus` (0-5), `combatFraction` (0-1), `lang` (via SetLanguage), `lightMode` (via SetLightMode). Character (`TRM.char`): `pulls` emptied and `pullCounter` = 0 by wipe.

## 7. Edge cases and guards
1. Non-Warrior: only ADDON_LOADED setup runs; every command prints the idle line (MinimapButtons' `mmb` still answers).
2. Every event reaction and init step runs through Safe; a missing module is skipped silently.
3. Registration of unit events falls back to global registration; UNIT_COMBAT failure disables hit counts.
4. Commands that call optional modules check presence where noted; commands without a check (calc, wishtest, companion, optimize, light, search, lock, ahscan, scale, why, assume, specweight, weight, rescan, minimap, news) assume the module loaded.
5. Lower-casing the whole command means `/trc options Gear` asks for page "gear".
6. `/trc help` opens the Commands tab; only an unknown word prints the chat help.

## 8. Notes for the rewrite
- Must not change: command words and aliases (players and Data/Help.lua use them), argument formats, clamps (scale 0.5-2, weights 0-10, trollBonus 0-5, combatFraction 0-1, assume 0-100), saved keys of section 6, the init order (floating window before scan, options after tooltips), fight start at login when already in combat.
- Safe to change: message wording (use section 4), help line order, Safe labels.
- Owner decisions: keep or drop `/trm`; whether `/regencompanion` is still wanted; add PT to the status Spirit Watch line and the `set` output.
