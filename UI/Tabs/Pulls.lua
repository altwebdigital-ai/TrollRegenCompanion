-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local Skin = TRM.Skin
local BK = TRM.BookUI

local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

-------------------------------------------------------------------------------
-- Pulls page: every fight, or grouped by enemy or by zone, or the four
-- records; a text filter; a detail panel in clear blocks.
--
-- (2.5.0) Layout on the shared system (docs/LAYOUT.md "Pulls"). Arithmetic at
-- the smallest page, 834 x 584:
--   header 28 + GAP 8 (subtitle: today's totals; action: [Records])     y 0 .. -36
--   toolbar 22 + GAP 8                                                    y -36 .. -66
--     [Each fight | By enemy | By zone]  16  Sort [Recent | Most healed | Best hp/s | Longest]  ...  filter
--     PT: ~233 + 16 + ~38 + 4 + ~321 = 612 -> the filter gets 834 - 612 - 8 = 214 (>= 160)
--   Columns { 470, "*" } gap 12: left 470, right 352, both y -66 .. 0 (518)
--   left  "Fights" Section: content 446 x 478
--           average line 16 + 4, column header 16 + 4, list from -40:
--           rows 22 + 4 -> floor((438 + 4) / 26) = 17 rows
--           row and header share Columns { "*", 56, 200 } on the row width 441
--           (the list keeps 5 px for its scroll mark): name 169 | when 56 | values 200
--   right untitled Section (detail): content 328 x 494
--           name 16 + 4 + sub 16 = 36, GAP 8, numbers strip 52, 12,
--           Regen 22 + 4 x 16 = 86, 12, You at the pull 22 + 2 x 16 = 54, 12,
--           Getting hit 86, 12  ->  370
--           actions 22 at the foot + 8 -> Enemies and buffs: 494 - 370 - 30 = 94 (title 24 + 5 lines)
-- A bigger window: the list shows more rows, the Enemies text gets more lines.
-------------------------------------------------------------------------------
local pullFilter = ""      -- never saved (LAYOUT.md: no search text in saved data)
local selectedPull

local LEFT_W = 470
local ROW_H = 22
local HEAD_H = 36           -- detail: name + sub
local STRIP_H = 52          -- detail: the three numbers
local BLOCK_GAP = 12
local LINE_H = Skin.LINE_H
local BLOCK_HEAD = 22       -- a block's title 16 + rule + 6

-- the row columns: name | when | time / healed / hp/s (pure math, row width 441)
local ROWCOLS = Skin.Columns(nil, { "*", 56, 200 })
ROWCOLS:Layout(LEFT_W - 2 * Skin.PAD - 5)

-- saved choices (TRM.db.pullsView / pullsSort / pullsRecords), nil-safe
local function View()
    local v = TRM.db.pullsView
    if v == "enemy" or v == "zone" then return v end
    return "fights"
end
local function SortKey()
    local s = TRM.db.pullsSort
    if s == "healed" or s == "hps" or s == "long" then return s end
    return "recent"
end
local function Records() return TRM.db.pullsRecords and true or false end
local function SetView(v)
    TRM.db.pullsView = v
    TRM.db.pullsRecords = nil
end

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
local PICKED_TINT = { 0.95, 0.75, 0.2, 0.6 }      -- list bar of the fight open in the detail
local DEATH_TINT = { 0.50, 0.08, 0.11, 0.70 }     -- list bar of a fight you died in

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

-- today's totals (the header's subtitle)
local function TodayText()
    local s = TRM.session or {}
    return string.format(L2("Today: %d fights  |cffa09c92/|r  %s in combat  |cffa09c92/|r  |cff7fd99a%s|r healed  |cffa09c92/|r  %d saved",
            "Hoje: %d lutas  |cffa09c92/|r  %s em combate  |cffa09c92/|r  |cff7fd99a%s|r curado  |cffa09c92/|r  %d salvas"),
        s.pulls or 0, TRM.FormatTime(s.time or 0), TRM.FormatNumber(s.effective or 0), #(TRM.char.pulls or {}))
end

-- A tooltip that follows the EN/PT switch (a control's own tip is fixed when made).
local function Tip(frame, en, pt)
    frame:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L2(en, pt), 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
end

-- name | when | values on the shared row columns (header and rows alike)
local function Arrange(frame, left, when, right)
    left:ClearAllPoints()
    left:SetPoint("LEFT", frame, "LEFT", 6, 0)
    left:SetPoint("RIGHT", frame, "RIGHT", -ROWCOLS:R(1), 0)
    left:SetWordWrap(false)
    when:ClearAllPoints()
    when:SetPoint("RIGHT", frame, "RIGHT", -ROWCOLS:R(2), 0)
    when:SetWidth(ROWCOLS:W(2))
    when:SetJustifyH("RIGHT")
    when:SetWordWrap(false)
    right:ClearAllPoints()
    right:SetPoint("RIGHT", frame, "RIGHT", -(ROWCOLS:R(3) + 6), 0)
    right:SetWidth(ROWCOLS:W(3) - 6)
    right:SetJustifyH("RIGHT")
    right:SetWordWrap(false)
end

-- the four records (were headline cards before 2.5.0), from every saved fight
local function RecordItems(pulls)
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
    return {
        { record = true, icon = "Interface\\Icons\\INV_Misc_PocketWatch_01", head = L2("Longest fight", "Luta mais longa"), pull = longest,
          value = longest and (TRM.FormatTime(longest.duration or 0) .. "  |cffa09c92" .. (longest.name or "?") .. "|r") },
        { record = true, icon = "Interface\\Icons\\Spell_Nature_Rejuvenation", head = L2("Most healed by regen", "A regen que mais curou"), pull = most,
          value = most and ("|cff7fd99a" .. TRM.FormatNumber(most.effective or 0) .. "|r  |cffa09c92" .. (most.name or "?") .. "|r") },
        { record = true, icon = "Interface\\Icons\\Spell_Holy_DivineSpirit", head = L2("Best regen (10 s+ fights)", "Melhor regen (lutas 10 s+)"), pull = best,
          value = best and (string.format("%.1f hp/s", PullRate(best)) .. "  |cffa09c92" .. (best.name or "?") .. "|r") },
        { record = true, icon = "Interface\\Icons\\Ability_Warrior_BattleShout", head = L2("Enemy you fight most", "Inimigo mais enfrentado"), pull = foe and foe.pull,
          value = foe and (foeName .. "  |cffa09c92" .. string.format(L2("%d fights", "%d lutas"), foe.n) .. "|r") },
    }
end

-- Open a fight in the detail panel (records, the global search, Insights).
local function OpenFight(page, pull, filter)
    SetView("fights")
    selectedPull = pull
    pullFilter = filter or ""
    if page and page.filter then page.filter:SetText(pullFilter) end
    TRM:RefreshBook()
end

-------------------------------------------------------------------------------
-- Build
-------------------------------------------------------------------------------
local function BuildDetail(page, cols, top)
    local d = Skin.Section(page, nil, nil)
    cols:Place(d, 2, top, 0)
    page.detail = d
    local c = d.content
    d.name = Skin.RoleText(c, "body")
    d.name:SetPoint("TOPLEFT", c, "TOPLEFT", 0, 0)
    d.name:SetPoint("RIGHT", c, "RIGHT", 0, 0)
    d.name:SetWordWrap(false)
    d.name:SetTextColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3])
    Skin.HoverText(d.name)
    d.sub = Skin.RoleText(c, "meta")
    d.sub:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -(LINE_H + Skin.GAP_S))
    d.sub:SetPoint("RIGHT", c, "RIGHT", 0, 0)
    d.sub:SetWordWrap(false)
    Skin.HoverText(d.sub)

    -- everything under the name hides together when no fight is picked
    local b = CreateFrame("Frame", nil, c)
    b:SetAllPoints(c)
    d.body = b

    -- the headline: healed, hp/s, time. One-line labels, full text on hover.
    local y = -(HEAD_H + Skin.GAP)                  -- -44
    d.bigBox = Skin.Fill(b, Skin.BOX[1], Skin.BOX[2], Skin.BOX[3], 0.7, "BACKGROUND")
    d.bigBox:SetPoint("TOPLEFT", b, "TOPLEFT", 0, y)
    d.bigBox:SetPoint("RIGHT", b, "RIGHT", 0, 0)
    d.bigBox:SetHeight(STRIP_H)
    local statCols = Skin.Columns(b, { "*", "*", "*", gap = Skin.GAP, inset = Skin.PAD_S })
    local defs = {
        { "Healed (est.)", "Curado (est.)", "Healed by regen (estimated)", "Curado pela regen (estimado)" },
        { "Combat hp/s", "Hp/s em combate", "Combat hp/s", "Hp/s em combate" },
        { "Combat time", "Tempo de combate", "Combat time", "Tempo de combate" },
    }
    d.big = {}
    for i, def in ipairs(defs) do
        local s = Skin.Stat(b, def[1], def[2], 100, function()
            GameTooltip:SetText(L2(def[3], def[4]), 1, 1, 1, 1, true)
        end)
        s.en, s.pt = def[1], def[2]
        statCols:Place(s, i, y - (STRIP_H - 40) / 2)       -- the Stat (40) centred in the strip
        d.big[i] = s
    end
    y = y - STRIP_H - BLOCK_GAP                     -- -108

    -- a titled block: gold title, a rule, n lines of label | value
    d.heads = {}
    local function Block(en, pt, n)
        local h = Skin.RoleText(b, "section")
        h:SetPoint("TOPLEFT", b, "TOPLEFT", 0, y)
        h.en, h.pt = en, pt
        local rule = Skin.Hairline(b, Skin.LINE, 1)
        rule:SetPoint("TOPLEFT", b, "TOPLEFT", 0, y - 16)
        rule:SetPoint("RIGHT", b, "RIGHT", 0, 0)
        d.heads[#d.heads + 1] = h
        local lines = {}
        for i = 1, n do
            local ly = y - BLOCK_HEAD - (i - 1) * LINE_H
            local l = Skin.RoleText(b, "meta")
            l:SetPoint("TOPLEFT", b, "TOPLEFT", 0, ly)
            l:SetWidth(124)
            l:SetWordWrap(false)
            local r = Skin.RoleText(b, "small", "RIGHT")
            r:SetPoint("TOPRIGHT", b, "TOPRIGHT", 0, ly)
            r:SetPoint("LEFT", l, "RIGHT", Skin.GAP_S, 0)
            r:SetWordWrap(false)
            lines[i] = { l, r }
        end
        local top = y
        y = y - BLOCK_HEAD - n * LINE_H - BLOCK_GAP
        return lines, top
    end
    d.regen = Block("Regen", "Regen", 5)        -- (2.5.6) + heals on you (Krol'dok)
    -- (2.2.0) Spirit and HP5 share a line, to make room for "Getting hit"
    d.you = Block("You at the pull", "Você no início da luta", 3)    -- (2.5.6) + Krol'dok pieces
    local yHit
    d.hit, yHit = Block("Getting hit", "Levando golpes", 4)
    d.hitHover = CreateFrame("Frame", nil, b)
    d.hitHover:SetPoint("TOPLEFT", b, "TOPLEFT", 0, yHit)
    d.hitHover:SetPoint("RIGHT", b, "RIGHT", 0, 0)
    d.hitHover:SetHeight(BLOCK_HEAD + 4 * LINE_H)
    d.hitHover:EnableMouse(true)
    d.hitHover:SetScript("OnEnter", function(self)
        if not selectedPull or not TRM.HitSummary then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        TipPull(GameTooltip, TRM:HitSummary(selectedPull))
        GameTooltip:Show()
    end)
    d.hitHover:SetScript("OnLeave", GameTooltip_Hide)
    local _, yEnemies = Block("Enemies and buffs", "Inimigos e buffs", 0)
    d.extra = Skin.RoleText(b, "small")
    d.extra:SetPoint("TOPLEFT", b, "TOPLEFT", 0, yEnemies - BLOCK_HEAD - 2)
    d.extra:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, Skin.ROW + Skin.GAP)
    d.extra:SetJustifyV("TOP")
    d.extra:SetSpacing(3)

    -- actions along the foot, under a rule: the safe one left, delete right
    local actionRule = Skin.Hairline(b, Skin.LINE, 1)
    actionRule:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, Skin.ROW + Skin.GAP_S)
    actionRule:SetPoint("RIGHT", b, "RIGHT", 0, 0)
    d.delete = Skin.Button(b, "Delete pull", 100, Skin.ROW, function()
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
    Tip(d.delete, "Delete this fight from your saved pulls (asks first)", "Apaga esta luta das lutas salvas (pergunta antes)")
    d.delete:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, 0)
    d.same = Skin.Button(b, "All fights vs this enemy", 190, Skin.ROW, function()
        if not selectedPull then return end
        SetView("fights")
        page.filter:SetText(selectedPull.name or "")
    end)
    Tip(d.same, "Filter the list to every fight against this enemy", "Filtra a lista para todas as lutas contra este inimigo")
    d.same:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 0)
end

local function BuildList(page, cols, top)
    local sec = Skin.Section(page, "Fights", "Lutas")
    cols:Place(sec, 1, top, 0)
    page.sec = sec
    local c = sec.content

    -- (2.2.0) getting hit, on average over the fights listed: one line, hover for all
    page.hitAvg = Skin.RoleText(c, "small")
    page.hitAvg:SetPoint("TOPLEFT", c, "TOPLEFT", 0, 0)
    page.hitAvg:SetPoint("RIGHT", c, "RIGHT", 0, 0)
    page.hitAvg:SetWordWrap(false)
    local hov = CreateFrame("Frame", nil, c)
    hov:SetAllPoints(page.hitAvg)
    hov:EnableMouse(true)
    hov:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        TipAverage(GameTooltip, page.hitAvgData, page.hitAvgN)
        GameTooltip:Show()
    end)
    hov:SetScript("OnLeave", GameTooltip_Hide)

    -- column header on the rows' own columns, and its rule
    local hdr = CreateFrame("Frame", nil, c)
    hdr:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -(LINE_H + Skin.GAP_S))
    hdr:SetPoint("TOPRIGHT", c, "TOPRIGHT", -5, -(LINE_H + Skin.GAP_S))
    hdr:SetHeight(LINE_H)
    page.colL = Skin.RoleText(hdr, "label")
    page.colW = Skin.RoleText(hdr, "label")
    page.colR = Skin.RoleText(hdr, "label")
    Arrange(hdr, page.colL, page.colW, page.colR)
    local rule = Skin.Hairline(c, Skin.LINE, 1)
    rule:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -(2 * LINE_H + Skin.GAP_S + 2))
    rule:SetPoint("RIGHT", c, "RIGHT", 0, 0)

    page.list = Skin.List(c, ROW_H, 17, function(parent)
        local r = Skin.BarRow(parent, ROW_H)
        r.when = Skin.RoleText(r.bar, "meta")
        Arrange(r, r.left, r.when, r.right)
        r:SetScript("OnClick", function(self)
            if self.record then
                if self.record.pull then OpenFight(page, self.record.pull, "") end
            elseif self.group then
                -- a group drills into its fights
                SetView("fights")
                selectedPull = nil
                page.filter:SetText(self.group.key)
                TRM:RefreshBook()
            else
                selectedPull = self.pull
                TRM:RefreshBook()
            end
        end)
        -- (2.2.0) getting hit for this fight, or the average of the group
        r:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if self.record then
                GameTooltip:AddLine(self.record.head or "", 1, 0.82, 0)
                GameTooltip:AddLine(self.record.value or L2("no fight yet", "nenhuma luta ainda"), 1, 1, 1)
                if self.record.pull and TRM.HitSummary then
                    GameTooltip:AddLine(" ")
                    TipPull(GameTooltip, TRM:HitSummary(self.record.pull))
                end
                if self.record.pull then Skin.AddClickHint(GameTooltip, "Click: open this fight", "Clique: abrir esta luta") end
            elseif self.group then
                GameTooltip:AddLine(self.group.label or "?", 1, 1, 1)
                if TRM.HitAverage then TipAverage(GameTooltip, TRM:HitAverage(self.group.pulls), #self.group.pulls) end
                Skin.AddClickHint(GameTooltip, "Click: its fights", "Clique: as lutas dele")
            elseif self.pull then
                GameTooltip:AddLine(self.pull.name or "?", 1, 1, 1)
                if TRM.HitSummary then TipPull(GameTooltip, TRM:HitSummary(self.pull)) end
                Skin.AddClickHint(GameTooltip, "Click: details", "Clique: detalhes")
            else
                GameTooltip:Hide()
                return
            end
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", GameTooltip_Hide)
        return r
    end, function(r, e)
        local maxV = page.maxValue or 1
        local sort = SortKey()
        if e.record then
            r.record, r.group, r.pull = e, nil, nil
            r.bar:SetValue(0)
            r.bar:SetStatusBarColor(Skin.ACCENT[1], Skin.ACCENT[2], Skin.ACCENT[3], 0.45)
            -- (2.5.6) the records keep their icons (they were on the old headline cards)
            r.left:SetText((e.icon and ("|T" .. e.icon .. ":16:16:0:0:64:64:5:59:5:59|t  ") or "") .. Skin.HEX.accent .. e.head .. "|r")
            r.when:SetText(e.pull and Ago(e.pull.date) or "")
            r.right:SetText(e.value or L2("|cffa09c92no fight yet|r", "|cffa09c92nenhuma luta ainda|r"))
            return
        end
        r.record = nil
        if e.n then
            -- group row
            r.group, r.pull = e, nil
            local v = sort == "hps" and e.best or (sort == "long" and e.time or e.healed)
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
        local v = sort == "hps" and PullRate(p) or (sort == "long" and p.duration or p.effective)
        r.bar:SetValue(maxV > 0 and (v or 0) / maxV or 0)
        -- bar tint: gold for the picked fight, dark red for a death, else the accent
        local tint = (p == selectedPull and PICKED_TINT) or (p.died and DEATH_TINT)
        if tint then
            r.bar:SetStatusBarColor(tint[1], tint[2], tint[3], tint[4])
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
    page.list:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -(2 * LINE_H + 2 * Skin.GAP_S))
    page.list:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", 0, 0)
    sec:TakeFooter(page.list)

    -- first use / no results, centred where the rows would be
    page.empty = Skin.EmptyState(page.list, nil, nil, {
        { "Clear filter", "Limpar filtro", function() page.filter:SetText("") end },
    })
    page.empty:Hide()
end

local VIEWS = {
    { "fights", "Each fight", "Cada luta", "Every saved pull, newest first", "Todas as lutas salvas, da mais nova para a mais antiga" },
    { "enemy", "By enemy", "Por inimigo", "One line per enemy: fights, total healed, best hp/s", "Uma linha por inimigo: lutas, total curado, melhor hp/s" },
    { "zone", "By zone", "Por zona", "One line per zone", "Uma linha por zona" },
}
local SORTS = {
    { "recent", "Recent", "Recentes" }, { "healed", "Most healed", "Mais curado" },
    { "hps", "Best hp/s", "Melhor hp/s" }, { "long", "Longest", "Mais longa" },
}

local function BuildPulls(page)
    local head = Skin.PageHeader(page, "Pulls", "Lutas", TodayText)
    page.head = head
    page.recBtn = Skin.Button(head, "Records", 80, Skin.ROW, function()
        TRM.db.pullsRecords = not Records() or nil
        TRM:RefreshBook()
    end)
    Tip(page.recBtn, "The four records: longest fight, most healed by regen, best regen, the enemy you fight most",
        "Os quatro recordes: luta mais longa, a regen que mais curou, melhor regen, o inimigo mais enfrentado")
    head:AddAction(page.recBtn)

    -- one toolbar: view, sort, filter
    local tb = Skin.Toolbar(page, head)
    page.tb = tb
    local defs = {}
    for i, v in ipairs(VIEWS) do defs[i] = { v[1], v[2] } end
    page.view = Skin.Segmented(tb, defs, 86, function(k)
        SetView(k)
        TRM:RefreshBook()
    end)
    for i, b in ipairs(page.view.buttons) do Tip(b, VIEWS[i][4], VIEWS[i][5]) end
    tb:Add(page.view)
    tb:Spacer()
    page.sortLabel = tb:Label("Sort", "Ordem")
    local sdefs = {}
    for i, s in ipairs(SORTS) do sdefs[i] = { s[1], s[2] } end
    page.sort = Skin.Segmented(tb, sdefs, 86, function(k)
        TRM.db.pullsSort = k
        TRM:RefreshBook()
    end)
    tb:Add(page.sort)
    page.filter = Skin.SearchBox(tb, 160, L2("Filter: enemy or zone", "Filtro: inimigo ou zona"), function(t)
        pullFilter = t
        if page:IsShown() then TRM:RefreshBook() end
    end)
    tb:AddRight(page.filter, { flex = true, min = 160 })

    local cols = Skin.Columns(page, { LEFT_W, "*", gap = 12 })
    page.cols = cols
    BuildList(page, cols, tb.bottom)
    BuildDetail(page, cols, tb.bottom)
end

local function SetLine(lines, i, left, right)
    lines[i][1]:SetText(left or "")
    lines[i][2]:SetText(right or "")
end

-- Open the Pulls tab filtered (used by the global search and Insights).
function TRM:ShowPullsFor(text, pull)
    SetView("fights")
    selectedPull = pull
    -- the same form the search box gives (trimmed, lower case): the box sends
    -- nothing when its text does not change
    pullFilter = ((text or ""):match("^%s*(.-)%s*$") or ""):lower()
    self:OpenBook("pulls", true)
    local page = TRM.bookPages and TRM.bookPages.pulls
    if page and page.filter then page.filter:SetText(text or "") end
end

-- Texts that change only with the EN/PT switch.
local function ApplyLanguage(page)
    local lang = TRM.db.lang
    if page.lang == lang then return end
    page.lang = lang
    page.head:SetTitle("Pulls", "Lutas")
    page.recBtn:SetText(L2("Records", "Recordes"))
    for i, b in ipairs(page.view.buttons) do b:SetText(L2(VIEWS[i][2], VIEWS[i][3])) end
    for i, b in ipairs(page.sort.buttons) do b:SetText(L2(SORTS[i][2], SORTS[i][3])) end
    page.sortLabel:SetText(L2("Sort", "Ordem"))
    page.filter.hint:SetText(L2("Filter: enemy or zone", "Filtro: inimigo ou zona"))
    page.tb:Layout()
    local d = page.detail
    for _, s in ipairs(d.big) do s.l:SetText(L2(s.en, s.pt)) end
    for _, h in ipairs(d.heads) do h:SetText(L2(h.en, h.pt)) end
    d.delete:SetText(L2("Delete pull", "Apagar luta"))
    Skin.FitButton(d.delete, 60)
    d.same:SetText(L2("All fights vs this enemy", "Lutas contra este inimigo"))
    Skin.FitButton(d.same, 60)
    page.empty.buttons[1]:SetText(L2("Clear filter", "Limpar filtro"))
    page.secKey, page.emptyKey = nil, nil
end

local function RefreshPulls(page)
    ApplyLanguage(page)
    local pulls = TRM.char.pulls or {}
    local view, sort, records = View(), SortKey(), Records()
    local fights = {}
    for i = 1, #pulls do
        if PullMatches(pulls[i], pullFilter) then fights[#fights + 1] = pulls[i] end
    end
    local grouped = view ~= "fights" and not records
    local items = fights
    if records then
        items = #pulls > 0 and RecordItems(pulls) or {}
    elseif grouped then
        items = GroupPulls(fights, view)
    end
    if not records then
        local function val(e)
            if grouped then
                return sort == "hps" and e.best or (sort == "long" and e.time or (sort == "recent" and e.last or e.healed))
            end
            return sort == "hps" and PullRate(e) or (sort == "long" and (e.duration or 0) or (sort == "recent" and (e.date or 0) or (e.effective or 0)))
        end
        if sort ~= "recent" or grouped then
            table.sort(items, function(a, b) return val(a) > val(b) end)
        end
    end
    local maxV = 0
    if not records then
        for _, e in ipairs(items) do
            local v = grouped and (sort == "hps" and e.best or (sort == "long" and e.time or e.healed))
                or (sort == "hps" and PullRate(e) or (sort == "long" and e.duration or e.effective))
            if (v or 0) > maxV then maxV = v end
        end
    end
    page.maxValue = maxV

    page.head:Refresh()
    page.recBtn:SetSelected(records)
    page.view:Select(records and "" or view)
    page.sort:Select(sort)
    page.list.items = items
    page.list:Refresh()

    -- the list's title, column header and note follow the view
    local secKey = (records and "records" or view)
    if page.secKey ~= secKey then
        page.secKey = secKey
        if records then page.sec:SetTitle("Records", "Recordes")
        elseif view == "enemy" then page.sec:SetTitle("Enemies", "Inimigos")
        elseif view == "zone" then page.sec:SetTitle("Zones", "Zonas")
        else page.sec:SetTitle("Fights", "Lutas") end
    end
    page.colL:SetText(records and L2("RECORD", "RECORDE") or (grouped and (view == "zone" and L2("ZONE", "ZONA") or L2("ENEMY", "INIMIGO")) or L2("FIGHT", "LUTA")))
    page.colW:SetText(L2("WHEN", "QUANDO"))
    page.colR:SetText(records and L2("VALUE", "VALOR") or (grouped and L2("TIME  /  HEALED  /  BEST", "TEMPO  /  CURADO  /  MELHOR") or L2("TIME  /  HEALED  /  HP/S", "TEMPO  /  CURADO  /  HP/S")))
    if records then
        page.sec:SetNote(L2("From every saved fight  -  Click: open the fight", "De todas as lutas salvas  -  Clique: abrir a luta"))
    elseif pullFilter ~= "" then
        page.sec:SetNote(string.format(L2("%d of %d match", "%d de %d batem"), #fights, #pulls))
    else
        page.sec:SetNote(L2("Click: details  -  Click a group: its fights", "Clique: detalhes  -  Clique num grupo: as lutas dele"))
    end

    -- empty: first use, or nothing matches the filter
    if #items == 0 then
        local first = #pulls == 0
        local key = first and "first" or ("none" .. pullFilter)
        if page.emptyKey ~= key then
            page.emptyKey = key
            page.empty.buttons[1]:SetShown(not first)
            if first then
                page.empty:SetTitle("No fights saved yet", "Nenhuma luta salva ainda")
                page.empty:Set("Fight something: each pull is saved when combat ends.", "Lute com algo: cada luta é salva quando o combate acaba.")
            else
                page.empty:SetTitle(nil)
                page.empty:Set("Nothing matches \"" .. pullFilter .. "\".", "Nada bate com \"" .. pullFilter .. "\".")
            end
        end
        page.empty:Show()
    else
        page.empty:Hide()
    end

    -- (2.2.0) getting hit, on average over the fights listed (filter applies)
    page.hitAvgData = TRM.HitAverage and TRM:HitAverage(fights) or nil
    page.hitAvgN = #fights
    page.hitAvg:SetText(AverageLine(page.hitAvgData))

    local d = page.detail
    local p = selectedPull
    if not p or not PullMatches(p, pullFilter) then p = fights[1] end
    selectedPull = p
    if not p then
        d.name:SetText(L2("No fight selected", "Nenhuma luta escolhida"))
        d.sub:SetText(#pulls == 0 and L2("Your fights show here once you have one.", "Suas lutas aparecem aqui depois da primeira.")
            or L2("Pick a fight on the left.", "Escolha uma luta à esquerda."))
        d.body:Hide()          -- (1.9.3) no fight: no numbers, blocks or actions
        return
    end
    d.body:Show()
    d.name:SetText((p.died and L2("|cffdb867aDied:|r ", "|cffdb867aMorreu:|r ") or "") .. (p.name or "?"))
    -- (2.3.1) only the parts there are (no "-  -" when the zone is unknown)
    local subParts = { "#" .. (p.id or 0), date(L2("%b %d %H:%M", "%d/%m %H:%M"), p.date or 0) }
    if p.zone and p.zone ~= "" then subParts[#subParts + 1] = p.zone end
    if (p.level or 0) > 0 then subParts[#subParts + 1] = L2("level ", "nível ") .. p.level end
    d.sub:SetText(table.concat(subParts, "  -  "))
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
    -- (2.5.6) heals that landed on you (amount hidden by the game); with 4+
    -- Krol'dok pieces each is its heal on block: ~18 (14-22), x2 in a Stronghold
    if p.healsSeen then
        local kd = (p.kdWorn or 0) >= 4
        SetLine(d.regen, 5, kd and L2("Krol'dok heals", "Curas do Krol'dok") or L2("Heals on you", "Curas em você"),
            kd and string.format(L2("%d  " .. DIM .. "(~%s, ~%.1f/s)|r", "%d  " .. DIM .. "(~%s, ~%.1f/s)|r"), p.healsSeen,
                TRM.FormatNumber(p.healsSeen * 18 * (p.strong and 2 or 1)),
                (p.duration or 0) > 0 and p.healsSeen * 18 * (p.strong and 2 or 1) / p.duration or 0)
            or tostring(p.healsSeen))
    else
        SetLine(d.regen, 5, L2("Heals on you", "Curas em você"), L2("|cffa09c92not counted (older fight)|r", "|cffa09c92não contado (luta antiga)|r"))
    end
    SetLine(d.you, 1, L2("Spirit / HP5", "Espírito / HP5"), string.format("%d / %d", math.floor(p.spirit or 0), math.floor(p.hp5 or 0)))
    SetLine(d.you, 2, L2("Spirit buffs", "Buffs de Espírito"), string.format("%d", p.buffCount or 0))
    SetLine(d.you, 3, L2("Krol'dok pieces", "Peças de Krol'dok"), p.kdWorn and string.format("%d / 5%s", p.kdWorn, p.strong and L2("  (Stronghold: x2)", "  (Stronghold: x2)") or "")
        or L2("|cffa09c92none or not saved|r", "|cffa09c92nenhuma ou não salvo|r"))
    -- (2.2.0) getting hit; "-" where this fight has no number (older saves)
    local hs = TRM.HitSummary and TRM:HitSummary(p)
    if hs and hs.hits then
        SetLine(d.hit, 1, L2("Hits taken", "Golpes levados"), string.format("%d  " .. DIM .. L2("(%.1f/min)|r", "(%.1f/min)|r"), hs.hits, hs.hitsPerMin or 0))
        -- (2.5.6) the blocks, in the open (they were only in the tooltip)
        local hh = hs.h or {}
        local blocks = (hh.block or 0) + (hh.blockPart or 0)
        local blockText = string.format(L2("  /  blocked %d", "  /  bloqueou %d"), blocks)
            .. ((hh.blockPart or 0) > 0 and (DIM .. string.format(L2(" (%d partly)", " (%d em parte)"), hh.blockPart) .. "|r") or "")
        SetLine(d.hit, 2, L2("Avoided / blocked", "Evitados / bloqueios"), (hs.attacks > 0
            and string.format(L2("%d%%  " .. DIM .. "(%d of %d)|r", "%d%%  " .. DIM .. "(%d de %d)|r"), math.floor(hs.avoided / hs.attacks * 100 + 0.5), hs.avoided, hs.attacks) or "-")
            .. blockText)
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
