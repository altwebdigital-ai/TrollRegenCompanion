-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local Skin = TRM.Skin

-- (2.5.7) "How it works": a small window with one topic per tab and a few
-- general ones (quality of life, the regen window, the minimap button, Spirit
-- Watch, marks). Left: the topic list. Right: the title, short bullet lines,
-- and a button that opens the thing described. Opened by the "?" in the
-- Companion's header (UI/Book.lua), by TRM:ShowGuide(topic) and by /trc guide.
-- The last topic is kept in TRM.db.guideTopic.
--
-- Layout (720 x 520): title band 36; list x 12, 176 wide, rows 22 every 24
-- from -44 (19 rows end at -500); rule at x 196; right pane from x 208, 496 wide.
-- Nothing here was tested in game.

local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

local WIN_W, WIN_H = 720, 520
local TITLE_H = 36
local LIST_X, LIST_W, ROW_H, ROW_STEP = 12, 176, 22, 24
local PANE_X, PANE_W = 208, 496
local BULLET_X = 14
local MAX_BULLETS = 6

-- Each topic: key (the tab's key when it has one), name { EN, PT }, bullets
-- { EN, PT }, and the button: open = what it does (default: the tab with the
-- same key), noButton = true when there is nothing to open.
local TOPICS = {
    { key = "overview", name = { "Overview", "Visão geral" }, open = "home",
        bullets = {
            { "Troll Regen Companion helps a Troll warrior who stacks Spirit: it shows your regen, your saved fights, buffs, gear, dungeons and talents in one window.",
              "O Troll Regen Companion ajuda o guerreiro Troll que empilha Espírito: mostra a sua regeneração, as lutas salvas, buffs, equipamento, masmorras e talentos em uma janela." },
            { "A Troll keeps part of the normal health regen going while fighting. Spirit and HP5 make that part bigger, so TRC counts your regen in health per second, in combat and out of combat.",
              "O Troll mantém parte da regeneração normal de vida durante a luta. Espírito e HP5 aumentam essa parte, então o TRC conta a sua regeneração em vida por segundo, em combate e fora dele." },
            { "Open the Companion with /trc. The sidebar has the tabs in groups: Regen, Gear, Dungeons & talents, Help. Settings is at its foot.",
              "Abra o Companion com /trc. A barra lateral tem as abas em grupos: Regen, Equipamento, Masmorras e talentos, Ajuda. Configurações fica no fim." },
            { "The search box at the top finds tabs, bosses, items, buffs and talents. Enter opens the selected result.",
              "A caixa de busca no topo acha abas, chefes, itens, buffs e talentos. Enter abre o resultado selecionado." },
            { "A- and A+ change the text size. The ? button opens this guide on the tab you are in.",
              "A- e A+ mudam o tamanho do texto. O botão ? abre este guia na aba em que você está." },
            { "TRC stays idle on characters that are not Warriors.",
              "O TRC fica parado em personagens que não são Guerreiros." },
        } },
    { key = "home", name = { "Home", "Início" },
        bullets = {
            { "\"Your regen, live\": regen in a fight, resting regen, a health bar with the time to full, and a ready-to-solo line.",
              "\"Sua regeneração, ao vivo\": regen em luta, regen parado, uma barra de vida com o tempo até encher e uma linha de pronto para soloar." },
            { "\"Target farm\": the boss you are farming and what is missing to solo it. The Target farm tab has the rest.",
              "\"Alvo de farm\": o chefe que você está farmando e o que falta para soloar. O resto está na aba Alvo de farm." },
            { "\"Krol'dok set or more Spirit?\": a verdict that compares the set with stacking Spirit. You can fold it.",
              "\"Set Krol'dok ou mais Espírito?\": um veredito que compara o set com empilhar Espírito. Você pode recolher." },
            { "\"Add-on memory\": trims old saved data (Optimize now), and the Light mode button slows the refresh out of combat.",
              "\"Memória do addon\": limpa dados antigos salvos (Otimizar agora), e o botão Modo leve atualiza mais devagar fora de combate." },
            { "\"What your fights say\" gives hints from your saved fights. \"Getting started\" is a checklist that ticks itself as you use the add-on.",
              "\"O que as suas lutas dizem\" dá dicas das suas lutas salvas. \"Primeiros passos\" é uma lista que se marca sozinha conforme você usa o addon." },
        } },
    { key = "pulls", name = { "Pulls", "Lutas" },
        bullets = {
            { "Every fight you finish is saved with its regen, healing and damage taken. Click a fight to read its detail on the right.",
              "Cada luta que você termina é salva com a regeneração, a cura e o dano recebido. Clique numa luta para ler o detalhe à direita." },
            { "Switch the list between Each fight, By enemy and By zone. Sort by Recent, Most healed, Best hp/s or Longest.",
              "Troque a lista entre Cada luta, Por inimigo e Por zona. Ordene por Recentes, Mais curada, Melhor hp/s ou Mais longa." },
            { "The filter box finds an enemy or a zone. Click an enemy or zone row to see its fights.",
              "A caixa de filtro acha um inimigo ou uma zona. Clique numa linha de inimigo ou zona para ver as lutas dele." },
            { "The Records button shows your best fights.",
              "O botão Recordes mostra as suas melhores lutas." },
            { "The detail covers regen, how you were at the pull, the hits you took (blocks too), the enemies and your buffs.",
              "O detalhe traz a regeneração, como você estava no início, os golpes que levou (bloqueios também), os inimigos e os seus buffs." },
        } },
    { key = "buffs", name = { "Buffs & Food", "Buffs e comida" },
        bullets = {
            { "Each row is a kind of buff or food. It reads Active (with the time left) or Missing, with the best option to get.",
              "Cada linha é um tipo de buff ou comida. Mostra Ativo (com o tempo que falta) ou Faltando, com a melhor opção para pegar." },
            { "The strip on top shows the Spirit your active buffs add and the combat hp/s that gives.",
              "A faixa no topo mostra o Espírito que os seus buffs ativos somam e o hp/s em combate que isso dá." },
            { "Hover a row to see all the options for it.",
              "Passe o mouse numa linha para ver todas as opções dela." },
            { "Optional categories can be shown or hidden with /trm optional.",
              "As categorias opcionais podem ser mostradas ou escondidas com /trm optional." },
            { "The note at the foot warns that Spirit regen stops in combat for a while after Bloodrage, while HP5 keeps ticking.",
              "O aviso no fim lembra que a regen de Espírito para em combate por um tempo depois do Bloodrage, e o HP5 continua." },
        } },
    { key = "gear", name = { "Gear finder", "Achar equipamento" },
        bullets = {
            { "Three views at the top right: Item list, Tier 0 / 0.5 and Pre-BiS.",
              "Três visões no alto à direita: Lista de itens, Tier 0 / 0.5 e Pré-BiS." },
            { "Item list: pick a slot on the left. Its items are ranked by your score. Spirit + Tank also counts the tank stats by your Tank weights. Filters hide items; the column headers sort.",
              "Lista de itens: escolha um espaço à esquerda. Os itens vêm ordenados pela sua pontuação. Espírito + Tanque também conta os atributos de tanque pelos seus pesos. Filtros escondem itens; os cabeçalhos ordenam." },
            { "Click an item: make it the slot's target. Shift-click: link in chat. Ctrl-click: try on. Right-click: hide it (or show it again). The star adds it to the wishlist.",
              "Clique num item: define como alvo do espaço. Shift + clique: link no chat. Ctrl + clique: provar. Botão direito: esconder (ou mostrar de novo). A estrela põe na lista de desejos." },
            { "Tier 0 / 0.5: the warrior dungeon sets and the Tier 0.5 quest chain. Click a piece to star it; right-click a Tier 0 piece to farm its boss.",
              "Tier 0 / 0.5: os conjuntos de masmorra do guerreiro e a corrente de missões do Tier 0.5. Clique numa peça para marcar; botão direito numa peça Tier 0 para farmar o chefe." },
            { "Pre-BiS: the Protection Warrior pre-raid list, a box per slot with the options ranked. A check mark means you have it.",
              "Pré-BiS: a lista pré-raide do Guerreiro de Proteção, uma caixa por espaço com as opções em ordem. O visto quer dizer que você tem." },
            { "/trm why <item> tells why an item is or is not in the list.",
              "/trm why <item> diz por que um item está ou não na lista." },
        } },
    { key = "bis", name = { "BiS Set", "Melhor conjunto" },
        bullets = {
            { "A character panel wearing the best item for each slot at your level.",
              "Um painel de personagem vestindo o melhor item de cada espaço para o seu nível." },
            { "The buttons pick the set: Gold farm, Raid / Dungeon, Current gear, Combat regen, No epics, Hit cap. Hover one to read what it counts.",
              "Os botões escolhem o conjunto: Farm de ouro, Raide / Masmorra, Equipamento atual, Regen em combate, Sem épicos, Limite de acerto. Passe o mouse para ler o que cada um conta." },
            { "Click a slot to see the options and use one. Right-click puts the slot back to automatic. Not available on Current gear.",
              "Clique num espaço para ver as opções e usar uma. Botão direito volta o espaço para o automático. Não vale em Equipamento atual." },
            { "Shift-click a piece: link in chat. Ctrl-click: try on.",
              "Shift + clique numa peça: link no chat. Ctrl + clique: provar." },
            { "A line shows your Tier 0 / 0.5 set progress. Click it to open Gear finder on that view.",
              "Uma linha mostra o seu progresso nos conjuntos Tier 0 / 0.5. Clique nela para abrir o Achar equipamento nessa visão." },
        } },
    { key = "upgrades", name = { "Easy upgrades", "Melhorias fáceis" },
        bullets = {
            { "Items that beat what you wear by your Regen weights, a couple of levels above you, and that are easy to get.",
              "Itens que superam o que você usa pelos seus pesos de regen, alguns níveis acima de você, e que são fáceis de conseguir." },
            { "Quest rewards are guaranteed: Map opens the quest's zone. Boss drops come from the Dungeons tab: Farm sets the boss as your target. Crafted items show their profession.",
              "Recompensas de missão são garantidas: Mapa abre a zona da missão. Itens de chefe vêm da aba Masmorras: Farmar define o chefe como alvo. Itens de profissão mostram a profissão." },
            { "A level button widens the range of levels above you.",
              "Um botão de nível alarga a faixa de níveis acima de você." },
            { "Cloth, Leather, Mail and Plate switches choose the armor types listed.",
              "As chaves Tecido, Couro, Malha e Placa escolhem os tipos de armadura listados." },
            { "Shift-click: link. Ctrl-click: try on. Right-click: wishlist.",
              "Shift + clique: link. Ctrl + clique: provar. Botão direito: lista de desejos." },
        } },
    { key = "wishlist", name = { "Wishlist", "Lista de desejos" },
        bullets = {
            { "The items you starred, and where each one comes from.",
              "Os itens que você marcou, e de onde cada um vem." },
            { "To add one: click a star, right-click a row in the lists, or type /trc wish and then Shift-click the item.",
              "Para adicionar: clique numa estrela, clique com o botão direito numa linha das listas, ou digite /trc wish e depois Shift + clique no item." },
            { "When an item you want drops for you, an alert shows. /trc wishtest previews it.",
              "Quando um item que você quer cai para você, aparece um aviso. /trc wishtest mostra um exemplo." },
            { "Click a row for sale on the auction house: it opens the deal in Spirit Watch. Shift-click: link. Ctrl-click: try on. Right-click: remove.",
              "Clique numa linha à venda na casa de leilões: abre o negócio no Spirit Watch. Shift + clique: link. Ctrl + clique: provar. Botão direito: remover." },
            { "The Obtained header folds the items you already have. Shift + right-click on one of them says you still need it.",
              "O cabeçalho Obtidos recolhe os itens que você já tem. Shift + botão direito num deles diz que você ainda precisa." },
        } },
    { key = "calc", name = { "Calculator", "Calculadora" },
        bullets = {
            { "\"Worth swapping?\": two items compared in health per second.",
              "\"Compensa trocar?\": dois itens comparados em vida por segundo." },
            { "/trc calc opens the small window. Drag the new item in on the right; your item in that slot fills the left by itself.",
              "/trc calc abre a janelinha. Arraste o item novo para a direita; o seu item nesse espaço preenche a esquerda sozinho." },
            { "Or switch to typing numbers: Spirit, Strength, Stamina, Agility and HP5.",
              "Ou troque para digitar números: Espírito, Força, Vigor, Agilidade e HP5." },
            { "Spirit and HP5 count as regen in combat. Armor counts as the physical damage you no longer take, measured in your fights. Stamina is shown apart, as health.",
              "Espírito e HP5 contam como regen em combate. Armadura conta como o dano físico que você deixa de levar, medido nas suas lutas. Vigor aparece à parte, como vida." },
            { "Every finished comparison is kept in this tab. Clear history deletes them after asking.",
              "Cada comparação terminada fica guardada nesta aba. Limpar histórico apaga tudo, depois de perguntar." },
        } },
    { key = "dungeons", name = { "Dungeons", "Masmorras" },
        bullets = {
            { "Left: the dungeons, one open at a time with its bosses under it. A search box and a My level button narrow the list.",
              "Esquerda: as masmorras, uma aberta por vez com os chefes embaixo. Uma caixa de busca e o botão Meu nível filtram a lista." },
            { "Right: the boss card with its grade, one line of what is missing, and its loot with Spirit and HP5 items first.",
              "Direita: a ficha do chefe com a nota, uma linha do que falta e o saque com os itens de Espírito e HP5 primeiro." },
            { "Details shows why the boss has that grade, its mechanics, tips with their source, recipes and sources.",
              "Detalhes mostra por que o chefe tem essa nota, as mecânicas, dicas com a fonte, receitas e fontes." },
            { "On a loot row: click to farm it. Shift-click: link. Ctrl-click: try on. Right-click: wishlist.",
              "Numa linha de saque: clique para farmar. Shift + clique: link. Ctrl + clique: provar. Botão direito: lista de desejos." },
        } },
    { key = "farm", name = { "Target farm", "Alvo de farm" },
        bullets = {
            { "One page for the boss you farm over and over, for an item or for gold. Pick a boss, then Set as farm target.",
              "Uma página para o chefe que você farma sem parar, por um item ou por ouro. Escolha um chefe e use Definir como alvo de farm." },
            { "Target: the boss and what is missing to solo it. Farmed item: its drop chance and how many kills it takes.",
              "Alvo: o chefe e o que falta para soloar. Item farmado: a chance de drop e quantas mortes são precisas." },
            { "Session: a timer that counts money, XP and items looted while it runs. Hover the loot count to see what dropped.",
              "Sessão: um cronômetro que conta dinheiro, XP e itens saqueados enquanto roda. Passe o mouse na contagem para ver o que caiu." },
            { "Right: the boss loot, and a queue of next targets. Set makes one the target; Remove takes it out.",
              "Direita: o saque do chefe e uma fila de próximos alvos. Definir faz dele o alvo; Remover tira da fila." },
            { "On a loot row: click to farm the item. Shift-click: link. Ctrl-click: try on. Right-click: wishlist.",
              "Numa linha de saque: clique para farmar o item. Shift + clique: link. Ctrl + clique: provar. Botão direito: lista de desejos." },
        } },
    { key = "talents", name = { "Talents", "Talentos" },
        bullets = {
            { "Your three talent trees, read from the game.",
              "As suas três árvores de talentos, lidas do jogo." },
            { "Pick a recommended leveling build (Fury or Protection) from named sources: it is drawn on the trees. \"Fury or Prot?\" shows what the sources say.",
              "Escolha uma build de leveling recomendada (Fúria ou Proteção) de fontes citadas: ela é desenhada nas árvores. \"Fúria ou Proteção?\" mostra o que as fontes dizem." },
            { "The Next point card shows the talent to take now. Order lists every point with the level it lands at.",
              "O cartão Próximo ponto mostra o talento a pegar agora. Ordem lista cada ponto com o nível em que ele cai." },
            { "Pick My build to plan your own points: click a talent for +1, right-click for -1.",
              "Escolha Minha build para planejar os seus pontos: clique num talento para +1, botão direito para -1." },
        } },
    { key = "commands", name = { "Commands", "Comandos" },
        bullets = {
            { "Every slash command the add-on knows. Click one to put it in the chat box.",
              "Todos os comandos do addon. Clique em um para colocá-lo no chat." },
            { "The ones you will use most: /trc (the Companion), /trm (the floating regen window), /trc search <text>, /trc guide (this guide).",
              "Os que você mais vai usar: /trc (o Companion), /trm (a janela flutuante de regen), /trc search <texto>, /trc guide (este guia)." },
            { "/trc followed by a tab name opens that tab: pulls, buffs, gear, bis, upgrades, wishlist, dungeons, farm, talents, changelog.",
              "/trc seguido do nome de uma aba abre essa aba: pulls, buffs, gear, bis, upgrades, wishlist, dungeons, farm, talents, changelog." },
            { "It also lists the add-ons that work together with TRC and whether each is on.",
              "Também lista os addons que trabalham junto com o TRC e se cada um está ligado." },
            { "The Changelog tab says what changed in each version. /trc news shows the newest one again.",
              "A aba Novidades diz o que mudou em cada versão. /trc news mostra a mais nova de novo." },
        } },
    { key = "settings", name = { "Settings", "Configurações" }, open = "options",
        bullets = {
            { "Settings opens the add-on's options. When you close them, the Companion comes back on the tab you left.",
              "Configurações abre as opções do addon. Quando você as fecha, o Companion volta na aba onde você estava." },
            { "Pages: General, Appearance, Gear list, Weapons and armor, Stat weights, Tank weights, Display, Quality of life.",
              "Páginas: Geral, Aparência, Lista de equipamento, Armas e armaduras, Pesos de atributos, Pesos de tanque, Exibição, Qualidade de vida." },
            { "The language (English or Portuguese) is in General. /trc lang en|pt switches it too.",
              "O idioma (inglês ou português) fica em Geral. /trc lang en|pt também troca." },
            { "Stat weights decide how items are scored. /trm weight shows or changes them; /trm specweight prot does the same for the Tank weights.",
              "Os pesos de atributos decidem a pontuação dos itens. /trm weight mostra ou muda; /trm specweight prot faz o mesmo para os pesos de tanque." },
            { "/trm options opens the same panel from the chat.",
              "/trm options abre o mesmo painel pelo chat." },
        } },
    { key = "qol", name = { "Quality of life", "Qualidade de vida" }, open = "qol",
        bullets = {
            { "Repair and sell junk: at a vendor, it repairs everything and sells every grey item, with the cost and the total in chat. Hold Shift to skip both.",
              "Reparar e vender lixo: no vendedor, repara tudo e vende todos os itens cinza, com o custo e o total no chat. Segure Shift para pular." },
            { "Quick loot: with autoloot on, it takes every slot at once, and stops taking items when your bags are full.",
              "Saque rápido: com o saque automático ligado, pega todos os espaços de uma vez e para de pegar itens quando as bolsas enchem." },
            { "Auto quest: accepts quests, turns in finished ones and takes the reward when there are 0 or 1 to choose. Shift skips it. A gold coin marks the reward with the best vendor price.",
              "Missão automática: aceita missões, entrega as concluídas e pega a recompensa quando há 0 ou 1 para escolher. Shift pula. Uma moeda marca a recompensa de melhor preço no vendedor." },
            { "Gear swap line: when you change gear, a chat line shows the Spirit, HP5, Stamina, Strength, Agility and armor you gained or lost, and the change in your regen.",
              "Linha de troca de equipamento: ao trocar de equipamento, o chat mostra o Espírito, HP5, Vigor, Força, Agilidade e armadura que você ganhou ou perdeu, e a mudança na sua regen." },
            { "Durability: a warning once when your most worn item drops to your threshold. Bags: a warning at 0 free slots and a Yes / No question to delete your cheapest grey item. It never deletes on its own.",
              "Durabilidade: um aviso quando o seu item mais gasto chega ao limite que você definiu. Bolsas: um aviso com 0 espaços livres e uma pergunta Sim / Não para apagar o item cinza mais barato. Nunca apaga sozinho." },
            { "Coordinates sit under the minimap. Options can also hide the red error messages in combat and add the vendor price and item level to tooltips.",
              "As coordenadas ficam abaixo do minimapa. As opções também podem esconder as mensagens de erro vermelhas em combate e pôr o preço de venda e o nível do item nas dicas." },
        } },
    { key = "hud", name = { "Regen window", "Janela de regen" }, open = "hud",
        bullets = {
            { "A small floating window with your regen. /trm or a click on the minimap button shows or hides it.",
              "Uma janelinha flutuante com a sua regeneração. /trm ou um clique no botão do minimapa mostra ou esconde." },
            { "The card shows your regen in a fight (big), your resting regen beside it, a health bar with the time to full, and the ready-to-solo line.",
              "O cartão mostra a regen em luta (grande), a regen parado ao lado, uma barra de vida com o tempo até encher e a linha de pronto para soloar." },
            { "Under it: This fight, Spirit & today, Buffs and Shortcuts. Click the small box on a row to fold it. Right-click the window to choose which parts show.",
              "Embaixo: Esta luta, Espírito e hoje, Buffs e Atalhos. Clique na caixinha de uma linha para recolher. Botão direito na janela escolhe quais partes aparecem." },
            { "Options let chosen parts fold by themselves in combat. /trm fold previews it.",
              "As opções deixam partes escolhidas se recolherem sozinhas em combate. /trm fold mostra como fica." },
            { "/trm lock and /trm unlock fix or free the window. /trm scale <0.5-2> sets its size. The EN/PT button switches the language.",
              "/trm lock e /trm unlock travam ou soltam a janela. /trm scale <0.5-2> muda o tamanho. O botão EN/PT troca o idioma." },
            { "The same panel is on the Home tab.",
              "O mesmo painel está na aba Início." },
        } },
    { key = "minimap", name = { "Minimap button", "Botão do minimapa" }, noButton = true,
        bullets = {
            { "Left-click shows or hides the regen window.",
              "Clique esquerdo mostra ou esconde a janela de regen." },
            { "Right-click opens the Companion (the same as /trc).",
              "Clique direito abre o Companion (igual ao /trc)." },
            { "Drag moves the button around the minimap.",
              "Arrastar move o botão em volta do minimapa." },
            { "Hover it to read your regen in combat and out of combat, in hp/s.",
              "Passe o mouse para ler a sua regen em combate e fora de combate, em hp/s." },
            { "/trm minimap hides or shows it.",
              "/trm minimap esconde ou mostra." },
        } },
    { key = "spiritwatch", name = { "Spirit Watch", "Spirit Watch" }, open = "spiritwatch",
        bullets = {
            { "Spirit Watch is a separate add-on by the same author (folder SpiritWatch). It is the auction house: Spirit and tank upgrades for sale, sellers, prices.",
              "O Spirit Watch é um addon separado do mesmo autor (pasta SpiritWatch). É a casa de leilões: melhorias de Espírito e de tanque à venda, vendedores, preços." },
            { "TRC works without it. It only links to it: Wishlist rows for sale open the deal there, and the item tooltip can show the price line.",
              "O TRC funciona sem ele. Só liga os dois: linhas da Lista de desejos à venda abrem o negócio lá, e a dica do item pode mostrar a linha de preço." },
            { "/trc ah opens Spirit Watch. If it is missing or off, TRC tells you to turn it on.",
              "/trc ah abre o Spirit Watch. Se ele faltar ou estiver desligado, o TRC avisa para ligar." },
            { "/trm ahscan, with the auction house open, starts the hunt for Spirit upgrades.",
              "/trm ahscan, com a casa de leilões aberta, começa a caçar melhorias de Espírito." },
        } },
    { key = "marks", name = { "Marks & quest XP", "Marcas e XP de missão" }, noButton = true,
        bullets = {
            { "Marks help a tank who pulls rooms. /trc marks shows the marker bar: raid icons on mobs, ground markers and pings.",
              "As marcas ajudam o tanque que puxa salas. /trc marks mostra a barra: ícones de raide nos mobs, marcas no chão e pings." },
            { "Double-click a mob to open the mark ring (Ctrl = pings). /trc marks dclick turns that on or off; /trc marks ring opens the ring now.",
              "Dois cliques num mob abrem o anel de marcas (Ctrl = pings). /trc marks dclick liga ou desliga; /trc marks ring abre o anel agora." },
            { "In combat, hold the Marker wheel key (Key Bindings > Troll Regen Companion): it marks your target when you let go over an icon.",
              "Em combate, segure a tecla Roda de marcas (Teclas de atalho > Troll Regen Companion): ela marca o seu alvo ao soltar sobre um ícone." },
            { "Quest XP draws the XP of quests ready to turn in on your XP bar. /trc questxp turns it on or off.",
              "O XP de missões desenha na barra de XP o XP das missões prontas para entregar. /trc questxp liga ou desliga." },
            { "/trc questxp all also counts unfinished quests, dimmer.",
              "/trc questxp all também conta as missões não concluídas, mais fracas." },
        } },
}

local BY_KEY = {}
for i, t in ipairs(TOPICS) do BY_KEY[t.key] = i end

-- tabs and words that read on another topic
local ALIAS = { tips = "home", changelog = "commands", ah = "spiritwatch", help = "commands", options = "settings",
    xp = "marks", questxp = "marks" }

local function Resolve(key)
    if type(key) ~= "string" then return nil end
    key = ALIAS[key] or key
    return BY_KEY[key] and key or nil
end

local win

-- what the button does
local function DoOpen(t)
    local how = t.open or t.key
    if how == "options" or how == "qol" then
        local BK = TRM.BookUI
        local cur = (BK and BK.book and BK.book:IsShown()) and BK.book.current or nil
        if cur then BK.book:Hide() end      -- the options panel opens underneath otherwise
        if win then win:Hide() end
        if TRM.OpenOptions then TRM:OpenOptions(how == "qol" and "qol" or nil, cur) end
    elseif how == "hud" then
        if TRM.ToggleHUD then TRM:ToggleHUD() end
    elseif how == "spiritwatch" then
        if TRM.OpenSpiritWatch then TRM:OpenSpiritWatch() end
    elseif TRM.OpenBook then
        TRM:OpenBook(how, true)
    end
end

local function ButtonText(t)
    local how = t.open or t.key
    if how == "hud" then return L2("Show / hide the window", "Mostrar / esconder a janela") end
    if how == "spiritwatch" then return L2("Open Spirit Watch", "Abrir o Spirit Watch") end
    if how == "options" or how == "qol" then return L2("Open Settings", "Abrir Configurações") end
    return L2("Open this tab", "Abrir esta aba")
end

local function ShowTopic(key)
    if not win then return end
    local t = TOPICS[BY_KEY[key] or 1]
    win.topic = t.key
    if TRM.db then TRM.db.guideTopic = t.key end
    for k, b in pairs(win.rows) do b:SetSelected(k == t.key) end
    win.heading:SetText(L2(t.name[1], t.name[2]))
    for n = 1, MAX_BULLETS do
        local row, b = win.bullets[n], t.bullets[n]
        if b then
            row.text:SetText(L2(b[1], b[2]))
            row:Show()
        else
            row:Hide()
        end
    end
    win.open:SetShown(not t.noButton)
    if not t.noButton then
        win.open:SetText(ButtonText(t))
        Skin.FitButton(win.open, 120, 300)
    end
end

-- the window's own words, again after a language switch or on show
local function Retitle()
    if not win then return end
    win.title:SetText(L2("How it works", "Como funciona"))
    for _, t in ipairs(TOPICS) do
        win.rows[t.key]:SetText(L2(t.name[1], t.name[2]))
    end
    ShowTopic(win.topic or "overview")
end

local function Create()
    win = Skin.Panel("TrollRegenCompanionGuide", UIParent, WIN_W, WIN_H, 0.97)
    win:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    win:SetFrameStrata("DIALOG")
    win:SetToplevel(true)
    win:SetClampedToScreen(true)
    win:SetMovable(true)
    win:EnableMouse(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", win.StartMoving)
    win:SetScript("OnDragStop", win.StopMovingOrSizing)
    win:Hide()
    tinsert(UISpecialFrames, "TrollRegenCompanionGuide")
    Skin.Art(win, 110, 0.15)

    -- title band: logo, the title, close, a hairline under it
    local logo = win:CreateTexture(nil, "ARTWORK")
    logo:SetTexture(Skin.LOGO)
    logo:SetSize(24, 24)
    logo:SetPoint("LEFT", win, "TOPLEFT", 10, -TITLE_H / 2)
    win.title = win:CreateFontString(nil, "OVERLAY")
    Skin.TitleFont(win.title, 16)
    win.title:SetTextColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3])
    win.title:SetPoint("LEFT", logo, "RIGHT", 6, 0)
    local close = Skin.CloseButton(win, function() win:Hide() end)
    close:SetPoint("RIGHT", win, "TOPRIGHT", -6, -TITLE_H / 2)
    local rule = Skin.Hairline(win, Skin.LINE, 1)
    rule:SetPoint("TOPLEFT", 5, -TITLE_H)
    rule:SetPoint("TOPRIGHT", -5, -TITLE_H)

    -- left: one button per topic
    win.rows = {}
    for i, t in ipairs(TOPICS) do
        local b = Skin.Button(win, t.name[1], LIST_W, ROW_H, function() ShowTopic(t.key) end)
        b:SetPoint("TOPLEFT", win, "TOPLEFT", LIST_X, -(TITLE_H + 8) - (i - 1) * ROW_STEP)
        win.rows[t.key] = b
    end
    local vrule = Skin.Hairline(win, Skin.LINE, 1)
    vrule:SetWidth(1)
    vrule:SetPoint("TOPLEFT", win, "TOPLEFT", LIST_X + LIST_W + 8, -(TITLE_H + 8))
    vrule:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", LIST_X + LIST_W + 8, 14)

    -- right: heading, bullets, the open button at the foot
    win.heading = Skin.RoleText(win, "title")
    win.heading:SetPoint("TOPLEFT", win, "TOPLEFT", PANE_X, -(TITLE_H + 12))
    win.heading:SetWidth(PANE_W)
    win.heading:SetWordWrap(false)
    win.bullets = {}
    local prev
    for n = 1, MAX_BULLETS do
        local row = CreateFrame("Frame", nil, win)
        row:SetSize(PANE_W, 16)
        if prev then
            row:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -8)
        else
            row:SetPoint("TOPLEFT", win.heading, "BOTTOMLEFT", 0, -14)
        end
        local dot = Skin.Fill(row, Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3], 1, "ARTWORK")
        dot:SetSize(4, 4)
        dot:SetPoint("TOPLEFT", 2, -6)
        row.text = Skin.RoleText(row, "body")
        row.text:SetPoint("TOPLEFT", row, "TOPLEFT", BULLET_X, 0)
        row.text:SetWidth(PANE_W - BULLET_X)
        row.text:SetJustifyV("TOP")
        -- the row is as tall as its text, so the next bullet sits under it
        local setText = row.text.SetText
        row.text.SetText = function(self, txt, ...)
            setText(self, txt, ...)
            row:SetHeight(math.max(16, self:GetStringHeight() or 16))
        end
        win.bullets[n] = row
        prev = row
    end
    win.open = Skin.Button(win, L2("Open this tab", "Abrir esta aba"), 140, Skin.ROW, function()
        local t = TOPICS[BY_KEY[win.topic or "overview"]]
        if t then DoOpen(t) end
    end)
    win.open:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", PANE_X, 18)

    win:SetScript("OnShow", Retitle)
    return win
end

-- Opens the guide on a topic (a tab key, a topic key, or nil: the last one).
function TRM:ShowGuide(topicKey)
    if not win then Create() end
    win.topic = Resolve(topicKey) or Resolve(self.db and self.db.guideTopic) or "overview"
    if win:IsShown() then Retitle() else win:Show() end    -- OnShow runs Retitle
    win:Raise()
end

-- The "?" button: closes the guide when it is open, else opens it on `topicKey`.
function TRM:ToggleGuide(topicKey)
    if win and win:IsShown() then
        win:Hide()
    else
        self:ShowGuide(topicKey)
    end
end

-- a language switch redraws an open guide
if TRM.SetLanguage and hooksecurefunc then
    pcall(hooksecurefunc, TRM, "SetLanguage", function()
        if win and win:IsShown() then Retitle() end
    end)
end

TRM.loadedFiles = TRM.loadedFiles or {}
TRM.loadedFiles["UI/Guide.lua"] = true
