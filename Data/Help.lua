-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...

-- Every slash command the add-on knows, for the Commands tab, and the
-- changelog. /trc and /trm take the same commands (/trc alone opens the
-- Companion, /trm alone shows or hides the floating window).

TRM.Commands = {
    { group = "Windows", groupPt = "Janelas" },
    { "/trc", "Open the Companion on the last tab you used", "Abre o Companion na última aba que você usou" },
    { "/trm", "Show or hide the floating regen window", "Mostra ou esconde a janela flutuante de regeneração" },
    { "/trc hud", "Same as /trm: the floating window", "Igual ao /trm: a janela flutuante" },
    { "/trc pulls | buffs | gear | bis | ah | dungeons | farm | talents | wishlist", "Open the Companion on that tab", "Abre o Companion nessa aba" },
    { "/trc upgrades", "Easy upgrades: quest rewards (guaranteed) and boss drops near your level", "Melhorias fáceis: recompensas de missão (garantidas) e itens que chefes deixam cair perto do seu nível" },
    { "/trc search <text>", "Search the whole add-on: bosses, enemies, items, buffs, talents", "Busca no addon inteiro: chefes, inimigos, itens, buffs, talentos" },
    { "/trm options", "Settings (also Options -> AddOns -> Troll Regen Companion)", "Opções (também em Opções -> AddOns -> Troll Regen Companion)" },
    { "/trm lock | unlock", "Lock the floating window in place", "Trava a janela flutuante no lugar" },
    { "/trm scale <0.5-2>", "Size of the floating window", "Tamanho da janela flutuante" },
    { "/trm fold", "Preview how the window folds in combat", "Mostra como a janela recolhe em combate" },
    { "/trm minimap", "Show or hide the minimap button", "Mostra ou esconde o botão do minimapa" },

    { group = "Regen", groupPt = "Regen" },
    { "/trm regen [max HP]", "Your regen as a % of max health", "Sua regeneração como % da vida máxima" },
    { "/trm spirit", "How much of your Spirit turns into health regen", "Quanto do seu Espírito vira regeneração de vida" },
    { "/trm reset", "Clear today's totals", "Zera os totais de hoje" },
    { "/trm wipe", "Delete every saved fight of this character", "Apaga todas as lutas salvas deste personagem" },
    { "/trm set trollBonus <n> | set combatFraction <n>", "Tune the regen formula", "Ajusta a fórmula de regeneração" },

    { group = "Gear and items", groupPt = "Equipamento e itens" },
    { "/trm weight [stat value]", "Show or change your Regen stat weights (also: weight reset)", "Mostra ou muda seus pesos de regeneração (também: weight reset)" },
    { "/trm specweight prot [stat value | reset]", "Show or change the Tank (Protection) weights", "Mostra ou muda os pesos de tanque (Proteção)" },
    { "/trm assume chance <n> | uptime <n>", "Proc numbers the game doesn't publish (counted only once you set them)", "Números de proc que o jogo não publica (só contam quando você define)" },
    { "/trc wish [item]", "Shift-click an item after it: add it to the wishlist", "Shift+clique em um item depois: adiciona à lista de desejos" },
    { "/trc wishtest", "Preview the wishlist alert", "Mostra um exemplo do aviso da lista de desejos" },
    { "/trc calc", "Worth swapping? Drag two items in, or type Spirit, Strength, Stamina, Agility, HP5", "Compensa trocar? Arraste dois itens, ou digite Spirit, Strength, Stamina, Agility, HP5 (Espírito, Força, Vigor, Agilidade, HP5)" },
    { "/trm why <item>", "Why an item is or isn't in the gear list", "Por que um item está ou não na lista de equipamento" },
    { "/trm scan | rescan", "Gear scan progress | rebuild the Spirit gear list", "Progresso da varredura | refaz a lista de equipamento de Espírito" },
    { "/trm export", "Save the full Spirit item list to the saved variables file", "Salva a lista completa de itens de Espírito no arquivo de dados salvos" },
    { "/trm optional", "Show or hide the optional buff categories", "Mostra ou esconde as categorias opcionais de buffs" },

    { group = "Auction house", groupPt = "Casa de Leilões" },
    { "/trm ahscan", "Open Spirit Watch and hunt Spirit upgrades on the auction house (auction house open)", "Abre o Spirit Watch e caça melhorias de Espírito na casa de leilões (com o leilão aberto)" },

    { group = "Talents", groupPt = "Talentos" },
    { "/trc talents", "Recommended builds and your own plan on the real trees", "Builds recomendadas e o seu plano nas árvores reais" },
    { "/trc talentcheck", "What the Talents tab could read (for bug reports)", "O que a aba Talentos conseguiu ler (para relatar erro)" },

    { group = "Add-on", groupPt = "Addon" },
    { "/trc optimize", "Trim old saved data and free memory", "Limpa dados antigos e libera memória" },
    { "/trc light", "Light mode: slower refresh out of combat", "Modo leve: atualiza mais devagar fora de combate" },
    { "/trc questxp", "Quest XP on the XP bar: on / off (questxp all = also unfinished quests, dimmer)", "XP de missões na barra de XP: liga / desliga (questxp all = também as não concluídas, mais fraca)" },
    { "/trc marks", "Marks: double-click a mob for the mark ring (Ctrl = pings); in combat hold the Marker wheel key (Key Bindings > Troll Regen Companion): in combat it marks your TARGET, and letting go in the middle only closes the ring (clear with the Clear the mark key, or click the centre of a ring opened by double-click). marks = the bar, marks ring = open the ring now, marks dclick = double-click on/off, marks reset = bar back to the middle", "Marcas: dois cliques num mob abrem o anel de marcas (Ctrl = pings); em combate segure a tecla Roda de marcas (Teclas de atalho > Troll Regen Companion): em combate ela marca o seu ALVO, e soltar no meio só fecha o anel (tire a marca com a tecla Tirar a marca, ou clique no centro do anel aberto com dois cliques). marks = a barra, marks ring = abre o anel agora, marks dclick = liga/desliga os dois cliques, marks reset = barra volta ao meio" },
    { "/trm status", "Which parts of the add-on loaded (for bug reports)", "Quais partes do addon carregaram (para relatar erro)" },
    { "/trc news", "What's new in this version, again", "As novidades desta versão, de novo" },
    { "/trc lang en|pt", "Switch the language", "Trocar o idioma" },
}

-- (2.2.0) TRC works alone: it reads no other add-on. Its one companion is
-- Spirit Watch (same author), shown on the Commands tab with on / off.
-- { folder (to check it is on), name, what it adds EN, PT }
TRM.WorksWith = {
    { "SpiritWatch", "Spirit Watch", "Same author. Auction house: Spirit and tank upgrades for sale, sellers, prices. Our AH buttons and the tooltip price line open it.",
        "Mesmo autor. Casa de leilões: melhorias de Espírito e de tanque à venda, vendedores, preços. Nossos botões de leilão e a linha de preço da descrição abrem ele." },
}

TRM.Changelog = {
    { version = "2.5.6", date = "2026-12-05", by = "Azr", itemsPt = {
        "Cura do conjunto de Krol'dok na conta: em cada luta com 4 peças ou mais, o addon conta as curas que caem em você (o jogo esconde o valor) e estima ~18 cada (14-22 no tooltip), x2 em Stronghold. Entra no veredito do card \"Krol'dok ou mais Espírito?\" e na dica das peças.",
        "Lutas: o detalhe mostra os bloqueios (inteiros e em parte), as curas do Krol'dok da luta (quantas, ~quanto, ~por segundo) e quantas peças você usava. Os recordes voltaram a ter ícones.",
        "NÃO TESTADO NO JOGO. Lutas antigas não têm as curas contadas: valem as novas.",
    }, items = {
        "Krol'dok set heal in the math: in every fight with 4+ pieces the add-on counts the heals landing on you (the game hides the amount) and estimates ~18 each (14-22 on the tooltip), x2 in a Stronghold. It goes into the \"Krol'dok set or more Spirit?\" verdict and the pieces' tooltip.",
        "Pulls: the detail shows the blocks (full and partial), the fight's Krol'dok heals (how many, ~how much, ~per second) and how many pieces you wore. The records have their icons back.",
        "NOT TESTED IN GAME. Older fights have no heal count: new ones do.",
    } },
    { version = "2.5.5", date = "2026-12-05", by = "Azr", itemsPt = {
        "Primeiros passos mais claros: o que falta fazer vem primeiro, com um botão Abrir em destaque no próximo passo; os passos feitos ficam mais discretos, sem botão (clicar na linha ainda abre a aba) e com o texto inteiro.",
        "NÃO TESTADO NO JOGO.",
    }, items = {
        "Clearer Getting started: what is left comes first, with one highlighted Open button on the next step; done steps read quieter, with no button (clicking the row still opens the tab) and their full text.",
        "NOT TESTED IN GAME.",
    } },
    { version = "2.5.4", date = "2026-12-05", by = "Azr", itemsPt = {
        "Troca de equipamento: no momento em que você troca uma peça (ou o conjunto inteiro), uma linha no chat diz o que mudou: Espírito, HP5, Vigor, Força, Agilidade e armadura ganhos ou perdidos, e quanto a sua regen mudou em combate e fora dele. Liga e desliga em Opções -> Qualidade de vida.",
        "NÃO TESTADO NO JOGO.",
    }, items = {
        "Gear swap: the moment you change a piece (or the whole set), a chat line says what changed: Spirit, HP5, Stamina, Strength, Agility and armor gained or lost, and how much your regen moved in and out of combat. On / off in Options -> Quality of life.",
        "NOT TESTED IN GAME.",
    } },
    { version = "2.5.3", date = "2026-12-05", by = "Azr", itemsPt = {
        "Textos mais limpos: a dica de Espírito / HP5 e o card de Krol'dok mostram só a meta e os seus números.",
        "NÃO TESTADO NO JOGO.",
    }, items = {
        "Cleaner texts: the Spirit / HP5 tooltip and the Krol'dok card show only the goal and your own numbers.",
        "NOT TESTED IN GAME.",
    } },
    { version = "2.5.0", date = "2026-12-05", by = "Azr", itemsPt = {
        "Layout novo em todo o addon, com um padrão só: cada aba tem o mesmo cabeçalho (título, linha de resumo, botões à direita), barras de ferramentas com os controles agrupados, quadros com título, colunas alinhadas, a mesma tipografia e o mesmo espaçamento, e um aviso claro com botão quando uma lista está vazia. Regras adaptadas das skills de design (impeccable, ui-ux-pro-max).",
        "Achar equipamento: nova visão Pré-BiS com um quadro para cada um dos 15 espaços e as opções do guia MMONerds (nota em cor, \"Off\" nos ofensivos, check se você tem, estrela da lista de desejos, origem na dica); filtros menos usados num menu Filtros; colunas Item / Nível / Origem / Pontuação. Melhorias fáceis: grupo \"Opções pré-BiS (MMONerds)\" com a próxima opção de cada espaço que falta.",
        "Qualidade de vida: o addon lembra a última aba aberta (/trc abre nela), a masmorra e o chefe escolhidos, Saque / Detalhes, a visão e a ordem das Lutas e o modo da Calculadora. Busca: Enter abre o resultado, setas e Tab escolhem. Clicar num item do saque de um chefe já o coloca como alvo de farm. Toda dica termina com o que cada clique faz.",
        "Lutas: os recordes viraram uma lista (Recordes) e os totais de hoje ficam no cabeçalho. Buffs: lista com rolagem, nenhum buff some. Início: quadros que dobram, Sugestões / Passos num botão só. Opções: páginas em colunas, com rolagem quando não cabem.",
        "NADA DISSO FOI TESTADO NO JOGO.",
    }, items = {
        "New layout across the whole add-on, one pattern: every tab has the same header (title, summary line, buttons on the right), toolbars with grouped controls, titled boxes, aligned columns, the same type and spacing, and a clear message with a button when a list is empty. Rules adapted from the design skills (impeccable, ui-ux-pro-max).",
        "Gear finder: new Pre-BiS view with a box for each of the 15 slots and the MMONerds guide's options (rank colour, \"Off\" on offensive picks, a check when you have it, wishlist star, source in the tooltip); less-used filters in a Filters menu; Item / Level / Source / Score columns. Easy upgrades: a \"Pre-BiS options (MMONerds)\" group with each missing slot's next option.",
        "Quality of life: the add-on remembers the last tab (/trc opens it), the chosen dungeon and boss, Loot / Details, the Pulls view and sort and the Calculator mode. Search: Enter opens the result, arrows and Tab pick. Clicking an item in a boss's loot makes it your farm target. Every tooltip ends with what each click does.",
        "Pulls: the records became a list (Records) and today's totals sit in the header. Buffs: a scrolling list, no buff is dropped. Home: folding boxes, Insights / Steps in one switch. Options: pages in columns, scrolling when they don't fit.",
        "NONE OF THIS IS TESTED IN GAME.",
    } },
    { version = "2.4.3", date = "2026-12-05", by = "Azr", itemsPt = {
        "Sem o botão \"Guia MMONerds\": os botões do Melhor conjunto voltam a duas linhas. A lista do MMONerds continua como fonte de pré-BiS dos conjuntos de tanque (marca \"MMONerds BiS / Great / Good\" e a linha na dica do item).",
        "NÃO TESTADO NO JOGO.",
    }, items = {
        "No \"MMONerds guide\" button: BiS Set's buttons are back to two rows. The MMONerds list stays as a pre-BiS source of the tank sets (\"MMONerds BiS / Great / Good\" tag and the item tooltip line).",
        "NOT TESTED IN GAME.",
    } },
    { version = "2.4.2", date = "2026-12-05", by = "Azr", itemsPt = {
        "Pré-BiS do MMONerds (Protection Warrior BiS Gear, WoW Forever, atualizado em 28 nov): os 66 itens da lista, com a nota de cada um (BiS, Great, Good, Option; \"ofensivo\" quando o guia diz), entram nos conjuntos de tanque do Melhor conjunto e aparecem marcados \"MMONerds BiS\" etc.",
        "Novo conjunto \"Guia MMONerds\" no Melhor conjunto: cada espaço pega o item de melhor nota do guia que você pode usar (BiS defensivo, BiS ofensivo, Great, Good), e os seus pesos de tanque desempatam. Os itens de reputação da Aliança (Stormpike, Silverwing) ficam de fora para a Horda.",
        "A dica de qualquer item da lista mostra \"Pré-BiS: MMONerds BiS\" (ou Great / Good).",
        "NÃO TESTADO NO JOGO.",
    }, items = {
        "MMONerds pre-BiS (Protection Warrior BiS Gear, WoW Forever, updated 28 Nov): the list's 66 items, with each one's rank (BiS, Great, Good, Option; \"offensive\" where the guide says so), join BiS Set's tank sets and show tagged \"MMONerds BiS\" etc.",
        "New \"MMONerds guide\" set in BiS Set: each slot takes the guide's best-ranked item you can use (defensive BiS, offensive BiS, Great, Good), and your Tank weights break ties. The Alliance reputation items (Stormpike, Silverwing) are left out for the Horde.",
        "The tooltip of any item on the list shows \"Pre-BiS: MMONerds BiS\" (or Great / Good).",
        "NOT TESTED IN GAME.",
    } },
    { version = "2.4.1", date = "2026-12-04", by = "Azr", itemsPt = {
        "Card \"Conjunto de Krol'dok ou mais Espírito?\" funciona: este cliente não entrega o log de combate aos addons, então o dano recebido nunca era medido. Agora vem do medidor de dano do jogo (ou da vida perdida mais a regen da luta), a parte física pela fração de golpes físicos contados, e os bloqueios contados. A linha de Espírito mostra também o HP5.",
        "Aba Buffs: embaixo de Espírito e HP5, a \"meta\" (verde quando alcançada) pela meta do guia do KallTorak, 25% da vida máxima por minuto em combate, com a sua vida. Passe o mouse para a conta (cada 20 de HP5 ~ 44 de Espírito).",
        "Qualidade de vida própria do TRC (nova página nas Opções, cada um liga e desliga): reparo automático e venda de itens cinza no vendedor (Shift pula), loot rápido, aviso de durabilidade baixa (20%), aceitar e entregar missões sozinho (Shift pula; com várias recompensas você escolhe), moeda na recompensa que vende mais caro, preço de venda e nível do item na dica, XP descansado, XP/h e tempo até o nível na barra de XP, ouro/h, XP/h, loot e bolsas livres na sessão do Farm, aviso de bolsas cheias com oferta (sempre pergunta) de apagar o cinza mais barato, coordenadas embaixo do minimapa, esconder erros vermelhos em combate (desligado). Sem ler OneForAll nem Naowh: se eles estiverem ligados, desligue os mesmos recursos lá.",
        "Arquivo novo (QoL.lua): feche o jogo e abra de novo. NADA DISSO FOI TESTADO NO JOGO.",
    }, items = {
        "The \"Krol'dok set or more Spirit?\" card works: this client keeps the combat log from add-ons, so damage taken was never measured. It now comes from the game's damage meter (or health lost plus the fight's regen), the physical part from the share of hits counted physical, and the blocks counted. The Spirit line shows the HP5 too.",
        "Buffs tab: under Spirit and HP5, the \"goal\" (green when reached) from KallTorak's guide goal, 25% of max HP per minute in combat, at your max HP. Hover for the math (every 20 HP5 ~ 44 Spirit).",
        "TRC's own quality of life (new Options page, each one can be turned off): auto repair and grey item selling at vendors (Shift skips), quick loot, low durability warning (20%), auto accept and turn in quests (Shift skips; with several rewards you choose), a coin on the reward that sells for most, vendor price and item level in tooltips, rested XP, XP/h and time to level on the XP bar, gold/h, XP/h, loot and free bag slots in the Farm session, bags-full warning with an offer (always asks) to delete the cheapest grey item, coordinates under the minimap, hide red errors in combat (off). Nothing is read from OneForAll or Naowh: if they are on, turn the same features off there.",
        "New file (QoL.lua): close the game and open it again. NONE OF THIS IS TESTED IN GAME.",
    } },
    { version = "2.4.0", date = "2026-12-04", by = "Azr", itemsPt = {
        "Tier 0 / 0.5 sem aba própria: as peças aparecem no Gear Finder (marca T0 / T0.5 Tanque / T0.5 Dano na lista, uma linha \"Tier:\" em cada espaço de armadura e a visão \"Tier 0 / 0.5\" com a grade dos 3 conjuntos e a corrente de missões) e no Melhor conjunto (entram como candidatas nos conjuntos de tanque, com marca, e uma linha de progresso x/8 de cada conjunto). Arquivo novo: feche o jogo e abra de novo.",
        "Gear Finder e Melhor conjunto com layout novo: controles agrupados em linhas com rótulo, botões no tamanho do texto em português, mais linhas na lista.",
        "Lista de desejos dinâmica: atualiza sozinha quando você saqueia ou equipa, barra \"x de y obtidos\", grupo Obtidos que dobra, agrupar por espaço ou por origem, botão Farmar / Parar em cada item.",
        "Melhorias fáceis: colunas Espaço / Ganho / ação alinhadas. Buffs: três números grandes no topo e \"N de M ativos\". Lutas: controles agrupados, detalhes em blocos com título e um aviso quando nenhuma luta está escolhida.",
        "NADA DISSO FOI TESTADO NO JOGO.",
    }, items = {
        "Tier 0 / 0.5 has no tab of its own: the pieces show in Gear finder (T0 / T0.5 Tank / T0.5 Dmg tag in the list, a \"Tier:\" line on each armor slot and a \"Tier 0 / 0.5\" view with the 3-set grid and the quest chain) and in BiS Set (candidates in the tank sets, tagged, and an x/8 progress line per set). New file: close the game and open it again.",
        "Gear finder and BiS Set re-laid out: controls grouped in labelled rows, buttons sized for the Portuguese text, more list rows.",
        "Dynamic wishlist: updates by itself when you loot or equip, \"x of y obtained\" bar, a foldable Obtained group, group by slot or by source, Farm / Stop button on each item.",
        "Easy upgrades: Slot / Gain / action columns aligned. Buffs: three big numbers on top and \"N of M active\". Pulls: grouped controls, details in titled blocks and a note when no fight is picked.",
        "NONE OF THIS IS TESTED IN GAME.",
    } },
    { version = "2.3.2", date = "2026-12-04", by = "Azr", itemsPt = {
        "Sem raides em lugar nenhum: a opção \"Incluir raides\" saiu do Melhor conjunto, do Gear Finder e das Opções, e o loot de raide nunca aparece nas listas (os drops ainda não foram revelados no WoW Forever).",
        "Os conjuntos de tanque não usam mais a lista \"wowsims P1\" (equipamento de raide da fase 1); ficam a Pre-raid, as duas Pre-BiS e o guia do KallTorak.",
        "NÃO TESTADO NO JOGO.",
    }, items = {
        "No raids anywhere: the \"Include raids\" setting is gone from BiS Set, Gear finder and Options, and raid loot never shows in the lists (the drops are not revealed on WoW Forever yet).",
        "The tank sets no longer use the \"wowsims P1\" list (phase 1 raid gear); Pre-raid, both Pre-BiS lists and KallTorak's guide stay.",
        "NOT TESTED IN GAME.",
    } },
    { version = "2.3.1", date = "2026-12-04", by = "Azr", itemsPt = {
        "Revisão de UI/UX em todas as abas: textos que cortavam ou se sobrepunham agora cabem numa linha e mostram o texto inteiro ao passar o mouse; botões largos o bastante para o texto em português.",
        "Ctrl+clique abre o provador nos itens de Gear, Upgrades, Lista de desejos, BiS, Masmorras e Farm; Upgrades também aceita shift+clique para colar o link no chat.",
        "Busca: os resultados ficam abaixo da caixa até você sair dela, mostram o nome da aba em português, a lista de itens vem ordenada (até 25) e o chefe de trash aparece como \"Drop de trash\".",
        "Início: \"Primeiros passos\" se esconde quando não cabe, em vez de passar por cima dos destaques. Buffs: resumo dividido em uma linha principal e uma de detalhes.",
        "Masmorras: \"Ler dicas\" abre direto nas dicas; Talentos: o painel \"Fúria ou Proteção?\" não cobre mais as árvores e elas se ajustam ao mudar o tamanho da janela.",
        "Farm: iniciar uma sessão nova pede confirmação se a anterior tinha contagem. Calculadora: o histórico mostra a hora. Gear: aviso quando os filtros não deixam nenhum item.",
        "Escala da janela limitada ao tamanho da tela; textos apagados um pouco mais legíveis.",
        "NADA DISSO FOI TESTADO NO JOGO.",
    }, items = {
        "UI/UX pass on every tab: text that was cut off or overlapping now fits on one line and shows in full on hover; buttons are wide enough for the Portuguese text.",
        "Ctrl-click opens the dressing room on items in Gear, Upgrades, Wishlist, BiS, Dungeons and Farm; Upgrades also takes shift-click to link the item in chat.",
        "Search: results stay under the box until you leave it, show the tab name in your language, item results are sorted (up to 25) and the trash boss shows as \"Trash drops\".",
        "Home: \"Getting started\" hides when it does not fit, instead of covering the insights. Buffs: summary split into a main line and a detail line.",
        "Dungeons: \"Read tips\" opens straight on the tips; Talents: the \"Fury or Protection?\" panel no longer covers the trees, and the trees follow window resizes.",
        "Farm: starting a new session asks first if the last one had counts. Calculator: history shows the time. Gear: a note when the filters leave no item.",
        "Window scale is capped to the screen size; dim text is a little easier to read.",
        "NONE OF THIS IS TESTED IN GAME.",
    } },
    { version = "2.3.0", date = "2026-12-04", by = "Azr", itemsPt = {
        "Nova aba Tier 0 / 0.5 (grupo Equipamento): o Tier 0 (Valor) e as duas versões do Tier 0.5 que o WoW Forever dá ao guerreiro (Heroism Tanque e Dano), peça por peça. Cada peça mostra se você tem (usando, bolsas ou banco), de onde sai (chefe do Tier 0, etapa do Tier 0.5) e quanto muda o seu Tanque contra o que você usa. Clique marca na lista de desejos, clique direito numa peça Tier 0 torna o chefe seu alvo de farm, Ctrl + clique prova. Embaixo, as 4 etapas da corrente do Tier 0.5, com o que cada uma pede e quais você já fez. Fontes: guias de Tier 0.5 do WoW Forever (warcrafttavern.com, guided.news) e o banco de itens do TRC. Arquivo novo: feche o jogo e abra de novo.",
        "Barra de XP: passar o mouse lista cada missão pronta para entregar, com o nível e o XP que ela dá, as que dão mais XP primeiro (até 15, depois \"+N outras\").",
        "Barra lateral um pouco mais justa, para caber a aba nova na janela no tamanho mínimo.",
        "NADA DISSO FOI TESTADO NO JOGO.",
    }, items = {
        "New Tier 0 / 0.5 tab (Gear group): Tier 0 (Valor) and both Tier 0.5 versions WoW Forever gives a warrior (Heroism Tank and Damage), piece by piece. Each piece shows whether you have it (worn, bags or bank), where it comes from (Tier 0 boss, Tier 0.5 stage) and how it changes your Tank score against what you wear. Click stars it on the wishlist, right-click a Tier 0 piece to make its boss your farm target, Ctrl-click tries it on. Below: the 4 stages of the Tier 0.5 chain, what each asks and which you have done. Sources: the WoW Forever Tier 0.5 guides (warcrafttavern.com, guided.news) and TRC's item database. New file: close the game and open it again.",
        "XP bar: hovering lists each quest ready to turn in, with its level and the XP it gives, most XP first (up to 15, then \"+N more\").",
        "Sidebar a little tighter so the new tab fits the window at its smallest size.",
        "NONE OF THIS IS TESTED IN GAME.",
    } },
    { version = "2.2.1", date = "2026-12-04", by = "Azr", itemsPt = {
        "A aba Masmorras não tem mais as raides (Zul'Gurub, Molten Core, Onyxia, Blackwing Lair, Ruínas de Ahn'Qiraj, Ahn'Qiraj, Naxxramas): os drops delas ainda não foram revelados no WoW Forever. Só as masmorras aparecem. A opção Incluir raides continua valendo para as listas de equipamento. NÃO TESTADO NO JOGO.",
    }, items = {
        "The Dungeons tab no longer lists the raids (Zul'Gurub, Molten Core, Onyxia, Blackwing Lair, Ruins of Ahn'Qiraj, Ahn'Qiraj, Naxxramas): their drops are not revealed on WoW Forever yet. Only the dungeons show. The Include raids setting still applies to the gear lists. NOT TESTED IN GAME.",
    } },
    { version = "2.2.0", date = "2026-12-04", by = "Azr", itemsPt = {
        "O TRC funciona sozinho: não lê mais nada do OneForAll, Questie, Naowh, DungeonJournal nem Auctionator. De onde vem cada item (missão, craft, reputação, drop, vendedor) vem do banco de itens do próprio TRC, feito com os dados do wowsims (licença MIT, crédito em THIRD_PARTY_LICENSES.txt).",
        "As chances de drop agora são medidas por você: o TRC conta os corpos que você saqueia e o que cada um deu, e mostra por exemplo 15% (3/20). Antes de qualquer abate aparece \"nenhuma morte registrada ainda\". Cadeias de missão, coordenadas e retratos dos chefes saíram, porque o banco não tem esses dados.",
        "Anel de marcas: dois cliques num mob abrem um anel com os 8 ícones no cursor; clique num para marcar. Ctrl + dois cliques abre os pings e uma aba traz as marcas no chão. Em combate, segure a tecla Roda de marcas (Teclas de atalho > Troll Regen Companion), aponte e solte: em combate ela marca o seu ALVO. Soltar no meio só fecha o anel; para tirar uma marca use a tecla Tirar a marca ou clique no centro do anel aberto com dois cliques. A barra de antes continua em /trc marks, e /trc marks ring abre o anel.",
        "Lutas: novo bloco Levando golpes, com golpes levados, % evitada, dano levado (medidor do jogo ou vida antes e depois) e o Espírito ou HP5 que a sua regen precisava naquela luta. Uma linha de média sobre a lista faz o mesmo para todas as lutas, por inimigo ou por zona.",
        "A aba Masmorras tem duas colunas: uma lista com todas as masmorras clássicas e do Forever (Shaper's Terrace, Blackmaw Hold e Alcaz Prison inclusive; LBRS e UBRS, as alas de Scarlet Monastery e Dire Maul separadas), com busca e Meu nível, e um card do chefe com nota, o que falta e o seu loot de Espírito primeiro. O resto fica em Detalhes. Os níveis vêm dos dados do TRC ou do localizador de grupos do jogo, nunca chutados.",
        "A aba Alvo de farm ganhou ícones em tudo: chefe, item, sessão, loot e fila.",
        "XP das missões na barra de XP: uma parte dourada mostra a XP das missões prontas para entregar, e o mouse na barra mostra o total e o nível que você alcança. Liga e desliga em Opções ou com /trc questxp.",
    }, items = {
        "TRC works alone: it no longer reads anything from OneForAll, Questie, Naowh, DungeonJournal or Auctionator. Where each item comes from (quest, craft, reputation, drop, vendor) comes from TRC's own item database, built from wowsims' data (MIT license, credit in THIRD_PARTY_LICENSES.txt).",
        "Drop chances are now measured by you: TRC counts the corpses you loot and what each one gave, and shows e.g. 15% (3/20). Before any kill it says \"no kills logged yet\". Quest chains, coordinates and boss portraits are gone, as the database doesn't have them.",
        "Mark ring: double-click a mob to open a ring of the 8 raid icons at the cursor; click one to mark it. Ctrl + double-click opens the pings and a tab holds the ground markers. In combat, hold the Marker wheel key (Key Bindings > Troll Regen Companion), aim and release: in combat it marks your TARGET. Letting go in the middle only closes the ring; to clear a mark use the Clear the mark key or click the centre of a ring opened by double-click. The old bar is still at /trc marks, and /trc marks ring opens the ring.",
        "Pulls: new Getting hit block with hits taken, avoided %, damage taken (the game's damage meter or health before and after) and the Spirit or HP5 your regen needed for that fight. An average line over the list does the same for all fights, by enemy or by zone.",
        "The Dungeons tab is two columns: a list of every classic and Forever dungeon (Shaper's Terrace, Blackmaw Hold and Alcaz Prison included; LBRS and UBRS, the Scarlet Monastery and Dire Maul wings apart), with search and My level, and a boss card with grade, what's missing and your Spirit loot first. The rest is under Details. Levels come from TRC's data or the game's group finder, never guessed.",
        "The Target farm tab has icons everywhere: boss, item, session, loot and queue.",
        "Quest XP on the XP bar: a gold part shows the XP of the quests ready to turn in, and the mouse over the bar shows the total and the level you reach. On and off in Options or with /trc questxp.",
    } },
    { version = "2.1.0", date = "2026-12-04", by = "Azr", itemsPt = {
        "Nova aba Alvo de farm: o chefe que você está farmando, o que falta para solar, o item que você quer com a chance de drop (quando o OneForAll informa) e quantas mortes isso dá, um contador de sessão, o loot do chefe e uma fila de próximos alvos. O botão Abrir do card da Início e /trc farm levam até ela.",
        "Melhor conjunto tem dois conjuntos de tanque: Farm de ouro (Espírito, HP5 e Defesa valem em dobro, para puxar sala após sala sozinho) e Raid / Masmorra (seus pesos de tanque, Espírito e HP5 valem um quarto). Eles incluem as peças de tanque das listas do wowsims e do guia do KallTorak, mesmo sem Espírito, e mostram Vigor, Defesa, armadura e bloqueio do conjunto.",
        "A aba Espírito + Tanque agora se chama Achar equipamento. A pontuação continua a mesma: Espírito e HP5 somados aos atributos de tanque.",
        "Início sem sobreposições: o contador da lista não fica mais em cima do progresso dos Primeiros passos, o card de Krol'dok esconde as linhas vazias.",
        "Comandos lista os addons que funcionam junto com este (Spirit Watch, Auctionator, Questie, OneForAll, Forever Dungeon Journal, NaowhForever BiS, BugGrabber), o que cada um acrescenta e se está ligado.",
    }, items = {
        "New Target farm tab: the boss you farm, what is missing to solo it, the item you want with its drop chance (when OneForAll gives one) and how many kills that means, a session counter, the boss's loot and a queue of next targets. Home's Open button and /trc farm go there.",
        "BiS Set has two tank sets: Gold farm (Spirit, HP5 and Defense count double, to pull room after room solo) and Raid / Dungeon (your Tank weights, Spirit and HP5 count a quarter). They include the tank pieces from wowsims' lists and KallTorak's guide even without Spirit, and show the set's Stamina, Defense, armor and block.",
        "The Spirit + Tank tab is now called Gear finder. The score stays the same: Spirit and HP5 added to the tank stats.",
        "Home no longer overlaps: the list counter stays off Getting started's progress, the Krol'dok card hides empty rows.",
        "Commands lists the add-ons that work together with this one (Spirit Watch, Auctionator, Questie, OneForAll, Forever Dungeon Journal, NaowhForever BiS, BugGrabber), what each one adds and whether it is on.",
    } },
    { version = "2.0.0", date = "2026-11-30", by = "Azr", itemsPt = {
        "A aba Equipamento de Espírito agora se chama Espírito + Tanque, como a pontuação dela: Espírito e HP5 primeiro, depois os atributos de tanque. O nome muda também no menu do ícone do minimapa, nas Opções e no Melhor conjunto.",
    }, items = {
        "The Spirit Gear tab is now called Spirit + Tank, like its score: Spirit and HP5 first, then the tank stats. The name changes in the minimap button's menu, the Options and BiS Set too.",
    } },
    { version = "1.9.9", date = "2026-11-30", by = "Azr", itemsPt = {
        "A pontuação do equipamento agora é Espírito + Tanque: Espírito e HP5 primeiro, depois Vigor, armadura, Defesa, esquiva, aparar e bloqueio pelos seus pesos de tanque. Vale para a aba Equipamento de Espírito, os alvos de cada espaço, as Melhorias fáceis, o BiS e a dica do item. O botão \"Espírito + Tanque\" (ou Opções -> Pesos de tanque) volta para só regeneração.",
        "Novo filtro \"Fonte\" na aba Equipamento de Espírito: Todos, Missão, Craft, Drop, BoE / AH ou Outros (PvP e reputação). A lista, o alvo do espaço e a próxima melhoria seguem a fonte escolhida. Missões vêm da nossa lista e do Questie; craft e reputação, do OneForAll.",
        "A leitura dos itens agora guarda também poder de ataque, esquiva, aparar, chance e valor de bloqueio. A lista é conferida de novo em segundo plano, sem sumir da tela.",
    }, items = {
        "The gear score is now Spirit + Tank: Spirit and HP5 first, then Stamina, armor, Defense, dodge, parry and block by your Tank weights. It ranks the Spirit Gear tab, each slot's target, Easy upgrades, BiS and the item tooltip. The \"Spirit + Tank\" button (or Options -> Tank weights) goes back to regen only.",
        "New \"From\" filter on the Spirit Gear tab: All, Quest, Craft, Drop, BoE / AH or Other (PvP and reputation). The list, the slot's target and the next upgrade follow the source you pick. Quests come from our list and Questie; crafts and reputation from OneForAll.",
        "The item reader now also keeps attack power, dodge, parry, block chance and block value. The list is re-checked in the background without leaving the screen.",
    } },
    { version = "1.9.8", date = "2026-11-30", by = "Azr", itemsPt = {
        "A dica do item agora compara só como você joga: Tanque em cima, depois Regeneração. A linha de Fúria saiu, e os pesos dela também (Opções -> Pesos de tanque, ou /trm specweight prot).",
        "Na página da masmorra, o loot de Espírito / HP5 volta a ficar em cima. As peças do Krol'dok Battlegear descem para logo abaixo, numa seção \"Set de tanque\", e cada peça que falta mostra quanto ela muda o seu Tanque contra o que você usa.",
    }, items = {
        "Item tooltips now compare only the way you play: Tank on top, then Regen. The Fury line is gone, and so are its weights (Options -> Tank weights, or /trm specweight prot).",
        "On the dungeon page, the Spirit / HP5 loot is back on top. The Krol'dok Battlegear pieces move just below it, in a \"Tank set\" section, and each piece you lack shows how much it changes your Tank score over what you wear.",
    } },
    { version = "1.9.7", date = "2026-11-29", by = "Azr", itemsPt = {
        "As peças do Krol'dok Battlegear agora aparecem com destaque na página da masmorra: no Trash Drops e no Nar'gurk, uma seção própria mostra cada peça que cai ali, se você tem ou falta, se é BoE (dá para comprar na AH) ou vincula ao pegar (farme aqui), e quantas você usa. Antes elas ficavam escondidas porque não têm Espírito.",
        "Com o Spirit Watch ligado, cada peça BoE que falta mostra o preço na AH agora, se está barata ou cara contra o normal e quem vende; os vendedores, os depósitos que perderam e uma oferta ficam na aba Krol'dok do Spirit Watch. A dica do item também mostra \"Na AH agora\" para essas peças quando o Spirit Watch já tem o preço e o preço normal para comparar.",
    }, items = {
        "The Krol'dok Battlegear pieces now stand out on the dungeon page: on Trash Drops and Nar'gurk, a section of their own shows each piece that drops there, whether you have it or lack it, whether it is BoE (buy it on the AH) or bind on pickup (farm it here), and how many you wear. They were hidden before because they have no Spirit.",
        "With Spirit Watch on, each BoE piece you lack shows its AH price now, whether it is cheap or pricey against the usual price, and who sells it; the sellers, the deposits they lost and an offer are on Spirit Watch's Krol'dok tab. The item tooltip shows \"On the AH now\" for these pieces too once Spirit Watch has a price and a usual price to compare.",
    } },
    { version = "1.9.6", date = "2026-11-29", by = "Azr", itemsPt = {
        "As masmorras do Companion agora mostram também o que cai dos inimigos comuns (trash), além dos chefes - por exemplo as peças vincula-ao-equipar do Krol'dok Battlegear (ombreiras, calça e manoplas) na Krol'dok Stronghold. Vem do DungeonJournal, como as listas de receitas e baús quando a masmorra tem.",
    }, items = {
        "The Companion's dungeons now show what the regular enemies drop (trash), not only the bosses - for example the bind-on-equip Krol'dok Battlegear pieces (pauldrons, legplates, gauntlets) in Krol'dok Stronghold. It comes from DungeonJournal, like the recipe and chest lists where a dungeon has them.",
    } },
    { version = "1.9.5", date = "2026-11-28", by = "Azr", itemsPt = {
        "As dicas de masmorra, as mecânicas dos chefes e o básico de regen de Troll agora aparecem em português (os nomes do jogo continuam em inglês, como no cliente). A busca acha uma dica pela palavra em português ou em inglês.",
        "Em combate a janela de regen mostra só a regen e a vida com o número grande; a luta, as estatísticas, a linha de solo, os buffs e os atalhos se recolhem (dá para mudar nas Opções). Ao fechar as Opções do jogo ou o \"Tipos...\", o Companion volta na aba em que você estava.",
        "Botões maiores na janela de regen, o texto completo de cada comando ao passar o mouse, a dica da Lista de desejos não sai mais da página, e os últimos textos em inglês (contagem das listas, \"Luta em\", \"Desconhecido\") agora em português. NÃO TESTADA NO JOGO.",
    }, items = {
        "Dungeon tips, boss mechanics and the Troll regen basics now show in Portuguese when the add-on is in Portuguese (game names stay in English, as on the client). Search finds a tip by a Portuguese or an English word.",
        "In combat the regen window shows only regen and health with the big number; the fight, stats, solo line, buffs and shortcuts fold away (change it in Options). Closing the game's Settings or \"Types...\" brings the Companion back on the tab you were on.",
        "Bigger buttons on the regen window, every command's full text on hover, a Wishlist hint that no longer runs off the page, and the last English bits (list counts, \"Pull in\", \"Unknown\") now in Portuguese. NOT TESTED IN GAME.",
    } },
    { version = "1.9.4", date = "2026-11-28", by = "Azr", itemsPt = {
        "Nada que você construiu some sem perguntar: Restaurar trocas, Restaurar valores e os pesos de Fúria/Proteção pedem confirmação. Um item \"Conseguido\" na lista de desejos volta com Shift + clique direito.",
        "As abas dizem o que falta em vez de parecerem vazias: Questie, OneForAll, DungeonJournal e Spirit Watch aparecem pelo nome quando estão desligados, e Talentos diz o que enviar se o jogo não entregar as árvores. Cliques que não fazem nada explicam o motivo.",
        "Os pesos ficam entre 0 e 10 (e o /trm set com os limites das Opções), o Melhor conjunto mostra unidades legíveis com cabeçalho e diz que ordena por regen, e os atalhos da janela de regen não fecham uma aba já aberta. NÃO TESTADA NO JOGO.",
    }, items = {
        "Nothing you built disappears without asking: Reset swaps, Reset values and the Fury/Protection weights ask first. A wishlist item marked \"Got it\" comes back with Shift+right-click.",
        "Tabs say what is missing instead of looking empty: Questie, OneForAll, DungeonJournal and Spirit Watch are named when they are off, and Talents says what to send if the game gives no trees. Clicks that do nothing explain why.",
        "Weights stay between 0 and 10 (and /trm set keeps the Options limits), the BiS set shows readable units with a header and says it is ordered by regen, and the regen window's shortcuts no longer close a tab that is already open. NOT TESTED IN GAME.",
    } },
    { version = "1.9.3", date = "2026-11-28", by = "Azr", itemsPt = {
        "O número de regen em combate agora avisa quando é estimativa (\"~\") e passa a \"calibrado\" quando os seus próprios ticks em descanso o ajustam. O rótulo da janela de regen fica fixo (\"REGEN EM COMBATE\") e o cronômetro da luta só aparece durante a luta, sem vermelho.",
        "Mais fácil de ler: textos do pergaminho, botões desativados, e o \"+N\" das melhorias em Equipamento agora em dourado (vermelho só para acima do seu nível). Lutas esconde os números vazios quando nenhuma luta está escolhida.",
        "Pequenos acertos: saiu das Opções um aviso errado (\"também na aba Início\") e os temas \"Aliança\" e \"Clássico\" ganharam os acentos. NÃO TESTADA NO JOGO.",
    }, items = {
        "The in-combat regen number now says when it is an estimate (\"~\") and switches to \"calibrated\" once your own resting ticks have tuned it. The regen window's label stays put (\"IN-COMBAT REGEN\") and the fight timer only shows during a fight, never in red.",
        "Easier to read: parchment text, disabled buttons, and Spirit Gear's upgrade \"+N\" now in gold (red only for above your level). Pulls hides empty numbers when no fight is selected.",
        "Small fixes: a wrong \"also on the Home tab\" note left Options, and the \"Aliança\" and \"Clássico\" themes got their accents. NOT TESTED IN GAME.",
    } },
    { version = "1.9.2", date = "2026-11-28", by = "Azr", itemsPt = {
        "Regen para solar: na página de um chefe que alguém já solou (The Questioner, Withermaw, Princess Theradras, os chefes de Alcaz Prison), você vê a sua regen em combate ao lado da de quem solou - nível, Espírito, hp/s, com o link da fonte - e quanto falta para igualar em HP5 ou em Espírito.",
        "Só números que o vídeo ou post da pessoa diz; a conta para chegar lá usa a fórmula do addon (1 HP5 = 0,2 hp/s). É uma referência, não uma promessa. NÃO TESTADA NO JOGO.",
    }, items = {
        "Regen to solo it: on a boss someone has soloed (The Questioner, Withermaw, Princess Theradras, the Alcaz Prison bosses), you see your in-combat regen next to theirs - level, Spirit, hp/s, with the source link - and how much HP5 or Spirit you'd need to match it.",
        "Only the numbers their own video or post states; the math to get there is the add-on's formula (1 HP5 = 0.2 hp/s). A reference, not a promise. NOT TESTED IN GAME.",
    } },
    { version = "1.9.1", date = "2026-11-28", by = "Azr", itemsPt = {
        "Ao abrir o Companion depois de uma atualização, um quadro mostra as novidades daquela versão em poucas frases, em português ou inglês. \"Ver tudo\" abre esta aba; \"Entendi\" fecha até a próxima versão.",
        "As novidades da 1.8.6 em diante também estão em português aqui. NÃO TESTADA NO JOGO.",
    }, items = {
        "When you open the Companion after an update, a card tells you what's new in that version in a few lines, in your language. \"See all\" opens this tab; \"Got it\" closes it until the next version.",
        "The changes from 1.8.6 on are in Portuguese here too. NOT TESTED IN GAME.",
    } },
    { version = "1.9.0", date = "2026-11-28", by = "Azr", itemsPt = {
        "Um guia de craft para a subida inteira: Melhorias fáceis > \"Craft por nível\" lista cada peça de Espírito / HP5 fabricável dos tipos de armadura e arma que você usa, do nível 1 ao 60, em faixas de dez. Cada uma é comparada com o melhor item não fabricado daquele espaço até o nível dela, então as que valem a pena fazer ganham estrela (20% ou mais acima de tudo, ou a única) - como uma peça de Ferraria de nível baixo que segura vários níveis.",
        "Cada linha diz a profissão e a perícia, se você já pode fazer e de onde vem a receita, com um botão Mapa até o vendedor. Receitas lidas ao vivo do OneForAll. NÃO TESTADA NO JOGO.",
    }, items = {
        "A crafting guide for the whole climb: Easy upgrades > \"Crafting by level\" lists every crafted Spirit / HP5 piece of the armor and weapons you use, level 1 to 60, in bands of ten. Each one is measured against the best item that isn't crafted for that slot up to its level, so the pieces worth making stand out with a star (20% or more above anything else, or the only one) - like a low-level Blacksmithing piece that carries you for levels.",
        "Every row says the profession and skill, whether you can make it now, and where the recipe comes from, with a Map button to its vendor. Recipes read live from OneForAll. NOT TESTED IN GAME.",
    } },
    { version = "1.8.9", date = "2026-11-28", by = "Azr", itemsPt = {
        "Equipamento de reputação no seu radar: um item vendido pelo intendente de uma facção diz o nível de reputação que pede, onde você está agora e onde fica o vendedor - \"Honrado com Darkspear Raiders (você: Amigável) - Creeg Bothunk, The Barrens (65.0, 34.4)\". Aparece nas dicas de item, na Lista de desejos, em Equipamento de Espírito e como grupo próprio em Melhorias fáceis, com botão Mapa. Dados lidos ao vivo do OneForAll.",
        "Cadeias de missões: quando a recompensa fica no fim de uma cadeia, a dica diz quantas missões são e onde ela começa, para você começar pela certa (dados do Questie). NÃO TESTADA NO JOGO.",
    }, items = {
        "Reputation gear is on your radar: an item a faction's quartermaster sells tells you the standing it needs, where you stand now and where the vendor is - \"Honored with Darkspear Raiders (you: Friendly) - Creeg Bothunk, The Barrens (65.0, 34.4)\". It shows in item tooltips, the Wishlist, Spirit Gear, and as its own group in Easy upgrades with a Map button. Data read live from OneForAll.",
        "Quest chains: when a reward sits at the end of a chain, the tooltip says how long the chain is and where it begins, so you start at the right quest (Questie's data). NOT TESTED IN GAME.",
    } },
    { version = "1.8.8", date = "2026-11-28", by = "Azr", itemsPt = {
        "O Troll Regen e o Spirit Watch agora conversam: quando o Spirit Watch tem um bom negócio para um item, a dica dele diz - \"Na AH agora: 42 de prata (COMPRAR, -29% do normal) · o vendedor, há 4 dias\" - em qualquer lugar que você passar o mouse (Equipamento, BiS, Melhorias, Lista de desejos).",
        "Lista de desejos: um item que um vendedor real tem barato agora diz \"Barato na AH agora\" com o preço dele, e um clique abre o negócio no Spirit Watch, pronto para sussurrar. Sem o Spirit Watch nada muda; a linha da dica pode ser desligada em Opções > Exibição. NÃO TESTADA NO JOGO.",
    }, items = {
        "Troll Regen and Spirit Watch now talk to each other: when Spirit Watch has a good deal for an item, its tooltip says so - \"On the AH now: 42 silver (BUY, -29% vs usual) · the seller, 4 days\" - everywhere you hover it (Spirit Gear, BiS, Upgrades, Wishlist).",
        "Wishlist: an item a real seller has cheap right now says \"Cheap on the AH now\" with their price, and a click opens that deal in Spirit Watch, ready to whisper. Without Spirit Watch nothing changes; the tooltip line can be turned off in Options > Display. NOT TESTED IN GAME.",
    } },
    { version = "1.8.7", date = "2026-11-28", by = "Azr", itemsPt = {
        "Masmorras: a página do chefe abre no que importa para você - os drops de Espírito / HP5 dos tipos que você usa, melhorias primeiro e quanto superam o seu. A tabela inteira fica recolhida em \"Todos os drops\".",
        "Lutas: quatro cartões no topo respondem o principal de relance - sua luta mais longa, onde a regen mais curou, sua melhor regen e o inimigo que você mais enfrenta. Um clique abre a luta.",
        "Talentos: ícones redondos como os do jogo, e a lista de builds diz para que serve cada uma e de quem é (as duas Protection 1-60 não parecem mais iguais). NÃO TESTADA NO JOGO.",
    }, items = {
        "Dungeons: a boss page opens on what matters to you - its Spirit / HP5 drops of the armor and weapons you use, upgrades first with how much they beat yours. The whole loot table waits folded under \"All drops\".",
        "Pulls: four cards on top answer the big questions at a glance - your longest fight, where regen healed most, your best regen and the enemy you fight most. A click opens that fight.",
        "Talents: round icons like the game's own, and the build list says what each build is for and whose it is (the two Protection 1-60 builds no longer look the same). NOT TESTED IN GAME.",
    } },
    { version = "1.8.6", date = "2026-11-28", by = "Azr", itemsPt = {
        "Preços mais fáceis de ler: o número com a moeda do jogo, então 42 de prata não parece mais \"4200\" (Lista de desejos).",
        "Nada sem volta acontece sem querer: apagar uma luta, /trm wipe e trocar um plano de talentos agora perguntam antes.",
        "Troque o idioma de onde estiver: a pílula EN/PT, /trm lang, ou Opções > Geral.",
        "Equipamento de Espírito: o clique direito só esconde o item (a estrela fica no botão dela), e a linha da pontuação mostra os pesos que você usa de verdade, com \"seus pesos\" quando você mudou algum.",
        "O Início cabe na página: o cartão do Krol'dok começa recolhido até você usar uma peça, e os Primeiros passos voltam a aparecer. \"Farmando\" só fica enquanto o alvo é o chefe que dropa o item. O botão da Calculadora liga a janela quando ela estava desligada. NÃO TESTADA NO JOGO.",
    }, items = {
        "Prices are easier to read: the number with the game's own coin, so 42 silver no longer reads like \"4200\" (Wishlist).",
        "Nothing you can't undo happens by accident: deleting a pull, /trm wipe and replacing a talent plan now ask first.",
        "Change the language wherever you are: the EN/PT pill, /trm lang, or Options > General.",
        "Spirit Gear: right-click hides an item and nothing else (the star stays on its own button), and the score line shows the weights you really use, with \"your weights\" when you changed them.",
        "Home fits the page: the Krol'dok card starts folded until you wear a piece, so First steps shows again. \"Farming\" only stays on while your target is the boss that drops that item. The Calculator's button turns the window back on when it was off. NOT TESTED IN GAME.",
    } },
    { version = "1.8.5", date = "2026-11-28", by = "Azr", items = {
        "Character window side tab: it now finds the column of mode tabs on its own and sits under the last one, with the same parent, strata and level, so it isn't drawn under them. A second tab under it opens Spirit Watch (auction house) when that add-on is loaded. /trc tabcheck prints where the tabs are. NOT TESTED IN GAME yet.",
    } },
    { version = "1.8.4", date = "2026-11-28", by = "Azr", items = {
        "Item tooltips say what the Regen / Fury / Protection percents were measured against (\"Compared with: Aegis of the Scarlet Commander (off hand)\"): a one-hander is put against the weaker of your two hands, which can be your shield. When the swap costs armor, a red line says how much (Regen and Fury don't count armor). Double-checked.",
    } },
    { version = "1.8.3", date = "2026-11-28", by = "Azr", items = {
        "Wishlist: items the game hadn't sent yet no longer stay as \"item 12345\" with a \"?\": the icon shows at once and the page redraws with the name as soon as the item arrives (the dungeon loot lines too).",
        "Dungeons: Trash Drops, Recipes & Patterns and loot chests get DungeonJournal's own icons (no more yellow dots) and say what they are instead of a solo grade; bosses without a portrait get a skull.",
        "Dungeons: boss levels now come from DungeonJournal (Library: Houndmaster Loksey 34...), so \"Level ?\" is gone where it knows them and the solo estimate uses the real level.",
        "Dungeons: Blueprints (and Plans / Pattern / Formula... by name) go in the folded Recipes section, not the loot table; loot lines no longer overlap.",
    } },
    { version = "1.8.2", date = "2026-11-28", by = "Azr", items = {
        "A Troll Regen tab with the troll icon on the character window (C), in the column of round tabs at its right, made from the game's own side-tab template; click opens the Companion, hover shows your regen now. It goes under the last tab of the column, never moves in combat, and Options -> Display turns it off.",
    } },
    { version = "1.8.1", date = "2026-11-28", by = "Azr", items = {
        "Double-checked: crafting now counts neutral recipe vendors (Booty Bay, Gadgetzan...: Map works for them), quest recipes, your profession skill as this client lists it, and says \"learn the recipe\" when you have the skill but not the recipe. Dungeons: recipes only OneForAll knows go in the folded Recipes section too. Easy upgrades: the numbers move to the row's edge when there is no Map button; +0 reads \"at your level\". Old auction house texts updated.",
    } },
    { version = "1.8.0", date = "2026-11-28", by = "Azr", items = {
        "The auction house is all in Spirit Watch now: the Auction House tab, its options page, the Spirit Scan button, the floating window's coin, the Home card and the tooltip's auction price leave Troll Regen Companion. Your scans, price history and auction settings move to Spirit Watch by themselves the first time it loads. /trm ah and /trm ahscan open Spirit Watch.",
        "Troll Regen Companion keeps the base: regen, Spirit / HP5 score, gear, BiS, Easy upgrades, crafting, dungeons, talents and the wishlist (Spirit Watch still sends its for-sale and cheap alerts there).",
    } },
    { version = "1.7.0", date = "2026-11-28", by = "Azr", items = {
        "Crafting: every recipe of the game read live from OneForAll (what it makes, profession, skill, where the recipe comes from). Easy upgrades gets a Crafted group - crafted Spirit / HP5 upgrades for you, with your skill, the recipe's vendor or drop, and Map to mark the vendor.",
        "Easy upgrades: a level range button (up to +0, +2, +5 or +10 levels above you) and an icon on every group.",
        "Dungeons: recipes leave the loot table for a Recipes section of their own, folded behind its [+]. Each recipe shows its icon, the item it makes, the profession and skill, and +score when that item beats what you wear.",
    } },
    { version = "1.6.1", date = "2026-11-28", by = "Azr", items = {
        "Auction house upgrades move to Spirit Watch, its own add-on: with it on, the Auction House tab, the floating window's coin, the Home card and /trm ah open Spirit Watch - upgrades as cards, who sells each one, how long they have had it, what it cost them, and an offer ready to whisper. The scan and the Spirit / HP5 scores stay here.",
        "The Spirit Scan button no longer sits on Auctionator's tabs: with Spirit Watch it is replaced by a round icon in the auction house title bar; without it, it moves to the title bar, next to the close button.",
    } },
    { version = "1.6.0", date = "2026-11-28", by = "Azr", items = {
        "Portuguese everywhere: with PT on, every tab, button, tooltip, the floating window, search, options and prints are in Brazilian Portuguese with accents and no abbreviations (about 900 texts). Item, boss, zone, talent and addon names stay as the game shows them.",
        "Sidebar grouped by what it does - Regen (Home, Pulls, Buffs), Gear (Spirit Gear, BiS, Easy upgrades, Wishlist, Auction House, Calculator), Dungeons & talents, Help (Commands, Changelog) - with a new Settings entry at the end that opens the options.",
        "Appearance (the theme picker) left Home: it lives in Settings, with the fonts. Target farm moves up.",
        "Fewer colours: the dozen near-identical greens, reds, golds and greys fold into one each - green good, red bad, gold labels, a dim shade for secondary text - so the information stands out.",
        "More room: the window's content sits further from the frame, the corner ornaments are smaller and sit on the frame, the pane flourishes sit above the edge; Home's Optimize box no longer has its buttons under the emblem.",
    } },
    { version = "1.5.9", date = "2026-11-28", by = "Azr", items = {
        "Five full design concepts (Appearance on Home or Options; new art, needs a full game restart once), each with its own ornaments, surface texture, title font and vivid palette: Gold & Wine (filigree, wood and leather), Troll (bone tusks with voodoo marks, jungle wood, purple and orange, Morpheus titles), Horde (iron brackets with spikes and bronze rivets, iron plate, blood red, Skurri titles), Alliance (gold filigree with sapphires, white stone and marble, royal blue) and Pirate (rope and brass, an anchor, ship planks, sea green and crimson, Morpheus titles). Iron & Parchment stays as the plain option.",
        "Rare blue and epic purple item names are a lighter shade of their colour on dark backgrounds, so they read clearly (they still turn dark on parchment).",
    } },
    { version = "1.5.8", date = "2026-11-28", by = "Azr", items = {
        "Dungeons, after OneForAll's and DungeonJournal's journals: each dungeon's icon and each boss's portrait sit in a round gold ring; bosses are numbered (1. Houndmaster Loksey) with their level under the name; shorter lines (tips only when there are some).",
        "Dungeons: the boss header has a big ringed portrait with a level badge, the name in gold, Set as farm target as the red main action, and a gold rule; the boss page scrolls with a slim gold bar (no grey arrows); each drop of the loot table stays on one line.",
        "Fixed: the note at the foot of Dungeons ran into the list's count - it is gone (the grade already says \"estimate\" and the loot names its sources).",
        "Gold & Wine: a switch that is on no longer turns red - it keeps its brown tile with a gold edge and gold letters; wine red is kept for each screen's main action (Set as farm target, Shopping list, Open the calculator).",
    } },
    { version = "1.5.7", date = "2026-11-28", by = "Azr", items = {
        "Dungeons: the boss page is an accordion - each part (What you need, Why this grade, The boss, How players beat it, Spirit / HP5 loot, Loot table, Your tries, Watch) has its own icon, a count and a [+]/[-] to fold it; what you fold stays folded. The long parts (why, tips, tries, videos) start folded.",
        "Dungeons: every dungeon in the list shows its own icon (from DungeonJournal); Spirit / HP5 loot lines show the item icon; shorter texts.",
        "Gold & Wine buttons in relief: warmer brown, a crisper bronze edge, a gold-lit top line and a shadowed bottom one; brighter letters.",
        "Home: the Target farm box has room so its lines never touch the buttons; the version number sits clear of the gold corner.",
    } },
    { version = "1.5.6", date = "2026-11-28", by = "Azr", items = {
        "Contrast checked against the new brown backgrounds: 88 fixed text colours that read below 4.5:1 (greys like 888888 / 77736a, reds like d06050 / ff6060, the dark green of \"measured\") are brighter now; separators stay softer at 3:1. On parchment they still turn into dark inks.",
        "More air between lines: wrapped text has 2 px between lines, the Dungeons boss page leaves 5 px between lines and more room under each heading (headings in the theme's gold), Spirit Gear's notes, BiS's swap lines and Home's \"What your fights say\" cards are spaced out, and those cards no longer cut their second line.",
    } },
    { version = "1.5.5", date = "2026-11-28", by = "Azr", items = {
        "Gold & Wine depth (new art, needs a full game restart once): wood grain on the window frame, a soft leather mottle on window bodies, panes, sidebar tabs, list rows and buttons, and edges that darken inward on windows and panes - no flat colour left.",
    } },
    { version = "1.5.4", date = "2026-11-28", by = "Azr", items = {
        "Gold & Wine recoloured to warm wood and leather browns, measured from the reference: a thick wood frame lit along the top, warm brown tiles and panes instead of black, gold kept for the corner ornaments, the thin inner line and the titles.",
    } },
    { version = "1.5.3", date = "2026-11-28", by = "Azr", items = {
        "Gold & Wine details (new art, needs a full game restart once): gilded corner brackets on the window's four corners, a gold flourish centred on top of the bigger panes, and the sidebar icons cut round inside a metal ring - gold on the open tab, silver on the others.",
        "Gold & Wine: the scenery shows faintly at the foot of the sidebar, fading out toward the tabs.",
    } },
    { version = "1.5.2", date = "2026-11-28", by = "Azr", items = {
        "Gold & Wine retuned from colours measured on the reference windows: warm near-black body, tab tiles darker than the window with grey-bronze edges, the open tab black-red with a gold edge and gold letters, buttons with light beige letters, and \"on\" buttons in deep lacquer red (darker at the top) with peach-gold letters.",
        "Gold & Wine: content panes are a lighter warm brown so the dark rows stand out on them; fields and edges use the measured metal tones.",
    } },
    { version = "1.5.1", date = "2026-11-28", by = "Azr", items = {
        "New default look, Gold & Wine: warm black windows with a gold frame and a fine gilded line inside, light from the top fading to black.",
        "Gold & Wine: the sidebar tabs are dark tiles with the icon in a gold frame; the open tab gets a gold edge, a warm glow and gold letters.",
        "Gold & Wine: buttons are bevelled tiles with gold letters and a lit top; a switch that is on turns wine red with a gold edge. The close button is a small wine-red square.",
        "Gold & Wine: list rows are lit from the top with bronze edges. Turned on once for everyone; Appearance on Home or Options can switch back to any other theme.",
    } },
    { version = "1.5.0", date = "2026-11-28", by = "Azr", items = {
        "New look for every button: pills with fully round ends, so switches and filters read as chips; the sheen stays inside the round ends.",
        "The \"Show:\" label of the Cloth / Leather / Mail / Plate switches is gold like Sort: and Filter:.",
    } },
    { version = "1.4.9", date = "2026-11-28", by = "Azr", items = {
        "Spirit Gear: the three filter rows line up in one column - Sort:, Filter: and Show: - so they read as a set.",
        "Lines cut with \"...\" can be read whole: mouse over them (Home's Krol'dok box and its footer, the \"What your fights say\" note, the Auction House scan line).",
    } },
    { version = "1.4.8", date = "2026-11-28", by = "Azr", items = {
        "More contrast: secondary text is brighter and warmer instead of the game's grey, and row outlines stand out a bit more, in every theme.",
        "More room: lists have more space between rows, and wrapped text has a little air between lines.",
        "Dungeons: the boss's name and dungeon line get the whole width (Set as farm target and Loot table moved under them), and a long recipe list shows 6 with \"+N more\" (all of them are in the Loot table window).",
        "Lists: Shift + mouse wheel scrolls a whole page.",
    } },
    { version = "1.4.7", date = "2026-11-28", by = "Azr", items = {
        "Fixed broken text: Home's \"What your fights say\" note no longer sits on the [-] button; Buffs & Food names stay on one line; the boss header in Dungeons keeps the dungeon line clear of the buttons and the grade on one line; BiS's \"The set, slot by slot\" no longer touches the regen lines.",
    } },
    { version = "1.4.6", date = "2026-11-28", by = "Azr", items = {
        "Fixed: Spirit Gear's Cloth / Leather / Mail / Plate switches ran past the window's edge. They have their own line now, under the filters.",
    } },
    { version = "1.4.5", date = "2026-11-28", by = "Azr", items = {
        "Dungeons: every dungeon DungeonJournal knows is now in the list (Gnomeregan, Scarlet Monastery, Uldaman, Stratholme, Dire Maul, Blackrock and more), each boss with its portrait, loot table and OneForAll drop chances. Their bosses have no level there yet, so they show level ? and no solo estimate.",
    } },
    { version = "1.4.4", date = "2026-11-27", by = "Azr", items = {
        "Dungeons: bosses show their portraits (DungeonJournal's), in the boss list and next to the boss's name.",
        "Dungeons: new Loot table button on each boss: a window with every drop, its real item icon in its quality colour, slot, drop chance and +score when it is an upgrade. Mouse over for the tooltip, shift-click to link, star for the wishlist. The loot lines in the boss page show the icons too.",
        "Fixed: drop chances missing. OneForAll's chances are now matched by boss name loosely (case, punctuation, a leading \"The\"), and found even when the dungeon is named differently.",
    } },
    { version = "1.4.3", date = "2026-11-27", by = "Azr", items = {
        "Cheap alerts: the item is added by itself to an Auctionator shopping list called \"Troll Regen - Cheap\" (exact name), and the alert says so. The list is kept apart from the cart's \"Troll Regen Companion\" list.",
    } },
    { version = "1.4.2", date = "2026-11-27", by = "Azr", items = {
        "Dungeons: every boss of every dungeon now shows its whole loot table, each drop with its chance, its slot and type, and +score when it is an upgrade for you; recipes listed below. Mouse over for the tooltip, shift-click to link.",
        "The drops come from DungeonJournal (Exehn) and the chances from OneForAll (Smoergi), read live when those add-ons are installed (either one is enough).",
    } },
    { version = "1.4.1", date = "2026-11-27", by = "Azr", items = {
        "Auction House: real prices from Auctionator. Every Auctionator search (Shopping list too) now updates the items on our list by their exact name, suffix included; an item the search no longer finds is taken off as sold. The full auction list can be minutes old and still hold auctions already bought, the search is what is really there.",
        "Auction House: with no newer search this session, Auctionator's price from today replaces a scan of ours from an earlier day.",
    } },
    { version = "1.4.0", date = "2026-11-27", by = "Azr", items = {
        "New look, after GuildOS's Salao: windows, cards, buttons, rows and fields have truly round corners (the add-on's own art, no more tooltip borders), windows sit on a soft shadow inside a metal frame, and the parchment cards have grain, a shadow and a darker edge like a sheet of paper.",
        "New fonts: titles in Cinzel, text in Alegreya Sans (both free fonts, SIL Open Font License). Options -> Appearance -> Use the game's font switches back. Close and reopen the game once so the new fonts load.",
        "Spacing: one scale for paddings, gaps and row heights (Skin.SP); joined buttons now keep a small gap so each keeps its round corners.",
    } },
    { version = "1.3.7", date = "2026-11-27", by = "Azr", items = {
        "Auction House: prices follow Auctionator. When Auctionator's scan or a search sees an item after our last scan, its price shows (tagged \"Auctionator price\"), so a sold item shows what the next copy costs.",
        "Cheap alerts: Ankh of Life, Lifestone and the items of your BiS set pop up an alert when one is for sale far under its usual price (the same rule as DEAL).",
        "Auction House: the weapons sit in two rows (Main Hand, Off Hand, Shield, Ranged) so names and prices fit; Cloth / Leather / Mail / Plate moved to the top row so they stay inside the window; the Sort buttons now sort Deals too.",
        "Off Hand and Shield compare with what is in your off hand (or your two-hander), in the Auction House and Easy upgrades: no more every-shield-is-an-upgrade with a two-hander on.",
        "BiS Set: the 3D character is dressed only when the set changes (it reloaded every refresh and came out half drawn), with the weapons in their own hands.",
        "BiS Set: right-click on a line undoes a swap without adding the item to the wishlist.",
        "Dungeons: mouse over a loot item to see its tooltip (shift-click links it). The loot list shows only upgrades over what you wear, of the types switched on.",
        "Dungeons: boss kills in a group are no longer logged as solos.",
        "Talents: the three trees get their real width, and the build description has room for three lines.",
        "Calculator: armor that can't be weighed yet says so, instead of showing +0.00.",
        "Fixed: an error every 20 seconds after switching EN/PT or the theme with the Companion closed.",
        "Portuguese: one-word translations no longer change parts of longer words or names; the loading note in the Auction House is translated.",
        "Off Warriors the item scanner stays idle too.",
    } },
    { version = "1.3.6", date = "2026-11-27", by = "Azr", items = {
        "The Companion comes on top when you open it or click it (another addon's window, like GuildOS's \"Since your last login\", could sit over it).",
        "BiS Set: the set buttons are wider, so \"Combat regen\" is no longer cut.",
        "Fixed: Spirit Scan closed the Companion when the Auction House tab was already open.",
    } },
    { version = "1.3.5", date = "2026-11-27", by = "Azr", items = {
        "Spirit Scan button on the auction house window now runs the scan too (it only opened the tab before). Shift-click: scan anyway.",
    } },
    { version = "1.3.4", date = "2026-11-27", by = "Azr", items = {
        "Auction House: Shopping list button makes an Auctionator shopping list with the checked upgrades (shown only when Auctionator is installed).",
    } },
    { version = "1.3.3", date = "2026-11-27", by = "Azr", items = {
        "Auction House: Off Hand is weapons only now, and Shield has its own button (shields were mixed in with the weapons).",
    } },
    { version = "1.3.2", date = "2026-11-27", by = "Azr", items = {
        "BiS Set: Level 60 while on Current gear switches to Combat regen, so the level 60 set shows. The button only lights up when a set is being built.",
    } },
    { version = "1.3.1", date = "2026-11-27", by = "Azr", items = {
        "BiS Set: new Level 60 button plans the level 60 set from the items you've scanned (plate, no mail or leather), before you get there. Off: items up to your level, as before.",
        "The level 60 plan's regen uses the level 60 formula, without the calibration from your current level.",
    } },
    { version = "1.3.0", date = "2026-11-27", by = "Azr", items = {
        "Portuguese across the Companion's tabs (buttons, titles, lists); switching EN/PT redraws the Companion. Item, boss and talent names stay as in the game.",
        "Home: fold any box with the [-] next to its title (regen, Appearance, Target farm, Krol'dok, Optimize, What your fights say); what's below moves up.",
        "Krol'dok heal on block measured: with 4+ pieces on, your real proc heals in fights replace the unknown chance.",
        "Your own heals (item and set procs) are recorded per fight.",
    } },
    { version = "1.2.1", date = "2026-11-27", by = "Azr", items = {
        "New Worth swapping? window: drag the new item in and your item in that slot fills in by itself; a big YOU GAIN / YOU LOSE in hp/s.",
        "Or type the numbers: Spirit, Strength, Stamina, Agility and HP5 for each item (Agility counts as 2 armor a point; Strength shows in the score line).",
        "Open it with /trc calc, the coin button on the regen window, or the Calculator tab (which now lists your last comparisons).",
        "Options -> Display: turn the calculator window on or off.",
        "Fixed: the Auction House shopping total was squeezed into a corner.",
        "Easy upgrades has its own tab (under Dungeons, or /trc upgrades): it no longer covers the dungeon lists.",
        "Map: always tells you where the quest giver is, and marks it even when Questie hasn't finished loading.",
    } },
    { version = "1.2.0", date = "2026-11-27", by = "Azr", items = {
        "Calculator tab: is it worth swapping? Your item vs the new one (shift-click or type Spirit, HP5, Stamina, armor): UPGRADE or not in hp/s, with a list of your last comparisons.",
        "Auction House: check the slots you'd buy and see the total cost, items, score and Spirit (prices from your last scan).",
        "Show Cloth / Leather / Mail / Plate in any mix: switches in Spirit Gear, Auction House and Easy upgrades (one setting for all).",
        "Regen calibrated at your level: your real resting ticks correct the formula (it is measured at 60).",
        "Faster: item stats are read once and kept; light mode is on by default (1 refresh/s out of combat, 4/s in combat); old saved data is cleaned by itself once a week.",
        "Language follows your game client the first time; tab names and the header follow the EN/PT switch.",
        "First time you open the Companion: three short steps to get started.",
    } },
    { version = "1.1.1", date = "2026-11-27", by = "Azr", items = {
        "Fixed: Home was half empty (Krol'dok card, Optimize, suggestions and Target farm didn't fill in).",
        "Fixed: Easy upgrades suggested items you already have; rings and trinkets now compare with the weaker of your two.",
        "Fixed: Easy upgrades boss drops never showed.",
        "Map now sets the game's waypoint (map pin and arrow): on the quest giver, or on the dungeon entrance when the quest starts inside.",
        "Easy upgrades only shows quests your race and class can take.",
        "Wishlist: the Farming label sits next to its button.",
        "Under the hood: the Companion's code is split into one file per tab.",
    } },
    { version = "1.1.0", date = "2026-11-27", by = "Azr", items = {
        "New look, \"Iron & Parchment\": rounded windows, corner details, gradients, a faint WoW Forever scene and a new emblem.",
        "Five colour themes (Appearance on Home and in Options), switched at once without /reload.",
        "/trc opens the Companion on Home: the live regen panel, Optimize add-on, Appearance and \"What your fights say\".",
        "Search box for the whole add-on; A- / A+ text size.",
        "Pulls: each fight, by enemy or by zone, with a filter.",
        "Dungeons: tips show at once; every known boss you fight is logged with your real numbers; Easy upgrades (quest rewards and boss drops).",
        "Talents tab: your real WoW Forever trees, sourced builds (KallTorak, Ahlaundoh, Kungen's armory), Fury or Prot? and My build planner.",
        "Item tooltips: Tank / Regen vs what you wear (your weights), armor type warning, the quest that rewards an item (Questie).",
        "Worth it?: Spirit, armor, Defense, set bonuses and procs in health per second, from the damage you take in your fights.",
        "Krol'dok set or more Spirit? card on Home.",
        "Wishlist: grouped by slot, right-click to star, Map and Wowhead for quest items.",
        "Wishlist alerts: on screen with a sound when an item drops, is up for a roll, goes to someone else, is on the auction house or reaches your bags.",
        "Commands and Changelog tabs.",
        "Made by Azr, inspired by KallTorak.",
    } },
    { version = "1.0.0", date = "2026-11", items = {
        "First version: floating regen window, pull log, Spirit buffs and food, Spirit gear, best-in-slot set, auction house upgrades, dungeons and wishlist.",
    } },
}

TRM.loadedFiles = TRM.loadedFiles or {}
TRM.loadedFiles["Data/Help.lua"] = true
