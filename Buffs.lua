-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...

local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

-- Scans player auras into guide categories (have / missing).

local scanTip

local function LinesText(data)
    if not data or not data.lines then
        return ""
    end
    local out = {}
    for i = 2, #data.lines do
        local t = data.lines[i].leftText
        if t then
            out[#out + 1] = t
        end
    end
    return table.concat(out, "\n")
end

local function AuraText(index, auraInstanceID)
    -- Modern client: read tooltip data without touching any tooltip frame.
    if C_TooltipInfo then
        local ok, data
        if auraInstanceID and C_TooltipInfo.GetUnitBuffByAuraInstanceID then
            ok, data = pcall(C_TooltipInfo.GetUnitBuffByAuraInstanceID, "player", auraInstanceID)
        elseif C_TooltipInfo.GetUnitBuff then
            ok, data = pcall(C_TooltipInfo.GetUnitBuff, "player", index)
        end
        if ok then
            return LinesText(data)
        end
    end
    -- Old client fallback: hidden scanning tooltip.
    if not scanTip then
        scanTip = CreateFrame("GameTooltip", "TRMScanTooltip", UIParent, "GameTooltipTemplate")
    end
    scanTip:ClearLines()
    scanTip:SetOwner(WorldFrame, "ANCHOR_NONE")
    scanTip:SetUnitBuff("player", index)
    local out = {}
    for i = 2, scanTip:NumLines() do
        local fs = _G["TRMScanTooltipTextLeft" .. i]
        local t = fs and fs:GetText()
        if t then
            out[#out + 1] = t
        end
    end
    return table.concat(out, "\n")
end

TRM.buffState = {}
local dirty = true

function TRM:MarkBuffsDirty()
    dirty = true
    self.buffHP5Dirty = true     -- GetHP5 re-reads the auras on its next call
end

local function Matches(cat, name, spellId, text)
    if cat.ids and spellId and cat.ids[spellId] then
        return true
    end
    if cat.names and cat.names[name] then
        return true
    end
    if cat.foodText and name == "Well Fed" and text:find(cat.foodText) then
        return true
    end
    if cat.text and text:find(cat.text) then
        return true
    end
    return false
end

function TRM:ScanBuffs()
    if not dirty or not TRM.CanReadAuras() then
        return self.buffState      -- in combat: keep the last out-of-combat read
    end
    dirty = false
    local state = {}
    for _, cat in ipairs(TRM.Guide.BuffCategories) do
        state[cat.key] = { cat = cat, auras = {} }
    end
    for i = 1, 40 do
        local name, icon, duration, expires, spellId, auraInstanceID = TRM.GetBuff(i)
        if not name then
            break
        end
        local text = AuraText(i, auraInstanceID) or ""
        local aura = { name = name, icon = icon, duration = duration, expires = expires, spellId = spellId, text = text, index = i }
        local claimed = false
        -- Camp Benefits: one buff holding a line per camp object. Each line
        -- lights the slot of the class buff it replaces.
        if name == "Camp Benefits" or text:lower():find("camp benefits") then
            claimed = true
            for line in text:gmatch("[^\n]+") do
                local l = line:lower()
                for _, cat in ipairs(TRM.Guide.BuffCategories) do
                    local hit = false
                    for _, n in ipairs(cat.camp or {}) do
                        if l:find(n, 1, true) then hit = true break end
                    end
                    if not hit then
                        for _, p in ipairs(cat.campText or {}) do
                            if l:find(p) then hit = true break end
                        end
                    end
                    if hit then
                        local label = line:match("^([^:]+):") or "Camp"
                        table.insert(state[cat.key].auras, {
                            name = "Camp: " .. label, icon = icon, duration = duration, expires = expires,
                            spellId = spellId, text = line, index = i,
                        })
                        break
                    end
                end
            end
        end
        for _, cat in ipairs(TRM.Guide.BuffCategories) do
            if not claimed and not cat.catchAll and Matches(cat, name, spellId, text) then
                table.insert(state[cat.key].auras, aura)
                claimed = true
                break
            end
        end
        if not claimed then
            for _, cat in ipairs(TRM.Guide.BuffCategories) do
                if cat.catchAll and Matches(cat, name, spellId, text) then
                    table.insert(state[cat.key].auras, aura)
                end
            end
        end
    end
    for _, s in pairs(state) do
        s.have = #s.auras > 0 or (s.cat.passive and TRM.isTroll) or false
    end
    self.buffState = state
    if self.OnBuffsChanged then
        self:OnBuffsChanged()
    end
    return state
end

-- Best option the player can use at their level for a category.
function TRM:BestOption(cat)
    if not cat.options then
        return nil
    end
    local level = UnitLevel("player")
    local best
    for _, opt in ipairs(cat.options) do
        if opt[2] <= level then
            best = opt
        end
    end
    return best or cat.options[1]
end

-- Category list to show, in guide order.
function TRM:VisibleCategories()
    local list = {}
    for _, cat in ipairs(TRM.Guide.BuffCategories) do
        if not cat.optional or self.db.showOptional or (self.buffState[cat.key] and self.buffState[cat.key].have) then
            list[#list + 1] = cat
        end
    end
    return list
end

function TRM:BuffTooltip(cat, owner)
    local s = self.buffState[cat.key]
    GameTooltip:SetOwner(owner, "ANCHOR_BOTTOMRIGHT")
    GameTooltip:AddLine(TRM.Translate(cat.label), 1, 0.82, 0)
    if s and #s.auras > 0 then
        for _, a in ipairs(s.auras) do
            local left = ""
            if a.expires and a.expires > 0 then
                left = "  " .. TRM.FormatTime(a.expires - GetTime())
            end
            GameTooltip:AddDoubleLine("|T" .. (a.icon or "") .. ":14|t " .. a.name, left, 0.3, 1, 0.4, 0.8, 0.8, 0.8)
            if a.text ~= "" then
                GameTooltip:AddLine("   " .. a.text, 0.75, 0.75, 0.75, true)
            end
        end
    elseif cat.passive then
        GameTooltip:AddLine(TRM.isTroll and L2("Active (racial passive)", "Ativo (passiva racial)") or L2("Not a Troll", "Você não é Troll"), 0.3, 1, 0.4)
    else
        GameTooltip:AddLine(L2("Missing", "Faltando"), 1, 0.3, 0.3)
        local best = self:BestOption(cat)
        if best then
            GameTooltip:AddDoubleLine(L2("Use: ", "Usar: ") .. best[1], TRM.Translate(best[3]), 1, 1, 1, 0.6, 1, 0.6)
        end
    end
    if cat.note then
        GameTooltip:AddLine(TRM.Translate(cat.note), 0.6, 0.6, 0.6, true)
    end
    GameTooltip:Show()
end
