-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local Skin = TRM.Skin
local BK = TRM.BookUI

-------------------------------------------------------------------------------
-- Home: the live regen panel, the farm target, the Krol'dok question, the
-- add-on's memory, and "What your fights say" / "Getting started" (a
-- checklist that ticks itself as you use the add-on, like Path to Ascension).
--
-- (2.5.0) Layout on the shared system (docs/LAYOUT.md "Home"). Arithmetic at
-- the smallest page, 834 x 584:
--   header 28 + GAP 8: content from y -36, 548 tall
--   Columns { 348, "*" } gap 12: left x 0 w 348, right x 360 w 474
--   left   "Your regen, live"  band 28 + HUD body 296 + PAD 12 = 336
--            body (UI/HUD.lua LayoutRegenBody, not foldable, no shortcuts):
--            card 124 + 8, This fight 23 + 24 + 3, Spirit & today 23 + 38 + 3,
--            Buffs 23 + 24 + 3 = 296; width 324 inside (icons fitted to 316)
--          GAP 8, "Target farm" y -380 .. 0 = 204 >= 121
--            content 164: name line 16 + 4, 3 lines x 16, buttons 22 at the foot
--   right  "Krol'dok set or more Spirit?"  folded 28 (band only)
--            open: 28 + verdict 18 + n rows x 22 + foot 16 + 12  (n <= 5: 184)
--          GAP 8, "Add-on memory" 72 = 28 + 2 lines x 16 + 12
--          GAP 8, "What your fights say" | "Getting started" down to the foot:
--            worst case 548 - 184 - 8 - 72 - 8 = 276, content 276 - 40 = 236:
--            insights rows 52 + 4 -> 4 rows (220); steps rows 40 + 4 -> 5 rows
--            (216): all five steps fit
--   Band widths (right column 474 - 24 = 450), PT, the longest case:
--     Krol'dok: title ~250 + 16 + note ~70 + 8 + [Esconder] ~68 = 412
--     memory:   title ~110 + [Otimizar agora] ~100 + 4 + [Modo leve] ~74 = 288
--     right:    title ~150 + 16 + note + 8 + [Sugestões | Passos 3/5] ~158
-- A bigger window only adds room: the farm card and the right list grow.
-------------------------------------------------------------------------------
local LEFT_W = 348          -- the regen body keeps its width (324 inside)
local BODY_W = 316          -- the body's own fitting width (buff icons)
local VERDICT_H = 18        -- the Krol'dok verdict line
local SET_ROW = 22          -- one Krol'dok row: icon 18 + 4
local MEM_H = Skin.SECTION_HEAD + 2 * Skin.LINE_H + Skin.PAD     -- 72

local GOOD_RGB = { 0.435, 0.863, 0.549 }    -- the canon green (6fdc8c)
local BAD_RGB = { 1, 0.478, 0.416 }         -- the canon red (ff7a6a)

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

-- "What your fights say" or "Getting started": the player's choice, else
-- Getting started until every step is done.
local function RightView()
    local v = TRM.char.homeRight
    if v == "insights" or v == "start" then return v end
    local n, total = TRM:StepsDone()
    return n >= total and "insights" or "start"
end

-------------------------------------------------------------------------------
-- Build
-------------------------------------------------------------------------------
local function BuildFarmCard(page, cols, top)
    local fc = Skin.Section(page, "Target farm", "Alvo de farm")
    cols:Place(fc, 1, top, 0)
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
    fc.empty:Hide()
    return fc
end

local function BuildSetCard(page, cols, top)
    local sc = Skin.Section(page, "Krol'dok set or more Spirit?", "Conjunto de Krol'dok ou mais Espírito?")
    cols:Place(sc, 2, top)
    sc:SetHeight(Skin.SECTION_HEAD)
    -- (1.8.6) the card starts folded while you wear none of it; your own
    -- choice wins (TRM.char.homeFold.set)
    sc.fold = Skin.Button(sc, "Show", 60, Skin.ROW_S, function()
        TRM.char.homeFold = TRM.char.homeFold or {}
        TRM.char.homeFold.set = not page.Folded()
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

local function BuildMemory(page, above)
    local mem = Skin.Section(page, "Add-on memory", "Memória do addon")
    mem:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -Skin.GAP)
    mem:SetPoint("TOPRIGHT", above, "BOTTOMRIGHT", 0, -Skin.GAP)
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

local function BuildRight(page, above)
    local ins = Skin.Section(page, "What your fights say", "O que suas lutas dizem")
    ins:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -Skin.GAP)
    ins:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0)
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
    page.insights = Skin.List(ins.content, 52, 4, function(parent)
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
    page.insights:HookScript("OnMouseWheel", page.InsightsNote)
    page.insEmpty = Skin.EmptyState(ins.content, nil, nil, {
        { "Open Pulls", "Abrir Lutas", function() TRM:OpenBook("pulls", true) end,
          "Every saved fight, with its regen", "Todas as lutas salvas, com a regen de cada uma" },
    })
    page.insEmpty:Hide()

    page.steps = Skin.List(ins.content, 40, 5, function(parent)
        local r = Skin.ItemRow(parent, 40)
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

    local cols = Skin.Columns(page, { LEFT_W, "*", gap = 12 })
    page.cols = cols

    -- left: the main regen panel, the same one as the floating window
    local live = Skin.Section(page, HL("live"))
    cols:Place(live, 1, head.bottom)
    TRM.homeBody = TRM:BuildRegenBody(live.content, { width = BODY_W, foldable = false, shortcuts = false })
    local bodyBottom = TRM:LayoutRegenBody(TRM.homeBody, 0, 0, false)
    local liveH = Skin.SECTION_HEAD - bodyBottom + Skin.PAD          -- 28 + 296 + 12 = 336
    live:SetHeight(liveH)
    page.live = live

    -- (1.9.5) the Appearance theme picker lived here; it moved to Settings in 1.6.0.
    -- left, below: the farm target, with what you need and how your tries went
    page.farm = BuildFarmCard(page, cols, head.bottom - liveH - Skin.GAP)

    -- right: the Krol'dok question, the add-on's memory, then the insights
    page.setCard = BuildSetCard(page, cols, head.bottom)
    function page.Folded()
        local v = TRM.char.homeFold and TRM.char.homeFold.set
        if v ~= nil then return v end
        return not ((page.setWorn or 0) > 0)
    end
    page.opt = BuildMemory(page, page.setCard)
    page.right = BuildRight(page, page.opt)
    BuildWelcome(page)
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
    page.setCard:SetTitle("Krol'dok set or more Spirit?", "Conjunto de Krol'dok ou mais Espírito?")
    page.opt:SetTitle(HL("opt"), HL("opt"))
    page.opt.go:SetText(HL("optBtn"))
    page.opt.light:SetText(HL("light"))
    page.insEmpty.buttons[1]:SetText(L2("Open Pulls", "Abrir Lutas"))
    page.segKey, page.rightKey, page.emptyKey = nil, nil, nil
end

-- the farm target card and the header's subtitle
local function RefreshFarm(page)
    local pt = TRM.db.lang == "pt"
    local fc, D = page.farm, TRM.Dungeon
    local boss, dungeon
    if D then boss, dungeon = D:Target() end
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

-- Krol'dok set or more Spirit? (Smart:SetSummary; nothing guessed without your numbers)
local function RefreshSetCard(page)
    local sc = page.setCard
    local ok, sum = pcall(TRM.Smart.SetSummary, TRM.Smart, "Krol'dok Battlegear")
    local n = 0
    if ok and sum then
        page.setWorn = sum.worn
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
    local folded = page.Folded()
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
    if not page.insAt or GetTime() - page.insAt > 5 or page.insLang ~= TRM.db.lang then
        page.insAt, page.insLang = GetTime(), TRM.db.lang
        page.insList, page.insCount, page.insMin = TRM:Insights()
    end
    local list, count, min = page.insList or {}, page.insCount or 0, page.insMin or 5
    page.insights.items = list
    page.insights:SetShown(#list > 0)
    page.insights:Refresh()
    if #list > 0 then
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
    RefreshSetCard(page)
    RefreshRight(page)
end

-- what the window and the other tabs call
BK.BuildHome = BuildHome
BK.RefreshHome = RefreshHome
