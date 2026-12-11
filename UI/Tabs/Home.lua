-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local Skin = TRM.Skin
local BK = TRM.BookUI

-------------------------------------------------------------------------------
-- Home: the live regen panel, the farm target, "Your goal to solo" (what to
-- aim for, in sentences), "Swap these items" (the biggest upgrades over what
-- you wear), "What your fights say" / "Getting started" (a checklist that
-- ticks itself as you use the add-on), and the add-on's memory.
--
-- (2.6.0) Every section is always shown. Under the page header the content
-- sits on a scroll child: when the columns are taller than the page, the
-- mouse wheel scrolls it (shift: a whole page) and a thin marker on the right
-- edge shows where you are (the Options.lua approach). The Krol'dok card left
-- Home: its build / refresh live below as BK.BuildKroldokCard /
-- BK.RefreshKroldokCard, for the Tips area.
--
-- Arithmetic at the smallest page, 834 x 584:
--   header 28 + GAP 8: the scroll area from y -36, 834 x 548
--   Columns { 348, "*" } gap 12 on 834 - 6 (GUTTER: the scroll marker's
--   lane): left x 0 w 348, right x 360 w 468; both stack from y 0, GAP apart
--   left   "Your regen, live"  band 28 + HUD body 296 + PAD 12 = 336
--            (UI/HUD.lua LayoutRegenBody: card 124 + 8, This fight 23 + 24 + 3,
--            Spirit & today 23 + 38 + 3, Buffs 23 + 24 + 3 = 296; width 324 inside)
--          "Target farm"       548 - 336 - 8 = 204 (content 164: name 16 + 4,
--            3 lines x 16, buttons 22 at the foot)      -> left = 548: no scroll
--   right  "Your goal to solo" 28 + rows + 12; a row = max(text, 20) + 6;
--            text 444 - icon 20 - button (<= 130) - 8 ~ 290-316 px wide, 1-3
--            lines of 11 px text; 4-7 rows -> ~180-330
--          "Swap these items"  28 + n x 40 + (n - 1) x 4 + 12; n <= 5 -> 256
--            (empty: 28 + the empty state + 16 + 12 ~ 140)
--          "What your fights say" | "Getting started"
--            steps 5 x 40 + 4 x 4 = 216 -> 256; insights up to 5 x 52 + 4 x 4
--            = 276 -> 316 (more rows scroll inside the list; at its ends the
--            wheel goes on to the page)
--          "Add-on memory"     72 = 28 + 2 lines x 16 + 12
--          worst case ~330 + 8 + 256 + 8 + 316 + 8 + 72 = 998: ~450 to scroll
--   Band widths (right column 468 - 24 = 444), PT, the longest case:
--     goal:   icon 22 + title ~130
--     swaps:  icon 22 + title ~120 + 16 + note ~100 + 8 + [Ver todas] ~74 = 340
--     right:  icon 22 + title ~150 + 16 + note + 8 + [Sugestões | Passos 3/5] ~158
--     memory: icon 22 + title ~110 + [Otimizar agora] ~100 + 4 + [Modo leve] ~74 = 310
-- A bigger window only adds room: the right column widens, the scroll area
-- grows and the marker goes away once everything fits.
-------------------------------------------------------------------------------
local LEFT_W = 348          -- the regen body keeps its width (324 inside)
local BODY_W = 316          -- the body's own fitting width (buff icons)
local GUTTER = 6            -- right lane for the scroll marker (2 px + air)
local VERDICT_H = 18        -- the Krol'dok verdict line
local SET_ROW = 22          -- one Krol'dok row: icon 18 + 4
local MEM_H = Skin.SECTION_HEAD + 2 * Skin.LINE_H + Skin.PAD     -- 72
local VIEW_H = 548          -- the scroll area at the smallest page (584 - 36)
local FARM_MIN = 138        -- the farm card's least height (40 + 98 of content)
local GOAL_GAP = 6          -- between two goal sentences
local GOAL_MAX = 8          -- goal rows made at most (target 3, near 3, guide 1)
local SWAP_MAX = 5          -- swap rows shown
local SWAP_ROW = 40         -- one swap row (Skin.ItemRow), 4 apart
local INS_MAX = 5           -- insight rows before the list scrolls inside
local INS_ROW = 52          -- one insight row, 4 apart (Skin.List)
local STEP_ROW = 40         -- one step row, 4 apart
local REDO = 5              -- the goal and swap data are worked out at most every 5 s

local GOOD_RGB = { 0.435, 0.863, 0.549 }    -- the canon green (6fdc8c)
local BAD_RGB = { 1, 0.478, 0.416 }         -- the canon red (ff7a6a)
local GOOD, BAD = "|cff7fd99a", "|cffe8a080"  -- have / missing in text (as the farm card)

local function Visited(key)
    return TRM.char.visited and TRM.char.visited[key]
end

local STEPS = {
    { icon = "Interface\\Icons\\Ability_Warrior_BattleShout", title = "Fight something", tab = "pulls",
      text = "Your regen in each fight is counted and saved in Pulls.",
      titlePt = "Lute com algo", textPt = "Sua regen em cada luta é contada e salva em Lutas.",
      done = function() return #(TRM.char.pulls or {}) > 0 end },
    { icon = "Interface\\Icons\\Spell_Nature_Regeneration", title = "Get your Spirit buffs", tab = "buffs",
      text = "See which Spirit buffs and foods you're missing.",
      titlePt = "Pegue seus buffs de Espírito", textPt = "Veja quais buffs e comidas de Espírito estão faltando.",
      done = function() return Visited("buffs") end },
    { icon = "Interface\\Icons\\INV_Chest_Plate06", title = "Check your gear", tab = "gear",
      text = "Gear finder: the best Spirit, HP5 and tank item for each slot at your level.",
      titlePt = "Confira seu equipamento", textPt = "Achar equipamento: o melhor item de Espírito, HP5 e tanque para cada espaço no seu nível.",
      done = function() return Visited("gear") end },
    { icon = "Interface\\Icons\\INV_Misc_Map_01", title = "Pick a solo target", tab = "farm",
      text = "Pick a boss: the regen window shows what's missing to solo it.",
      titlePt = "Escolha um alvo de solo", textPt = "Escolha um chefe: a janela de regen mostra o que falta para solar.",
      done = function() return TRM.Dungeon ~= nil and TRM.Dungeon:Target() ~= nil end },
    { icon = "Interface\\Icons\\INV_Misc_Note_01", title = "Start a wishlist", tab = "wishlist",
      text = "Star any item, then Farm it from the Wishlist.",
      titlePt = "Comece uma lista de desejos", textPt = "Marque qualquer item com a estrela e depois clique em Farmar na Lista de desejos.",
      done = function() return TRM.Wish ~= nil and TRM.Wish:Count() > 0 end },
}

function TRM:StepsDone()
    local n = 0
    for _, s in ipairs(STEPS) do
        if s.done() then n = n + 1 end
    end
    return n, #STEPS
end

-- Words on Home, English by default and Portuguese with the EN/PT switch.
local HOME_TEXT = {
    en = {
        live = "Your regen, live", popOut = "Floating window", popTip = "Show or hide the small regen window you keep on screen while you play",
        opt = "Add-on memory", optText = "Frees memory and trims old saved data (enemy names beyond 5 per saved fight are removed). Your pulls, wishlist, boss tries and settings stay.",   -- (1.9.4)
        optBtn = "Optimize now", light = "Light mode", lightTip = "Out of combat the regen panels refresh once a second instead of four times. Combat stays live.",
        using = "Using %s", lastRun = "last run %s", never = "never run",
        start = "Getting started", allDone = "All done - you know your way around.", progress = "%d of %d done",
        insights = "What your fights say", needMore = "Fight %d more time(s): suggestions start after %d saved fights.",
        noInsight = "Nothing to fix right now: your fights look good.", insightNote = "From your last %d fights. Regen is estimated from Spirit; deaths, buffs and boss tries are real.",
    },
    pt = {
        live = "Sua regen, ao vivo", popOut = "Janela flutuante", popTip = "Mostra ou esconde a janelinha de regen que fica na tela enquanto você joga",
        opt = "Memória do addon", optText = "Libera memória e limpa dados antigos salvos (nomes de inimigos além de 5 por luta salva são apagados). Suas lutas, lista de desejos, tentativas nos chefes e opções ficam.",   -- (1.9.4)
        optBtn = "Otimizar agora", light = "Modo leve", lightTip = "Fora de combate os painéis de regen atualizam uma vez por segundo em vez de quatro. Em combate continua ao vivo.",
        using = "Usando %s", lastRun = "última vez: %s", never = "nunca rodou",
        start = "Primeiros passos", allDone = "Tudo feito - você já conhece o addon.", progress = "%d de %d feitos",
        insights = "O que suas lutas dizem", needMore = "Lute mais %d vez(es): as sugestões aparecem depois de %d lutas salvas.",
        noInsight = "Nada para corrigir agora: suas lutas estão boas.", insightNote = "Das suas últimas %d lutas. A regen é estimada pelo Espírito; mortes, buffs e tentativas nos chefes são reais.",
    },
}
local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

-- (2.6.0) an icon in front of a section title (the cards had icons before the 2.5.0 layout)
local function SectionIcon(s, tex)
    if not (s and s.title and tex) then return end
    local _, rel, rp, x, y = s.title:GetPoint(1)
    local ic = s:CreateTexture(nil, "ARTWORK")
    ic:SetSize(16, 16)
    ic:SetPoint("LEFT", rel or s, rp or "TOPLEFT", x or Skin.PAD, y or 0)
    ic:SetTexture(tex)
    if type(tex) == "string" and tex:find("Icons", 1, true) then ic:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    s.title:ClearAllPoints()
    s.title:SetPoint("LEFT", ic, "RIGHT", 6, 0)
    s.titleIcon = ic
end

-- a texture path or file id: game icons are cropped, interface art is not
local function SetIconTex(tex, icon)
    tex:SetTexture(icon)
    if type(icon) ~= "string" or icon:find("Icons", 1, true) then
        tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    else
        tex:SetTexCoord(0, 1, 0, 1)
    end
end

local function HL(key)
    local lang = (TRM.db and TRM.db.lang) or "en"
    return (HOME_TEXT[lang] and HOME_TEXT[lang][key]) or HOME_TEXT.en[key] or key
end

-- A tooltip that follows the EN/PT switch (Skin.Button's own tip is fixed
-- when the button is made). text: an English string with pt, or a function.
local function Tip(frame, text, pt)
    frame:HookScript("OnEnter", function(self)
        local t
        if type(text) == "function" then t = text() else t = L2(text, pt) end
        if not t or t == "" then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(t, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
end

-- One line of text that may be cut: hover reads it all.
local function Line(parent, role, y)
    local fs = Skin.RoleText(parent, role)
    fs:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, y)
    fs:SetPoint("RIGHT", parent, "RIGHT", 0, 0)
    fs:SetWordWrap(false)
    Skin.HoverText(fs)
    return fs
end

-- a theme colour as a text colour code
local function Hex(c)
    if not c then return "|cffffffff" end
    return string.format("|cff%02x%02x%02x", math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5))
end

-- "What your fights say" or "Getting started": the player's choice, else
-- Getting started until every step is done.
local function RightView()
    local v = TRM.char.homeRight
    if v == "insights" or v == "start" then return v end
    local n, total = TRM:StepsDone()
    return n >= total and "insights" or "start"
end

-------------------------------------------------------------------------------
-- (2.6.0) for the Tips area: "Krol'dok set or more Spirit?", self-contained.
-- It is no longer on Home (user: it belongs in a future Tips area as an
-- extra). A page builds it with BK.BuildKroldokCard(parent), places it, and
-- calls BK.RefreshKroldokCard(card) on refresh; the card sets its own height
-- (folded: the band only). Its fold choice stays in TRM.char.homeFold.set.
-------------------------------------------------------------------------------
local function BuildKroldokCard(parent)
    local sc = Skin.Section(parent, "Krol'dok set or more Spirit?", "Conjunto de Krol'dok ou mais Espírito?")
    SectionIcon(sc, "Interface\\Icons\\INV_Chest_Plate06")
    sc:SetHeight(Skin.SECTION_HEAD)
    -- (1.8.6) the card starts folded while you wear none of it; your own
    -- choice wins (TRM.char.homeFold.set)
    function sc.Folded()
        local v = TRM.char.homeFold and TRM.char.homeFold.set
        if v ~= nil then return v end
        return not ((sc.setWorn or 0) > 0)
    end
    sc.fold = Skin.Button(sc, "Show", 60, Skin.ROW_S, function()
        TRM.char.homeFold = TRM.char.homeFold or {}
        TRM.char.homeFold.set = not sc.Folded()
        TRM:RefreshBook()
    end)
    Tip(sc.fold, "Open or fold this card (it starts folded while you wear no Krol'dok piece)",
        "Abre ou recolhe este cartão (ele começa recolhido enquanto você não usa peça de Krol'dok)")
    sc:AddAction(sc.fold)
    local c = sc.content
    sc.verdict = Line(c, "body", 0)
    sc.rows = {}
    local icons = { "Interface\\Icons\\INV_Chest_Plate06", "Interface\\Icons\\Spell_Holy_Heal02",
        "Interface\\Icons\\Spell_Holy_WordFortitude", "Interface\\Icons\\Spell_Holy_DivineSpirit",
        "Interface\\Icons\\INV_Helmet_03" }
    for i = 1, 5 do
        local ic = c:CreateTexture(nil, "ARTWORK")
        ic:SetSize(18, 18)
        ic:SetTexture(icons[i])
        ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        local t = Skin.RoleText(c, "small")
        t:SetPoint("LEFT", ic, "RIGHT", Skin.GAP, 0)
        t:SetPoint("RIGHT", c, "RIGHT", 0, 0)
        t:SetWordWrap(false)
        Skin.HoverText(t)       -- a long line is cut: mouse over reads it all
        t.icon = ic
        sc.rows[i] = t
    end
    -- (2.1.0) a row with nothing to say (no heal-on-block numbers yet) left an
    -- icon with no text: hide it and move the rows below up. Returns the rows shown.
    function sc.Reflow()
        local n = 0
        for _, row in ipairs(sc.rows) do
            local has = (row:GetText() or "") ~= ""
            row.icon:SetShown(has)
            row:SetShown(has)
            if has then
                row.icon:ClearAllPoints()
                row.icon:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -VERDICT_H - n * SET_ROW - 2)
                n = n + 1
            end
        end
        return n
    end
    sc.foot = Skin.RoleText(c, "hint")
    sc.foot:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", 0, 0)
    sc.foot:SetPoint("RIGHT", c, "RIGHT", 0, 0)
    sc.foot:SetWordWrap(false)
    Skin.HoverText(sc.foot)
    return sc
end

-- Krol'dok set or more Spirit? (Smart:SetSummary; nothing guessed without your numbers)
local function RefreshKroldokCard(sc)
    if not sc then return end
    sc:SetTitle("Krol'dok set or more Spirit?", "Conjunto de Krol'dok ou mais Espírito?")
    -- (2.6.0) the card's icon: a real Krol'dok piece (yours, wishlisted or known)
    if sc.titleIcon and not sc.realIcon and TRM.Smart and TRM.Smart.KnownSetLink then
        local okL, link = pcall(TRM.Smart.KnownSetLink, TRM.Smart, "Krol'dok Battlegear")
        local tex = okL and link and select(10, TRM.API.GetItemInfo(link))
        if tex then sc.titleIcon:SetTexture(tex) sc.realIcon = true end
    end
    local ok, sum = pcall(TRM.Smart.SetSummary, TRM.Smart, "Krol'dok Battlegear")
    local n = 0
    if ok and sum then
        sc.setWorn = sum.worn
        local A = TRM.Smart:Assumptions()
        if sum.net then
            local win = sum.net > 0
            sc.verdict:SetText(string.format(L2("With your damage (%.0f/s): %s by %.1f hp/s", "Com o seu dano (%.0f/s): %s por %.1f hp/s"),
                sum.phys, win and L2("|cff7fd99athe set wins|r", "|cff7fd99ao conjunto ganha|r") or L2("|cff7fd99aSpirit wins|r", "|cff7fd99ao Espírito ganha|r"),
                math.abs(sum.net)))
        else
            -- no verdict without your numbers: nothing guessed
            sc.verdict:SetText(sum.phys and L2("Your damage is measured: look at a Krol'dok piece's tooltip for the verdict",
                    "Seu dano já foi medido: veja a descrição de uma peça de Krol'dok para o veredito")
                or L2("Needs your numbers: fight 3-5 times with a shield", "Precisa dos seus números: lute de 3 a 5 vezes de escudo"))
        end
        sc.rows[1]:SetText(string.format(L2("Armor %+d (%s)%s", "Armadura %+d (%s)%s"), sum.armor,
            sum.fromPieces > 0 and L2("pieces + 2-piece bonus", "peças + bônus de 2 peças") or L2("+100 at 2 pieces", "+100 com 2 peças"),
            sum.armorPct and string.format(L2("  ->  about %.0f%% less physical damage", "  ->  cerca de %.0f%% menos dano físico"), sum.armorPct) or ""))
        sc.rows[2]:SetText("")      -- (2.1.0) set again below only when there is something to say
        sc.rows[3]:SetText("")
        if sum.heal and sum.heal.measured and sum.heal.est then
            -- (2.5.6) counted heals x the tooltip's average (this client hides the amount)
            sc.rows[2]:SetText(string.format(L2("Heal on block (%d pieces): |cff7ba884~%+.1f hp/s|r - %d heals counted in your fights (~18 each)",
                "Cura ao bloquear (%d peças): |cff7ba884~%+.1f hp/s|r - %d curas contadas nas suas lutas (~18 cada)"), sum.heal.n, sum.heal.measured, sum.heal.procs))
        elseif sum.heal and sum.heal.measured then
            sc.rows[2]:SetText(string.format(L2("Heal on block (%d pieces): |cff7ba884measured %+.2f hp/s|r from %d procs in your fights",
                "Cura ao bloquear (%d peças): |cff7ba884medido %+.2f hp/s|r em %d procs nas suas lutas"), sum.heal.n, sum.heal.measured, sum.heal.procs))
        elseif sum.heal then
            sc.rows[2]:SetText(string.format(L2("Heal on block (%d pieces): 14-22, x2 in Strongholds and cities%s", "Cura ao bloquear (%d peças): 14-22, x2 em Strongholds e cidades%s"),
                sum.heal.n, sum.heal.hps and string.format(L2("  ->  ~%+.1f hp/s (your chance: %d%%)", "  ->  ~%+.1f hp/s (sua chance: %d%%)"), sum.heal.hps, A.procChance * 100)
                    or (sum.heal.bps and string.format(L2("  ->  you block %.2f/s; proc chance not published", "  ->  você bloqueia %.2f/s; chance do proc não publicada"), sum.heal.bps))
                    or L2("  ->  fight with a shield so I can count your blocks", "  ->  lute de escudo para eu contar seus bloqueios")))
        end
        if sum.staHP then
            sc.rows[3]:SetText(string.format(L2("Stamina stacks (%d pieces): up to |cff7fd99a+%d HP|r in long fights", "Vigor que acumula (%d peças): até |cff7fd99a+%d de vida|r em lutas longas"),
                sum.staN, sum.staHP))
        end
        local perSpi = TRM.Smart:SpiritHPS(1, 0)
        if sum.dSpi then
            -- (2.4.1) the HP5 change is in the regen too: "Spirit +0 -> -2.4 hp/s" read as wrong
            local regen = sum.regen or 0
            sc.rows[4]:SetText(string.format(L2("Spirit %+d, HP5 %+d  ->  %+.1f hp/s regen in combat%s", "Espírito %+d, HP5 %+d  ->  %+.1f hp/s de regen em combate%s"),
                sum.dSpi, sum.dHp5 or 0, regen, regen < 0 and L2(", slower rest between pulls", ", descanso mais lento entre lutas") or ""))
        else
            sc.rows[4]:SetText(string.format(L2("Each Spirit you give up: -%.2f hp/s in combat, and slower rest between pulls", "Cada ponto de Espírito que você perde: -%.2f hp/s em combate, e descanso mais lento entre lutas"),
                perSpi))
        end
        -- (2.5.2) no real player is named in the add-on: the old reference row is gone
        sc.rows[5]:SetText("")
        sc.foot:SetText(string.format(L2("You wear %d/%d", "Você usa %d/%d"), sum.worn, sum.total) .. "   |cff7e7c77/|r   "
            .. (sum.phys and string.format(L2("from your last %d fights: %.1f physical damage/s taken", "das suas últimas %d lutas: %.1f de dano físico/s recebido"), sum.measured, sum.phys)
                or L2("fight 3-5 times (with a shield) for your exact numbers", "lute de 3 a 5 vezes (de escudo) para ter os seus números exatos")))
        n = sc.Reflow()
    else
        -- the summary failed (no data on this client): say so, nothing guessed
        sc.verdict:SetText(L2("No set data on this character yet.", "Sem dados do conjunto neste personagem ainda."))
        for _, row in ipairs(sc.rows) do row:SetText("") end
        sc.foot:SetText("")
        n = sc.Reflow()
    end
    local folded = sc.Folded()
    sc.fold:SetText(folded and L2("Show", "Mostrar") or L2("Hide", "Esconder"))
    sc.content:SetShown(not folded)
    -- folded: the band still says how much of the set you wear
    sc:SetNote((folded and ok and sum) and string.format(L2("You wear %d/%d", "Você usa %d/%d"), sum.worn, sum.total) or "")
    if folded then
        sc:SetHeight(Skin.SECTION_HEAD)
    else
        sc:SetHeight(Skin.SECTION_HEAD + VERDICT_H + n * SET_ROW + Skin.LINE_H + Skin.PAD)
    end
end

BK.BuildKroldokCard = BuildKroldokCard
BK.RefreshKroldokCard = RefreshKroldokCard

-------------------------------------------------------------------------------
-- Build
-------------------------------------------------------------------------------
local function BuildFarmCard(page, parent)
    local fc = Skin.Section(parent, "Target farm", "Alvo de farm")
    SectionIcon(fc, "Interface\\Icons\\INV_Misc_Map_01")
    fc.clear = Skin.Button(fc, "Clear", 60, Skin.ROW_S, function() TRM.Dungeon:SetTarget(nil) end)
    Tip(fc.clear, "Clear the farm target", "Limpar o alvo de farm")
    fc:AddAction(fc.clear)

    -- with a target: icon + name + grade, three lines, two buttons at the foot
    local b = CreateFrame("Frame", nil, fc.content)
    b:SetAllPoints(fc.content)
    fc.body = b
    fc.icon = b:CreateTexture(nil, "ARTWORK")
    fc.icon:SetSize(14, 14)
    fc.icon:SetPoint("TOPLEFT", b, "TOPLEFT", 0, -1)
    fc.grade = Skin.RoleText(b, "small", "RIGHT")
    fc.grade:SetPoint("TOPRIGHT", b, "TOPRIGHT", 0, -2)
    fc.grade:SetWordWrap(false)
    fc.name = Skin.RoleText(b, "body")
    fc.name:SetPoint("LEFT", fc.icon, "RIGHT", 6, 0)
    -- (2.3.1) the name stops where the grade starts (they overlapped in PT)
    fc.name:SetPoint("RIGHT", fc.grade, "LEFT", -Skin.GAP, 0)
    fc.name:SetWordWrap(false)
    Skin.HoverText(fc.name)
    fc.lines = {}
    for i = 1, 3 do
        -- (2.1.0) a cut line reads in full on mouse over
        fc.lines[i] = Line(b, "small", -(Skin.LINE_H + Skin.GAP_S) - (i - 1) * Skin.LINE_H)
    end
    -- (2.1.0) Open goes to the Target farm tab (boss page, loot, session, queue)
    fc.open = Skin.Button(b, "Open", 70, Skin.ROW, function() TRM:OpenBook("farm", true) end)
    Tip(fc.open, "The Target farm tab: boss page, loot, session and queue", "A aba Alvo de farm: página do chefe, saque, sessão e fila")
    fc.open:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 0)
    fc.easy = Skin.Button(b, "Easy upgrades", 116, Skin.ROW, function() TRM:OpenBook("upgrades", true) end)
    Tip(fc.easy, "Quest rewards (guaranteed) and boss drops near your level that beat what you wear",
        "Recompensas de missão (garantidas) e drops de chefes perto do seu nível que superam o que você usa")
    fc.easy:SetPoint("LEFT", fc.open, "RIGHT", Skin.GAP, 0)

    -- no target: what goes here and how to get it; Home's one primary action
    fc.empty = Skin.EmptyState(fc.content, nil, nil, {
        { "Pick a boss", "Escolher um chefe", function() TRM:OpenBook("dungeons", true) end,
          "Dungeons: pick a boss and press Set as farm target", "Masmorras: escolha um chefe e clique em Definir como alvo de farm", primary = true },
        { "Wishlist", "Lista de desejos", function() TRM:OpenBook("wishlist", true) end,
          "Press Farm on a wishlist item: its boss becomes the target", "Clique em Farmar num item da lista: o chefe dele vira o alvo" },
    })
    if fc.empty.SetIcon and TRM.Dungeon and TRM.Dungeon.MAP_ICON then fc.empty:SetIcon(TRM.Dungeon.MAP_ICON) end   -- (2.6.1)
    fc.empty:Hide()
    return fc
end

-- (2.6.0) "Your goal to solo": short sentences, each with an icon and, where
-- it helps, a small button on its right. Rows are made on demand (GOAL_MAX).
local function GoalRow(page, i)
    local g = page.goal
    local r = g.rows[i]
    if r then return r end
    r = CreateFrame("Frame", nil, g.content)
    r:SetHeight(20)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(14, 14)
    r.icon:SetPoint("TOPLEFT", r, "TOPLEFT", 0, -2)
    r.btn = Skin.Button(r, "", 80, Skin.ROW_S, function(btn) if btn.fn then btn.fn() end end)
    r.btn:SetPoint("TOPRIGHT", r, "TOPRIGHT", 0, 0)
    Tip(r.btn, function() return r.btn.tip and L2(r.btn.tip[1], r.btn.tip[2]) or nil end)
    r.text = Skin.RoleText(r, "small")
    r.text:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 6, -1)
    r.text:SetJustifyV("TOP")
    r.text:SetWordWrap(true)
    g.rows[i] = r
    return r
end

local function BuildGoal(page, parent)
    local g = Skin.Section(parent, "Your goal to solo", "Sua meta para solar")
    SectionIcon(g, "Interface\\Icons\\Ability_Warrior_BattleShout")
    g.rows = {}
    g:SetHeight(Skin.SECTION_HEAD + 20 + Skin.PAD)
    page.goal = g
    return g
end

-- (2.6.0) "Swap these items": the biggest gains of Easy upgrades, one row each
local function BuildSwaps(page, parent)
    local sw = Skin.Section(parent, "Swap these items", "Troque estes itens")
    SectionIcon(sw, "Interface\\Icons\\INV_Chest_Plate06")
    sw.all = Skin.Button(sw, "See all", 60, Skin.ROW_S, function() TRM:OpenBook("upgrades", true) end)
    Tip(sw.all, "Easy upgrades: every item near your level that beats what you wear, by slot or by source",
        "Melhorias fáceis: todo item perto do seu nível que supera o que você usa, por espaço ou por fonte")
    sw:AddAction(sw.all)
    -- the note ("5 of 23"): hover reads how the rows work
    sw.noteHover:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L2("The biggest gains over what you wear, from Easy upgrades (same items, same score).",
            "Os maiores ganhos sobre o que você usa, das Melhorias fáceis (mesmos itens, mesma pontuação)."), 1, 1, 1, 1, true)
        Skin.AddClickHint(GameTooltip, "Shift-click: link  -  Ctrl-click: try on  -  Right-click: wishlist",
            "Shift + clique: link  -  Ctrl + clique: provar  -  Botão direito: lista de desejos")
        GameTooltip:Show()
    end)
    -- the row's right side: [gain 96] 8 [button 64] 8 (as Easy upgrades)
    local GO_W, GAIN_W = 64, 96
    local GAIN_R = 8 + GO_W + 8
    sw.rows = {}
    for i = 1, SWAP_MAX do
        local r = Skin.ItemRow(sw.content, SWAP_ROW)
        r:SetPoint("TOPLEFT", sw.content, "TOPLEFT", 0, -(i - 1) * (SWAP_ROW + Skin.GAP_S))
        r:SetPoint("RIGHT", sw.content, "RIGHT", 0, 0)
        r.go = Skin.Button(r.fg, "", GO_W, Skin.ROW_S, function(btn)
            local e = btn.e
            if not e then return end
            if e.boss and TRM.Wish then TRM.Wish:Farm(e.it.id)
            elseif e.quest then TRM.Quest:ShowOnMap(e.quest)
            elseif e.rep then TRM.Rep.ShowVendor(e.rep) end
        end)
        r.go:SetPoint("RIGHT", r, "RIGHT", -8, 0)
        r.go:HookScript("OnEnter", function(btn)
            local e = btn.e
            if not e then return end
            GameTooltip:SetOwner(btn, "ANCHOR_TOP")
            GameTooltip:SetText(e.boss and L2("Farm it: its boss becomes your farm target", "Farmar: o chefe dele vira o seu alvo de farm")
                or e.quest and L2("Open the quest's zone on your map", "Abrir no mapa a zona da missão")
                or L2("Open the quartermaster's zone on your map", "Abrir no mapa a zona do vendedor da facção"), 1, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        r.go:HookScript("OnLeave", GameTooltip_Hide)
        r.right:ClearAllPoints()
        r.right:SetPoint("TOPRIGHT", r, "TOPRIGHT", -GAIN_R, -6)
        r.right:SetWidth(GAIN_W)
        r.right:SetWordWrap(false)
        r.right2:ClearAllPoints()
        r.right2:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -GAIN_R, 6)
        r.right2:SetWidth(GAIN_W)
        r.right2:SetWordWrap(false)
        r:SetScript("OnEnter", function(self)
            local e = self.e
            if not (e and e.it.link) then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetHyperlink(e.it.link)
            GameTooltip:AddLine(" ")
            if self.where then GameTooltip:AddLine(self.where, 0.86, 0.79, 0.63, true) end
            GameTooltip:AddLine(string.format(L2("+%.0f score over what you wear (%s)", "+%.0f pontos sobre o que você usa (%s)"), e.gain,
                -- (2.8.0) the score in use, of the three (Regen / Spirit + Tank / Tank)
                string.format(L2("%s score", "pontuação %s"), TRM:ScoreModeLabel())), GOOD_RGB[1], GOOD_RGB[2], GOOD_RGB[3], true)
            if e.dHps then
                GameTooltip:AddLine(string.format(L2("Spirit %+d, HP5 %+d  ->  %+.1f hp/s in combat", "Espírito %+d, HP5 %+d  ->  %+.1f hp/s em combate"),
                    e.dSpi or 0, e.dHp5 or 0, e.dHps), 0.86, 0.79, 0.63, true)
            end
            Skin.AddClickHint(GameTooltip, "Shift-click: link  -  Ctrl-click: try on  -  Right-click: wishlist",
                "Shift + clique: link  -  Ctrl + clique: provar  -  Botão direito: lista de desejos")
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", GameTooltip_Hide)
        r:SetScript("OnClick", function(self)
            local link = self.e and self.e.it.link
            if link and IsModifiedClick("CHATLINK") and ChatEdit_InsertLink then
                ChatEdit_InsertLink(link)
            elseif link and IsModifiedClick("DRESSUP") and DressUpItemLink then
                DressUpItemLink(link)
            end
        end)
        r:Hide()
        sw.rows[i] = r
    end
    sw.empty = Skin.EmptyState(sw.content, nil, nil, {
        { "Easy upgrades", "Melhorias fáceis", function() TRM:OpenBook("upgrades", true) end,
          "Every item near your level that beats what you wear (raise the level range there)",
          "Todo item perto do seu nível que supera o que você usa (aumente a faixa de níveis lá)" },
    })
    sw.empty:Hide()
    page.swaps = sw
    return sw
end

local function BuildMemory(page, parent)
    local mem = Skin.Section(parent, "Add-on memory", "Memória do addon")
    SectionIcon(mem, Skin.LOGO)
    mem:SetHeight(MEM_H)
    -- right to left: [Optimize now] [Light mode]
    mem.light = Skin.Button(mem, HL("light"), 80, Skin.ROW_S, function()
        TRM:SetLightMode(not TRM.db.lightMode)
        TRM:RefreshBook()
    end)
    Tip(mem.light, function() return HL("lightTip") end)
    mem:AddAction(mem.light)
    mem.go = Skin.Button(mem, HL("optBtn"), 100, Skin.ROW_S, function()
        page.optResult = TRM:Optimize()
        TRM:RefreshBook()
    end)
    Tip(mem.go, function() return HL("optText") end)
    mem:AddAction(mem.go)
    -- the memory line, then what the last click did (or what the button does)
    mem.line = Line(mem.content, "meta", 0)
    mem.result = Line(mem.content, "small", -Skin.LINE_H)
    return mem
end

local function BuildRight(page, parent)
    local ins = Skin.Section(parent, "What your fights say", "O que suas lutas dizem")
    SectionIcon(ins, "Interface\\Icons\\INV_Misc_Note_01")
    ins.seg = Skin.Segmented(ins, { { "insights", "Insights" }, { "start", "Steps" } }, 70, function(k)
        TRM.char.homeRight = k
        TRM:RefreshBook()
    end)
    ins:AddAction(ins.seg)
    -- the note is short ("1-4 of 7  /  last 20 fights"): hover reads the whole sentence
    ins.noteHover:SetScript("OnEnter", function(self)
        local t = page.insNoteFull or ins.note:GetText()
        if not t or t == "" then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(t, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)

    local TONE = { warn = BAD_RGB, tip = Skin.BEIGE, good = GOOD_RGB }
    page.insights = Skin.List(ins.content, INS_ROW, 4, function(parent_)
        local r = CreateFrame("Frame", nil, parent_, Skin.TEMPLATE)
        r:SetHeight(INS_ROW)
        if r.SetBackdrop then
            Skin.Rounded(r, 6)
            r:SetBackdropColor(Skin.IRON_2[1], Skin.IRON_2[2], Skin.IRON_2[3], 0.97)
            r:SetBackdropBorderColor(Skin.ROW_EDGE2[1], Skin.ROW_EDGE2[2], Skin.ROW_EDGE2[3], 1)
        end
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(30, 30)
        r.icon:SetPoint("LEFT", 10, 0)
        r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        r.edge = Skin.Fill(r, 0, 0, 0, 1, "BORDER")
        r.edge:SetPoint("TOPLEFT", r.icon, "TOPLEFT", -1, 1)
        r.edge:SetPoint("BOTTOMRIGHT", r.icon, "BOTTOMRIGHT", 1, -1)
        r.go = Skin.Button(r, "", 74, Skin.ROW_S, function(btn) if btn.fn then btn.fn() end end)
        r.go:SetPoint("RIGHT", -10, 0)
        r.title = Skin.RoleText(r, "body")
        r.title:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 10, 4)
        r.title:SetPoint("RIGHT", r.go, "LEFT", -10, 0)
        r.title:SetWordWrap(false)
        r.text = Skin.RoleText(r, "small")
        r.text:SetPoint("TOPLEFT", r.title, "BOTTOMLEFT", 0, -Skin.GAP_S)
        r.text:SetPoint("RIGHT", r.go, "LEFT", -10, 0)
        r.text:SetHeight(30)
        r.text:SetJustifyV("TOP")
        r:EnableMouse(true)
        r:SetScript("OnEnter", function(self)
            if not self.ins then return end
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:AddLine(self.ins.title, 1, 1, 1)
            GameTooltip:AddLine(self.ins.text, 0.85, 0.82, 0.74, true)
            if self.ins.action then
                Skin.AddClickHint(GameTooltip, "Button: " .. tostring(self.ins.action[1]), "Botão: " .. tostring(self.ins.action[1]))
            end
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", GameTooltip_Hide)
        return r
    end, function(r, ins_)
        r.ins = ins_
        r.icon:SetTexture(ins_.icon or "Interface\\Icons\\INV_Misc_Note_01")
        local c = TONE[ins_.tone] or Skin.BEIGE
        r.title:SetText(ins_.title)
        r.title:SetTextColor(c[1], c[2], c[3])
        r.text:SetText(ins_.text)
        if r.SetBackdropBorderColor then
            if ins_.tone == "warn" then      -- a full border, never a red fill
                r:SetBackdropBorderColor(BAD_RGB[1] * 0.6, BAD_RGB[2] * 0.6, BAD_RGB[3] * 0.6, 1)
            else
                r:SetBackdropBorderColor(Skin.ROW_EDGE2[1], Skin.ROW_EDGE2[2], Skin.ROW_EDGE2[3], 1)
            end
        end
        if ins_.action then
            r.go:SetText(ins_.action[1])
            Skin.FitButton(r.go, 60, 140)
            r.go.fn = ins_.action[2]
            r.go:Show()
        else
            r.go:Hide()
        end
    end)
    page.insights:SetAllPoints(ins.content)
    -- the "1-4 of 7" count goes into the band's note (see InsightsNote)
    page.insights.footer:Hide()
    -- the band's note in the insights view: the list's "1-4 of 7" and how many fights it read
    function page.InsightsNote()
        if page.rightKey ~= "insights" then return end
        local f = page.insights.footer:GetText() or ""
        local short = (page.insCount or 0) > 0 and string.format(L2("last %d fights", "últimas %d lutas"), page.insCount) or ""
        if f ~= "" and short ~= "" then f = f .. "  |cff7e7c77/|r  " .. short elseif f == "" then f = short end
        ins:SetNote(f)
    end
    -- (2.6.0) the list scrolls itself only past INS_MAX rows; with nothing to
    -- scroll, or at either end, the wheel scrolls the page
    page.insights:SetScript("OnMouseWheel", function(self, delta)
        local before = self.offset
        if #self.items > self.numRows then
            self.offset = self.offset - delta * (IsShiftKeyDown() and self.numRows or 3)
            self:Refresh()
        end
        if self.offset == before then page.ScrollBy(delta) end
        page.InsightsNote()
    end)
    page.insEmpty = Skin.EmptyState(ins.content, nil, nil, {
        { "Open Pulls", "Abrir Lutas", function() TRM:OpenBook("pulls", true) end,
          "Every saved fight, with its regen", "Todas as lutas salvas, com a regen de cada uma" },
    })
    page.insEmpty:Hide()

    page.steps = Skin.List(ins.content, STEP_ROW, 5, function(parent_)
        local r = Skin.ItemRow(parent_, STEP_ROW)
        r.go = Skin.Button(r.fg, "Open", 72, Skin.ROW_S, function(btn)
            if btn.tab then TRM:OpenBook(btn.tab, true) end
        end)
        r.go:SetPoint("RIGHT", r, "RIGHT", -10, 0)
        -- the title and its line stop before the button (the full text is in the tooltip)
        r.left:SetPoint("RIGHT", r.go, "LEFT", -Skin.GAP, 0)
        r.sub:SetPoint("RIGHT", r.go, "LEFT", -Skin.GAP, 0)
        r:SetScript("OnClick", function(self) if self.step then TRM:OpenBook(self.step.tab, true) end end)
        r:SetScript("OnEnter", function(self)
            local s = self.step
            if not s then return end
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:AddLine(L2(s.title, s.titlePt), 1, 1, 1)
            GameTooltip:AddLine(L2(s.text, s.textPt), 0.85, 0.82, 0.74, true)
            GameTooltip:AddLine(s.done() and L2("Done", "Feito") or L2("Not done yet", "Ainda não feito"), 0.85, 0.82, 0.74)
            Skin.AddClickHint(GameTooltip, "Click: open that tab", "Clique: abrir essa aba")
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", GameTooltip_Hide)
        return r
    end, function(r, s)
        r.step = s
        local done = s.done()
        r.bar:SetValue(0)
        r.icon:SetTexture(done and "Interface\\RaidFrame\\ReadyCheck-Ready" or s.icon)
        r.icon:SetTexCoord(done and 0 or 0.08, done and 1 or 0.92, done and 0 or 0.08, done and 1 or 0.92)
        r.icon:SetDesaturated(false)
        r.iconBorder:SetVertexColor(done and 0.35 or 0.30, done and 0.55 or 0.29, done and 0.38 or 0.27, 1)
        local title = L2(s.title, s.titlePt)
        r.left:SetText(done and ("|cffa09c92" .. title .. "|r") or (Skin.HEX.bright .. title .. "|r"))
        -- (2.5.5) a done step reads quieter, and its button goes away (the row
        -- still opens the tab); the next step to do carries the one primary button
        r.sub:SetText(done and ("|cff8a857a" .. L2(s.text, s.textPt) .. "|r") or L2(s.text, s.textPt))
        r.right:SetText("")
        r.right2:SetText("")
        r.go.tab = s.tab
        r.go:SetText(L2("Open", "Abrir"))
        Skin.FitButton(r.go, 60, 120)
        r.go:SetShown(not done)
        -- with no button the text may use the whole row
        local rightOf = done and r or r.go
        local rp, gap = done and "RIGHT" or "LEFT", done and -10 or -Skin.GAP
        r.left:SetPoint("RIGHT", rightOf, rp, gap, 0)
        r.sub:SetPoint("RIGHT", rightOf, rp, gap, 0)
        if r.go.SetPrimary then r.go:SetPrimary(not done and s == page.nextStep) end
        r:SetAlpha(done and 0.78 or 1)
    end)
    page.steps:SetAllPoints(ins.content)
    -- all five steps always fit: the wheel goes straight to the page
    page.steps:EnableMouseWheel(false)
    return ins
end

-- first open only: three short steps over Home, then never again
local function BuildWelcome(page)
    local w = Skin.Panel(nil, page, 560, 300, 0.98)
    w:SetFrameStrata("DIALOG")
    w:SetPoint("CENTER", page, "CENTER", 0, 10)
    w:EnableMouse(true)
    w.logo = w:CreateTexture(nil, "ARTWORK")
    w.logo:SetTexture(Skin.LOGO)
    w.logo:SetSize(48, 48)
    w.logo:SetPoint("TOPLEFT", 18, -16)
    w.title = w:CreateFontString(nil, "OVERLAY")
    Skin.TitleFont(w.title, 16)         -- a pop-up's title (LAYOUT.md type scale)
    w.title:SetTextColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3])
    w.title:SetPoint("LEFT", w.logo, "RIGHT", 12, 4)
    w.sub = Skin.RoleText(w, "meta")
    w.sub:SetPoint("TOPLEFT", w.title, "BOTTOMLEFT", 0, -2)
    w.steps = {}
    local icons = { "Interface\\Icons\\Spell_Nature_Regenerate", "Interface\\Icons\\INV_Misc_Map_01", "Interface\\Icons\\INV_Misc_Note_01" }
    for i = 1, 3 do
        local ic = w:CreateTexture(nil, "ARTWORK")
        ic:SetSize(30, 30)
        ic:SetPoint("TOPLEFT", 22, -84 - (i - 1) * 56)     -- 56 = one step: head 16 + 2 lines of text
        ic:SetTexture(icons[i])
        ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        local h = Skin.RoleText(w, "section")
        h:SetPoint("TOPLEFT", ic, "TOPRIGHT", 12, 0)
        local t = Skin.RoleText(w, "small")
        t:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -3)
        t:SetPoint("RIGHT", w, "RIGHT", -22, 0)
        t:SetJustifyV("TOP")
        w.steps[i] = { h = h, t = t }
    end
    w.ok = Skin.Button(w, "", 130, 24, function()
        TRM.char.welcomed = true
        w:Hide()
    end)
    w.ok:SetSelected(true)
    w.ok:SetPoint("BOTTOMRIGHT", -18, 16)
    w:Hide()
    page.welcome = w
    -- (2.5.0) leaving Home closes it for this session; "Got it" closes it for good
    page:HookScript("OnHide", function()
        if w:IsShown() then page.welcomeSkip = true end
        w:Hide()
    end)
end

-- (2.6.0) the scroll area under the header: a ScrollFrame, its scroll child
-- (page.body: the columns live on it) and a thin marker on the right edge
-- (the Options.lua approach). page.Stack() places the sections and sizes the
-- child; page.ScrollBy(delta) is the wheel.
local function BuildScroll(page, head)
    local scroll = CreateFrame("ScrollFrame", nil, page)
    scroll:SetPoint("TOPLEFT", page, "TOPLEFT", 0, head.bottom)
    scroll:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0)
    local body = CreateFrame("Frame", nil, scroll)
    body:SetSize(834, VIEW_H)
    scroll:SetScrollChild(body)
    page.scroll, page.body = scroll, body

    page.thumb = page:CreateTexture(nil, "OVERLAY")
    page.thumb:SetTexture("Interface\\Buttons\\WHITE8X8")
    page.thumb:SetWidth(2)
    page.thumb:Hide()
    function page.UpdateThumb()
        local range = scroll:GetVerticalScrollRange() or 0
        local h = scroll:GetHeight() or 0
        if range <= 0 or h <= 0 then
            page.thumb:Hide()
            return
        end
        local c = Skin.BEIGE
        page.thumb:SetVertexColor(c[1], c[2], c[3], 0.55)
        local th = math.max(16, h * h / (h + range))
        page.thumb:SetHeight(th)
        page.thumb:ClearAllPoints()
        page.thumb:SetPoint("TOPRIGHT", scroll, "TOPRIGHT", -1, -(h - th) * ((scroll:GetVerticalScroll() or 0) / range))
        page.thumb:Show()
    end
    function page.ScrollBy(delta)
        local range = scroll:GetVerticalScrollRange() or 0
        local step = IsShiftKeyDown() and math.max(40, (scroll:GetHeight() or 0) - 40) or 40
        local v = math.max(0, math.min(range, (scroll:GetVerticalScroll() or 0) - delta * step))
        scroll:SetVerticalScroll(v)
        page.UpdateThumb()
    end
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(_, delta) page.ScrollBy(delta) end)
    -- (2.6.1) lists inside Home (the swaps, the HUD body...) take the wheel for
    -- their own paging and swallowed it: hand it to the page instead. The
    -- insights list keeps its own handler (it pages, then passes at its ends).
    local passed = setmetatable({}, { __mode = "k" })
    function page.PassWheel(f)
        f = f or body
        if not f or not f.GetChildren then return end
        for _, k in ipairs({ f:GetChildren() }) do
            if k ~= page.insights and not passed[k] then
                local okW, on = pcall(k.IsMouseWheelEnabled, k)
                if okW and on then
                    passed[k] = true
                    k:SetScript("OnMouseWheel", function(_, delta) page.ScrollBy(delta) end)
                end
            end
            if k ~= page.insights then page.PassWheel(k) end
        end
    end

    -- the two columns, as pure math on the scroll child's width less the marker's lane
    local cols = Skin.Columns(nil, { LEFT_W, "*", gap = 12, width = 834 - GUTTER })
    page.cols = cols
    page.leftCol, page.rightCol = {}, {}
    function page.Stack()
        local w = body:GetWidth() or 0
        if w < 10 then w = 834 end
        -- the same widths and heights as last time: nothing to move (it runs on every refresh)
        local sig = { w, scroll:GetHeight() or 0 }
        for _, list in ipairs({ page.leftCol, page.rightCol }) do
            for _, s in ipairs(list) do sig[#sig + 1] = s:IsShown() and math.floor((s:GetHeight() or 0) + 0.5) or -1 end
        end
        sig = table.concat(sig, ",")
        if sig ~= page.stackSig then
            page.stackSig = sig
            cols:Layout(w - GUTTER)
            local function Column(i, list)
                local y = 0
                for _, s in ipairs(list) do
                    if s:IsShown() then
                        s:ClearAllPoints()
                        s:SetPoint("TOPLEFT", body, "TOPLEFT", cols:X(i), -y)
                        s:SetWidth(cols:W(i))
                        y = y + math.floor((s:GetHeight() or 0) + 0.5) + Skin.GAP
                    end
                end
                return math.max(0, y - Skin.GAP)
            end
            local h = math.max(Column(1, page.leftCol), Column(2, page.rightCol))
            body:SetHeight(math.max(h, scroll:GetHeight() or 0, 1))
            page.PassWheel()
        end
        if scroll.UpdateScrollChildRect then scroll:UpdateScrollChildRect() end
        local range = scroll:GetVerticalScrollRange() or 0
        if (scroll:GetVerticalScroll() or 0) > range then scroll:SetVerticalScroll(range) end
        page.UpdateThumb()
    end
    scroll:SetScript("OnSizeChanged", function(_, w)
        if w and w > 10 then body:SetWidth(w) end
        page.goalW = nil            -- the goal sentences are measured again
        page.Stack()
    end)
end

local function BuildHome(page)
    page.L2 = L2
    local head = Skin.PageHeader(page, "Home", "Início", function() return page.subText or "" end)
    page.head = head
    page.popBtn = Skin.Button(head, HL("popOut"), 120, Skin.ROW, function()
        if TRM.hud then TRM:ToggleHUD() end
        TRM:RefreshBook()
    end)
    Tip(page.popBtn, function() return HL("popTip") end)
    head:AddAction(page.popBtn)

    BuildScroll(page, head)
    local body = page.body

    -- left: the main regen panel, the same one as the floating window
    local live = Skin.Section(body, HL("live"))
    SectionIcon(live, "Interface\\Icons\\Spell_Nature_Regenerate")
    live:SetWidth(LEFT_W)
    TRM.homeBody = TRM:BuildRegenBody(live.content, { width = BODY_W, foldable = false, shortcuts = false })
    local bodyBottom = TRM:LayoutRegenBody(TRM.homeBody, 0, 0, false)
    local liveH = Skin.SECTION_HEAD - bodyBottom + Skin.PAD          -- 28 + 296 + 12 = 336
    live:SetHeight(liveH)
    page.live = live

    -- (1.9.5) the Appearance theme picker lived here; it moved to Settings in 1.6.0.
    -- left, below: the farm target, the rest of the column at the smallest page
    page.farm = BuildFarmCard(page, body)
    page.farm:SetHeight(math.max(FARM_MIN, VIEW_H - liveH - Skin.GAP))     -- 548 - 336 - 8 = 204
    page.leftCol = { live, page.farm }

    -- right: the goal to solo, the swaps, the insights / steps, the memory
    -- (2.6.0) the Krol'dok card left Home: see BK.BuildKroldokCard
    BuildGoal(page, body)
    BuildSwaps(page, body)
    page.right = BuildRight(page, body)
    page.opt = BuildMemory(page, body)
    page.rightCol = { page.goal, page.swaps, page.right, page.opt }
    BuildWelcome(page)
    page.Stack()
end

-------------------------------------------------------------------------------
-- Refresh
-------------------------------------------------------------------------------
local WELCOME = {
    en = { title = "Welcome to Troll Regen", sub = "Three things and you're set",
        { "Your regen, live", "The big number is how much you heal per second while fighting; resting is next to it. Hover them for the math." },
        { "Pick a farm target", "In Target farm (or Dungeons) choose a boss: the add-on tells you what's missing to solo it and logs every try." },
        { "Star what you want", "Click the star on any item (or right-click its row): you get an alert when it drops. The Commands tab lists everything." },
        ok = "Got it" },
    pt = { title = "Bem-vindo ao Troll Regen", sub = "Três coisas e você está pronto",
        { "Sua regen, ao vivo", "O número grande é quanto você cura por segundo lutando; descansando fica ao lado. Passe o mouse para ver a conta." },
        { "Escolha um alvo de farm", "Em Alvo de farm (ou Masmorras) escolha um chefe: o addon diz o que falta para solar e salva cada tentativa." },
        { "Marque o que você quer", "Clique na estrela de um item (ou com o botão direito na linha): você recebe um aviso quando ele cair. A aba Comandos lista tudo." },
        ok = "Entendi" },
}

local function ShowWelcome(page)
    local w = page.welcome
    if TRM.char.welcomed or page.welcomeSkip then w:Hide() return end
    local T = WELCOME[TRM.db.lang == "pt" and "pt" or "en"]
    w.title:SetText(T.title)
    w.sub:SetText(T.sub)
    for i = 1, 3 do
        w.steps[i].h:SetText(T[i][1])
        w.steps[i].t:SetText(T[i][2])
    end
    w.ok:SetText(T.ok)
    w:Show()
end

local function Ago(t)
    if not t then return nil end
    local s = time() - t
    if s < 90 then return L2("now", "agora") end
    if s < 3600 then return L2("", "há ") .. math.floor(s / 60) .. " min" end
    if s < 86400 then return L2("", "há ") .. math.floor(s / 3600) .. " h" end
    return L2(math.floor(s / 86400) .. " d", "há " .. math.floor(s / 86400) .. " dia(s)")
end

-- Texts that change only with the EN/PT switch.
local function ApplyLanguage(page)
    local lang = TRM.db.lang
    if page.lang == lang then return end
    page.lang = lang
    page.head:SetTitle("Home", "Início")
    page.live:SetTitle(HL("live"), HL("live"))
    local fc = page.farm
    fc:SetTitle("Target farm", "Alvo de farm")
    fc.clear:SetText(L2("Clear", "Limpar"))
    fc.open:SetText(L2("Open", "Abrir"))
    Skin.FitButton(fc.open, 60)
    fc.easy:SetText(L2("Easy upgrades", "Melhorias fáceis"))
    Skin.FitButton(fc.easy, 60)
    fc.empty.buttons[1]:SetText(L2("Pick a boss", "Escolher um chefe"))
    fc.empty.buttons[2]:SetText(L2("Wishlist", "Lista de desejos"))
    fc.empty:SetTitle("No farm target yet", "Nenhum alvo de farm ainda")
    fc.empty:Set("Pick a boss in Dungeons and press Set as farm target, or press Farm on a wishlist item. Easy upgrades lists better items that are easy to get.",
        "Escolha um chefe em Masmorras e clique em Definir como alvo de farm, ou clique em Farmar num item da lista de desejos. Melhorias fáceis mostra itens melhores e fáceis de pegar.")
    page.goal:SetTitle("Your goal to solo", "Sua meta para solar")
    local sw = page.swaps
    sw:SetTitle("Swap these items", "Troque estes itens")
    sw.all:SetText(L2("See all", "Ver todas"))
    sw.empty.buttons[1]:SetText(L2("Easy upgrades", "Melhorias fáceis"))
    page.opt:SetTitle(HL("opt"), HL("opt"))
    page.opt.go:SetText(HL("optBtn"))
    page.opt.light:SetText(HL("light"))
    page.insEmpty.buttons[1]:SetText(L2("Open Pulls", "Abrir Lutas"))
    page.segKey, page.rightKey, page.emptyKey, page.swapEmptyKey = nil, nil, nil, nil
    page.goalAt, page.swapAt, page.goalW = nil, nil, nil
end

-- the farm target card and the header's subtitle
local function RefreshFarm(page)
    local pt = TRM.db.lang == "pt"
    local fc, D = page.farm, TRM.Dungeon
    local boss, dungeon
    if D then boss, dungeon = D:Target() end
    -- (2.6.0) real icons: the target boss (as in Dungeons), else the map
    if fc.titleIcon then
        local icon
        if boss and D.BossIcon then
            local okB, ic = pcall(D.BossIcon, D, dungeon, boss)
            icon = okB and ic or nil
        end
        fc.titleIcon:SetTexture(icon or (D and D.MAP_ICON) or "Interface\\Icons\\INV_Misc_Map_01")
    end
    if not boss then
        page.subText = L2("No farm target", "Sem alvo de farm")
        fc.body:Hide()
        fc.clear:Hide()
        fc.empty:Show()
        return
    end
    fc.empty:Hide()
    fc.body:Show()
    fc.clear:Show()
    local bossName = (D.DisplayName and D.DisplayName(boss)) or boss.name
    page.subText = string.format("%s, %s", bossName or "?", dungeon.name or "?")
    local key = D.BossKey(dungeon.key, boss.name)
    local grade, measured = D:Grade(dungeon.key, boss)
    local _, _, needs = D:Estimate(boss)
    fc.icon:SetTexture(D.DOT[grade])
    fc.name:SetText(string.format(L2("%s  |cffa09c92%s, lvl %s|r", "%s  |cffa09c92%s, nível %s|r"), bossName or "?", dungeon.name, boss.level and tostring(boss.level) or "?"))
    fc.grade:SetText("|cff" .. D.COLOR[grade] .. ((pt and D.LABEL_PT and D.LABEL_PT[grade]) or D.LABEL[grade]) .. "|r  |cffa09d97" .. (measured and (pt and "suas tentativas" or "your tries") or (pt and "estimativa" or "estimate")) .. "|r")
    local parts = {}
    for _, n in ipairs(needs or {}) do
        if not n.info then parts[#parts + 1] = n.text:gsub(" %(.-%)$", "") end
    end
    fc.lines[1]:SetText(#parts > 0 and ((pt and "Falta: " or "Missing: ") .. "|cffe8a080" .. table.concat(parts, ", ") .. "|r")
        or (pt and "|cff7fd99aNão falta nada nos seus números|r" or "|cff7fd99aNothing missing on your numbers|r"))
    local log = TRM.char.dungeonLog and TRM.char.dungeonLog[key]
    if log and #log > 0 then
        local solos, deaths = 0, 0
        for _, a in ipairs(log) do if a.r == "solo" then solos = solos + 1 else deaths = deaths + 1 end end
        local a = log[1]
        fc.lines[2]:SetText(string.format(pt and "Tentativas: |cff7fd99a%d solo|r, |cffdb867a%d morte(s)|r  -  última: %s em %s, %d de Espírito"
                or "Tries: |cff7fd99a%d solo|r, |cffdb867a%d died|r  -  last: %s in %s, %d Spirit",
            solos, deaths, a.r == "solo" and "solo" or (pt and "morreu" or "died"), TRM.FormatTime(a.d or 0), a.spi or 0))
    else
        fc.lines[2]:SetText(pt and "Nenhuma tentativa ainda: lute com ele e fica salvo aqui sozinho"
            or "No tries yet: fight it and it is logged here by itself")
    end
    local fi = TRM.char.farmItem
    if fi then
        local _, link = TRM.API.GetItemInfo(fi)
        fc.lines[3]:SetText((pt and "Farmando: " or "Farming: ") .. (link or ("item " .. fi)))
    else
        local tips, videos = D:BossTipCount(boss.name)
        fc.lines[3]:SetText((pt and "Dicas: " or "Tips: ") .. D.TipText(tips, videos) .. (pt and "  -  abra para ver" or "  -  open to read them"))
    end
end

local function RefreshMemory(page)
    local opt = page.opt
    opt.light:SetSelected(TRM.db.lightMode and true or false)
    local last = Ago(TRM.char.lastOptimize)
    opt.line:SetText(string.format(HL("using"), TRM.FormatKB(TRM.MemoryKB())) .. "   |cff7e7c77/|r   "
        .. (last and string.format(HL("lastRun"), last) or HL("never")))
    -- what the last click did, all on one line (hover reads it), else what the button does
    local r = page.optResult
    if r and r.lines and #r.lines > 0 then
        opt.result:SetText(table.concat(r.lines, "  |cff7e7c77/|r  "))
    else
        opt.result:SetText("|cffa09c92" .. HL("optText") .. "|r")
    end
end

-------------------------------------------------------------------------------
-- (2.6.0) Your goal to solo. Every number comes from the add-on's data and
-- formulas: D:Grade / D:Measured / D:Estimate (Dungeons.lua), the solo
-- references of D:SolosFor (numbers only: no name, no link), your own logged
-- tries (TRM.char.dungeonLog), TRM:SpiritForHPS / HP5ForHPS (Insights.lua),
-- TRM:SpiritForCombatPct and TRM.Guide.Formula.targetPctPerMin (Core.lua,
-- Data/Guide.lua). Missing data says what to do instead.
-------------------------------------------------------------------------------
local BTN = {
    farm = { "Target farm", "Alvo de farm", function() TRM:OpenBook("farm", true) end,
        { "The Target farm tab: boss page, loot, session and queue", "A aba Alvo de farm: página do chefe, saque, sessão e fila" } },
    upgrades = { "Easy upgrades", "Melhorias fáceis", function() TRM:OpenBook("upgrades", true) end,
        { "Items near your level that beat what you wear: quests, reputation, boss drops, crafted",
          "Itens perto do seu nível que superam o que você usa: missões, reputação, drops de chefes, craft" } },
    dungeons = { "Dungeons", "Masmorras", function() TRM:OpenBook("dungeons", true) end,
        { "Every dungeon, each boss graded for solo, with its page", "Todas as masmorras, cada chefe com a nota para solar e a página dele" } },
    buffs = { "Buffs", "Buffs", function() TRM:OpenBook("buffs", true) end,
        { "The Spirit buffs and food you're missing: the quickest regen", "Os buffs e comidas de Espírito que faltam: a regen mais rápida" } },
    bis = { "BiS Set", "Melhor conjunto", function() TRM:OpenBook("bis", true) end,
        { "The best set for your level, slot by slot", "O melhor conjunto para o seu nível, espaço por espaço" } },
}

local function Lead(en, pt) return Hex(Skin.GOLD) .. L2(en, pt) .. "|r  " end
local function BossName(D, b) return (D.DisplayName and D.DisplayName(b)) or b.name or "?" end
local function GradeWord(D, g) return "|cff" .. (D.COLOR[g] or "ffffff") .. L2(D.LABEL[g] or "?", (D.LABEL_PT and D.LABEL_PT[g]) or D.LABEL[g] or "?") .. "|r" end
local function Num(v) return TRM.IsNumber(v) and v or nil end

-- the needs of D:Estimate that are not regen and not "info" (levels, hit),
-- short as on the farm card ("2 more levels", "+1.5% hit")
local function OtherNeeds(needs)
    local parts, hit = {}, false
    for _, n in ipairs(needs or {}) do
        if not n.info and n.what ~= "spirit" then
            parts[#parts + 1] = (n.text:gsub(" %(.-%)$", ""))
            if n.what == "hit" then hit = true end
        end
    end
    return parts, hit
end

local function SpiritNeed(needs)
    for _, n in ipairs(needs or {}) do
        if n.what == "spirit" then return n.value end
    end
    return nil
end

-- "+14 Spirit (to 214) or +70 HP5 (to 95)": what closes a gap to `hps`
local function GapText(hps, p)
    local alt = {}
    local needSpi = TRM:SpiritForHPS(hps, p.hp5)
    if needSpi and needSpi > p.spirit then
        alt[#alt + 1] = string.format(L2("+%d Spirit (to %d)", "+%d de Espírito (até %d)"), needSpi - p.spirit, needSpi)
    end
    local needHP5 = TRM:HP5ForHPS(hps, p.spirit)
    if needHP5 and needHP5 > p.hp5 then
        alt[#alt + 1] = string.format(L2("+%d HP5 (to %d)", "+%d de HP5 (até %d)"), needHP5 - p.hp5, needHP5)
    end
    return table.concat(alt, L2(" or ", " ou "))
end

local function TargetRows(rows, p, D)
    local boss, dungeon = D:Target()
    if not boss then
        rows[#rows + 1] = { icon = D.MAP_ICON, btn = BTN.dungeons,
            text = Lead("Farm target:", "Alvo de farm:") .. L2("none yet. Pick a boss: this card then says what regen it takes to solo it, from solo references, your own tries and the estimate.",
                "nenhum ainda. Escolha um chefe: este cartão diz então que regen é preciso para solar, pelas referências de solo, pelas suas tentativas e pela estimativa.") }
        return
    end
    local key = D.BossKey(dungeon.key, boss.name)
    local grade, measured = D:Grade(dungeon.key, boss, p)
    local _, solos, deaths = D:Measured(key)
    local icon
    if D.BossIcon then
        local okB, ic = pcall(D.BossIcon, D, dungeon, boss)
        icon = okB and ic or nil
    end
    local lvl = boss.level and string.format(L2(", lvl %d", ", nível %d"), boss.level) or ""
    local how = measured and string.format(L2("by your tries (%d solo, %d died of the last 5)", "pelas suas tentativas (%d solo, %d morte(s) nas últimas 5)"), solos or 0, deaths or 0)
        or L2("an estimate: no tries yet. Fight it alone once and the try logs itself", "uma estimativa: nenhuma tentativa ainda. Lute com ele sozinho uma vez e a tentativa fica salva")
    rows[#rows + 1] = { icon = icon or D.DOT[grade], btn = BTN.farm,
        text = Lead("Farm target:", "Alvo de farm:") .. string.format("%s (%s%s): %s, %s.", BossName(D, boss), dungeon.name or "?", lvl, GradeWord(D, grade), how) }

    local _, _, needs = D:Estimate(boss, p)
    if measured and grade == D.SOLO then
        rows[#rows + 1] = { icon = "Interface\\Icons\\Spell_Nature_Regenerate", btn = nil,
            text = Lead("Regen:", "Regen:") .. GOOD .. L2("you already solo it", "você já sola ele") .. "|r"
                .. L2(": your last tries all ended alive. Keep farming it.", ": as suas últimas tentativas terminaram vivas. Continue farmando.") }
        return
    end

    -- the regen it takes: the lowest combat regen that was enough, from your
    -- own solo tries or a solo reference (numbers only); else a reference's Spirit
    local goalHPS, src, srcLvl
    local log = TRM.char.dungeonLog and TRM.char.dungeonLog[key] or {}
    for _, a in ipairs(log) do
        local h = Num(a.hps)
        if a.r == "solo" and h and h > 0 and (not goalHPS or h < goalHPS) then goalHPS, src, srcLvl = h, "own", a.lvl end
    end
    local refSpi, refLvl
    for _, s in ipairs(D:SolosFor(boss.name, dungeon.key)) do
        local h = s.hps or (s.perMin and s.perMin / 60)
        if h and (not goalHPS or h < goalHPS) then goalHPS, src, srcLvl = h, "ref", s.level end
        if s.spirit and (not refSpi or s.spirit < refSpi) then refSpi, refLvl = s.spirit, s.level end
    end
    local have = TRM:Model(p.spirit, p.hp5).combatHPS or 0       -- your regen without a Bloodrage dip
    local lvlTag = srcLvl and string.format(L2(", level %s", ", nível %s"), tostring(srcLvl)) or ""
    local srcText = src == "own" and L2("one of your own solo tries", "uma tentativa solo sua") .. lvlTag
        or L2("a player's solo", "o solo de um jogador") .. lvlTag
    if goalHPS then
        if have + 0.05 >= goalHPS then
            rows[#rows + 1] = { icon = "Interface\\Icons\\Spell_Nature_Regenerate", btn = BTN.buffs,
                text = Lead("Regen:", "Regen:") .. string.format(L2("%.1f hp/s in combat did it (%s). You have %s%.1f|r: you're there - buffs and food give room.",
                    "%.1f hp/s em combate bastaram (%s). Você tem %s%.1f|r: você chegou lá - buffs e comida dão folga."), goalHPS, srcText, GOOD, have) }
        else
            rows[#rows + 1] = { icon = "Interface\\Icons\\Spell_Nature_Regenerate", btn = BTN.upgrades,
                text = Lead("Regen:", "Regen:") .. string.format(L2("%.1f hp/s in combat did it (%s). You have %.1f: missing %s+%.1f hp/s|r = %s.",
                    "%.1f hp/s em combate bastaram (%s). Você tem %.1f: faltam %s+%.1f hp/s|r = %s."), goalHPS, srcText, have, BAD, goalHPS - have, GapText(goalHPS, p)) }
        end
    elseif refSpi then
        local refTag = refLvl and string.format(L2(" (level %s)", " (nível %s)"), tostring(refLvl)) or ""
        if p.spirit >= refSpi then
            rows[#rows + 1] = { icon = "Interface\\Icons\\Spell_Nature_Regenerate", btn = BTN.buffs,
                text = Lead("Regen:", "Regen:") .. string.format(L2("a player soloed it with %d Spirit%s. You have %s%d|r: you're there.",
                    "um jogador solou com %d de Espírito%s. Você tem %s%d|r: você chegou lá."), refSpi, refTag, GOOD, p.spirit) }
        else
            rows[#rows + 1] = { icon = "Interface\\Icons\\Spell_Nature_Regenerate", btn = BTN.upgrades,
                text = Lead("Regen:", "Regen:") .. string.format(L2("a player soloed it with %d Spirit%s. You have %d: missing %s+%d Spirit|r.",
                    "um jogador solou com %d de Espírito%s. Você tem %d: faltam %s+%d de Espírito|r."), refSpi, refTag, p.spirit, BAD, refSpi - p.spirit) }
        end
    else
        -- no reference and no solo of yours: the estimate's regen need (the farm card's line)
        local pct = (TRM.Guide.Formula.targetPctPerMin or 0) * 100
        local spi = SpiritNeed(needs)
        if spi then
            rows[#rows + 1] = { icon = "Interface\\Icons\\Spell_Nature_Regenerate", btn = BTN.upgrades,
                text = Lead("Regen:", "Regen:") .. string.format(L2("no solo of this boss is known yet. For the guide's %.0f%%/min goal you're missing %s+%.0f Spirit|r.",
                    "nenhum solo deste chefe é conhecido ainda. Para a meta de %.0f%%/min do guia faltam %s+%.0f de Espírito|r."), pct, BAD, spi) }
        else
            rows[#rows + 1] = { icon = "Interface\\Icons\\Spell_Nature_Regenerate", btn = nil,
                text = Lead("Regen:", "Regen:") .. string.format(L2("no solo of this boss is known yet, and your regen meets the guide's %.0f%%/min goal. Fight it alone once: the try logs itself and grades it.",
                    "nenhum solo deste chefe é conhecido ainda, e a sua regen cumpre a meta de %.0f%%/min do guia. Lute com ele sozinho uma vez: a tentativa fica salva e dá a nota."), pct) }
        end
    end
    -- what the estimate says beyond regen (levels, hit)
    local parts, hit = OtherNeeds(needs)
    if #parts > 0 then
        rows[#rows + 1] = { icon = "Interface\\Icons\\Ability_Warrior_Revenge", btn = hit and BTN.bis or nil,
            text = Lead("Also:", "Também:") .. BAD .. table.concat(parts, ", ") .. "|r." }
    end
end

-- the bosses near your level (the Easy upgrades window: from 3 levels under a
-- dungeon's range to 5 over it), graded as the Dungeons tab grades them
-- (2.6.1) real icons for the goal sentences: the boss portrait, the dungeon icon
local function BossIconOf(D, d, b)
    if not (D.BossIcon and d and b) then return nil end
    local ok, ic = pcall(D.BossIcon, D, d, b)
    return ok and ic or nil
end
local function DungeonIconOf(D, d)
    if not (D.Icon and d) then return D.MAP_ICON end
    local ok, ic = pcall(D.Icon, D, d)
    return ok and ic or D.MAP_ICON
end

local function NearRows(rows, p, D)
    local level = p.level or UnitLevel("player")
    local near, dungeons = {}, 0
    for _, d in ipairs(D:List()) do
        if not d.noLevel and level >= (d.min or 0) - 3 and level <= D:Top(d) + 5 then
            local any = false
            for _, b in ipairs(d.bosses or {}) do
                if not b.trash then
                    local g, meas = D:Grade(d.key, b, p)
                    near[#near + 1] = { b = b, d = d, g = g, m = meas, lvl = b.level or d.min or 0 }
                    any = true
                end
            end
            if any then dungeons = dungeons + 1 end
        end
    end
    if #near == 0 then
        rows[#rows + 1] = { icon = D.MAP_ICON, btn = BTN.dungeons,
            text = Lead("Near your level:", "Perto do seu nível:") .. string.format(L2("no dungeon with a known level is near level %d. Dungeons lists them all.",
                "nenhuma masmorra com nível conhecido está perto do nível %d. Masmorras mostra todas."), level) }
        return
    end
    table.sort(near, function(a, b)
        if a.lvl ~= b.lvl then return a.lvl < b.lvl end
        return (a.b.name or "") < (b.b.name or "")
    end)
    local solo, tight, notYet = {}, {}, {}
    for _, e in ipairs(near) do
        if e.g == D.SOLO then solo[#solo + 1] = e elseif e.g == D.TIGHT then tight[#tight + 1] = e else notYet[#notYet + 1] = e end
    end
    local function Names(list, fromEnd)
        local out = {}
        local n = #list
        for i = 1, math.min(2, n) do
            local e = fromEnd and list[n - i + 1] or list[i]
            out[#out + 1] = string.format("%s (%s)", BossName(D, e.b), e.d.name or "?")
        end
        return table.concat(out, ", ")
    end
    -- solo now: the highest-level ones are the most useful to name
    local nearIcon = DungeonIconOf(D, (solo[#solo] or near[1]).d)
    rows[#rows + 1] = { icon = nearIcon, btn = BTN.dungeons,
        text = Lead("Near your level:", "Perto do seu nível:") .. string.format(L2("%d bosses in %d dungeons. Solo now: %s%d|r", "%d chefes em %d masmorras. Solo agora: %s%d|r"),
            #near, dungeons, GOOD, #solo) .. (#solo > 0 and (L2(", such as ", ", como ") .. Names(solo, true)) or "") .. "." }
    if #tight > 0 then
        rows[#rows + 1] = { icon = BossIconOf(D, tight[1].d, tight[1].b) or D.DOT.tight,
            text = Lead("Close:", "Quase:") .. string.format(L2("%d tight, such as %s.", "%d apertados, como %s."), #tight, Names(tight, false))
                .. (#notYet > 0 and string.format(L2(" %d more are not yet.", " Mais %d ainda não."), #notYet) or "") }
    elseif #notYet > 0 then
        rows[#rows + 1] = { icon = BossIconOf(D, notYet[1].d, notYet[1].b) or D.DOT["not"],
            text = Lead("Close:", "Quase:") .. string.format(L2("none tight; %d are not yet.", "nenhum apertado; %d ainda não."), #notYet) }
    end
    -- the next one: the lowest tight boss, else the lowest not-yet one
    local nx = tight[1] or notYet[1]
    if not nx then
        rows[#rows + 1] = { icon = (solo[#solo] and BossIconOf(D, solo[#solo].d, solo[#solo].b)) or D.DOT.solo,
            text = Lead("Next:", "Próximo:") .. L2("every boss near your level reads solo. Pick one to farm, or look a few levels higher in Dungeons.",
                "todo chefe perto do seu nível dá para solar. Escolha um para farmar, ou olhe alguns níveis acima em Masmorras.") }
        return
    end
    local _, _, needs = D:Estimate(nx.b, p)
    local parts = {}
    for _, n in ipairs(needs or {}) do
        if not n.info then parts[#parts + 1] = (n.text:gsub(" %(.-%)$", "")) end
    end
    local nxIcon = BossIconOf(D, nx.d, nx.b) or D.DOT[nx.g]
    local name = string.format("%s (%s%s)", BossName(D, nx.b), nx.d.name or "?",
        nx.b.level and string.format(L2(", lvl %d", ", nível %d"), nx.b.level) or "")
    if #parts > 0 then
        rows[#rows + 1] = { icon = nxIcon, btn = SpiritNeed(needs) and BTN.upgrades or BTN.dungeons,
            text = Lead("Next:", "Próximo:") .. string.format(L2("%s needs %s%s|r.", "%s precisa de %s%s|r."), name, BAD, table.concat(parts, ", ")) }
    elseif nx.m then
        local _, s, dd = D:Measured(D.BossKey(nx.d.key, nx.b.name))
        rows[#rows + 1] = { icon = nxIcon, btn = BTN.buffs,
            text = Lead("Next:", "Próximo:") .. string.format(L2("%s: your tries are mixed (%d solo, %d died) and nothing is missing on your numbers - buffs and food give room.",
                "%s: as suas tentativas estão divididas (%d solo, %d morte(s)) e nada falta nos seus números - buffs e comida dão folga."), name, s or 0, dd or 0) }
    else
        rows[#rows + 1] = { icon = nxIcon, btn = BTN.dungeons,
            text = Lead("Next:", "Próximo:") .. string.format(L2("%s: nothing is missing on your numbers. Fight it alone once and the try logs itself.",
                "%s: nada falta nos seus números. Lute com ele sozinho uma vez e a tentativa fica salva."), name) }
    end
end

-- the guide's general goal: 25% of max HP a minute in combat, as Spirit and HP5
local function GuideRow(rows, p, page)
    local F = TRM.Guide.Formula
    local pct = F.targetPctPerMin
    local maxHP = Num(p.maxHP) or page.maxHP        -- hidden in combat: the last one read
    local lead = Lead("Guide goal:", "Meta do guia:")
    if not (pct and maxHP and maxHP > 0) then
        rows[#rows + 1] = { icon = "Interface\\Icons\\Spell_Holy_DivineSpirit", btn = BTN.buffs,
            text = lead .. string.format(L2("%.0f%% of your max HP a minute in combat. The game hides your max health right now (in combat): this line comes back after the fight.",
                "%.0f%% da sua vida máxima por minuto em combate. O jogo esconde a sua vida máxima agora (em combate): esta linha volta depois da luta."), (pct or 0) * 100) }
        return
    end
    local goalHPS = maxHP * pct / 60
    local have = TRM:Model(p.spirit, p.hp5).combatHPS or 0
    local needSpi = TRM:SpiritForCombatPct(maxHP, pct, p.hp5)
    local needHP5 = TRM:HP5ForHPS(goalHPS, p.spirit)
    local function Mark(ok) return ok and GOOD or BAD end
    local text = lead .. string.format(L2("%.0f%% of max HP a minute in combat = %.1f hp/s (you: %s%.1f|r).", "%.0f%% da vida máxima por minuto em combate = %.1f hp/s (você: %s%.1f|r)."),
        pct * 100, goalHPS, Mark(have + 0.05 >= goalHPS), have)
    if needSpi then
        needSpi = math.ceil(needSpi)
        text = text .. string.format(L2(" Spirit %s%d|r of %d", " Espírito %s%d|r de %d"), Mark(p.spirit >= needSpi), p.spirit, needSpi)
            .. string.format(L2(", or HP5 %s%d|r of %d.", ", ou HP5 %s%d|r de %d."), Mark(p.hp5 >= (needHP5 or 0)), p.hp5, needHP5 or 0)
    else
        text = text .. string.format(L2(" Spirit heals in combat only for Trolls: HP5 %s%d|r of %d.", " O Espírito só cura em combate para Trolls: HP5 %s%d|r de %d."),
            Mark(p.hp5 >= (needHP5 or 0)), p.hp5, needHP5 or 0)
    end
    rows[#rows + 1] = { icon = "Interface\\Icons\\Spell_Holy_DivineSpirit", btn = BTN.buffs, text = text }
end

local function GoalData(page)
    local D = TRM.Dungeon
    local rows = {}
    if not D then
        rows[1] = { icon = "Interface\\Icons\\INV_Misc_QuestionMark",
            text = L2("The dungeon data didn't load (Dungeons.lua): reinstall the add-on and restart the game.",
                "Os dados das masmorras não carregaram (Dungeons.lua): reinstale o addon e reinicie o jogo.") }
        return rows
    end
    local p = D:Player()
    p.spirit = Num(p.spirit) or 0
    p.hp5 = Num(p.hp5) or 0
    if Num(p.maxHP) then page.maxHP = p.maxHP end
    -- each part on its own: one failing still leaves the others (the first error is said in chat)
    TRM:Safe("Home goal: farm target", TargetRows, rows, p, D)
    TRM:Safe("Home goal: near your level", NearRows, rows, p, D)
    TRM:Safe("Home goal: guide", GuideRow, rows, p, page)
    return rows
end

-- lays the sentences out at the section's width and sets its height
local function RefreshGoal(page)
    local g = page.goal
    local tkey = TRM.char.farmTarget and ((TRM.char.farmTarget.dungeon or "") .. "/" .. (TRM.char.farmTarget.boss or "")) or ""
    if not page.goalAt or GetTime() - page.goalAt > REDO or page.goalKey ~= tkey then
        page.goalAt, page.goalKey = GetTime(), tkey
        page.goalRows = GoalData(page)
        page.goalW = nil
    end
    local W = page.cols:W(2) - 2 * Skin.PAD
    if page.goalW == W then return end          -- nothing new to lay out
    page.goalW = W
    local list = page.goalRows or {}
    local y = 0
    for i = 1, math.min(#list, GOAL_MAX) do
        local d = list[i]
        local r = GoalRow(page, i)
        SetIconTex(r.icon, d.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        local bw = 0
        if d.btn then
            r.btn:SetText(L2(d.btn[1], d.btn[2]))
            bw = Skin.FitButton(r.btn, 60, 130)
            r.btn.fn, r.btn.tip = d.btn[3], d.btn[4]
            r.btn:Show()
        else
            r.btn.fn, r.btn.tip = nil, nil
            r.btn:Hide()
        end
        local tw = W - 20 - (bw > 0 and (bw + Skin.GAP) or 0)
        r.text:SetWidth(math.max(60, tw))
        r.text:SetText(d.text or "")
        local th = math.ceil(r.text:GetStringHeight() or 14) + 1
        local h = math.max(th, d.btn and Skin.ROW_S or 16)
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", g.content, "TOPLEFT", 0, -y)
        r:SetPoint("RIGHT", g.content, "RIGHT", 0, 0)
        r:SetHeight(h)
        r:Show()
        y = y + h + GOAL_GAP
    end
    for i = math.min(#list, GOAL_MAX) + 1, #g.rows do g.rows[i]:Hide() end
    g:SetHeight(Skin.SECTION_HEAD + math.max(16, y - GOAL_GAP) + Skin.PAD)
end

-------------------------------------------------------------------------------
-- (2.6.0) Swap these items: the Easy upgrades data (TRM:EasyUpgrades, the
-- same gear index, filters and TRM:ItemScore gain over what you wear), every
-- source together, the biggest gains first. The hp/s line compares the item's
-- Spirit and HP5 with the piece(s) it replaces (the AH.Baseline rule) through
-- TRM:Model, the regen formula of the whole add-on.
-------------------------------------------------------------------------------
-- the slot keys (TRM.Slots) an item of this pool would replace, as AH.Baseline compares them
local function Replaced(pool, eq)
    local function has(k) return eq[k] and eq[k].link end
    local function sc(k) return eq[k] and eq[k].score or 0 end
    if pool == "Finger" then return { sc("Finger0") <= sc("Finger1") and "Finger0" or "Finger1" } end
    if pool == "Trinket" then return { sc("Trinket0") <= sc("Trinket1") and "Trinket0" or "Trinket1" } end
    if pool == "TwoHand" then
        if has("TwoHand") then return { "TwoHand" } end
        return { "OneHand", "Shield", "SecondaryHand" }
    end
    if pool == "OneHand" then
        if has("OneHand") then return { "OneHand" } end
        return { "TwoHand" }
    end
    if pool == "Shield" or pool == "SecondaryHand" then
        if has("TwoHand") then return { "TwoHand" } end
        return { "Shield", "SecondaryHand" }
    end
    return { pool }
end

local function PoolOf(e)
    for _, s in ipairs(TRM.Slots or {}) do
        if s.label == e.slot then return s.pool or s.key end
    end
    local pools = e.it.equipLoc and TRM.PoolsForLoc and TRM.PoolsForLoc(e.it.equipLoc)
    return pools and pools[1] or nil
end

-- Spirit and HP5 change and the combat hp/s it makes; nil when neither changes
local function RegenChange(e, eq, spirit, hp5, base)
    local pool = PoolOf(e)
    if not pool then return nil end
    local outSpi, outHp5 = 0, 0
    for _, k in ipairs(Replaced(pool, eq)) do
        local link = eq[k] and eq[k].link
        if link then
            local st = TRM:LinkStats(link)
            outSpi, outHp5 = outSpi + (st.spi or 0), outHp5 + (st.hp5 or 0)
        end
    end
    local dSpi, dHp5 = (e.it.spi or 0) - outSpi, (e.it.hp5 or 0) - outHp5
    if dSpi == 0 and dHp5 == 0 then return nil end
    local m = TRM:Model(math.max(0, spirit + dSpi), math.max(0, hp5 + dHp5))
    return (m.combatHPS or 0) - base, dSpi, dHp5
end

local function SwapData(page)
    if page.swapAt and GetTime() - page.swapAt <= REDO then return end
    page.swapAt = GetTime()
    local all = {}
    local ok, q, b, c, r = pcall(TRM.EasyUpgrades, TRM)
    if ok then
        for _, list in ipairs({ q or {}, b or {}, c or {}, r or {} }) do
            for _, e in ipairs(list) do
                if e.it and (e.gain or 0) > 0 then all[#all + 1] = e end
            end
        end
    end
    table.sort(all, function(x, y) return x.gain > y.gain end)
    local pending = 0
    if TRM.BuildGearIndex then
        local okI, _, pend = pcall(TRM.BuildGearIndex, TRM)
        pending = okI and tonumber(pend) or 0
    end
    local top = {}
    local okE, eq = pcall(TRM.EquippedSpirit, TRM)
    local spirit, hp5 = Num((TRM:GetSpirit())) or 0, Num((TRM:GetHP5())) or 0
    local base = TRM:Model(spirit, hp5).combatHPS or 0
    for i = 1, math.min(SWAP_MAX, #all) do
        local e = all[i]
        if okE and eq then
            local okR, dHps, dSpi, dHp5 = pcall(RegenChange, e, eq, spirit, hp5, base)
            if okR and dHps then e.dHps, e.dSpi, e.dHp5 = dHps, dSpi, dHp5 end
        end
        top[i] = e
    end
    page.swapList, page.swapTotal, page.swapPending = top, #all, pending
end

-- " (lvl 13-18)", or nothing when the dungeon's level is not known
local function LevelTag(d)
    local D = TRM.Dungeon
    local lv = D and D.LevelText and D:LevelText(d)
    return lv and (" (" .. L2("lvl ", "nível ") .. lv .. ")") or ""
end

-- where an item comes from, one line (the Easy upgrades wording)
local function WhereText(e)
    if e.quest then return TRM.Quest.Line(e.quest) end
    if e.rep then
        local need, at = TRM.Rep.Lines(e.rep)
        return need .. (at and (" - " .. at) or "")
    end
    if e.craft then return TRM.Craft.Line(e.craft) end
    if e.boss and e.dungeon then
        return e.boss.trash and string.format(L2("Drops from the trash mobs of %s%s", "Cai dos mobs comuns de %s%s"), e.dungeon.name, LevelTag(e.dungeon))
            or string.format(L2("Drops from %s, %s%s", "Cai de %s, %s%s"), e.boss.name, e.dungeon.name, LevelTag(e.dungeon))
    end
    return L2("Source unknown", "Fonte desconhecida")
end

local function RefreshSwaps(page)
    SwapData(page)
    local sw = page.swaps
    local list = page.swapList or {}
    local n = #list
    -- the section's icon: the top swap's own icon
    if sw.titleIcon then
        sw.titleIcon:SetTexture((list[1] and list[1].it.icon) or "Interface\\Icons\\INV_Chest_Plate06")
    end
    sw:SetNote(n > 0 and string.format(L2("top %d of %d", "%d melhores de %d"), n, page.swapTotal or n) or "")
    for i, r in ipairs(sw.rows) do
        local e = list[i]
        if e then
            local it = e.it
            r.e = e
            r.go.e = e
            r:SetStar(it.id)
            r.bar:SetValue(0)
            r.icon:SetTexture(it.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
            local hex = "ffffffff"
            if it.quality and TRM.API.GetItemQualityColor then
                local cr, cg, cb, h = TRM.API.GetItemQualityColor(it.quality)
                if cr then r.iconBorder:SetVertexColor(cr, cg, cb, 1) end
                hex = h or hex
            end
            r.left:SetText(string.format("|c%s%s|r", hex, it.name or "?"))
            local where = WhereText(e)
            r.where = where
            local slot = (TRM.Translate and TRM.Translate(e.slot or "")) or e.slot or ""
            r.sub:SetText((slot ~= "" and (slot .. "  |cff7e7c77-|r  ") or "") .. Skin.HEX.accent .. where .. "|r")
            r.right:SetText(string.format(L2("+%.0f score", "+%.0f pontos"), e.gain))
            if e.dHps and math.abs(e.dHps) >= 0.05 then
                r.right2:SetText(string.format("%s%+.1f hp/s|r", e.dHps > 0 and GOOD or BAD, e.dHps))
            else
                r.right2:SetText(string.format(L2("lvl %s%d", "nív %s%d"), it.estimated and "~" or "", it.level or 0))
            end
            if e.boss and e.dungeon then
                r.go:SetText(L2("Farm", "Farmar"))
                r.go:Show()
            elseif e.quest and e.quest.zoneId then
                r.go:SetText(L2("Map", "Mapa"))
                r.go:Show()
            elseif e.rep and e.rep.vendors and e.rep.vendors[1] then
                r.go:SetText(L2("Map", "Mapa"))
                r.go:Show()
            else
                r.go:Hide()         -- crafted: TRC has no recipe vendor to show
            end
            r:Show()
        else
            r.e, r.go.e = nil, nil
            r:Hide()
        end
    end
    if n > 0 then
        sw.empty:Hide()
        sw:SetHeight(Skin.SECTION_HEAD + n * SWAP_ROW + (n - 1) * Skin.GAP_S + Skin.PAD)
        return
    end
    local loading = (page.swapPending or 0) > 0
    local key = (loading and "load" or "none") .. (TRM.db.lang or "")
    if page.swapEmptyKey ~= key then
        page.swapEmptyKey = key
        if loading then
            sw.empty:SetTitle("Loading item data", "Carregando os itens")
            sw.empty:Set("The game is still sending item data: look again in a moment.", "O jogo ainda está enviando os dados dos itens: veja de novo daqui a pouco.")
        else
            sw.empty:SetTitle("Nothing better nearby", "Nada melhor por perto")
            sw.empty:Set("You're well geared for your level: no quest, reputation, crafted item or boss drop near your level beats what you wear.",
                "Você está bem equipado para o seu nível: nenhuma missão, reputação, item fabricado ou drop de chefe perto do seu nível supera o que você usa.")
        end
    end
    sw.empty:Show()
    sw.empty:Relayout()
    sw:SetHeight(Skin.SECTION_HEAD + math.ceil(sw.empty:GetHeight() or 80) + 2 * Skin.GAP + Skin.PAD)
end

-- the right column's last section: insights or the getting-started steps
local function RefreshRight(page)
    local ins = page.right
    local n, total = TRM:StepsDone()
    local view = RightView()
    -- the switch carries the step count; refit only when its labels change
    local l1, l2 = L2("Insights", "Sugestões"), string.format(L2("Steps %d/%d", "Passos %d/%d"), n, total)
    if page.segKey ~= l1 .. l2 then
        page.segKey = l1 .. l2
        ins.seg.buttons[1]:SetText(l1)
        ins.seg.buttons[2]:SetText(l2)
        Skin.FitSegmented(ins.seg, nil, Skin.ROW_S)
        ins:Layout()
    end
    ins.seg:Select(view)
    if page.rightKey ~= view then
        page.rightKey = view
        if view == "insights" then ins:SetTitle(HL("insights"), HL("insights")) else ins:SetTitle(HL("start"), HL("start")) end
    end

    if view == "start" then
        page.insights:Hide()
        page.insEmpty:Hide()
        page.steps:Show()
        -- every step fits: 5 x 40 + 4 x 4 = 216
        ins:SetHeight(Skin.SECTION_HEAD + #STEPS * (STEP_ROW + Skin.GAP_S) - Skin.GAP_S + Skin.PAD)
        -- (2.5.5) steps still to do first, in their order; done ones after
        local todo, doneList = {}, {}
        for _, s in ipairs(STEPS) do
            if s.done() then doneList[#doneList + 1] = s else todo[#todo + 1] = s end
        end
        for _, s in ipairs(doneList) do todo[#todo + 1] = s end
        page.nextStep = todo[1] and not todo[1].done() and todo[1] or nil
        page.steps.items = todo
        page.steps:Refresh()
        page.insNoteFull = nil
        ins:SetNote(n >= total and HL("allDone") or string.format(HL("progress"), n, total))
        return
    end
    page.steps:Hide()

    -- what your fights say (worked out again at most every 5 s: it reads
    -- up to 60 fights and the panel refreshes four times a second)
    if not page.insAt or GetTime() - page.insAt > REDO or page.insLang ~= TRM.db.lang then
        page.insAt, page.insLang = GetTime(), TRM.db.lang
        page.insList, page.insCount, page.insMin = TRM:Insights()
    end
    local list, count, min = page.insList or {}, page.insCount or 0, page.insMin or 5
    local rows = math.min(#list, INS_MAX)
    page.insights.items = list
    page.insights:SetShown(#list > 0)
    if #list > 0 then
        -- the section shows up to INS_MAX rows; more scroll inside the list
        ins:SetHeight(Skin.SECTION_HEAD + rows * (INS_ROW + Skin.GAP_S) - Skin.GAP_S + Skin.PAD)
        page.insights:Refresh()
        page.insEmpty:Hide()
    else
        local few = count < min
        local key = few and ("few" .. count) or "ok"
        if page.emptyKey ~= key then
            page.emptyKey = key
            page.insEmpty.buttons[1]:SetShown(few)
            if few then
                page.insEmpty:SetTitle("Not enough fights yet", "Poucas lutas ainda")
                local t = string.format(HL("needMore"), min - count, min)
                page.insEmpty:Set(t, t)
            else
                page.insEmpty:SetTitle("All good", "Tudo certo")
                page.insEmpty:Set(HOME_TEXT.en.noInsight, HOME_TEXT.pt.noInsight)
            end
        end
        page.insEmpty:Show()
        ins:SetHeight(Skin.SECTION_HEAD + math.ceil(page.insEmpty:GetHeight() or 80) + 2 * Skin.GAP + Skin.PAD)
    end
    page.insNoteFull = count > 0 and string.format(HL("insightNote"), count) or nil
    page.InsightsNote()
end

local function RefreshHome(page)
    ApplyLanguage(page)
    ShowWelcome(page)
    page.popBtn:SetText(HL("popOut"))
    page.popBtn:SetSelected(TRM.hud and TRM.hud:IsShown() or false)
    TRM:UpdateRegenBody(TRM.homeBody)
    RefreshFarm(page)
    page.head:Refresh()
    RefreshMemory(page)
    RefreshGoal(page)
    RefreshSwaps(page)
    RefreshRight(page)
    page.Stack()
end

-- what the window and the other tabs call
BK.BuildHome = BuildHome
BK.RefreshHome = RefreshHome
