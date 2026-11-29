-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local Skin = TRM.Skin
local BK = TRM.BookUI

-------------------------------------------------------------------------------
-- Home: "Getting started", a checklist that ticks itself as you use the
-- add-on (like Path to Ascension), and a "right now" card.
-------------------------------------------------------------------------------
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
    { icon = "Interface\\Icons\\INV_Chest_Plate06", title = "Check your Spirit gear", tab = "gear",
      text = "The best Spirit and HP5 item for each slot at your level.",
      titlePt = "Confira seu equipamento de Espírito", textPt = "O melhor item de Espírito e HP5 para cada espaço no seu nível.",
      done = function() return Visited("gear") end },
    { icon = "Interface\\Icons\\INV_Misc_Map_01", title = "Pick a solo target", tab = "dungeons",
      text = "Pick a boss: the regen window shows what's missing to solo it.",
      titlePt = "Escolha um alvo de solo", textPt = "Escolha um chefe: a janela de regen mostra o que falta para solar.",
      done = function() return TRM.char.farmTarget ~= nil end },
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
        opt = "Optimize add-on", optText = "Frees memory and trims old saved data (enemy names beyond 5 per saved fight are removed). Your pulls, wishlist, boss tries and settings stay.",   -- (1.9.4)
        optBtn = "Optimize now", light = "Light mode", lightTip = "Out of combat the regen panels refresh once a second instead of four times. Combat stays live.",
        using = "Using %s", lastRun = "last run %s", never = "never run",
        start = "Getting started", allDone = "All done - you know your way around.", progress = "%d of %d done",
        insights = "What your fights say", needMore = "Fight %d more time(s): suggestions start after %d saved fights.",
        noInsight = "Nothing to fix right now: your fights look good.", insightNote = "From your last %d fights. Regen is estimated from Spirit; deaths, buffs and boss tries are real.",
    },
    pt = {
        live = "Sua regen, ao vivo", popOut = "Janela flutuante", popTip = "Mostra ou esconde a janelinha de regen que fica na tela enquanto você joga",
        opt = "Otimizar addon", optText = "Libera memória e limpa dados antigos salvos (nomes de inimigos além de 5 por luta salva são apagados). Suas lutas, lista de desejos, tentativas nos chefes e opções ficam.",   -- (1.9.4)
        optBtn = "Otimizar agora", light = "Modo leve", lightTip = "Fora de combate os painéis de regen atualizam uma vez por segundo em vez de quatro. Em combate continua ao vivo.",
        using = "Usando %s", lastRun = "última vez: %s", never = "nunca rodou",
        start = "Primeiros passos", allDone = "Tudo feito - você já conhece o addon.", progress = "%d de %d feitos",
        insights = "O que suas lutas dizem", needMore = "Lute mais %d vez(es): as sugestões aparecem depois de %d lutas salvas.",
        noInsight = "Nada para corrigir agora: suas lutas estão boas.", insightNote = "Das suas últimas %d lutas. A regen é estimada pelo Espírito; mortes, buffs e tentativas nos chefes são reais.",
    },
}
local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

local function HL(key)
    local lang = (TRM.db and TRM.db.lang) or "en"
    return (HOME_TEXT[lang] and HOME_TEXT[lang][key]) or HOME_TEXT.en[key] or key
end

local function SectionTitle(parent, text)
    local fs = Skin.Text(parent, "GameFontNormal")
    Skin.TitleFont(fs, 17)
    fs:SetTextColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3])
    fs:SetText(text)
    return fs
end

-- A rounded iron box for a group on a page.
local function Box(parent)
    local f = CreateFrame("Frame", nil, parent, Skin.TEMPLATE)
    if f.SetBackdrop then
        Skin.Rounded(f, 6)
        f:SetBackdropColor(Skin.BOX[1], Skin.BOX[2], Skin.BOX[3], 0.88)
        f:SetBackdropBorderColor(Skin.BOX_EDGE[1], Skin.BOX_EDGE[2], Skin.BOX_EDGE[3], 1)
    end
    f.fade = Skin.Fill(f, 1, 1, 1, 1, "BORDER")
    f.fade:SetPoint("TOPLEFT", 3, -3)
    f.fade:SetPoint("BOTTOMRIGHT", -3, 3)
    Skin.Gradient(f.fade, { 1, 1, 1, 0.035 }, { 1, 1, 1, 0 })
    Skin.Corners(f, 5, Skin.BEIGE, 0.45, 4)
    return f
end

local LIVE_W = 336

local function BuildHome(page)
    -- left: the main regen panel, the same one as the floating window
    page.liveTitle = SectionTitle(page, HL("live"))
    page.liveTitle:SetPoint("TOPLEFT", 6, -4)
    page.popBtn = Skin.Button(page, HL("popOut"), 120, 20, function()
        if TRM.hud then TRM:ToggleHUD() end
        TRM:RefreshBook()
    end, HL("popTip"))
    page.popBtn:SetPoint("TOPRIGHT", page, "TOPLEFT", LIVE_W + 6, -2)
    local live = Box(page)
    live:SetPoint("TOPLEFT", 0, -30)
    live:SetSize(LIVE_W + 12, 310)
    page.live = live
    TRM.homeBody = TRM:BuildRegenBody(live, { width = LIVE_W - 20, foldable = false, shortcuts = false })
    local bottom = TRM:LayoutRegenBody(TRM.homeBody, -10, 12, false)
    live:SetHeight(-bottom + 8)

    -- left, below: appearance. One click switches the theme at once.
    page.lookTitle = SectionTitle(page, "Appearance")
    page.lookTitle:SetPoint("TOPLEFT", live, "BOTTOMLEFT", 6, -18)
    page.lookName = Skin.Text(page, "GameFontDisableSmall", nil, "RIGHT")
    page.lookName:SetPoint("BOTTOMRIGHT", live, "BOTTOMRIGHT", -4, -36)
    page.looks = {}
    local n = #Skin.THEME_ORDER
    local sw = math.floor((LIVE_W + 12 - (n - 1) * 6) / n)
    for i, key in ipairs(Skin.THEME_ORDER) do
        local t = Skin.THEMES[key]
        local b = CreateFrame("Button", nil, page, Skin.TEMPLATE)
        b:SetSize(sw, 46)
        b:SetPoint("TOPLEFT", live, "BOTTOMLEFT", (i - 1) * (sw + 6), -46)
        if b.SetBackdrop then
            Skin.Rounded(b, 6)
            b:SetBackdropColor(t.IRON[1], t.IRON[2], t.IRON[3], 1)
            b:SetBackdropBorderColor(t.EDGE[1], t.EDGE[2], t.EDGE[3], 1)
        end
        -- a tiny window: sidebar, the card with ink, an accent line
        local side = b:CreateTexture(nil, "ARTWORK")
        side:SetTexture(Skin.FLAT)
        side:SetVertexColor(t.IRON_2[1], t.IRON_2[2], t.IRON_2[3], 1)
        side:SetPoint("TOPLEFT", 5, -5)
        side:SetPoint("BOTTOMLEFT", 5, 5)
        side:SetWidth(12)
        local card = b:CreateTexture(nil, "ARTWORK")
        card:SetTexture(Skin.FLAT)
        card:SetVertexColor(t.BEIGE_DEEP[1], t.BEIGE_DEEP[2], t.BEIGE_DEEP[3], 1)
        card:SetPoint("TOPLEFT", side, "TOPRIGHT", 4, 0)
        card:SetPoint("RIGHT", b, "RIGHT", -5, 0)
        card:SetHeight(20)
        local ink = b:CreateTexture(nil, "OVERLAY")
        ink:SetTexture(Skin.FLAT)
        ink:SetVertexColor(t.INK[1], t.INK[2], t.INK[3], 1)
        ink:SetPoint("LEFT", card, "LEFT", 4, 0)
        ink:SetSize(16, 6)
        local acc = b:CreateTexture(nil, "ARTWORK")
        acc:SetTexture(Skin.FLAT)
        acc:SetVertexColor(t.BEIGE[1], t.BEIGE[2], t.BEIGE[3], 1)
        acc:SetPoint("TOPLEFT", card, "BOTTOMLEFT", 0, -8)
        acc:SetSize(18, 2)
        local line = b:CreateTexture(nil, "ARTWORK")
        line:SetTexture(Skin.FLAT)
        line:SetVertexColor(t.TEXT[1], t.TEXT[2], t.TEXT[3], 0.5)
        line:SetPoint("TOPLEFT", acc, "BOTTOMLEFT", 0, -5)
        line:SetPoint("RIGHT", card, "RIGHT", -10, 0)
        line:SetHeight(2)
        -- the current theme: a ring in its own accent
        b.ring = CreateFrame("Frame", nil, b, Skin.TEMPLATE)
        b.ring:SetPoint("TOPLEFT", -3, 3)
        b.ring:SetPoint("BOTTOMRIGHT", 3, -3)
        if b.ring.SetBackdrop then
            b.ring:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12 })
            b.ring:SetBackdropBorderColor(t.BEIGE[1], t.BEIGE[2], t.BEIGE[3], 1)
        end
        b.key = key
        b:SetScript("OnClick", function() TRM:SetTheme(key) end)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            local pt = TRM.db.lang == "pt"
            GameTooltip:SetText(pt and t.pt or t.name, t.GOLD[1], t.GOLD[2], t.GOLD[3])
            GameTooltip:AddLine(pt and t.descPt or t.desc, 0.85, 0.85, 0.85, true)
            GameTooltip:AddLine(pt and "Clique para usar." or "Click to use it.", 0.6, 0.6, 0.6)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", GameTooltip_Hide)
        page.looks[i] = b
    end

    -- left, bottom: the farm target, with what you need and how your tries went
    page.farmTitle = SectionTitle(page, "Target farm")
    page.farmTitle:SetPoint("TOPLEFT", page.looks[1], "BOTTOMLEFT", 6, -16)
    local fc = Box(page)
    fc:SetPoint("TOPLEFT", page.looks[1], "BOTTOMLEFT", 0, -42)
    fc:SetWidth(LIVE_W + 12)
    fc:SetHeight(114)          -- room so the three lines never touch the buttons
    fc.icon = fc:CreateTexture(nil, "ARTWORK")
    fc.icon:SetSize(14, 14)
    fc.icon:SetPoint("TOPLEFT", 12, -12)
    fc.name = Skin.Text(fc, "GameFontNormal")
    fc.name:SetPoint("LEFT", fc.icon, "RIGHT", 6, 0)
    fc.name:SetPoint("RIGHT", -90, 0)
    fc.name:SetWordWrap(false)
    fc.name:SetTextColor(Skin.TEXT[1], Skin.TEXT[2], Skin.TEXT[3])
    fc.grade = Skin.Text(fc, "GameFontNormalSmall", nil, "RIGHT")
    fc.grade:SetPoint("TOPRIGHT", -12, -13)
    fc.lines = {}
    for i = 1, 3 do
        local t = Skin.Text(fc, "GameFontHighlightSmall")
        t:SetPoint("TOPLEFT", 12, -34 - (i - 1) * 17)
        t:SetPoint("RIGHT", -12, 0)
        t:SetWordWrap(false)
        t:SetTextColor(Skin.BEIGE_DIM[1] + 0.15, Skin.BEIGE_DIM[2] + 0.15, Skin.BEIGE_DIM[3] + 0.12)
        fc.lines[i] = t
    end
    fc.open = Skin.Button(fc, "Open", 70, 20, function()
        local boss, dungeon = TRM.Dungeon:Target()
        if boss then TRM:ShowBoss(dungeon.key, boss.name) else TRM:OpenBook("dungeons") end
    end)
    fc.open:SetPoint("BOTTOMLEFT", 10, 8)
    fc.easy = Skin.Button(fc, "Easy upgrades", 116, 20, function()
        TRM:OpenBook("upgrades")
    end, L2("Quest rewards (guaranteed) and boss drops near your level that beat what you wear",
        "Recompensas de missão (garantidas) e drops de chefes perto do seu nível que superam o que você usa"))
    fc.easy:SetPoint("LEFT", fc.open, "RIGHT", 6, 0)
    fc.clear = Skin.Button(fc, "Clear", 60, 20, function() TRM.Dungeon:SetTarget(nil) end, L2("Clear the farm target", "Limpar o alvo de farm"))
    fc.clear:SetPoint("LEFT", fc.easy, "RIGHT", 6, 0)
    page.farm = fc

    -- right: optimize
    local x = LIVE_W + 30
    page.optTitle = SectionTitle(page, HL("opt"))
    -- right, top, highlighted: Krol'dok set or more Spirit?
    page.setTitle = SectionTitle(page, "Krol'dok set or more Spirit?")
    page.setTitle:SetPoint("TOPLEFT", x, -4)
    local sc = Box(page)
    sc:SetPoint("TOPLEFT", x, -30)
    sc:SetPoint("RIGHT", page, "RIGHT", -4, 0)
    sc:SetHeight(172)
    if sc.SetBackdropBorderColor then sc:SetBackdropBorderColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], 1) end
    sc.verdict = Skin.Text(sc, "GameFontNormalLarge")
    sc.verdict:SetPoint("TOPLEFT", 14, -12)
    sc.verdict:SetPoint("RIGHT", -14, 0)
    sc.verdict:SetWordWrap(false)
    sc.rows = {}
    local icons = { "Interface\\Icons\\INV_Chest_Plate06", "Interface\\Icons\\Spell_Holy_Heal02",
        "Interface\\Icons\\Spell_Holy_WordFortitude", "Interface\\Icons\\Spell_Holy_DivineSpirit",
        "Interface\\Icons\\INV_Helmet_03" }
    for i = 1, 5 do
        local ic = sc:CreateTexture(nil, "ARTWORK")
        ic:SetSize(18, 18)
        ic:SetPoint("TOPLEFT", 14, -38 - (i - 1) * 22)
        ic:SetTexture(icons[i])
        ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        local t = Skin.Text(sc, "GameFontHighlightSmall")
        t:SetPoint("LEFT", ic, "RIGHT", 8, 0)
        t:SetPoint("RIGHT", sc, "RIGHT", -14, 0)
        t:SetWordWrap(false)
        t:SetTextColor(Skin.TEXT[1], Skin.TEXT[2], Skin.TEXT[3])
        Skin.HoverText(t)       -- a long line is cut: mouse over reads it all
        sc.rows[i] = t
    end
    sc.foot = Skin.Text(sc, "GameFontDisableSmall")
    sc.foot:SetPoint("BOTTOMLEFT", 14, 10)
    sc.foot:SetPoint("RIGHT", -14, 0)
    sc.foot:SetWordWrap(false)
    Skin.HoverText(sc.foot)
    page.setCard = sc
    page.L2 = L2

    -- right, below: optimize
    page.optTitle:SetPoint("TOPLEFT", sc, "BOTTOMLEFT", 0, -16)
    local opt = Box(page)
    opt:SetPoint("TOPLEFT", page.optTitle, "BOTTOMLEFT", 0, -10)
    opt:SetPoint("RIGHT", page, "RIGHT", -4, 0)
    opt:SetHeight(118)          -- room under the emblem for the buttons (1.6.0)
    page.opt = opt
    local emblem = opt:CreateTexture(nil, "ARTWORK")
    emblem:SetTexture(Skin.LOGO)
    emblem:SetSize(52, 52)
    emblem:SetPoint("TOPLEFT", 14, -14)
    opt.text = Skin.Text(opt, "GameFontHighlight")
    opt.text:SetPoint("TOPLEFT", emblem, "TOPRIGHT", 14, -2)
    opt.text:SetPoint("RIGHT", -16, 0)
    opt.text:SetJustifyV("TOP")
    opt.text:SetSpacing(2)
    opt.text:SetTextColor(Skin.TEXT[1], Skin.TEXT[2], Skin.TEXT[3])
    opt.mem = Skin.Text(opt, "GameFontDisableSmall")
    opt.mem:SetPoint("TOPLEFT", opt.text, "BOTTOMLEFT", 0, -6)
    opt.go = Skin.Button(opt, HL("optBtn"), 150, 24, function()
        local r = TRM:Optimize()
        page.optResult = r
        TRM:RefreshBook()
    end)
    opt.go:SetPoint("BOTTOMLEFT", 14, 12)
    opt.go:SetPrimary(true)             -- the one primary action on the page
    opt.light = Skin.Button(opt, HL("light"), 120, 24, function()
        TRM:SetLightMode(not TRM.db.lightMode)
        TRM:RefreshBook()
    end, HL("lightTip"))
    opt.light:SetPoint("LEFT", opt.go, "RIGHT", 8, 0)
    -- what the last click did: the memory line, then the details on one line
    opt.result = Skin.Text(opt, "GameFontHighlightSmall")
    opt.result:SetPoint("BOTTOMLEFT", opt.light, "RIGHT", 14, 1)
    opt.result:SetPoint("RIGHT", -16, 0)
    opt.result:SetWordWrap(false)
    opt.result2 = Skin.Text(opt, "GameFontHighlightSmall")
    opt.result2:SetPoint("TOPLEFT", opt.light, "RIGHT", 14, -2)
    opt.result2:SetPoint("RIGHT", -16, 0)
    opt.result2:SetWordWrap(false)
    opt.result2:SetTextColor(Skin.BEIGE_DIM[1] + 0.1, Skin.BEIGE_DIM[2] + 0.1, Skin.BEIGE_DIM[3] + 0.08)

    -- right, middle: what your fights say
    page.insTitle = SectionTitle(page, HL("insights"))
    page.insTitle:SetPoint("TOPLEFT", opt, "BOTTOMLEFT", 0, -16)
    page.insNote = Skin.Text(page, "GameFontDisableSmall", nil, "RIGHT")
    page.insNote:SetPoint("RIGHT", page, "RIGHT", -6, 0)
    page.insNote:SetPoint("LEFT", page.insTitle, "RIGHT", 34, 0)   -- clear of the [-] button
    page.insNote:SetWordWrap(false)
    Skin.HoverText(page.insNote)
    local TONE = {
        warn = { 0.95, 0.52, 0.44 }, tip = Skin.BEIGE, good = { 0.50, 0.88, 0.60 },
    }
    page.insights = Skin.List(page, 52, 4, function(parent)
        local r = CreateFrame("Frame", nil, parent, Skin.TEMPLATE)
        r:SetHeight(52)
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
        r.go = Skin.Button(r, "", 74, 20, function(btn) if btn.fn then btn.fn() end end)
        r.go:SetPoint("RIGHT", -10, 0)
        r.title = Skin.Text(r, "GameFontNormal")
        r.title:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 10, 4)
        r.title:SetPoint("RIGHT", r.go, "LEFT", -10, 0)
        r.title:SetWordWrap(false)
        r.text = Skin.Text(r, "GameFontHighlightSmall")
        r.text:SetPoint("TOPLEFT", r.title, "BOTTOMLEFT", 0, -4)
        r.text:SetPoint("RIGHT", r.go, "LEFT", -10, 0)
        r.text:SetHeight(30)
        r.text:SetJustifyV("TOP")
        r.text:SetSpacing(2)
        r.text:SetTextColor(Skin.TEXT[1], Skin.TEXT[2], Skin.TEXT[3])
        r:EnableMouse(true)
        r:SetScript("OnEnter", function(self)
            if not self.ins then return end
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:AddLine(self.ins.title, 1, 1, 1)
            GameTooltip:AddLine(self.ins.text, 0.85, 0.82, 0.74, true)
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", GameTooltip_Hide)
        return r
    end, function(r, ins)
        r.ins = ins
        r.icon:SetTexture(ins.icon or "Interface\\Icons\\INV_Misc_Note_01")
        local c = TONE[ins.tone] or Skin.BEIGE
        r.title:SetText(ins.title)
        r.title:SetTextColor(c[1], c[2], c[3])
        r.text:SetText(ins.text)
        if r.SetBackdropBorderColor then
            if ins.tone == "warn" then
                r:SetBackdropBorderColor(0.55, 0.26, 0.22, 1)
            else
                r:SetBackdropBorderColor(Skin.ROW_EDGE2[1], Skin.ROW_EDGE2[2], Skin.ROW_EDGE2[3], 1)
            end
        end
        if ins.action then
            r.go:SetText(ins.action[1])
            r.go.fn = ins.action[2]
            r.go:Show()
        else
            r.go:Hide()
        end
    end)
    page.insights:SetPoint("TOPLEFT", page.insTitle, "BOTTOMLEFT", 0, -10)
    page.insights:SetPoint("RIGHT", page, "RIGHT", -4, 0)
    page.insights:SetHeight(3 * 54 - 2)
    page.insEmpty = Skin.Text(page, "GameFontHighlight")
    page.insEmpty:SetPoint("TOPLEFT", page.insights, "TOPLEFT", 4, -6)
    page.insEmpty:SetPoint("RIGHT", page, "RIGHT", -10, 0)
    page.insEmpty:SetTextColor(Skin.BEIGE_DIM[1] + 0.1, Skin.BEIGE_DIM[2] + 0.1, Skin.BEIGE_DIM[3] + 0.1)

    -- right, below: getting started
    page.startTitle = SectionTitle(page, HL("start"))
    page.startTitle:SetPoint("TOPLEFT", page.insights, "BOTTOMLEFT", 0, -18)
    local bar = CreateFrame("StatusBar", nil, page)
    bar:SetPoint("LEFT", page.startTitle, "RIGHT", 14, 0)
    bar:SetPoint("RIGHT", page, "RIGHT", -6, 0)
    bar:SetHeight(6)
    bar:SetStatusBarTexture(Skin.FLAT)
    bar:SetStatusBarColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], 0.9)
    bar.bg = Skin.Fill(bar, 1, 1, 1, 0.07)
    bar.bg:SetAllPoints()
    bar.text = Skin.Text(page, "GameFontDisableSmall", nil, "RIGHT")
    bar.text:SetPoint("BOTTOMRIGHT", bar, "TOPRIGHT", 0, 4)
    page.progress = bar

    page.steps = Skin.List(page, 40, 6, function(parent)
        local r = Skin.ItemRow(parent, 40)
        r.go = Skin.Button(r.fg, "Open", 72, 20, function(btn)
            if btn.tab then TRM:OpenBook(btn.tab) end
        end)
        r.go:SetPoint("RIGHT", r, "RIGHT", -10, 0)
        r:SetScript("OnClick", function(self) if self.step then TRM:OpenBook(self.step.tab) end end)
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
        r.left:SetText(done and ("|cffa09c92" .. title .. "|r") or ("" .. Skin.HEX.bright .. "" .. title .. "|r"))
        r.sub:SetText(L2(s.text, s.textPt))
        r.right:SetText("")
        r.right2:SetText("")
        r.go.tab = s.tab
        r.go:SetText(done and "Again" or "Open")
    end)
    page.steps:SetPoint("TOPLEFT", page.startTitle, "BOTTOMLEFT", 0, -10)
    page.steps:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -4, 20)

    -- Folding: a [-] / [+] after each title hides that box and lets what is
    -- below move up. Saved per character.
    local liveH, scH, optH = live:GetHeight(), sc:GetHeight(), opt:GetHeight()
    -- (1.8.6) the right column ran past the page: the Krol'dok card starts
    -- folded while you wear none of it (your own [-] / [+] choice wins)
    function page.Folded(key)
        local v = TRM.char.homeFold and TRM.char.homeFold[key]
        if v ~= nil then return v end
        if key == "set" then return not ((page.setWorn or 0) > 0) end
        return false
    end
    local function FoldButton(title, key)
        local b = CreateFrame("Button", nil, page)
        b:SetSize(16, 16)
        b:SetPoint("LEFT", title, "RIGHT", 8, 0)
        b.bg = Skin.Fill(b, Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], 0.5, "BORDER")
        b.bg:SetAllPoints()
        b.in1 = Skin.Fill(b, Skin.IRON[1], Skin.IRON[2], Skin.IRON[3], 1, "ARTWORK")
        b.in1:SetPoint("TOPLEFT", 1, -1)
        b.in1:SetPoint("BOTTOMRIGHT", -1, 1)
        b.h = Skin.Fill(b, Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], 1, "OVERLAY")
        b.h:SetSize(8, 2)
        b.h:SetPoint("CENTER")
        b.v = Skin.Fill(b, Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], 1, "OVERLAY")
        b.v:SetSize(2, 8)
        b.v:SetPoint("CENTER")
        b:SetScript("OnClick", function()
            TRM.char.homeFold = TRM.char.homeFold or {}
            TRM.char.homeFold[key] = not page.Folded(key)
            TRM:RefreshBook()
        end)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(page.Folded(key) and (TRM.db.lang == "pt" and "Abrir" or "Open")
                or (TRM.db.lang == "pt" and "Recolher" or "Fold"), 1, 1, 1)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", GameTooltip_Hide)
        return b
    end
    page.folds = {
        live = FoldButton(page.liveTitle, "live"), look = FoldButton(page.lookTitle, "look"),
        farm = FoldButton(page.farmTitle, "farm"), set = FoldButton(page.setTitle, "set"),
        opt = FoldButton(page.optTitle, "opt"), ins = FoldButton(page.insTitle, "ins"),
    }
    function page.Relayout()
        local F = page.Folded
        for key, b in pairs(page.folds) do b.v:SetShown(F(key)) end         -- "+" when folded
        live:SetShown(not F("live"))
        live:SetHeight(F("live") and 1 or liveH)
        -- (1.6.0) Appearance moved to Settings (sidebar > Settings): the theme
        -- picker is hidden here and Target farm sits right under the regen box
        for _, s in ipairs(page.looks) do s:Hide() end
        page.lookName:Hide()
        page.lookTitle:Hide()
        page.folds.look:Hide()
        page.farmTitle:ClearAllPoints()
        page.farmTitle:SetPoint("TOPLEFT", live, "BOTTOMLEFT", 6, -20)
        fc:ClearAllPoints()
        fc:SetPoint("TOPLEFT", page.farmTitle, "BOTTOMLEFT", -6, -10)
        fc:SetShown(not F("farm"))
        sc:SetShown(not F("set"))
        sc:SetHeight(F("set") and 1 or scH)
        opt:SetShown(not F("opt"))
        opt:SetHeight(F("opt") and 1 or optH)
        page.insights:SetShown(not F("ins"))
        page.insNote:SetShown(not F("ins"))
        if F("ins") then page.insEmpty:Hide() end
    end

    -- first open only: three short steps over Home, then never again
    local w = Skin.Panel(nil, page, 560, 300, 0.98)
    w:SetFrameStrata("DIALOG")
    w:SetPoint("CENTER", page, "CENTER", 0, 10)
    w:EnableMouse(true)
    w.logo = w:CreateTexture(nil, "ARTWORK")
    w.logo:SetTexture(Skin.LOGO)
    w.logo:SetSize(48, 48)
    w.logo:SetPoint("TOPLEFT", 18, -16)
    w.title = w:CreateFontString(nil, "OVERLAY")
    Skin.TitleFont(w.title, 20)
    w.title:SetTextColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3])
    w.title:SetPoint("LEFT", w.logo, "RIGHT", 12, 4)
    w.sub = Skin.Text(w, "GameFontDisableSmall")
    w.sub:SetPoint("TOPLEFT", w.title, "BOTTOMLEFT", 0, -2)
    w.steps = {}
    local icons = { "Interface\\Icons\\Spell_Nature_Regenerate", "Interface\\Icons\\INV_Misc_Map_01", "Interface\\Icons\\INV_Misc_Note_01" }
    for i = 1, 3 do
        local ic = w:CreateTexture(nil, "ARTWORK")
        ic:SetSize(30, 30)
        ic:SetPoint("TOPLEFT", 22, -84 - (i - 1) * 56)
        ic:SetTexture(icons[i])
        ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        local h = Skin.Text(w, "GameFontNormal")
        h:SetPoint("TOPLEFT", ic, "TOPRIGHT", 12, 0)
        h:SetTextColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3])
        local t = Skin.Text(w, "GameFontHighlightSmall")
        t:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -3)
        t:SetPoint("RIGHT", w, "RIGHT", -22, 0)
        t:SetJustifyV("TOP")
        t:SetSpacing(2)
        t:SetTextColor(Skin.TEXT[1], Skin.TEXT[2], Skin.TEXT[3])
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
end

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
    if TRM.char.welcomed then w:Hide() return end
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

local function RefreshHome(page)
    ShowWelcome(page)
    page.liveTitle:SetText(HL("live"))
    page.optTitle:SetText(HL("opt"))
    page.startTitle:SetText(HL("start"))
    page.popBtn:SetText(HL("popOut"))
    page.popBtn:SetSelected(TRM.hud and TRM.hud:IsShown() or false)
    TRM:UpdateRegenBody(TRM.homeBody)
    local cur = Skin.theme or "iron"
    for _, b in ipairs(page.looks) do b.ring:SetShown(b.key == cur) end
    local ct = Skin.THEMES[cur]
    page.lookTitle:SetText(TRM.db.lang == "pt" and "Aparência" or "Appearance")
    page.lookName:SetText(ct and ((TRM.db.lang == "pt") and ct.pt or ct.name) or "")

    -- target farm
    local pt = TRM.db.lang == "pt"
    local fc, D = page.farm, TRM.Dungeon
    page.farmTitle:SetText(pt and "Alvo de farm" or "Target farm")
    fc.open:SetText(pt and "Abrir" or "Open")
    fc.clear:SetText(pt and "Limpar" or "Clear")
    local boss, dungeon
    if D then boss, dungeon = D:Target() end
    if boss then
        local key = D.BossKey(dungeon.key, boss.name)
        local grade, measured = D:Grade(dungeon.key, boss)
        local _, _, needs = D:Estimate(boss)
        fc.icon:SetTexture(D.DOT[grade])
        fc.name:SetText(string.format(L2("%s  |cffa09c92%s, lvl %s|r", "%s  |cffa09c92%s, nível %s|r"), boss.name, dungeon.name, boss.level and tostring(boss.level) or "?"))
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
        fc.clear:Show()
    else
        fc.icon:SetTexture("Interface\\COMMON\\Indicator-Gray")
        fc.name:SetText(pt and "Nenhum alvo ainda" or "No target yet")
        fc.grade:SetText("")
        fc.lines[1]:SetText(pt and "Escolha um chefe em Masmorras e clique em Definir como alvo de farm," or "Pick a boss in Dungeons and press Set as farm target,")
        fc.lines[2]:SetText(pt and "ou clique em Farmar num item da sua lista de desejos." or "or press Farm on a wishlist item.")
        fc.lines[3]:SetText(pt and "Melhorias fáceis mostra itens melhores e fáceis de pegar." or "Easy upgrades lists better items that are easy to get.")
        fc.clear:Hide()
    end

    local opt = page.opt
    opt.text:SetText(HL("optText"))
    opt.go:SetText(HL("optBtn"))
    opt.light:SetText(HL("light"))
    opt.light:SetSelected(TRM.db.lightMode and true or false)
    local last = Ago(TRM.char.lastOptimize)
    opt.mem:SetText(string.format(HL("using"), TRM.FormatKB(TRM.MemoryKB())) .. "   |cff7e7c77/|r   "
        .. (last and string.format(HL("lastRun"), last) or HL("never")))
    local r = page.optResult
    if r then
        opt.result:SetText(r.lines[1] or "")
        local rest = {}
        for i = 2, #r.lines do rest[#rest + 1] = r.lines[i] end
        opt.result2:SetText(table.concat(rest, "  |cff7e7c77/|r  "))
    else
        opt.result:SetText("")
        opt.result2:SetText("")
    end

    local n, total = TRM:StepsDone()
    page.progress:SetMinMaxValues(0, total)
    page.progress:SetValue(n)
    page.progress.text:SetText(n >= total and HL("allDone") or string.format(HL("progress"), n, total))
    page.steps.items = STEPS
    page.steps:Refresh()

    -- what your fights say (worked out again at most every 5 s: it reads
    -- up to 60 fights and the panel refreshes four times a second)
    page.insTitle:SetText(HL("insights"))

    -- Krol'dok set or more Spirit? (worked out with the insights, every 5 s)
    local sc, L2 = page.setCard, page.L2
    local ok, sum = pcall(TRM.Smart.SetSummary, TRM.Smart, "Krol'dok Battlegear")
    if ok and sum then
        if page.setWorn ~= sum.worn then
            page.setWorn = sum.worn
            if page.Relayout then page.Relayout() end
        end
        page.setTitle:SetText(L2("Krol'dok set or more Spirit?", "Conjunto de Krol'dok ou mais Espírito?"))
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
        if sum.heal and sum.heal.measured then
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
            sc.rows[4]:SetText(string.format(L2("Spirit %+d  ->  %+.1f hp/s regen in combat, and slower rest between pulls", "Espírito %+d  ->  %+.1f hp/s de regen em combate, e descanso mais lento entre lutas"),
                sum.dSpi, sum.regen or 0))
        else
            sc.rows[4]:SetText(string.format(L2("Each Spirit you give up: -%.2f hp/s in combat, and slower rest between pulls", "Cada ponto de Espírito que você perde: -%.2f hp/s em combate, e descanso mais lento entre lutas"),
                perSpi))
        end
        -- what a reference player wears now, as his armory shows it (not a recommendation)
        -- sources: his armory (27 Nov) and "Kungen's Solo Warrior Gold Farm in WoW Forever, Explained" (Azeroth Autopsy, 25 Nov)
        sc.rows[5]:SetText(L2("|cffa09c92Kungen:|r soloed Krol'dok Stronghold at 60 to farm gold and sold the set pieces; his armory: 0/5, Battlegear of Heroism 6/8",
            "|cffa09c92Kungen:|r solou a Krol'dok Stronghold no 60 para farmar ouro e vendia as peças; armory dele: 0/5, Battlegear of Heroism 6/8"))
        sc.foot:SetText(string.format(L2("You wear %d/%d", "Você usa %d/%d"), sum.worn, sum.total) .. "   |cff7e7c77/|r   "
            .. (sum.phys and string.format(L2("from your last %d fights: %.1f physical damage/s taken", "das suas últimas %d lutas: %.1f de dano físico/s recebido"), sum.measured, sum.phys)
                or L2("fight 3-5 times (with a shield) for your exact numbers", "lute de 3 a 5 vezes (de escudo) para ter os seus números exatos")))
    end
    if not page.insAt or GetTime() - page.insAt > 5 or page.insLang ~= TRM.db.lang then
        page.insAt, page.insLang = GetTime(), TRM.db.lang
        page.insList, page.insCount, page.insMin = TRM:Insights()
    end
    local list, count, min = page.insList or {}, page.insCount or 0, page.insMin or 5
    page.insights.items = list
    page.insights:Refresh()
    page.insNote:SetText(count > 0 and string.format(HL("insightNote"), count) or "")
    if #list > 0 then
        page.insEmpty:Hide()
    else
        page.insEmpty:SetText(count < min and string.format(HL("needMore"), min - count, min) or HL("noInsight"))
        page.insEmpty:Show()
    end

    -- once every step is done, Getting started gives its room to the insights
    local finished = n >= total
    page.startTitle:SetShown(not finished)
    page.progress:SetShown(not finished)
    page.progress.text:SetShown(not finished)
    page.steps:SetShown(not finished)
    page.insights:ClearAllPoints()
    page.insights:SetPoint("TOPLEFT", page.insTitle, "BOTTOMLEFT", 0, -10)
    page.insights:SetPoint("RIGHT", page, "RIGHT", -4, 0)
    if page.Folded("ins") then
        page.insights:SetHeight(1)
    elseif finished then
        page.insights:SetPoint("BOTTOM", page, "BOTTOM", 0, 20)
    else
        page.insights:SetHeight(3 * 54 - 2)
    end
    page.Relayout()
end

-- what the window and the other tabs call
BK.BuildHome = BuildHome
BK.RefreshHome = RefreshHome
