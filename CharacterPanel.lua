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

function TRM:InitCharacterPanel()
    FindSpiritFrames()
    if C_Timer and C_Timer.NewTicker then
        C_Timer.NewTicker(2, function()
            if CharacterFrame and CharacterFrame:IsShown() then
                FindSpiritFrames()
            end
        end)
    end
end
