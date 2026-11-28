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
    tooltip:AddLine(TRM.color .. "Troll Regen Companion|r")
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
-- (1.8.2) A Troll Regen Companion tab in the character window's side column
-- (the round tabs outside its right edge), made from the game's own side-tab
-- template so it looks like the others. Click: open the Companion. Hover:
-- your regen now. Placed under the last tab of the column, found by where it
-- sits (no addon publishes that column) - the way ForeverCore does it - and
-- never moved in combat. Options -> Display turns it off.
-------------------------------------------------------------------------------
local TAB_GAP = 2
local TAB_MAX_W = 70
local charTab

-- The side column, found by where its tabs sit: frames just outside the right
-- edge, tab-sized (narrow, not a wide docked panel). Walking down from the
-- top one, a frame belongs to the column only while it starts within one tab
-- of the one above (ForeverCore's ColumnOccupant rule). The client's tabs may
-- hang off CharacterFrame or off another parent, so both trees are searched.
local function ColumnBottom()
    local cf = _G.CharacterFrame
    local right = cf and cf:GetRight()
    if not right then return nil end
    local found, seen = {}, {}
    local function inspect(frame, depth)
        if not frame or seen[frame] or frame == charTab then return end
        seen[frame] = true
        if not (frame.IsShown and frame:IsShown()) then return end
        local l, t, b, w, h = frame:GetLeft(), frame:GetTop(), frame:GetBottom(), frame:GetWidth(), frame:GetHeight()
        if l and t and b and w and h and l >= right - 12 and l <= right + 24 and w <= TAB_MAX_W and h >= 24 and h <= 70 then
            local anchoredToUs = false
            for k = 1, frame:GetNumPoints() do
                local _, rel = frame:GetPoint(k)
                if rel == charTab then anchoredToUs = true end
            end
            if not anchoredToUs then found[#found + 1] = { f = frame, top = t, bottom = b, h = h } end
        end
        if depth < 2 and frame.GetChildren then
            for _, child in ipairs({ frame:GetChildren() }) do inspect(child, depth + 1) end
        end
    end
    for _, child in ipairs({ cf:GetChildren() }) do inspect(child, 1) end
    -- the client may parent its tabs elsewhere: look beside the first one found
    if found[1] then
        local parent = found[1].f:GetParent()
        if parent and parent ~= cf and parent.GetChildren then
            for _, child in ipairs({ parent:GetChildren() }) do inspect(child, 2) end
        end
    end
    if #found == 0 then return nil end
    table.sort(found, function(a, b) return a.top > b.top end)
    local last = found[1]
    for k = 2, #found do
        local nxt = found[k]
        if last.bottom - nxt.top <= last.h + TAB_GAP + 4 then last = nxt else break end
    end
    return last.f
end

-- the template's own tooltip (tooltipText) first, then your regen now
local function TabTooltip(self)
    if not GameTooltip:IsOwned(self) then
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Troll Regen Companion", 1, 0.82, 0)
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

local function PlaceTab()
    local cf = _G.CharacterFrame
    if not cf or (InCombatLockdown and InCombatLockdown()) then return end
    if TRM.db and TRM.db.charTab == false then
        if charTab then charTab:Hide() end
        return
    end
    if not charTab then
        local ok, b = pcall(CreateFrame, "Button", "TrollRegenCompanionCharTab", cf, "LargeSideTabButtonTemplate")
        if not ok or not b then return end
        charTab = b
        -- set up as ForeverCore sets up its side tabs (same template)
        local icon = b.Icon or b.icon
        if icon then icon:SetTexture("Interface\\AddOns\\TrollRegenCompanion\\Art\\Logo") end
        if b.SetFillToInterior then b:SetFillToInterior(true) end
        b.tooltipText = "Troll Regen Companion"
        b:EnableMouse(true)
        local function Open()
            if b.SetChecked then b:SetChecked(false) end
            TRM:OpenBook("home", true)
        end
        if b.SetCustomOnMouseUpHandler then
            b:SetCustomOnMouseUpHandler(function(_, button, upInside)
                if button == "LeftButton" and upInside then Open() end
            end)
        else
            b:SetScript("OnClick", Open)
        end
        b:HookScript("OnEnter", TabTooltip)
        if b.SetChecked then b:SetChecked(false) end
        b:Hide()
    end
    local last = ColumnBottom()
    if not last then
        -- no column found (yet): stay hidden rather than sit on a tab we can't see
        charTab:Hide()
        return
    end
    if last ~= charTab.under then
        charTab:ClearAllPoints()
        charTab:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -TAB_GAP)
        charTab.under = last
    end
    charTab:Show()
end
TRM.PlaceCharacterTab = PlaceTab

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
