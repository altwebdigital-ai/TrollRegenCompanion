-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

-- Adds health regen info to the Spirit stat tooltip on the character panel.

local SPIRIT = 5

local function AddRegenLines(tooltip)
    if not TRM.ready then
        return
    end
    local m = TRM:Current()
    local spirit, base, pos = TRM:GetSpirit()
    local _, maxHP = TRM.Health()
    maxHP = maxHP or 0
    tooltip:AddLine(" ")
    tooltip:AddLine(TRM.color .. "Troll Warrior Companion|r")
    tooltip:AddDoubleLine(L2("Spirit", "Espírito"), string.format(L2("%d  |cff9c9c9c(base %d, gear %d, buffs %d)|r", "%d  |cff9c9c9c(base %d, equipamento %d, buffs %d)|r"),
        spirit, base, math.max(0, spirit - base - pos), pos), 1, 1, 1, 1, 1, 1)
    tooltip:AddDoubleLine(L2("Out of combat", "Fora de combate"), string.format("%.1f hp/s  -  %.0f /5s  -  %.0f /min", m.oocHPS, m.oocHPS * 5, m.oocPerMin),
        0.25, 0.88, 0.54, 1, 1, 1)
    tooltip:AddDoubleLine(L2("In combat", "Em combate"), string.format("%.1f hp/s  -  %.0f /5s  -  %.0f /min", m.combatHPS, m.combatHPS * 5, m.combatPerMin),
        1, 0.4, 0.35, 1, 1, 1)
    tooltip:AddDoubleLine(L2("Regen tick (every 2s)", "Tick de regeneração (a cada 2 s)"), string.format(L2("%.1f OOC / %.1f combat", "%.1f fora de combate / %.1f em combate"), m.oocTick, m.combatTick),
        0.8, 0.8, 0.8, 1, 1, 1)
    if m.hp5 > 0 then
        tooltip:AddDoubleLine(L2("HP5 (works in combat)", "HP5 (funciona em combate)"), tostring(m.hp5), 0.8, 0.8, 0.8, 1, 1, 1)
    end
    if maxHP > 0 then
        tooltip:AddDoubleLine(L2("Combat regen % max HP / min", "Regeneração em combate, % da vida máxima / min"), string.format("%.1f%%", m.combatPerMin / maxHP * 100),
            0.8, 0.8, 0.8, 1, 1, 1)
        if m.oocHPS > 0 then
            tooltip:AddDoubleLine(L2("Empty to full out of combat", "De vazio a cheio fora de combate"), TRM.FormatTime(maxHP / m.oocHPS), 0.8, 0.8, 0.8, 1, 1, 1)
        end
        local need = TRM:SpiritForCombatPct(maxHP, TRM.Guide.Formula.targetPctPerMin)
        if need then
            local diff = need - spirit
            tooltip:AddDoubleLine(L2("Guide goal (25%/min)", "Meta do guia (25%/min)"), diff > 0 and string.format(L2("%.0f Spirit (%.0f more)", "%.0f de Espírito (faltam %.0f)"), need, diff)
                or string.format(L2("%.0f Spirit - reached", "%.0f de Espírito - alcançado"), need), 0.8, 0.8, 0.8, diff > 0 and 1 or 0.3, diff > 0 and 0.8 or 1, 0.3)
        end
    end
    tooltip:AddDoubleLine(L2("Each +10 Spirit", "Cada +10 de Espírito"), string.format(L2("+%.2f hp/s combat, +%.2f OOC", "+%.2f hp/s em combate, +%.2f fora de combate"), m.hpsPerSpiritCombat * 10, m.hpsPerSpiritOOC * 10),
        0.6, 0.6, 0.6, 0.6, 0.6, 0.6)
    tooltip:Show()
end

local hooked = {}

local function HookFrame(frame)
    if not frame or hooked[frame] then
        return
    end
    hooked[frame] = true
    frame:HookScript("OnEnter", function(self)
        local label = self.Label or (self.GetName and self:GetName() and _G[self:GetName() .. "Label"])
        local text = label and label.GetText and label:GetText()
        if text and SPELL_STAT5_NAME and not text:find(SPELL_STAT5_NAME, 1, true) then
            return
        end
        if GameTooltip:IsOwned(self) then
            AddRegenLines(GameTooltip)
        end
    end)
end

-- Looks for the Spirit stat frame without hooking CharacterFrame or any
-- Blizzard function (those hooks run inside protected UI code and cause the
-- "blocked from an action" popup). Only the stat frame's OnEnter is hooked.
local CANDIDATES = { "CharacterStatFrame", "PlayerStatFrameLeft", "CharacterAttributesFrameStat" }

local function FindSpiritFrames()
    HookFrame(_G["CharacterStatFrame" .. SPIRIT])
    for _, prefix in ipairs(CANDIDATES) do
        for i = 1, 6 do
            local f = _G[prefix .. i]
            if f and not hooked[f] then
                local name = f.GetName and f:GetName()
                local label = f.Label or (name and _G[name .. "Label"])
                local text = label and label.GetText and label:GetText()
                if text and SPELL_STAT5_NAME and text:find(SPELL_STAT5_NAME, 1, true) then
                    HookFrame(f)
                end
            end
        end
    end
end

-------------------------------------------------------------------------------
-- (1.8.2) A Troll Warrior Companion tab in the character window's side column
-- (the round tabs outside its right edge), made from the game's own side-tab
-- template so it looks like the others. Click: open the Companion. Hover:
-- your regen now. Placed under the last tab of the column, found by where it
-- sits (no addon publishes that column) - the way ForeverCore does it - and
-- never moved in combat. Options -> Display turns it off.
-------------------------------------------------------------------------------
local TAB_GAP = 2
local TAB_MAX_W = 70
local charTab, swTab

-- The side column, found by where its tabs sit: frames just outside the right
-- edge, tab-sized (narrow, not a wide docked panel). Walking down from the
-- top one, a frame belongs to the column only while it starts within one tab
-- of the one above (ForeverCore's ColumnOccupant rule). The client's tabs may
-- hang off CharacterFrame or off another parent, so both trees are searched.
-- (1.8.5) The column can sit further right than the window's own edge (the
-- stats pane opens beside it), so a tab is any small, roughly square frame
-- right of the window's left half, inside its height; the column is the
-- leftmost stack of two or more of them lined up on the same x. The window's
-- own tree is searched first; when that finds no column, every frame is
-- (at most once every 10 seconds).
local lastWide = 0
local function ColumnBottom(report)
    local cf = _G.CharacterFrame
    local cl, cr, ct, cb = cf and cf:GetLeft(), cf and cf:GetRight(), cf and cf:GetTop(), cf and cf:GetBottom()
    if not (cl and cr and ct and cb) then return nil end
    local minLeft = cl + (cr - cl) * 0.5
    local found, seen = {}, {}
    local function consider(frame)
        if not frame or seen[frame] or frame == charTab or frame == swTab then return end
        seen[frame] = true
        if not (frame.IsVisible and frame:IsVisible()) then return end
        local l, t, b, w, h = frame:GetLeft(), frame:GetTop(), frame:GetBottom(), frame:GetWidth(), frame:GetHeight()
        if not (l and t and b and w and h) then return end
        if l < minLeft or l > cr + 340 or w < 24 or w > TAB_MAX_W or h < 24 or h > 70 then return end
        if w / h < 0.6 or w / h > 1.6 or t > ct + 4 or b < cb - 40 then return end
        for k = 1, frame:GetNumPoints() do
            local _, rel = frame:GetPoint(k)
            if rel == charTab or rel == swTab then return end
        end
        found[#found + 1] = { f = frame, l = l, top = t, bottom = b, h = h }
    end
    local function walk(frame, depth)
        consider(frame)
        if depth < 3 and frame.GetChildren then
            for _, child in ipairs({ frame:GetChildren() }) do walk(child, depth + 1) end
        end
    end

    -- columns: frames lined up on the same left edge (within 3 px), 2 or more
    local function Pick()
        local cols = {}
        for _, e in ipairs(found) do
            local key
            for k in pairs(cols) do if math.abs(k - e.l) <= 3 then key = k end end
            key = key or e.l
            cols[key] = cols[key] or {}
            table.insert(cols[key], e)
        end
        -- the column right outside the window: the leftmost one past its edge
        local bestKey
        for k, list in pairs(cols) do
            if #list >= 2 and k >= cr - 12 and (not bestKey or k < bestKey) then bestKey = k end
        end
        return bestKey and cols[bestKey]
    end

    for _, child in ipairs({ cf:GetChildren() }) do walk(child, 1) end
    local col = Pick()
    if not col and EnumerateFrames and GetTime() - lastWide > 10 then
        lastWide = GetTime()
        local f = EnumerateFrames()
        while f do
            consider(f)
            f = EnumerateFrames(f)
        end
        col = Pick()
    end
    if report then
        TRM:Print(string.format("tabcheck: window %d-%d, %d candidates, column: %s", cl, cr, #found,
            col and string.format("%d tabs at x %d", #col, col[1].l) or "none"))
        for _, e in ipairs(col or found) do
            TRM:Print(string.format("  %s  x %d  top %d", e.f:GetName() or "?", e.l, e.top))
        end
    end
    if not col then return nil end
    table.sort(col, function(a, b) return a.top > b.top end)
    local last = col[1]
    for k = 2, #col do
        local nxt = col[k]
        if last.bottom - nxt.top <= last.h + TAB_GAP + 4 then last = nxt else break end
    end
    return last.f
end

-- the template's own tooltip (tooltipText) first, then your regen now
local function TabTooltip(self)
    if not GameTooltip:IsOwned(self) then
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Troll Warrior Companion", 1, 0.82, 0)
    end
    GameTooltip:AddLine(L2("Click: open the Companion", "Clique: abrir o Companion"), 0.8, 0.8, 0.8)
    if TRM.ready then
        local m = TRM:Current()
        GameTooltip:AddLine(" ")
        GameTooltip:AddDoubleLine(L2("In combat", "Em combate"), string.format("%.1f hp/s", m.combatHPS), 1, 0.4, 0.35, 1, 1, 1)
        GameTooltip:AddDoubleLine(L2("Out of combat", "Fora de combate"), string.format("%.1f hp/s", m.oocHPS), 0.25, 0.88, 0.54, 1, 1, 1)
    end
    GameTooltip:Show()
end

-- one side tab from the game's own template (as ForeverCore sets its up)
local function MakeTab(name, cf, iconPath, title, onClick, onEnter)
    local ok, b = pcall(CreateFrame, "Button", name, cf, "LargeSideTabButtonTemplate")
    if not ok or not b then return nil end
    local icon = b.Icon or b.icon
    if icon then icon:SetTexture(iconPath) end
    if b.SetFillToInterior then b:SetFillToInterior(true) end
    b.tooltipText = title
    b:EnableMouse(true)
    local function Click()
        if b.SetChecked then b:SetChecked(false) end
        onClick()
    end
    if b.SetCustomOnMouseUpHandler then
        b:SetCustomOnMouseUpHandler(function(_, button, upInside)
            if button == "LeftButton" and upInside then Click() end
        end)
    else
        b:SetScript("OnClick", Click)
    end
    b:HookScript("OnEnter", onEnter)
    if b.SetChecked then b:SetChecked(false) end
    b:Hide()
    return b
end

-- under the tab above, on its parent and in its layer (the client's mode
-- tabs hang off their own frame, drawn over the window's; ours was hidden
-- under it when it stayed on CharacterFrame)
local function Anchor(tab, under)
    if under ~= tab.under then
        local parent = under:GetParent()
        if parent and parent ~= tab:GetParent() then tab:SetParent(parent) end
        tab:SetFrameStrata(under:GetFrameStrata())
        tab:SetFrameLevel(under:GetFrameLevel() + 1)
        tab:ClearAllPoints()
        tab:SetPoint("TOPLEFT", under, "BOTTOMLEFT", 0, -TAB_GAP)
        tab.under = under
    end
    tab:Show()
end

-- (1.8.5) Spirit Watch (the auction house add-on) gets its tab right under
-- the troll one, when it is loaded
local function SpiritWatchUI()
    local sw = _G.SpiritWatch
    return sw and sw.UI and sw.UI.Toggle and sw.UI
end

local function SWTooltip(self)
    if not GameTooltip:IsOwned(self) then
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Spirit Watch", 1, 0.82, 0)
    end
    GameTooltip:AddLine(L2("Click: open Spirit Watch (auction house)", "Clique: abrir o Spirit Watch (casa de leilões)"), 0.8, 0.8, 0.8)
    GameTooltip:Show()
end

local function PlaceTab()
    local cf = _G.CharacterFrame
    if not cf or (InCombatLockdown and InCombatLockdown()) then return end
    if TRM.db and TRM.db.charTab == false then
        if charTab then charTab:Hide() end
        if swTab then swTab:Hide() end
        return
    end
    if not charTab then
        charTab = MakeTab("TrollRegenCompanionCharTab", cf, "Interface\\AddOns\\TrollRegenCompanion\\Art\\Logo",
            "Troll Warrior Companion", function() TRM:OpenBook(nil, true) end, TabTooltip)
        if not charTab then return end
    end
    if not swTab and SpiritWatchUI() then
        swTab = MakeTab("TrollRegenCompanionSpiritWatchTab", cf, "Interface\\AddOns\\SpiritWatch\\Art\\Icon",
            "Spirit Watch", function()
                local ui = SpiritWatchUI()
                if ui then ui:Toggle() end
            end, SWTooltip)
    end
    local last = ColumnBottom()
    if last then
        Anchor(charTab, last)
    elseif not (charTab.under and charTab.under:IsVisible()) then
        -- no column found: stay hidden rather than sit on a tab we can't see
        charTab:Hide()
    end
    if swTab then
        if charTab:IsShown() then Anchor(swTab, charTab) else swTab:Hide() end
    end
end
TRM.PlaceCharacterTab = PlaceTab

-- /trm tabcheck: what the side-tab search sees (open the character window first)
function TRM:CharTabCheck()
    if not (CharacterFrame and CharacterFrame:IsShown()) then
        TRM:Print(L2("open the character window (C) first", "abra a janela do personagem (C) primeiro"))
        return
    end
    lastWide = 0
    ColumnBottom(true)
    TRM:Print(string.format("tab: %s, option %s", charTab and (charTab:IsShown() and "shown" or "hidden") or "not made",
        tostring(TRM.db and TRM.db.charTab)))
    for _, t in ipairs({ charTab, swTab }) do
        if t then
            local p, u = t:GetParent(), t.under
            TRM:Print(string.format("  %s: visible %s, %dx%d, alpha %.2f, %s %d, x %d top %d, parent %s, under %s (%s %d)",
                t:GetName() or "?", tostring(t:IsVisible()), t:GetWidth(), t:GetHeight(), t:GetEffectiveAlpha(),
                t:GetFrameStrata(), t:GetFrameLevel(), t:GetLeft() or -1, t:GetTop() or -1,
                p and p:GetName() or "?", u and u:GetName() or "-", u and u:GetFrameStrata() or "-", u and u:GetFrameLevel() or -1))
            local icon = t.Icon or t.icon
            TRM:Print("  icon: " .. tostring(icon and icon:GetTexture()))
        end
    end
end

function TRM:InitCharacterPanel()
    FindSpiritFrames()
    if C_Timer and C_Timer.NewTicker then
        C_Timer.NewTicker(2, function()
            if CharacterFrame and CharacterFrame:IsShown() then
                FindSpiritFrames()
                TRM:Safe("character tab", PlaceTab)
            end
        end)
    end
end
