-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...

-- Portuguese for the Companion's tabs. Every text a tab shows through the
-- skin (Skin.Text, Skin.Button) passes through TRM.Translate when the EN/PT
-- switch is on PT:
--   EXACT    a whole text that matches exactly (single words live here, so an
--            item called "Cloak of Spirit" is never touched)
--   PHRASES  fragments of built texts ("Drops from %s"...), several words
--            long, replaced wherever they appear, in this order
-- Item, boss, talent and zone names stay as the game shows them.

local EXACT = {
    ["Home"] = "Inicio", ["Pulls"] = "Lutas", ["Buffs & Food"] = "Buffs e comida", ["Spirit Gear"] = "Equip. de Espirito",
    ["BiS Set"] = "Melhor conjunto", ["Auction House"] = "Leilao", ["Talents"] = "Talentos", ["Calculator"] = "Calculadora",
    ["Commands"] = "Comandos", ["Changelog"] = "Novidades", ["Easy upgrades"] = "Upgrades faceis",
    ["1H + Shield"] = "1 mao + escudo", ["Agility"] = "Agilidade", ["Strength"] = "Forca", ["Stamina"] = "Stamina",
    ["Spirit"] = "Espirito", ["All fights vs this enemy"] = "Todas as lutas contra este inimigo",
    ["All options:"] = "Todas as opcoes:", ["Auto (best)"] = "Auto (melhor)", ["Best for level"] = "Melhor do nivel",
    ["Best hp/s"] = "Melhor hp/s", ["Best per gold"] = "Melhor por ouro", ["Best upgrade per slot"] = "Melhor upgrade por slot",
    ["Best-in-slot set"] = "Melhor conjunto", ["Biggest upgrade"] = "Maior upgrade", ["By enemy"] = "Por inimigo",
    ["By zone"] = "Por zona", ["Cheapest"] = "Mais barato", ["Choose a dungeon on the left, then a boss."] = "Escolha uma dungeon na esquerda, depois um chefe.",
    ["Clear"] = "Limpar", ["Clear target"] = "Limpar alvo", ["Combat regen"] = "Regen em combate",
    ["Consumables"] = "Consumiveis", ["Current gear"] = "Equipamento atual", ["Deals"] = "Ofertas",
    ["Delete pull"] = "Apagar luta", ["Each fight"] = "Cada luta", ["Enemies and buffs"] = "Inimigos e buffs",
    ["Farm"] = "Farm", ["Find Spirit gear"] = "Achar equipamento de Espirito", ["Gear"] = "Equipamento",
    ["Getting there"] = "Como chegar", ["Hit cap"] = "Limite de acerto", ["How players beat it"] = "Como os jogadores vencem",
    ["Include raids"] = "Incluir raids", ["Longest"] = "Mais longas", ["Max price:"] = "Preco maximo:",
    ["Mine"] = "Os meus", ["Most healed"] = "Mais curou", ["No epics"] = "Sem epicos", ["No fight selected"] = "Nenhuma luta escolhida",
    ["No player tip for this boss yet."] = "Ainda nao ha dica de jogador para este chefe.", ["None"] = "Nenhum",
    ["Nothing found for this slot at your level yet."] = "Nada encontrado para este slot no seu nivel ainda.",
    ["Nothing found for this slot at level 60 yet."] = "Nada encontrado para este slot no nivel 60 ainda.",
    ["Level 60"] = "Nivel 60",
    ["Nothing missing on your numbers."] = "Nada falta nos seus numeros.", ["Objective"] = "Objetivo",
    ["Pick a boss"] = "Escolha um chefe", ["Pick a fight on the left."] = "Escolha uma luta na esquerda.",
    ["Recent"] = "Recentes", ["Reset swaps"] = "Desfazer trocas", ["Scan AH"] = "Escanear leilao",
    ["Set as farm target"] = "Definir como alvo de farm", ["Clear farm target"] = "Limpar alvo de farm",
    ["Show optional"] = "Mostrar opcionais", ["Show:"] = "Mostrar:", ["Sort:"] = "Ordenar:",
    ["Spirit / HP5 loot"] = "Loot de Espirito / HP5", ["The boss"] = "O chefe", ["The set, slot by slot"] = "O conjunto, slot por slot",
    ["Two-Hand"] = "Duas maos", ["Types..."] = "Tipos...", ["Up to +5 levels"] = "Ate +5 niveis", ["Watch"] = "Assistir",
    ["What you need"] = "O que voce precisa", ["Your tries"] = "Suas tentativas", ["Link"] = "Link",
    ["Hide above level"] = "Esconder acima do nivel", ["HP5 gear"] = "Equip. com HP5", ["Show hidden"] = "Mostrar escondidos",
    ["Raids"] = "Raids", ["Score"] = "Pontuacao", ["Level"] = "Nivel", ["BoE first"] = "BoE primeiro",
    ["no upgrade for sale"] = "nenhum upgrade a venda", ["Your wishlist is empty.\nClick the star on any item to add it."]
        = "Sua wishlist esta vazia.\nClique na estrela de qualquer item para adicionar.",
    ["Boss names and levels: DungeonJournal (Exehn). Grades are estimates until you fight a boss; then your real tries count."]
        = "Nomes e niveis dos chefes: DungeonJournal (Exehn). As notas sao estimativas ate voce lutar; depois valem suas tentativas.",
    ["Each boss gets a solo check from your own numbers. Set one as your farm target and the regen window shows what's still missing."]
        = "Cada chefe ganha uma checagem de solo com os seus numeros. Defina um como alvo de farm e a janela de regen mostra o que falta.",
    ["None yet. Fight it and it is logged here by itself with your real numbers: leaving the fight alive counts as a solo, dying as a loss."]
        = "Nenhuma ainda. Lute com ele e fica salvo aqui sozinho com seus numeros reais: sair vivo conta como solo, morrer como derrota.",
    ["Star items anywhere (click the star or right-click the row). Farm: the boss becomes your target. Map: the quest giver goes on your map."]
        = "Marque itens em qualquer lugar (clique na estrela ou com o direito na linha). Farm: o chefe vira seu alvo. Mapa: quem da a quest vai para o seu mapa.",
    ["Fury"] = "Fury", ["Prot"] = "Prot", ["Fury or Prot?"] = "Fury ou Prot?",
}

local PHRASES = {
    { "Farm target:", "Alvo de farm:" }, { "none - pick a boss and press Set as farm target", "nenhum - escolha um chefe e clique em Definir como alvo" },
    { "Drops from ", "Cai de " }, { " plan|r (you are level ", "|r - plano (voce esta no nivel " }, { "Last scan ", "Ultimo scan ha " }, { " items for sale", " itens a venda" },
    { "No scan yet: open the auction house and press Scan AH.", "Nenhum scan ainda: abra o leilao e clique em Escanear leilao." },
    { "auction house closed", "leilao fechado" }, { "Upgrades for sale: ", "Upgrades a venda: " },
    { "(loading ", "(carregando " }, { " items...)", " itens...)" }, { "BEST DEAL", "MELHOR OFERTA" }, { "most upgrade per gold", "mais upgrade por ouro" },
    { "under its usual price", "abaixo do preco de sempre" }, { "Click: find in AH", "Clique: achar no leilao" },
    { "gold|r  |cff9c9c9c(0 = no limit)", "ouro|r  |cff9c9c9c(0 = sem limite)" },
    { "Today|r ", "Hoje|r " }, { " fights saved", " lutas salvas" }, { " in combat ", " em combate " }, { "|r healed", "|r curado" },
    { " fights match", " lutas batem" }, { "No fights saved yet.", "Nenhuma luta salva ainda." },
    { "Fight something: each pull is saved when combat ends.", "Lute com algo: cada luta e salva quando o combate acaba." },
    { "Nothing matches", "Nada bate com" }, { "Clear the filter to see every fight.", "Limpe o filtro para ver todas as lutas." },
    { "Filter: enemy or zone", "Filtro: inimigo ou zona" }, { "Regen healed", "Regen curada" }, { "Combat hp/s", "Hp/s em combate" },
    { "Combat time", "Tempo de combate" }, { "You at the pull", "Voce no comeco da luta" }, { "Ticks (every 2.02 s)", "Ticks (a cada 2,02 s)" },
    { "Healed per tick", "Curado por tick" }, { "Per minute", "Por minuto" }, { "Spirit buffs", "Buffs de Espirito" },
    { "Boss attempt:", "Tentativa no chefe:" }, { "Enemies (", "Inimigos (" },
    { "Target now (your pick):", "Alvo agora (sua escolha):" }, { "Target now:", "Alvo agora:" }, { "Next upgrade:", "Proximo upgrade:" },
    { "Spirit suffixes:", "Sufixos de Espirito:" }, { "Enchants:", "Encantamentos:" }, { "Spirit from gear:", "Espirito do equipamento:" },
    { "Total Spirit:", "Espirito total:" }, { "Combat regen:", "Regen em combate:" }, { " per minute", " por minuto" },
    { "on this slot at your level", "neste slot no seu nivel" },
    { "Your tries: ", "Suas tentativas: " }, { " solo|r, ", " solo|r, " }, { " died|r (last 5). They outweigh the estimate.", " mortes|r (ultimas 5). Valem mais que a estimativa." },
    { "(for reference)", "(para referencia)" }, { "Source: ", "Fonte: " }, { "group guide", "guia de grupo" },
    { "level ", "nivel " }, { "estimate", "estimativa" }, { "Soloable", "Da para solar" }, { "Tight", "Apertado" }, { "Not yet", "Ainda nao" },
    { "no tips yet", "sem dicas ainda" }, { " tips", " dicas" }, { " tip", " dica" }, { " videos", " videos" }, { " bosses", " chefes" },
    { "soloed", "solado" }, { "died", "morreu" },
}

-- precompute escaped patterns. A one-word phrase ("estimate", "Tight") only
-- matches the whole word, so "estimated" or a longer name is left alone.
local PAT = {}
for i, p in ipairs(PHRASES) do
    local pat = p[1]:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1")
    if p[1]:find("^%a+$") then pat = "%f[%a]" .. pat .. "%f[%A]" end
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
