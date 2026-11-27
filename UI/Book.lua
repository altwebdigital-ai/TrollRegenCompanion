-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local Skin = TRM.Skin

-- Log window with four tabs: Pulls (Details-style history), Buffs, Gear, BiS Set.

local BW, BH = 1200, 700            -- default size; the window can be resized
local MIN_W, MIN_H = 1080, 680      -- Home stacks regen, Appearance and Target farm on the left
local book
local tabs = {}
local pages = {}

-- Random-suffix rolls that carry Spirit, for a gear-tab slot key or a BiS
-- panel key, at `level`. Returns the Spirit range text or nil.
local SUFFIX_KEY = { MainHand = "OneHand", OffHand = "Shield" }
local function SuffixRoll(key, level)
    if TRM.db.showSuffixHints == false then return nil end     -- Options -> Gear list
    local size = TRM.Guide.SuffixSize[SUFFIX_KEY[key] or key]
    if not size then return nil end
    for _, band in ipairs(TRM.Guide.SuffixRolls) do
        if level >= band[1] and level <= band[2] then
            local v = band[size]
            return (v and v ~= "-") and v or nil
        end
    end
end
local SUFFIX_NAMES = "|cff1eff00\"...of the Whale\"|r (Stamina + Spirit)  or  |cff1eff00\"...of the Boar\"|r (Strength + Spirit)"

local function Header(parent, text, x, y)
    local fs = Skin.Text(parent, "GameFontNormal")
    fs:SetPoint("TOPLEFT", x, y)
    fs:SetText(text)
    return fs
end

-------------------------------------------------------------------------------
-- Pulls page: every fight, or grouped by enemy or by zone; a text filter;
-- a detail panel in clear blocks.
-------------------------------------------------------------------------------
local pullSort = "recent"
local pullView = "fights"         -- fights | enemy | zone
local pullFilter = ""
local selectedPull

local function PullRate(p)
    return (p.duration and p.duration > 0) and (p.effective / p.duration) or 0
end

local function Ago(t)
    if not t or t == 0 then return "" end
    local s = time() - t
    if s < 3600 then return math.max(1, math.floor(s / 60)) .. "m ago" end
    if s < 86400 then return math.floor(s / 3600) .. "h ago" end
    return math.floor(s / 86400) .. "d ago"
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
        local k = by == "zone" and (p.zone ~= "" and p.zone or "Unknown zone") or (p.name or "?")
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
    page.summary = Skin.Text(page, "GameFontHighlight")
    page.summary:SetPoint("TOPLEFT", 8, -4)
    page.summary:SetPoint("RIGHT", -8, 0)
    page.summary:SetWordWrap(false)

    -- controls: view, filter, sort
    page.view = Skin.Segmented(page, {
        { "fights", "Each fight", "Every saved pull, newest first" },
        { "enemy", "By enemy", "One line per enemy: fights, total healed, best hp/s" },
        { "zone", "By zone", "One line per zone" },
    }, 86, function(k)
        pullView = k
        TRM:RefreshBook()
    end)
    page.view:SetPoint("TOPLEFT", 8, -28)
    page.filter = Skin.SearchBox(page, listW - page.view:GetWidth() - 12, "Filter: enemy or zone", function(t)
        pullFilter = t
        if page:IsShown() then TRM:RefreshBook() end
    end)
    page.filter:SetPoint("LEFT", page.view, "RIGHT", 10, 0)

    local sorts = { { "recent", "Recent" }, { "healed", "Most healed" }, { "hps", "Best hp/s" }, { "long", "Longest" } }
    page.sort = Skin.Segmented(page, sorts, 86, function(k)
        pullSort = k
        TRM:RefreshBook()
    end)
    page.sort:SetPoint("TOPLEFT", 8, -54)
    page.sortHint = Skin.Text(page, "GameFontDisableSmall")
    page.sortHint:SetPoint("LEFT", page.sort, "RIGHT", 10, 0)

    -- column labels
    page.colL = Skin.Text(page, "GameFontDisableSmall")
    page.colL:SetPoint("TOPLEFT", 14, -82)
    page.colR = Skin.Text(page, "GameFontDisableSmall", nil, "RIGHT")
    page.colR:SetPoint("TOPRIGHT", page, "TOPLEFT", 8 + listW - 11, -82)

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
            r.left:SetText(string.format("%s  |cff8a8578%d fight%s|r%s", e.label, e.n, e.n > 1 and "s" or "",
                e.deaths > 0 and ("  |cffd06050" .. e.deaths .. " died|r") or ""))
            r.when:SetText(Ago(e.last))
            r.right:SetText(string.format("%s  |cff8a8578/|r  |cff7fd99a%s|r  |cff8a8578best|r %.1f/s",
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
        local extra = (p.enemyCount or 0) > 1 and (" |cff8a8578+" .. (p.enemyCount - 1) .. "|r") or ""
        local zone = (p.zone and p.zone ~= "" and not (p.name or ""):find(p.zone, 1, true)) and ("  |cff6f6a60" .. p.zone .. "|r") or ""
        r.left:SetText(string.format("%s%s%s%s", p.died and "|cffd06050x|r " or "", p.name or "?", extra, zone))
        r.when:SetText(Ago(p.date))
        r.right:SetText(string.format("%s  |cff8a8578/|r  |cff7fd99a%s|r  |cff8a8578/|r  %.1f/s",
            TRM.FormatTime(p.duration), TRM.FormatNumber(p.effective), PullRate(p)))
    end)
    page.list:SetPoint("TOPLEFT", 8, -98)
    page.list:SetPoint("BOTTOMLEFT", 8, 24)
    page.list:SetWidth(listW)

    page.empty = Skin.Text(page, "GameFontHighlight", nil, "CENTER")
    page.empty:SetPoint("TOP", page.list, "TOP", 0, -40)
    page.empty:SetWidth(listW - 40)
    page.empty:SetTextColor(Skin.BEIGE_DIM[1], Skin.BEIGE_DIM[2], Skin.BEIGE_DIM[3])

    -- detail panel, in blocks
    local d = Skin.Inset(page)
    d:SetPoint("TOPLEFT", listW + 20, -28)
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
    local labels = { "Regen healed", "Combat hp/s", "Combat time" }
    for i = 1, 3 do
        local col = CreateFrame("Frame", nil, d)
        col:SetSize(110, 40)
        col:SetPoint("TOPLEFT", 12 + (i - 1) * 118, -54)
        col.v = Skin.Text(col, "GameFontHighlightLarge")
        col.v:SetFont("Fonts\\ARIALN.TTF", 22, "")
        col.v:SetPoint("TOPLEFT", 0, 0)
        col.l = Skin.Text(col, "GameFontDisableSmall")
        col.l:SetPoint("TOPLEFT", 0, -24)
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
    d.you = Block("You at the pull", -104 - 22 - 4 * 16 - 14, 3)
    local y3 = -104 - 2 * (22 + 14) - 7 * 16
    local eh = Skin.Text(d, "GameFontNormal")
    eh:SetPoint("TOPLEFT", 12, y3)
    eh:SetText("Enemies and buffs")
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

    d.delete = Skin.Button(d, "Delete pull", 96, 20, function()
        if not selectedPull then return end
        for i, p in ipairs(TRM.char.pulls) do
            if p == selectedPull then
                table.remove(TRM.char.pulls, i)
                break
            end
        end
        selectedPull = nil
        TRM:RefreshBook()
    end)
    d.delete:SetPoint("BOTTOMRIGHT", -10, 10)
    d.same = Skin.Button(d, "All fights vs this enemy", 170, 20, function()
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
    page.colL:SetText(grouped and (pullView == "zone" and "ZONE" or "ENEMY") or "FIGHT")
    page.colR:SetText(grouped and "TIME  /  HEALED  /  BEST" or "TIME  /  HEALED  /  HP/S")
    page.sortHint:SetText(pullFilter ~= "" and string.format("%d of %d fights match", #fights, #pulls) or "")
    if #items == 0 then
        page.empty:SetText(#pulls == 0 and "No fights saved yet.\nFight something: each pull is saved when combat ends."
            or ("Nothing matches \"" .. pullFilter .. "\".\nClear the filter to see every fight."))
        page.empty:Show()
    else
        page.empty:Hide()
    end

    local s = TRM.session
    page.summary:SetText(string.format("" .. Skin.HEX.accent .. "Today|r  %d fights  |cff55524c/|r  %s in combat  |cff55524c/|r  |cff7fd99a%s|r healed      |cff8a8578%d fights saved|r",
        s.pulls, TRM.FormatTime(s.time), TRM.FormatNumber(s.effective), #pulls))

    local d = page.detail
    local p = selectedPull
    if not p or not PullMatches(p, pullFilter) then p = fights[1] end
    selectedPull = p
    if not p then
        d.title:SetText("No fight selected")
        d.sub:SetText("Pick a fight on the left.")
        for i = 1, 3 do d.big[i].v:SetText("-") end
        for i = 1, 4 do SetLine(d.regen, i) end
        for i = 1, 3 do SetLine(d.you, i) end
        d.extra:SetText("")
        d.delete:Hide()
        d.same:Hide()
        return
    end
    d.delete:Show()
    d.same:Show()
    d.title:SetText((p.died and "|cffd06050Died:|r " or "") .. (p.name or "?"))
    d.sub:SetText(string.format("#%d  -  %s  -  %s  -  level %d", p.id or 0, date("%b %d %H:%M", p.date or 0), p.zone or "", p.level or 0))
    d.big[1].v:SetText("|cff7fd99a" .. TRM.FormatNumber(p.effective) .. "|r")
    d.big[2].v:SetText(string.format("%.1f", p.combatHPS or p.avgHPS or 0))
    d.big[3].v:SetText(TRM.FormatTime(p.duration))
    local ticks = p.tickCount or math.floor((p.duration or 0) / 2)
    SetLine(d.regen, 1, "Ticks (every 2.02 s)", tostring(ticks))
    SetLine(d.regen, 2, "Healed per tick", ticks > 0 and string.format("%.1f", p.effective / ticks) or "-")
    SetLine(d.regen, 3, "Per minute", TRM.FormatNumber((p.combatHPS or p.avgHPS or 0) * 60))
    if p.bloodrages then
        SetLine(d.regen, 4, "|cffd06050Bloodrage|r (" .. p.bloodrages .. "x)",
            string.format("|cffd06050-%s regen|r", TRM.FormatNumber(p.bloodrageLost or 0)))
    else
        SetLine(d.regen, 4, "Bloodrage", "|cff8a8578none|r")
    end
    SetLine(d.you, 1, "Spirit", tostring(p.spirit or 0))
    SetLine(d.you, 2, "HP5", tostring(p.hp5 or 0))
    SetLine(d.you, 3, "Spirit buffs", string.format("%d", p.buffCount or 0))
    local enemies = p.enemyNames and #p.enemyNames > 0 and table.concat(p.enemyNames, ", ") or "-"
    local buffs = p.buffs and #p.buffs > 0 and table.concat(p.buffs, ", ") or "none"
    d.extra:SetText("" .. Skin.HEX.accent .. "Enemies (" .. (p.enemyCount or 0) .. "):|r " .. enemies .. "\n" .. Skin.HEX.accent .. "Buffs:|r " .. buffs
        .. (p.target and ("\n" .. Skin.HEX.accent .. "Boss attempt:|r " .. p.target .. " - " .. (p.targetResult == "solo" and "|cff7fd99asolo|r" or "|cffd06050died|r")) or ""))
end

-------------------------------------------------------------------------------
-- Buffs page
-------------------------------------------------------------------------------
local function BuildBuffs(page)
    page.summary = Skin.Text(page, "GameFontHighlightSmall")
    page.summary:SetPoint("TOPLEFT", 8, -6)
    page.summary:SetPoint("RIGHT", -8, 0)
    page.toggle = Skin.Button(page, "Show optional", 100, 16, function()
        TRM.db.showOptional = not TRM.db.showOptional
        TRM:MarkBuffsDirty()
        TRM:ScanBuffs()
        TRM:OnBuffsChanged()
    end)
    page.toggle:SetPoint("TOPRIGHT", -8, -20)
    -- Bloodrage warning along the bottom
    local br = CreateFrame("Frame", nil, page)
    br:SetPoint("BOTTOMLEFT", 8, 4)
    br:SetPoint("BOTTOMRIGHT", -8, 4)
    br:SetHeight(34)
    br.bg = Skin.Fill(br, 0.45, 0.06, 0.04, 0.35)
    br.bg:SetAllPoints()
    br.icon = br:CreateTexture(nil, "ARTWORK")
    br.icon:SetSize(28, 28)
    br.icon:SetPoint("LEFT", 4, 0)
    br.icon:SetTexture("Interface\\Icons\\Ability_Racial_BloodRage")
    br.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    br.title = Skin.Text(br, "GameFontNormalLarge")
    br.title:SetPoint("LEFT", br.icon, "RIGHT", 8, 0)
    br.title:SetText("|cffff5a4aBloodrage|r")
    br.text = Skin.Text(br, "GameFontHighlight")
    br.text:SetPoint("LEFT", br.title, "RIGHT", 10, 0)
    br.text:SetPoint("RIGHT", -6, 0)
    br.text:SetJustifyH("LEFT")
    br.text:SetText("turns off ALL Spirit regen for 10 sec after each cast, before or mid pull. Only HP5 keeps ticking.")
    page.bloodrage = br

    page.rows = {}
    for i = 1, 11 do
        local r = CreateFrame("Button", nil, page)
        r:SetHeight(24)
        r:SetPoint("TOPLEFT", 8, -40 - (i - 1) * 26)
        r:SetPoint("RIGHT", page, "RIGHT", -8, 0)
        r.bg = Skin.Fill(r, 1, 1, 1, 0.04)
        r.bg:SetAllPoints()
        r.icon = Skin.Icon(r, 22)
        r.icon:SetPoint("LEFT", 2, 0)
        r.icon:EnableMouse(false)
        r.label = Skin.Text(r, "GameFontNormal")
        r.label:SetPoint("LEFT", r.icon, "RIGHT", 8, 0)
        r.label:SetWidth(150)
        r.status = Skin.Text(r, "GameFontHighlightSmall")
        r.status:SetPoint("LEFT", r.label, "RIGHT", 6, 0)
        r.status:SetPoint("RIGHT", -8, 0)
        r.status:SetWordWrap(false)
        r:SetScript("OnEnter", function(self)
            if not self.cat then return end
            TRM:BuffTooltip(self.cat, self)
            if self.cat.options then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine("All options:", 1, 0.82, 0)
                local lvl = UnitLevel("player")
                for _, o in ipairs(self.cat.options) do
                    local ok = o[2] <= lvl
                    GameTooltip:AddDoubleLine(string.format("%s (%d)", o[1], o[2]), o[3],
                        ok and 1 or 0.5, ok and 1 or 0.5, ok and 1 or 0.5, 0.6, 0.9, 0.6)
                end
                GameTooltip:Show()
            end
        end)
        r:SetScript("OnLeave", GameTooltip_Hide)
        page.rows[i] = r
    end
end

local function RefreshBuffs(page)
    TRM:ScanBuffs()
    local state = TRM.buffState
    local cats = TRM:VisibleCategories()
    local spirit, base, pos = TRM:GetSpirit()
    local hp5, gear5, buff5 = TRM:GetHP5()
    local m = TRM:Current()
    page.summary:SetText(string.format("Spirit %d  (base %d, gear/enchants %d, buffs +%d)    HP5 %d  (gear %d, buffs %d)    +%d buff Spirit = +%.1f combat hp/s",
        spirit, base - 0, math.max(0, spirit - base - pos), pos, hp5, gear5, buff5, pos, pos * m.hpsPerSpiritCombat))
    page.toggle:SetText(TRM.db.showOptional and "Hide optional" or "Show optional")
    for i, r in ipairs(page.rows) do
        local cat = cats[i]
        r.cat = cat
        if cat then
            local s = state[cat.key]
            local on = s and s.have
            r.icon.tex:SetTexture((s and s.auras[1] and s.auras[1].icon) or cat.icon)
            r.icon.tex:SetDesaturated(not on)
            r.label:SetText(cat.label .. (cat.optional and " |cff777777(optional)|r" or ""))
            if on and s.auras[1] then
                local a = s.auras[1]
                local left = (a.expires and a.expires > 0) and (" - " .. TRM.FormatTime(a.expires - GetTime()) .. " left") or ""
                r.status:SetText("|cff3fe08aActive:|r " .. a.name .. left)
                r.bg:SetVertexColor(0.2, 0.9, 0.4, 0.07)
            elseif on then
                r.status:SetText("|cff3fe08aActive|r " .. (cat.note or ""))
                r.bg:SetVertexColor(0.2, 0.9, 0.4, 0.07)
            else
                local best = TRM:BestOption(cat)
                r.status:SetText("|cffff5a4dMissing|r" .. (best and ("  ->  " .. best[1] .. " |cff999999(" .. best[3] .. ")|r") or ""))
                r.bg:SetVertexColor(1, 0.3, 0.3, 0.06)
            end
            r:Show()
        else
            r:Hide()
        end
    end
end

-------------------------------------------------------------------------------
-- Gear page
-------------------------------------------------------------------------------
local selectedSlot = 1

local function GearToggle(page, label, w, key, tip)
    local b = Skin.Button(page, label, w, 18, function()
        local g = TRM:GearSettings()
        g[key] = not g[key]
        TRM.gearIndex = nil
        TRM:RefreshGearTab()
    end, tip)
    b.key = key
    return b
end

local function GearRowTooltip(self)
    local it = self.item
    if not it then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if it.static then
        -- the game doesn't know this item yet: show our stored tooltip
        local r, g, b = 0, 0.44, 0.87
        if TRM.API.GetItemQualityColor then r, g, b = TRM.API.GetItemQualityColor(it.quality or 3) end
        GameTooltip:AddLine(it.name, r, g, b)
        if it.bind == 1 then GameTooltip:AddLine("Binds when picked up", 1, 1, 1) end
        GameTooltip:AddDoubleLine(_G[it.known.loc or ""] or "", it.armorType or "", 1, 1, 1, 1, 1, 1)
        if it.armor > 0 then GameTooltip:AddLine(it.armor .. " Armor", 1, 1, 1) end
        for _, st in ipairs({ { "str", "Strength" }, { "agi", "Agility" }, { "sta", "Stamina" }, { "spi", "Spirit" } }) do
            if (it[st[1]] or 0) > 0 then GameTooltip:AddLine("+" .. it[st[1]] .. " " .. st[2], 1, 1, 1) end
        end
        if it.hitPct > 0 then GameTooltip:AddLine("Equip: Improves your chance to hit by " .. it.hitPct .. "%.", 0.12, 1, 0) end
        if it.hp5 > 0 then GameTooltip:AddLine("Equip: Restores " .. it.hp5 .. " health per 5 sec.", 0.12, 1, 0) end
        if it.reqLevel > 0 then GameTooltip:AddLine("Requires Level " .. it.reqLevel, 1, 1, 1) end
        GameTooltip:AddLine("(Your game hasn't been sent this item yet; stats from our item list.)", 0.6, 0.6, 0.6, true)
    else
        GameTooltip:SetHyperlink("item:" .. it.id)
    end
    GameTooltip:AddLine(" ")
    if it.source then
        GameTooltip:AddDoubleLine("Source", it.source, 1, 0.82, 0, 1, 1, 1)
    end
    GameTooltip:AddDoubleLine("Regen warrior score", string.format("%.1f", it.score or 0), 1, 0.82, 0, 1, 1, 1)
    local parts = {}
    if (it.dps or 0) > 0 then parts[#parts + 1] = string.format("%.1f DPS (x%.1f)", it.dps, TRM:Weights().dps) end
    if it.spi > 0 then parts[#parts + 1] = it.spi .. " Spi" end
    if it.hp5 > 0 then parts[#parts + 1] = it.hp5 .. " HP5 (= " .. it.hp5 * 2 .. " Spi)" end
    if it.sta > 0 then parts[#parts + 1] = it.sta .. " Sta" end
    if it.str > 0 then parts[#parts + 1] = it.str .. " Str" end
    if it.agi > 0 then parts[#parts + 1] = it.agi .. " Agi" end
    if (it.hit or 0) + (it.hitPct or 0) > 0 then parts[#parts + 1] = "Hit" end
    GameTooltip:AddLine(table.concat(parts, ", "), 0.7, 0.7, 0.7, true)
    if it.estimated then
        GameTooltip:AddLine("No required level (likely a quest reward): level shown is the item level.", 0.6, 0.6, 0.6, true)
    end
    GameTooltip:AddLine("|cffffd100Left-click:|r make this the slot's target", 1, 1, 1)
    GameTooltip:AddLine("|cffffd100Right-click:|r " .. (it.hidden and "unhide" or "hide this item"), 1, 1, 1)
    GameTooltip:Show()
end

local function BuildGear(page)
    page.summary = Skin.Text(page, "GameFontHighlightSmall")
    page.summary:SetPoint("TOPLEFT", 8, -6)
    page.summary:SetPoint("RIGHT", -8, 0)
    page.summary2 = Skin.Text(page, "GameFontDisableSmall")
    page.summary2:SetPoint("TOPLEFT", 8, -20)
    page.summary2:SetPoint("RIGHT", -8, 0)

    page.slots = {}
    for i, slot in ipairs(TRM.Slots) do
        local r = Skin.BarRow(page, 20)
        r:SetPoint("TOPLEFT", 32, -40 - (i - 1) * 22)
        r:SetWidth(212)
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(20, 20)
        r.icon:SetPoint("RIGHT", r, "LEFT", -3, 0)
        r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        r.slotIndex = i
        r:SetScript("OnClick", function(self)
            selectedSlot = self.slotIndex
            TRM:RefreshGearTab()
        end)
        page.slots[i] = r
    end

    -- sort buttons
    local sortLabel = Skin.Text(page, "GameFontNormalSmall")
    sortLabel:SetPoint("TOPLEFT", 262, -44)
    sortLabel:SetText("Sort:")
    page.sortBtns = {}
    local prev = sortLabel
    for _, def in ipairs(TRM.GEAR_SORTS) do
        local b = Skin.Button(page, def[2], def[1] == "bind" and 76 or 58, 18, function()
            TRM:GearSettings().sort = def[1]
            TRM:RefreshGearTab()
        end)
        b:SetPoint("LEFT", prev, "RIGHT", 4, 0)
        b.key = def[1]
        page.sortBtns[#page.sortBtns + 1] = b
        prev = b
    end
    page.raidBtn = GearToggle(page, "Raids", 54, "raids", "Show raid loot (MC, Onyxia, ZG, BWL, AQ, Naxx, world bosses)")
    page.raidBtn:SetPoint("LEFT", prev, "RIGHT", 10, 0)
    -- filter toggles
    page.toggles = {
        GearToggle(page, "Hide above level", 112, "hideAbove", "Only list items you can use now"),
        GearToggle(page, "HP5 gear", 70, "hp5", "Include HP5 items (1 HP5 counts as 2 Spirit)"),
        GearToggle(page, "Show hidden", 86, "showHidden", "Show items you hid (right-click to unhide)"),
    }
    page.toggles[1]:SetPoint("TOPLEFT", 262, -66)
    page.toggles[2]:SetPoint("LEFT", page.toggles[1], "RIGHT", 4, 0)
    page.toggles[3]:SetPoint("LEFT", page.toggles[2], "RIGHT", 4, 0)
    page.typesBtn = Skin.Button(page, "Types...", 64, 18, function()
        if TRM.OpenOptions then
            book:Hide()             -- the options panel opens underneath otherwise
            TRM:OpenOptions("weapons")
        end
    end, "Choose which weapon and armor types are listed (Options -> Troll Regen Companion -> Weapons and armor)")
    page.typesBtn:SetPoint("LEFT", page.toggles[3], "RIGHT", 4, 0)
    page.autoBtn = Skin.Button(page, "Best for level", 104, 18, function()
        local slot = TRM.Slots[selectedSlot]
        TRM:GearSettings().targets[slot.key] = nil
        TRM:RefreshGearTab()
    end, "Clear your pick for this slot and use the best item for your level")
    page.autoBtn:SetPoint("LEFT", page.typesBtn, "RIGHT", 4, 0)

    page.items = Skin.List(page, 36, 9, function(parent)
        local r = Skin.ItemRow(parent, 36)
        r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        r:SetScript("OnEnter", GearRowTooltip)
        r:SetScript("OnLeave", GameTooltip_Hide)
        r:SetScript("OnClick", function(self, mouse)
            local it = self.item
            if not it then return end
            if IsModifiedClick("CHATLINK") and it.link and ChatEdit_InsertLink then
                ChatEdit_InsertLink(it.link)
                return
            end
            local g = TRM:GearSettings()
            local slot = TRM.Slots[selectedSlot]
            if mouse == "RightButton" then
                g.hidden[it.id] = not g.hidden[it.id] or nil
                if g.targets[slot.key] == it.id then g.targets[slot.key] = nil end
            else
                g.targets[slot.key] = (g.targets[slot.key] ~= it.id) and it.id or nil
            end
            TRM:RefreshGearTab()
            GearRowTooltip(self)
        end)
        return r
    end, function(r, item)
        r.item = item
        r:SetStar(item.id)
        local lvl = UnitLevel("player")
        r.bar:SetValue((item.score or 0) / (page.maxScore or 1))
        if item.hidden then
            r.bar:SetStatusBarColor(0.3, 0.3, 0.3, 0.12)
        elseif item.id == page.targetId then
            r.bar:SetStatusBarColor(0.95, 0.75, 0.2, 0.28)
        elseif item.level <= lvl then
            r.bar:SetStatusBarColor(Skin.ACCENT[1], Skin.ACCENT[2], Skin.ACCENT[3], 0.16)
        else
            r.bar:SetStatusBarColor(0.4, 0.4, 0.4, 0.12)
        end
        local qr, qg, qb, hex = 1, 1, 1, "ffffffff"
        if TRM.API.GetItemQualityColor then
            local cr, cg, cb, h = TRM.API.GetItemQualityColor(item.quality or 1)
            if cr then qr, qg, qb = cr, cg, cb end
            hex = h or hex
        end
        if item.hidden then hex = "ff777777" end
        r.icon:SetTexture(item.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        r.icon:SetDesaturated(item.hidden and true or false)
        r.iconBorder:SetVertexColor(qr, qg, qb, 1)
        local mark = item.id == page.targetId and "|TInterface\\RaidFrame\\ReadyCheck-Ready:14|t " or ""
        r.left:SetText(string.format("%s|c%s%s|r", mark, hex, item.name or "?"))
        -- detail line: level (grey when above you), where it comes from, armor type
        local lvColor = item.level <= lvl and "ffffffff" or "ffff6060"
        local parts = { string.format("|c%slvl %s%d|r", lvColor, item.estimated and "~" or "", item.level) }
        if item.source then parts[#parts + 1] = "|cffc8a060" .. item.source .. "|r" end
        if item.armorType == "Mail" or item.armorType == "Leather" then parts[#parts + 1] = item.armorType end
        if item.hidden then parts[#parts + 1] = "hidden" end
        r.sub:SetText(table.concat(parts, "  -  "))
        r.right:SetText(string.format("|cffffd100%.0f|r", item.score or 0))
        local stats = {}
        if (item.dps or 0) > 0 then stats[#stats + 1] = string.format("%.1f dps", item.dps) end
        stats[#stats + 1] = "|cff3fe08a" .. item.spi .. " spi|r"
        if item.hp5 > 0 then stats[#stats + 1] = "|cff3fe08a" .. item.hp5 .. " hp5|r" end
        if (item.sta or 0) > 0 then stats[#stats + 1] = item.sta .. " sta" end
        r.right2:SetText(table.concat(stats, "  "))
    end)
    page.items:SetPoint("TOPLEFT", 262, -92)
    page.items:SetPoint("BOTTOMRIGHT", -8, 104)

    page.notes = Skin.Text(page, "GameFontHighlightSmall")
    page.notes:SetPoint("TOPLEFT", page.items, "BOTTOMLEFT", 0, -20)
    page.notes:SetPoint("RIGHT", -10, 0)
    page.notes:SetJustifyV("TOP")
    page.notes:SetHeight(80)
    page.notes:SetSpacing(2)
end

function TRM:RefreshGearTab()
    local page = pages.gear
    if not page or not page:IsShown() then
        return
    end
    self:Safe("gear tab", TRM.RefreshGearTabUnsafe, self)
end

-- Which equipped weapon types belong to each weapon row, and a stand-in icon.
local ROW_LOCS = {
    OneHand = { INVTYPE_WEAPON = true, INVTYPE_WEAPONMAINHAND = true },
    TwoHand = { INVTYPE_2HWEAPON = true },
    SecondaryHand = { INVTYPE_WEAPON = true, INVTYPE_WEAPONOFFHAND = true },
    Shield = { INVTYPE_SHIELD = true },
}
local ROW_ICONS = {
    OneHand = "Interface\\Icons\\INV_Sword_04",
    TwoHand = "Interface\\Icons\\INV_Sword_39",
    SecondaryHand = "Interface\\Icons\\INV_Sword_05",
    Shield = "Interface\\Icons\\INV_Shield_06",
}

function TRM:RefreshGearTabUnsafe()
    local page = pages.gear
    local g = self:GearSettings()
    local level = UnitLevel("player")
    local _, waiting = self:BuildGearIndex()
    local equipped, total = self:EquippedSpirit()
    local spirit = self:GetSpirit()
    local m = self:Current()
    page.summary:SetText(string.format("Spirit from gear: |cff3fe08a%d|r    Total Spirit: |cffffffff%d|r    Combat regen: |cffffffff%s|r per minute",
        total, spirit, TRM.FormatNumber(m.combatPerMin)))
    local status = ""
    if TRM.Scanner then
        local pct, found, done = TRM.Scanner:Progress()
        if not done then
            status = string.format("|cffffd100Scanning game data: %d%% (%d found)|r   ", pct, found)
        elseif waiting > 0 then
            status = string.format("|cffffd100loading %d item names...|r   ", waiting)
        end
    end
    page.summary2:SetText(status .. "Score = Spirit + 2x HP5 + 0.75 Sta + 0.6 Str + 0.5 Agi + hit/crit, weapons + 3x DPS (/trm weight)")

    for _, b in ipairs(page.sortBtns) do b:SetSelected(b.key == g.sort) end
    for _, b in ipairs(page.toggles) do b:SetSelected(g[b.key] and true or false) end
    page.raidBtn:SetSelected(g.raids and true or false)

    for i, slot in ipairs(TRM.Slots) do
        local r = page.slots[i]
        local eq = equipped[slot.key]
        local best = self:BestForSlot(slot, level)
        local bestScore = best and best.score or 0
        r.bar:SetValue(bestScore > 0 and math.min(1, eq.score / bestScore) or (eq.score > 0 and 1 or 0))
        if i == selectedSlot then
            r.bar:SetStatusBarColor(0.95, 0.75, 0.2, 0.55)
        elseif bestScore > eq.score + 0.5 then
            r.bar:SetStatusBarColor(0.55, 0.09, 0.12, 0.75)
        else
            r.bar:SetStatusBarColor(Skin.ACCENT[1], Skin.ACCENT[2], Skin.ACCENT[3], 0.45)
        end
        r.left:SetText(slot.label .. (g.targets[slot.key] and " |TInterface\\RaidFrame\\ReadyCheck-Ready:11|t" or ""))
        -- Weapon rows share an inventory slot: only show the equipped item's
        -- icon when it is that kind of weapon, else the row's best item, greyed.
        local tex = GetInventoryItemTexture("player", slot.inv)
        if tex and ROW_LOCS[slot.key] then
            local link = GetInventoryItemLink("player", slot.inv)
            local GetInstant = GetItemInfoInstant or (C_Item and C_Item.GetItemInfoInstant)
            local loc = link and GetInstant and select(4, GetInstant(link))
            if not (loc and ROW_LOCS[slot.key][loc]) then tex = nil end
        end
        local shown = tex or (best and best.icon) or ROW_ICONS[slot.key]
        r.icon:SetTexture(shown or "Interface\\PaperDoll\\UI-Backpack-EmptySlot")
        r.icon:SetDesaturated(not tex)
        local up = bestScore > eq.score + 0.5 and string.format("  |cffff8060(+%.0f)|r", bestScore - eq.score) or ""
        r.right:SetText(string.format("%.0f / %.0f%s", eq.score, bestScore, up))
    end

    local slot = TRM.Slots[selectedSlot]
    local best, nextUp, manual = self:BestForSlot(slot, level)
    page.targetId = best and best.id
    local list = self:GearList(slot, true)
    local maxScore = 1
    for _, it in ipairs(list) do if (it.score or 0) > maxScore then maxScore = it.score end end
    page.maxScore = maxScore
    page.items.items = list
    page.items:Refresh()
    page.autoBtn:SetSelected(not manual)

    local notes = {}
    if best then
        notes[#notes + 1] = string.format("|cff3fe08aTarget now%s:|r %s (score %.0f, %d spi%s, lvl %s%d)%s",
            manual and " (your pick)" or "", best.name, best.score or 0, best.spi,
            best.hp5 > 0 and (", " .. best.hp5 .. " hp5") or "", best.estimated and "~" or "", best.level,
            best.source and ("  |cffaaaaaa" .. best.source .. "|r") or "")
    end
    if nextUp then
        notes[#notes + 1] = string.format("|cffffd100Next upgrade:|r %s (score %.0f, lvl %s%d)", nextUp.name,
            self:ItemScore(nextUp), nextUp.estimated and "~" or "", nextUp.level)
    end
    local roll = SuffixRoll(slot.key, level)
    if roll then
        notes[#notes + 1] = string.format("|cffffd100Spirit suffixes:|r %s  ->  |cff3fe08a%s Spirit|r on this slot at your level",
            SUFFIX_NAMES, roll)
    end
    local ench = TRM.Guide.Enchants[slot.key]
    if ench then
        local parts = {}
        for _, e in ipairs(ench) do parts[#parts + 1] = string.format("%s +%d", e[1], e[2]) end
        notes[#notes + 1] = "|cffaaaaaaEnchants:|r " .. table.concat(parts, ", ")
    end
    page.notes:SetText(table.concat(notes, "\n"))
end

-------------------------------------------------------------------------------
-- BiS Set page: a character panel wearing the best item for each slot
-------------------------------------------------------------------------------
local PAPER_LEFT = { "Head", "Neck", "Shoulder", "Back", "Chest", "Wrist" }
local PAPER_RIGHT = { "Hands", "Waist", "Legs", "Feet", "Finger0", "Finger1", "Trinket0", "Trinket1" }
local SET_ORDER = {}
for _, k in ipairs(PAPER_LEFT) do SET_ORDER[#SET_ORDER + 1] = k end
for _, k in ipairs(PAPER_RIGHT) do SET_ORDER[#SET_ORDER + 1] = k end
for _, k in ipairs({ "MainHand", "OffHand", "Ranged" }) do SET_ORDER[#SET_ORDER + 1] = k end
local SET_LABELS = { MainHand = "Main Hand", OffHand = "Off Hand" }
local EMPTY_TEX = {
    Head = "Head", Neck = "Neck", Shoulder = "Shoulder", Back = "Chest", Chest = "Chest",
    Wrist = "Wrists", Hands = "Hands", Waist = "Waist", Legs = "Legs", Feet = "Feet",
    Finger0 = "Finger", Finger1 = "Finger", Trinket0 = "Trinket", Trinket1 = "Trinket",
    MainHand = "MainHand", OffHand = "SecondaryHand", Ranged = "Ranged",
}
-- The three sets the tab offers. All of them rank by in-combat regen.
local BIS_PRESETS = {
    { "combat", "Combat regen", "Best regen while fighting: HP5 counts at its in-combat worth" },
    { "noepic", "No epics", "Best combat regen using only rare and lower items" },
    { "hit", "Hit cap", "Best combat regen that still reaches 6% hit (level 62 dungeon bosses)" },
    { "current", "Current gear", "What you are wearing now, to compare against the sets" },
}
local PAPER_INV = { Head = 1, Neck = 2, Shoulder = 3, Back = 15, Chest = 5, Wrist = 9, Hands = 10,
    Waist = 6, Legs = 7, Feet = 8, Finger0 = 11, Finger1 = 12, Trinket0 = 13, Trinket1 = 14,
    MainHand = 16, OffHand = 17, Ranged = 18 }

local function SlotByKey(key)
    for i, s in ipairs(TRM.Slots) do
        if s.key == key then return s, i end
    end
end

function TRM:BisSettings()
    local g = self:GearSettings()
    g.bisWeapon = g.bisWeapon or "1h"
    g.bisPreset = g.bisPreset or "combat"
    g.bisMode = "combat"
    g.bisNoEpic = g.bisPreset == "noepic" or nil
    g.bisHitCap = g.bisPreset == "hit" and 6 or nil
    return g
end

-- How much one item is worth in the chosen mode.
local function BisValue(it, mode, m)
    if mode == "score" then
        return TRM:ItemScore(it)
    end
    local perSpirit = mode == "combat" and m.hpsPerSpiritCombat or m.hpsPerSpiritOOC
    local hp5Worth = perSpirit > 0 and (0.2 / perSpirit) or 2
    -- small tie-break on the overall score so equal-regen items pick the stronger one
    return it.spi + it.hp5 * hp5Worth + TRM:ItemScore(it) * 0.001
end

-- Which item list a panel slot draws from.
local function PoolFor(key, g)
    if key == "Finger0" or key == "Finger1" then return "Finger", key end
    if key == "Trinket0" or key == "Trinket1" then return "Trinket", key end
    if key == "MainHand" then
        if g.bisWeapon == "2h" then return "TwoHand", "TwoHand" end
        return "OneHand", "OneHand"
    end
    if key == "OffHand" then return "Shield", "Shield" end
    return key, key
end

-- Items for one panel slot, best first, at or below your level.
function TRM:BisCandidates(key)
    local g = self:BisSettings()
    if key == "OffHand" and g.bisWeapon == "2h" then return {} end
    local index = self:BuildGearIndex()
    local level = UnitLevel("player")
    local m = self:Model(100, 0)
    local otherFaction = UnitFactionGroup("player") == "Horde" and "Stormpike" or "Frostwolf"
    local out = {}
    for _, it in ipairs(index[(PoolFor(key, g))] or {}) do
        if not g.hidden[it.id] and it.level <= level
            and not (g.bisNoEpic and (it.quality or 0) >= 4)
            and not self:RaidHidden(it)
            and not (level >= 40 and it.armorType == "Mail")   -- plate from 40 on
            and not (level >= TRM.LEATHER_MAX_LEVEL and it.armorType == "Leather" and g.capLeather)
            and self:ItemTypeAllowed(it)
            and not (it.name or ""):find(otherFaction) then
            it.bisValue = BisValue(it, g.bisMode, m)
            out[#out + 1] = it
        end
    end
    table.sort(out, function(a, b) return a.bisValue > b.bisValue end)
    return out
end

-- Picks the set. Returns { [paperKey] = item } plus totals. Your own swaps
-- (g.bisPicks) win over the automatic choice.
-- What the player has on now, in the same shape as a built set.
function TRM:CurrentGearSet()
    local set, spi, hp5, hit = {}, 0, 0, 0
    local GetInfo = TRM.API.GetItemInfo
    for key, inv in pairs(PAPER_INV) do
        local link = GetInventoryItemLink("player", inv)
        if link then
            local it = self:LinkStats(link)
            local name, _, quality = GetInfo(link)
            local id = tonumber(link:match("item:(%d+)"))
            it.id, it.link, it.name, it.quality = id, link, name or "?", quality
            it.icon = GetInventoryItemTexture("player", inv)
            local known = id and self.gearIndexById and self.gearIndexById[id]
            it.source = (known and known.source) or (id and TRM.SourceFor and TRM.SourceFor(id))
            it.current = true
            set[key] = it
            spi, hp5, hit = spi + (it.spi or 0), hp5 + (it.hp5 or 0), hit + (it.hitPct or 0)
        end
    end
    return set, spi, hp5, {}, hit
end

function TRM:BuildBisSet()
    local g = self:BisSettings()
    if g.bisPreset == "current" then return self:CurrentGearSet() end
    g.bisPicks = g.bisPicks or {}
    local level = UnitLevel("player")
    local function pick(key, skipId)
        local list = self:BisCandidates(key)
        local want = g.bisPicks[key .. (key == "MainHand" and g.bisWeapon or "")]
        if want then
            for _, it in ipairs(list) do
                if it.id == want then return it, true end
            end
        end
        if g.bisMode == "score" then
            local _, gearKey = PoolFor(key, g)
            local slot = SlotByKey(gearKey)
            local best = slot and self:BestForSlot(slot, level)
            if best and best.id ~= skipId then return best end
        end
        for _, it in ipairs(list) do
            if it.id ~= skipId then return it end
        end
    end
    local set, mine = {}, {}
    local function put(key, skipId)
        local it, own = pick(key, skipId)
        set[key], mine[key] = it, own
        return it
    end
    for _, key in ipairs({ "Head", "Neck", "Shoulder", "Back", "Chest", "Wrist", "Hands", "Waist", "Legs", "Feet", "Ranged" }) do
        put(key)
    end
    local r1 = put("Finger0")
    put("Finger1", r1 and r1.id)
    local t1 = put("Trinket0")
    put("Trinket1", t1 and t1.id)
    put("MainHand")
    if g.bisWeapon ~= "2h" then put("OffHand") end
    if g.bisHitCap then self:ApplyHitCap(set, mine, g) end
    local spi, hp5, hit = 0, 0, 0
    for _, it in pairs(set) do
        spi, hp5, hit = spi + (it.spi or 0), hp5 + (it.hp5 or 0), hit + (it.hitPct or 0)
    end
    return set, spi, hp5, mine, hit
end

-- Hit cap: swap in hit pieces where they cost the least regen until the set
-- reaches g.bisHitCap percent. Small search over slots, in tenths of a percent.
function TRM:ApplyHitCap(set, mine, g)
    local m = self:Model(100, 0)
    local function val(it)
        it.bisValue = it.bisValue or BisValue(it, g.bisMode, m)
        return it.bisValue
    end
    local groups = {}
    local function single(key)
        if not set[key] and #self:BisCandidates(key) == 0 then return end
        if mine[key] then
            groups[#groups + 1] = { keys = { key }, opts = { { set[key] } } }
            return
        end
        local opts, seen = {}, {}
        local function add(it)
            if it and not seen[it.id] then
                seen[it.id] = true
                opts[#opts + 1] = { it }
            end
        end
        add(set[key])
        for _, it in ipairs(self:BisCandidates(key)) do
            if (it.hitPct or 0) > 0 then add(it) end
        end
        groups[#groups + 1] = { keys = { key }, opts = opts }
    end
    local function pair(k1, k2)
        if mine[k1] or mine[k2] then        -- your swaps stay put
            single(k1); single(k2)
            return
        end
        local list, cand, seen = self:BisCandidates(k1), {}, {}
        for i, it in ipairs(list) do
            if (i <= 4 or (it.hitPct or 0) > 0) and not seen[it.id] then
                seen[it.id] = true
                cand[#cand + 1] = it
            end
        end
        local opts = {}
        for i = 1, #cand do
            for j = i + 1, #cand do opts[#opts + 1] = { cand[i], cand[j] } end
        end
        if #opts == 0 and cand[1] then opts[1] = { cand[1] } end
        if #opts > 0 then groups[#groups + 1] = { keys = { k1, k2 }, opts = opts } end
    end
    for _, key in ipairs({ "Head", "Neck", "Shoulder", "Back", "Chest", "Wrist", "Hands", "Waist", "Legs", "Feet", "Ranged", "MainHand" }) do
        single(key)
    end
    if g.bisWeapon ~= "2h" then single("OffHand") end
    pair("Finger0", "Finger1")
    pair("Trinket0", "Trinket1")

    -- best value for each hit total
    local dp = { [0] = { v = 0, picks = {} } }
    for gi, grp in ipairs(groups) do
        local nd = {}
        for h, st in pairs(dp) do
            for oi, opt in ipairs(grp.opts) do
                local hh, vv = h, st.v
                for _, it in ipairs(opt) do
                    hh = hh + math.floor((it.hitPct or 0) * 10 + 0.5)
                    vv = vv + val(it)
                end
                if hh > 200 then hh = 200 end
                if not nd[hh] or nd[hh].v < vv then
                    local picks = {}
                    for k, v in pairs(st.picks) do picks[k] = v end
                    picks[gi] = oi
                    nd[hh] = { v = vv, picks = picks }
                end
            end
        end
        dp = nd
    end
    local cap = g.bisHitCap * 10
    local best, bestH, topH
    for h, st in pairs(dp) do
        if h >= cap and (not best or st.v > best.v) then best, bestH = st, h end
        if not topH or h > topH then topH = h end
    end
    best = best or dp[topH]          -- cap out of reach: take the most hit there is
    if not best then return end
    for gi, grp in ipairs(groups) do
        local opt = grp.opts[best.picks[gi] or 1]
        for i, key in ipairs(grp.keys) do
            set[key] = opt[i]
        end
    end
end

function TRM:SetBisPick(key, id)
    local g = self:BisSettings()
    g.bisPicks = g.bisPicks or {}
    g.bisPicks[key .. (key == "MainHand" and g.bisWeapon or "")] = id
    self:RefreshBisTab()
end

-------------------------------------------------------------------------------
-- Slot picker: click a slot on the BiS panel to try other items in it
-------------------------------------------------------------------------------
local picker
local PICK_ROWS = 12

local function CreatePicker()
    picker = Skin.Panel("TrollRegenCompanionBisPicker", UIParent, 330, PICK_ROWS * 19 + 64, 0.97)
    picker:SetFrameStrata("DIALOG")
    picker:SetClampedToScreen(true)
    picker:EnableMouse(true)
    picker:Hide()
    tinsert(UISpecialFrames, "TrollRegenCompanionBisPicker")
    picker.title = Skin.Text(picker, "GameFontNormal")
    picker.title:SetPoint("TOPLEFT", 10, -8)
    local close = Skin.CloseButton(picker, function() picker:Hide() end)
    close:SetPoint("TOPRIGHT", -2, -2)
    picker.hint = Skin.Text(picker, "GameFontDisableSmall")
    picker.hint:SetPoint("TOPLEFT", 10, -24)
    picker.hint:SetText("HP/s vs your current pick: combat / out of combat")
    picker.list = Skin.List(picker, 18, PICK_ROWS, function(parent)
        local r = Skin.BarRow(parent, 18)
        r:SetScript("OnEnter", function(self)
            if not self.item then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if self.item.static then
                GameTooltip:AddLine(self.item.name, 0, 0.44, 0.87)
            else
                GameTooltip:SetHyperlink("item:" .. self.item.id)
            end
            if self.item.source then
                GameTooltip:AddDoubleLine("Source", self.item.source, 1, 0.82, 0, 1, 1, 1)
            end
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", GameTooltip_Hide)
        r:SetScript("OnClick", function(self)
            if self.item then
                TRM:SetBisPick(picker.key, self.item.id)
                picker:Hide()
            end
        end)
        return r
    end, function(r, it)
        r.item = it
        local cur = picker.current
        local m = picker.model
        local dSpi = it.spi - (cur and cur.spi or 0)
        local dHp5 = it.hp5 - (cur and cur.hp5 or 0)
        local dc = dSpi * m.hpsPerSpiritCombat * picker.spiritMult + dHp5 / 5
        local dr = dSpi * m.hpsPerSpiritOOC * picker.spiritMult + dHp5 / 5
        local function fmt(v)
            if math.abs(v) < 0.05 then return "|cff9999990.0|r" end
            return string.format(v > 0 and "|cff3fe08a+%.1f|r" or "|cffff6060%.1f|r", v)
        end
        local hex = "ffffffff"
        if TRM.API.GetItemQualityColor then
            local _, _, _, h = TRM.API.GetItemQualityColor(it.quality or 1)
            hex = h or hex
        end
        local icon = it.icon and ("|T" .. it.icon .. ":14:14:0:0:64:64:5:59:5:59|t ") or ""
        local mark = (cur and cur.id == it.id) and "|TInterface\\RaidFrame\\ReadyCheck-Ready:13|t " or ""
        local src = it.source and (" |cffc8a060" .. (it.source:match(",%s*(.+)$") or it.source) .. "|r") or ""
        r.left:SetText(string.format("%s|cff999999%d|r %s|c%s%s|r%s", mark, it.level, icon, hex, it.name, src))
        local st = {}
        if it.spi > 0 then st[#st + 1] = it.spi .. "s" end
        if it.hp5 > 0 then st[#st + 1] = it.hp5 .. "h" end
        r.right:SetText(string.format("|cff3fe08a%s|r  %s / %s", table.concat(st, " "), fmt(dc), fmt(dr)))
        r.bar:SetValue((it.bisValue or 0) / (picker.maxValue or 1))
        r.bar:SetStatusBarColor(Skin.ACCENT[1], Skin.ACCENT[2], Skin.ACCENT[3], (cur and cur.id == it.id) and 0.7 or 0.35)
    end)
    picker.list:SetPoint("TOPLEFT", 8, -40)
    picker.list:SetPoint("RIGHT", picker, "RIGHT", -8, 0)
    picker.list:SetHeight(PICK_ROWS * 19)
    picker.auto = Skin.Button(picker, "Auto (best)", 100, 18, function()
        TRM:SetBisPick(picker.key, nil)
        picker:Hide()
    end, "Go back to the automatic best item for this slot")
    picker.auto:SetPoint("BOTTOMLEFT", 8, 8)
end

local function OpenPicker(button)
    if not picker then CreatePicker() end
    if picker:IsShown() and picker.key == button.key then
        picker:Hide()
        return
    end
    local list = TRM:BisCandidates(button.key)
    picker.key = button.key
    picker.current = button.item
    picker.model = TRM:Model(100, 0)
    picker.spiritMult = 1
    picker.maxValue = list[1] and list[1].bisValue or 1
    picker.title:SetText((button.label or button.key) .. ": pick an item")
    picker.list.items = list
    picker.list.offset = 0
    picker.list:Refresh()
    picker:ClearAllPoints()
    picker:SetPoint("TOPLEFT", button, "TOPRIGHT", 6, 0)
    picker:Show()
end

-- "Spirit suffixes" line on the BiS slot tooltips.
local function AddSuffixLine(key)
    local g = TRM:BisSettings()
    local k = (key == "MainHand" and g.bisWeapon == "2h") and "TwoHand" or key
    local roll = SuffixRoll(k, UnitLevel("player"))
    if roll then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("|cffffd100Spirit suffixes:|r " .. SUFFIX_NAMES, 1, 1, 1, true)
        GameTooltip:AddLine("|cff3fe08a" .. roll .. " Spirit|r on this slot at your level", 1, 1, 1)
    end
end

local function PaperTooltip(self)
    local it = self.item
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if not it then
        GameTooltip:AddLine(self.label or "", 1, 1, 1)
        GameTooltip:AddLine("Nothing found for this slot at your level yet.", 0.7, 0.7, 0.7, true)
        GameTooltip:AddLine("|cffffd100Click:|r see the options", 1, 1, 1)
        AddSuffixLine(self.key)
        GameTooltip:Show()
        return
    end
    if it.static then
        GameTooltip:AddLine(it.name, 0, 0.44, 0.87)
        if it.spi > 0 then GameTooltip:AddLine("+" .. it.spi .. " Spirit", 1, 1, 1) end
        if it.hp5 > 0 then GameTooltip:AddLine("Equip: Restores " .. it.hp5 .. " health per 5 sec.", 0.12, 1, 0) end
    else
        GameTooltip:SetHyperlink("item:" .. it.id)
    end
    GameTooltip:AddLine(" ")
    if it.source then GameTooltip:AddDoubleLine("Source", it.source, 1, 0.82, 0, 1, 1, 1) end
    if not it.current then
        GameTooltip:AddLine("|cffffd100Click:|r try other items in this slot", 1, 1, 1)
        GameTooltip:AddLine("|cffffd100Right-click:|r back to the automatic pick", 1, 1, 1)
    end
    AddSuffixLine(self.key)
    GameTooltip:Show()
end

local function BuildBis(page)
    local ICON = 34
    local function MakeSlot(key, label)
        local b = Skin.Icon(page, ICON)
        b.key, b.label = key, label
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        b:SetScript("OnEnter", PaperTooltip)
        b:SetScript("OnLeave", GameTooltip_Hide)
        b:SetScript("OnClick", function(self, mouse)
            local it = self.item
            if it and IsModifiedClick("CHATLINK") and it.link and ChatEdit_InsertLink then
                ChatEdit_InsertLink(it.link)
                return
            end
            if TRM:BisSettings().bisPreset == "current" then return end   -- your own gear
            if mouse == "RightButton" then
                TRM:SetBisPick(self.key, nil)    -- back to automatic
                return
            end
            OpenPicker(self)
        end)
        b.mine = b:CreateTexture(nil, "OVERLAY")
        b.mine:SetSize(12, 12)
        b.mine:SetPoint("TOPRIGHT", 4, 4)
        b.mine:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
        b.mine:Hide()
        page.paper[key] = b
        return b
    end
    page.paper = {}
    local inset = Skin.Inset(page)
    inset:SetWidth(380)
    inset:SetPoint("TOPLEFT", 4, -4)
    inset:SetPoint("BOTTOMLEFT", 4, 4)
    page.inset = inset
    for i, key in ipairs(PAPER_LEFT) do
        local slot = SlotByKey(key)
        MakeSlot(key, slot.label):SetPoint("TOPLEFT", inset, "TOPLEFT", 8, -8 - (i - 1) * (ICON + 8))
    end
    for i, key in ipairs(PAPER_RIGHT) do
        local slot = SlotByKey(key)
        MakeSlot(key, slot.label):SetPoint("TOPRIGHT", inset, "TOPRIGHT", -8, -8 - (i - 1) * (ICON + 4))
    end
    local bottom = { { "MainHand", "Main Hand" }, { "OffHand", "Off Hand" }, { "Ranged", "Ranged" } }
    for i, d in ipairs(bottom) do
        MakeSlot(d[1], d[2]):SetPoint("BOTTOM", inset, "BOTTOM", (i - 2) * (ICON + 10), 8)
    end

    -- the character wearing the set
    local ok, model = pcall(CreateFrame, "DressUpModel", nil, inset)
    if ok and model then
        model:SetPoint("TOPLEFT", inset, "TOPLEFT", ICON + 14, -6)
        model:SetPoint("BOTTOMRIGHT", inset, "BOTTOMRIGHT", -(ICON + 14), ICON + 14)
        page.model = model
    end

    -- right side: choices and totals
    local x = 400
    local title = Header(page, "Best-in-slot set", x, -6)
    page.modeBtns = {}
    for i, d in ipairs(BIS_PRESETS) do
        local b = Skin.Button(page, d[2], 79, 20, function()
            TRM:BisSettings().bisPreset = d[1]
            TRM:RefreshBisTab()
        end, d[3])
        b:SetPoint("TOPLEFT", x + (i - 1) * 82, -26)
        b.key = d[1]
        page.modeBtns[i] = b
    end
    page.weaponBtns = {}
    for i, d in ipairs({ { "1h", "1H + Shield" }, { "2h", "Two-Hand" } }) do
        local b = Skin.Button(page, d[2], 100, 20, function()
            TRM:BisSettings().bisWeapon = d[1]
            TRM:RefreshBisTab()
        end)
        b:SetPoint("TOPLEFT", x + (i - 1) * 104, -50)
        b.key = d[1]
        page.weaponBtns[i] = b
    end
    page.raidBtn = Skin.Button(page, "Include raids", 100, 20, function()
        local g = TRM:BisSettings()
        g.raids = not g.raids or nil
        TRM:RefreshBisTab()
    end, "Raid loot (MC, Onyxia, ZG, BWL, AQ, Naxx, world bosses) is left out unless this is on")
    page.raidBtn:SetPoint("TOPLEFT", x + 208, -50)

    page.resetBtn = Skin.Button(page, "Reset swaps", 100, 20, function()
        TRM:BisSettings().bisPicks = {}
        TRM:RefreshBisTab()
    end, "Undo every item you swapped in by hand")
    page.resetBtn:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", x, 6)
    local tip = Skin.Text(page, "GameFontDisableSmall")
    tip:SetPoint("LEFT", page.resetBtn, "RIGHT", 8, 0)
    tip:SetPoint("RIGHT", page, "RIGHT", -10, 0)
    tip:SetWordWrap(false)
    tip:SetText("Click: swap  |  Right-click: undo")

    page.stats = Skin.Text(page, "GameFontHighlight")
    page.stats:SetPoint("TOPLEFT", x, -82)
    page.stats:SetPoint("RIGHT", -10, 0)
    page.stats:SetJustifyV("TOP")
    page.stats:SetSpacing(3)

    page.picks = Skin.Text(page, "GameFontHighlightSmall")
    page.picks:SetPoint("BOTTOMLEFT", page.resetBtn, "TOPLEFT", 0, 10)
    page.picks:SetPoint("RIGHT", -10, 0)
    page.picks:SetJustifyV("BOTTOM")
    page.picks:SetSpacing(2)

    -- the set as a list: slot, item, where it drops, Spirit / HP5
    local listTitle = Skin.Text(page, "GameFontNormal")
    listTitle:SetPoint("TOPLEFT", x, -186)
    listTitle:SetText("The set, slot by slot")
    page.setList = Skin.List(page, 36, 8, function(parent)
        local r = Skin.ItemRow(parent, 36)
        r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        r:SetScript("OnEnter", function(self)
            local b = self.entry and page.paper[self.entry.key]
            if b then PaperTooltip(b) end
        end)
        r:SetScript("OnLeave", GameTooltip_Hide)
        r:SetScript("OnClick", function(self, mouse)
            local e = self.entry
            if not e then return end
            if IsModifiedClick("CHATLINK") and e.it.link and ChatEdit_InsertLink then
                ChatEdit_InsertLink(e.it.link)
                return
            end
            if TRM:BisSettings().bisPreset == "current" then return end
            if mouse == "RightButton" then
                TRM:SetBisPick(e.key, nil)
            else
                OpenPicker(page.paper[e.key])
            end
        end)
        return r
    end, function(r, e)
        r.entry = e
        local it = e.it
        r:SetStar(it.id)
        local qr, qg, qb, hex = 1, 1, 1, "ffffffff"
        if TRM.API.GetItemQualityColor then
            local cr, cg, cb, h = TRM.API.GetItemQualityColor(it.quality or 1)
            if cr then qr, qg, qb = cr, cg, cb end
            hex = h or hex
        end
        r.bar:SetValue(0)
        r.icon:SetTexture(it.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        r.icon:SetDesaturated(false)
        r.iconBorder:SetVertexColor(qr, qg, qb, 1)
        r.left:SetText(string.format("|c%s%s|r%s", hex, it.name or "?",
            e.mine and "  |TInterface\\Buttons\\UI-CheckBox-Check:12|t" or ""))
        local parts = { "|cffffd100" .. e.label .. "|r" }
        if it.level then parts[#parts + 1] = string.format("lvl %s%d", it.estimated and "~" or "", it.level) end
        if it.source then parts[#parts + 1] = "|cffc8a060" .. it.source .. "|r" end
        r.sub:SetText(table.concat(parts, "  -  "))
        local st = {}
        if (it.spi or 0) > 0 then st[#st + 1] = it.spi .. " spi" end
        if (it.hp5 or 0) > 0 then st[#st + 1] = it.hp5 .. " hp5" end
        if (it.hitPct or 0) > 0 then st[#st + 1] = it.hitPct .. "% hit" end
        r.right:SetText("|cff3fe08a" .. (#st > 0 and table.concat(st, "  ") or "-") .. "|r")
        r.right2:SetText("")
    end)
    page.setList:SetPoint("TOPLEFT", x, -206)
    page.setList:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -8, 92)
    page:SetScript("OnShow", function() TRM:RefreshBisTab() end)
    return title
end

local function RefreshBis(page)
    local g = TRM:BisSettings()
    for _, b in ipairs(page.modeBtns) do b:SetSelected(b.key == g.bisPreset) end
    for _, b in ipairs(page.weaponBtns) do b:SetSelected(b.key == g.bisWeapon) end
    page.raidBtn:SetSelected(g.raids and true or false)

    local set, spi, hp5, mine, hit = TRM:BuildBisSet()
    local qColor = TRM.API.GetItemQualityColor
    for key, b in pairs(page.paper) do
        local it = set[key]
        b.item = it
        b.mine:SetShown(mine[key] and true or false)
        b:SetAlpha((key == "OffHand" and g.bisWeapon == "2h") and 0.35 or 1)
        if it then
            b.tex:SetTexture(it.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
            b.tex:SetDesaturated(false)
            local r, gg, bb = 0.3, 0.3, 0.3
            if qColor then r, gg, bb = qColor(it.quality or 1) end
            b.border:SetColorTexture(r, gg, bb, 1)
        else
            b.tex:SetTexture("Interface\\PaperDoll\\UI-PaperDoll-Slot-" .. (EMPTY_TEX[key] or "Chest"))
            b.border:SetColorTexture(0, 0, 0, 1)
        end
    end

    -- dress the model
    local model = page.model
    if model then
        pcall(function()
            model:SetUnit("player")
            if g.bisPreset == "current" then return end      -- dressed as you are
            model:Undress()
            for key, it in pairs(set) do
                if key ~= "Ranged" then
                    model:TryOn(it.link or ("item:" .. it.id))
                end
            end
        end)
    end

    -- regen with this set, keeping your current buffs and base Spirit
    local cur = TRM:Current()
    local _, gearSpi = TRM:EquippedSpirit()
    local _, gearHP5, buffHP5 = TRM:GetHP5()
    local nonGear = math.max(0, (cur.spirit or 0) - (gearSpi or 0))
    local m = TRM:Model(nonGear + spi, (buffHP5 or 0) + hp5)
    local function diff(a, b)
        local d = a - b
        return string.format(d >= 0 and "|cff3fe08a+%.1f|r" or "|cffff6060%.1f|r", d)
    end
    local hitText
    if g.bisHitCap then
        local okCap = hit + 0.001 >= g.bisHitCap
        hitText = string.format("%s%.1f%% hit|r (target %d%%%s)", okCap and "|cff3fe08a" or "|cffff6060",
            hit, g.bisHitCap, okCap and "" or ", out of reach")
    else
        hitText = string.format("|cffffffff%.1f%% hit|r", hit)
    end
    page.stats:SetText(string.format(
        (g.bisPreset == "current" and "Your gear gives" or "Set gives") ..
        " |cffffffff%d Spirit|r, |cffffffff%d HP5|r, " .. hitText:gsub("%%", "%%%%") .. "\n" ..
        "Total with your buffs: |cffffffff%d Spirit|r, |cffffffff%d HP5|r\n\n" ..
        (g.bisPreset == "current" and "Your regen now:\n" or "Projected regen with this set:\n") ..
        "  In combat:          |cffffffff%.1f HP/s|r  (%s vs now)\n" ..
        "  Out of combat:   |cffffffff%.1f HP/s|r  (%s vs now)",
        spi, hp5, nonGear + spi, (buffHP5 or 0) + hp5,
        m.combatHPS, diff(m.combatHPS, cur.combatHPS), m.oocHPS, diff(m.oocHPS, cur.oocHPS)))

    local swapped, missing = 0, 0
    for key in pairs(page.paper) do
        if mine[key] then swapped = swapped + 1 end
        if not set[key] and not (key == "OffHand" and g.bisWeapon == "2h") then missing = missing + 1 end
    end
    local notes = {
        string.format("|cffaaaaaaYour swaps: %d   Empty slots: %d   -   uses your current buffs and base Spirit.|r", swapped, missing),
        "|cffaaaaaaClick a slot (or a line) to try other items there.|r",
    }
    page.picks:SetText(table.concat(notes, "\n"))

    local rows = {}
    for _, key in ipairs(SET_ORDER) do
        local it = set[key]
        if it then
            local slot = SlotByKey(key)
            rows[#rows + 1] = { key = key, it = it, mine = mine[key],
                label = (slot and slot.label) or SET_LABELS[key] or key }
        end
    end
    page.setList.items = rows
    page.setList:Refresh()
end

function TRM:RefreshBisTab()
    if book and book:IsShown() and book.current == "bis" then
        self:Safe("bis tab", RefreshBis, pages.bis)
    end
end

-------------------------------------------------------------------------------
-- Window
-------------------------------------------------------------------------------
-------------------------------------------------------------------------------
-- Auction House page: Spirit / HP5 upgrades for sale (AH.lua does the scanning)
-------------------------------------------------------------------------------
local ahSelected = "deals"
local AH_SORTS = { { "value", "Best per gold" }, { "gain", "Biggest upgrade" }, { "price", "Cheapest" } }
local POOL_LABEL = {}
for _, row in ipairs(TRM.AH and TRM.AH.ROWS or {}) do POOL_LABEL[row.pool] = row.label end

-- The slot grid follows the character panel: left column, right column, and
-- the weapons along the bottom (main hand and off hand each join two lists).
local AH_PANEL = {
    left = { "Head", "Neck", "Shoulder", "Back", "Chest", "Wrist" },
    right = { "Hands", "Waist", "Legs", "Feet", "Finger", "Trinket" },
    bottom = { "MainHand", "OffHand", "Ranged" },
}
local AH_COMBINED = { MainHand = { "OneHand", "TwoHand" }, OffHand = { "SecondaryHand", "Shield" } }
local AH_LABEL = { MainHand = "Main Hand", OffHand = "Off Hand", Finger = "Rings", Trinket = "Trinkets" }
local AH_INV = { MainHand = 16, OffHand = 17 }
for _, row in ipairs(TRM.AH and TRM.AH.ROWS or {}) do
    AH_LABEL[row.pool] = AH_LABEL[row.pool] or row.label
    AH_INV[row.pool] = AH_INV[row.pool] or row.inv
end

local function FormatAgo(sec)
    if sec < 3600 then return string.format("%d min", math.max(1, math.floor(sec / 60))) end
    if sec < 86400 then return string.format("%d h", math.floor(sec / 3600)) end
    return string.format("%d days", math.floor(sec / 86400))
end

local function QualityOf(it)
    local qr, qg, qb, hex = 1, 1, 1, "ffffffff"
    if TRM.API.GetItemQualityColor then
        local r, g, b, h = TRM.API.GetItemQualityColor(it.quality or 1)
        if r then qr, qg, qb = r, g, b end
        hex = h or hex
    end
    return qr, qg, qb, hex
end

local function OfferTags(o)
    local tags = {}
    if o.best then tags[#tags + 1] = "|cff40ff40BEST DEAL|r" end
    if TRM.AH.IsDeal(o) then tags[#tags + 1] = string.format("|cffffd100%d%% under usual|r", o.dealPct) end
    if o.above then tags[#tags + 1] = "|cffff6060needs lvl " .. o.item.level .. "|r" end
    return table.concat(tags, "  ")
end

local function OfferTooltip(self)
    local o = self.offer
    if not o then return end
    local it = o.item
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if it.link then GameTooltip:SetHyperlink(it.link) else GameTooltip:AddLine(it.name or "?") end
    GameTooltip:AddLine(" ")
    GameTooltip:AddDoubleLine("Buyout", TRM.Money(o.price), 1, 0.82, 0, 1, 1, 1)
    if o.usual then
        GameTooltip:AddDoubleLine("Usual price (earlier scans)", TRM.Money(o.usual), 1, 0.82, 0, 1, 1, 1)
    end
    GameTooltip:AddDoubleLine("Upgrade over what you wear", string.format("+%.1f score", o.gain), 1, 0.82, 0, 0.3, 1, 0.5)
    GameTooltip:AddDoubleLine("Upgrade per gold", string.format("%.1f", o.ratio), 1, 0.82, 0, 1, 1, 1)
    if it.source then GameTooltip:AddDoubleLine("Source", it.source, 1, 0.82, 0, 1, 1, 1) end
    GameTooltip:AddLine("|cffffd100Click:|r find it in the auction house (Buy tab)", 1, 1, 1)
    GameTooltip:AddLine("|cffffd100Shift-click:|r link it in chat", 1, 1, 1)
    GameTooltip:Show()
end

local function BuildAH(page)
    page.scanBtn = Skin.Button(page, "Scan AH", 100, 22, function()
        if IsShiftKeyDown() then TRM.AH:Start(true) else TRM.AH:Start() end
    end, "Full scan of the auction house (one per 15 minutes).\nWithin that wait it re-reads the last scan.\nShift-click: try a new scan anyway.")
    page.scanBtn:SetPoint("TOPLEFT", 8, -4)
    page.status = Skin.Text(page, "GameFontHighlightSmall")
    page.status:SetPoint("LEFT", page.scanBtn, "RIGHT", 10, 0)
    page.status:SetPoint("RIGHT", page, "RIGHT", -8, 0)
    page.status:SetWordWrap(false)

    local sortLabel = Skin.Text(page, "GameFontNormalSmall")
    sortLabel:SetPoint("TOPLEFT", 10, -36)
    sortLabel:SetText("Sort:")
    page.sortBtns = {}
    local prev = sortLabel
    for _, d in ipairs(AH_SORTS) do
        local b = Skin.Button(page, d[2], 104, 18, function()
            TRM.db.ahSort = d[1]
            TRM:RefreshAHTab()
        end)
        b:SetPoint("LEFT", prev, "RIGHT", 4, 0)
        b.key = d[1]
        page.sortBtns[#page.sortBtns + 1] = b
        prev = b
    end
    page.aheadBtn = Skin.Button(page, "Up to +5 levels", 104, 18, function()
        TRM.db.ahAhead = not TRM.db.ahAhead
        TRM:RefreshAHTab()
    end, "Also list items you can wear within the next 5 levels")
    page.aheadBtn:SetPoint("LEFT", prev, "RIGHT", 12, 0)
    local priceLabel = Skin.Text(page, "GameFontNormalSmall")
    priceLabel:SetPoint("LEFT", page.aheadBtn, "RIGHT", 14, 0)
    priceLabel:SetText("Max price:")
    local box = CreateFrame("EditBox", nil, page, "InputBoxTemplate")
    box:SetSize(56, 20)
    box:SetPoint("LEFT", priceLabel, "RIGHT", 10, 0)
    box:SetAutoFocus(false)
    box:SetNumeric(true)
    box:SetMaxLetters(6)
    local function save(self)
        TRM.db.ahMaxPrice = tonumber(self:GetText()) or 0
        self:ClearFocus()
        TRM:RefreshAHTab()
    end
    box:SetScript("OnEnterPressed", save)
    box:SetScript("OnEditFocusLost", function(self)
        TRM.db.ahMaxPrice = tonumber(self:GetText()) or 0
    end)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    page.priceBox = box
    local gold = Skin.Text(page, "GameFontHighlightSmall")
    gold:SetPoint("LEFT", box, "RIGHT", 4, 0)
    gold:SetText("|cffffd700gold|r  |cff888888(0 = no limit)|r")

    -- left: best upgrade per slot, laid out like the character panel (left
    -- column, right column, weapons along the bottom); Deals has its own button
    local left = Skin.Inset(page)
    left:SetPoint("TOPLEFT", 4, -60)
    left:SetPoint("BOTTOMLEFT", 4, 4)
    left:SetWidth(480)
    local lt = Skin.Text(left, "GameFontNormal")
    lt:SetPoint("TOPLEFT", 10, -9)
    lt:SetText("Best upgrade per slot")
    page.dealsBtn = Skin.Button(left, "Deals", 120, 20, function()
        ahSelected = "deals"
        TRM:RefreshAHTab()
    end, "The best value in every slot, and items far under their usual price")
    page.dealsBtn:SetPoint("TOPRIGHT", -8, -5)
    page.cells = {}
    local colW = (480 - 24) / 2
    local cells = {}
    for i, key in ipairs(AH_PANEL.left) do cells[#cells + 1] = { key = key, x = 8, y = -32 - (i - 1) * 44, w = colW } end
    for i, key in ipairs(AH_PANEL.right) do cells[#cells + 1] = { key = key, x = 16 + colW, y = -32 - (i - 1) * 44, w = colW } end
    local bw = (480 - 16 - 16) / 3
    for i, key in ipairs(AH_PANEL.bottom) do
        cells[#cells + 1] = { key = key, x = 8 + (i - 1) * (bw + 8), y = -32 - 6 * 44 - 10, w = bw }
    end
    for i, k in ipairs(cells) do
        local c = Skin.ItemRow(left, 40)
        c:SetPoint("TOPLEFT", k.x, k.y)
        c:SetWidth(k.w)
        c.key, c.label, c.inv = k.key, AH_LABEL[k.key] or k.key, AH_INV[k.key]
        c:SetScript("OnClick", function(self)
            ahSelected = self.key
            TRM:RefreshAHTab()
        end)
        c:SetScript("OnEnter", function(self)
            if self.offer and self.key ~= "deals" then OfferTooltip(self) end
        end)
        c:SetScript("OnLeave", GameTooltip_Hide)
        page.cells[i] = c
    end

    -- right: every option for the chosen slot (or all deals)
    page.listTitle = Skin.Text(page, "GameFontNormal")
    page.listTitle:SetPoint("TOPLEFT", 498, -64)
    page.listTitle:SetPoint("RIGHT", -8, 0)
    page.list = Skin.List(page, 36, 8, function(parent)
        local r = Skin.ItemRow(parent, 36)
        r:SetScript("OnEnter", OfferTooltip)
        r:SetScript("OnLeave", GameTooltip_Hide)
        r:SetScript("OnClick", function(self)
            local o = self.offer
            if not o then return end
            if IsModifiedClick("CHATLINK") and o.item.link and ChatEdit_InsertLink then
                ChatEdit_InsertLink(o.item.link)
                return
            end
            TRM.AH:Search(o.item)
        end)
        return r
    end, function(r, o)
        r.offer = o
        local it = o.item
        r:SetStar(it.id)
        r.bar:SetValue((page.maxRatio or 0) > 0 and o.ratio / page.maxRatio or 0)
        if TRM.AH.IsDeal(o) then
            r.bar:SetStatusBarColor(1, 0.82, 0, 0.25)
        elseif o.best then
            r.bar:SetStatusBarColor(0.25, 1, 0.25, 0.2)
        else
            r.bar:SetStatusBarColor(Skin.ACCENT[1], Skin.ACCENT[2], Skin.ACCENT[3], 0.12)
        end
        local qr, qg, qb, hex = QualityOf(it)
        r.icon:SetTexture(it.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        r.icon:SetDesaturated(false)
        r.iconBorder:SetVertexColor(qr, qg, qb, 1)
        r.left:SetText(string.format("|c%s%s|r", hex, it.name or "?"))
        local parts = { string.format("lvl %s%d", it.estimated and "~" or "", it.level) }
        if page.showSlot then parts[#parts + 1] = POOL_LABEL[o.pool] or o.pool end
        local tags = OfferTags(o)
        if tags ~= "" then parts[#parts + 1] = tags end
        r.sub:SetText(table.concat(parts, "  -  "))
        r.right:SetText(TRM.Money(o.price))
        local st = { string.format("|cff3fe08a+%.0f|r", o.gain) }
        if it.spi > 0 then st[#st + 1] = it.spi .. " spi" end
        if it.hp5 > 0 then st[#st + 1] = it.hp5 .. " hp5" end
        r.right2:SetText(table.concat(st, "  "))
    end)
    page.list:SetPoint("TOPLEFT", 494, -84)
    page.list:SetPoint("BOTTOMRIGHT", -8, 48)
    local legend = Skin.Text(page, "GameFontDisableSmall")
    legend:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 494, 6)
    legend:SetPoint("RIGHT", -8, 0)
    legend:SetText("|cff40ff40BEST DEAL|r most upgrade per gold   -   |cffffd100Gold|r under its usual price   -   Click: find in AH")
end

-- Offers for one cell: Deals, one gear slot, or a weapon cell that joins two.
local function PanelList(res, key, sort)
    if key == "deals" then return res.deals end
    local pools = AH_COMBINED[key]
    if not pools then return res.byPool[key] or {} end
    local out = {}
    for _, pool in ipairs(pools) do
        for _, o in ipairs(res.byPool[pool] or {}) do out[#out + 1] = o end
    end
    table.sort(out, sort)
    return out
end

local function RefreshAH(page)
    local AH = TRM.AH
    local s = AH:Saved()
    local status = AH.status
    if not status then
        if s.time then
            status = string.format("Last scan %s ago  -  %d Spirit / HP5 items for sale%s", FormatAgo(time() - s.time),
                #s.items, s.source and ("  |cff888888(" .. s.source .. ")|r") or "")
        else
            status = "No scan yet: open the auction house and press Scan AH."
        end
        if not AH.open then status = status .. "  |cff888888- auction house closed|r" end
    end
    page.status:SetText(status)
    page.scanBtn:SetEnabled(AH.open and not AH:Busy())
    local sortKey = TRM.db.ahSort or "value"
    for _, b in ipairs(page.sortBtns) do b:SetSelected(b.key == sortKey) end
    page.aheadBtn:SetSelected(TRM.db.ahAhead and true or false)
    if not page.priceBox:HasFocus() then page.priceBox:SetText(tostring(TRM.db.ahMaxPrice or 0)) end

    local res = AH:Results()
    local sort = AH.SORTS[sortKey] or AH.SORTS.value
    for _, list in pairs(res.byPool) do table.sort(list, sort) end

    page.dealsBtn:SetText(string.format("Deals (%d)", #res.deals))
    page.dealsBtn:SetSelected(ahSelected == "deals")
    for _, c in ipairs(page.cells) do
        local list = PanelList(res, c.key, sort)
        local top = list[1]
        local selected = c.key == ahSelected
        if c.SetBackdropBorderColor then
            if selected then
                c:SetBackdropBorderColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3], 1)
            else
                c:SetBackdropBorderColor(Skin.ROW_EDGE[1], Skin.ROW_EDGE[2], Skin.ROW_EDGE[3], 1)
            end
        end
        c.bar:SetValue(0)
        if top then
            c.offer = top
            local qr, qg, qb, hex = QualityOf(top.item)
            c.icon:SetTexture(top.item.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
            c.icon:SetDesaturated(false)
            c.iconBorder:SetVertexColor(qr, qg, qb, 1)
            c.left:SetText(c.label .. (AH.IsDeal(top) and "  |cffffd100DEAL|r" or ""))
            c.sub:SetText(string.format("|c%s%s|r", hex, top.item.name or "?"))
            c.right:SetText(TRM.Money(top.price))
            c.right2:SetText(string.format("|cff3fe08a+%.0f|r", top.gain))
        else
            c.offer = nil
            c.icon:SetTexture(GetInventoryItemTexture("player", c.inv) or "Interface\\PaperDoll\\UI-Backpack-EmptySlot")
            c.icon:SetDesaturated(true)
            c.iconBorder:SetVertexColor(0.3, 0.3, 0.3, 1)
            c.left:SetText("|cff999999" .. c.label .. "|r")
            c.sub:SetText("no upgrade for sale")
            c.right:SetText("")
            c.right2:SetText("")
        end
    end

    local list = PanelList(res, ahSelected, sort)
    page.showSlot = ahSelected == "deals" or AH_COMBINED[ahSelected] ~= nil
    local maxRatio = 0
    for _, o in ipairs(list) do if o.ratio > maxRatio then maxRatio = o.ratio end end
    page.maxRatio = maxRatio
    local title = ahSelected == "deals" and "Deals"
        or ("Upgrades for sale: " .. (AH_LABEL[ahSelected] or POOL_LABEL[ahSelected] or ahSelected))
    if res.pending > 0 then title = title .. string.format("  |cff888888(loading %d items...)|r", res.pending) end
    page.listTitle:SetText(title)
    page.list.items = list
    page.list:Refresh()

    -- items the game hadn't sent yet: look again shortly
    if res.pending > 0 and not page.retry then
        page.retry = true
        C_Timer.After(2, function()
            page.retry = nil
            TRM:RefreshAHTab()
        end)
    end
end

function TRM:RefreshAHTab()
    if book and book:IsShown() and book.current == "ah" then
        self:Safe("auction tab", RefreshAH, pages.ah)
    end
end

-------------------------------------------------------------------------------
-- Dungeons page: pick a farm target, see a solo estimate from your own numbers,
-- what's missing, and tips that each carry their author and link.
-------------------------------------------------------------------------------
local dgSelected, bossSelected

-- Boss panel content: short readable blocks. Tips are cards (the tip first,
-- the author and video time underneath, a small Link button that opens a copy
-- box only when asked). Mechanics are short lines with one source at the end.

-- One shared "copy this link" box.
local linkPopup
local function ShowLink(url, anchor)
    if not linkPopup then
        linkPopup = Skin.Panel("TrollRegenCompanionLinkPopup", UIParent, 380, 56, 0.98)
        linkPopup:SetFrameStrata("TOOLTIP")
        linkPopup:EnableMouse(true)
        local label = Skin.Text(linkPopup, "GameFontNormalSmall")
        label:SetPoint("TOPLEFT", 12, -9)
        label:SetText("Ctrl+C to copy  -  Esc to close")
        local box = CreateFrame("EditBox", nil, linkPopup, "InputBoxTemplate")
        box:SetPoint("BOTTOMLEFT", 16, 9)
        box:SetPoint("BOTTOMRIGHT", -12, 9)
        box:SetHeight(20)
        box:SetAutoFocus(false)
        box:SetFontObject("GameFontHighlightSmall")
        box:SetScript("OnEscapePressed", function() linkPopup:Hide() end)
        box:SetScript("OnEnterPressed", function() linkPopup:Hide() end)
        box:SetScript("OnEditFocusLost", function() linkPopup:Hide() end)
        box:SetScript("OnTextChanged", function(s, user)
            if user then
                s:SetText(s.url)
                s:HighlightText()
            end
        end)
        linkPopup.box = box
        tinsert(UISpecialFrames, "TrollRegenCompanionLinkPopup")
    end
    linkPopup.box.url = url
    linkPopup.box:SetText(url)
    linkPopup:ClearAllPoints()
    linkPopup:SetPoint("BOTTOMRIGHT", anchor, "TOPRIGHT", 0, 4)
    linkPopup:Show()
    linkPopup.box:SetFocus()
    linkPopup.box:HighlightText()
end

-- "Text (3:13-4:00)." -> short text, full text, "3:13-4:00"
local function SplitTip(text)
    local time = text:match("%(([%d:%-, ]+)%)%.?%s*$")
    local body = text
    if time then
        body = text:gsub("%s*%([%d:%-, ]+%)%.?%s*$", "")
        if not body:find("[%.!?]$") then body = body .. "." end
    end
    local short = body
    if #body > 110 then
        local cut = body:find("[%.:] ", 30)
        if cut and cut < 150 then short = body:sub(1, cut) end
    end
    return short, body, time
end

local GOLD_HEX, BRONZE = "ffcc4d", { 0.78, 0.63, 0.38 }

-- Vertical flow inside a scroll frame: headers, lines, tip cards, link rows.
local function NewFlow(content)
    local f = { fs = {}, cards = {}, links = {}, nfs = 0, ncard = 0, nlink = 0, y = 0 }
    function f:Reset()
        for _, x in ipairs(self.fs) do x:Hide() end
        for _, c in ipairs(self.cards) do c:Hide() end
        for _, b in ipairs(self.links) do b:Hide() end
        self.nfs, self.ncard, self.nlink, self.y = 0, 0, 0, -4
    end
    function f:Width()
        return math.max(120, content:GetWidth() - 12)
    end
    function f:Text(text, font, color, gap, indent)
        self.nfs = self.nfs + 1
        local fs = self.fs[self.nfs]
        if not fs then
            fs = content:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
            fs:SetJustifyH("LEFT")
            fs:SetSpacing(2)
            self.fs[self.nfs] = fs
        end
        fs:SetFontObject(font or "GameFontHighlight")
        -- undo a cut from an earlier use beside a Link button
        fs:SetWordWrap(true)
        if fs.SetMaxLines then fs:SetMaxLines(0) end
        fs:ClearAllPoints()
        self.y = self.y - (gap or 3)
        fs:SetPoint("TOPLEFT", 4 + (indent or 0), self.y)
        fs:SetWidth(self:Width() - (indent or 0))
        fs:SetText(text)
        local c = color or { 0.92, 0.88, 0.78 }
        fs:SetTextColor(c[1], c[2], c[3])
        fs:Show()
        self.y = self.y - fs:GetStringHeight()
        return fs
    end
    function f:Header(text)
        self:Text(text, "GameFontNormalLarge", { 1, 0.8, 0.3 }, 16)
        self.y = self.y - 3
    end
    -- a small wine "Link" button on the line just written
    function f:LinkButton(fs, url)
        self.nlink = self.nlink + 1
        local b = self.links[self.nlink]
        if not b then
            b = Skin.Button(content, "Link", 40, 16, function(btn) ShowLink(btn.url, btn) end,
                "Show the link to copy it")
            self.links[self.nlink] = b
        end
        b.url = url
        -- a line too long for the button beside it is cut to one line with
        -- "...", so the text never runs under the button
        local room = self:Width() - 52
        if fs:GetWidth() > room and fs:GetStringWidth() > room - 4 then
            local before = fs:GetStringHeight()
            fs:SetWidth(room)
            fs:SetWordWrap(false)
            if fs.SetMaxLines then fs:SetMaxLines(1) end
            self.y = self.y + before - fs:GetStringHeight()      -- give back the wrapped lines' space
        end
        b:ClearAllPoints()
        b:SetPoint("LEFT", fs, "LEFT", math.min(fs:GetStringWidth() + 8, room + 8), 0)
        b:Show()
        return b
    end
    -- a tip card: the tip, then "- Author  -  time" and a Link button
    function f:Card(entry)
        self.ncard = self.ncard + 1
        local c = self.cards[self.ncard]
        if not c then
            c = CreateFrame("Frame", nil, content)
            c.bg = c:CreateTexture(nil, "BACKGROUND")
            c.bg:SetAllPoints()
            c.bg:SetTexture(Skin.FLAT)
            c.bg:SetVertexColor(1, 0.9, 0.7, 0.045)
            c.body = c:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
            c.body:SetJustifyH("LEFT")
            c.body:SetSpacing(2)
            c.body:SetPoint("TOPLEFT", 8, -7)
            c.meta = c:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
            c.meta:SetJustifyH("LEFT")
            c.meta:SetPoint("TOPLEFT", c.body, "BOTTOMLEFT", 0, -5)
            c.meta:SetTextColor(BRONZE[1], BRONZE[2], BRONZE[3])
            c.link = Skin.Button(c, "Link", 40, 16, function(btn) ShowLink(btn.url, btn) end, "Show the link to copy it")
            c.link:SetPoint("LEFT", c.meta, "RIGHT", 8, 0)
            c:EnableMouse(true)
            c:SetScript("OnEnter", function(self)
                if not self.full or self.full == self.shortText then return end
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:AddLine(self.full, 1, 1, 1, true)
                GameTooltip:Show()
            end)
            c:SetScript("OnLeave", GameTooltip_Hide)
            self.cards[self.ncard] = c
        end
        local short, full, time = SplitTip(entry.text)
        c.full, c.shortText = full, short
        local w = self:Width()
        c:ClearAllPoints()
        self.y = self.y - 5
        c:SetPoint("TOPLEFT", 4, self.y)
        c:SetWidth(w)
        c.body:SetWidth(w - 16)
        c.body:SetText(short ~= full and (short .. "  |cff998866(more)|r") or short)
        local s = entry.source
        c.meta:SetText("- " .. (s.author or "?") .. (time and ("  -  video " .. time) or ""))
        c.link.url = s.url
        local h = 7 + c.body:GetStringHeight() + 5 + math.max(16, c.meta:GetStringHeight()) + 7
        c:SetHeight(h)
        c:Show()
        self.y = self.y - h
    end
    function f:Finish()
        content:SetHeight(math.max(1, -self.y + 10))
    end
    return f
end

local function GradeText(grade, measured)
    local D = TRM.Dungeon
    return string.format("|cff%s%s|r%s", D.COLOR[grade], D.LABEL[grade],
        measured and " |cffaaaaaa(tested)|r" or " |cff888888(estimate)|r")
end

local TIP_KINDS = {
    { "tip", "How players beat it" },
    { "route", "Getting there" },
    { "consumes", "Consumables" },
    { "gear", "Gear" },
}

local function IsVideoOnly(e)
    return TRM.Dungeon.IsVideo(e)
end

local function RefreshDungeonDetail(page)
    local D = TRM.Dungeon
    local flow = page.flow
    flow:Reset()
    local boss, dungeon
    if dgSelected and bossSelected then boss, dungeon = D:Boss(dgSelected, bossSelected) end
    local det = page.detail
    if not boss then
        det.title:SetText("Pick a boss")
        det.sub:SetText("Choose a dungeon on the left, then a boss.")
        det.grade:SetText("")
        det.targetBtn:Hide()
        flow:Text("Each boss gets a solo check from your own numbers. Set one as your farm target and the regen window shows what's still missing.", nil, nil, 8)
        flow:Finish()
        return
    end
    local key = D.BossKey(dungeon.key, boss.name)
    local p = D:Player()
    local grade, reasons, needs = D:Estimate(boss, p)
    local measured, solos, deaths = D:Measured(key)
    det.title:SetText(boss.name)
    det.sub:SetText(string.format("%s  -  level %s", dungeon.name, boss.level and tostring(boss.level) or "?"))
    det.grade:SetText(GradeText(measured or grade, measured ~= nil))
    local t = TRM.char.farmTarget
    local isTarget = t and t.dungeon == dungeon.key and t.boss == boss.name
    det.targetBtn:SetText(isTarget and "Clear farm target" or "Set as farm target")
    det.targetBtn:Show()

    -- what's missing: the first thing to read
    flow:Header("What you need")
    local parts = {}
    for _, n in ipairs(needs) do
        if not n.info then parts[#parts + 1] = n.text:gsub(" %(.-%)$", "") end
    end
    if #parts == 0 then
        flow:Text("Nothing missing on your numbers.", "GameFontHighlightLarge", { 0.4, 0.95, 0.5 }, 4)
    else
        flow:Text(table.concat(parts, "   |cff776655-|r   "), "GameFontHighlightLarge", { 1, 0.62, 0.52 }, 4)
    end
    for _, n in ipairs(needs) do
        if n.info then flow:Text(n.text .. "  |cff888888(for reference)|r", "GameFontHighlightSmall", { 0.75, 0.7, 0.6 }, 3) end
    end
    if measured then
        flow:Text(string.format("Your tries: |cff3fe08a%d solo|r, |cffff6a5a%d died|r (last 5). They outweigh the estimate.", solos, deaths),
            "GameFontHighlightSmall", nil, 6)
    end
    for _, r in ipairs(reasons) do
        flow:Text("- " .. r, "GameFontHighlightSmall", { 0.70, 0.65, 0.55 }, 2)
    end

    -- the boss itself
    local mech = D:MechanicsFor(boss.name)
    if #mech > 0 then
        flow:Header("The boss")
        for _, e in ipairs(mech) do flow:Text("- " .. e.text, nil, nil, 3) end
        local s = mech[1].source
        local line = flow:Text("Source: " .. s.author .. ", group guide", "GameFontNormalSmall", BRONZE, 5)
        flow:LinkButton(line, s.url)
        flow.y = flow.y - 4
    end

    -- what players say
    local tips, watch = {}, {}
    for _, e in ipairs(D:TipsFor(boss.name)) do
        if IsVideoOnly(e) then watch[#watch + 1] = e else tips[#tips + 1] = e end
    end
    for _, e in ipairs(D:DungeonTipsFor(dungeon.key)) do
        if IsVideoOnly(e) then watch[#watch + 1] = e else tips[#tips + 1] = e end
    end
    if #tips == 0 then
        flow:Header("How players beat it")
        flow:Text("No player tip for this boss yet.", nil, { 0.6, 0.6, 0.6 }, 4)
    else
        local byKind = {}
        for _, e in ipairs(tips) do
            local k = e.kind or "tip"
            byKind[k] = byKind[k] or {}
            table.insert(byKind[k], e)
        end
        for _, kd in ipairs(TIP_KINDS) do
            local list = byKind[kd[1]]
            if list then
                flow:Header(kd[2])
                for _, e in ipairs(list) do flow:Card(e) end
            end
        end
    end

    -- loot worth having
    local loot = D:Loot(dungeon, boss)
    if #loot > 0 then
        flow:Header("Spirit / HP5 loot")
        for _, l in ipairs(loot) do
            local name, _, quality = TRM.API.GetItemInfo(l.id)
            local hex = "ffffffff"
            if quality and TRM.API.GetItemQualityColor then
                local _, _, _, h = TRM.API.GetItemQualityColor(quality)
                hex = h or hex
            end
            local stats = {}
            if l.spi > 0 then stats[#stats + 1] = l.spi .. " Spirit" end
            if l.hp5 > 0 then stats[#stats + 1] = l.hp5 .. " HP5" end
            flow:Text(string.format("|c%s%s|r  |cff3fe08a%s|r", hex, name or ("item " .. l.id), table.concat(stats, ", ")), nil, nil, 3)
        end
    end

    -- your tries
    local log = TRM.char.dungeonLog and TRM.char.dungeonLog[key]
    flow:Header("Your tries")
    if not log or #log == 0 then
        flow:Text("None yet. Fight it and it is logged here by itself with your real numbers: leaving the fight alive counts as a solo, dying as a loss.",
            nil, { 0.6, 0.6, 0.6 }, 4)
    else
        for i = 1, math.min(#log, 6) do
            local a = log[i]
            flow:Text(string.format("%s  -  |cff%s%s|r in %s  -  level %d, %d Spirit, %d HP5%s", date("%b %d %H:%M", a.t or 0),
                a.r == "solo" and "3fe08a" or "ff6a5a", a.r == "solo" and "solo" or "died", TRM.FormatTime(a.d or 0),
                a.lvl or 0, a.spi or 0, a.hp5 or 0, a.hps and string.format(", %.1f hp/s", a.hps) or ""), nil, nil, 3)
        end
    end

    -- videos with no written tips: one quiet line each
    if #watch > 0 then
        flow:Header("Watch")
        for _, e in ipairs(watch) do
            local line = flow:Text(e.source.title or e.source.author, "GameFontHighlightSmall", { 0.8, 0.75, 0.65 }, 4)
            flow:LinkButton(line, e.source.url)
            flow.y = flow.y - 3
        end
    end
    flow:Finish()
end

local function BuildDungeons(page)
    -- farm target strip
    page.targetLine = Skin.Text(page, "GameFontHighlight")
    page.targetLine:SetPoint("TOPLEFT", 8, -6)
    page.targetLine:SetPoint("RIGHT", -270, 0)
    page.targetLine:SetWordWrap(false)
    page.clearBtn = Skin.Button(page, "Clear target", 110, 20, function() TRM.Dungeon:SetTarget(nil) end)
    page.clearBtn:SetPoint("TOPRIGHT", -8, -2)

    -- easy upgrades: quest rewards (guaranteed) and boss drops near your level
    local easy = Skin.Panel(nil, page, 10, 10, 0.98)
    easy:SetFrameStrata("DIALOG")
    easy:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -28)
    easy:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0)
    easy:EnableMouse(true)
    easy:Hide()
    easy.title = Skin.Text(easy, "GameFontNormalLarge")
    easy.title:SetPoint("TOPLEFT", 14, -12)
    easy.title:SetTextColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3])
    easy.note = Skin.Text(easy, "GameFontDisableSmall")
    easy.note:SetPoint("TOPLEFT", easy.title, "BOTTOMLEFT", 0, -4)
    easy.note:SetPoint("RIGHT", -40, 0)
    easy.note:SetWordWrap(false)
    local close = Skin.CloseButton(easy, function() easy:Hide() end)
    close:SetPoint("TOPRIGHT", -8, -8)
    easy.list = Skin.List(easy, 40, 10, function(parent)
        local r = Skin.ItemRow(parent, 40)
        r.go = Skin.Button(r.fg, "Map", 64, 20, function(btn)
            if btn.quest then TRM.Quest:ShowOnMap(btn.quest)
            elseif btn.boss then TRM.Dungeon:SetTarget(btn.dungeon.key, btn.boss.name) end
        end)
        r.go:SetPoint("RIGHT", r, "RIGHT", -10, 0)
        r.right:ClearAllPoints()
        r.right:SetPoint("TOPRIGHT", r.go, "TOPLEFT", -10, 0)
        r.right2:ClearAllPoints()
        r.right2:SetPoint("BOTTOMRIGHT", r.go, "BOTTOMLEFT", -10, -2)
        r:SetScript("OnEnter", function(self)
            if not self.link then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetHyperlink(self.link)
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", GameTooltip_Hide)
        return r
    end, function(r, e)
        local header = e.header ~= nil
        r.icon:SetShown(not header)
        r.iconBorder:SetShown(not header)
        r.sub:SetShown(not header)
        r.right:SetShown(not header)
        r.right2:SetShown(not header)
        r.go:SetShown(not header)
        r.bar:SetShown(not header)
        if r.SetBackdropColor then
            r:SetBackdropColor(header and 0 or Skin.IRON_2[1], header and 0 or Skin.IRON_2[2], header and 0 or Skin.IRON_2[3], header and 0 or 0.97)
            r:SetBackdropBorderColor(Skin.ROW_EDGE[1], Skin.ROW_EDGE[2], Skin.ROW_EDGE[3], header and 0 or 1)
        end
        if header then
            r.link = nil
            r:SetStar(nil)
            r.left:SetText(Skin.HEX.accent .. e.header .. "|r  |cff77736a" .. e.sub .. "|r")
            return
        end
        local it = e.it
        r.link = it.link
        r:SetStar(it.id)
        r.bar:SetValue(0)
        r.icon:SetTexture(it.icon)
        local hex = "ffffffff"
        if it.quality and TRM.API.GetItemQualityColor then
            local cr, cg, cb, h = TRM.API.GetItemQualityColor(it.quality)
            if cr then r.iconBorder:SetVertexColor(cr, cg, cb, 1) end
            hex = h or hex
        end
        r.left:SetText(string.format("|c%s%s|r  |cff77736a%s|r", hex, it.name, e.slot))
        if e.quest then
            r.sub:SetText(Skin.HEX.accent .. TRM.Quest.Line(e.quest) .. "|r")
            r.go:SetText("Map")
            r.go.quest, r.go.boss, r.go.dungeon = e.quest, nil, nil
            r.go:SetShown(e.quest.starterId ~= nil)
        else
            r.sub:SetText(Skin.HEX.accent .. string.format("Drops from %s, %s (lvl %d-%d)", e.boss.name, e.dungeon.name, e.dungeon.min, e.dungeon.max) .. "|r")
            r.go:SetText("Farm")
            r.go.quest, r.go.boss, r.go.dungeon = nil, e.boss, e.dungeon
        end
        r.right:SetText(string.format("+%.0f", e.gain))
        r.right2:SetText(string.format("lvl %s%d  %d Spi", it.estimated and "~" or "", it.level, it.spi or 0))
    end)
    easy.list:SetPoint("TOPLEFT", 10, -50)
    easy.list:SetPoint("BOTTOMRIGHT", -10, 22)
    easy.empty = Skin.Text(easy, "GameFontHighlight", nil, "CENTER")
    easy.empty:SetPoint("CENTER", 0, 20)
    easy.empty:SetWidth(520)
    easy.empty:SetTextColor(Skin.BEIGE_DIM[1], Skin.BEIGE_DIM[2], Skin.BEIGE_DIM[3])
    page.easy = easy

    page.easyBtn = Skin.Button(page, "Easy upgrades", 140, 20, function()
        if easy:IsShown() then easy:Hide() return end
        local quests, bosses = TRM:EasyUpgrades()
        local rows = {}
        if #quests > 0 then
            rows[#rows + 1] = { header = "Guaranteed: quest rewards", sub = #quests .. " for your level" }
            for i = 1, math.min(#quests, 15) do rows[#rows + 1] = quests[i] end
        end
        if #bosses > 0 then
            rows[#rows + 1] = { header = "Boss drops near your level", sub = #bosses .. " in the Dungeons tab" }
            for i = 1, math.min(#bosses, 15) do rows[#rows + 1] = bosses[i] end
        end
        easy.title:SetText("Easy upgrades")
        easy.note:SetText("Better than what you wear by your Regen weights, up to 2 levels above you. Quests from Questie's database"
            .. (TRM.Quest:Available() and "" or " (Questie not loaded: no quest list)") .. ". +N = score gained.")
        easy.list.items = rows
        easy.list.offset = 0
        easy.list:Refresh()
        easy.empty:SetText(#rows == 0 and "Nothing found right now: your gear already beats what the gear list knows near your level,\nor item data is still loading (open this again in a moment)." or "")
        easy:Show()
    end, "Quest rewards (guaranteed) and boss drops near your level that beat what you wear")
    page.easyBtn:SetPoint("RIGHT", page.clearBtn, "LEFT", -8, 0)

    -- dungeons, lowest level first
    page.dungeons = Skin.List(page, 34, 10, function(parent)
        local r = Skin.ItemRow(parent, 34)
        r:SetScript("OnClick", function(self)
            dgSelected = self.dungeon.key
            bossSelected = nil
            -- open the first boss with written tips (else the first boss),
            -- so the tips the list promises are on screen at once
            local D = TRM.Dungeon
            for _, b in ipairs(self.dungeon.bosses or {}) do
                if D:BossTipCount(b.name) > 0 then bossSelected = b.name break end
            end
            bossSelected = bossSelected or (self.dungeon.bosses[1] and self.dungeon.bosses[1].name)
            TRM:RefreshBook()
        end)
        return r
    end, function(r, d)
        r.dungeon = d
        local sel = d.key == dgSelected
        if r.SetBackdropBorderColor then
            if sel then
                r:SetBackdropBorderColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3], 1)
            else
                r:SetBackdropBorderColor(Skin.ROW_EDGE[1], Skin.ROW_EDGE[2], Skin.ROW_EDGE[3], 1)
            end
        end
        r.bar:SetValue(0)
        r.icon:SetTexture(d.icon or "Interface\\Icons\\INV_Misc_Map_01")
        r.icon:SetDesaturated(false)
        r.iconBorder:SetVertexColor(0.3, 0.3, 0.3, 1)
        local lvl = UnitLevel("player")
        local inRange = lvl >= d.min - 2 and lvl <= d.max
        r.left:SetText((inRange and "|cffffffff" or "|cffaaaaaa") .. d.name .. "|r")
        r.sub:SetText(string.format("lvl %d-%d  -  %d bosses  -  %s", d.min, d.max, #d.bosses,
            TRM.Dungeon.TipText(TRM.Dungeon:TipCount(d))))
        r.right:SetText("")
        r.right2:SetText("")
    end)
    page.dungeons:SetPoint("TOPLEFT", 4, -32)
    page.dungeons:SetPoint("BOTTOMLEFT", 4, 22)
    page.dungeons:SetWidth(250)

    -- bosses of the chosen dungeon
    page.bossTitle = Skin.Text(page, "GameFontNormal")
    page.bossTitle:SetPoint("TOPLEFT", 266, -34)
    page.bosses = Skin.List(page, 34, 10, function(parent)
        local r = Skin.ItemRow(parent, 34)
        r:SetScript("OnClick", function(self)
            bossSelected = self.boss.name
            TRM:RefreshBook()
        end)
        return r
    end, function(r, b)
        r.boss = b
        local D = TRM.Dungeon
        local grade, measured = D:Grade(dgSelected, b, page.player)
        local sel = b.name == bossSelected
        if r.SetBackdropBorderColor then
            if sel then
                r:SetBackdropBorderColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3], 1)
            else
                r:SetBackdropBorderColor(Skin.ROW_EDGE[1], Skin.ROW_EDGE[2], Skin.ROW_EDGE[3], 1)
            end
        end
        r.bar:SetValue(0)
        r.icon:SetTexture(D.DOT[grade])
        r.icon:SetTexCoord(0, 1, 0, 1)
        r.icon:SetDesaturated(false)
        r.iconBorder:SetVertexColor(0, 0, 0, 0)
        local t = TRM.char.farmTarget
        local isTarget = t and t.dungeon == dgSelected and t.boss == b.name
        r.left:SetText((isTarget and "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_8:13|t " or "") .. b.name)
        r.sub:SetText(string.format("lvl %s  -  %s", b.level and tostring(b.level) or "?", D.TipText(D:BossTipCount(b.name))))
        r.right:SetText("|cff" .. D.COLOR[grade] .. D.LABEL[grade] .. "|r")
        -- real numbers beat the estimate: show the last try
        local log = TRM.char.dungeonLog and TRM.char.dungeonLog[D.BossKey(dgSelected, b.name)]
        local last = log and log[1]
        if last then
            r.right2:SetText(string.format("|cff%s%s|r |cff8a8578%s, %d Spi|r", last.r == "solo" and "7fd99a" or "d06050",
                last.r == "solo" and "soloed" or "died", TRM.FormatTime(last.d or 0), last.spi or 0))
        else
            r.right2:SetText("|cff77736aestimate|r")
        end
    end)
    page.bosses:SetPoint("TOPLEFT", 262, -52)
    page.bosses:SetPoint("BOTTOMLEFT", 262, 22)
    page.bosses:SetWidth(290)

    -- the boss: grade, what's missing, mechanics, sourced tips, loot, attempts
    local det = Skin.Inset(page)
    det:SetPoint("TOPLEFT", 562, -32)
    det:SetPoint("BOTTOMRIGHT", -4, 4)
    page.detail = det
    det.title = Skin.Text(det, "GameFontNormalLarge")
    det.title:SetPoint("TOPLEFT", 10, -10)
    det.title:SetPoint("RIGHT", -140, 0)
    det.title:SetWordWrap(false)
    det.sub = Skin.Text(det, "GameFontDisableSmall")
    det.sub:SetPoint("TOPLEFT", det.title, "BOTTOMLEFT", 0, -4)
    det.grade = Skin.Text(det, "GameFontHighlightLarge")
    det.grade:SetPoint("TOPLEFT", det.sub, "BOTTOMLEFT", 0, -6)
    det.grade:SetPoint("RIGHT", -10, 0)
    det.targetBtn = Skin.Button(det, "Set as farm target", 126, 20, function()
        local t = TRM.char.farmTarget
        if t and t.dungeon == dgSelected and t.boss == bossSelected then
            TRM.Dungeon:SetTarget(nil)
        else
            TRM.Dungeon:SetTarget(dgSelected, bossSelected)
        end
    end, "Your farm target shows in the regen window with what's still missing,\nand each fight with it is logged here.")
    det.targetBtn:SetPoint("TOPRIGHT", -10, -10)
    local scroll = CreateFrame("ScrollFrame", nil, det, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 6, -70)
    scroll:SetPoint("BOTTOMRIGHT", -28, 8)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(300, 10)
    scroll:SetScrollChild(content)
    scroll:SetScript("OnSizeChanged", function(self, w)
        content:SetWidth(w)
        if page:IsShown() then TRM:Safe("dungeon detail", RefreshDungeonDetail, page) end
    end)
    page.scroll = scroll
    page.flow = NewFlow(content)

    local note = Skin.Text(page, "GameFontDisableSmall")
    note:SetPoint("BOTTOMLEFT", 8, 6)
    note:SetPoint("RIGHT", det, "LEFT", -10, 0)
    note:SetText("Boss names and levels: DungeonJournal (Exehn). Grades are estimates until you fight a boss; then your real tries count.")
end

local function RefreshDungeons(page)
    local D = TRM.Dungeon
    local list = D:List()
    if not dgSelected and #list > 0 then
        local lvl = UnitLevel("player")
        dgSelected = list[1].key
        for _, d in ipairs(list) do
            if lvl >= d.min - 2 and lvl <= d.max then dgSelected = d.key break end
        end
    end
    page.player = D:Player()
    local cur = D:Find(dgSelected)
    if cur and not bossSelected then
        for _, b in ipairs(cur.bosses or {}) do
            if D:BossTipCount(b.name) > 0 then bossSelected = b.name break end
        end
        bossSelected = bossSelected or (cur.bosses[1] and cur.bosses[1].name)
    end

    local name, text = D:TargetLine()
    if name then
        page.targetLine:SetText("|cffffd100Farm target:|r " .. name .. "  -  " .. text)
        page.clearBtn:Show()
    else
        page.targetLine:SetText("|cffffd100Farm target:|r |cff888888none - pick a boss and press Set as farm target|r")
        page.clearBtn:Hide()
    end

    page.dungeons.items = list
    page.dungeons:Refresh()
    local d = D:Find(dgSelected)
    page.bossTitle:SetText(d and (d.name .. "  |cff888888lvl " .. d.min .. "-" .. d.max .. "|r") or "")
    page.bosses.items = d and d.bosses or {}
    page.bosses:Refresh()
    RefreshDungeonDetail(page)
end

-------------------------------------------------------------------------------
-- Talents: your three trees read from the game, a recommended leveling
-- build (Fury or Protection) drawn on them, the next point to take, and the
-- whole order with the level each point lands at.
-------------------------------------------------------------------------------
local TAL_SIZE = 32
local ORDER_W = 250

local function TT(en, pt)
    return (TRM.db and TRM.db.lang == "pt") and pt or en
end

-- Talents, read from the game. WoW Forever serves its classic-style trees
-- through the modern trait API (C_ClassTalents / C_Traits): every talent is a
-- node with a position, ranks and edges to the talents it unlocks. Older
-- clients use GetTalentInfo. Both give the same shape:
--   talents[name] = { name, tab, index, tier, column, rank, max, icon,
--                     meets, spellID, prereq (name of the required talent) }
--   tabs[i] = { name, icon, spent, file, talents = { ... } }

local TREE_ORDER = { "arms", "fury", "prot" }          -- warrior trees, left to right
local TREE_ART = { arms = "WarriorArms", fury = "WarriorFury", prot = "WarriorProtection" }

local function SpellNameIcon(id)
    if not id then return nil end
    if C_Spell and C_Spell.GetSpellInfo then
        local ok, info = pcall(C_Spell.GetSpellInfo, id)
        if ok and type(info) == "table" then return info.name, info.iconID end
    end
    if GetSpellInfo then
        local ok, name, _, icon = pcall(GetSpellInfo, id)
        if ok then return name, icon end
    end
end

-- Distinct values (within a tolerance) -> index 1..n, smallest first.
local function Ranks(values)
    table.sort(values)
    -- what counts as "the same row/column" scales with the tree's size, so
    -- it works whatever units the client uses for positions
    local tol = math.max(1, ((values[#values] or 0) - (values[1] or 0)) / 14)
    local steps = {}
    for _, v in ipairs(values) do
        if #steps == 0 or v - steps[#steps] > tol then steps[#steps + 1] = v end
    end
    return function(v)
        local best, bi = math.huge, 1
        for i, s in ipairs(steps) do
            local d = math.abs(v - s)
            if d < best then best, bi = d, i end
        end
        return bi
    end
end

local function TreeKey(name)
    name = (name or ""):lower()
    if name:find("arms") then return "arms" end
    if name:find("fury") then return "fury" end
    if name:find("prot") then return "prot" end
end

local function ReadTraits()
    if not (C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_Traits and C_Traits.GetConfigInfo
        and C_Traits.GetTreeNodes and C_Traits.GetNodeInfo) then return nil end
    local ok, configID = pcall(C_ClassTalents.GetActiveConfigID)
    if not ok or not configID then return nil end
    local ci = C_Traits.GetConfigInfo(configID)
    if not (ci and ci.treeIDs) then return nil end

    -- every visible node with its talent
    local nodes = {}
    for _, treeID in ipairs(ci.treeIDs) do
        for _, nodeID in ipairs(C_Traits.GetTreeNodes(treeID) or {}) do
            local okN, ni = pcall(C_Traits.GetNodeInfo, configID, nodeID)
            if okN and ni and ni.isVisible ~= false and ni.posX and ni.posY then
                local entryID = ni.activeEntry and (type(ni.activeEntry) == "table" and ni.activeEntry.entryID or ni.activeEntry)
                    or (ni.entryIDs and ni.entryIDs[1])
                local ei = entryID and C_Traits.GetEntryInfo and C_Traits.GetEntryInfo(configID, entryID)
                local di = ei and ei.definitionID and C_Traits.GetDefinitionInfo and C_Traits.GetDefinitionInfo(ei.definitionID)
                local spellID = di and (di.spellID or di.overriddenSpellID)
                local name, icon = SpellNameIcon(spellID)
                name = (di and di.overrideName) or name
                icon = (di and di.overrideIcon) or icon
                if name then
                    nodes[#nodes + 1] = { id = nodeID, ni = ni, name = name, icon = icon, spellID = spellID, entryID = entryID,
                        x = ni.posX, y = ni.posY, sub = ni.subTreeID, treeID = treeID }
                end
            end
        end
    end
    if #nodes == 0 then return nil end

    -- split into the three trees: by sub-tree (named by the game), else by x
    local groups, gorder = {}, {}
    for _, n in ipairs(nodes) do
        local g = n.sub or n.treeID
        if not groups[g] then
            groups[g] = { nodes = {}, sumX = 0 }
            gorder[#gorder + 1] = g
        end
        table.insert(groups[g].nodes, n)
        groups[g].sumX = groups[g].sumX + n.x
    end
    if #gorder < 3 then
        -- one shared tree: cut it into thirds by x
        local minX, maxX = math.huge, -math.huge
        for _, n in ipairs(nodes) do minX, maxX = math.min(minX, n.x), math.max(maxX, n.x) end
        groups, gorder = {}, { 1, 2, 3 }
        for i = 1, 3 do groups[i] = { nodes = {}, sumX = 0 } end
        for _, n in ipairs(nodes) do
            local t = (n.x - minX) / math.max(1, maxX - minX)
            local i = t < 0.333 and 1 or (t < 0.666 and 2 or 3)
            table.insert(groups[i].nodes, n)
            groups[i].sumX = groups[i].sumX + n.x
        end
    end
    -- name each group, then order Arms / Fury / Protection (else left to right)
    for _, g in ipairs(gorder) do
        local grp = groups[g]
        grp.avgX = grp.sumX / math.max(1, #grp.nodes)
        if type(g) == "number" and C_Traits.GetSubTreeInfo and grp.nodes[1].sub then
            local okS, si = pcall(C_Traits.GetSubTreeInfo, configID, g)
            grp.name = okS and si and si.name or nil
        end
    end
    table.sort(gorder, function(a, b) return groups[a].avgX < groups[b].avgX end)
    local ordered = {}
    for _, key in ipairs(TREE_ORDER) do
        for i, g in ipairs(gorder) do
            if g and TreeKey(groups[g].name) == key then
                ordered[#ordered + 1] = groups[g]
                gorder[i] = false
            end
        end
    end
    for _, g in ipairs(gorder) do
        if g and #ordered < 3 then ordered[#ordered + 1] = groups[g] end
    end

    local out, tabs, byId = {}, {}, {}
    local DEFAULT = { "Arms", "Fury", "Protection" }
    for tab, grp in ipairs(ordered) do
        if tab > 3 then break end
        local xs, ys = {}, {}
        for _, n in ipairs(grp.nodes) do xs[#xs + 1] = n.x ys[#ys + 1] = n.y end
        local col, tier = Ranks(xs), Ranks(ys)
        local name = grp.name or DEFAULT[tab]
        local tb = { name = name, spent = 0, file = TREE_ART[TreeKey(name) or TREE_ORDER[tab]], talents = {} }
        for _, n in ipairs(grp.nodes) do
            local ni = n.ni
            local rank = ni.currentRank or ni.ranksPurchased or 0
            local t = { name = n.name, tab = tab, index = n.id, tier = tier(n.y), column = math.min(4, col(n.x)),
                rank = rank, max = ni.maxRanks or 1, icon = n.icon, meets = true, spellID = n.spellID, entryID = n.entryID }
            tb.spent = tb.spent + rank
            if not out[n.name] then out[n.name] = t end
            byId[n.id] = t
            table.insert(tb.talents, t)
        end
        tabs[tab] = tb
    end
    -- prerequisites: a node's edges point at the talents it unlocks
    for _, n in ipairs(nodes) do
        local from = byId[n.id]
        for _, e in ipairs(n.ni.visibleEdges or {}) do
            local to = e.targetNode and byId[e.targetNode]
            if from and to then to.prereq = from.name end
        end
    end
    -- unspent points from the tree's currency, when the client tells
    local unspent
    if C_Traits.GetTreeCurrencyInfo and ci.treeIDs[1] then
        local okC, cur = pcall(C_Traits.GetTreeCurrencyInfo, configID, ci.treeIDs[1], false)
        if okC and type(cur) == "table" and cur[1] then unspent = cur[1].quantity end
    end
    return out, tabs, unspent
end

-- GetTalentTabInfo returns (name, icon, spent, file) on classic clients and
-- (id, name, desc, icon, spent, file, ...) on later ones.
local function TabInfo(tab)
    local a, b, c, d, e, f = GetTalentTabInfo(tab)
    if type(a) == "number" and type(b) == "string" then return b, d, e or 0, f end
    return a, b, c or 0, d
end

local function ReadClassic()
    local out, tabs = {}, {}
    local n = GetNumTalentTabs and GetNumTalentTabs() or 0
    for tab = 1, n do
        local name, icon, spent, file = TabInfo(tab)
        tabs[tab] = { name = name or ("Tree " .. tab), icon = icon, spent = spent or 0, file = file, talents = {} }
        for i = 1, (GetNumTalents(tab) or 0) do
            local tName, tIcon, tier, column, rank, maxRank, _, meets = GetTalentInfo(tab, i)
            if tName then
                local t = { name = tName, tab = tab, index = i, tier = tier, column = column, rank = rank or 0,
                    max = maxRank or 1, icon = tIcon, meets = meets ~= false and meets ~= 0 }
                out[tName] = t
                table.insert(tabs[tab].talents, t)
            end
        end
    end
    -- prerequisite names
    for _, tb in ipairs(tabs) do
        for _, t in ipairs(tb.talents) do
            local pTier, pCol = GetTalentPrereqs and GetTalentPrereqs(t.tab, t.index)
            if pTier and pCol then
                for _, o in ipairs(tb.talents) do
                    if o.tier == pTier and o.column == pCol then t.prereq = o.name end
                end
            end
        end
    end
    local unspent = UnitCharacterPoints and UnitCharacterPoints("player") or nil
    return out, tabs, unspent
end

-- Every talent: by name -> { tab, index, tier, column, rank, max, icon, ... }
function TRM:ReadTalents()
    local ok, out, tabs, unspent = pcall(ReadTraits)
    if ok and out then return out, tabs, unspent end
    return ReadClassic()
end

-- The build against your ranks: steps with level and state, the next pick,
-- targets by talent name, names the server doesn't have.
function TRM:PlanBuild(key, talents, tabs)
    local b = type(key) == "table" and key or (TRM.TalentBuilds and TRM.TalentBuilds[key])
    if not b then return nil end
    local target, steps, missing = {}, {}, {}
    local have = {}             -- points already counted per talent, walking the order
    local level = 9
    for _, s in ipairs(b.order) do
        local name, pts = s[1], s[2]
        local t = talents[name]
        if not t then
            missing[#missing + 1] = name
        else
            target[name] = (target[name] or 0) + pts
            for _ = 1, pts do
                level = level + 1
                have[name] = (have[name] or 0) + 1
                steps[#steps + 1] = { name = name, rank = have[name], max = t.max, level = level, t = t,
                    done = t.rank >= have[name] }
            end
        end
    end
    -- next pick: the first step not done whose tier is open (5 points per
    -- tier in that tree) and whose prerequisite is met
    -- (blocked: your points elsewhere don't open its tier or prerequisite yet)
    local nextStep
    for _, st in ipairs(steps) do
        if not st.done then
            local tabSpent = tabs[st.t.tab] and tabs[st.t.tab].spent or 0
            st.needTier = math.max(0, (st.t.tier - 1) * 5 - tabSpent)
            st.blocked = st.needTier > 0 or not st.t.meets
            nextStep = st
            break
        end
    end
    return { build = b, steps = steps, target = target, missing = missing, nextStep = nextStep }
end

local talentBuild               -- chosen build key (saved per character)

local function TalentButton(parent)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(TAL_SIZE, TAL_SIZE)
    b.edge = Skin.Fill(b, 0, 0, 0, 1, "BACKGROUND")
    b.edge:SetPoint("TOPLEFT", -2, 2)
    b.edge:SetPoint("BOTTOMRIGHT", 2, -2)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.rankBg = Skin.Fill(b, 0, 0, 0, 0.85, "OVERLAY")
    b.rankBg:SetPoint("BOTTOMRIGHT", 3, -3)
    b.rankBg:SetSize(24, 12)
    b.rank = b:CreateFontString(nil, "OVERLAY")
    b.rank:SetFont("Fonts\\ARIALN.TTF", 10, "")
    b.rank:SetPoint("CENTER", b.rankBg, "CENTER", 0, 0)
    -- the build's target rank, top-left
    b.goal = b:CreateFontString(nil, "OVERLAY")
    b.goal:SetFont("Fonts\\ARIALN.TTF", 10, "OUTLINE")
    b.goal:SetPoint("TOPLEFT", -3, 4)
    -- the next pick: a beige ring that breathes
    b.ring = b:CreateTexture(nil, "BACKGROUND", nil, -1)
    b.ring:SetTexture(Skin.FLAT)
    b.ring:SetPoint("TOPLEFT", -5, 5)
    b.ring:SetPoint("BOTTOMRIGHT", 5, -5)
    b.ring:Hide()
    b:SetScript("OnEnter", function(self)
        if not self.t then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if self.t.spellID and GameTooltip.SetSpellByID then
            GameTooltip:SetSpellByID(self.t.spellID)
        elseif GameTooltip.SetTalent and type(self.t.index) == "number" and self.t.index < 100 then
            GameTooltip:SetTalent(self.t.tab, self.t.index)
        else
            GameTooltip:SetText(self.t.name, 1, 1, 1)
        end
        if self.goalN then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(string.format(TT("Build: %d of %d points", "Build: %d de %d pontos"), self.goalN, self.t.max),
                Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3])
            if self.isNext then GameTooltip:AddLine(TT("Your next point goes here.", "Seu proximo ponto vai aqui."), 0.5, 0.9, 0.6) end
        else
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(TT("Not in this build.", "Fora desta build."), 0.6, 0.6, 0.6)
        end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", function(self, button)
        if talentBuild == "custom" and self.t then
            TRM:PlanTalent(self.t, button == "RightButton" and -1 or 1)
            if self:IsMouseOver() then self:GetScript("OnEnter")(self) end
        end
    end)
    return b
end

local function TreePanel(parent)
    local f = CreateFrame("Frame", nil, parent, Skin.TEMPLATE)
    if f.SetBackdrop then
        f:SetBackdrop(Skin.ROUND_SM)
        f:SetBackdropColor(Skin.BOX[1], Skin.BOX[2], Skin.BOX[3], 0.95)
        f:SetBackdropBorderColor(Skin.BOX_EDGE[1], Skin.BOX_EDGE[2], Skin.BOX_EDGE[3], 1)
    end
    -- the game's own talent background for the tree, faint
    f.bg = {}
    local parts = { { "TopLeft", "TOPLEFT", 0.8, 0.75 }, { "TopRight", "TOPRIGHT", 0.2, 0.75 },
        { "BottomLeft", "BOTTOMLEFT", 0.8, 0.25 }, { "BottomRight", "BOTTOMRIGHT", 0.2, 0.25 } }
    for i, part in ipairs(parts) do
        local t = f:CreateTexture(nil, "BACKGROUND", nil, 1)
        t:SetAlpha(0.32)
        f.bg[i] = { tex = t, suffix = part[1], point = part[2], w = part[3], h = part[4] }
    end
    f.shade = Skin.Fill(f, 0, 0, 0, 1, "BORDER")      -- above the art, below the buttons
    f.shade:SetPoint("TOPLEFT", 3, -3)
    f.shade:SetPoint("BOTTOMRIGHT", -3, 3)
    Skin.Gradient(f.shade, { 0, 0, 0, 0.15 }, { 0, 0, 0, 0.55 })
    Skin.Corners(f, 5, Skin.BEIGE, 0.45, 4)
    f.title = Skin.Text(f, "GameFontNormalLarge", nil, "CENTER")
    f.title:SetPoint("TOP", 0, -10)
    f.title:SetTextColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3])
    f.sub = Skin.Text(f, "GameFontDisableSmall", nil, "CENTER")
    f.sub:SetPoint("TOP", f.title, "BOTTOM", 0, -3)
    f.buttons = {}
    f.lines = {}
    return f
end

local function LayoutBg(f, file)
    local w, h = f:GetWidth() - 6, f:GetHeight() - 6
    for _, p in ipairs(f.bg) do
        if file then
            p.tex:SetTexture("Interface\\TalentFrame\\" .. file .. "-" .. p.suffix)
            p.tex:ClearAllPoints()
            p.tex:SetPoint(p.point, f, p.point, p.point:find("LEFT") and 3 or -3, p.point:find("TOP") and -3 or 3)
            p.tex:SetSize(w * p.w, h * p.h)
            p.tex:Show()
        else
            p.tex:Hide()
        end
    end
end

-------------------------------------------------------------------------------
-- My build: plan your own talents on the real trees. Left-click a talent to
-- add a point, right-click to take one back. The game's rules apply: 5 points
-- per tier in that tree, a prerequisite maxed first, 51 points in all. The
-- plan is one talent name per point, in the order you clicked (saved per
-- character), so it also gives the level each point lands at.
-------------------------------------------------------------------------------
local MAX_POINTS = 51

local function CustomOrder()
    TRM.char.talentCustom = TRM.char.talentCustom or {}
    return TRM.char.talentCustom
end

-- The custom plan as a build the planner understands (one point per step).
local function CustomBuild()
    local order = {}
    for _, name in ipairs(CustomOrder()) do order[#order + 1] = { name, 1 } end
    return {
        name = "My build", pt = "Minha build", icon = "Interface\\Icons\\INV_Misc_Note_02",
        about = "Your own plan on the real trees. Left-click a talent: +1 point. Right-click: -1. Start from a build below or from what you have now.",
        aboutPt = "Seu proprio plano nas arvores reais. Clique esquerdo num talento: +1 ponto. Direito: -1. Comece de uma build abaixo ou do que voce tem agora.",
        order = order,
    }
end

-- Walks a list of names and checks every point against the rules.
-- Returns ok, or false and the reason for the first bad point.
local function ValidOrder(names, talents, tabs)
    local count, inTab, total = {}, {}, 0
    for _, name in ipairs(names) do
        local t = talents[name]
        if t then
            if (count[name] or 0) >= t.max then return false, name .. ": already at max rank" end
            if (inTab[t.tab] or 0) < (t.tier - 1) * 5 then
                return false, string.format("%s needs %d points in %s first", name, (t.tier - 1) * 5, tabs[t.tab].name)
            end
            local pre = t.prereq and talents[t.prereq]
            if pre and (count[pre.name] or 0) < pre.max then
                return false, string.format("%s needs %s maxed first", name, pre.name)
            end
            count[name] = (count[name] or 0) + 1
            inTab[t.tab] = (inTab[t.tab] or 0) + 1
            total = total + 1
            if total > MAX_POINTS then return false, "51 points is the most you can spend" end
        end
    end
    return true
end

-- +1 / -1 point on a talent in the custom plan.
function TRM:PlanTalent(t, delta)
    local talents, tabs = self:ReadTalents()
    local order = CustomOrder()
    if delta > 0 then
        local test = {}
        for i, n in ipairs(order) do test[i] = n end
        test[#test + 1] = t.name
        local ok, why = ValidOrder(test, talents, tabs)
        if not ok then
            UIErrorsFrame:AddMessage(why, 1, 0.3, 0.3)
            return
        end
        order[#order + 1] = t.name
    else
        local at
        for i = #order, 1, -1 do
            if order[i] == t.name then at = i break end
        end
        if not at then return end
        table.remove(order, at)
        local ok = ValidOrder(order, talents, tabs)
        if not ok then
            table.insert(order, at, t.name)
            UIErrorsFrame:AddMessage("Other planned points depend on this one: take those back first.", 1, 0.3, 0.3)
            return
        end
    end
    self:RefreshBook()
end

-- Start the plan from a recommended build or from your talents now.
function TRM:PlanFrom(source)
    local order = CustomOrder()
    wipe(order)
    if source == "mine" then
        local _, tabs = self:ReadTalents()
        local list = {}
        for _, tb in ipairs(tabs) do
            for _, t in ipairs(tb.talents) do
                if t.rank > 0 then list[#list + 1] = t end
            end
        end
        -- tier by tier, so every point is legal in order
        table.sort(list, function(a, b)
            if a.tier ~= b.tier then return a.tier < b.tier end
            if a.tab ~= b.tab then return a.tab < b.tab end
            return a.column < b.column
        end)
        for _, t in ipairs(list) do
            for _ = 1, t.rank do order[#order + 1] = t.name end
        end
    elseif source ~= "empty" and TRM.TalentBuilds[source] then
        for _, s in ipairs(TRM.TalentBuilds[source].order) do
            for _ = 1, s[2] do order[#order + 1] = s[1] end
        end
    end
    self:RefreshBook()
end

local function BuildTalents(page)
    page.title = Skin.Text(page, "GameFontNormal")
    page.title:SetFont("Fonts\\MORPHEUS.TTF", 17, "")
    page.title:SetTextColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3])
    page.title:SetPoint("TOPLEFT", 6, -4)
    -- the build picker: one button that opens the list (each build with its author)
    local function Pick(k)
        talentBuild = k
        TRM.char.talentBuild = k
        page.scrolledTo = nil
        if page.menu then page.menu:Hide() end
        TRM:RefreshBook()
    end
    page.pickBtn = Skin.Button(page, "", 330, 22, function()
        page.menu:SetShown(not page.menu:IsShown())
        if page.advice then page.advice:Hide() end
    end, "Choose a build")
    page.pickBtn:SetPoint("LEFT", page.title, "RIGHT", 16, 0)
    page.pickBtn.text:SetJustifyH("LEFT")
    local menu = Skin.Panel(nil, page, 330, 20, 0.98)
    menu:SetFrameStrata("DIALOG")
    menu:SetPoint("TOPLEFT", page.pickBtn, "BOTTOMLEFT", 0, -4)
    menu:EnableMouse(true)
    menu:Hide()
    local keys = {}
    for _, k in ipairs(TRM.TalentBuildOrder or {}) do keys[#keys + 1] = k end
    keys[#keys + 1] = "custom"
    for i, k in ipairs(keys) do
        local row = CreateFrame("Button", nil, menu)
        row:SetHeight(34)
        row:SetPoint("TOPLEFT", 8, -8 - (i - 1) * 36)
        row:SetPoint("RIGHT", menu, "RIGHT", -8, 0)
        row.hl = row:CreateTexture(nil, "HIGHLIGHT")
        row.hl:SetTexture(Skin.FLAT)
        row.hl:SetVertexColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], 0.08)
        row.hl:SetAllPoints()
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(26, 26)
        row.icon:SetPoint("LEFT", 4, 0)
        row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        row.name = Skin.Text(row, "GameFontNormal")
        row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 8, 0)
        row.by = Skin.Text(row, "GameFontDisableSmall")
        row.by:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", 8, 0)
        local b = TRM.TalentBuilds[k]
        row.icon:SetTexture(b and b.icon or "Interface\\Icons\\INV_Misc_Note_02")
        row.key = k
        row:SetScript("OnClick", function() Pick(k) end)
        menu[i] = row
    end
    menu:SetHeight(16 + #keys * 36)
    menu.rows = keys
    page.menu = menu

    -- "Fury or Prot?": what each source says about when to level what
    page.adviceBtn = Skin.Button(page, "Fury or Prot?", 110, 22, function()
        page.advice:SetShown(not page.advice:IsShown())
        page.menu:Hide()
    end, "When to level Fury, Arms or Protection - from KallTorak, Ahlaundoh and MetaGoblin")
    page.adviceBtn:SetPoint("LEFT", page.pickBtn, "RIGHT", 8, 0)
    local adv = Skin.Panel(nil, page, 460, 20, 0.98)
    adv:SetFrameStrata("DIALOG")
    adv:SetPoint("TOPLEFT", page.adviceBtn, "BOTTOMLEFT", 0, -4)
    adv:EnableMouse(true)
    adv:Hide()
    adv.title = Skin.Text(adv, "GameFontNormal")
    adv.title:SetPoint("TOPLEFT", 14, -12)
    adv.title:SetTextColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3])
    adv.lines = {}
    local y = -34
    for i, a in ipairs(TRM.TalentAdvice or {}) do
        local who = Skin.Text(adv, "GameFontNormalSmall")
        who:SetPoint("TOPLEFT", 14, y)
        who:SetTextColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3])
        who:SetText(a.who)
        local text = Skin.Text(adv, "GameFontHighlightSmall")
        text:SetPoint("TOPLEFT", who, "BOTTOMLEFT", 0, -4)
        text:SetWidth(430)
        text:SetJustifyV("TOP")
        text:SetSpacing(2)
        adv.lines[i] = { text = text, data = a }
        text:SetText(a.en)
        y = y - 22 - math.max(14, text:GetStringHeight()) - 10
    end
    adv:SetHeight(-y + 6)
    page.advice = adv

    page.status = Skin.Text(page, "GameFontHighlightSmall", nil, "RIGHT")
    page.status:SetPoint("TOPRIGHT", -6, -8)
    page.about = Skin.Text(page, "GameFontHighlightSmall")
    page.about:SetPoint("TOPLEFT", 6, -32)
    page.about:SetPoint("RIGHT", page, "RIGHT", -ORDER_W - 20, 0)
    page.about:SetJustifyV("TOP")
    page.about:SetHeight(28)
    page.about:SetTextColor(Skin.TEXT[1], Skin.TEXT[2], Skin.TEXT[3])

    -- the three trees
    page.trees = {}
    for i = 1, 3 do
        page.trees[i] = TreePanel(page)
    end
    local function PlaceTrees()
        local w = page:GetWidth() - ORDER_W - 20
        if w <= 0 then return end
        local tw = math.floor((w - 16) / 3)
        for i, f in ipairs(page.trees) do
            f:ClearAllPoints()
            f:SetPoint("TOPLEFT", (i - 1) * (tw + 8), -66)
            f:SetPoint("BOTTOM", page, "BOTTOM", 0, 4)
            f:SetWidth(tw)
        end
    end
    page:SetScript("OnSizeChanged", function() PlaceTrees() if page:IsShown() then TRM:RefreshBook() end end)
    PlaceTrees()

    -- right: the next point and the order
    local nx = CreateFrame("Frame", nil, page, Skin.TEMPLATE)
    nx:SetPoint("TOPRIGHT", -2, -30)
    nx:SetSize(ORDER_W, 66)
    if nx.SetBackdrop then
        nx:SetBackdrop(Skin.ROUND_SM)
        nx:SetBackdropColor(Skin.BEIGE_DEEP[1], Skin.BEIGE_DEEP[2], Skin.BEIGE_DEEP[3], 1)
        nx:SetBackdropBorderColor(Skin.CARD_EDGE[1], Skin.CARD_EDGE[2], Skin.CARD_EDGE[3], 1)
    end
    nx.icon = nx:CreateTexture(nil, "ARTWORK")
    nx.icon:SetSize(38, 38)
    nx.icon:SetPoint("LEFT", 12, 0)
    nx.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    nx.label = nx:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    nx.label:SetPoint("TOPLEFT", nx.icon, "TOPRIGHT", 10, -1)
    nx.label:SetTextColor(Skin.INK_DIM[1], Skin.INK_DIM[2], Skin.INK_DIM[3])
    nx.label:SetShadowOffset(0, 0)
    nx.name = nx:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    nx.name:SetPoint("TOPLEFT", nx.label, "BOTTOMLEFT", 0, -3)
    nx.name:SetPoint("RIGHT", nx, "RIGHT", -10, 0)
    nx.name:SetJustifyH("LEFT")
    nx.name:SetWordWrap(false)
    nx.name:SetTextColor(Skin.INK[1], Skin.INK[2], Skin.INK[3])
    nx.name:SetShadowOffset(0, 0)
    nx.sub = nx:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    nx.sub:SetPoint("TOPLEFT", nx.name, "BOTTOMLEFT", 0, -3)
    nx.sub:SetPoint("RIGHT", nx, "RIGHT", -10, 0)
    nx.sub:SetJustifyH("LEFT")
    nx.sub:SetWordWrap(false)
    nx.sub:SetTextColor(Skin.INK_DIM[1], Skin.INK_DIM[2], Skin.INK_DIM[3])
    nx.sub:SetShadowOffset(0, 0)
    page.next = nx

    local bar = CreateFrame("Frame", nil, page)
    bar:SetPoint("TOPLEFT", nx, "BOTTOMLEFT", 0, -8)
    bar:SetSize(ORDER_W, 22)
    local starts = {
        { "ahl_fury", "Fury", "Start from Ahlaundoh's Fury build" }, { "kt_prot", "Prot", "Start from KallTorak's Protection build" },
        { "mine", "Mine", "Start from the talents you have now" }, { "empty", "Clear", "Empty plan" },
    }
    local bw = math.floor((ORDER_W - 3 * 4) / 4)
    for i, d in ipairs(starts) do
        local b = Skin.Button(bar, d[2], bw, 22, function() TRM:PlanFrom(d[1]) end, d[3])
        b:SetPoint("LEFT", (i - 1) * (bw + 4), 0)
    end
    page.planBar = bar

    page.orderTitle = Skin.Text(page, "GameFontNormal")
    page.orderTitle:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 2, -12)
    page.orderTitle:SetTextColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3])
    page.order = Skin.List(page, 20, 20, function(parent)
        local r = CreateFrame("Frame", nil, parent)
        r:SetHeight(20)
        r.bg = Skin.Fill(r, Skin.IRON_2[1], Skin.IRON_2[2], Skin.IRON_2[3], 0.9)
        r.bg:SetAllPoints()
        r.lvl = Skin.Text(r, "GameFontDisableSmall", nil, "RIGHT")
        r.lvl:SetPoint("LEFT", 4, 0)
        r.lvl:SetWidth(26)
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(16, 16)
        r.icon:SetPoint("LEFT", r.lvl, "RIGHT", 6, 0)
        r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        r.rank = Skin.Text(r, "GameFontHighlightSmall", nil, "RIGHT")
        r.rank:SetPoint("RIGHT", -6, 0)
        r.name = Skin.Text(r, "GameFontHighlightSmall")
        r.name:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
        r.name:SetPoint("RIGHT", r.rank, "LEFT", -6, 0)
        r.name:SetWordWrap(false)
        return r
    end, function(r, st)
        r.lvl:SetText(page.noOrder and "" or st.level)
        r.icon:SetTexture(st.t.icon)
        r.icon:SetDesaturated(st.done)
        r.rank:SetText(st.rank .. "/" .. st.max)
        if st.done then
            r.name:SetText("|cff77736a" .. st.name .. "|r")
            r.rank:SetTextColor(0.45, 0.70, 0.50)
            r.bg:SetAlpha(0.35)
        elseif st == page.nextStep then
            r.name:SetText(Skin.HEX.bright .. st.name .. "|r")
            r.rank:SetTextColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3])
            r.bg:SetAlpha(1)
        else
            r.name:SetText(st.name)
            r.rank:SetTextColor(Skin.TEXT[1], Skin.TEXT[2], Skin.TEXT[3])
            r.bg:SetAlpha(0.8)
        end
    end)
    page.order:SetPoint("TOPLEFT", page.orderTitle, "BOTTOMLEFT", -2, -6)
    page.order:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -2, 20)
    page.order:SetWidth(ORDER_W)

    -- the next pick's ring breathes gently
    local t = 0
    page:SetScript("OnUpdate", function(_, elapsed)
        t = t + elapsed
        local b = page.nextButton
        if b and b.ring:IsShown() then
            b.ring:SetAlpha(0.55 + 0.35 * math.sin(t * 3))
        end
    end)
end

local function RefreshTalents(page)
    talentBuild = talentBuild or TRM.char.talentBuild or "kt_prot"
    if talentBuild ~= "custom" and not TRM.TalentBuilds[talentBuild] then talentBuild = "kt_prot" end
    local talents, tabs, unspentPts = TRM:ReadTalents()
    local custom = talentBuild == "custom"
    local plan = TRM:PlanBuild(custom and CustomBuild() or talentBuild, talents, tabs)
    local b = plan and plan.build
    page.planBar:SetShown(custom)
    page.planBar:SetHeight(custom and 22 or 1)
    page.title:SetText(TT("Talents", "Talentos"))
    local function Label(k)
        local bd = TRM.TalentBuilds[k]
        if not bd then return TT("My build", "Minha build"), TT("Your own plan", "Seu proprio plano") end
        return TT(bd.name, bd.pt), bd.author
    end
    local nm, by = Label(talentBuild)
    page.pickBtn:SetText(nm .. "  |cff8a8578-  " .. by .. "|r")
    for i, k in ipairs(page.menu.rows) do
        local row = page.menu[i]
        local rn, rb = Label(k)
        row.name:SetText(rn)
        row.name:SetTextColor(k == talentBuild and Skin.BEIGE[1] or Skin.TEXT[1], k == talentBuild and Skin.BEIGE[2] or Skin.TEXT[2],
            k == talentBuild and Skin.BEIGE[3] or Skin.TEXT[3])
        row.by:SetText(rb)
    end
    local src = TRM.TalentBuilds[talentBuild]
    page.about:SetText((b and TT(b.about, b.aboutPt) or "")
        .. ((src and src.author) and ("  |cff8a8578- " .. TT("from ", "de ") .. src.author .. "|r") or ""))
    page.advice.title:SetText(TT("Fury or Prot? What the sources say", "Fury ou Prot? O que as fontes dizem"))
    for _, l in ipairs(page.advice.lines) do l.text:SetText(TT(l.data.en, l.data.pt)) end
    page.adviceBtn:SetText(TT("Fury or Prot?", "Fury ou Prot?"))
    page.noOrder = src and src.noOrder
    local unspent = unspentPts or 0
    local spent = 0
    for _, tb in ipairs(tabs) do spent = spent + (tb.spent or 0) end
    page.status:SetText(string.format(TT("Level %d  /  %d spent  /  %s unspent", "Nivel %d  /  %d gastos  /  %s livres"),
        UnitLevel("player"), spent, (unspent and unspent > 0) and ("|cff7fd99a" .. unspent .. "|r") or "0"))

    -- trees
    page.nextButton = nil
    page.nextStep = plan and plan.nextStep
    for i, f in ipairs(page.trees) do
        local tb = tabs[i]
        for _, btn in ipairs(f.buttons) do btn:Hide() end
        for _, l in ipairs(f.lines) do l:Hide() end
        if not tb then
            f:Hide()
        else
            f:Show()
            LayoutBg(f, tb.file)
            f.title:SetText(tb.name)
            local goal = 0
            for _, t in ipairs(tb.talents) do goal = goal + ((plan and plan.target[t.name]) or 0) end
            f.sub:SetText(custom and string.format(TT("%d points  /  planned %d", "%d pontos  /  planejados %d"), tb.spent, goal)
                or string.format(TT("%d points  /  build %d", "%d pontos  /  build %d"), tb.spent, goal))
            local w = f:GetWidth()
            local gapX = math.max(TAL_SIZE + 6, math.floor((w - 24 - TAL_SIZE) / 3))
            local left = math.floor((w - (gapX * 3 + TAL_SIZE)) / 2)
            local top, gapY = 52, math.max(TAL_SIZE + 10, math.floor((f:GetHeight() - 64 - TAL_SIZE) / 6))
            local pos = {}
            for k, t in ipairs(tb.talents) do
                local btn = f.buttons[k]
                if not btn then
                    btn = TalentButton(f)
                    f.buttons[k] = btn
                end
                local x = left + (t.column - 1) * gapX
                local y = -(top + (t.tier - 1) * gapY)
                pos[t.index] = { x + TAL_SIZE / 2, y - TAL_SIZE / 2 }
                btn:ClearAllPoints()
                btn:SetPoint("TOPLEFT", x, y)
                btn.t = t
                btn.icon:SetTexture(t.icon)
                local goalN = plan and plan.target[t.name]
                btn.goalN = goalN
                btn.isNext = plan and plan.nextStep and plan.nextStep.name == t.name
                -- planning: the preview shows your planned ranks
                btn.rank:SetText((custom and (goalN or 0) or t.rank) .. "/" .. t.max)
                btn.ring:Hide()
                if goalN then
                    btn.icon:SetDesaturated(false)
                    btn.icon:SetAlpha(1)
                    btn.goal:SetText((not custom and goalN < t.max) and (">" .. goalN) or "")
                    if t.rank >= goalN then
                        btn.edge:SetVertexColor(0.40, 0.80, 0.50, 1)            -- done
                        btn.rank:SetTextColor(0.55, 0.95, 0.62)
                    else
                        btn.edge:SetVertexColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], 1)
                        btn.rank:SetTextColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3])
                    end
                    btn.goal:SetTextColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3])
                else
                    btn.icon:SetDesaturated(t.rank == 0)
                    btn.icon:SetAlpha(t.rank > 0 and 0.9 or 0.45)
                    btn.goal:SetText("")
                    btn.edge:SetVertexColor(0, 0, 0, 1)
                    btn.rank:SetTextColor(0.6, 0.6, 0.6)
                end
                if btn.isNext then
                    btn.ring:SetVertexColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], 1)
                    btn.ring:Show()
                    page.nextButton = btn
                end
                btn:Show()
            end
            -- prerequisite links: a thin line from the required talent down
            local li = 0
            for _, t in ipairs(tb.talents) do
                if t.prereq then
                    for _, o in ipairs(tb.talents) do
                        if o.name == t.prereq then
                            local a, z = pos[o.index], pos[t.index]
                            if a and z and a[1] == z[1] then
                                li = li + 1
                                local l = f.lines[li]
                                if not l then
                                    l = f:CreateTexture(nil, "ARTWORK")
                                    l:SetTexture(Skin.FLAT)
                                    f.lines[li] = l
                                end
                                l:ClearAllPoints()
                                l:SetPoint("TOP", f, "TOPLEFT", a[1], a[2] - TAL_SIZE / 2 - 2)
                                l:SetPoint("BOTTOM", f, "TOPLEFT", z[1], z[2] + TAL_SIZE / 2 + 2)
                                l:SetWidth(2)
                                local on = t.rank > 0
                                l:SetVertexColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], on and 0.7 or 0.25)
                                l:Show()
                            end
                        end
                    end
                end
            end
        end
    end

    -- next pick
    local nx = page.next
    local st = plan and plan.nextStep
    if st then
        nx.icon:SetTexture(st.t.icon)
        nx.label:SetText(TT("NEXT POINT", "PROXIMO PONTO"))
        nx.name:SetText(st.name)
        if st.blocked then
            nx.sub:SetText(st.needTier > 0
                and string.format(TT("Needs %d more point(s) in %s first", "Precisa de mais %d ponto(s) em %s antes"), st.needTier, tabs[st.t.tab].name)
                or TT("Needs its prerequisite talent first", "Precisa do talento anterior antes"))
        elseif page.noOrder then
            nx.sub:SetText(string.format(TT("Rank %d of %d  -  points only, no leveling order", "Rank %d de %d  -  so pontos, sem ordem de upar"), st.rank, st.max))
        else
            nx.sub:SetText(string.format(TT("Rank %d of %d  -  planned for level %d", "Rank %d de %d  -  previsto no nivel %d"), st.rank, st.max, st.level))
        end
    else
        local doneAll = plan and #plan.steps > 0
        for _, s in ipairs(plan and plan.steps or {}) do if not s.done then doneAll = false break end end
        nx.icon:SetTexture(TRM.TalentBuilds[talentBuild] and TRM.TalentBuilds[talentBuild].icon)
        nx.label:SetText(doneAll and TT("BUILD COMPLETE", "BUILD COMPLETA") or TT("NEXT POINT", "PROXIMO PONTO"))
        nx.name:SetText(doneAll and TT("Every point is in place", "Todos os pontos no lugar")
            or TT("Off the build path", "Fora do caminho da build"))
        nx.sub:SetText(doneAll and "" or TT("Your points differ from this build: compare the trees.", "Seus pontos diferem desta build: compare as arvores."))
        if custom and plan and #plan.steps == 0 then
            nx.label:SetText(TT("MY BUILD", "MINHA BUILD"))
            nx.name:SetText(TT("Empty plan", "Plano vazio"))
            nx.sub:SetText(TT("Click talents, or start from a build below", "Clique nos talentos, ou comece de uma build abaixo"))
        end
    end
    local done = 0
    for _, s in ipairs(plan and plan.steps or {}) do if s.done then done = done + 1 end end
    page.orderTitle:SetText((custom and string.format(TT("Planned %d / 51  -  ", "Planejados %d / 51  -  "), plan and #plan.steps or 0) or "")
        .. string.format(TT("Order  %d / %d", "Ordem  %d / %d"), done, plan and #plan.steps or 0)
        .. ((plan and #plan.missing > 0) and ("  |cffd06050" .. #plan.missing .. TT(" not found", " nao encontrado(s)") .. "|r") or ""))
    page.order.items = plan and plan.steps or {}
    -- open the list where the next point is
    if st and not page.scrolledTo then
        for i, s in ipairs(page.order.items) do
            if s == st then page.order.offset = math.max(0, i - 4) break end
        end
        page.scrolledTo = true
    end
    page.order:Refresh()
end

-------------------------------------------------------------------------------
-- Commands: every slash command, grouped; click one to put it in the chat box.
-- Changelog: what changed in each version.
-------------------------------------------------------------------------------
local function HelpPT() return TRM.db and TRM.db.lang == "pt" end

local function BuildCommands(page)
    page.title = Skin.Text(page, "GameFontNormal")
    page.title:SetFont("Fonts\\MORPHEUS.TTF", 17, "")
    page.title:SetTextColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3])
    page.title:SetPoint("TOPLEFT", 6, -4)
    page.hint = Skin.Text(page, "GameFontDisableSmall")
    page.hint:SetPoint("LEFT", page.title, "RIGHT", 14, -1)
    page.list = Skin.List(page, 26, 20, function(parent)
        local r = CreateFrame("Button", nil, parent)
        r:SetHeight(26)
        r.bg = Skin.Fill(r, Skin.IRON_2[1], Skin.IRON_2[2], Skin.IRON_2[3], 0.9)
        r.bg:SetAllPoints()
        r.cmd = r:CreateFontString(nil, "OVERLAY")
        r.cmd:SetFont("Fonts\\ARIALN.TTF", 13, "")
        r.cmd:SetPoint("LEFT", 10, 0)
        r.cmd:SetWidth(360)
        r.cmd:SetJustifyH("LEFT")
        r.cmd:SetWordWrap(false)
        r.desc = Skin.Text(r, "GameFontHighlightSmall")
        r.desc:SetPoint("LEFT", r.cmd, "RIGHT", 12, 0)
        r.desc:SetPoint("RIGHT", -10, 0)
        r.desc:SetWordWrap(false)
        r.desc:SetTextColor(Skin.TEXT[1], Skin.TEXT[2], Skin.TEXT[3])
        r.hl = r:CreateTexture(nil, "HIGHLIGHT")
        r.hl:SetTexture(Skin.FLAT)
        r.hl:SetVertexColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], 0.07)
        r.hl:SetAllPoints()
        -- click: the command goes into the chat box, ready to finish and send
        r:SetScript("OnClick", function(self)
            if not self.c then return end
            local text = self.c:match("^(/%S+%s?%S*)") or self.c
            text = text:gsub("%s*[<%[|].*$", "")
            if ChatFrame_OpenChat then ChatFrame_OpenChat(text .. " ") end
        end)
        return r
    end, function(r, e)
        if e.group then
            r.c = nil
            r.bg:SetAlpha(0)
            r.cmd:SetText(Skin.HEX.accent .. (HelpPT() and e.groupPt or e.group) .. "|r")
            r.desc:SetText("")
            return
        end
        r.c = e[1]
        r.bg:SetAlpha(1)
        r.cmd:SetText(Skin.HEX.bright .. e[1] .. "|r")
        r.desc:SetText(HelpPT() and e[3] or e[2])
    end)
    page.list:SetPoint("TOPLEFT", 4, -32)
    page.list:SetPoint("BOTTOMRIGHT", -4, 20)
end

local function RefreshCommands(page)
    page.title:SetText(HelpPT() and "Comandos" or "Commands")
    page.hint:SetText(HelpPT() and "/trc e /trm aceitam os mesmos comandos. Clique num comando para coloca-lo no chat."
        or "/trc and /trm take the same commands. Click one to put it in the chat box.")
    page.list.items = TRM.Commands or {}
    page.list:Refresh()
end

local function BuildChangelog(page)
    page.title = Skin.Text(page, "GameFontNormal")
    page.title:SetFont("Fonts\\MORPHEUS.TTF", 17, "")
    page.title:SetTextColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3])
    page.title:SetPoint("TOPLEFT", 6, -4)
    local scroll = CreateFrame("ScrollFrame", nil, page, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 4, -34)
    scroll:SetPoint("BOTTOMRIGHT", -26, 20)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(600, 10)
    scroll:SetScrollChild(content)
    scroll:SetScript("OnSizeChanged", function(_, w) content:SetWidth(w) end)
    page.flow = NewFlow(content)
end

local function RefreshChangelog(page)
    page.title:SetText("Changelog")
    local flow = page.flow
    flow:Reset()
    for _, v in ipairs(TRM.Changelog or {}) do
        flow:Header("v" .. v.version .. "  |cff77736a" .. v.date .. (v.by and ("  -  " .. v.by) or "") .. "|r")
        for _, item in ipairs(v.items) do
            flow:Text("-  " .. item, "GameFontHighlight", nil, 4, 6)
        end
    end
    flow:Finish()
end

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
      done = function() return #(TRM.char.pulls or {}) > 0 end },
    { icon = "Interface\\Icons\\Spell_Nature_Regeneration", title = "Get your Spirit buffs", tab = "buffs",
      text = "See which Spirit buffs and foods you're missing.",
      done = function() return Visited("buffs") end },
    { icon = "Interface\\Icons\\INV_Chest_Plate06", title = "Check your Spirit gear", tab = "gear",
      text = "The best Spirit and HP5 item for each slot at your level.",
      done = function() return Visited("gear") end },
    { icon = "Interface\\Icons\\INV_Misc_Map_01", title = "Pick a solo target", tab = "dungeons",
      text = "Pick a boss: the regen window shows what's missing to solo it.",
      done = function() return TRM.char.farmTarget ~= nil end },
    { icon = "Interface\\Icons\\INV_Misc_Coin_01", title = "Scan the auction house", tab = "ah",
      text = "At the auction house, find cheap Spirit upgrades and deals.",
      done = function() return TRM.db.ah ~= nil and TRM.db.ah.time ~= nil end },
    { icon = "Interface\\Icons\\INV_Misc_Note_01", title = "Start a wishlist", tab = "wishlist",
      text = "Star any item, then Farm it from the Wishlist.",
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
        opt = "Optimize add-on", optText = "Frees memory and trims old saved data. Your pulls, wishlist, boss tries and settings stay.",
        optBtn = "Optimize now", light = "Light mode", lightTip = "Out of combat the regen panels refresh once a second instead of four times. Combat stays live.",
        using = "Using %s", lastRun = "last run %s", never = "never run",
        start = "Getting started", allDone = "All done - you know your way around.", progress = "%d of %d done",
        insights = "What your fights say", needMore = "Fight %d more time(s): suggestions start after %d saved fights.",
        noInsight = "Nothing to fix right now: your fights look good.", insightNote = "From your last %d fights. Regen is estimated from Spirit; deaths, buffs and boss tries are real.",
    },
    pt = {
        live = "Sua regen, ao vivo", popOut = "Janela flutuante", popTip = "Mostra ou esconde a janelinha de regen que fica na tela enquanto voce joga",
        opt = "Otimizar addon", optText = "Libera memoria e limpa dados antigos salvos. Suas lutas, wishlist, tentativas de chefes e opcoes ficam.",
        optBtn = "Otimizar agora", light = "Modo leve", lightTip = "Fora de combate os paineis de regen atualizam 1 vez por segundo em vez de 4. Em combate continua ao vivo.",
        using = "Usando %s", lastRun = "ultima vez %s", never = "nunca rodou",
        start = "Primeiros passos", allDone = "Tudo feito - voce ja conhece o addon.", progress = "%d de %d feitos",
        insights = "O que suas lutas dizem", needMore = "Lute mais %d vez(es): as sugestoes aparecem depois de %d lutas salvas.",
        noInsight = "Nada para corrigir agora: suas lutas estao boas.", insightNote = "Das suas ultimas %d lutas. A regen e estimada pelo Espirito; mortes, buffs e chefes sao reais.",
    },
}
local function HL(key)
    local lang = (TRM.db and TRM.db.lang) or "en"
    return (HOME_TEXT[lang] and HOME_TEXT[lang][key]) or HOME_TEXT.en[key] or key
end

local function SectionTitle(parent, text)
    local fs = Skin.Text(parent, "GameFontNormal")
    fs:SetFont("Fonts\\MORPHEUS.TTF", 17, "")
    fs:SetTextColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3])
    fs:SetText(text)
    return fs
end

-- A rounded iron box for a group on a page.
local function Box(parent)
    local f = CreateFrame("Frame", nil, parent, Skin.TEMPLATE)
    if f.SetBackdrop then
        f:SetBackdrop(Skin.ROUND_SM)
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
            b:SetBackdrop(Skin.ROUND_SM)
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
    fc:SetHeight(104)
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
        t:SetPoint("TOPLEFT", 12, -32 - (i - 1) * 16)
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
        TRM:OpenBook("dungeons")
        local dp = TRM.bookPages and TRM.bookPages.dungeons
        if dp and dp.easyBtn and not (dp.easy and dp.easy:IsShown()) then dp.easyBtn:Click() end
    end, "Quest rewards (guaranteed) and boss drops near your level that beat what you wear")
    fc.easy:SetPoint("LEFT", fc.open, "RIGHT", 6, 0)
    fc.clear = Skin.Button(fc, "Clear", 60, 20, function() TRM.Dungeon:SetTarget(nil) end, "Clear the farm target")
    fc.clear:SetPoint("LEFT", fc.easy, "RIGHT", 6, 0)
    page.farm = fc

    -- right: optimize
    local x = LIVE_W + 30
    page.optTitle = SectionTitle(page, HL("opt"))
    -- right, top, highlighted: Krol'dok set or more Spirit?
    local function L2(en, pt) return (TRM.db.lang == "pt") and pt or en end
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
        sc.rows[i] = t
    end
    sc.foot = Skin.Text(sc, "GameFontDisableSmall")
    sc.foot:SetPoint("BOTTOMLEFT", 14, 10)
    sc.foot:SetPoint("RIGHT", -14, 0)
    sc.foot:SetWordWrap(false)
    page.setCard = sc
    page.L2 = L2

    -- right, below: optimize
    page.optTitle:SetPoint("TOPLEFT", sc, "BOTTOMLEFT", 0, -16)
    local opt = Box(page)
    opt:SetPoint("TOPLEFT", page.optTitle, "BOTTOMLEFT", 0, -10)
    opt:SetPoint("RIGHT", page, "RIGHT", -4, 0)
    opt:SetHeight(100)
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
    opt.go:SetPoint("BOTTOMLEFT", 14, 14)
    opt.go:SetSelected(true)            -- the one primary action on the page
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
    page.insNote:SetPoint("LEFT", page.insTitle, "RIGHT", 14, 0)
    page.insNote:SetWordWrap(false)
    local TONE = {
        warn = { 0.95, 0.52, 0.44 }, tip = Skin.BEIGE, good = { 0.50, 0.88, 0.60 },
    }
    page.insights = Skin.List(page, 52, 4, function(parent)
        local r = CreateFrame("Frame", nil, parent, Skin.TEMPLATE)
        r:SetHeight(52)
        if r.SetBackdrop then
            r:SetBackdrop(Skin.ROUND_SM)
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
        r.text:SetPoint("TOPLEFT", r.title, "BOTTOMLEFT", 0, -3)
        r.text:SetPoint("RIGHT", r.go, "LEFT", -10, 0)
        r.text:SetHeight(26)
        r.text:SetJustifyV("TOP")
        r.text:SetSpacing(1)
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
        r.left:SetText(done and ("|cff8a8578" .. s.title .. "|r") or ("" .. Skin.HEX.bright .. "" .. s.title .. "|r"))
        r.sub:SetText(s.text)
        r.right:SetText("")
        r.right2:SetText("")
        r.go.tab = s.tab
        r.go:SetText(done and "Again" or "Open")
    end)
    page.steps:SetPoint("TOPLEFT", page.startTitle, "BOTTOMLEFT", 0, -10)
    page.steps:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -4, 20)
end

local function Ago(t)
    if not t then return nil end
    local s = time() - t
    if s < 90 then return "now" end
    if s < 3600 then return math.floor(s / 60) .. " min" end
    if s < 86400 then return math.floor(s / 3600) .. " h" end
    return math.floor(s / 86400) .. " d"
end

local function RefreshHome(page)
    page.liveTitle:SetText(HL("live"))
    page.optTitle:SetText(HL("opt"))
    page.startTitle:SetText(HL("start"))
    page.popBtn:SetText(HL("popOut"))
    page.popBtn:SetSelected(TRM.hud and TRM.hud:IsShown() or false)
    TRM:UpdateRegenBody(TRM.homeBody)
    local cur = Skin.theme or "iron"
    for _, b in ipairs(page.looks) do b.ring:SetShown(b.key == cur) end
    local ct = Skin.THEMES[cur]
    page.lookTitle:SetText(TRM.db.lang == "pt" and "Aparencia" or "Appearance")
    page.lookName:SetText(ct and ((TRM.db.lang == "pt") and ct.pt or ct.name) or "")

    -- target farm
    local pt = TRM.db.lang == "pt"
    local fc, D = page.farm, TRM.Dungeon
    page.farmTitle:SetText(pt and "Alvo de farm" or "Target farm")
    fc.open:SetText(pt and "Abrir" or "Open")
    fc.clear:SetText(pt and "Limpar" or "Clear")
    local boss, dungeon = D and D:Target()
    if boss then
        local key = D.BossKey(dungeon.key, boss.name)
        local grade, measured = D:Grade(dungeon.key, boss)
        local _, _, needs = D:Estimate(boss)
        fc.icon:SetTexture(D.DOT[grade])
        fc.name:SetText(string.format("%s  |cff8a8578%s, lvl %s|r", boss.name, dungeon.name, boss.level and tostring(boss.level) or "?"))
        fc.grade:SetText("|cff" .. D.COLOR[grade] .. D.LABEL[grade] .. "|r  |cff77736a" .. (measured and (pt and "seus numeros" or "your tries") or (pt and "estimativa" or "estimate")) .. "|r")
        local parts = {}
        for _, n in ipairs(needs or {}) do
            if not n.info then parts[#parts + 1] = n.text:gsub(" %(.-%)$", "") end
        end
        fc.lines[1]:SetText(#parts > 0 and ((pt and "Falta: " or "Missing: ") .. "|cffe8a080" .. table.concat(parts, ", ") .. "|r")
            or (pt and "|cff7fd99aNada falta nos seus numeros|r" or "|cff7fd99aNothing missing on your numbers|r"))
        local log = TRM.char.dungeonLog and TRM.char.dungeonLog[key]
        if log and #log > 0 then
            local solos, deaths = 0, 0
            for _, a in ipairs(log) do if a.r == "solo" then solos = solos + 1 else deaths = deaths + 1 end end
            local a = log[1]
            fc.lines[2]:SetText(string.format(pt and "Tentativas: |cff7fd99a%d solo|r, |cffd06050%d morte(s)|r  -  ultima: %s em %s, %d Espirito"
                    or "Tries: |cff7fd99a%d solo|r, |cffd06050%d died|r  -  last: %s in %s, %d Spirit",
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
        fc.lines[1]:SetText(pt and "Escolha um chefe em Dungeons e clique em Set as farm target," or "Pick a boss in Dungeons and press Set as farm target,")
        fc.lines[2]:SetText(pt and "ou clique em Farm num item da sua wishlist." or "or press Farm on a wishlist item.")
        fc.lines[3]:SetText(pt and "Easy upgrades mostra itens melhores e faceis de pegar." or "Easy upgrades lists better items that are easy to get.")
        fc.clear:Hide()
    end

    local opt = page.opt
    opt.text:SetText(HL("optText"))
    opt.go:SetText(HL("optBtn"))
    opt.light:SetText(HL("light"))
    opt.light:SetSelected(TRM.db.lightMode and true or false)
    local last = Ago(TRM.char.lastOptimize)
    opt.mem:SetText(string.format(HL("using"), TRM.FormatKB(TRM.MemoryKB())) .. "   |cff55524c/|r   "
        .. (last and string.format(HL("lastRun"), last) or HL("never")))
    local r = page.optResult
    if r then
        opt.result:SetText(r.lines[1] or "")
        local rest = {}
        for i = 2, #r.lines do rest[#rest + 1] = r.lines[i] end
        opt.result2:SetText(table.concat(rest, "  |cff55524c/|r  "))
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
        page.setTitle:SetText(L2("Krol'dok set or more Spirit?", "Set de Krol'dok ou mais Espirito?"))
        local A = TRM.Smart:Assumptions()
        if sum.net then
            local win = sum.net > 0
            sc.verdict:SetText(string.format(L2("With your damage (%.0f/s): %s by %.1f hp/s", "Com o seu dano (%.0f/s): %s por %.1f hp/s"),
                sum.phys, win and L2("|cff7fd99athe set wins|r", "|cff7fd99ao set ganha|r") or L2("|cff7fd99aSpirit wins|r", "|cff7fd99ao Espirito ganha|r"),
                math.abs(sum.net)))
        else
            -- no verdict without your numbers: nothing guessed
            sc.verdict:SetText(sum.phys and L2("Your damage is measured: look at a Krol'dok piece's tooltip for the verdict",
                    "Seu dano ja foi medido: veja o tooltip de uma peca de Krol'dok para o veredito")
                or L2("Needs your numbers: fight 3-5 times with a shield", "Precisa dos seus numeros: lute 3-5 vezes de escudo"))
        end
        sc.rows[1]:SetText(string.format(L2("Armor %+d (%s)%s", "Armadura %+d (%s)%s"), sum.armor,
            sum.fromPieces > 0 and L2("pieces + 2-piece bonus", "pecas + bonus de 2") or L2("+100 at 2 pieces", "+100 com 2 pecas"),
            sum.armorPct and string.format(L2("  ->  about %.0f%% less physical damage", "  ->  cerca de %.0f%% menos dano fisico"), sum.armorPct) or ""))
        if sum.heal then
            sc.rows[2]:SetText(string.format(L2("Heal on block (%d pieces): 14-22, x2 in Strongholds and cities%s", "Cura ao bloquear (%d pecas): 14-22, x2 em Strongholds e cidades%s"),
                sum.heal.n, sum.heal.hps and string.format(L2("  ->  ~%+.1f hp/s (your chance: %d%%)", "  ->  ~%+.1f hp/s (sua chance: %d%%)"), sum.heal.hps, A.procChance * 100)
                    or (sum.heal.bps and string.format(L2("  ->  you block %.2f/s; proc chance not published", "  ->  voce bloqueia %.2f/s; chance do proc nao publicada"), sum.heal.bps))
                    or L2("  ->  fight with a shield so I can count your blocks", "  ->  lute de escudo para eu contar seus bloqueios")))
        end
        if sum.staHP then
            sc.rows[3]:SetText(string.format(L2("Stamina stacks (%d pieces): up to |cff7fd99a+%d HP|r in long fights", "Stamina que acumula (%d pecas): ate |cff7fd99a+%d de vida|r em lutas longas"),
                sum.staN, sum.staHP))
        end
        local perSpi = TRM.Smart:SpiritHPS(1, 0)
        if sum.dSpi then
            sc.rows[4]:SetText(string.format(L2("Spirit %+d  ->  %+.1f hp/s regen in combat, and slower rest between pulls", "Espirito %+d  ->  %+.1f hp/s de regen em combate, e descanso mais lento entre pulls"),
                sum.dSpi, sum.regen or 0))
        else
            sc.rows[4]:SetText(string.format(L2("Each Spirit you give up: -%.2f hp/s in combat, and slower rest between pulls", "Cada Espirito que voce perde: -%.2f hp/s em combate, e descanso mais lento entre pulls"),
                perSpi))
        end
        -- what a reference player wears now, as his armory shows it (not a recommendation)
        -- sources: his armory (27 Nov) and "Kungen's Solo Warrior Gold Farm in WoW Forever, Explained" (Azeroth Autopsy, 25 Nov)
        sc.rows[5]:SetText(L2("|cff8a8578Kungen:|r soloed Krol'dok Stronghold at 60 to farm gold and sold the set pieces; his armory: 0/5, Battlegear of Heroism 6/8",
            "|cff8a8578Kungen:|r solou a Krol'dok Stronghold no 60 para farmar ouro e vendia as pecas; armory: 0/5, Battlegear of Heroism 6/8"))
        sc.foot:SetText(string.format(L2("You wear %d/%d", "Voce usa %d/%d"), sum.worn, sum.total) .. "   |cff55524c/|r   "
            .. (sum.phys and string.format(L2("from your last %d fights: %.1f physical damage/s taken", "das suas ultimas %d lutas: %.1f de dano fisico/s recebido"), sum.measured, sum.phys)
                or L2("fight 3-5 times (with a shield) for your exact numbers", "lute 3-5 vezes (de escudo) para ter os seus numeros exatos")))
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
    if finished then
        page.insights:SetPoint("BOTTOM", page, "BOTTOM", 0, 20)
    else
        page.insights:SetHeight(3 * 54 - 2)
    end
end

-------------------------------------------------------------------------------
-- Wishlist: starred items, where they drop, their auction price, and Farm.
-------------------------------------------------------------------------------
local function BuildWishlist(page)
    local title = Skin.Text(page, "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 8, -6)
    title:SetText("Wishlist")
    page.hint = Skin.Text(page, "GameFontHighlightSmall")
    page.hint:SetPoint("LEFT", title, "RIGHT", 12, 0)
    page.hint:SetTextColor(0.75, 0.70, 0.58)
    page.hint:SetText("Star items anywhere (click the star or right-click the row). Farm: the boss becomes your target. Map: the quest giver goes on your map.")

    page.list = Skin.List(page, 44, 10, function(parent)
        local r = Skin.ItemRow(parent, 44)
        -- Farm (boss drop) or Map (quest reward, through Questie)
        r.go = Skin.Button(r.fg, "Farm", 64, 22, function(btn)
            if btn.quest then
                TRM.Quest:ShowOnMap(btn.quest)
            elseif btn.id then
                TRM.Wish:Farm(btn.id)
            end
        end)
        r.go:SetPoint("RIGHT", r, "RIGHT", -10, 0)
        r.go:HookScript("OnEnter", function(btn)
            GameTooltip:SetOwner(btn, "ANCHOR_TOP")
            GameTooltip:SetText(btn.quest and "Put the quest giver on your world map (Questie)"
                or "Make the boss that drops it your farm target", 1, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        -- Wowhead: the quest's page, to read player comments and tips
        r.web = Skin.Button(r.fg, "Wowhead", 76, 22, function(btn)
            if btn.quest then ShowLink(TRM.Quest.WowheadURL(btn.quest), btn) end
        end)
        r.web:SetPoint("RIGHT", r.go, "LEFT", -6, 0)
        r.web:HookScript("OnEnter", function(btn)
            GameTooltip:SetOwner(btn, "ANCHOR_TOP")
            GameTooltip:SetText("The quest on Wowhead (copy the link): player comments and tips. Classic data - WoW Forever can differ.", 1, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        r.right:ClearAllPoints()
        r.right:SetPoint("TOPRIGHT", r.web, "TOPLEFT", -10, 0)
        r.right2:ClearAllPoints()
        r.right2:SetPoint("BOTTOMRIGHT", r.web, "BOTTOMLEFT", -10, -2)
        r:SetScript("OnClick", function(self)
            if self.link and IsModifiedClick("CHATLINK") and ChatEdit_InsertLink then ChatEdit_InsertLink(self.link) end
        end)
        r:SetScript("OnEnter", function(self)
            if not self.link then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetHyperlink(self.link)
            -- the quest behind it: what to do and where
            local q = self.quest
            if q then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine(string.format("Quest: %s%s", q.name, q.level and (" (lvl " .. q.level .. ")") or ""), 1, 0.82, 0)
                if q.req then GameTooltip:AddLine("Available from level " .. q.req, 0.7, 0.7, 0.7) end
                if q.starter then
                    GameTooltip:AddLine("Starts: " .. q.starter .. (TRM.Quest.Where(q) and (", " .. TRM.Quest.Where(q)) or ""), 1, 1, 1, true)
                end
                if q.ender then
                    GameTooltip:AddLine("Turn in: " .. q.ender .. (q.enderZone and (", " .. q.enderZone) or ""), 1, 1, 1, true)
                end
                if type(q.objectives) == "table" and #q.objectives > 0 then
                    GameTooltip:AddLine(" ")
                    GameTooltip:AddLine("Objective", 1, 0.82, 0)
                    for _, line in ipairs(q.objectives) do GameTooltip:AddLine(line, 0.85, 0.85, 0.85, true) end
                end
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine("Quest data: Questie", 0.5, 0.5, 0.5)
            end
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", GameTooltip_Hide)
        return r
    end, function(r, e)
        -- a slot header ("Head  2 items"): a quiet line, no icon or buttons
        local isHeader = e.header ~= nil
        r.icon:SetShown(not isHeader)
        r.iconBorder:SetShown(not isHeader)
        r.sub:SetShown(not isHeader)
        r.right:SetShown(not isHeader)
        r.right2:SetShown(not isHeader)
        r.bar:SetShown(not isHeader)
        if r.SetBackdropColor then
            if isHeader then
                r:SetBackdropColor(0, 0, 0, 0)
                r:SetBackdropBorderColor(0, 0, 0, 0)
            else
                r:SetBackdropColor(Skin.IRON_2[1], Skin.IRON_2[2], Skin.IRON_2[3], 0.97)
                r:SetBackdropBorderColor(Skin.ROW_EDGE[1], Skin.ROW_EDGE[2], Skin.ROW_EDGE[3], 1)
            end
        end
        if isHeader then
            r.link, r.quest = nil, nil
            r:SetStar(nil)
            r.go:Hide()
            r.web:Hide()
            r.left:ClearAllPoints()
            r.left:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 6, 6)
            r.left:SetPoint("RIGHT", r, "RIGHT", -8, 0)
            r.left:SetText(string.format("%s%s|r  |cff77736a%d item%s|r", Skin.HEX.accent, e.header, e.n, e.n > 1 and "s" or ""))
            r.light:SetShown(false)
            if not r.rule then
                r.rule = Skin.Hairline(r, Skin.LINE, 1, "ARTWORK")
                r.rule:SetPoint("BOTTOMLEFT", 6, 2)
                r.rule:SetPoint("BOTTOMRIGHT", -6, 2)
            end
            r.rule:Show()
            return
        end
        if r.rule then r.rule:Hide() end
        r.light:SetShown(true)
        r.left:ClearAllPoints()
        r.left:SetPoint("TOPLEFT", r, "TOPLEFT", 7 + (44 - 12) + 9, -5)
        r.left:SetPoint("RIGHT", r.right, "LEFT", -8, 0)
        local name, link, quality, iLevel, reqLevel, _, _, _, _, icon = TRM.API.GetItemInfo(e.id)
        r.link = link
        r:SetStar(e.id)
        r.bar:SetValue(0)
        r.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        r.icon:SetDesaturated(false)
        local hex, qr, qg, qb = "ffffffff", 1, 1, 1
        if quality and TRM.API.GetItemQualityColor then
            local cr, cg, cb, h = TRM.API.GetItemQualityColor(quality)
            if cr then qr, qg, qb = cr, cg, cb end
            hex = h or hex
        end
        r.iconBorder:SetVertexColor(qr, qg, qb, 1)
        r.left:SetText(string.format("|c%s%s|r", hex, name or ("item " .. e.id)))
        local boss, dungeon, source = TRM.Wish:DropFor(e.id)
        -- a quest reward (Questie's database): the quest and where it starts
        local quest = not boss and TRM.Quest and TRM.Quest:ForItem(e.id)[1] or nil
        r.quest = quest
        local where = boss and string.format("%s, %s", boss.name, dungeon.name)
            or (quest and TRM.Quest.Line(quest)) or source or "drop not known yet"
        local lvl = (iLevel or reqLevel) and TRM.EstimateLevel(iLevel, reqLevel)
        r.sub:SetText((lvl and ("lvl " .. lvl .. "  -  ") or "") .. Skin.HEX.accent .. where .. "|r")
        local price = link and TRM.AH and TRM.AH:PriceFor(link)
        r.right:SetText(price and TRM.Money(price) or "")
        if e.got then
            r.right2:SetText("|cff3fe08aGot it|r")
        elseif TRM.char.farmItem == e.id then
            r.right2:SetText("|cffffcc4dFarming|r")
        else
            r.right2:SetText("")
        end
        r.go.id = e.id
        r.go.quest = quest
        r.go:SetText(quest and "Map" or "Farm")
        r.go:SetShown(boss ~= nil or (quest ~= nil and quest.starterId ~= nil))
        r.web.quest = quest
        r.web:SetShown(quest ~= nil)
        -- price and status sit right beside the last visible button (no gap
        -- where a hidden button would be)
        local anchor = (quest ~= nil and r.web) or (r.go:IsShown() and r.go) or nil
        r.right:ClearAllPoints()
        r.right2:ClearAllPoints()
        if anchor then
            r.right:SetPoint("TOPRIGHT", anchor, "TOPLEFT", -10, 0)
            r.right2:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMLEFT", -10, -2)
        else
            r.right:SetPoint("TOPRIGHT", r, "TOPRIGHT", -10, -5)
            r.right2:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -10, 6)
        end
    end)
    page.list:SetPoint("TOPLEFT", 4, -32)
    page.list:SetPoint("BOTTOMRIGHT", -4, 22)

    page.empty = Skin.Text(page, "GameFontHighlightLarge", nil, "CENTER")
    page.empty:SetPoint("CENTER", 0, 30)
    page.empty:SetTextColor(0.85, 0.79, 0.65)
    page.empty:SetText("Your wishlist is empty.\nClick the star on any item to add it.")
    page.emptyBtn = Skin.Button(page, "Find Spirit gear", 150, 24, function() TRM:OpenBook("gear") end)
    page.emptyBtn:SetPoint("TOP", page.empty, "BOTTOM", 0, -14)
end

local function RefreshWishlist(page)
    local items = {}
    for id, e in pairs(TRM.Wish:List()) do
        items[#items + 1] = { id = id, got = e.got, t = e.t }
        if not TRM.API.GetItemInfo(id) and C_Item and C_Item.RequestLoadItemDataByID then
            C_Item.RequestLoadItemDataByID(id)
        end
    end
    -- grouped by equipment slot, in character-sheet order; inside a slot,
    -- items you still need first, then the newest
    local SLOT_ORDER = {
        { "Head", { "INVTYPE_HEAD" } }, { "Neck", { "INVTYPE_NECK" } }, { "Shoulder", { "INVTYPE_SHOULDER" } },
        { "Back", { "INVTYPE_CLOAK" } }, { "Chest", { "INVTYPE_CHEST", "INVTYPE_ROBE" } }, { "Wrist", { "INVTYPE_WRIST" } },
        { "Hands", { "INVTYPE_HAND" } }, { "Waist", { "INVTYPE_WAIST" } }, { "Legs", { "INVTYPE_LEGS" } },
        { "Feet", { "INVTYPE_FEET" } }, { "Rings", { "INVTYPE_FINGER" } }, { "Trinkets", { "INVTYPE_TRINKET" } },
        { "One-Hand", { "INVTYPE_WEAPON", "INVTYPE_WEAPONMAINHAND" } }, { "Two-Hand", { "INVTYPE_2HWEAPON" } },
        { "Off Hand", { "INVTYPE_WEAPONOFFHAND", "INVTYPE_HOLDABLE" } }, { "Shield", { "INVTYPE_SHIELD" } },
        { "Ranged", { "INVTYPE_RANGED", "INVTYPE_RANGEDRIGHT", "INVTYPE_THROWN" } },
    }
    local slotOf = {}
    for i, s in ipairs(SLOT_ORDER) do
        for _, loc in ipairs(s[2]) do slotOf[loc] = i end
    end
    local groups = {}
    for _, e in ipairs(items) do
        local loc = select(9, TRM.API.GetItemInfo(e.id))
        local g = slotOf[loc or ""] or (#SLOT_ORDER + 1)        -- not cached yet / other: last
        groups[g] = groups[g] or {}
        table.insert(groups[g], e)
    end
    local rows = {}
    for g = 1, #SLOT_ORDER + 1 do
        local list = groups[g]
        if list then
            table.sort(list, function(a, b)
                if (a.got ~= nil) ~= (b.got ~= nil) then return a.got == nil end
                return (a.t or 0) > (b.t or 0)
            end)
            rows[#rows + 1] = { header = SLOT_ORDER[g] and SLOT_ORDER[g][1] or "Other", n = #list }
            for _, e in ipairs(list) do rows[#rows + 1] = e end
        end
    end
    page.list.items = rows
    page.list:Refresh()
    local empty = #items == 0
    page.empty:SetShown(empty)
    page.emptyBtn:SetShown(empty)
end

-- Tip strip in the footer: one short, sourced tip for the open tab, a new one
-- every 20 s. Hover for the full tip, its author and link.
local tipIndex = {}
local function ShowTabTip(key)
    local strip = book and book.tipStrip
    if not strip then return end
    local tips = TRM.Dungeon and TRM.Dungeon:TipsForTab(key) or {}
    if #tips == 0 then
        strip:Hide()
        return
    end
    tipIndex[key] = ((tipIndex[key] or 0) % #tips) + 1
    local tip = tips[tipIndex[key]]
    strip.tip = tip
    strip.text:SetText(string.format("|cffffcc4dTip|r  %s  |cff9e8f73- %s|r", tip.short, tip.source.author))
    strip:Show()
end

local function ShowTab(key)
    if picker and key ~= "bis" then picker:Hide() end
    for k, p in pairs(pages) do p:SetShown(k == key) end
    for k, t in pairs(tabs) do t:SetSelected(k == key) end
    book.current = key
    TRM.char.visited = TRM.char.visited or {}
    TRM.char.visited[key] = true
    ShowTabTip(key)
    TRM:RefreshBook()
end

local TAB_DEFS = {
    { "home", "Home", "Interface\\Icons\\Spell_Nature_Regenerate" },
    { "pulls", "Pulls", "Interface\\Icons\\INV_Misc_PocketWatch_01" },
    { "buffs", "Buffs & Food", "Interface\\Icons\\Spell_Nature_Regeneration" },
    { "gear", "Spirit Gear", "Interface\\Icons\\INV_Chest_Plate06" },
    { "bis", "BiS Set", "Interface\\Icons\\INV_Misc_Book_09" },
    { "ah", "Auction House", "Interface\\Icons\\INV_Misc_Coin_01" },
    { "dungeons", "Dungeons", "Interface\\Icons\\INV_Misc_Map_01" },
    { "talents", "Talents", "Interface\\Icons\\Ability_Warrior_DefensiveStance" },
    { "wishlist", "Wishlist", "Interface\\Icons\\INV_Misc_Note_01" },
    { "commands", "Commands", "Interface\\Icons\\INV_Misc_Book_11" },
    { "changelog", "Changelog", "Interface\\Icons\\INV_Scroll_03" },
}

-- Size and position are saved account-wide.
local function SaveBookLayout()
    local db = TRM.db
    db.bookW = math.floor(book:GetWidth() + 0.5)
    db.bookH = math.floor(book:GetHeight() + 0.5)
    local point, _, relPoint, x, y = book:GetPoint()
    db.bookPoint = { point, relPoint, x, y }
end

-- The window, "Iron & Parchment": rounded iron frame with a faint WoW
-- Forever scene fading down from the top, the emblem and name in the header
-- with the search box, a quiet sidebar, the page on the right. Drag the right
-- edge, the bottom edge or the corner to resize.
local SIDEBAR_W = 196
local HEADER_H = 52

-------------------------------------------------------------------------------
-- Search: one box for the whole add-on (tabs, dungeons, bosses, tips, your
-- fights, Spirit items, buffs).
-------------------------------------------------------------------------------
local searchResults
local KIND_COLOR = "8a8578"

local function AddResult(out, seen, r)
    local k = r.kind .. ":" .. r.label
    if seen[k] then return end
    seen[k] = true
    out[#out + 1] = r
end

local function Score(text, q)
    local s = text:lower():find(q, 1, true)
    if not s then return nil end
    return s == 1 and 0 or 1           -- starts with the query ranks first
end

function TRM:SearchAll(q)
    local out, seen = {}, {}
    if not q or #q < 2 then return out end

    for _, d in ipairs(TAB_DEFS) do
        local sc = Score(d[2], q)
        if sc then
            AddResult(out, seen, { kind = "Tab", label = d[2], icon = d[3], score = sc - 1,
                go = function() TRM:OpenBook(d[1]) end })
        end
    end

    local D = TRM.Dungeon
    if D then
        for _, d in ipairs(D:List()) do
            local sc = Score(d.name, q)
            if sc then
                AddResult(out, seen, { kind = "Dungeon", label = d.name, sub = "lvl " .. d.min .. "-" .. d.max,
                    icon = d.icon or "Interface\\Icons\\INV_Misc_Map_01", score = sc,
                    go = function() TRM:ShowBoss(d.key, nil) end })
            end
            for _, b in ipairs(d.bosses or {}) do
                local bs = Score(b.name, q)
                if bs then
                    AddResult(out, seen, { kind = "Boss", label = b.name, sub = d.name, score = bs,
                        icon = "Interface\\Icons\\Ability_Warrior_BattleShout",
                        go = function() TRM:ShowBoss(d.key, b.name) end })
                end
                for _, t in ipairs(D:TipsFor(b.name)) do
                    if not D.IsVideo(t) and t.text:lower():find(q, 1, true) then
                        local i = t.text:lower():find(q, 1, true)
                        local snip = t.text:sub(math.max(1, i - 18), i + #q + 26)
                        AddResult(out, seen, { kind = "Tip", label = b.name .. ": ..." .. snip .. "...", score = 3,
                            icon = "Interface\\Icons\\INV_Misc_Note_01", go = function() TRM:ShowBoss(d.key, b.name) end })
                        break
                    end
                end
            end
        end
    end

    -- your fights, one line per enemy
    local counts = {}
    for _, p in ipairs(TRM.char.pulls or {}) do
        local n = p.name or "?"
        if n:lower():find(q, 1, true) then counts[n] = (counts[n] or 0) + 1 end
    end
    for n, c in pairs(counts) do
        AddResult(out, seen, { kind = "Fights", label = n, sub = c .. " fight" .. (c > 1 and "s" or ""), score = 2,
            icon = "Interface\\Icons\\INV_Misc_PocketWatch_01", go = function() TRM:ShowPullsFor(n) end })
    end

    -- buffs and food
    for _, cat in ipairs(TRM.Guide and TRM.Guide.BuffCategories or {}) do
        local label = cat.label or cat.key or ""
        if label:lower():find(q, 1, true) then
            AddResult(out, seen, { kind = "Buff", label = label, icon = cat.icon, score = 2,
                go = function() TRM:OpenBook("buffs") end })
        end
    end

    -- talents (from your own trees)
    local okT, talents = pcall(TRM.ReadTalents, TRM)
    if okT and talents then
        for name, t in pairs(talents) do
            local sc = Score(name, q)
            if sc then
                AddResult(out, seen, { kind = "Talent", label = name, sub = t.rank .. "/" .. t.max, icon = t.icon, score = sc + 1,
                    go = function() TRM:OpenBook("talents") end })
            end
        end
    end

    -- Spirit items the gear database knows (names the client has cached)
    local n = 0
    for id in pairs(TRM.db.items or {}) do
        local name, link, quality, _, _, _, _, _, _, icon = TRM.API.GetItemInfo(id)
        if name and name:lower():find(q, 1, true) then
            local hex = "ffffffff"
            if quality and TRM.API.GetItemQualityColor then
                local _, _, _, h = TRM.API.GetItemQualityColor(quality)
                hex = h or hex
            end
            AddResult(out, seen, { kind = "Item", label = "|c" .. hex .. name .. "|r", plain = name, link = link, id = id,
                icon = icon, score = Score(name, q) + 2,
                sub = (TRM.Wish and TRM.Wish:Has(id)) and "on wishlist" or "click: wishlist",
                go = function() if TRM.Wish then TRM.Wish:Toggle(id) end end })
            n = n + 1
            if n >= 25 then break end
        end
    end

    table.sort(out, function(a, b)
        if a.score ~= b.score then return a.score < b.score end
        return (a.plain or a.label) < (b.plain or b.label)
    end)
    return out
end

local function SearchRow(parent)
    local r = CreateFrame("Button", nil, parent)
    r:SetHeight(24)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(18, 18)
    r.icon:SetPoint("LEFT", 6, 0)
    r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    r.kind = Skin.Text(r, "GameFontDisableSmall", nil, "RIGHT")
    r.kind:SetPoint("RIGHT", -8, 0)
    r.kind:SetWidth(110)
    r.label = Skin.Text(r, "GameFontHighlightSmall")
    r.label:SetPoint("LEFT", r.icon, "RIGHT", 8, 0)
    r.label:SetPoint("RIGHT", r.kind, "LEFT", -6, 0)
    r.label:SetWordWrap(false)
    r.hl = r:CreateTexture(nil, "HIGHLIGHT")
    r.hl:SetTexture(Skin.FLAT)
    r.hl:SetVertexColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], 0.08)
    r.hl:SetAllPoints()
    r:SetScript("OnClick", function(self)
        if self.result and self.result.go then self.result.go() end
        if self.result and self.result.kind ~= "Item" then
            searchResults:Hide()
            book.search:ClearFocus()
        else
            TRM:UpdateSearch(book.search.query)
        end
    end)
    r:SetScript("OnEnter", function(self)
        if self.result and self.result.link then
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:SetHyperlink(self.result.link)
            GameTooltip:Show()
        end
    end)
    r:SetScript("OnLeave", GameTooltip_Hide)
    return r
end

local MAX_RESULTS = 14
local function CreateSearchResults()
    local f = Skin.Panel("TrollRegenCompanionSearch", book, 380, 60, 0.98)
    f:SetFrameStrata("DIALOG")
    f:SetPoint("TOPRIGHT", book.search, "BOTTOMRIGHT", 0, -4)
    f.rows = {}
    for i = 1, MAX_RESULTS do
        local r = SearchRow(f)
        r:SetPoint("TOPLEFT", 6, -8 - (i - 1) * 25)
        r:SetPoint("RIGHT", f, "RIGHT", -6, 0)
        f.rows[i] = r
    end
    f.empty = Skin.Text(f, "GameFontHighlightSmall", nil, "CENTER")
    f.empty:SetPoint("TOPLEFT", 10, -14)
    f.empty:SetPoint("RIGHT", -10, 0)
    f.empty:SetTextColor(Skin.BEIGE_DIM[1], Skin.BEIGE_DIM[2], Skin.BEIGE_DIM[3])
    f.more = Skin.Text(f, "GameFontDisableSmall", nil, "RIGHT")
    f.more:SetPoint("BOTTOMRIGHT", -12, 8)
    f:Hide()
    return f
end

function TRM:UpdateSearch(q)
    if not book then return end
    searchResults = searchResults or CreateSearchResults()
    if not q or #q < 2 then
        searchResults:Hide()
        return
    end
    local res = self:SearchAll(q)
    local shown = math.min(#res, MAX_RESULTS)
    for i, r in ipairs(searchResults.rows) do
        local e = res[i]
        if i <= shown then
            r.result = e
            r.icon:SetTexture(e.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
            r.label:SetText(e.label .. (e.sub and ("  |cff" .. KIND_COLOR .. e.sub .. "|r") or ""))
            r.kind:SetText(string.upper(e.kind))
            r:Show()
        else
            r:Hide()
        end
    end
    if shown == 0 then
        searchResults.empty:SetText("Nothing found for \"" .. q .. "\".\nTry a boss, dungeon, enemy, item or buff name.")
        searchResults.empty:Show()
        searchResults:SetHeight(52)
    else
        searchResults.empty:Hide()
        searchResults:SetHeight(16 + shown * 25 + (#res > shown and 16 or 0))
    end
    searchResults.more:SetText(#res > shown and string.format("%d more - type more letters", #res - shown) or "")
    searchResults:Show()
end

-- /trc search <text>
function TRM:OpenSearch(text)
    if not (book and book:IsShown()) then self:OpenBook("home") end
    if book and book:IsShown() then
        book.search:SetText(text or "")
        book.search:SetFocus()
    end
end

-- Open the Dungeons tab on a dungeon (and a boss).
function TRM:ShowBoss(dungeonKey, bossName)
    dgSelected, bossSelected = dungeonKey, bossName
    if not bossName then
        local d = TRM.Dungeon:Find(dungeonKey)
        if d then
            for _, b in ipairs(d.bosses or {}) do
                if TRM.Dungeon:BossTipCount(b.name) > 0 then bossSelected = b.name break end
            end
            bossSelected = bossSelected or (d.bosses[1] and d.bosses[1].name)
        end
    end
    if book and book:IsShown() and book.current == "dungeons" then
        TRM:RefreshBook()
    else
        TRM:OpenBook("dungeons")
    end
end

local function CreateBook()
    local db = TRM.db
    local maxW, maxH = UIParent:GetWidth() - 40, UIParent:GetHeight() - 60
    local w = math.min(math.max(MIN_W, db.bookW or BW), maxW)
    local h = math.min(math.max(MIN_H, db.bookH or BH), maxH)
    book = Skin.Panel("TrollRegenCompanionBook", UIParent, w, h, 0.97)
    TRM.bookPages = pages
    local p = db.bookPoint
    if p and p[1] then
        book:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    else
        book:SetPoint("CENTER")
    end
    book:SetFrameStrata("HIGH")
    book:SetClampedToScreen(true)
    book:SetMovable(true)
    book:SetResizable(true)
    if book.SetResizeBounds then
        book:SetResizeBounds(MIN_W, MIN_H, 4000, 4000)
    elseif book.SetMinResize then
        book:SetMinResize(MIN_W, MIN_H)
    end
    book:EnableMouse(true)
    book:RegisterForDrag("LeftButton")
    book:SetScript("OnDragStart", book.StartMoving)
    book:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SaveBookLayout()
    end)
    book:Hide()
    book:SetScript("OnHide", function()
        if picker then picker:Hide() end
        if searchResults then searchResults:Hide() end
    end)
    tinsert(UISpecialFrames, "TrollRegenCompanionBook")

    -- header: WoW Forever scene, emblem, name, search, close
    Skin.Art(book, 200, 0.17)
    local emblem = book:CreateTexture(nil, "ARTWORK")
    emblem:SetTexture(Skin.LOGO)
    emblem:SetSize(38, 38)
    emblem:SetPoint("TOPLEFT", 14, -7)
    local title = book:CreateFontString(nil, "OVERLAY")
    title:SetFont("Fonts\\MORPHEUS.TTF", 21, "")
    title:SetTextColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3])
    title:SetShadowOffset(1, -1)
    title:SetShadowColor(0, 0, 0, 1)
    title:SetPoint("TOPLEFT", emblem, "TOPRIGHT", 10, -3)
    title:SetText("Troll Regen Companion")
    local tag = Skin.Text(book, "GameFontDisableSmall")
    tag:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 1, -2)
    tag:SetText("Spirit  /  regen  /  solo")
    tag:SetTextColor(Skin.BEIGE_DIM[1], Skin.BEIGE_DIM[2], Skin.BEIGE_DIM[3])

    local close = Skin.CloseButton(book, function() book:Hide() end)
    close:SetSize(22, 22)
    close:SetPoint("TOPRIGHT", -10, -14)
    book.search = Skin.SearchBox(book, 280, "Search everything: boss, enemy, item, buff...", function(t, box)
        box.query = t
        TRM:UpdateSearch(t)
    end, function(box)
        -- Enter opens the first result
        if searchResults and searchResults:IsShown() then
            local r = searchResults.rows[1]
            if r:IsShown() and r.result then r:Click() end
        end
    end)
    book.search:SetPoint("RIGHT", close, "LEFT", -12, 0)

    -- text size: scales the whole window, so text grows with its layout and
    -- never runs into its neighbours
    local function SizeButton(label, delta, tip)
        local b = CreateFrame("Button", nil, book, Skin.TEMPLATE)
        b:SetSize(26, 22)
        if b.SetBackdrop then
            b:SetBackdrop(Skin.ROUND_SM)
            b:SetBackdropColor(Skin.FIELD[1], Skin.FIELD[2], Skin.FIELD[3], 0.95)
            b:SetBackdropBorderColor(Skin.FIELD_EDGE[1], Skin.FIELD_EDGE[2], Skin.FIELD_EDGE[3], 1)
        end
        b.t = b:CreateFontString(nil, "OVERLAY")
        b.t:SetFont("Fonts\\FRIZQT__.TTF", delta > 0 and 13 or 10, "")
        b.t:SetPoint("CENTER", 0, 0)
        b.t:SetText(label)
        b.t:SetTextColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3])
        b:SetScript("OnClick", function() TRM:SetBookScale((TRM.db.bookScale or 1) + delta) end)
        b:SetScript("OnEnter", function(self)
            if self.SetBackdropBorderColor then self:SetBackdropBorderColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], 1) end
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:SetText(tip, 1, 1, 1)
            GameTooltip:AddLine(string.format("Now %d%%", math.floor((TRM.db.bookScale or 1) * 100 + 0.5)), 0.7, 0.7, 0.7)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function(self)
            if self.SetBackdropBorderColor then self:SetBackdropBorderColor(Skin.FIELD_EDGE[1], Skin.FIELD_EDGE[2], Skin.FIELD_EDGE[3], 1) end
            GameTooltip_Hide()
        end)
        return b
    end
    local bigger = SizeButton("A+", 0.1, "Bigger text")
    bigger:SetPoint("RIGHT", book.search, "LEFT", -10, 0)
    local smaller = SizeButton("A-", -0.1, "Smaller text")
    smaller:SetPoint("RIGHT", bigger, "LEFT", -4, 0)
    book.search:HookScript("OnEditFocusGained", function(self)
        if (self.query or "") ~= "" then TRM:UpdateSearch(self.query) end
    end)

    local rule = Skin.Hairline(book, Skin.LINE, 1)
    rule:SetPoint("TOPLEFT", 5, -HEADER_H)
    rule:SetPoint("TOPRIGHT", -5, -HEADER_H)
    local accent = Skin.Hairline(book, Skin.BEIGE, 0.75, "OVERLAY")
    accent:SetPoint("TOPLEFT", 5, -HEADER_H)
    accent:SetWidth(SIDEBAR_W + 8)

    -- sidebar: a quiet column, a hairline on its right
    local side = CreateFrame("Frame", nil, book)
    side:SetPoint("TOPLEFT", 8, -HEADER_H - 10)
    side:SetPoint("BOTTOMLEFT", 8, 28)
    side:SetWidth(SIDEBAR_W)
    local sideRule = Skin.Fill(book, Skin.LINE[1], Skin.LINE[2], Skin.LINE[3], 1, "ARTWORK")
    sideRule:SetWidth(1)
    sideRule:SetPoint("TOPLEFT", side, "TOPRIGHT", 6, 0)
    sideRule:SetPoint("BOTTOMLEFT", side, "BOTTOMRIGHT", 6, 0)
    for i, d in ipairs(TAB_DEFS) do
        local t = Skin.Tab(side, d[2], d[3], SIDEBAR_W - 4, function() ShowTab(d[1]) end)
        t:SetPoint("TOPLEFT", 0, -(i - 1) * 42)
        tabs[d[1]] = t
        local page = CreateFrame("Frame", nil, book)
        page:SetPoint("TOPLEFT", SIDEBAR_W + 26, -HEADER_H - 10)
        page:SetPoint("BOTTOMRIGHT", -12, 28)
        pages[d[1]] = page
    end

    -- footer: credit, tip strip, resize grip
    local ver = Skin.Text(book, "GameFontDisableSmall")
    ver:SetPoint("BOTTOMLEFT", 16, 10)
    ver:SetText("v" .. (TRM.version or "") .. "  /  made by " .. Skin.HEX.accent .. "Azr|r  (inspired by KallTorak)")
    local grip = CreateFrame("Button", nil, book)
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", -6, 6)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    local strip = CreateFrame("Button", nil, book)
    strip:SetHeight(14)
    strip:SetPoint("LEFT", ver, "RIGHT", 24, 0)
    strip:SetPoint("RIGHT", grip, "LEFT", -10, 0)
    strip.text = Skin.Text(strip, "GameFontHighlightSmall")
    strip.text:SetPoint("LEFT", 0, 0)
    strip.text:SetPoint("RIGHT", 0, 0)
    strip.text:SetWordWrap(false)
    strip.text:SetTextColor(Skin.TEXT[1], Skin.TEXT[2], Skin.TEXT[3])
    strip:SetScript("OnEnter", function(self)
        local t = self.tip
        if not t then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Tip", Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3])
        GameTooltip:AddLine(t.text, 1, 1, 1, true)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(t.source.author .. (t.source.title and (", " .. t.source.title) or ""), 0.78, 0.70, 0.52, true)
        GameTooltip:AddLine(t.source.url, 0.6, 0.6, 0.6, true)
        GameTooltip:AddLine("Click for the next tip", 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    strip:SetScript("OnLeave", GameTooltip_Hide)
    strip:SetScript("OnClick", function(self)
        ShowTabTip(book.current)
        if self:IsMouseOver() then self:GetScript("OnEnter")(self) end
    end)
    book.tipStrip = strip
    if C_Timer and C_Timer.NewTicker then
        C_Timer.NewTicker(20, function()
            if book:IsShown() and not strip:IsMouseOver() then ShowTabTip(book.current) end
        end)
    end

    -- Resize by hand from the right edge, the bottom edge or the corner. The
    -- top-left corner is pinned first, then the size follows the cursor,
    -- never past the screen.
    local function Resizer(frame, growW, growH)
        frame:EnableMouse(true)
        frame:SetScript("OnMouseDown", function(self)
            local left, top = book:GetLeft(), book:GetTop()
            if not left or not top then return end
            book:ClearAllPoints()
            book:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
            local scale = book:GetEffectiveScale()
            local cx, cy = GetCursorPosition()
            local w0, h0 = book:GetWidth(), book:GetHeight()
            self:SetScript("OnUpdate", function()
                local x, y = GetCursorPosition()
                local nw, nh = w0, h0
                if growW then
                    nw = math.max(MIN_W, math.min(UIParent:GetWidth() - book:GetLeft() - 4, w0 + (x - cx) / scale))
                end
                if growH then
                    nh = math.max(MIN_H, math.min(book:GetTop() - 4, h0 + (cy - y) / scale))
                end
                book:SetSize(nw, nh)
            end)
        end)
        frame:SetScript("OnMouseUp", function(self)
            self:SetScript("OnUpdate", nil)
            SaveBookLayout()
            TRM:RefreshBook()
        end)
        frame:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)
        frame:SetScript("OnEnter", function(self) if self.hl then self.hl:Show() end end)
        frame:SetScript("OnLeave", function(self) if self.hl then self.hl:Hide() end end)
    end
    Resizer(grip, true, true)
    local right = CreateFrame("Frame", nil, book)
    right:SetPoint("TOPRIGHT", 0, -HEADER_H)
    right:SetPoint("BOTTOMRIGHT", 0, 22)
    right:SetWidth(7)
    right.hl = Skin.Fill(right, Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], 0.25, "OVERLAY")
    right.hl:SetAllPoints()
    right.hl:Hide()
    Resizer(right, true, false)
    local bottom = CreateFrame("Frame", nil, book)
    bottom:SetPoint("BOTTOMLEFT", 22, 0)
    bottom:SetPoint("BOTTOMRIGHT", -22, 0)
    bottom:SetHeight(6)
    bottom.hl = Skin.Fill(bottom, Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], 0.25, "OVERLAY")
    bottom.hl:SetAllPoints()
    bottom.hl:Hide()
    Resizer(bottom, false, true)

    BuildPulls(pages.pulls)
    BuildBuffs(pages.buffs)
    BuildGear(pages.gear)
    BuildBis(pages.bis)
    BuildAH(pages.ah)
    BuildDungeons(pages.dungeons)
    BuildTalents(pages.talents)
    BuildHome(pages.home)
    BuildWishlist(pages.wishlist)
    BuildCommands(pages.commands)
    BuildChangelog(pages.changelog)
end

-- Text size of the Companion (80% to 150%), saved account-wide.
function TRM:SetBookScale(v)
    v = math.max(0.8, math.min(1.5, math.floor(v * 10 + 0.5) / 10))
    self.db.bookScale = v
    if book then
        book:SetScale(v)
        if book:IsShown() then self:RefreshBook() end
    end
    self:Print(string.format("Companion text size %d%%.", v * 100))
end

function TRM:OpenBook(tab)
    if not book then
        CreateBook()
        book:SetScale(TRM.db.bookScale or 1)
    end
    if book:IsShown() and book.current == tab then
        book:Hide()
        return
    end
    book:Show()
    ShowTab(tab or book.current or "home")
end

function TRM:RefreshBook()
    if not book or not book:IsShown() then
        return
    end
    self:Safe("log window", TRM.RefreshBookUnsafe, self)
end

function TRM:RefreshBookUnsafe()
    if book.current == "pulls" then
        RefreshPulls(pages.pulls)
    elseif book.current == "buffs" then
        RefreshBuffs(pages.buffs)
    elseif book.current == "gear" then
        self:RefreshGearTabUnsafe()
    elseif book.current == "bis" then
        RefreshBis(pages.bis)
    elseif book.current == "ah" then
        RefreshAH(pages.ah)
    elseif book.current == "dungeons" then
        RefreshDungeons(pages.dungeons)
    elseif book.current == "talents" then
        RefreshTalents(pages.talents)
    elseif book.current == "home" then
        RefreshHome(pages.home)
    elseif book.current == "commands" then
        RefreshCommands(pages.commands)
    elseif book.current == "changelog" then
        RefreshChangelog(pages.changelog)
    elseif book.current == "wishlist" then
        RefreshWishlist(pages.wishlist)
    end
end

function TRM:RefreshBuffsTab()
    if book and book:IsShown() and book.current == "buffs" then
        self:Safe("buffs tab", RefreshBuffs, pages.buffs)
    end
end

TRM.loadedFiles = TRM.loadedFiles or {}
TRM.loadedFiles["UI/Book.lua"] = true

-- Talent points spent or reset: the Talents tab follows at once.
local talentEvents = CreateFrame("Frame")
talentEvents:RegisterEvent("CHARACTER_POINTS_CHANGED")
pcall(talentEvents.RegisterEvent, talentEvents, "PLAYER_TALENT_UPDATE")
talentEvents:SetScript("OnEvent", function()
    if book and book:IsShown() and book.current == "talents" then TRM:RefreshBook() end
end)

-- Rebuild the Companion in the current theme's colours (a theme switch, no
-- /reload): the same tab opens again where it was.
function TRM:RebuildBook()
    local wasShown, tab = book and book:IsShown(), book and book.current
    if book then book:Hide() end
    if picker then picker:Hide() end
    if searchResults then searchResults:Hide() end
    if linkPopup then linkPopup:Hide() end
    book, picker, searchResults, linkPopup = nil, nil, nil, nil
    wipe(tabs)
    wipe(pages)
    if wasShown then self:OpenBook(tab or "home") end
end

-- Switch the colour theme at once: colours, then both windows rebuilt.
function TRM:SetTheme(key)
    if not (Skin.THEMES and Skin.THEMES[key]) then return end
    if InCombatLockdown and InCombatLockdown() then
        self:Print("change the theme out of combat.")
        return
    end
    self.db.theme = key
    Skin.ApplyTheme(key)
    self:RebuildHUD()
    self:RebuildBook()
    local t = Skin.THEMES[key]
    self:Print("theme: " .. ((self.db.lang == "pt") and t.pt or t.name) .. ".")
end
