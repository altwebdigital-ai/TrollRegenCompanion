-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...

-------------------------------------------------------------------------------
-- Buff tracker
--
-- Sorts the player's helpful auras into the guide's buff categories
-- (TRM.Guide.BuffCategories) and publishes TRM.buffState:
--   [category key] = { cat = <category>, auras = { <aura>, ... }, have = bool }
--   <aura> = { name, icon, duration, expires, spellId, text, index }
-- Auras are only read out of combat (the client hides them in a fight); the
-- last reading stays in place until something marks the tracker stale again.
-------------------------------------------------------------------------------

local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

local function Tr(text)
    if TRM.Translate and text then return TRM.Translate(text) end
    return text
end

-- Aura names the game gives in English (see the edge notes in docs/spec/buffs.md).
local FOOD_AURA = "Well Fed"
local CAMP_AURA = "Camp Benefits"
local CAMP_WORD = "Campsite"            -- stored (English) when a camp line has no "Label:" part

local stale = true                      -- something changed since the last reading

TRM.buffState = TRM.buffState or {}

-- A value we may compare and search: nil when missing or protected by the client.
local function Usable(v)
    if v == nil then return nil end
    if issecretvalue then
        local ok, hidden = pcall(issecretvalue, v)
        if not ok or hidden then return nil end
    end
    return v
end

local function Categories()
    return (TRM.Guide and TRM.Guide.BuffCategories) or {}
end

-------------------------------------------------------------------------------
-- Tooltip body of one aura: the tooltip's left lines after the title
-------------------------------------------------------------------------------
local function JoinLines(collect)
    local parts = {}
    collect(function(t)
        t = Usable(t)
        if type(t) == "string" and t ~= "" then parts[#parts + 1] = t end
    end)
    return table.concat(parts, "\n")
end

-- Old-client path: a hidden tooltip of our own, made the first time it is needed.
local HIDDEN_TIP = "TrollRegenCompanionBuffTip"
local hiddenTip

local function BodyFromHiddenTip(slot)
    if not hiddenTip then
        hiddenTip = CreateFrame("GameTooltip", HIDDEN_TIP, UIParent, "GameTooltipTemplate")
    end
    hiddenTip:SetOwner(WorldFrame, "ANCHOR_NONE")
    hiddenTip:ClearLines()
    hiddenTip:SetUnitBuff("player", slot)
    return JoinLines(function(add)
        for row = 2, hiddenTip:NumLines() or 0 do
            local region = _G[HIDDEN_TIP .. "TextLeft" .. row]
            if region then add(region:GetText()) end
        end
    end)
end

local function AuraBody(slot, instanceID)
    local info = C_TooltipInfo
    local reader, key
    if info then
        if instanceID ~= nil and info.GetUnitBuffByAuraInstanceID then
            reader, key = info.GetUnitBuffByAuraInstanceID, instanceID
        elseif info.GetUnitBuff then
            reader, key = info.GetUnitBuff, slot
        end
    end
    if reader then
        local ok, data = pcall(reader, "player", key)
        if ok then
            local rows = type(data) == "table" and data.lines
            if type(rows) ~= "table" then return "" end
            return JoinLines(function(add)
                for row = 2, #rows do
                    if rows[row] then add(rows[row].leftText) end
                end
            end)
        end
    end
    local ok, body = pcall(BodyFromHiddenTip, slot)
    return (ok and type(body) == "string") and body or ""
end

-------------------------------------------------------------------------------
-- Matching
-------------------------------------------------------------------------------
-- Does this category take the aura? Spell ID, exact name, food text, tooltip text.
local function Claims(cat, aura)
    local id, name, body = aura.spellId, aura.name, aura.text
    if id ~= nil and cat.ids and cat.ids[id] then return true end
    if name ~= nil and cat.names and cat.names[name] then return true end
    if cat.foodText and name == FOOD_AURA and body:find(cat.foodText) then return true end
    if cat.text and body:find(cat.text) then return true end
    return false
end

-- First category (guide order) whose camp words, then camp patterns, fit one lower-case line.
local function CampOwner(cats, low)
    for _, cat in ipairs(cats) do
        for _, word in ipairs(cat.camp or {}) do
            if low:find(word, 1, true) then return cat end
        end
        for _, pattern in ipairs(cat.campText or {}) do
            if low:find(pattern) then return cat end
        end
    end
    return nil
end

local function IsCampAura(aura)
    if aura.name == CAMP_AURA then return true end
    return aura.text:lower():find("camp benefits", 1, true) ~= nil
end

-- One Camp Benefits aura lights several categories: one per tooltip line.
local function SpreadCamp(cats, board, aura)
    for line in aura.text:gmatch("[^\n]+") do
        local owner = CampOwner(cats, line:lower())
        if owner and board[owner.key] then
            local label = line:match("^%s*([^:]-)%s*:")
            if not label or label == "" then label = CAMP_WORD end
            local list = board[owner.key].auras
            list[#list + 1] = {
                name = CAMP_WORD .. ": " .. label,       -- English; shown through TRM.BuffAuraName
                camp = label,
                icon = aura.icon, duration = aura.duration, expires = aura.expires,
                spellId = aura.spellId, index = aura.index,
                text = line,
            }
        end
    end
end

local function Place(cats, board, aura)
    if IsCampAura(aura) then
        SpreadCamp(cats, board, aura)
        return
    end
    for _, cat in ipairs(cats) do
        if not cat.catchAll and board[cat.key] and Claims(cat, aura) then
            local list = board[cat.key].auras
            list[#list + 1] = aura
            return
        end
    end
    -- nobody took it: every catch-all that fits shares it
    for _, cat in ipairs(cats) do
        if cat.catchAll and board[cat.key] and Claims(cat, aura) then
            local list = board[cat.key].auras
            list[#list + 1] = aura
        end
    end
end

-------------------------------------------------------------------------------
-- Public
-------------------------------------------------------------------------------
function TRM:MarkBuffsDirty()
    stale = true
    TRM.buffHP5Dirty = true
end

function TRM:ScanBuffs()
    if not stale or not (TRM.CanReadAuras and TRM.CanReadAuras()) then
        return self.buffState
    end
    stale = false       -- before reading: a listener asking again gets this result

    local cats = Categories()
    local board = {}
    for _, cat in ipairs(cats) do
        if cat.key then board[cat.key] = { cat = cat, auras = {}, have = false } end
    end

    if TRM.GetBuff then
        for slot = 1, 40 do
            local name, icon, duration, expires, spellId, instanceID = TRM.GetBuff(slot)
            if name == nil then break end
            local aura = {
                name = Usable(name),
                icon = icon,
                duration = Usable(duration) or 0,
                expires = Usable(expires) or 0,
                spellId = Usable(spellId),
                text = AuraBody(slot, instanceID),
                index = slot,
            }
            Place(cats, board, aura)
        end
    end

    local troll = TRM.isTroll and true or false
    for _, entry in pairs(board) do
        entry.have = (#entry.auras > 0) or (entry.cat.passive and troll) or false
    end

    self.buffState = board
    if self.OnBuffsChanged then self:OnBuffsChanged() end
    return board
end

-- The option to suggest: the last one in list order the player's level allows,
-- or the first one when none does. The lists are a preference order, not a level order.
function TRM:BestOption(cat)
    local choices = cat and cat.options
    if not choices or not choices[1] then return nil end
    local level = UnitLevel("player") or 1
    local pick
    for _, opt in ipairs(choices) do
        if (opt[2] or 0) <= level then pick = opt end
    end
    return pick or choices[1]
end

function TRM:VisibleCategories()
    local shown = {}
    local extras = TRM.db and TRM.db.showOptional
    local state = self.buffState or {}
    for _, cat in ipairs(Categories()) do
        local entry = cat.key and state[cat.key]
        if not cat.optional or extras or (entry and entry.have) then
            shown[#shown + 1] = cat
        end
    end
    return shown
end

-- Name to show for an aura; camp lines get their prefix in the current language.
function TRM.BuffAuraName(aura)
    if not aura then return "" end
    if aura.camp then
        local label = (aura.camp == CAMP_WORD) and L2("Campsite", "Acampamento") or aura.camp
        return L2("Campsite: ", "Acampamento: ") .. label
    end
    return aura.name or "?"
end

function TRM:BuffTooltip(cat, owner)
    if not cat then return end
    local tip = GameTooltip
    tip:SetOwner(owner, "ANCHOR_BOTTOMRIGHT")
    tip:AddLine(Tr(cat.label), 1, 0.82, 0)

    local state = self.buffState or {}
    local entry = cat.key and state[cat.key]
    local found = entry and entry.auras or {}
    if #found > 0 then
        local now = GetTime()
        for _, aura in ipairs(found) do
            local mark = aura.icon and ("|T" .. tostring(aura.icon) .. ":14|t ") or ""
            local left = (aura.expires and aura.expires > 0) and ("  " .. TRM.FormatTime(aura.expires - now)) or ""
            tip:AddDoubleLine(mark .. TRM.BuffAuraName(aura), left, 0.3, 1, 0.4, 0.8, 0.8, 0.8)
            if aura.text and aura.text ~= "" then
                tip:AddLine("   " .. aura.text, 0.75, 0.75, 0.75, true)
            end
        end
    elseif cat.passive then
        if TRM.isTroll then
            tip:AddLine(L2("On: Troll racial, always active", "Ligado: racial de Troll, sempre ativo"), 0.3, 1, 0.4)
        else
            tip:AddLine(L2("Troll racial only (this character isn't a Troll)", "Só para Troll (este personagem não é Troll)"), 0.7, 0.7, 0.7)
        end
    else
        tip:AddLine(L2("Not on you", "Você não tem"), 1, 0.3, 0.3)
        local best = self:BestOption(cat)
        if best then
            tip:AddDoubleLine(L2("Best for your level: ", "Melhor para o seu nível: ") .. tostring(best[1]),
                Tr(best[3] or ""), 1, 1, 1, 0.6, 1, 0.6)
        end
    end

    if cat.note then
        tip:AddLine(Tr(cat.note), 0.6, 0.6, 0.6, true)
    end
    tip:Show()
end
