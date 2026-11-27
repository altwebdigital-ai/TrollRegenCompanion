-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...

-- Item tooltips and bag alerts (Options -> Troll Regen Companion -> Display):
--  - regen line: the item's Spirit / HP5 as in-combat hp/s, and its score over
--    what you wear in that slot
--  - the lowest price from the last auction scan
--  - a chat line when a Spirit / HP5 upgrade lands in your bags

local cache = {}            -- link -> { item, pools } or false (not regen gear)
TRM.tooltipCache = cache

local function Equipped()
    if not TRM.equippedCache then
        TRM.equippedCache = TRM:EquippedSpirit()
    end
    return TRM.equippedCache
end

-- Gear entry for an item link, or false when it isn't warrior Spirit / HP5 gear.
local function ItemFor(link)
    local c = cache[link]
    if c ~= nil then return c end
    local record, why = TRM.Scanner.EvaluateLink(link)
    if not record then
        if why ~= "notready" then cache[link] = false end
        return false
    end
    local item, pools = TRM:MakeItem(nil, record, link)
    if not item then
        if pools ~= "notready" then cache[link] = false end
        return false
    end
    c = { item = item, pools = pools }
    cache[link] = c
    return c
end

-- Biggest gain over what you wear among the item's slots.
local function BestGain(c)
    local eq = Equipped()
    local best, bestPool
    for _, pool in ipairs(c.pools) do
        local gain = c.item.score - TRM.AH.Baseline(pool, eq)
        if not best or gain > best then best, bestPool = gain, pool end
    end
    return best or 0, bestPool
end
TRM.ItemUpgradeFor = function(link)
    local c = ItemFor(link)
    if not c then return nil end
    return BestGain(c), c.item
end

local POOL_LABEL = {}
for _, row in ipairs(TRM.AH.ROWS) do POOL_LABEL[row.pool] = row.label end

local function AgoText(t)
    local sec = time() - t
    if sec < 3600 then return math.max(1, math.floor(sec / 60)) .. " min ago" end
    if sec < 86400 then return math.floor(sec / 3600) .. " h ago" end
    return math.floor(sec / 86400) .. " days ago"
end

local function OnItemTooltip(tooltip)
    if tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip then return end
    if not TRM.ready or not TRM.db then return end
    local ok, _, link = pcall(tooltip.GetItem, tooltip)
    if not ok or type(link) ~= "string" or (issecretvalue and issecretvalue(link)) then return end
    local header = false
    local function Head()
        if not header then
            header = true
            tooltip:AddLine(" ")
            tooltip:AddLine("Troll Regen Companion", 0.25, 0.88, 0.54)
        end
    end

    if TRM.db.tipUpgrade ~= false then
        local c = ItemFor(link)
        if c and TRM:ItemTypeAllowed(c.item) then
            local it = c.item
            local m = TRM:Model(100, 0)
            local hps = it.spi * m.hpsPerSpiritCombat + it.hp5 / 5
            Head()
            tooltip:AddLine(string.format("%d Spirit, %d HP5  =  %.2f hp/s in combat", it.spi, it.hp5, hps), 0.8, 0.8, 0.8)
            local gain, pool = BestGain(c)
            local where = POOL_LABEL[pool] or pool or ""
            if gain > 0.05 then
                tooltip:AddLine(string.format("Upgrade: +%.0f score over your %s", gain, where:lower()), 0.3, 1, 0.4)
            else
                tooltip:AddLine(string.format("No upgrade (%.0f score vs what you wear)", gain), 0.6, 0.6, 0.6)
            end
            if it.level > UnitLevel("player") then
                tooltip:AddLine(string.format("Wearable at level %s%d", it.estimated and "~" or "", it.level), 1, 0.4, 0.4)
            end
        end
    end

    -- vs what you wear: Regen / Fury / Protection, and the armor type
    if TRM.db.tipSpecs ~= false and TRM.SpecCompare then
        TRM.SpecCompare:AddLines(tooltip, link, Head)
    end

    -- worth it? Spirit vs armor vs set bonuses, in hp/s from your own fights
    if TRM.db.tipSmart ~= false and TRM.Smart then
        TRM.Smart:AddLines(tooltip, link, Head)
    end

    if TRM.db.tipPrice ~= false and TRM.AH then
        local price, when, usual = TRM.AH:PriceFor(link)
        if price then
            Head()
            local deal = ""
            if usual and usual > 0 and price < usual then
                deal = string.format("  |cffffd100(%d%% under usual)|r", math.floor((1 - price / usual) * 100 + 0.5))
            end
            tooltip:AddDoubleLine("Lowest AH price" .. deal, TRM.Money(price) .. "  |cff888888" .. AgoText(when) .. "|r",
                1, 0.82, 0, 1, 1, 1)
        end
    end
    -- quest reward: which quest, who starts it and where (from Questie's database)
    if TRM.db.tipQuest ~= false and TRM.Quest and TRM.Quest:Available() then
        local id = tonumber(link:match("item:(%d+)"))
        local quests = id and TRM.Quest:ForItem(id) or {}
        local e = quests[1]
        if e then
            Head()
            tooltip:AddLine(string.format("Quest reward: %s%s", e.name, e.level and (" (lvl " .. e.level .. ")") or ""), 1, 0.82, 0)
            if e.starter then
                tooltip:AddLine("Starts: " .. e.starter .. (TRM.Quest.Where(e) and (", " .. TRM.Quest.Where(e)) or ""), 0.8, 0.8, 0.8, true)
            end
            if #quests > 1 then
                tooltip:AddLine(string.format("+%d more quest%s reward it", #quests - 1, #quests > 2 and "s" or ""), 0.6, 0.6, 0.6)
            end
        end
    end
    if header then tooltip:Show() end
end

-------------------------------------------------------------------------------
-- Bag alert: one chat line per new upgrade. What's already in your bags at
-- login is noted silently.
-------------------------------------------------------------------------------
local seen, seeded, timer = {}, false, nil

local function CheckBags()
    timer = nil
    if not TRM.ready or TRM.db.chatAlert == false then
        seeded = true
        return
    end
    local C = C_Container
    if not (C and C.GetContainerNumSlots and C.GetContainerItemLink) then return end
    local level = UnitLevel("player")
    for bag = 0, 4 do
        for slot = 1, (C.GetContainerNumSlots(bag) or 0) do
            local link = C.GetContainerItemLink(bag, slot)
            if link and not seen[link] then
                local c = ItemFor(link)
                if c then
                    seen[link] = true
                    if seeded and c.item.level <= level and TRM:ItemTypeAllowed(c.item) then
                        local gain, pool = BestGain(c)
                        if gain > 0.05 then
                            TRM:Print(string.format("regen upgrade in your bags: %s  |cff3fe08a+%.0f score|r (%s)",
                                link, gain, (POOL_LABEL[pool] or pool or ""):lower()))
                        end
                    end
                elseif c == false and cache[link] == false then
                    seen[link] = true
                end
            end
        end
    end
    seeded = true
end

function TRM:InitTooltip()
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip)
            pcall(OnItemTooltip, tooltip)
        end)
    end
    local f = CreateFrame("Frame")
    f:RegisterEvent("BAG_UPDATE_DELAYED")
    f:SetScript("OnEvent", function()
        if timer then return end
        timer = true
        C_Timer.After(1.5, function() TRM:Safe("bag alert", CheckBags) end)
    end)
    C_Timer.After(5, function() TRM:Safe("bag alert", CheckBags) end)
end

TRM.loadedFiles = TRM.loadedFiles or {}
TRM.loadedFiles["Tooltip.lua"] = true
