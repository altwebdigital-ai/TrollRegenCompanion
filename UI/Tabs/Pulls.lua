-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local Skin = TRM.Skin
local BK = TRM.BookUI

local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

-------------------------------------------------------------------------------
-- Pulls page: every fight, or grouped by enemy or by zone; a text filter;
-- a detail panel in clear blocks.
-------------------------------------------------------------------------------
local pullSort = "recent"
local pullView = "fights"         -- fights | enemy | zone
local pullFilter = ""
local selectedPull

local function PullRate(p)
    return (p.duration and p.duration > 0) and ((p.effective or 0) / p.duration) or 0
end

local function Ago(t)
    if not t or t == 0 then return "" end
    local s = time() - t
    if s < 3600 then return L2("", "há ") .. math.max(1, math.floor(s / 60)) .. L2("m ago", " min") end
    if s < 86400 then return L2("", "há ") .. math.floor(s / 3600) .. L2("h ago", " h") end
    return L2("", "há ") .. math.floor(s / 86400) .. L2("d ago", " d")
end

local function PullMatches(p, f)
    if f == "" then return true end
    if (p.name or ""):lower():find(f, 1, true) or (p.zone or ""):lower():find(f, 1, true) then return true end
    for _, n in ipairs(p.enemyNames or {}) do
        if n:lower():find(f, 1, true) then return true end
    end
    return false
end
TRM.PullMatches = PullMatches

-- groups: { key, label, sub, n, healed, time, best, deaths, last }
local function GroupPulls(list, by)
    local map, out = {}, {}
    for _, p in ipairs(list) do
        local k = by == "zone" and (p.zone ~= "" and p.zone or L2("Unknown zone", "Zona desconhecida")) or (p.name or "?")
        local g = map[k]
        if not g then
            g = { key = k, label = k, n = 0, healed = 0, time = 0, best = 0, deaths = 0, last = 0, zones = {}, pulls = {} }
            map[k] = g
            out[#out + 1] = g
        end
        g.n = g.n + 1
        g.pulls[#g.pulls + 1] = p
        g.healed = g.healed + (p.effective or 0)
        g.time = g.time + (p.duration or 0)
        g.best = math.max(g.best, PullRate(p))
        if p.died then g.deaths = g.deaths + 1 end
        g.last = math.max(g.last, p.date or 0)
        if p.zone and p.zone ~= "" then g.zones[p.zone] = true end
    end
    return out
end

-------------------------------------------------------------------------------
-- (2.2.0) Getting hit: hits counted, health / damage measured, and the
-- Spirit or HP5 the regen model needs to cover it (Insights.lua does the math).
-------------------------------------------------------------------------------
local GOOD, BAD, DIM = "|cff7fd99a", "|cffdb867a", "|cffa09c92"

local function Num(n)
    return TRM.FormatNumber(math.floor((n or 0) + 0.5))
end

-- "210" green when you had it, red when you didn't; "-" when unknown
local function Versus(need, had)
    if not need then return "-" end
    return ((had or 0) >= need and GOOD or BAD) .. need .. "|r"
end

local function NeedText(needSpirit, needHP5, hadSpirit, hadHP5)
    return string.format(L2("Spirit %s %s(%d)|r   HP5 %s %s(%d)|r", "Espírito %s %s(%d)|r   HP5 %s %s(%d)|r"),
        Versus(needSpirit, hadSpirit), DIM, math.floor(hadSpirit or 0), Versus(needHP5, hadHP5), DIM, math.floor(hadHP5 or 0))
end

local function BasisNote(tt, basis)
    if basis == "damage" then
        tt:AddLine(L2("Needed = damage taken per second: regen alone covers it.",
            "Necessário = dano levado por segundo: só a regen cobre tudo."), 0.7, 0.7, 0.7, true)
    elseif basis == "health" then
        tt:AddLine(L2("Needed = regen that ends the fight at the health you started with (same other heals: healer, potions). The game's damage meter had no number for this fight.",
            "Necessário = regen para terminar a luta com a vida do começo (com as mesmas outras curas: curandeiro, poções). O medidor de dano do jogo não deu número para esta luta."), 0.7, 0.7, 0.7, true)
    end
end

local function TipPull(tt, s)
    tt:AddLine(L2("Getting hit", "Levando golpes"), 1, 0.82, 0)
    if not s or (not s.hits and not s.dmg and not s.lost) then
        tt:AddLine(L2("Not measured: this fight was saved before 2.2.0, or the game didn't give the numbers.",
            "Não medido: esta luta foi salva antes da 2.2.0, ou o jogo não deu os números."), 0.7, 0.7, 0.7, true)
        return
    end
    local h = s.h
    if h then
        tt:AddDoubleLine(L2("Hits taken", "Golpes levados"), string.format(L2("%d  (%.1f a minute)", "%d  (%.1f por minuto)"), s.hits, s.hitsPerMin or 0), 0.85, 0.85, 0.85, 1, 1, 1)
        tt:AddDoubleLine(L2("  physical / critical / crushing", "  físicos / críticos / esmagadores"), string.format("%d / %d / %d", h.phys or 0, h.crit or 0, h.crush or 0), 0.7, 0.7, 0.7, 1, 1, 1)
        tt:AddDoubleLine(L2("  partly blocked", "  bloqueados em parte"), tostring(h.blockPart or 0), 0.7, 0.7, 0.7, 1, 1, 1)
        tt:AddDoubleLine(L2("Dodged / parried / missed", "Esquivas / aparos / erros"), string.format("%d / %d / %d", h.dodge or 0, h.parry or 0, h.miss or 0), 0.85, 0.85, 0.85, 1, 1, 1)
        tt:AddDoubleLine(L2("Fully blocked / no damage", "Bloqueados inteiros / sem dano"), string.format("%d / %d", h.block or 0, h.other or 0), 0.85, 0.85, 0.85, 1, 1, 1)
        if s.attacks > 0 then
            tt:AddDoubleLine(L2("Avoided (dodge + parry + miss)", "Evitados (esquiva + aparo + erro)"), string.format(L2("%d%% of %d attacks", "%d%% de %d ataques"), math.floor(s.avoided / s.attacks * 100 + 0.5), s.attacks), 0.85, 0.85, 0.85, 1, 1, 1)
        end
    else
        tt:AddLine(L2("Hits: not counted in this fight.", "Golpes: não contados nesta luta."), 0.7, 0.7, 0.7)
    end
    if s.dmg then
        tt:AddDoubleLine(L2("Damage taken (game's meter)", "Dano levado (medidor do jogo)"), string.format("%s  (%.1f/s)", Num(s.dmg), s.dtps), 0.85, 0.85, 0.85, 1, 1, 1)
        if s.dmg > 0 then
            tt:AddDoubleLine(L2("Healed by regen", "Curado pela regen"), string.format(L2("%s  (%d%% of the damage)", "%s  (%d%% do dano)"), Num(s.regen), math.floor(s.regen / s.dmg * 100 + 0.5)), 0.85, 0.85, 0.85, 1, 1, 1)
        end
    end
    if s.lost then
        tt:AddDoubleLine(L2("Health before -> after", "Vida antes -> depois"), Num(s.hpStart) .. " -> " .. Num(s.hpEnd), 0.85, 0.85, 0.85, 1, 1, 1)
        if not s.dmg then
            tt:AddLine(L2("Damage taken was at least the health lost: regen and heals hide the rest.",
                "O dano levado foi pelo menos a vida perdida: regen e curas escondem o resto."), 0.7, 0.7, 0.7, true)
        end
    end
    if s.needHPS then
        tt:AddLine(" ")
        tt:AddDoubleLine(L2("Regen needed", "Regen necessária"), string.format(L2("%.1f hp/s  (you had %.1f)", "%.1f hp/s  (você tinha %.1f)"), s.needHPS, s.potential / s.dur), 0.85, 0.85, 0.85, 1, 1, 1)
        if s.needSpirit then
            tt:AddDoubleLine(string.format(L2("Spirit, with your %d HP5", "Espírito, com seus %d de HP5"), math.floor(s.hadHP5 or 0)), Versus(s.needSpirit, s.hadSpirit) .. string.format(L2("  (you had %d)", "  (você tinha %d)"), math.floor(s.hadSpirit or 0)), 0.85, 0.85, 0.85, 1, 1, 1)
        else
            tt:AddLine(L2("Spirit: out of reach (no Spirit regen in combat unless you are a Troll).", "Espírito: fora de alcance (sem regen de Espírito em combate se não for Troll)."), 0.7, 0.7, 0.7, true)
        end
        tt:AddDoubleLine(string.format(L2("HP5, with your %d Spirit", "HP5, com seus %d de Espírito"), math.floor(s.hadSpirit or 0)), Versus(s.needHP5, s.hadHP5) .. string.format(L2("  (you had %d)", "  (você tinha %d)"), math.floor(s.hadHP5 or 0)), 0.85, 0.85, 0.85, 1, 1, 1)
        BasisNote(tt, s.basis)
    elseif s.covered then
        tt:AddLine(L2("You ended the fight with at least the health you started with.", "Você terminou a luta com pelo menos a vida do começo."), 0.5, 0.85, 0.6, true)
    end
    tt:AddLine(L2("The game hides each hit's amount: hits are counted, damage comes from health before and after or the game's damage meter.",
        "O jogo esconde o valor de cada golpe: os golpes são contados, o dano vem da vida antes e depois ou do medidor de dano do jogo."), 0.55, 0.55, 0.55, true)
end

local function TipAverage(tt, a, listed)
    tt:AddLine(L2("Getting hit, on average", "Levando golpes, na média"), 1, 0.82, 0)
    if not a then
        tt:AddLine(L2("No fight here has getting-hit numbers yet (fights from 2.2.0 on).", "Nenhuma luta aqui tem números de golpes ainda (lutas a partir da 2.2.0)."), 0.7, 0.7, 0.7, true)
        return
    end
    tt:AddDoubleLine(L2("Fights with numbers", "Lutas com números"), string.format(L2("%d of %d", "%d de %d"), a.fights, listed or a.fights), 0.85, 0.85, 0.85, 1, 1, 1)
    if a.hitsPerMin then
        tt:AddDoubleLine(L2("Hits a minute", "Golpes por minuto"), string.format("%.1f", a.hitsPerMin), 0.85, 0.85, 0.85, 1, 1, 1)
    end
    if a.avoidPct then
        tt:AddDoubleLine(L2("Avoided (dodge + parry + miss)", "Evitados (esquiva + aparo + erro)"), string.format(L2("%d%% of %d attacks", "%d%% de %d ataques"), math.floor(a.avoidPct * 100 + 0.5), a.attacks), 0.85, 0.85, 0.85, 1, 1, 1)
    end
    if a.dtps then
        tt:AddDoubleLine(L2("Damage taken per second", "Dano levado por segundo"), string.format(L2("%.1f  (%d fights)", "%.1f  (%d lutas)"), a.dtps, a.needFights or 0), 0.85, 0.85, 0.85, 1, 1, 1)
        if a.regenShare then
            tt:AddDoubleLine(L2("Healed by regen", "Curado pela regen"), string.format(L2("%d%% of the damage", "%d%% do dano"), math.floor(a.regenShare * 100 + 0.5)), 0.85, 0.85, 0.85, 1, 1, 1)
        end
    end
    if a.needHPS then
        tt:AddLine(" ")
        tt:AddDoubleLine(L2("Regen needed", "Regen necessária"), string.format("%.1f hp/s", a.needHPS), 0.85, 0.85, 0.85, 1, 1, 1)
        if a.needSpirit then
            tt:AddDoubleLine(string.format(L2("Spirit, with your %d HP5 now", "Espírito, com seus %d de HP5 de agora"), math.floor(a.haveHP5)), Versus(a.needSpirit, a.haveSpirit) .. string.format(L2("  (you have %d)", "  (você tem %d)"), math.floor(a.haveSpirit)), 0.85, 0.85, 0.85, 1, 1, 1)
        else
            tt:AddLine(L2("Spirit: out of reach (no Spirit regen in combat unless you are a Troll).", "Espírito: fora de alcance (sem regen de Espírito em combate se não for Troll)."), 0.7, 0.7, 0.7, true)
        end
        tt:AddDoubleLine(string.format(L2("HP5, with your %d Spirit now", "HP5, com seus %d de Espírito de agora"), math.floor(a.haveSpirit)), Versus(a.needHP5, a.haveHP5) .. string.format(L2("  (you have %d)", "  (você tem %d)"), math.floor(a.haveHP5)), 0.85, 0.85, 0.85, 1, 1, 1)
        BasisNote(tt, a.basis)
    end
    tt:AddLine(L2("Weighted by fight length; fights without numbers are left out.", "Pesado pela duração; lutas sem números ficam de fora."), 0.55, 0.55, 0.55, true)
end

local function AverageLine(a)
    if not a then
        return DIM .. L2("Getting hit: no numbers yet (new fights from 2.2.0 on)", "Levando golpes: sem números ainda (lutas novas a partir da 2.2.0)") .. "|r"
    end
    local parts = {}
    if a.hitsPerMin then parts[#parts + 1] = string.format(L2("%.1f hits/min", "%.1f golpes/min"), a.hitsPerMin) end
    if a.needHPS then
        if a.needSpirit then
            parts[#parts + 1] = string.format(L2("needs ~%s Spirit %s(%d)|r or ~%s HP5 %s(%d)|r", "precisa de ~%s Espírito %s(%d)|r ou ~%s HP5 %s(%d)|r"),
                Versus(a.needSpirit, a.haveSpirit), DIM, math.floor(a.haveSpirit), Versus(a.needHP5, a.haveHP5), DIM, math.floor(a.haveHP5))
        else
            parts[#parts + 1] = string.format(L2("needs ~%s HP5 %s(%d)|r", "precisa de ~%s HP5 %s(%d)|r"), Versus(a.needHP5, a.haveHP5), DIM, math.floor(a.haveHP5))
        end
    end
    if #parts == 0 then parts[1] = DIM .. "-|r" end
    return Skin.HEX.accent .. L2("Average:|r ", "Média:|r ") .. table.concat(parts, "  " .. DIM .. "/|r  ")
end

local function BuildPulls(page)
    local listW = 470
    -- (2.3.2) layout, top to bottom (all on a 4/8 px rhythm):
    --   y -4   four headline cards across the page (each opens its fight)
    --   y -56  left: view + filter, sort, getting-hit average strip, column
    --          header, the list, today's totals; right: the detail panel
    page.cards = {}
    for i = 1, 4 do
        local c = CreateFrame("Button", nil, page, Skin.TEMPLATE)
        c:SetHeight(44)
        if c.SetBackdrop then
            Skin.Rounded(c, 6)
            c:SetBackdropColor(Skin.IRON_2[1], Skin.IRON_2[2], Skin.IRON_2[3], 0.97)
            c:SetBackdropBorderColor(Skin.ROW_EDGE2[1], Skin.ROW_EDGE2[2], Skin.ROW_EDGE2[3], 1)
        end
        c.icon = c:CreateTexture(nil, "ARTWORK")
        c.icon:SetSize(28, 28)
        c.icon:SetPoint("LEFT", 8, 0)
        c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        c.head = Skin.Text(c, "GameFontDisableSmall")
        c.head:SetPoint("TOPLEFT", c.icon, "TOPRIGHT", 8, 1)
        c.head:SetPoint("RIGHT", -8, 0)
        c.head:SetWordWrap(false)
        c.value = Skin.Text(c, "GameFontHighlight")
        c.value:SetPoint("BOTTOMLEFT", c.icon, "BOTTOMRIGHT", 8, -1)
        c.value:SetPoint("RIGHT", -8, 0)
        c.value:SetWordWrap(false)
        c:SetScript("OnClick", function(self)
            if not self.pull then return end
            pullView = "fights"
            pullFilter = ""
            page.filter:SetText("")
            selectedPull = self.pull
            TRM:RefreshBook()
        end)
        -- the whole text shows in the tooltip (the card clips long names)
        c:SetScript("OnEnter", function(self)
            if not self.pull then return end
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:AddLine(self.head:GetText() or "", 1, 0.82, 0)
            GameTooltip:AddLine(self.value:GetText() or "", 1, 1, 1)
            GameTooltip:AddLine(L2("Click: open this fight", "Clique: abrir esta luta"), 0.7, 0.7, 0.7)
            GameTooltip:Show()
        end)
        c:SetScript("OnLeave", GameTooltip_Hide)
        page.cards[i] = c
    end
    local function PlaceCards(w)
        if not w or w < 200 then w = 900 end        -- no size yet at build time
        local cw = math.floor((w - 16 - 3 * 8) / 4)
        for i, c in ipairs(page.cards) do
            c:ClearAllPoints()
            c:SetPoint("TOPLEFT", 8 + (i - 1) * (cw + 8), -4)
            c:SetWidth(cw)
        end
    end
    PlaceCards(page:GetWidth())
    page:HookScript("OnSizeChanged", function(_, w) PlaceCards(w) end)
    page.summary = Skin.Text(page, "GameFontDisableSmall")
    page.summary:SetPoint("BOTTOMLEFT", 10, 8)
    page.summary:SetWidth(listW)
    page.summary:SetWordWrap(false)
    Skin.HoverText(page.summary)

    -- controls: view + filter on one row, sort under them
    page.view = Skin.Segmented(page, {
        { "fights", "Each fight", L2("Every saved pull, newest first", "Todas as lutas salvas, da mais nova para a mais antiga") },
        { "enemy", "By enemy", L2("One line per enemy: fights, total healed, best hp/s", "Uma linha por inimigo: lutas, total curado, melhor hp/s") },
        { "zone", "By zone", L2("One line per zone", "Uma linha por zona") },
    }, 86, function(k)
        pullView = k
        TRM:RefreshBook()
    end)
    page.view:SetPoint("TOPLEFT", 8, -56)
    page.filter = Skin.SearchBox(page, listW - page.view:GetWidth() - 8, L2("Filter: enemy or zone", "Filtro: inimigo ou zona"), function(t)
        pullFilter = t
        if page:IsShown() then TRM:RefreshBook() end
    end)
    page.filter:SetPoint("LEFT", page.view, "RIGHT", 8, 0)

    local sorts = { { "recent", "Recent" }, { "healed", "Most healed" }, { "hps", "Best hp/s" }, { "long", "Longest" } }
    page.sort = Skin.Segmented(page, sorts, 86, function(k)
        pullSort = k
        TRM:RefreshBook()
    end)
    page.sort:SetPoint("TOPLEFT", 8, -84)

    -- (2.2.0) getting hit, on average over the fights listed: a slim strip
    local strip = Skin.Fill(page, Skin.BOX[1], Skin.BOX[2], Skin.BOX[3], 0.7, "BACKGROUND")
    strip:SetPoint("TOPLEFT", 8, -112)
    strip:SetSize(listW, 20)
    page.hitAvg = Skin.Text(page, "GameFontHighlightSmall")
    page.hitAvg:SetPoint("LEFT", strip, "LEFT", 8, 0)
    page.hitAvg:SetWidth(listW - 16)
    page.hitAvg:SetWordWrap(false)
    local hov = CreateFrame("Frame", nil, page)
    hov:SetAllPoints(page.hitAvg)
    hov:EnableMouse(true)
    hov:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        TipAverage(GameTooltip, page.hitAvgData, page.hitAvgN)
        GameTooltip:Show()
    end)
    hov:SetScript("OnLeave", GameTooltip_Hide)

    -- column header (gold, with the filter match count) and its rule
    page.colL = Skin.Text(page, "GameFontNormalSmall")
    page.colL:SetPoint("TOPLEFT", 14, -140)
    page.colL:SetWidth(200)
    page.colL:SetWordWrap(false)
    page.colL:SetTextColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3])
    page.colR = Skin.Text(page, "GameFontDisableSmall", nil, "RIGHT")
    page.colR:SetPoint("TOPRIGHT", page, "TOPLEFT", 8 + listW - 11, -140)
    local colRule = Skin.Hairline(page, Skin.LINE, 1)
    colRule:SetPoint("TOPLEFT", 8, -156)
    colRule:SetWidth(listW)

    page.list = Skin.List(page, 22, 16, function(parent)
        local r = Skin.BarRow(parent, 22)
        r.when = Skin.Text(r.bar, "GameFontDisableSmall", nil, "RIGHT")
        r.when:SetPoint("RIGHT", r.right, "LEFT", -10, 0)
        r.left:SetPoint("RIGHT", r.when, "LEFT", -8, 0)
        r:SetScript("OnClick", function(self)
            if self.group then
                -- a group drills into its fights
                pullView = "fights"
                page.filter:SetText(self.group.key)
                selectedPull = nil
            else
                selectedPull = self.pull
            end
            TRM:RefreshBook()
        end)
        -- (2.2.0) getting hit for this fight, or the average of the group
        r:SetScript("OnEnter", function(self)
            if not (self.group or self.pull) or not TRM.HitSummary then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if self.group then
                GameTooltip:AddLine(self.group.label or "?", 1, 1, 1)
                TipAverage(GameTooltip, TRM:HitAverage(self.group.pulls), #self.group.pulls)
            else
                GameTooltip:AddLine(self.pull.name or "?", 1, 1, 1)
                TipPull(GameTooltip, TRM:HitSummary(self.pull))
            end
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", GameTooltip_Hide)
        return r
    end, function(r, e)
        local maxV = page.maxValue or 1
        if e.n then
            -- group row
            r.group, r.pull = e, nil
            local v = pullSort == "hps" and e.best or (pullSort == "long" and e.time or e.healed)
            r.bar:SetValue(maxV > 0 and v / maxV or 0)
            r.bar:SetStatusBarColor(e.deaths > 0 and 0.5 or Skin.ACCENT[1], e.deaths > 0 and 0.08 or Skin.ACCENT[2],
                e.deaths > 0 and 0.11 or Skin.ACCENT[3], 0.45)
            r.left:SetText(string.format(L2("%s  |cffa09c92%d fight%s|r%s", "%s  |cffa09c92%d luta%s|r%s"), e.label, e.n, e.n > 1 and "s" or "",
                e.deaths > 0 and ("  |cffdb867a" .. e.deaths .. L2(" died|r", (e.deaths > 1 and " mortes|r" or " morte|r"))) or ""))
            r.when:SetText(Ago(e.last))
            r.right:SetText(string.format(L2("%s  |cffa09c92/|r  |cff7fd99a%s|r  |cffa09c92best|r %.1f/s", "%s  |cffa09c92/|r  |cff7fd99a%s|r  |cffa09c92melhor|r %.1f/s"),
                TRM.FormatTime(e.time), TRM.FormatNumber(e.healed), e.best))
            return
        end
        r.group, r.pull = nil, e
        local p = e
        local v = pullSort == "hps" and PullRate(p) or (pullSort == "long" and p.duration or p.effective)
        r.bar:SetValue(maxV > 0 and v / maxV or 0)
        if p == selectedPull then
            r.bar:SetStatusBarColor(0.95, 0.75, 0.2, 0.6)
        elseif p.died then
            r.bar:SetStatusBarColor(0.50, 0.08, 0.11, 0.70)
        else
            r.bar:SetStatusBarColor(Skin.ACCENT[1], Skin.ACCENT[2], Skin.ACCENT[3], 0.45)
        end
        local extra = (p.enemyCount or 0) > 1 and (" |cffa09c92+" .. (p.enemyCount - 1) .. "|r") or ""
        local zone = (p.zone and p.zone ~= "" and not (p.name or ""):find(p.zone, 1, true)) and ("  |cffa09d96" .. p.zone .. "|r") or ""
        r.left:SetText(string.format("%s%s%s%s", p.died and "|cffdb867ax|r " or "", p.name or "?", extra, zone))
        r.when:SetText(Ago(p.date))
        r.right:SetText(string.format("%s  |cffa09c92/|r  |cff7fd99a%s|r  |cffa09c92/|r  %.1f/s",
            TRM.FormatTime(p.duration), TRM.FormatNumber(p.effective), PullRate(p)))
    end)
    page.list:SetPoint("TOPLEFT", 8, -162)
    page.list:SetPoint("BOTTOMLEFT", 8, 28)
    page.list:SetWidth(listW)

    page.empty = Skin.Text(page, "GameFontHighlight", nil, "CENTER")
    page.empty:SetPoint("TOP", page.list, "TOP", 0, -40)
    page.empty:SetWidth(listW - 40)
    page.empty:SetTextColor(Skin.BEIGE_DIM[1], Skin.BEIGE_DIM[2], Skin.BEIGE_DIM[3])

    -- detail panel: title, the three big numbers in a box, then blocks
    local d = Skin.Inset(page)
    d:SetPoint("TOPLEFT", listW + 20, -56)
    d:SetPoint("BOTTOMRIGHT", -8, 8)
    page.detail = d
    d.title = Skin.Text(d, "GameFontNormalLarge")
    d.title:SetPoint("TOPLEFT", 12, -12)
    d.title:SetPoint("RIGHT", -12, 0)
    d.title:SetWordWrap(false)
    d.title:SetTextColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3])
    Skin.HoverText(d.title)
    d.sub = Skin.Text(d, "GameFontDisableSmall")
    d.sub:SetPoint("TOPLEFT", d.title, "BOTTOMLEFT", 0, -4)
    d.sub:SetPoint("RIGHT", -12, 0)
    d.sub:SetWordWrap(false)
    Skin.HoverText(d.sub)

    -- the headline: healed, hp/s, time. One-line labels, full text on hover.
    d.bigBox = Skin.Fill(d, Skin.BOX[1], Skin.BOX[2], Skin.BOX[3], 0.7, "BACKGROUND")
    d.bigBox:SetPoint("TOPLEFT", 8, -56)
    d.bigBox:SetPoint("RIGHT", d, "RIGHT", -8, 0)
    d.bigBox:SetHeight(52)
    d.big = {}
    local labels = {
        { L2("Healed (est.)", "Curado (est.)"), L2("Healed by regen (estimated)", "Curado pela regen (estimado)") },
        { L2("Combat hp/s", "Hp/s em combate"), L2("Combat hp/s", "Hp/s em combate") },
        { L2("Combat time", "Tempo de combate"), L2("Combat time", "Tempo de combate") },
    }
    for i = 1, 3 do
        local col = CreateFrame("Frame", nil, d)
        col:SetSize(100, 44)
        col:SetPoint("TOPLEFT", 12 + (i - 1) * 104, -60)
        col:EnableMouse(true)
        col.v = Skin.Text(col, "GameFontHighlightLarge")
        col.v:SetFont("Fonts\\ARIALN.TTF", 22, "")
        col.v:SetPoint("TOPLEFT", 0, 0)
        col.l = Skin.Text(col, "GameFontDisableSmall")
        col.l:SetPoint("TOPLEFT", 0, -26)
        col.l:SetWidth(100)
        col.l:SetWordWrap(false)
        col.l:SetText(labels[i][1])
        col.full = labels[i][2]
        col:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(self.full, 1, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        col:SetScript("OnLeave", GameTooltip_Hide)
        d.big[i] = col
    end

    d.sections = {}
    local function Block(title, y, n)
        local h = Skin.Text(d, "GameFontNormal")
        h:SetPoint("TOPLEFT", 12, y)
        h:SetText(title)
        h:SetTextColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3])
        local rule = Skin.Hairline(d, Skin.LINE, 1)
        rule:SetPoint("TOPLEFT", 12, y - 16)
        rule:SetPoint("RIGHT", d, "RIGHT", -12, 0)
        d.sections[#d.sections + 1] = h
        d.sections[#d.sections + 1] = rule
        local lines = {}
        for i = 1, n do
            local l = Skin.Text(d, "GameFontHighlightSmall")
            l:SetPoint("TOPLEFT", 12, y - 22 - (i - 1) * 16)
            l:SetWidth(124)
            l:SetWordWrap(false)
            l:SetTextColor(Skin.BEIGE_DIM[1] + 0.1, Skin.BEIGE_DIM[2] + 0.1, Skin.BEIGE_DIM[3] + 0.1)
            local r = Skin.Text(d, "GameFontHighlightSmall", nil, "RIGHT")
            r:SetPoint("TOPRIGHT", -12, y - 22 - (i - 1) * 16)
            r:SetPoint("LEFT", l, "RIGHT", 4, 0)
            r:SetWordWrap(false)
            lines[i] = { l, r }
        end
        return lines
    end
    local y0 = -120
    d.regen = Block("Regen", y0, 4)
    -- (2.2.0) Spirit and HP5 share a line, to make room for "Getting hit"
    local yYou = y0 - 22 - 4 * 16 - 12
    d.you = Block(L2("You at the pull", "Você no início da luta"), yYou, 2)
    local yHit = yYou - 22 - 2 * 16 - 12
    d.hit = Block(L2("Getting hit", "Levando golpes"), yHit, 4)
    d.hitHover = CreateFrame("Frame", nil, d)
    d.hitHover:SetPoint("TOPLEFT", 12, yHit)
    d.hitHover:SetPoint("RIGHT", d, "RIGHT", -12, 0)
    d.hitHover:SetHeight(22 + 4 * 16)
    d.hitHover:EnableMouse(true)
    d.hitHover:SetScript("OnEnter", function(self)
        if not selectedPull or not TRM.HitSummary then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        TipPull(GameTooltip, TRM:HitSummary(selectedPull))
        GameTooltip:Show()
    end)
    d.hitHover:SetScript("OnLeave", GameTooltip_Hide)
    local y3 = yHit - 22 - 4 * 16 - 12
    local eh = Skin.Text(d, "GameFontNormal")
    eh:SetPoint("TOPLEFT", 12, y3)
    eh:SetText(L2("Enemies and buffs", "Inimigos e buffs"))
    eh:SetTextColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3])
    local er = Skin.Hairline(d, Skin.LINE, 1)
    er:SetPoint("TOPLEFT", 12, y3 - 16)
    er:SetPoint("RIGHT", d, "RIGHT", -12, 0)
    d.sections[#d.sections + 1] = eh
    d.sections[#d.sections + 1] = er
    d.extra = Skin.Text(d, "GameFontHighlightSmall")
    d.extra:SetPoint("TOPLEFT", 12, y3 - 24)
    d.extra:SetPoint("RIGHT", -12, 0)
    d.extra:SetPoint("BOTTOM", d, "BOTTOM", 0, 44)
    d.extra:SetJustifyV("TOP")
    d.extra:SetSpacing(3)

    -- actions along the bottom, under a rule: the safe one left, delete right
    local actionRule = Skin.Hairline(d, Skin.LINE, 1)
    actionRule:SetPoint("BOTTOMLEFT", 12, 38)
    actionRule:SetPoint("RIGHT", d, "RIGHT", -12, 0)
    d.actionRule = actionRule
    d.delete = Skin.Button(d, L2("Delete pull", "Apagar luta"), 100, 22, function()
        if not selectedPull then return end
        -- (1.8.6) asks first: a deleted pull can't come back
        local target = selectedPull
        TRM:Confirm(string.format(L2("Delete this pull (%s)? This can't be undone.", "Apagar esta luta (%s)? Não tem volta."), target.name or "?"), function()
            for i, p in ipairs(TRM.char.pulls) do
                if p == target then
                    table.remove(TRM.char.pulls, i)
                    break
                end
            end
            if selectedPull == target then selectedPull = nil end
            TRM:RefreshBook()
        end)
    end)
    d.delete:SetPoint("BOTTOMRIGHT", -12, 10)
    d.same = Skin.Button(d, L2("All fights vs this enemy", "Lutas contra este inimigo"), 190, 22, function()
        if not selectedPull then return end
        pullView = "fights"
        page.filter:SetText(selectedPull.name or "")
    end)
    d.same:SetPoint("BOTTOMLEFT", 12, 10)
end

local function SetLine(lines, i, left, right)
    lines[i][1]:SetText(left or "")
    lines[i][2]:SetText(right or "")
end

-- Open the Pulls tab filtered (used by the global search).
function TRM:ShowPullsFor(text, pull)
    pullView = "fights"
    selectedPull = pull
    self:OpenBook("pulls")
    local page = TRM.bookPages and TRM.bookPages.pulls
    if page and page.filter then page.filter:SetText(text or "") end
end

local function RefreshPulls(page)
    local pulls = TRM.char.pulls
    local fights = {}
    for i = 1, #pulls do
        if PullMatches(pulls[i], pullFilter) then fights[#fights + 1] = pulls[i] end
    end
    local items = fights
    if pullView ~= "fights" then items = GroupPulls(fights, pullView) end
    local grouped = pullView ~= "fights"
    local function val(e)
        if grouped then
            return pullSort == "hps" and e.best or (pullSort == "long" and e.time or (pullSort == "recent" and e.last or e.healed))
        end
        return pullSort == "hps" and PullRate(e) or (pullSort == "long" and (e.duration or 0) or (pullSort == "recent" and (e.date or 0) or (e.effective or 0)))
    end
    if pullSort ~= "recent" or grouped then
        table.sort(items, function(a, b) return val(a) > val(b) end)
    end
    local maxV = 0
    for _, e in ipairs(items) do
        local v = grouped and (pullSort == "hps" and e.best or (pullSort == "long" and e.time or e.healed))
            or (pullSort == "hps" and PullRate(e) or (pullSort == "long" and e.duration or e.effective))
        if v > maxV then maxV = v end
    end
    page.maxValue = maxV
    page.view:Select(pullView)
    page.sort:Select(pullSort)
    page.list.items = items
    page.list:Refresh()
    page.colL:SetText((grouped and (pullView == "zone" and L2("ZONE", "ZONA") or L2("ENEMY", "INIMIGO")) or L2("FIGHT", "LUTA"))
        .. (pullFilter ~= "" and ("  |cffa09c92" .. string.format(L2("%d of %d match", "%d de %d batem"), #fights, #pulls) .. "|r") or ""))
    page.colR:SetText(grouped and L2("TIME  /  HEALED  /  BEST", "TEMPO  /  CURADO  /  MELHOR") or L2("TIME  /  HEALED  /  HP/S", "TEMPO  /  CURADO  /  HP/S"))
    if #items == 0 then
        page.empty:SetText(#pulls == 0 and L2("No fights saved yet.\nFight something: each pull is saved when combat ends.",
                "Nenhuma luta salva ainda.\nLute com algo: cada luta é salva quando o combate acaba.")
            or (L2("Nothing matches \"", "Nada bate com \"") .. pullFilter .. L2("\".\nClear the filter to see every fight.", "\".\nLimpe o filtro para ver todas as lutas.")))
        page.empty:Show()
    else
        page.empty:Hide()
    end

    -- (2.2.0) getting hit, on average over the fights listed (filter applies)
    page.hitAvgData = TRM.HitAverage and TRM:HitAverage(fights) or nil
    page.hitAvgN = #fights
    page.hitAvg:SetText(AverageLine(page.hitAvgData))

    local s = TRM.session
    page.summary:SetText(string.format("" .. Skin.HEX.accent .. L2("Today|r  %d fights  |cffa09c92/|r  %s in combat  |cffa09c92/|r  |cff7fd99a%s|r healed      |cffa09c92%d fights saved|r",
            "Hoje|r  %d lutas  |cffa09c92/|r  %s em combate  |cffa09c92/|r  |cff7fd99a%s|r curado      |cffa09c92%d lutas salvas|r"),
        s.pulls, TRM.FormatTime(s.time), TRM.FormatNumber(s.effective), #pulls))

    -- (1.8.7) the four headlines, from every saved fight
    local longest, most, best, byName = nil, nil, nil, {}
    for _, f in ipairs(pulls) do
        if not longest or (f.duration or 0) > (longest.duration or 0) then longest = f end
        if not most or (f.effective or 0) > (most.effective or 0) then most = f end
        if (f.duration or 0) >= 10 and (not best or PullRate(f) > PullRate(best)) then best = f end
        if f.name then
            local g = byName[f.name] or { n = 0 }
            g.n = g.n + 1
            if not g.pull or (f.date or 0) > (g.pull.date or 0) then g.pull = f end
            byName[f.name] = g
        end
    end
    local foe, foeName
    for name, g in pairs(byName) do
        if not foe or g.n > foe.n then foe, foeName = g, name end
    end
    local cards = {
        { "Interface\\Icons\\INV_Misc_PocketWatch_01", L2("Longest fight", "Luta mais longa"), longest,
            longest and (TRM.FormatTime(longest.duration or 0) .. "  |cffa09c92" .. (longest.name or "?") .. "|r") },
        { "Interface\\Icons\\Spell_Nature_Rejuvenation", L2("Most healed by regen", "A regen que mais curou"), most,
            most and ("|cff7fd99a" .. TRM.FormatNumber(most.effective or 0) .. "|r  |cffa09c92" .. (most.name or "?") .. "|r") },
        { "Interface\\Icons\\Spell_Holy_DivineSpirit", L2("Best regen (10 s+ fights)", "Melhor regen (lutas 10 s+)"), best,
            best and (string.format("%.1f hp/s", PullRate(best)) .. "  |cffa09c92" .. (best.name or "?") .. "|r") },
        { "Interface\\Icons\\Ability_Warrior_BattleShout", L2("Enemy you fight most", "Inimigo mais enfrentado"), foe and foe.pull,
            foe and (foeName .. "  |cffa09c92" .. string.format(L2("%d fights", "%d lutas"), foe.n) .. "|r") },
    }
    for i, c in ipairs(page.cards) do
        local def = cards[i]
        c.icon:SetTexture(def[1])
        c.head:SetText(def[2])
        c.pull = def[3]
        c.value:SetText(def[4] or L2("|cffa09c92no fight yet|r", "|cffa09c92nenhuma luta ainda|r"))
    end

    local d = page.detail
    local p = selectedPull
    if not p or not PullMatches(p, pullFilter) then p = fights[1] end
    selectedPull = p
    if not p then
        d.title:SetText(L2("No fight selected", "Nenhuma luta escolhida"))
        d.sub:SetText(L2("Pick a fight on the left.", "Escolha uma luta à esquerda."))
        for i = 1, 3 do d.big[i]:Hide() end   -- (1.9.3) no fight: hide the three big numbers
        d.bigBox:Hide()
        for _, w in ipairs(d.sections) do w:Hide() end
        d.actionRule:Hide()
        for i = 1, 4 do SetLine(d.regen, i) end
        for i = 1, 2 do SetLine(d.you, i) end
        for i = 1, 4 do SetLine(d.hit, i) end
        d.extra:SetText("")
        d.delete:Hide()
        d.same:Hide()
        return
    end
    d.delete:Show()
    d.same:Show()
    d.bigBox:Show()
    for _, w in ipairs(d.sections) do w:Show() end
    d.actionRule:Show()
    d.title:SetText((p.died and L2("|cffdb867aDied:|r ", "|cffdb867aMorreu:|r ") or "") .. (p.name or "?"))
    -- (2.3.1) only the parts there are (no "-  -" when the zone is unknown)
    local subParts = { "#" .. (p.id or 0), date(L2("%b %d %H:%M", "%d/%m %H:%M"), p.date or 0) }
    if p.zone and p.zone ~= "" then subParts[#subParts + 1] = p.zone end
    if (p.level or 0) > 0 then subParts[#subParts + 1] = L2("level ", "nível ") .. p.level end
    d.sub:SetText(table.concat(subParts, "  -  "))
    for i = 1, 3 do d.big[i]:Show() end   -- (1.9.3)
    -- (1.9.3) a saved pull's healing is the model's estimate (the calibration
    -- at the time of that fight isn't kept, so it never claims "calibrated")
    d.big[1].v:SetText("|cff7fd99a" .. TRM.FormatNumber(p.effective) .. "|r")
    d.big[2].v:SetText(string.format("%.1f", p.combatHPS or p.avgHPS or 0))
    d.big[3].v:SetText(TRM.FormatTime(p.duration))
    local ticks = p.tickCount or math.floor((p.duration or 0) / 2)
    SetLine(d.regen, 1, L2("Ticks (every 2.02 s)", "Ticks (a cada 2,02 s)"), tostring(ticks))
    SetLine(d.regen, 2, L2("Healed per tick", "Curado por tick"), ticks > 0 and string.format("%.1f", p.effective / ticks) or "-")
    SetLine(d.regen, 3, L2("Per minute", "Por minuto"), TRM.FormatNumber((p.combatHPS or p.avgHPS or 0) * 60))
    if p.bloodrages then
        SetLine(d.regen, 4, "|cffdb867aBloodrage|r (" .. p.bloodrages .. "x)",
            string.format("|cffdb867a-%s regen|r", TRM.FormatNumber(p.bloodrageLost or 0)))
    else
        SetLine(d.regen, 4, "Bloodrage", L2("|cffa09c92none|r", "|cffa09c92nenhum|r"))
    end
    SetLine(d.you, 1, L2("Spirit / HP5", "Espírito / HP5"), string.format("%d / %d", math.floor(p.spirit or 0), math.floor(p.hp5 or 0)))
    SetLine(d.you, 2, L2("Spirit buffs", "Buffs de Espírito"), string.format("%d", p.buffCount or 0))
    -- (2.2.0) getting hit; "-" where this fight has no number (older saves)
    local hs = TRM.HitSummary and TRM:HitSummary(p)
    if hs and hs.hits then
        SetLine(d.hit, 1, L2("Hits taken", "Golpes levados"), string.format("%d  " .. DIM .. L2("(%.1f/min)|r", "(%.1f/min)|r"), hs.hits, hs.hitsPerMin or 0))
        SetLine(d.hit, 2, L2("Avoided", "Evitados"), hs.attacks > 0
            and string.format(L2("%d%%  " .. DIM .. "(%d of %d)|r", "%d%%  " .. DIM .. "(%d de %d)|r"), math.floor(hs.avoided / hs.attacks * 100 + 0.5), hs.avoided, hs.attacks) or "-")
    else
        SetLine(d.hit, 1, L2("Hits taken", "Golpes levados"), "-")
        SetLine(d.hit, 2, L2("Avoided", "Evitados"), "-")
    end
    if hs and hs.dmg then
        SetLine(d.hit, 3, L2("Damage taken", "Dano levado"), string.format("%s  " .. DIM .. "(%.1f/s)|r", Num(hs.dmg), hs.dtps)
            .. (hs.dmg > 0 and string.format(L2("  regen %d%%", "  regen %d%%"), math.floor(hs.regen / hs.dmg * 100 + 0.5)) or ""))
    elseif hs and hs.lost then
        SetLine(d.hit, 3, L2("Health lost", "Vida perdida"), hs.lost > 0
            and (Num(hs.lost) .. "  " .. DIM .. "(" .. Num(hs.hpStart) .. " -> " .. Num(hs.hpEnd) .. ")|r")
            or (GOOD .. L2("none", "nenhuma") .. "|r  " .. DIM .. "(" .. Num(hs.hpStart) .. " -> " .. Num(hs.hpEnd) .. ")|r"))
    else
        SetLine(d.hit, 3, L2("Damage taken", "Dano levado"), "-")
    end
    if hs and hs.needHPS then
        SetLine(d.hit, 4, L2("Needed (had)", "Precisa (tinha)"), NeedText(hs.needSpirit, hs.needHP5, hs.hadSpirit, hs.hadHP5))
    elseif hs and hs.covered then
        SetLine(d.hit, 4, L2("Needed", "Precisa"), GOOD .. L2("no health lost", "nenhuma vida perdida") .. "|r")
    else
        SetLine(d.hit, 4, L2("Needed (had)", "Precisa (tinha)"), "-")
    end
    local enemies = p.enemyNames and #p.enemyNames > 0 and table.concat(p.enemyNames, ", ") or "-"
    local buffs = p.buffs and #p.buffs > 0 and table.concat(p.buffs, ", ") or L2("none", "nenhum")
    d.extra:SetText("" .. Skin.HEX.accent .. L2("Enemies (", "Inimigos (") .. (p.enemyCount or 0) .. "):|r " .. enemies .. "\n" .. Skin.HEX.accent .. "Buffs:|r " .. buffs
        .. (p.target and ("\n" .. Skin.HEX.accent .. L2("Boss attempt:|r ", "Tentativa no chefe:|r ") .. p.target .. " - " .. (p.targetResult == "solo" and "|cff7fd99asolo|r" or L2("|cffdb867adied|r", "|cffdb867amorreu|r"))) or ""))
end

-- what the window and the other tabs call
BK.BuildPulls = BuildPulls
BK.RefreshPulls = RefreshPulls
