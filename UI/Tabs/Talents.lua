-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local Skin = TRM.Skin
local BK = TRM.BookUI

-------------------------------------------------------------------------------
-- Talents: your three trees read from the game, a recommended leveling
-- build (Fury or Protection) drawn on them, the next point to take, and the
-- whole order with the level each point lands at.
--
-- (2.5.0) Layout (docs/LAYOUT.md), on the smallest page 834 x 584:
--   header 28 + GAP 8                                   y 0 .. -36
--     title, subtitle "Level / spent / unspent", actions [Fury or Prot?] [build picker]
--   "about" hint line 16 + GAP 8                        y -36 .. -60
--   Columns { "*", 250 } gap 12: trees 572 | right 250  y -60 .. -584 (524)
--     trees: 3 x 185 + 2 x 8 = 571 (+1 px rounding), 524 tall
--     right: Next point card 80 + GAP 8                 y -60 .. -148
--            plan bar (My build only) 22 + GAP 8        y -148 .. -178
--            Section "Order" to the foot: 406 (436 without the plan bar)
--              content 406 - 28 - 12 = 366 -> rows 20: (366 + 4) / 24 = 15 rows (16 without the bar)
-------------------------------------------------------------------------------
local TAL_SIZE = 32
local ORDER_W = 250
local CARD_H = 80                   -- the Next point card (the page's parchment signature)
local ABOUT_TOP = Skin.CONTENT_TOP                          -- -36
local BODY_TOP = ABOUT_TOP - Skin.LINE_H - Skin.GAP         -- -60
local GOOD = { 0.435, 0.863, 0.549 }                        -- the canon green (6fdc8c): done

local function L2(en, pt)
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
            local pTier, pCol
            if GetTalentPrereqs then pTier, pCol = GetTalentPrereqs(t.tab, t.index) end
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

-- A talent's tooltip: the game's spell text, then where it stands in the
-- build. The tree buttons and the order rows share it (2.5.0).
local function TalentTip(owner, t, goalN, isNext)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    if t.spellID and GameTooltip.SetSpellByID then
        GameTooltip:SetSpellByID(t.spellID)
    elseif GameTooltip.SetTalent and type(t.index) == "number" and t.index < 100 then
        GameTooltip:SetTalent(t.tab, t.index)
    else
        GameTooltip:SetText(t.name, 1, 1, 1)
    end
    GameTooltip:AddLine(" ")
    if goalN then
        GameTooltip:AddLine(string.format(L2("Build: %d of %d points", "Build: %d de %d pontos"), goalN, t.max),
            Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3])
        if isNext then GameTooltip:AddLine(L2("Your next point goes here.", "Seu próximo ponto vai aqui."), 0.5, 0.9, 0.6) end
    else
        GameTooltip:AddLine(L2("Not in this build.", "Fora desta build."), 0.6, 0.6, 0.6)
    end
end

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
    -- (1.8.7) round, like the game's talent buttons, instead of hard squares:
    -- the icon, its coloured edge and the next-pick ring are cut to a circle
    -- (the same mask Atlas and Details use on this client)
    if b.CreateMaskTexture then
        for _, tex in ipairs({ b.icon, b.edge, b.ring }) do
            local m = b:CreateMaskTexture()
            m:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            m:SetAllPoints(tex)
            tex:AddMaskTexture(m)
        end
        -- the rank sits on a small badge under the circle
        b.rankBg:ClearAllPoints()
        b.rankBg:SetPoint("TOP", b, "BOTTOM", 0, 4)
        b.goal:ClearAllPoints()
        b.goal:SetPoint("TOPLEFT", -4, 5)
    end
    b:SetScript("OnEnter", function(self)
        if not self.t then return end
        TalentTip(self, self.t, self.goalN, self.isNext)
        -- (2.5.0) what a click does, as the last line
        if talentBuild == "custom" then
            Skin.AddClickHint(GameTooltip, "Click: +1 point  -  Right-click: -1 point", "Clique: +1 ponto  -  Botão direito: -1 ponto")
        else
            Skin.AddClickHint(GameTooltip, "Pick My build in the build list to plan points here", "Escolha Minha build na lista de builds para planejar pontos aqui")
        end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", function(self, button)
        if talentBuild == "custom" and self.t then
            TRM:PlanTalent(self.t, button == "RightButton" and -1 or 1)
            if self:IsMouseOver() then self:GetScript("OnEnter")(self) end
        elseif self.t and UIErrorsFrame then
            -- (1.9.4) a click that does nothing says why
            UIErrorsFrame:AddMessage(L2("Switch to My build to plan", "Mude para Minha build para planejar"), 1, 0.82, 0)
        end
    end)
    return b
end

local function TreePanel(parent)
    local f = CreateFrame("Frame", nil, parent, Skin.TEMPLATE)
    if f.SetBackdrop then
        Skin.Rounded(f, 6)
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
    -- (2.5.0) type roles: the tree's name is a section title, its points a meta line
    f.title = Skin.RoleText(f, "section", "CENTER")
    f.title:SetPoint("TOP", 0, -Skin.PAD)
    f.title:SetWordWrap(false)
    f.sub = Skin.RoleText(f, "meta", "CENTER")
    f.sub:SetPoint("TOP", f.title, "BOTTOM", 0, -Skin.GAP_S)
    f.sub:SetWordWrap(false)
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
        aboutPt = "Seu próprio plano nas árvores reais. Clique esquerdo em um talento: +1 ponto. Clique direito: -1. Comece de uma build abaixo ou do que você tem agora.",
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
            if (count[name] or 0) >= t.max then return false, name .. L2(": already at max rank", ": já está no grau máximo") end
            if (inTab[t.tab] or 0) < (t.tier - 1) * 5 then
                return false, string.format(L2("%s needs %d points in %s first", "%s precisa de %d pontos em %s antes"), name, (t.tier - 1) * 5, tabs[t.tab].name)
            end
            local pre = t.prereq and talents[t.prereq]
            if pre and (count[pre.name] or 0) < pre.max then
                return false, string.format(L2("%s needs %s maxed first", "%s precisa de %s no grau máximo antes"), name, pre.name)
            end
            count[name] = (count[name] or 0) + 1
            inTab[t.tab] = (inTab[t.tab] or 0) + 1
            total = total + 1
            if total > MAX_POINTS then return false, L2("51 points is the most you can spend", "51 pontos é o máximo que você pode gastar") end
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
            UIErrorsFrame:AddMessage(L2("Other planned points depend on this one: take those back first.", "Outros pontos planejados dependem deste: tire esses antes."), 1, 0.3, 0.3)
            return
        end
    end
    self:RefreshBook()
end

-- Start the plan from a recommended build or from your talents now.
-- (1.8.6) a plan with points in it is replaced only after a yes.
function TRM:PlanFrom(source, sure)
    local order = CustomOrder()
    if #order > 0 and not sure then
        return TRM:Confirm(string.format(L2("Replace your plan (%d points)? It can't be brought back.", "Trocar o seu plano (%d pontos)? Não dá para recuperar."), #order),
            function() TRM:PlanFrom(source, true) end)
    end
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
    -- (2.5.0) the page header: title, "Level / spent / unspent" (set in
    -- Refresh), and on the right [build picker] [Fury or Prot?]
    page.header = Skin.PageHeader(page, "Talents", "Talentos")

    -- the build picker: one button that opens the list (each build with its author)
    local function Pick(k)
        talentBuild = k
        TRM.char.talentBuild = k
        page.scrolledTo = nil
        if page.menu then page.menu:Hide() end
        TRM:RefreshBook()
    end
    -- "Fury or Prot?": what each source says about when to level what
    page.adviceBtn = Skin.Button(page, L2("Fury or Prot?", "Fúria ou Proteção?"), 140, Skin.ROW, function()
        page.advice:SetShown(not page.advice:IsShown())
        page.menu:Hide()
    end, L2("When to level Fury, Arms or Protection - from KallTorak, Ahlaundoh and MetaGoblin",
        "Quando subir de nível com Fúria, Armas ou Proteção - segundo KallTorak, Ahlaundoh e MetaGoblin"))
    page.header:AddAction(page.adviceBtn)
    page.pickBtn = Skin.Button(page, "", 260, Skin.ROW, function()
        page.menu:SetShown(not page.menu:IsShown())
        if page.advice then page.advice:Hide() end
    end)
    page.pickBtn.text:SetJustifyH("LEFT")
    -- the label can be cut at the header's 260 px: the tooltip reads it all
    page.pickBtn:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(self.full or self:GetText() or "", 1, 1, 1, 1, true)
        if self.use and self.use ~= "" then GameTooltip:AddLine(self.use, Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], true) end
        Skin.AddClickHint(GameTooltip, "Click: choose a build", "Clique: escolher uma build")
        GameTooltip:Show()
    end)
    page.header:AddAction(page.pickBtn)

    local menu = Skin.Panel(nil, page, 330, 20, 0.98)
    menu:SetFrameStrata("DIALOG")
    menu:SetPoint("TOPRIGHT", page.pickBtn, "BOTTOMRIGHT", 0, -Skin.GAP_S)     -- stays inside the page
    menu:EnableMouse(true)
    menu:Hide()
    local keys = {}
    for _, k in ipairs(TRM.TalentBuildOrder or {}) do keys[#keys + 1] = k end
    keys[#keys + 1] = "custom"
    for i, k in ipairs(keys) do
        local row = CreateFrame("Button", nil, menu)
        row:SetHeight(34)
        row:SetPoint("TOPLEFT", Skin.GAP, -Skin.GAP - (i - 1) * 36)
        row:SetPoint("RIGHT", menu, "RIGHT", -Skin.GAP, 0)
        row.hl = row:CreateTexture(nil, "HIGHLIGHT")
        row.hl:SetTexture(Skin.FLAT)
        row.hl:SetVertexColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], 0.08)
        row.hl:SetAllPoints()
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(26, 26)
        row.icon:SetPoint("LEFT", Skin.GAP_S, 0)
        row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        row.name = Skin.RoleText(row, "body")
        row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", Skin.GAP, 0)
        row.name:SetPoint("RIGHT", row, "RIGHT", -Skin.GAP_S, 0)
        row.name:SetWordWrap(false)
        row.by = Skin.RoleText(row, "meta")
        row.by:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", Skin.GAP, 0)
        row.by:SetPoint("RIGHT", row, "RIGHT", -Skin.GAP_S, 0)
        row.by:SetWordWrap(false)
        local b = TRM.TalentBuilds[k]
        row.icon:SetTexture(b and b.icon or "Interface\\Icons\\INV_Misc_Note_02")
        row.key = k
        row:SetScript("OnClick", function() Pick(k) end)
        row:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(self.name:GetText() or "", 1, 1, 1, 1, true)
            if (self.by:GetText() or "") ~= "" then GameTooltip:AddLine(self.by:GetText(), Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], true) end
            Skin.AddClickHint(GameTooltip, "Click: use this build", "Clique: usar esta build")
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", GameTooltip_Hide)
        menu[i] = row
    end
    menu:SetHeight(2 * Skin.GAP + #keys * 36)
    menu.rows = keys
    -- the button shows the menu's state (a toggle)
    menu:SetScript("OnShow", function() page.pickBtn:SetSelected(true) end)
    menu:SetScript("OnHide", function() page.pickBtn:SetSelected(false) end)
    page.menu = menu

    local adv = Skin.Panel(nil, page, 460, 20, 0.98)
    adv:SetFrameStrata("DIALOG")
    adv:SetPoint("TOPRIGHT", page, "TOPRIGHT", 0, -(Skin.HEADER_H + Skin.GAP_S))      -- (2.3.1) inside the page, whatever the language
    adv:EnableMouse(true)
    adv:Hide()
    adv.title = Skin.RoleText(adv, "section")
    adv.title:SetPoint("TOPLEFT", 14, -12)
    adv.lines = {}
    for i, a in ipairs(TRM.TalentAdvice or {}) do
        local who = Skin.RoleText(adv, "label")
        who:SetPoint("TOPLEFT", 14, -34)
        who:SetTextColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3])
        who:SetText(a.who)
        local text = Skin.RoleText(adv, "small")
        text:SetPoint("TOPLEFT", who, "BOTTOMLEFT", 0, -Skin.GAP_S)
        text:SetWidth(430)
        text:SetJustifyV("TOP")
        text:SetSpacing(2)
        adv.lines[i] = { text = text, who = who, data = a }
        text:SetText(a.en)
    end
    -- (2.3.1) heights are measured on the text shown, so PT is measured in PT
    function adv:Relayout()
        local yy = -34
        for _, l in ipairs(self.lines) do
            l.who:ClearAllPoints()
            l.who:SetPoint("TOPLEFT", 14, yy)
            yy = yy - 22 - math.max(14, l.text:GetStringHeight()) - 10
        end
        self:SetHeight(-yy + 6)
    end
    adv:Relayout()
    adv:SetScript("OnShow", function() page.adviceBtn:SetSelected(true) end)
    adv:SetScript("OnHide", function() page.adviceBtn:SetSelected(false) end)
    page.advice = adv
    page:SetScript("OnHide", function()      -- (2.3.1) popups do not stay open behind the tab
        menu:Hide()
        adv:Hide()
    end)

    -- what the build is for, one line under the header (hover: all of it and its source)
    page.about = Skin.HintLine(page, "", "")
    page.about:SetPoint("TOPLEFT", page, "TOPLEFT", 0, ABOUT_TOP - 2)
    page.about:SetPoint("TOPRIGHT", page, "TOPRIGHT", 0, ABOUT_TOP - 2)

    -- the body: the trees on the left, the next point and the order on the right
    page.cols = Skin.Columns(page, { "*", ORDER_W, gap = 12 })
    local treesBox = CreateFrame("Frame", nil, page)
    page.cols:Place(treesBox, 1, BODY_TOP, 0)
    page.treesBox = treesBox
    page.trees = {}
    for i = 1, 3 do
        page.trees[i] = TreePanel(treesBox)
    end
    local function PlaceTrees()
        local w = treesBox:GetWidth() or 0
        if w <= 10 then w = page.cols:W(1) end
        if w <= 0 then return end
        local tw = math.floor((w - 2 * Skin.GAP) / 3)
        for i, f in ipairs(page.trees) do
            f:ClearAllPoints()
            -- left edge top and bottom, then the width (anchoring BOTTOM to the
            -- page's centre fixed the width instead and squeezed the third tree away)
            f:SetPoint("TOPLEFT", treesBox, "TOPLEFT", (i - 1) * (tw + Skin.GAP), 0)
            f:SetPoint("BOTTOMLEFT", treesBox, "BOTTOMLEFT", (i - 1) * (tw + Skin.GAP), 0)
            f:SetWidth(tw)
            f.title:SetWidth(tw - 2 * Skin.PAD)
            f.sub:SetWidth(tw - 2 * Skin.PAD)
        end
    end
    -- (2.3.1) the trees follow at once, the full refresh waits for the resizing to calm down
    -- (2.5.0) watched on the trees' own box, which the Columns size
    local refreshPending
    treesBox:SetScript("OnSizeChanged", function()
        PlaceTrees()
        if page:IsShown() and not refreshPending then
            refreshPending = true
            C_Timer.After(0.2, function()
                refreshPending = false
                if page:IsShown() then TRM:RefreshBook() end
            end)
        end
    end)
    PlaceTrees()
    -- (1.9.4) not available: the game gave no trees
    page.noTrees = Skin.EmptyState(treesBox, "The game didn't send the talent trees. Use /trc talentcheck and send the result.",
        "O jogo não entregou as árvores de talentos. Use /trc talentcheck e mande o resultado.")
    page.noTrees:SetTitle("No talent trees", "Sem árvores de talentos")
    page.noTrees:Hide()

    -- right: the next point (the parchment card)
    local nx = CreateFrame("Frame", nil, page, Skin.TEMPLATE)
    page.cols:Place(nx, 2, BODY_TOP)
    nx:SetHeight(CARD_H)      -- (2.3.1) room for a second line of the sub text
    if nx.SetBackdrop then
        Skin.Rounded(nx, 6)
        nx:SetBackdropColor(Skin.BEIGE_DEEP[1], Skin.BEIGE_DEEP[2], Skin.BEIGE_DEEP[3], 1)
        nx:SetBackdropBorderColor(Skin.CARD_EDGE[1], Skin.CARD_EDGE[2], Skin.CARD_EDGE[3], 1)
    end
    nx.icon = nx:CreateTexture(nil, "ARTWORK")
    nx.icon:SetSize(38, 38)
    nx.icon:SetPoint("LEFT", Skin.PAD, 0)
    nx.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    nx.label = nx:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    Skin.Restyle(nx.label, "GameFontNormalSmall")
    nx.label:SetPoint("TOPLEFT", nx.icon, "TOPRIGHT", 10, -1)
    nx.label:SetTextColor(Skin.INK_DIM[1], Skin.INK_DIM[2], Skin.INK_DIM[3])
    nx.label:SetShadowOffset(0, 0)
    nx.name = nx:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    Skin.Restyle(nx.name, "GameFontNormal")
    nx.name:SetPoint("TOPLEFT", nx.label, "BOTTOMLEFT", 0, -3)
    nx.name:SetPoint("RIGHT", nx, "RIGHT", -10, 0)
    nx.name:SetJustifyH("LEFT")
    nx.name:SetWordWrap(false)
    nx.name:SetTextColor(Skin.INK[1], Skin.INK[2], Skin.INK[3])
    nx.name:SetShadowOffset(0, 0)
    nx.sub = nx:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    Skin.Restyle(nx.sub, "GameFontHighlightSmall")
    nx.sub:SetPoint("TOPLEFT", nx.name, "BOTTOMLEFT", 0, -3)
    nx.sub:SetPoint("RIGHT", nx, "RIGHT", -10, 0)
    nx.sub:SetJustifyH("LEFT")
    nx.sub:SetJustifyV("TOP")
    nx.sub:SetHeight(28)      -- (2.3.1) two lines
    nx.sub:SetTextColor(Skin.INK_DIM[1], Skin.INK_DIM[2], Skin.INK_DIM[3])
    nx.sub:SetShadowOffset(0, 0)
    page.next = nx

    -- My build only: start the plan from a build, your talents or nothing
    local bar = CreateFrame("Frame", nil, page)
    page.cols:Place(bar, 2, BODY_TOP - CARD_H - Skin.GAP)
    bar:SetHeight(Skin.ROW)
    local starts = {
        { "ahl_fury", "Fury", "Fúria", "Start from Ahlaundoh's Fury build", "Começar da build de Fúria do Ahlaundoh" },
        { "kt_prot", "Prot", "Proteção", "Start from KallTorak's Protection build", "Começar da build de Proteção do KallTorak" },
        { "mine", "Mine", "Os meus", "Start from the talents you have now", "Começar dos talentos que você tem agora" },
        { "empty", "Clear", "Limpar", "Empty plan", "Plano vazio" },
    }
    -- (2.3.1) widths follow the label ("Proteção" did not fit in 59 px);
    -- 52 + 74 + 60 + 52 + 3 x 4 = 250, the column at its narrowest
    local widths = { 52, 74, 60, 0 }
    widths[4] = ORDER_W - 3 * Skin.GAP_S - widths[1] - widths[2] - widths[3]
    bar.buttons = {}
    local bx = 0
    for i, d in ipairs(starts) do
        local b = Skin.Button(bar, L2(d[2], d[3]), widths[i], Skin.ROW, function() TRM:PlanFrom(d[1]) end, L2(d[4], d[5]))
        b:SetPoint("LEFT", bx, 0)
        b.en, b.pt = d[2], d[3]
        bar.buttons[i] = b
        bx = bx + widths[i] + Skin.GAP_S
    end
    page.planBar = bar

    -- the order: one row per point, with the level it lands at
    local sec = Skin.Section(page, "Order", "Ordem")
    page.orderSec = sec
    page.order = Skin.List(sec.content, 20, 15, function(parent)
        local r = CreateFrame("Button", nil, parent)
        r:SetHeight(20)
        r.bg = Skin.Fill(r, Skin.IRON_2[1], Skin.IRON_2[2], Skin.IRON_2[3], 0.9)
        r.bg:SetAllPoints()
        r.hl = r:CreateTexture(nil, "HIGHLIGHT")
        r.hl:SetTexture(Skin.FLAT)
        r.hl:SetVertexColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], 0.08)
        r.hl:SetAllPoints()
        r.lvl = Skin.RoleText(r, "meta", "RIGHT")
        r.lvl:SetPoint("LEFT", Skin.GAP_S, 0)
        r.lvl:SetWidth(26)
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(16, 16)
        r.icon:SetPoint("LEFT", r.lvl, "RIGHT", 6, 0)
        r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        r.rank = Skin.RoleText(r, "small", "RIGHT")
        r.rank:SetPoint("RIGHT", -6, 0)
        r.name = Skin.RoleText(r, "small")
        r.name:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
        r.name:SetPoint("RIGHT", r.rank, "LEFT", -6, 0)
        r.name:SetWordWrap(false)
        -- (2.5.0) the same tooltip as the talent on the tree
        r:SetScript("OnEnter", function(self)
            local st = self.st
            if not (st and st.t) then return end
            TalentTip(self, st.t, page.planTarget and page.planTarget[st.name], st == page.nextStep)
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", GameTooltip_Hide)
        return r
    end, function(r, st)
        r.st = st
        r.lvl:SetText(page.noOrder and "" or st.level)
        r.icon:SetTexture(st.t.icon)
        r.icon:SetDesaturated(st.done)
        r.rank:SetText(st.rank .. "/" .. st.max)
        if st.done then
            r.name:SetText("|cffa09d97" .. st.name .. "|r")
            r.rank:SetTextColor(GOOD[1], GOOD[2], GOOD[3])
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
    page.order:SetAllPoints(sec.content)
    sec:TakeFooter(page.order)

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

-- The order section sits under the plan bar (My build) or under the card.
local function PlaceOrder(page, custom)
    if page.orderAt == custom then return end
    page.orderAt = custom
    local sec = page.orderSec
    sec:ClearAllPoints()
    sec:SetPoint("TOPLEFT", custom and page.planBar or page.next, "BOTTOMLEFT", 0, -Skin.GAP)
    sec:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0)
end

local function RefreshTalents(page)
    talentBuild = talentBuild or TRM.char.talentBuild or "kt_prot"
    if talentBuild ~= "custom" and not TRM.TalentBuilds[talentBuild] then talentBuild = "kt_prot" end
    local talents, tabs, unspentPts = TRM:ReadTalents()
    local custom = talentBuild == "custom"
    local plan = TRM:PlanBuild(custom and CustomBuild() or talentBuild, talents, tabs)
    local b = plan and plan.build
    page.planBar:SetShown(custom)
    PlaceOrder(page, custom)
    page.header:SetTitle("Talents", "Talentos")
    for _, pb in ipairs(page.planBar.buttons) do pb:SetText(L2(pb.en, pb.pt)) end
    local function Label(k)
        local bd = TRM.TalentBuilds[k]
        if not bd then return L2("My build", "Minha build"), L2("Your own plan", "Seu próprio plano") end
        return L2(bd.name, bd.pt), bd.author
    end
    local nm, by = Label(talentBuild)
    page.pickBtn:SetText(nm .. "  |cffa09c92-  " .. by .. "|r")
    page.pickBtn.full = nm .. "  |cffa09c92-  " .. by .. "|r"
    local cur = TRM.TalentBuilds[talentBuild]
    page.pickBtn.use = cur and cur.use and L2(cur.use, cur.usePt) or nil
    -- (1.8.7) each row: the build and whose it is, then what it is for (two
    -- "Protection 1-60" used to look the same)
    for i, k in ipairs(page.menu.rows) do
        local row = page.menu[i]
        local rn, rb = Label(k)
        local bd = TRM.TalentBuilds[k]
        local who = rb and rb:gsub("%s*%(.-%)", "") or ""
        row.name:SetText(bd and (rn .. "  |cffa09c92· " .. who .. "|r") or rn)
        row.name:SetTextColor(k == talentBuild and Skin.BEIGE[1] or Skin.TEXT[1], k == talentBuild and Skin.BEIGE[2] or Skin.TEXT[2],
            k == talentBuild and Skin.BEIGE[3] or Skin.TEXT[3])
        row.by:SetText(bd and bd.use and L2(bd.use, bd.usePt) or rb)
    end
    local src = TRM.TalentBuilds[talentBuild]
    page.about:SetText((b and L2(b.about, b.aboutPt) or "")
        .. ((src and src.author) and ("  |cffa09c92- " .. L2("from ", "de ") .. src.author .. "|r") or ""))
    page.advice.title:SetText(L2("Fury or Prot? What the sources say", "Fúria ou Proteção? O que as fontes dizem"))
    for _, l in ipairs(page.advice.lines) do l.text:SetText(L2(l.data.en, l.data.pt)) end
    page.advice:Relayout()      -- (2.3.1)
    page.adviceBtn:SetText(L2("Fury or Prot?", "Fúria ou Proteção?"))
    page.noOrder = src and src.noOrder
    local unspent = unspentPts or 0
    local spent = 0
    for _, tb in ipairs(tabs) do spent = spent + (tb.spent or 0) end
    page.header:SetSubtitle(string.format(L2("Level %d  /  %d spent  /  %s unspent", "Nível %d  /  %d gastos  /  %s livres"),
        UnitLevel("player"), spent, (unspent and unspent > 0) and ("|cff7fd99a" .. unspent .. "|r") or "0"))

    -- (1.9.4) empty state: the game gave no trees (built once in Build)
    page.noTrees:SetTitle("No talent trees", "Sem árvores de talentos")
    page.noTrees:Set("The game didn't send the talent trees. Use /trc talentcheck and send the result.",
        "O jogo não entregou as árvores de talentos. Use /trc talentcheck e mande o resultado.")
    page.noTrees:SetShown(not tabs[1])
    -- trees
    page.nextButton = nil
    page.nextStep = plan and plan.nextStep
    page.planTarget = plan and plan.target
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
            f.sub:SetText(custom and string.format(L2("%d points  /  planned %d", "%d pontos  /  planejados %d"), tb.spent, goal)
                or string.format(L2("%d points  /  build %d", "%d pontos  /  build %d"), tb.spent, goal))
            local w = f:GetWidth()
            local gapX = math.max(TAL_SIZE + 6, math.floor((w - 24 - TAL_SIZE) / 3))
            local left = math.floor((w - (gapX * 3 + TAL_SIZE)) / 2)
            local top, gapY = 52, math.max(TAL_SIZE + 16, math.floor((f:GetHeight() - 64 - TAL_SIZE) / 6))   -- (1.8.7) room for the rank badge under the circle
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
                    btn.rank:SetTextColor(Skin.BEIGE_DIM[1], Skin.BEIGE_DIM[2], Skin.BEIGE_DIM[3])     -- (2.5.0) no grey darker than the dim text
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
        nx.label:SetText(L2("Next point", "Próximo ponto"))
        nx.name:SetText(st.name)
        if st.blocked then
            nx.sub:SetText(st.needTier > 0
                and string.format(L2("Needs %d more point(s) in %s first", "Precisa de mais %d ponto(s) em %s antes"), st.needTier, tabs[st.t.tab].name)
                or L2("Needs its prerequisite talent first", "Precisa do talento anterior antes"))
        elseif page.noOrder then
            nx.sub:SetText(string.format(L2("Rank %d of %d  -  points only, no leveling order", "Grau %d de %d  -  só os pontos, sem ordem por nível"), st.rank, st.max))
        else
            nx.sub:SetText(string.format(L2("Rank %d of %d  -  planned for level %d", "Grau %d de %d  -  previsto para o nível %d"), st.rank, st.max, st.level))
        end
    else
        local doneAll = plan and #plan.steps > 0
        for _, s in ipairs(plan and plan.steps or {}) do if not s.done then doneAll = false break end end
        nx.icon:SetTexture(TRM.TalentBuilds[talentBuild] and TRM.TalentBuilds[talentBuild].icon)
        nx.label:SetText(doneAll and L2("Build complete", "Build completa") or L2("Next point", "Próximo ponto"))
        nx.name:SetText(doneAll and L2("Every point is in place", "Todos os pontos no lugar")
            or L2("Off the build path", "Fora do caminho da build"))
        nx.sub:SetText(doneAll and "" or L2("Your points differ from this build: compare the trees.", "Seus pontos diferem desta build: compare as árvores."))
        if custom and plan and #plan.steps == 0 then
            nx.label:SetText(L2("My build", "Minha build"))
            nx.name:SetText(L2("Empty plan", "Plano vazio"))
            nx.sub:SetText(L2("Click talents, or start from a build below", "Clique nos talentos, ou comece de uma build abaixo"))
        end
    end
    local done = 0
    for _, s in ipairs(plan and plan.steps or {}) do if s.done then done = done + 1 end end
    -- (2.5.0) the order section: its title (with the plan's size in My build)
    -- and a note "done / total" (+ talents the server doesn't have, in red)
    if custom then
        page.orderSec:SetTitle(string.format("Plan  %d / 51", plan and #plan.steps or 0), string.format("Plano  %d / 51", plan and #plan.steps or 0))
    else
        page.orderSec:SetTitle("Order", "Ordem")
    end
    page.orderSec:SetNote(string.format("%d / %d", done, plan and #plan.steps or 0)
        .. ((plan and #plan.missing > 0) and ("  |cffdb867a" .. #plan.missing .. L2(" not found", " não encontrado(s)") .. "|r") or ""))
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

-- what the window and the other tabs call
BK.BuildTalents = BuildTalents
BK.RefreshTalents = RefreshTalents
