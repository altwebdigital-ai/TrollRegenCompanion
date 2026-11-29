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
            g = { key = k, label = k, n = 0, healed = 0, time = 0, best = 0, deaths = 0, last = 0, zones = {} }
            map[k] = g
            out[#out + 1] = g
        end
        g.n = g.n + 1
        g.healed = g.healed + (p.effective or 0)
        g.time = g.time + (p.duration or 0)
        g.best = math.max(g.best, PullRate(p))
        if p.died then g.deaths = g.deaths + 1 end
        g.last = math.max(g.last, p.date or 0)
        if p.zone and p.zone ~= "" then g.zones[p.zone] = true end
    end
    return out
end

local function BuildPulls(page)
    local listW = 470
    -- (1.8.7) the headlines first, in plain words: four cards across the top,
    -- each opens its fight. Today's totals moved under the list.
    page.cards = {}
    for i = 1, 4 do
        local c = CreateFrame("Button", nil, page, Skin.TEMPLATE)
        c:SetHeight(42)
        if c.SetBackdrop then
            Skin.Rounded(c, 6)
            c:SetBackdropColor(Skin.IRON_2[1], Skin.IRON_2[2], Skin.IRON_2[3], 0.97)
            c:SetBackdropBorderColor(Skin.ROW_EDGE2[1], Skin.ROW_EDGE2[2], Skin.ROW_EDGE2[3], 1)
        end
        c.icon = c:CreateTexture(nil, "ARTWORK")
        c.icon:SetSize(26, 26)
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
        c:SetScript("OnEnter", function(self)
            if not self.pull then return end
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:AddLine(self.head:GetText() or "", 1, 1, 1)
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
            c:SetPoint("TOPLEFT", 8 + (i - 1) * (cw + 8), -2)
            c:SetWidth(cw)
        end
    end
    PlaceCards(page:GetWidth())
    page:HookScript("OnSizeChanged", function(_, w) PlaceCards(w) end)
    page.summary = Skin.Text(page, "GameFontDisableSmall")
    page.summary:SetPoint("BOTTOMLEFT", 10, 6)
    page.summary:SetWidth(listW)
    page.summary:SetWordWrap(false)

    -- controls: view, filter, sort
    page.view = Skin.Segmented(page, {
        { "fights", "Each fight", L2("Every saved pull, newest first", "Todas as lutas salvas, da mais nova para a mais antiga") },
        { "enemy", "By enemy", L2("One line per enemy: fights, total healed, best hp/s", "Uma linha por inimigo: lutas, total curado, melhor hp/s") },
        { "zone", "By zone", L2("One line per zone", "Uma linha por zona") },
    }, 86, function(k)
        pullView = k
        TRM:RefreshBook()
    end)
    page.view:SetPoint("TOPLEFT", 8, -52)
    page.filter = Skin.SearchBox(page, listW - page.view:GetWidth() - 12, L2("Filter: enemy or zone", "Filtro: inimigo ou zona"), function(t)
        pullFilter = t
        if page:IsShown() then TRM:RefreshBook() end
    end)
    page.filter:SetPoint("LEFT", page.view, "RIGHT", 10, 0)

    local sorts = { { "recent", "Recent" }, { "healed", "Most healed" }, { "hps", "Best hp/s" }, { "long", "Longest" } }
    page.sort = Skin.Segmented(page, sorts, 86, function(k)
        pullSort = k
        TRM:RefreshBook()
    end)
    page.sort:SetPoint("TOPLEFT", 8, -78)
    page.sortHint = Skin.Text(page, "GameFontDisableSmall")
    page.sortHint:SetPoint("LEFT", page.sort, "RIGHT", 10, 0)

    -- column labels
    page.colL = Skin.Text(page, "GameFontDisableSmall")
    page.colL:SetPoint("TOPLEFT", 14, -106)
    page.colR = Skin.Text(page, "GameFontDisableSmall", nil, "RIGHT")
    page.colR:SetPoint("TOPRIGHT", page, "TOPLEFT", 8 + listW - 11, -106)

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
    page.list:SetPoint("TOPLEFT", 8, -122)
    page.list:SetPoint("BOTTOMLEFT", 8, 24)
    page.list:SetWidth(listW)

    page.empty = Skin.Text(page, "GameFontHighlight", nil, "CENTER")
    page.empty:SetPoint("TOP", page.list, "TOP", 0, -40)
    page.empty:SetWidth(listW - 40)
    page.empty:SetTextColor(Skin.BEIGE_DIM[1], Skin.BEIGE_DIM[2], Skin.BEIGE_DIM[3])

    -- detail panel, in blocks
    local d = Skin.Inset(page)
    d:SetPoint("TOPLEFT", listW + 20, -52)
    d:SetPoint("BOTTOMRIGHT", -8, 8)
    page.detail = d
    d.title = Skin.Text(d, "GameFontNormalLarge")
    d.title:SetPoint("TOPLEFT", 12, -12)
    d.title:SetPoint("RIGHT", -12, 0)
    d.title:SetWordWrap(false)
    d.title:SetTextColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3])
    d.sub = Skin.Text(d, "GameFontDisableSmall")
    d.sub:SetPoint("TOPLEFT", d.title, "BOTTOMLEFT", 0, -4)

    -- the headline: healed, hp/s, time
    d.big = {}
    local labels = { L2("Healed by regen (estimated)", "Curado pela regen (estimado)"), L2("Combat hp/s", "Hp/s em combate"), L2("Combat time", "Tempo de combate") }
    for i = 1, 3 do
        local col = CreateFrame("Frame", nil, d)
        col:SetSize(110, 40)
        col:SetPoint("TOPLEFT", 12 + (i - 1) * 118, -54)
        col.v = Skin.Text(col, "GameFontHighlightLarge")
        col.v:SetFont("Fonts\\ARIALN.TTF", 22, "")
        col.v:SetPoint("TOPLEFT", 0, 0)
        col.l = Skin.Text(col, "GameFontDisableSmall")
        col.l:SetPoint("TOPLEFT", 0, -24)
        col.l:SetWidth(112)   -- (1.9.3) the longer label wraps inside its column
        col.l:SetJustifyH("LEFT")
        col.l:SetText(labels[i])
        d.big[i] = col
    end

    local function Block(title, y, n)
        local h = Skin.Text(d, "GameFontNormal")
        h:SetPoint("TOPLEFT", 12, y)
        h:SetText(title)
        h:SetTextColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3])
        local rule = Skin.Hairline(d, Skin.LINE, 1)
        rule:SetPoint("TOPLEFT", 12, y - 16)
        rule:SetPoint("RIGHT", d, "RIGHT", -12, 0)
        local lines = {}
        for i = 1, n do
            local l = Skin.Text(d, "GameFontHighlightSmall")
            l:SetPoint("TOPLEFT", 12, y - 22 - (i - 1) * 16)
            l:SetTextColor(Skin.BEIGE_DIM[1] + 0.1, Skin.BEIGE_DIM[2] + 0.1, Skin.BEIGE_DIM[3] + 0.1)
            local r = Skin.Text(d, "GameFontHighlightSmall", nil, "RIGHT")
            r:SetPoint("TOPRIGHT", -12, y - 22 - (i - 1) * 16)
            lines[i] = { l, r }
        end
        return lines
    end
    d.regen = Block("Regen", -104, 4)
    d.you = Block(L2("You at the pull", "Você no início da luta"), -104 - 22 - 4 * 16 - 14, 3)
    local y3 = -104 - 2 * (22 + 14) - 7 * 16
    local eh = Skin.Text(d, "GameFontNormal")
    eh:SetPoint("TOPLEFT", 12, y3)
    eh:SetText(L2("Enemies and buffs", "Inimigos e buffs"))
    eh:SetTextColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3])
    local er = Skin.Hairline(d, Skin.LINE, 1)
    er:SetPoint("TOPLEFT", 12, y3 - 16)
    er:SetPoint("RIGHT", d, "RIGHT", -12, 0)
    d.extra = Skin.Text(d, "GameFontHighlightSmall")
    d.extra:SetPoint("TOPLEFT", 12, y3 - 24)
    d.extra:SetPoint("RIGHT", -12, 0)
    d.extra:SetPoint("BOTTOM", d, "BOTTOM", 0, 36)
    d.extra:SetJustifyV("TOP")
    d.extra:SetSpacing(3)

    d.delete = Skin.Button(d, L2("Delete pull", "Apagar luta"), 96, 20, function()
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
    d.delete:SetPoint("BOTTOMRIGHT", -10, 10)
    d.same = Skin.Button(d, L2("All fights vs this enemy", "Todas as lutas contra este inimigo"), 170, 20, function()
        if not selectedPull then return end
        pullView = "fights"
        page.filter:SetText(selectedPull.name or "")
    end)
    d.same:SetPoint("BOTTOMLEFT", 10, 10)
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
    page.colL:SetText(grouped and (pullView == "zone" and L2("ZONE", "ZONA") or L2("ENEMY", "INIMIGO")) or L2("FIGHT", "LUTA"))
    page.colR:SetText(grouped and L2("TIME  /  HEALED  /  BEST", "TEMPO  /  CURADO  /  MELHOR") or L2("TIME  /  HEALED  /  HP/S", "TEMPO  /  CURADO  /  HP/S"))
    page.sortHint:SetText(pullFilter ~= "" and string.format(L2("%d of %d fights match", "%d de %d lutas batem com o filtro"), #fights, #pulls) or "")
    if #items == 0 then
        page.empty:SetText(#pulls == 0 and L2("No fights saved yet.\nFight something: each pull is saved when combat ends.",
                "Nenhuma luta salva ainda.\nLute com algo: cada luta é salva quando o combate acaba.")
            or (L2("Nothing matches \"", "Nada bate com \"") .. pullFilter .. L2("\".\nClear the filter to see every fight.", "\".\nLimpe o filtro para ver todas as lutas.")))
        page.empty:Show()
    else
        page.empty:Hide()
    end

    local s = TRM.session
    page.summary:SetText(string.format("" .. Skin.HEX.accent .. L2("Today|r  %d fights  |cff7e7c77/|r  %s in combat  |cff7e7c77/|r  |cff7fd99a%s|r healed      |cffa09c92%d fights saved|r",
            "Hoje|r  %d lutas  |cff7e7c77/|r  %s em combate  |cff7e7c77/|r  |cff7fd99a%s|r curado      |cffa09c92%d lutas salvas|r"),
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
        { "Interface\\Icons\\Spell_Holy_DivineSpirit", L2("Best regen (fights of 10 s+)", "Melhor regen (lutas de 10 s+)"), best,
            best and (string.format("%.1f hp/s", PullRate(best)) .. "  |cffa09c92" .. (best.name or "?") .. "|r") },
        { "Interface\\Icons\\Ability_Warrior_BattleShout", L2("Enemy you fight most", "Inimigo que você mais enfrenta"), foe and foe.pull,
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
        for i = 1, 4 do SetLine(d.regen, i) end
        for i = 1, 3 do SetLine(d.you, i) end
        d.extra:SetText("")
        d.delete:Hide()
        d.same:Hide()
        return
    end
    d.delete:Show()
    d.same:Show()
    d.title:SetText((p.died and L2("|cffdb867aDied:|r ", "|cffdb867aMorreu:|r ") or "") .. (p.name or "?"))
    d.sub:SetText(string.format(L2("#%d  -  %s  -  %s  -  level %d", "#%d  -  %s  -  %s  -  nível %d"), p.id or 0, date(L2("%b %d %H:%M", "%d/%m %H:%M"), p.date or 0), p.zone or "", p.level or 0))
    for i = 1, 3 do d.big[i]:Show() end   -- (1.9.3)
    -- (1.9.3) a saved pull's healing is the model's estimate (the calibration
    -- at the time of that fight isn't kept, so it never claims "calibrated")
    d.big[1].l:SetText(L2("Healed by regen (estimated)", "Curado pela regen (estimado)"))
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
    SetLine(d.you, 1, L2("Spirit", "Espírito"), tostring(p.spirit or 0))
    SetLine(d.you, 2, "HP5", tostring(p.hp5 or 0))
    SetLine(d.you, 3, L2("Spirit buffs", "Buffs de Espírito"), string.format("%d", p.buffCount or 0))
    local enemies = p.enemyNames and #p.enemyNames > 0 and table.concat(p.enemyNames, ", ") or "-"
    local buffs = p.buffs and #p.buffs > 0 and table.concat(p.buffs, ", ") or L2("none", "nenhum")
    d.extra:SetText("" .. Skin.HEX.accent .. L2("Enemies (", "Inimigos (") .. (p.enemyCount or 0) .. "):|r " .. enemies .. "\n" .. Skin.HEX.accent .. "Buffs:|r " .. buffs
        .. (p.target and ("\n" .. Skin.HEX.accent .. L2("Boss attempt:|r ", "Tentativa no chefe:|r ") .. p.target .. " - " .. (p.targetResult == "solo" and "|cff7fd99asolo|r" or L2("|cffdb867adied|r", "|cffdb867amorreu|r"))) or ""))
end

-- what the window and the other tabs call
BK.BuildPulls = BuildPulls
BK.RefreshPulls = RefreshPulls
