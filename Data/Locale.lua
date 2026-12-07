-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
TRM.memMarks = TRM.memMarks or {}     -- (2.5.7) Lua memory while the files load (TRM:MemReport)
TRM.memMarks[#TRM.memMarks + 1] = { "data files before Locale", collectgarbage("count") }

-- Portuguese for the Companion's tabs. Every text a tab shows through the
-- skin (Skin.Text, Skin.Button) passes through TRM.Translate when the EN/PT
-- switch is on PT:
--   EXACT    a whole text that matches exactly (single words live here, so an
--            item called "Cloak of Spirit" is never touched)
--   PHRASES  fragments of built texts ("Drops from %s"...), several words
--            long, replaced wherever they appear, in this order
-- Item, boss, talent and zone names stay as the game shows them.

local EXACT = {
    ["On your wishlist"] = "Na sua lista de desejos", ["Add to your wishlist"] = "Adicionar à sua lista de desejos",
    ["Click the star or right-click the row to remove."] = "Clique na estrela ou com o botão direito na linha para remover.",
    ["Click the star or right-click the row."] = "Clique na estrela ou com o botão direito na linha.",
    ["Why this grade"] = "Por que esta nota", ["Loot table"] = "Tabela de loot", ["Settings"] = "Configurações",
    -- tabs
    ["Home"] = "Início", ["Pulls"] = "Lutas", ["Buffs & Food"] = "Buffs e comida", ["Spirit Gear"] = "Equipamento de Espírito", ["Spirit + Tank"] = "Espírito + Tanque", ["Gear finder"] = "Achar equipamento", ["Target farm"] = "Alvo de farm",
    ["BiS Set"] = "Melhor conjunto", ["Auction House"] = "Leilão", ["Talents"] = "Talentos", ["Calculator"] = "Calculadora",
    ["Dungeons"] = "Masmorras", ["Wishlist"] = "Lista de desejos",
    ["Commands"] = "Comandos", ["Changelog"] = "Novidades", ["Easy upgrades"] = "Melhorias fáceis",
    -- stats and gear words
    ["1H + Shield"] = "Uma mão + escudo", ["Agility"] = "Agilidade", ["Strength"] = "Força", ["Stamina"] = "Vigor",
    ["Spirit"] = "Espírito", ["Intellect"] = "Intelecto", ["HP5"] = "HP5", ["Armor"] = "Armadura",
    ["Hit rating"] = "Índice de acerto", ["Crit rating"] = "Índice de crítico", ["Defense"] = "Defesa",
    ["% Hit"] = "% de acerto", ["% Crit"] = "% de crítico", ["Weapon DPS"] = "DPS da arma", ["Attack Power"] = "Poder de ataque",
    ["% Dodge"] = "% de esquiva", ["% Parry"] = "% de aparo", ["% Block"] = "% de bloqueio", ["Block value"] = "Valor de bloqueio",
    ["Head"] = "Cabeça", ["Neck"] = "Pescoço", ["Shoulder"] = "Ombros", ["Back"] = "Costas", ["Chest"] = "Peito",
    ["Wrist"] = "Pulsos", ["Hands"] = "Mãos", ["Waist"] = "Cintura", ["Legs"] = "Pernas", ["Feet"] = "Pés",
    ["Ring 1"] = "Anel 1", ["Ring 2"] = "Anel 2", ["Trinket 1"] = "Berloque 1", ["Trinket 2"] = "Berloque 2",
    ["Rings"] = "Anéis", ["Trinkets"] = "Berloques", ["One-Hand"] = "Uma mão", ["Off Hand"] = "Mão secundária",
    ["Main Hand"] = "Mão principal", ["Shield"] = "Escudo", ["Shields"] = "Escudos", ["Ranged"] = "À distância",
    ["Cloth"] = "Tecido", ["Leather"] = "Couro", ["Mail"] = "Malha", ["Plate"] = "Placas",
    ["One-Handed Axes"] = "Machados de uma mão", ["One-Handed Maces"] = "Maças de uma mão", ["One-Handed Swords"] = "Espadas de uma mão",
    ["Two-Handed Axes"] = "Machados de duas mãos", ["Two-Handed Maces"] = "Maças de duas mãos", ["Two-Handed Swords"] = "Espadas de duas mãos",
    ["Polearms"] = "Armas de haste", ["Staves"] = "Cajados", ["Daggers"] = "Adagas", ["Fist Weapons"] = "Armas de punho",
    ["Bows"] = "Arcos", ["Crossbows"] = "Bestas", ["Guns"] = "Armas de fogo", ["Thrown"] = "Armas de arremesso",
    ["last scan"] = "última varredura",
    ["Quest"] = "Missão", ["Crafted"] = "Fabricado", ["World Boss"] = "Chefe mundial", ["More options..."] = "Mais opções...",
    -- regen window parts (Options)
    -- (2.7.0) new wordings from the rewrite
    ["Regen numbers (fight / rest)"] = "Números de regen (luta / descanso)", ["Health and time to full"] = "Vida e tempo até encher",
    ["Just the regen"] = "Só a regen", ["What I wear"] = "O que eu uso", ["In-combat regen"] = "Regen em combate",
    ["Rares and below"] = "Até raros", ["6% hit"] = "6% de acerto", ["BoE on top"] = "BoE no topo",
    ["Regen (in / out of combat)"] = "Regeneração (em combate / fora de combate)", ["Health bar"] = "Barra de vida",
    ["This fight"] = "Luta atual", ["Spirit & today"] = "Espírito e hoje", ["Buffs"] = "Buffs", ["Shortcuts"] = "Atalhos",
    ["Everything"] = "Tudo", ["Regen only"] = "Só a regen", ["Regen + health"] = "Regen + vida", ["Regen + fight"] = "Regen + luta",
    -- buff categories (Data/Guide.lua)
    ["Spirit Food"] = "Comida de Espírito", ["Spirit Elixir / Scroll"] = "Elixir / pergaminho de Espírito",
    ["Troll's Blood (HP5)"] = "Troll's Blood (HP5)", ["Max Health Elixir"] = "Elixir de vida máxima",
    ["World Buffs"] = "Buffs de mundo", ["Other Spirit Buffs"] = "Outros buffs de Espírito",
    ["Optional: more max HP means you need more Spirit to hit the same % regen."] = "Opcional: mais vida máxima significa que você precisa de mais Espírito para chegar à mesma % de regen.",
    ["Any other aura whose tooltip mentions Spirit."] = "Qualquer outra aura cuja descrição menciona Espírito.",
    ["+Spirit while camping"] = "+Espírito no acampamento", ["+Spirit (up to +40)"] = "+Espírito (até +40)",
    ["+armor, all stats, resistances"] = "+armadura, todos os atributos, resistências",
    ["+all stats incl. Spirit"] = "+todos os atributos, inclusive Espírito",
    ["+8% all stats, Spirit included"] = "+8% em todos os atributos, Espírito incluído",
    ["+10% all stats, Spirit included"] = "+10% em todos os atributos, Espírito incluído",
    ["+15 all stats"] = "+15 em todos os atributos", ["+15% all stats"] = "+15% em todos os atributos",
    -- buttons and labels
    ["All fights vs this enemy"] = "Todas as lutas contra este inimigo",
    ["All options:"] = "Todas as opções:", ["Auto (best)"] = "Automático (melhor)", ["Best for level"] = "Melhor do nível",
    ["Best hp/s"] = "Melhor hp/s", ["Best per gold"] = "Melhor por ouro", ["Best upgrade per slot"] = "Melhor melhoria por espaço",
    ["Best-in-slot set"] = "Melhor conjunto", ["Biggest upgrade"] = "Maior melhoria", ["By enemy"] = "Por inimigo",
    ["By zone"] = "Por zona", ["Cheapest"] = "Mais barato", ["Choose a dungeon on the left, then a boss."] = "Escolha uma masmorra à esquerda, depois um chefe.",
    ["Clear"] = "Limpar", ["Clear target"] = "Limpar alvo", ["Combat regen"] = "Regen em combate",
    ["Consumables"] = "Consumíveis", ["Current gear"] = "Equipamento atual", ["Deals"] = "Ofertas",
    ["Delete pull"] = "Apagar luta", ["Each fight"] = "Cada luta", ["Enemies and buffs"] = "Inimigos e buffs",
    ["Farm"] = "Farmar", ["Find Spirit gear"] = "Achar equipamento de Espírito", ["Gear"] = "Equipamento",
    ["Getting there"] = "Como chegar", ["Hit cap"] = "Limite de acerto", ["How players beat it"] = "Como os jogadores vencem",
    ["Include raids"] = "Incluir raides", ["Longest"] = "Mais longas", ["Max price:"] = "Preço máximo:",
    ["Mine"] = "Os meus", ["Most healed"] = "Mais curou", ["No epics"] = "Sem épicos", ["No fight selected"] = "Nenhuma luta escolhida",
    ["No player tip for this boss yet."] = "Ainda não há dica de jogador para este chefe.", ["None"] = "Nenhum",
    ["Nothing found for this slot at your level yet."] = "Ainda não há nada para este espaço no seu nível.",
    ["Nothing found for this slot at level 60 yet."] = "Ainda não há nada para este espaço no nível 60.",
    ["Level 60"] = "Nível 60",
    ["Gold farm"] = "Farm de ouro", ["Raid / Dungeon"] = "Raide / Masmorra",   -- (2.3.1)
    ["Nothing missing on your numbers."] = "Não falta nada nos seus números.", ["Objective"] = "Objetivo",
    ["Pick a boss"] = "Escolha um chefe", ["Pick a fight on the left."] = "Escolha uma luta à esquerda.",
    ["Recent"] = "Recentes", ["Reset swaps"] = "Desfazer trocas",
    ["Set as farm target"] = "Definir como alvo de farm", ["Clear farm target"] = "Limpar alvo de farm",
    ["Show optional"] = "Mostrar opcionais", ["Show:"] = "Mostrar:", ["Sort:"] = "Ordenar:", ["Filter:"] = "Filtro:",
    ["Spirit / HP5 loot"] = "Loot de Espírito / HP5", ["The boss"] = "O chefe", ["The set, slot by slot"] = "O conjunto, espaço por espaço",
    ["Two-Hand"] = "Duas mãos", ["Types..."] = "Tipos...", ["Up to +5 levels"] = "Até +5 níveis", ["Watch"] = "Assistir",
    ["What you need"] = "O que você precisa", ["Your tries"] = "Suas tentativas", ["Link"] = "Link",
    ["Hide above level"] = "Esconder acima do nível", ["HP5 gear"] = "Equipamento com HP5", ["Show hidden"] = "Mostrar escondidos",
    ["Raids"] = "Raides", ["Score"] = "Pontuação", ["Level"] = "Nível", ["BoE first"] = "BoE primeiro",
    ["Open"] = "Abrir", ["Again"] = "De novo", ["Fold"] = "Recolher", ["Appearance"] = "Aparência", ["Target farm"] = "Alvo de farm",
    ["no upgrade for sale"] = "nenhuma melhoria à venda", ["Your wishlist is empty.\nClick the star on any item to add it."]
        = "Sua lista de desejos está vazia.\nClique na estrela de qualquer item para adicionar.",
    ["Boss names and levels: DungeonJournal (Exehn). Grades are estimates until you fight a boss; then your real tries count."]
        = "Nomes e níveis dos chefes: DungeonJournal (Exehn). As notas são estimativas até você lutar; depois valem suas tentativas reais.",
    ["Each boss gets a solo check from your own numbers. Set one as your farm target and the regen window shows what's still missing."]
        = "Cada chefe ganha uma avaliação de solo com os seus números. Defina um como alvo de farm e a janela de regen mostra o que ainda falta.",
    ["None yet. Fight it and it is logged here by itself with your real numbers: leaving the fight alive counts as a solo, dying as a loss."]
        = "Nenhuma ainda. Lute com ele e a tentativa fica salva aqui sozinha com seus números reais: sair vivo conta como solo, morrer como derrota.",
    ["Star items anywhere (click the star or right-click the row). Farm: the boss becomes your target. Map: the quest giver goes on your map."]
        = "Marque itens em qualquer lugar (clique na estrela ou com o botão direito na linha). Farmar: o chefe vira seu alvo. Mapa: quem dá a missão vai para o seu mapa.",
    ["Fury"] = "Fúria", ["Prot"] = "Proteção", ["Fury or Prot?"] = "Fúria ou Proteção?",
}

local PHRASES = {
    { 'green |cff1eff00"of the Whale"|r items (Stamina, Spirit) and green |cff1eff00"of the Boar"|r items (Strength, Spirit)', 'itens verdes |cff1eff00"of the Whale"|r (Vigor, Espírito) e itens verdes |cff1eff00"of the Boar"|r (Força, Espírito)' },
    { "Farm target:", "Alvo de farm:" }, { "none - pick a boss and press Set as farm target", "nenhum - escolha um chefe e clique em Definir como alvo de farm" },
    { "Drops from ", "Cai de " }, { " plan|r (you are level ", "|r - plano (você está no nível " }, 
    { "|r (Stamina + Spirit)  or  ", "|r (Vigor + Espírito)  ou  " }, { "|r (Strength + Spirit)", "|r (Força + Espírito)" },
    { "Today|r ", "Hoje|r " }, { " fights saved", " lutas salvas" }, { " in combat ", " em combate " }, { "|r healed", "|r curados" },
    { " fights match", " lutas combinam" }, { "No fights saved yet.", "Nenhuma luta salva ainda." },
    { "Fight something: each pull is saved when combat ends.", "Lute com algo: cada luta é salva quando o combate acaba." },
    { "Nothing matches", "Nada combina com" }, { "Clear the filter to see every fight.", "Limpe o filtro para ver todas as lutas." },
    { "Filter: enemy or zone", "Filtro: inimigo ou zona" }, { "Regen healed", "Cura da regen" }, { "Combat hp/s", "Hp/s em combate" },
    { "Combat time", "Tempo de combate" }, { "You at the pull", "Você no começo da luta" }, { "Ticks (every 2.02 s)", "Ticks (a cada 2,02 s)" },
    { "Healed per tick", "Curado por tick" }, { "Per minute", "Por minuto" }, { "Spirit buffs", "Buffs de Espírito" },
    { "Boss attempt:", "Tentativa no chefe:" }, { "Enemies (", "Inimigos (" },
    { "Target now (your pick):", "Alvo agora (sua escolha):" }, { "Target now:", "Alvo agora:" }, { "Next upgrade:", "Próxima melhoria:" },
    { "Spirit suffixes:", "Sufixos de Espírito:" }, { "Enchants:", "Encantamentos:" }, { "Spirit from gear:", "Espírito do equipamento:" },
    { "Total Spirit:", "Espírito total:" }, { "Combat regen:", "Regen em combate:" }, { " per minute", " por minuto" },
    { "on this slot at your level", "neste espaço no seu nível" },
    { "Your tries: ", "Suas tentativas: " }, { " solo|r, ", " solo|r, " }, { " died|r (last 5). They outweigh the estimate.", " mortes|r (últimas 5). Valem mais que a estimativa." },
    { "(for reference)", "(para referência)" }, { "Source: ", "Fonte: " }, { "group guide", "guia de grupo" },
    { "kill XP", "XP por abate" },
    { "level ", "nível " }, { "estimate", "estimativa" }, { "Soloable", "Dá para solar" }, { "Tight", "Apertado" }, { "Not yet", "Ainda não" },
    { "no tips yet", "sem dicas ainda" }, { " tips", " dicas" }, { " tip", " dica" }, { " videos", " vídeos" }, { " bosses", " chefes" },
    { "soloed", "solado" }, { "died", "morreu" },
    { "Spi", "Espírito" }, { "Sta", "Vigor" }, { "Int", "Intelecto" }, { "crit", "crítico" },
    { "armor", "armadura" }, { "Revered", "Reverenciado" },
}

-- (2.7.0) Buff category texts carry their own Portuguese in Data/Guide.lua
-- (labelPT, notePT, option fields 4 and 5); copy them in so every screen that
-- shows a category through TRM.Translate gets them.
do
    local cats = TRM.Guide and TRM.Guide.BuffCategories
    for _, c in ipairs(cats or {}) do
        if c.label and c.labelPT then EXACT[c.label] = EXACT[c.label] or c.labelPT end
        if c.note and c.notePT then EXACT[c.note] = EXACT[c.note] or c.notePT end
        for _, o in ipairs(c.options or {}) do
            if o[1] and o[5] then EXACT[o[1]] = EXACT[o[1]] or o[5] end
            if o[3] and o[4] then EXACT[o[3]] = EXACT[o[3]] or o[4] end
        end
    end
end

-- precompute escaped patterns. A one-word phrase ("estimate", "Tight") only
-- matches the whole word, so "estimated" or a longer name is left alone.
local PAT = {}
for i, p in ipairs(PHRASES) do
    local pat = p[1]:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
    -- a phrase that starts or ends with a letter only matches there as a
    -- whole word too (" tip" leaves " tipo" alone)
    if p[1]:find("^%a") then pat = "%f[%a]" .. pat end
    if p[1]:find("%a$") then pat = pat .. "%f[%A]" end
    PAT[i] = { pat, (p[2]:gsub("%%", "%%%%")), p[1] }
end

function TRM.Translate(text)
    if type(text) ~= "string" or text == "" or not (TRM.db and TRM.db.lang == "pt") then return text end
    local e = EXACT[text]
    if e then return e end
    for _, p in ipairs(PAT) do
        if text:find(p[3], 1, true) then text = text:gsub(p[1], p[2]) end
    end
    return text
end

TRM.loadedFiles = TRM.loadedFiles or {}
TRM.loadedFiles["Data/Locale.lua"] = true
