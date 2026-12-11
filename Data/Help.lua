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
    { "/trm options", "Settings (also Options -> AddOns -> Troll Warrior Companion)", "Opções (também em Opções -> AddOns -> Troll Warrior Companion)" },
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
    { "/trm score regen | hybrid | tank", "Which score ranks gear everywhere: Regen, Spirit + Tank, or a plain Tank score", "Qual pontuação ordena o equipamento em todo lugar: Regen, Espírito + Tanque, ou Tanque puro" },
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
    { "/trc marks", "Marks: double-click a mob for the mark ring (Ctrl = pings); in combat hold the Marker wheel key (Key Bindings > Troll Warrior Companion): in combat it marks your TARGET, and letting go in the middle only closes the ring (clear with the Clear the mark key, or click the centre of a ring opened by double-click). marks = the bar, marks ring = open the ring now, marks dclick = double-click on/off, marks reset = bar back to the middle", "Marcas: dois cliques num mob abrem o anel de marcas (Ctrl = pings); em combate segure a tecla Roda de marcas (Teclas de atalho > Troll Warrior Companion): em combate ela marca o seu ALVO, e soltar no meio só fecha o anel (tire a marca com a tecla Tirar a marca, ou clique no centro do anel aberto com dois cliques). marks = a barra, marks ring = abre o anel agora, marks dclick = liga/desliga os dois cliques, marks reset = barra volta ao meio" },
    { "/trm status", "Which parts of the add-on loaded (for bug reports)", "Quais partes do addon carregaram (para relatar erro)" },
    { "/trc news", "What's new in this version, again", "As novidades desta versão, de novo" },
    { "/trc guide", "How it works: every tab and feature explained", "Como funciona: cada aba e recurso explicado" },
    { "/trc qol", "Quality of life window: every automation and comfort option", "Janela de Qualidade de vida: todas as automações e confortos" },
    { "/trc trinket", "Trinket bar: show / hide (lock, unlock, reset, help)", "Barra de berloques: mostrar / esconder (lock, unlock, reset, help)" },
    { "/trc mmb", "Minimap buttons grid (release, rescan, list)", "Grade dos botões do minimapa (release, rescan, list)" },
    { "/trc mem", "Where the add-on's memory goes", "Onde está a memória do addon" },
    { "/trc lang en|pt", "Switch the language", "Trocar o idioma" },
}

-- (2.2.0) TRC works alone: it reads no other add-on. Its one companion is
-- Spirit Watch (same author), shown on the Commands tab with on / off.
-- { folder (to check it is on), name, what it adds EN, PT }
TRM.WorksWith = {
    { "SpiritWatch", "Spirit Watch", "Same author. Auction house: Spirit and tank upgrades for sale, sellers, prices. Our AH buttons and the tooltip price line open it.",
        "Mesmo autor. Casa de leilões: melhorias de Espírito e de tanque à venda, vendedores, preços. Nossos botões de leilão e a linha de preço da descrição abrem ele." },
}

-- (2.6.0) Release notes, one entry per minor version (newest first), grouped by module:
-- { version, range = "first - last patch", date (newest in the range), by, title / titlePt,
--   sections = { { key, name, namePt, items = {...}, itemsPt = {...} }, ... } }.
-- Section keys: regen, gear, dungeons, talents, qol, interface, data (icons in UI/Tabs/Help.lua).
-- An entry with plain items / itemsPt and no sections still renders.
TRM.Changelog = {
    { version = "2.8", range = "2.8.0", date = "2026-12-11", by = "Azr",
        title = "Built for tanking too: a plain Tank score, filters by stat and level, and your tank stats on screen",
        titlePt = "Feito para tanquear também: uma pontuação de Tanque puro, filtros por atributo e por nível, e os seus atributos de tanque na tela",
        sections = {
            { key = "gear", name = "Gear", namePt = "Equipamento", items = {
                "Three gear scores, switched from Gear finder or Easy upgrades (or /trm score): Regen, Spirit + Tank (as before), and Tank, which ranks by Stamina, armor, Defense, dodge, parry and block and leaves Spirit and HP5 out.",
                "Gear finder: a Stat filter (Spirit, HP5, Stamina, Strength, Defense, Armor, Block, Dodge, Parry) lists only items that have it, and the Stat sort orders by it.",
                "Gear finder: the Filters menu has a Level row: All, Usable now, Near my level (10 below to 2 above) or your own range.",
                "Gear finder: in the Tank score each item shows its tank stats first, and the header shows your Defense, armor, dodge, parry, block and Stamina right now. A line says which filters are on, with one click to reset them.",
                "BiS Set: the Gold farm and Raid / Dungeon sets lead with tank totals: Stamina, Defense, armor and block value, then dodge, parry and block, and your Defense now and with the set.",
                "Easy upgrades: the score switch is on the page, and the list redraws the moment you change it. In the Tank score each row shows the item's tank stats.",
                "A wider warrior tank item list: the best plain tank pieces of every slot and level join the Spirit + Tank picks.",
            }, itemsPt = {
                "Três pontuações de equipamento, trocadas no Achar equipamento ou nas Melhorias fáceis (ou /trm score): Regen, Espírito + Tanque (como antes) e Tanque, que ordena por Vigor, armadura, Defesa, esquiva, aparar e bloqueio e deixa Espírito e HP5 de fora.",
                "Achar equipamento: um filtro de Atributo (Espírito, HP5, Vigor, Força, Defesa, Armadura, Bloqueio, Esquiva, Aparar) lista só os itens que têm o atributo, e a ordem por Atributo ordena por ele.",
                "Achar equipamento: o menu Filtros tem uma linha de Nível: Todos, Usáveis agora, Perto do meu nível (10 abaixo até 2 acima) ou a sua própria faixa.",
                "Achar equipamento: na pontuação Tanque cada item mostra primeiro os atributos de tanque, e o topo mostra a sua Defesa, armadura, esquiva, aparar, bloqueio e Vigor agora. Uma linha diz quais filtros estão ligados, com um clique para zerar.",
                "Melhor conjunto: os conjuntos Farm de ouro e Raide / Masmorra começam pelos totais de tanque: Vigor, Defesa, armadura e valor de bloqueio, depois esquiva, aparar e bloqueio, e a sua Defesa agora e com o conjunto.",
                "Melhorias fáceis: a troca de pontuação fica na própria página, e a lista se refaz na hora em que você troca. Na pontuação Tanque cada linha mostra os atributos de tanque do item.",
                "Lista de itens de tanque guerreiro maior: as melhores peças de tanque puro de cada espaço e nível entram junto com as escolhas de Espírito + Tanque.",
            } },
            { key = "data", name = "Data", namePt = "Dados", items = {
                "Item database updated to the newest WoW Forever data (December 10): new quest rewards, drops and zones. Two enchants that the data now places in a later phase left the enchant guide.",
            }, itemsPt = {
                "Banco de itens atualizado com os dados mais novos do WoW Forever (10 de dezembro): novas recompensas de missão, drops e zonas. Dois encantamentos que os dados agora colocam numa fase posterior saíram do guia de encantamentos.",
            } },
        },
    },
    { version = "2.7", range = "2.7.0", date = "2026-12-07", by = "Azr",
        title = "Rewritten from the ground up: the core, the item engine, the buffs, the windows and the gear tabs are all new code",
        titlePt = "Reescrito do zero: o núcleo, o motor de itens, os buffs, as janelas e as abas de equipamento são todos código novo",
        sections = {
            { key = "regen", name = "Regen", namePt = "Regen", items = {
                "The regen model, the fight log and every chat command were rewritten. Your saved fights, settings and lists load as before.",
                "The Spirit goal now uses your regen calibration like the rest of the add-on, and the character window's goal counts your HP5 too.",
                "Buff list fixes: Gizzard Gum is recognised by its real buff, the chest Minor Stats enchant shows +1, the +8 Spirit head/legs enchant has its right name, and more WoW Forever elixirs are known.",
            }, itemsPt = {
                "O modelo de regen, o registro de lutas e todos os comandos do chat foram reescritos. Suas lutas, ajustes e listas salvos carregam como antes.",
                "A meta de Espírito agora usa a sua calibração de regen como o resto do addon, e a meta da janela do personagem conta o seu HP5 também.",
                "Correções na lista de buffs: o Gizzard Gum é reconhecido pelo buff certo, o encantamento de peito Minor Stats mostra +1, o encantamento de +8 Espírito de cabeça/pernas tem o nome certo, e mais elixires do WoW Forever são reconhecidos.",
            } },
            { key = "gear", name = "Gear", namePt = "Equipamento", items = {
                "New item engine: the item scan, the scores, the gear index and the export are new code. Where an item comes from is now read from the item database.",
                "BiS Set: a ring or trinket you pick by hand no longer shows up in the other slot as well.",
                "Stat weights stay between 0 and 10, and number boxes accept a decimal comma (0,5).",
                "Ties in the lists always sort the same way.",
            }, itemsPt = {
                "Motor de itens novo: a varredura de itens, as pontuações, o índice de equipamento e a exportação são código novo. A origem de cada item agora vem do banco de itens.",
                "Melhor conjunto: um anel ou berloque escolhido à mão não aparece mais também no outro espaço.",
                "Os pesos de atributo ficam entre 0 e 10, e as caixas de número aceitam vírgula decimal (0,5).",
                "Empates nas listas sempre ficam na mesma ordem.",
            } },
            { key = "interface", name = "Interface", namePt = "Interface", items = {
                "The window frames, icons and lists, the regen window pieces, the minimap button, the character window lines and the item tooltip were redrawn in new code, with clearer wording in English and Portuguese.",
                "Gold amounts use the game's own coin icons.",
                "Spirit Watch deal lines round percentages correctly on both sides (-12.5% shows -13%).",
            }, itemsPt = {
                "As molduras, ícones e listas das janelas, as partes da janela de regen, o botão do minimapa, as linhas da janela do personagem e a dica dos itens foram refeitos em código novo, com textos mais claros em inglês e português.",
                "Os valores em ouro usam os ícones de moeda do próprio jogo.",
                "As linhas de oferta do Spirit Watch arredondam as porcentagens certo nos dois sentidos (-12,5% mostra -13%).",
            } },
        },
    },
    { version = "2.6", range = "2.6.0 - 2.6.2", date = "2026-12-05", by = "Azr",
        title = "A Home that tells you what to aim for, a Quality of life window, a trinket menu, a minimap button bag and much less memory",
        titlePt = "Um Início que diz o que buscar, uma janela de Qualidade de vida, um menu de berloques, uma bolsa de botões do minimapa e bem menos memória",
        sections = {
            { key = "regen", name = "Regen", namePt = "Regen", items = {
                "Home: \"Your goal to solo\" says in plain sentences what your farm target, the bosses near your level and the guide's goal need from you (hp/s, Spirit or HP5), with a button to go get it.",
                "Home: \"Swap these items\" lists the few upgrades that make the biggest difference right now, with where to get them.",
                "Home scrolls with the mouse wheel when it doesn't fit, anywhere on the page, so no box is hidden. The goal sentences carry real icons (the boss, the dungeon). The Krol'dok card moved to the new Tips & analysis tab.",
            }, itemsPt = {
                "Início: \"Sua meta para solar\" diz em frases o que o seu alvo de farm, os chefes do seu nível e a meta do guia pedem de você (hp/s, Espírito ou HP5), com um botão para ir buscar.",
                "Início: \"Troque estes itens\" mostra as poucas trocas que mais fazem diferença agora, com onde conseguir cada uma.",
                "O Início rola com a rodinha do mouse quando não cabe, em qualquer lugar da página, então nenhum quadro some. As frases da meta têm ícones reais (o chefe, a masmorra). O cartão do Krol'dok foi para a nova aba Dicas e análises.",
            } },
            { key = "qol", name = "Quality of life", namePt = "Qualidade de vida", items = {
                "New Quality of life window (/trc qol) with every comfort option in one place: skip loot warnings and cinematics, block duels or strangers' invites, accept friends' invites, resurrections and summons, max camera zoom, hide zone text and alerts, a loot feed, chat comforts and a volume slider.",
                "Trinket menu: a bar with both trinkets and their cooldowns; hover for every trinket in your bags and click to swap (queued until combat ends). Ready alert, optional rotation and key bindings.",
                "Minimap button bag: one button gathers the other add-ons' minimap buttons into a tidy grid (/trc mmb, release puts them back). If another minimap-button add-on is on, it says which one to disable.",
                "Fast delete fills in the confirmation word for you; you still click Accept.",
            }, itemsPt = {
                "Nova janela de Qualidade de vida (/trc qol) com todo conforto num lugar só: pular avisos de saque e cinemáticas, bloquear duelos ou convites de estranhos, aceitar convites de amigos, ressurreições e invocações, zoom máximo da câmera, esconder o nome da zona e os alertas, um feed de saque, confortos no chat e um controle de volume.",
                "Menu de berloques: uma barra com os dois berloques e o tempo de recarga; passe o mouse para ver todos os berloques da bolsa e clique para trocar (na fila até o combate acabar). Aviso de pronto, rotação opcional e teclas de atalho.",
                "Bolsa de botões do minimapa: um botão junta os botões dos outros addons numa grade arrumada (/trc mmb; release devolve todos). Se outro addon de botões do minimapa estiver ligado, ela diz qual desligar.",
                "Apagar rápido preenche a palavra de confirmação para você; o clique em Aceitar continua seu.",
            } },
            { key = "gear", name = "Gear", namePt = "Equipamento", items = {
                "Gear finder, BiS Set and Easy upgrades: click a column header (Item / Level / Source / Score) to sort; an arrow shows the order.",
                "A larger warrior tank item list feeds BiS Set, Gear finder and Easy upgrades, including warrior-only items such as Diamond Flask.",
                "BiS Set: counts the set bonuses of the planned set (for example \"Heroism 5/8\") and adds their flat bonuses to the totals.",
                "Easy upgrades is grouped by slot, and the gear rows are cleaner: no source lists, only a small pre-BiS rank tag.",
                "Mail is allowed again in the tank sets (for example Savage Gladiator Chain).",
            }, itemsPt = {
                "Achar equipamento, Melhor conjunto e Melhorias fáceis: clique no título de uma coluna (Item / Nível / Origem / Pontuação) para ordenar; uma seta mostra a ordem.",
                "Uma lista maior de itens de tanque de guerreiro alimenta o Melhor conjunto, o Achar equipamento e as Melhorias fáceis, incluindo itens só de guerreiro como o Diamond Flask.",
                "Melhor conjunto: conta os bônus de conjunto do plano (por exemplo \"Heroism 5/8\") e soma os bônus fixos deles aos totais.",
                "Melhorias fáceis agrupadas por espaço, e as linhas de equipamento mais limpas: sem listas de origem, só uma pequena marca de nota pré-BiS.",
                "Malha volta a valer nos conjuntos de tanque (por exemplo Savage Gladiator Chain).",
            } },
            { key = "dungeons", name = "Dungeons and farm", namePt = "Masmorras e farm", items = {
                "Regen to solo it shows the numbers only (level, Spirit, regen), with no names or links.",
            }, itemsPt = {
                "Regen para solar mostra só os números (nível, Espírito, regen), sem nomes nem links.",
            } },
            { key = "interface", name = "Interface", namePt = "Interface", items = {
                "New \"How it works\" guide window (the \"?\" button or /trc guide) explains every tab and feature.",
                "Every tab has real icons on its section titles: the boss portrait for your farm target, a real Krol'dok piece, the farmed item itself.",
                "Dungeons: a light gold highlight marks your farm target.",
                "The changelog is grouped by module now, one entry per version.",
                "The add-on's visible name is now \"Troll Warrior Companion\".",
                "New Tips & analysis tab: the Krol'dok set against more Spirit, and what 100 armor, 10 Defense and 10 Spirit are worth to you.",
                "Much less memory: each tab is built the first time you open it, shared pieces are reused and the caches have limits. /trc mem shows where the memory goes.",
            }, itemsPt = {
                "Nova janela de guia \"Como funciona\" (botão \"?\" ou /trc guide) explica cada aba e cada recurso.",
                "Cada aba tem ícones reais nos títulos das seções: o retrato do chefe no alvo de farm, uma peça real do Krol'dok, o próprio item farmado.",
                "Masmorras: um leve destaque dourado marca o seu alvo de farm.",
                "As novidades agora ficam agrupadas por módulo, uma entrada por versão.",
                "O nome visível do addon agora é \"Troll Warrior Companion\".",
                "Nova aba Dicas e análises: o conjunto de Krol'dok contra mais Espírito, e quanto valem para você 100 de armadura, 10 de Defesa e 10 de Espírito.",
                "Bem menos memória: cada aba só é montada quando você a abre, as peças repetidas são reaproveitadas e os caches têm limite. /trc mem mostra onde está a memória.",
            } },
        },
    },
    { version = "2.5", range = "2.5.0 - 2.5.6", date = "2026-12-05", by = "Azr",
        title = "New layout across the whole add-on, the Krol'dok heal in the math and a gear swap line in chat",
        titlePt = "Layout novo em todo o addon, a cura do Krol'dok na conta e uma linha de troca de equipamento no chat",
        sections = {
            { key = "regen", name = "Regen", namePt = "Regen", items = {
                "Krol'dok set heal in the math: in fights with 4+ pieces the add-on counts the heals landing on you and estimates each one (doubled in a Stronghold). It feeds the \"Krol'dok set or more Spirit?\" verdict and the pieces' tooltip. Older fights have no heal count.",
                "Pulls: the detail shows blocks, Krol'dok heals (how many, how much, per second) and how many pieces you wore. The records became a list with their icons, and today's totals sit in the header.",
                "Home, Getting started: what is left comes first, with one highlighted Open button on the next step; finished steps look quieter.",
                "Spirit / HP5 tooltip and Krol'dok card: only the goal and your own numbers.",
            }, itemsPt = {
                "Cura do conjunto de Krol'dok na conta: nas lutas com 4 peças ou mais, o addon conta as curas que caem em você e estima o valor de cada uma (dobrado em Stronghold). Isso entra no veredito \"Krol'dok ou mais Espírito?\" e na dica das peças. Lutas antigas não têm as curas contadas.",
                "Lutas: o detalhe mostra os bloqueios, as curas do Krol'dok (quantas, quanto e por segundo) e quantas peças você usava. Os recordes viraram uma lista com ícones, e os totais de hoje ficam no cabeçalho.",
                "Início, Primeiros passos: o que falta vem primeiro, com um botão Abrir em destaque no próximo passo; os passos feitos ficam mais discretos.",
                "Dica de Espírito / HP5 e card de Krol'dok: só a meta e os seus números.",
            } },
            { key = "gear", name = "Gear", namePt = "Equipamento", items = {
                "Gear finder: new Pre-BiS view with a box for each slot, less-used filters in a Filters menu and Item / Level / Source / Score columns.",
                "Easy upgrades shows the next pre-BiS option for each missing slot.",
            }, itemsPt = {
                "Achar equipamento: nova visão Pré-BiS com um quadro para cada espaço, filtros menos usados num menu Filtros e colunas Item / Nível / Origem / Pontuação.",
                "Melhorias fáceis mostra a próxima opção pré-BiS de cada espaço que falta.",
            } },
            { key = "dungeons", name = "Dungeons and farm", namePt = "Masmorras e farm", items = {
                "Clicking an item in a boss's loot makes it your farm target.",
            }, itemsPt = {
                "Clicar num item do saque de um chefe o coloca como alvo de farm.",
            } },
            { key = "qol", name = "Quality of life", namePt = "Qualidade de vida", items = {
                "Gear swap line in chat: change a piece (or the whole set) and see what changed in Spirit, HP5, Stamina, Strength, Agility, armor and regen. On / off in Options, Quality of life.",
                "The add-on remembers the last tab, the chosen dungeon and boss and your Pulls and Calculator preferences.",
            }, itemsPt = {
                "Linha de troca de equipamento no chat: troque uma peça (ou o conjunto todo) e veja o que mudou em Espírito, HP5, Vigor, Força, Agilidade, armadura e regen. Liga e desliga em Opções, Qualidade de vida.",
                "O addon lembra a última aba, a masmorra e o chefe escolhidos e as suas preferências de Lutas e Calculadora.",
            } },
            { key = "interface", name = "Interface", namePt = "Interface", items = {
                "New layout everywhere: the same header on every tab, grouped toolbars, titled boxes, aligned columns and a clear message when a list is empty.",
                "Search: Enter opens the result. Buffs and Options scroll when they do not fit.",
            }, itemsPt = {
                "Layout novo em tudo: o mesmo cabeçalho em todas as abas, barras de ferramentas agrupadas, quadros com título, colunas alinhadas e um aviso claro quando uma lista está vazia.",
                "Busca: Enter abre o resultado. Buffs e Opções passam a ter rolagem quando não cabem.",
            } },
        },
    },
    { version = "2.4", range = "2.4.0 - 2.4.3", date = "2026-12-05", by = "Azr",
        title = "Built-in quality of life, Tier 0 / 0.5 inside the gear tabs, a pre-BiS list and a live Wishlist",
        titlePt = "Qualidade de vida própria, Tier 0 / 0.5 dentro das abas de equipamento, uma lista pré-BiS e uma Lista de desejos dinâmica",
        sections = {
            { key = "regen", name = "Regen", namePt = "Regen", items = {
                "The \"Krol'dok set or more Spirit?\" card works: damage taken is measured from the game's damage meter, together with the blocks. The Spirit line shows the HP5 too.",
                "Buffs: under Spirit and HP5 there is a goal (green when reached), 25% of max HP per minute in combat; hover for the math. Three big numbers on top.",
                "Pulls: grouped controls and the details in blocks.",
            }, itemsPt = {
                "O card \"Conjunto de Krol'dok ou mais Espírito?\" funciona: o dano recebido é medido pelo medidor do jogo, junto com os bloqueios. A linha de Espírito mostra também o HP5.",
                "Buffs: abaixo de Espírito e HP5 aparece a meta (verde quando alcançada), 25% da vida máxima por minuto em combate; passe o mouse para ver a conta. Três números grandes no topo.",
                "Lutas: controles agrupados e detalhes em blocos.",
            } },
            { key = "gear", name = "Gear", namePt = "Equipamento", items = {
                "Tier 0 / 0.5 has no tab of its own: the pieces show in Gear finder (a tag in the list and a view with the 3 sets and the quest chain) and in BiS Set (an x/8 progress per set).",
                "Pre-BiS list for Protection warriors: 66 items ranked BiS, Great, Good or Option join the tank sets in BiS Set, show tagged and show their rank in item tooltips. The other faction's reputation items are left out.",
                "Wishlist updates by itself when you loot or equip, with an \"x of y obtained\" bar, foldable groups and a Farm / Stop button on each item.",
                "Gear finder and BiS Set re-laid out: grouped controls, buttons sized to their text and more list rows.",
            }, itemsPt = {
                "Tier 0 / 0.5 sem aba própria: as peças aparecem no Achar equipamento (marca na lista e uma visão com os 3 conjuntos e a corrente de missões) e no Melhor conjunto (progresso x/8 de cada conjunto).",
                "Lista pré-BiS de guerreiro Proteção: 66 itens com nota BiS, Great, Good ou Option entram nos conjuntos de tanque do Melhor conjunto, aparecem marcados e mostram a nota na dica do item. Itens de reputação da outra facção ficam de fora.",
                "Lista de desejos atualiza sozinha quando você saqueia ou equipa, com barra \"x de y obtidos\", grupos que dobram e botão Farmar / Parar em cada item.",
                "Achar equipamento e Melhor conjunto com layout novo: controles agrupados, botões do tamanho do texto e mais linhas na lista.",
            } },
            { key = "qol", name = "Quality of life", namePt = "Qualidade de vida", items = {
                "Built-in quality of life with its own Options page (each item can be turned off): auto repair and grey selling at vendors, quick loot, low durability warning, auto accept and turn in quests, vendor price in tooltips, bags-full warning and minimap coordinates.",
                "XP bar: rested XP, XP/h and time to level. Target farm: gold/h and free bag space.",
            }, itemsPt = {
                "Qualidade de vida própria, com página nas Opções (cada item liga e desliga): reparo e venda de cinza no vendedor, loot rápido, aviso de durabilidade, aceitar e entregar missões sozinho, preço de venda na dica, aviso de bolsas cheias e coordenadas no minimapa.",
                "Barra de XP: XP descansado, XP/h e tempo até o nível. Alvo de farm: ouro/h e espaço livre nas bolsas.",
            } },
        },
    },
    { version = "2.3", range = "2.3.0 - 2.3.2", date = "2026-12-04", by = "Azr",
        title = "A Tier 0 / 0.5 tab, quests ready on the XP bar, no raid loot and a review of every tab",
        titlePt = "Uma aba de Tier 0 / 0.5, missões prontas na barra de XP, nada de loot de raide e uma revisão de todas as abas",
        sections = {
            { key = "gear", name = "Gear", namePt = "Equipamento", items = {
                "New Tier 0 / 0.5 tab: Tier 0 and both Tier 0.5 versions (Tank and Damage), piece by piece, with what you have, where each one comes from, how it changes your Tank score and the 4 stages of the Tier 0.5 chain.",
                "Ctrl-click opens the dressing room on items in several tabs; in Easy upgrades, Shift-click links the item in chat.",
            }, itemsPt = {
                "Nova aba Tier 0 / 0.5: o Tier 0 e as duas versões do Tier 0.5 (Tanque e Dano), peça por peça, com o que você já tem, de onde cada uma sai, quanto muda o seu Tanque e as 4 etapas da corrente do Tier 0.5.",
                "Ctrl+clique abre o provador nos itens de várias abas; em Melhorias fáceis, Shift+clique cola o link no chat.",
            } },
            { key = "data", name = "Item and drop data", namePt = "Dados de itens e drops", items = {
                "No raid loot anywhere: the \"Include raids\" setting is gone and raid drops no longer show in the lists, because they are not revealed yet. The tank sets no longer use the phase 1 raid gear list.",
            }, itemsPt = {
                "Sem loot de raide em lugar nenhum: a opção \"Incluir raides\" saiu e os drops de raide não aparecem mais nas listas, porque ainda não foram revelados. Os conjuntos de tanque não usam mais a lista de equipamento de raide da fase 1.",
            } },
            { key = "dungeons", name = "Dungeons and farm", namePt = "Masmorras e farm", items = {
                "\"Read tips\" opens straight on the tips, and starting a new Farm session asks first.",
            }, itemsPt = {
                "\"Ler dicas\" abre direto nas dicas, e iniciar uma sessão de Farm nova pede confirmação.",
            } },
            { key = "qol", name = "Quality of life", namePt = "Qualidade de vida", items = {
                "XP bar: hovering lists the quests ready to turn in, with each one's level and XP.",
            }, itemsPt = {
                "Barra de XP: passar o mouse lista as missões prontas para entregar, com o nível e a XP de cada uma.",
            } },
            { key = "interface", name = "Interface", namePt = "Interface", items = {
                "Review of every tab: text that was cut off or overlapping now fits and shows in full on hover; buttons are wide enough for the Portuguese text.",
                "Search results stay under the box and show the tab name in your language.",
                "Getting started hides when it does not fit, and the window scale respects the screen size.",
            }, itemsPt = {
                "Revisão de todas as abas: textos que cortavam ou se sobrepunham agora cabem e aparecem inteiros ao passar o mouse; botões largos o bastante para o texto em português.",
                "Os resultados da busca ficam abaixo da caixa e mostram o nome da aba no seu idioma.",
                "Primeiros passos se esconde quando não cabe, e a escala da janela respeita o tamanho da tela.",
            } },
        },
    },
    { version = "2.2", range = "2.2.0 - 2.2.1", date = "2026-12-04", by = "Azr",
        title = "The add-on works alone: its own item database, drop chances you measure, a mark ring and quest XP on the XP bar",
        titlePt = "O addon funciona sozinho: banco de itens próprio, chances de drop medidas por você, anel de marcas e XP de missões na barra de XP",
        sections = {
            { key = "data", name = "Item and drop data", namePt = "Dados de itens e drops", items = {
                "The add-on works alone, without reading any other add-on: where each item comes from (quest, craft, reputation, drop, vendor) comes from its own item database.",
                "Drop chances are measured by you: the add-on counts the corpses you loot and shows, for example, 15% (3/20). Quest chains, coordinates and boss portraits are gone.",
            }, itemsPt = {
                "O addon funciona sozinho, sem ler nenhum outro addon: a origem de cada item (missão, craft, reputação, drop, vendedor) vem do banco de itens dele.",
                "As chances de drop são medidas por você: o addon conta os corpos que você saqueia e mostra, por exemplo, 15% (3/20). Cadeias de missão, coordenadas e retratos de chefes saíram.",
            } },
            { key = "dungeons", name = "Dungeons and farm", namePt = "Masmorras e farm", items = {
                "Dungeons in two columns: a list of every dungeon and a boss card with grade, what is missing and your Spirit loot first. Raids are not listed, because their drops are not revealed yet.",
                "Target farm has icons everywhere.",
            }, itemsPt = {
                "Masmorras em duas colunas: lista com todas as masmorras e card do chefe com nota, o que falta e o seu loot de Espírito primeiro. As raides não aparecem, porque os drops delas ainda não foram revelados.",
                "Alvo de farm com ícones em tudo.",
            } },
            { key = "regen", name = "Regen", namePt = "Regen", items = {
                "Pulls: new \"Getting hit\" block with hits taken, avoided %, damage taken and the Spirit or HP5 your regen needed for that fight.",
            }, itemsPt = {
                "Lutas: novo bloco \"Levando golpes\", com golpes levados, % evitada, dano levado e o Espírito ou HP5 que a sua regen precisava naquela luta.",
            } },
            { key = "qol", name = "Quality of life", namePt = "Qualidade de vida", items = {
                "Mark ring: double-click a mob to open a ring with the 8 raid icons and click one to mark it. A key marks your target in combat (Key Bindings); see also /trc marks ring.",
                "Quest XP on the XP bar: a gold part shows the XP of quests ready to turn in and the level you reach. On / off in Options or with /trc questxp.",
            }, itemsPt = {
                "Anel de marcas: dois cliques num mob abrem um anel com os 8 ícones; clique num para marcar. Uma tecla marca o alvo em combate (Teclas de atalho); veja também /trc marks ring.",
                "XP das missões na barra de XP: uma parte dourada mostra a XP das missões prontas para entregar e o nível que você alcança. Liga e desliga em Opções ou com /trc questxp.",
            } },
        },
    },
    { version = "2.1", range = "2.1.0", date = "2026-12-04", by = "Azr",
        title = "A Target farm tab and two tank sets in BiS Set",
        titlePt = "Uma aba Alvo de farm e dois conjuntos de tanque no Melhor conjunto",
        sections = {
            { key = "dungeons", name = "Dungeons and farm", namePt = "Masmorras e farm", items = {
                "New Target farm tab: the boss you farm, what is missing to solo it, the item you want with its drop chance, a session counter, the boss's loot and a queue of next targets. Open it from the Home card or with /trc farm.",
            }, itemsPt = {
                "Nova aba Alvo de farm: o chefe que você farma, o que falta para solar, o item que você quer com a chance de drop, um contador de sessão, o loot do chefe e uma fila de próximos alvos. Abre pelo card da Início ou com /trc farm.",
            } },
            { key = "gear", name = "Gear", namePt = "Equipamento", items = {
                "BiS Set has two tank sets: Gold farm (Spirit, HP5 and Defense count double, to pull room after room solo) and Raid / Dungeon. Both show the set's Stamina, Defense, armor and block.",
                "The Spirit + Tank tab is now called Gear finder; the score stays the same.",
            }, itemsPt = {
                "Melhor conjunto com dois conjuntos de tanque: Farm de ouro (Espírito, HP5 e Defesa valem em dobro, para puxar sala após sala sozinho) e Raid / Masmorra. Os dois mostram Vigor, Defesa, armadura e bloqueio do conjunto.",
                "A aba Espírito + Tanque agora se chama Achar equipamento; a pontuação continua a mesma.",
            } },
            { key = "interface", name = "Interface", namePt = "Interface", items = {
                "Home no longer overlaps, and Commands lists the add-ons that work together with this one.",
            }, itemsPt = {
                "Início sem sobreposições, e Comandos lista os addons que funcionam junto com este.",
            } },
        },
    },
    { version = "2.0", range = "2.0.0", date = "2026-11-30", by = "Azr",
        title = "Spirit Gear becomes Spirit + Tank",
        titlePt = "Equipamento de Espírito vira Espírito + Tanque",
        sections = {
            { key = "gear", name = "Gear", namePt = "Equipamento", items = {
                "The Spirit Gear tab is now called Spirit + Tank, like its score; the name changes in the minimap menu, Options and BiS Set too.",
            }, itemsPt = {
                "A aba Equipamento de Espírito agora se chama Espírito + Tanque, como a pontuação dela; o nome muda também no menu do minimapa, nas Opções e no Melhor conjunto.",
            } },
        },
    },
    { version = "1.9", range = "1.9.0 - 1.9.9", date = "2026-11-30", by = "Azr",
        title = "The gear score becomes Spirit + Tank, a crafting guide for the whole climb and Krol'dok pieces on the dungeon page",
        titlePt = "A pontuação vira Espírito + Tanque, um guia de craft para a subida inteira e as peças do Krol'dok na página da masmorra",
        sections = {
            { key = "gear", name = "Gear", namePt = "Equipamento", items = {
                "The gear score is Spirit + Tank: Spirit and HP5 first, then Stamina, armor, Defense, dodge, parry and block by your Tank weights. Item tooltips compare Tank first, then Regen; the Fury line is gone.",
                "New \"From\" filter: All, Quest, Craft, Drop, BoE / AH or Other. The list and the next upgrade follow it.",
                "Easy upgrades, \"Crafting by level\": every craftable Spirit / HP5 piece from level 1 to 60 in bands of ten, a star on the ones worth making, with the profession, the skill, whether you can make it now and a Map button to the recipe vendor.",
                "Weights stay between 0 and 10, and BiS Set shows readable units and says it is ordered by regen.",
            }, itemsPt = {
                "A pontuação do equipamento é Espírito + Tanque: Espírito e HP5 primeiro, depois Vigor, armadura, Defesa, esquiva, aparar e bloqueio pelos seus pesos de tanque. A dica do item compara Tanque primeiro, depois Regen; a linha de Fúria saiu.",
                "Novo filtro \"Fonte\": Todos, Missão, Craft, Drop, BoE / AH ou Outros. A lista e a próxima melhoria seguem a fonte escolhida.",
                "Melhorias fáceis, \"Craft por nível\": cada peça de Espírito / HP5 fabricável do nível 1 ao 60, em faixas de dez, com estrela nas que valem a pena, a profissão, a perícia, se você já pode fazer e um botão Mapa até o vendedor da receita.",
                "Os pesos ficam entre 0 e 10, e o Melhor conjunto mostra unidades legíveis e diz que ordena por regen.",
            } },
            { key = "dungeons", name = "Dungeons and farm", namePt = "Masmorras e farm", items = {
                "The dungeon page shows what regular enemies drop too, such as the BoE Krol'dok Battlegear pieces in Krol'dok Stronghold.",
                "Spirit / HP5 loot on top, then the Krol'dok Battlegear pieces: have or missing, BoE (buy it) or bind on pickup (farm it), how many you wear and how each changes your Tank score. With Spirit Watch on, a missing BoE piece shows its AH price and seller.",
                "Regen to solo it: on a boss that has been soloed, your in-combat regen next to the soloer's (level, Spirit, hp/s) and how much HP5 or Spirit you need to match it. A reference, not a promise.",
            }, itemsPt = {
                "A página da masmorra mostra também o que cai dos inimigos comuns, como as peças BoE do Krol'dok Battlegear na Krol'dok Stronghold.",
                "Loot de Espírito / HP5 em cima, depois as peças do Krol'dok Battlegear: se você tem ou falta, se é BoE (compre) ou vincula ao pegar (farme), quantas você usa e quanto cada uma muda o seu Tanque. Com o Spirit Watch ligado, uma peça BoE que falta mostra o preço na AH e quem vende.",
                "Regen para solar: num chefe que já foi solado, a sua regen em combate ao lado da de quem solou (nível, Espírito, hp/s) e quanto falta em HP5 ou Espírito para igualar. É uma referência, não uma promessa.",
            } },
            { key = "regen", name = "Regen", namePt = "Regen", items = {
                "The in-combat regen number shows \"~\" while it is an estimate and \"calibrated\" once your own resting ticks have tuned it. The fight timer only shows during a fight.",
                "In combat the regen window shows only regen and health with the big number; the rest folds away (change it in Options). Bigger buttons on the window.",
            }, itemsPt = {
                "O número de regen em combate mostra \"~\" enquanto é estimativa e \"calibrado\" quando os seus próprios ticks em descanso o ajustam. O cronômetro da luta só aparece durante a luta.",
                "Em combate, a janela de regen mostra só a regen e a vida com o número grande; o resto se recolhe (dá para mudar nas Opções). Botões maiores na janela.",
            } },
            { key = "interface", name = "Interface", namePt = "Interface", items = {
                "What's new card: after an update the add-on tells you in a few lines what changed. \"See all\" opens the Changelog; \"Got it\" closes it until the next version.",
                "Nothing you built disappears without asking: resets and weights ask first, and a wishlist item marked \"Got it\" comes back with Shift + right-click.",
                "Tabs say what is missing instead of looking empty, and clicks that do nothing explain why.",
                "Dungeon tips, boss mechanics and the Troll regen basics in Portuguese (search finds a tip in either language), and every command's full text on hover.",
                "Easier to read: parchment text, disabled buttons and the upgrade \"+N\" in gold.",
            }, itemsPt = {
                "Quadro de novidades: depois de uma atualização, o addon conta em poucas linhas o que mudou. \"Ver tudo\" abre as Novidades; \"Entendi\" fecha até a próxima versão.",
                "Nada que você construiu some sem perguntar: restaurar e os pesos pedem confirmação, e um item \"Conseguido\" na lista de desejos volta com Shift + clique direito.",
                "As abas dizem o que falta em vez de parecerem vazias, e cliques que não fazem nada explicam o motivo.",
                "Dicas de masmorra, mecânicas dos chefes e o básico de regen de Troll em português (a busca acha uma dica nas duas línguas), e o texto completo de cada comando ao passar o mouse.",
                "Mais fácil de ler: textos do pergaminho, botões desativados e o \"+N\" das melhorias em dourado.",
            } },
        },
    },
    { version = "1.8", range = "1.8.0 - 1.8.9", date = "2026-11-28", by = "Azr",
        title = "The auction house moves to Spirit Watch, reputation gear on your radar and a troll tab on the character window",
        titlePt = "A casa de leilões vai para o Spirit Watch, equipamento de reputação no radar e uma aba troll na janela do personagem",
        sections = {
            { key = "gear", name = "Gear", namePt = "Equipamento", items = {
                "Reputation gear: an item sold by a faction says the standing it needs, where you stand now and where the vendor is, in tooltips, the Wishlist, gear lists and Easy upgrades, with a Map button. A reward at the end of a quest chain says how long the chain is and where it begins.",
                "Item tooltips say what they were compared with (for example \"Compared with: shield\"), and a red line shows the armor a swap costs.",
                "More accurate crafting: neutral recipe vendors, quest recipes and your skill count, and \"learn the recipe\" shows when you have the skill but not the recipe. In Easy upgrades, +0 reads \"at your level\".",
                "Wishlist: prices with the game's coin, and items the game had not sent yet show their icon at once and their name as soon as it arrives.",
            }, itemsPt = {
                "Equipamento de reputação: um item vendido por uma facção diz a reputação que pede, onde você está agora e onde fica o vendedor, nas dicas, na Lista de desejos, no equipamento e em Melhorias fáceis, com botão Mapa. Uma recompensa no fim de uma cadeia de missões diz quantas missões são e onde ela começa.",
                "As dicas de item dizem com o que foram comparadas (por exemplo \"Comparado com: escudo\"), e uma linha vermelha mostra a armadura que a troca custa.",
                "Craft mais preciso: conta vendedores neutros de receitas, receitas de missão e a sua perícia, e diz \"aprenda a receita\" quando você tem a perícia mas não a receita. Em Melhorias fáceis, +0 aparece como \"no seu nível\".",
                "Lista de desejos: preços com a moeda do jogo, e itens que o jogo ainda não tinha enviado mostram o ícone na hora e o nome assim que chega.",
            } },
            { key = "regen", name = "Regen", namePt = "Regen", items = {
                "Pulls: four cards on top with your longest fight, where regen healed most, your best regen and the enemy you fight most.",
            }, itemsPt = {
                "Lutas: quatro cartões no topo com a sua luta mais longa, onde a regen mais curou, a sua melhor regen e o inimigo que você mais enfrenta.",
            } },
            { key = "dungeons", name = "Dungeons and farm", namePt = "Masmorras e farm", items = {
                "The boss page opens on the Spirit / HP5 drops of the types you use, upgrades first; the whole loot table waits folded under \"All drops\".",
                "Trash, recipes and chests get their own icons, bosses without a portrait get a skull, and boss levels show where they are known.",
            }, itemsPt = {
                "A página do chefe abre nos drops de Espírito / HP5 dos tipos que você usa, melhorias primeiro; a tabela inteira fica recolhida em \"Todos os drops\".",
                "Lixo, receitas e baús ganham ícones próprios, chefes sem retrato ganham uma caveira, e os níveis dos chefes aparecem onde são conhecidos.",
            } },
            { key = "talents", name = "Talents", namePt = "Talentos", items = {
                "Round icons like the game's own, and the build list says what each build is for.",
            }, itemsPt = {
                "Ícones redondos como os do jogo, e a lista de builds diz para que serve cada uma.",
            } },
            { key = "qol", name = "Quality of life", namePt = "Qualidade de vida", items = {
                "The auction house lives in Spirit Watch now; your auction data and settings move there by themselves. With Spirit Watch on, item tooltips show a good AH deal (price, how far below normal, seller), and the Wishlist says \"Cheap on the AH now\" with a click that opens the deal.",
                "A troll tab on the character window (C): click opens the add-on, hover shows your regen now. It fits itself under the other tabs, and a second tab opens Spirit Watch.",
            }, itemsPt = {
                "A casa de leilões agora fica no Spirit Watch; seus dados e configurações de leilão passam para lá sozinhos. Com o Spirit Watch ligado, a dica do item mostra um bom negócio na AH (preço, quanto abaixo do normal, quem vende), e a Lista de desejos diz \"Barato na AH agora\" com um clique que abre o negócio.",
                "Uma aba troll na janela do personagem (C): o clique abre o addon, passar o mouse mostra a sua regen agora. Ela se encaixa sozinha embaixo das outras abas, e uma segunda aba abre o Spirit Watch.",
            } },
            { key = "interface", name = "Interface", namePt = "Interface", items = {
                "Nothing you cannot undo happens by accident: deleting a pull and replacing a talent plan ask first.",
                "Change the language wherever you are: the EN/PT pill, a command or Options. Home fits the page, and the Calculator's button turns its window back on.",
            }, itemsPt = {
                "Nada sem volta acontece sem querer: apagar uma luta e trocar um plano de talentos perguntam antes.",
                "Troque o idioma de onde estiver: pela pílula EN/PT, por comando ou em Opções. A Início cabe na página, e o botão da Calculadora liga a janela de novo.",
            } },
        },
    },
    { version = "1.7", range = "1.7.0", date = "2026-11-28", by = "Azr",
        title = "Crafting: every recipe in the game, and crafted upgrades in Easy upgrades",
        titlePt = "Craft: todas as receitas do jogo e melhorias fabricadas em Melhorias fáceis",
        sections = {
            { key = "gear", name = "Gear", namePt = "Equipamento", items = {
                "Crafting: every recipe in the game, with what it makes, the profession, the skill and where the recipe comes from.",
                "Easy upgrades: a Crafted group with Spirit / HP5 upgrades for you and a Map button to the vendor, a level range button (up to +0, +2, +5 or +10 levels above you) and an icon on every group.",
            }, itemsPt = {
                "Craft: todas as receitas do jogo, com o que fazem, a profissão, a perícia e de onde vem a receita.",
                "Melhorias fáceis: grupo \"Fabricados\" com melhorias de Espírito / HP5 para você e botão Mapa até o vendedor, botão de faixa de nível (até +0, +2, +5 ou +10 níveis acima de você) e ícone em cada grupo.",
            } },
            { key = "dungeons", name = "Dungeons and farm", namePt = "Masmorras e farm", items = {
                "Recipes get a folded section of their own, with icon, the item they make, the profession and +score.",
            }, itemsPt = {
                "As receitas ganham uma seção própria, recolhida, com ícone, o item que fazem, a profissão e o +pontuação.",
            } },
        },
    },
    { version = "1.6", range = "1.6.0 - 1.6.1", date = "2026-11-28", by = "Azr",
        title = "Portuguese everywhere, a grouped sidebar and auction upgrades in Spirit Watch",
        titlePt = "Português em tudo, barra lateral agrupada e melhorias do leilão no Spirit Watch",
        sections = {
            { key = "interface", name = "Interface", namePt = "Interface", items = {
                "Portuguese everywhere: with PT on, every tab, button, tooltip, the floating window, search, options and messages are in Brazilian Portuguese (about 900 texts). Item, boss, zone and talent names stay as the game shows them.",
                "Sidebar grouped by what each tab does (Regen, Gear, Dungeons & talents, Help), with Settings at the end.",
                "Fewer colors: green good, red bad, gold labels and a dimmer shade for secondary text, so the information stands out. More room inside the window.",
            }, itemsPt = {
                "Português em tudo: com PT ligado, cada aba, botão, dica, a janela flutuante, a busca, as opções e as mensagens ficam em português do Brasil (cerca de 900 textos). Nomes de itens, chefes, zonas e talentos seguem como no jogo.",
                "Barra lateral agrupada pelo que cada aba faz (Regen, Equipamento, Masmorras e talentos, Ajuda), com Configurações no fim.",
                "Menos cores: verde bom, vermelho ruim, dourado nos rótulos e um tom mais fraco para o texto secundário, para a informação se destacar. Mais espaço dentro da janela.",
            } },
            { key = "qol", name = "Quality of life", namePt = "Qualidade de vida", items = {
                "Auction house upgrades move to Spirit Watch: cards with who sells each item, for how long, and an offer ready to whisper. The Spirit Scan button moves to the auction house title bar.",
            }, itemsPt = {
                "As melhorias da casa de leilões passam para o Spirit Watch: cartões com quem vende cada item, há quanto tempo e uma oferta pronta para sussurrar. O botão de varredura de Espírito vai para a barra de título do leilão.",
            } },
        },
    },
    { version = "1.5", range = "1.5.0 - 1.5.9", date = "2026-11-28", by = "Azr",
        title = "Gold & Wine becomes the default look, five visual concepts and a Dungeons accordion",
        titlePt = "Ouro e Vinho vira o visual padrão, cinco conceitos de visual e um acordeão em Masmorras",
        sections = {
            { key = "interface", name = "Interface", namePt = "Interface", items = {
                "New default look, Gold & Wine: warm wood and leather browns, a thick wood frame with grain, gilded corners, a gold flourish on the bigger panes and round sidebar icons. Wine red is kept for each screen's main action.",
                "Five full visual concepts in Appearance, each with its own ornaments, texture, title font and palette: Gold & Wine, Troll, Horde, Alliance and Pirate. Iron & Parchment stays as the plain option.",
                "Pill buttons with round ends, in relief with gold letters; the open sidebar tab gets a gold edge, a warm glow and gold letters.",
                "Contrast reviewed on the brown backgrounds, more air between lines, and rare and epic item names a lighter shade on dark backgrounds.",
            }, itemsPt = {
                "Novo visual padrão, Ouro e Vinho: tons quentes de madeira e couro, moldura grossa de madeira com veio, cantos dourados, um floreio dourado nos painéis maiores e ícones redondos na barra lateral. O vermelho vinho fica para a ação principal de cada tela.",
                "Cinco conceitos de visual completos em Aparência, cada um com seus enfeites, textura, fonte de título e paleta: Ouro e Vinho, Troll, Horda, Aliança e Pirata. Iron & Parchment continua como opção simples.",
                "Botões em pílula com pontas redondas, em relevo e com letras douradas; a aba aberta da barra lateral ganha borda dourada, brilho quente e letras douradas.",
                "Contraste revisto nos fundos marrons, mais ar entre as linhas, e nomes de itens raros e épicos num tom mais claro em fundo escuro.",
            } },
            { key = "dungeons", name = "Dungeons and farm", namePt = "Masmorras e farm", items = {
                "The boss page is an accordion: each part (what you need, grade, the boss, how to beat it, loot, tries, videos) has an icon and a [+]/[-] to fold it, and stays as you left it.",
                "Dungeon icons and boss portraits in gold rings, numbered bosses with their level under the name, a boss header with a big portrait and item icons on loot lines.",
                "Fixed: the note at the foot of Dungeons ran into the list count.",
            }, itemsPt = {
                "A página do chefe virou um acordeão: cada parte (o que você precisa, nota, o chefe, como vencer, loot, tentativas, vídeos) tem ícone e [+]/[-] para dobrar, e fica como você deixou.",
                "Ícones de masmorra e retratos de chefe em anel dourado, chefes numerados com o nível embaixo do nome, cabeçalho do chefe com retrato grande e ícone do item nas linhas de loot.",
                "Corrigido: a nota no pé de Masmorras invadia a contagem da lista.",
            } },
        },
    },
    { version = "1.4", range = "1.4.0 - 1.4.9", date = "2026-11-28", by = "Azr",
        title = "A rounded new look with new fonts, and full loot tables for every dungeon",
        titlePt = "Visual novo arredondado com fontes novas, e tabelas de loot completas em todas as masmorras",
        sections = {
            { key = "interface", name = "Interface", namePt = "Interface", items = {
                "New look: truly round corners on windows, cards, buttons, rows and fields, windows on a soft shadow inside a metal frame, and parchment cards.",
                "New fonts: Cinzel for titles and Alegreya Sans for text. Options, Appearance, \"Use the game's font\" switches back.",
                "More contrast in every theme, more space between rows and lines, and text cut with \"...\" reads in full on hover. In lists, Shift + mouse wheel scrolls a whole page.",
                "Broken text fixed on Home, Buffs, the Dungeons boss header and BiS Set: nothing sits over buttons or other lines.",
            }, itemsPt = {
                "Visual novo: cantos realmente arredondados em janelas, cards, botões, linhas e campos, janelas sobre uma sombra suave dentro de uma moldura de metal, e cards de pergaminho.",
                "Fontes novas: Cinzel nos títulos e Alegreya Sans no texto. Opções, Aparência, \"Usar a fonte do jogo\" volta ao padrão.",
                "Mais contraste em todos os temas, mais espaço entre linhas, e textos cortados com \"...\" aparecem inteiros ao passar o mouse. Nas listas, Shift + roda do mouse rola uma página inteira.",
                "Textos quebrados corrigidos na Início, em Buffs, no cabeçalho do chefe de Masmorras e no Melhor conjunto: nada fica por cima de botões ou de outras linhas.",
            } },
            { key = "dungeons", name = "Dungeons and farm", namePt = "Masmorras e farm", items = {
                "Every known dungeon in the list (Gnomeregan, Scarlet Monastery, Uldaman, Stratholme, Dire Maul, Blackrock and more), each boss with a portrait and its whole loot table: chance, slot, type and +score when it is an upgrade, recipes below.",
                "Loot table window on each boss: every drop with icon, slot, drop chance and +score; hover for the tooltip, Shift-click to link, star for the wishlist.",
                "The boss name gets the whole width, and long recipe lists show 6 with \"+N more\".",
            }, itemsPt = {
                "Todas as masmorras conhecidas na lista (Gnomeregan, Scarlet Monastery, Uldaman, Stratholme, Dire Maul, Blackrock e outras), cada chefe com retrato e a tabela de loot inteira: chance, espaço, tipo e +pontuação quando é melhoria, receitas abaixo.",
                "Janela Tabela de loot em cada chefe: todos os drops com ícone, espaço, chance de drop e +pontuação; passe o mouse para a dica, Shift + clique para linkar, estrela para a lista de desejos.",
                "O nome do chefe ocupa a largura toda, e listas longas de receitas mostram 6 com \"+N outras\".",
            } },
            { key = "gear", name = "Gear", namePt = "Equipamento", items = {
                "Gear: the Sort, Filter and Show rows line up in one column, and the Cloth / Leather / Mail / Plate switches have a line of their own.",
            }, itemsPt = {
                "Equipamento: as linhas Ordenar, Filtrar e Mostrar ficam alinhadas numa coluna, e os botões de tecido, couro, malha e placa têm uma linha própria.",
            } },
            { key = "qol", name = "Quality of life", namePt = "Qualidade de vida", items = {
                "Auction house: every search you make updates the listed items' prices by exact name, and an item the search no longer finds is taken off as sold. Cheap alerts put the item on a shopping list of its own.",
            }, itemsPt = {
                "Casa de leilões: cada busca que você faz atualiza os preços dos itens da lista pelo nome exato, e um item que a busca não acha mais sai como vendido. Os alertas de barato colocam o item numa lista de compras própria.",
            } },
        },
    },
    { version = "1.3", range = "1.3.0 - 1.3.7", date = "2026-11-27", by = "Azr",
        title = "Portuguese tabs, a Level 60 plan in BiS Set and measured Krol'dok heals",
        titlePt = "Abas em português, plano de nível 60 no Melhor conjunto e curas do Krol'dok medidas",
        sections = {
            { key = "regen", name = "Regen", namePt = "Regen", items = {
                "Krol'dok heal on block measured: with 4+ pieces on, the real heals from your fights replace the unknown chance. Your own heals (items and sets) are recorded per fight.",
                "Home: fold any box with the [-] next to its title, and what is below moves up.",
            }, itemsPt = {
                "Cura do Krol'dok ao bloquear medida: com 4 ou mais peças, as curas reais das suas lutas substituem a chance desconhecida. As suas próprias curas (itens e conjuntos) são registradas por luta.",
                "Início: dobre qualquer quadro com o [-] ao lado do título, e o que está embaixo sobe.",
            } },
            { key = "gear", name = "Gear", namePt = "Equipamento", items = {
                "BiS Set: a Level 60 button plans the level 60 set from the items you have scanned, with the level 60 regen formula. Turning it on while on Current gear switches to Combat regen.",
                "BiS Set: the 3D character is dressed only when the set changes, and right-click on a line undoes the swap without adding the item to the wishlist.",
                "Off Hand and Shield compare with what is in your off hand (or your two-hander): no more \"every shield is an upgrade\". Calculator says when armor cannot be weighed yet, instead of +0.00.",
            }, itemsPt = {
                "Melhor conjunto: o botão Nível 60 planeja o conjunto de nível 60 com os itens que você já escaneou, com a fórmula de regen do nível 60. Ligá-lo com Equipamento atual muda para Regen em combate.",
                "Melhor conjunto: o personagem 3D só é vestido quando o conjunto muda, e clique direito numa linha desfaz a troca sem entrar na lista de desejos.",
                "Mão secundária e Escudo comparam com o que está na sua mão secundária (ou com a arma de duas mãos): acabou o \"todo escudo é melhoria\". A Calculadora diz quando a armadura ainda não pode ser pesada, em vez de +0.00.",
            } },
            { key = "dungeons", name = "Dungeons and farm", namePt = "Masmorras e farm", items = {
                "Hover a loot item to see its tooltip. Boss kills in a group are no longer logged as solos.",
            }, itemsPt = {
                "Passe o mouse num item do loot para ver a dica. Mortes de chefe em grupo não entram mais como solos.",
            } },
            { key = "talents", name = "Talents", namePt = "Talentos", items = {
                "Talents get their real width.",
            }, itemsPt = {
                "Talentos com a largura certa.",
            } },
            { key = "qol", name = "Quality of life", namePt = "Qualidade de vida", items = {
                "Auction house: prices follow your searches, a Shopping list button for the checked upgrades, Shield with its own button, and the Spirit scan button runs the scan. Cheap alerts when Ankh of Life, Lifestone or an item of your BiS set sells far under its usual price.",
            }, itemsPt = {
                "Casa de leilões: os preços seguem as suas buscas, um botão Lista de compras para as melhorias marcadas, Escudo com botão próprio, e o botão de varredura de Espírito faz a varredura. Alertas de barato quando Ankh of Life, Lifestone ou um item do seu conjunto BiS está bem abaixo do preço normal.",
            } },
            { key = "interface", name = "Interface", namePt = "Interface", items = {
                "Portuguese across the tabs (buttons, titles, lists); switching EN/PT redraws everything. Item, boss and talent names stay as in the game.",
                "The add-on comes to the front when you open or click it.",
                "Fixed: an error every 20 seconds after switching EN/PT or the theme with the add-on closed. One-word translations no longer change parts of longer words.",
            }, itemsPt = {
                "Português nas abas (botões, títulos, listas); trocar EN/PT redesenha tudo. Nomes de itens, chefes e talentos seguem como no jogo.",
                "O addon vem para a frente quando você o abre ou clica nele.",
                "Corrigido: um erro a cada 20 segundos depois de trocar EN/PT ou o tema com o addon fechado. Traduções de uma palavra não alteram mais partes de palavras maiores.",
            } },
        },
    },
    { version = "1.2", range = "1.2.0 - 1.2.1", date = "2026-11-27", by = "Azr",
        title = "The \"Worth swapping?\" calculator, regen calibrated at your level and Easy upgrades on its own tab",
        titlePt = "A calculadora \"Vale a troca?\", regen calibrada no seu nível e Melhorias fáceis com aba própria",
        sections = {
            { key = "gear", name = "Gear", namePt = "Equipamento", items = {
                "\"Worth swapping?\" window: drag the new item in and your item in that slot fills in, with a big YOU GAIN / YOU LOSE in hp/s; or type the numbers. Open it with /trc calc, the coin button on the regen window or the Calculator tab, which lists your last comparisons.",
                "Easy upgrades has its own tab (/trc upgrades), and Map always tells you where the quest giver is.",
                "Show cloth, leather, mail and plate in any mix, with one setting for all tabs.",
            }, itemsPt = {
                "Janela \"Vale a troca?\": arraste o item novo e o seu item no mesmo espaço entra sozinho, com um grande VOCÊ GANHA / VOCÊ PERDE em hp/s; ou digite os números. Abra com /trc calc, pelo botão da moeda na janela de regen ou pela aba Calculadora, que lista as últimas comparações.",
                "Melhorias fáceis ganhou aba própria (/trc upgrades), e o Mapa sempre diz onde está quem dá a missão.",
                "Mostre tecido, couro, malha e placa em qualquer combinação, com uma configuração só para todas as abas.",
            } },
            { key = "regen", name = "Regen", namePt = "Regen", items = {
                "Regen calibrated at your level: your real resting ticks correct the formula.",
            }, itemsPt = {
                "Regen calibrada no seu nível: os seus ticks reais em descanso corrigem a fórmula.",
            } },
            { key = "qol", name = "Quality of life", namePt = "Qualidade de vida", items = {
                "Auction house: check the slots you would buy and see the total cost, items, score and Spirit.",
            }, itemsPt = {
                "Casa de leilões: marque os espaços que compraria e veja o custo total, os itens, a pontuação e o Espírito.",
            } },
            { key = "interface", name = "Interface", namePt = "Interface", items = {
                "Faster: item stats are read once and kept, and old data is cleaned by itself.",
                "The language follows your game the first time, and the first time you open the add-on, three short steps help you start.",
            }, itemsPt = {
                "Mais rápido: os atributos dos itens são lidos uma vez e guardados, e dados antigos são limpos sozinhos.",
                "O idioma segue o do seu jogo na primeira vez, e na primeira abertura três passos curtos ajudam a começar.",
            } },
        },
    },
    { version = "1.0 - 1.1", range = "1.0.0 - 1.1.1", date = "2026-11-27", by = "Azr",
        title = "The first versions: regen window, pull log, gear, dungeons, talents and the Wishlist",
        titlePt = "As primeiras versões: janela de regen, registro de lutas, equipamento, masmorras, talentos e Lista de desejos",
        sections = {
            { key = "regen", name = "Regen", namePt = "Regen", items = {
                "Floating regen window, pull log, and Spirit buffs and food.",
                "/trc opens on Home: the live regen panel, \"What your fights say\" and the \"Krol'dok set or more Spirit?\" card.",
                "Pulls: each fight by enemy or by zone, with a filter.",
            }, itemsPt = {
                "Janela flutuante de regen, registro de lutas, e buffs e comidas de Espírito.",
                "/trc abre na Início: o painel de regen ao vivo, \"O que as suas lutas dizem\" e o card \"Conjunto de Krol'dok ou mais Espírito?\".",
                "Lutas: cada luta por inimigo ou por zona, com filtro.",
            } },
            { key = "gear", name = "Gear", namePt = "Equipamento", items = {
                "Item tooltips: Tank / Regen against what you wear, an armor type warning and the quest that gives the item. \"Worth it?\" turns Spirit, armor, Defense, set bonuses and procs into health per second.",
                "Spirit gear, a best-in-slot set and auction house upgrades.",
                "Easy upgrades: quest rewards and boss drops, only quests your race and class can take; rings and trinkets compare with the weaker of your two. Map sets the game's waypoint on the quest giver or the dungeon entrance.",
                "Wishlist grouped by slot, with on-screen alerts and a sound when an item drops, is up for a roll, goes to someone else, shows up on the auction house or reaches your bags.",
            }, itemsPt = {
                "Dicas de item: Tanque / Regen contra o que você usa, aviso de tipo de armadura e a missão que dá o item. \"Vale a pena?\" calcula Espírito, armadura, Defesa, bônus de conjunto e procs em vida por segundo.",
                "Equipamento de Espírito, melhor conjunto e melhorias da casa de leilões.",
                "Melhorias fáceis: recompensas de missão e drops de chefe, só missões que a sua raça e classe podem pegar; anéis e berloques comparam com o mais fraco dos seus dois. O Mapa marca o ponto no mapa do jogo, em quem dá a missão ou na entrada da masmorra.",
                "Lista de desejos agrupada por espaço, com alertas na tela e som quando um item cai, é rolado, vai para outra pessoa, aparece no leilão ou chega às suas bolsas.",
            } },
            { key = "dungeons", name = "Dungeons and farm", namePt = "Masmorras e farm", items = {
                "Dungeon tips at once, and the bosses you fight logged with your numbers.",
            }, itemsPt = {
                "Dicas de masmorra na hora, e os chefes que você enfrenta registrados com os seus números.",
            } },
            { key = "talents", name = "Talents", namePt = "Talentos", items = {
                "The game's real trees, builds from guides, \"Fury or Prot?\" and a build planner.",
            }, itemsPt = {
                "As árvores reais do jogo, builds de guias, \"Fúria ou Prot?\" e um planejador de build.",
            } },
            { key = "interface", name = "Interface", namePt = "Interface", items = {
                "\"Iron & Parchment\" look with five color themes in Appearance, search across the whole add-on, A- / A+ text size, and the Commands and Changelog tabs.",
            }, itemsPt = {
                "Visual \"Iron & Parchment\" com cinco temas de cor em Aparência, busca em todo o addon, tamanho de texto A- / A+ e as abas Comandos e Novidades.",
            } },
        },
    },
}

TRM.loadedFiles = TRM.loadedFiles or {}
TRM.loadedFiles["Data/Help.lua"] = true
