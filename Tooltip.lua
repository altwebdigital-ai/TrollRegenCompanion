-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...

-- Item tooltips and bag alerts (Options -> Troll Warrior Companion -> Display):
--  - regen line: the item's Spirit / HP5 as in-combat hp/s, and its score over
--    what you wear in that slot
--  - the lowest price from the last auction scan
--  - a chat line when a Spirit / HP5 upgrade lands in your bags

local cache = {}            -- link -> { item, pools } or false (not regen gear)
TRM.tooltipCache = cache
-- (2.5.7) bounded: every link hovered (each random suffix is its own link) kept
-- a full gear entry (~2 KB) for the whole session. Emptied past TIP_CACHE_MAX.
local TIP_CACHE_MAX, cacheCount = 400, 0
TRM.memCaches = TRM.memCaches or {}     -- (2.5.7) name -> { get, clear }: TRM:MemReport and Optimize now
TRM.memCaches["Tooltip items"] = { function() return cache end, function() wipe(cache) cacheCount = 0 end }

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
    if cacheCount >= TIP_CACHE_MAX then
        wipe(cache)
        cacheCount = 0
    end
    cacheCount = cacheCount + 1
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
    return BestGain(c), c.item, c.pools        -- (1.9.0) its slot pools too
end

local POOL_LABEL = {}
for _, row in ipairs(TRM.AH.ROWS) do POOL_LABEL[row.pool] = row.label end
local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end
-- slot names in Portuguese, written to sit inside a sentence ("seu/sua ...")
local POOL_PT = {
    Head = "cabeça", Neck = "pescoço", Shoulder = "ombros", Back = "costas", Chest = "peito", Wrist = "pulsos",
    Hands = "mãos", Waist = "cintura", Legs = "pernas", Feet = "pés", Finger = "anéis", Trinket = "berloques",
    OneHand = "arma de uma mão", TwoHand = "arma de duas mãos", SecondaryHand = "mão secundária", Shield = "escudo",
    Ranged = "arma à distância",
}
local function PoolName(pool)
    if TRM.db and TRM.db.lang == "pt" and POOL_PT[pool] then return POOL_PT[pool] end
    return (POOL_LABEL[pool] or pool or ""):lower()
end

local function AgoText(t)
    local sec = time() - t
    if sec < 3600 then return string.format(L2("%d min ago", "há %d min"), math.max(1, math.floor(sec / 60))) end
    if sec < 86400 then return string.format(L2("%d h ago", "há %d h"), math.floor(sec / 3600)) end
    return string.format(L2("%d days ago", "há %d dias"), math.floor(sec / 86400))
end

local function OnItemTooltip(tooltip)
    if tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip then return end
    if not TRM.ready or not TRM.db then return end
    local ok, _, link = pcall(tooltip.GetItem, tooltip)
    if not ok or type(link) ~= "string" or (issecretvalue and issecretvalue(link)) then return end
    -- (QoL) item level and vendor sell price, right under the game's lines
    local added = false
    -- (2.4.2) the item's rank on the Protection Warrior pre-raid list
    -- ((2.5.7) one dim line, no site or person named: user rule)
    local TB = TRM.TankBis
    local gid = TB and TB.GuideEntry and tonumber(link:match("item:(%d+)"))
    local ge = gid and TB:GuideEntry(gid)
    if ge and TB.RankName then
        tooltip:AddLine(L2("Pre-BiS rank: ", "Classificação pré-BiS: ") .. TB:RankName(ge[2])
            .. (ge[3] and L2(" (offensive)", " (ofensiva)") or ""), 0.6, 0.6, 0.6)
        added = true
    end
    local Q = TRM.QoL
    if Q and (Q.Get("itemLevel") or Q.Get("vendorPrice")) then
        local get = TRM.API.GetItemInfo
        local okI, name, _, _, ilvl, _, _, _, _, equipLoc, _, price = pcall(get, link)
        if okI and name then
            if Q.Get("itemLevel") and TRM.IsNumber(ilvl) and ilvl > 0 and type(equipLoc) == "string" and equipLoc ~= "" and equipLoc ~= "INVTYPE_NON_EQUIP_IGNORE" then
                tooltip:AddLine(string.format(L2("Item level %d", "Nível do item %d"), ilvl), 1, 0.82, 0)
                added = true
            end
            -- the game shows its own price while a vendor is open
            local atVendor = MerchantFrame and MerchantFrame.IsShown and MerchantFrame:IsShown()
            if Q.Get("vendorPrice") and not atVendor and TRM.IsNumber(price) and price > 0 then
                local count = 1
                local okO, owner = pcall(tooltip.GetOwner, tooltip)
                if okO and type(owner) == "table" and TRM.IsNumber(owner.count) and owner.count > 1 then
                    count = owner.count
                end
                local text = L2("Sell price: ", "Preço de venda: ") .. TRM.Money(price)
                if count > 1 then
                    text = text .. string.format(L2("  (stack of %d: %s)", "  (pilha de %d: %s)"), count, TRM.Money(price * count))
                end
                tooltip:AddLine(text, 1, 1, 1)
                added = true
            end
        end
    end

    local header = false
    local function Head()
        if not header then
            header = true
            tooltip:AddLine(" ")
            tooltip:AddLine("Troll Warrior Companion", 0.25, 0.88, 0.54)
        end
    end

    if TRM.db.tipUpgrade ~= false then
        local c = ItemFor(link)
        if c and TRM:ItemTypeAllowed(c.item) then
            local it = c.item
            local m = TRM:Model(100, 0)
            local hps = it.spi * m.hpsPerSpiritCombat + it.hp5 / 5
            Head()
            tooltip:AddLine(string.format(L2("%d Spirit, %d HP5  =  %.2f hp/s in combat", "%d de Espírito, %d de HP5  =  %.2f hp/s em combate"), it.spi, it.hp5, hps), 0.8, 0.8, 0.8)
            local gain, pool = BestGain(c)
            local where = PoolName(pool)
            if gain > 0.05 then
                tooltip:AddLine(string.format(L2("Upgrade: +%.0f score over your %s", "Melhoria: +%.0f de pontuação sobre o item de %s"), gain, where), 0.3, 1, 0.4)
            else
                tooltip:AddLine(string.format(L2("No upgrade (%.0f score vs what you wear)", "Não é melhoria (%.0f de pontuação contra o que você usa)"), gain), 0.6, 0.6, 0.6)
            end
            if it.level > UnitLevel("player") then
                tooltip:AddLine(string.format(L2("Wearable at level %s%d", "Pode usar no nível %s%d"), it.estimated and "~" or "", it.level), 1, 0.4, 0.4)
            end
        end
    end

    -- vs what you wear: Tank / Regen, and the armor type
    if TRM.db.tipSpecs ~= false and TRM.SpecCompare then
        TRM.SpecCompare:AddLines(tooltip, link, Head)
    end

    -- worth it? Spirit vs armor vs set bonuses, in hp/s from your own fights
    if TRM.db.tipSmart ~= false and TRM.Smart then
        TRM.Smart:AddLines(tooltip, link, Head)
    end

    -- quest reward: which quest and its zone ((2.2.0) TRC's item database;
    -- it has no quest levels, givers or chains, so those lines are gone)
    if TRM.db.tipQuest ~= false and TRM.Quest and TRM.Quest:Available() then
        local id = tonumber(link:match("item:(%d+)"))
        local quests = id and TRM.Quest:ForItem(id) or {}
        local e = quests[1]
        if e then
            Head()
            tooltip:AddLine(string.format(L2("Quest reward: %s", "Recompensa da missão: %s"), e.name), 1, 0.82, 0)
            local where = TRM.Quest.Where(e)
            if where then tooltip:AddLine(L2("Zone: ", "Zona: ") .. where, 0.8, 0.8, 0.8, true) end
            if #quests > 1 then
                tooltip:AddLine((#quests > 2 and string.format(L2("+%d more quests reward it", "+%d outras missões dão o item"), #quests - 1)
                    or L2("+1 more quest rewards it", "+1 outra missão dá o item")), 0.6, 0.6, 0.6)
            end
        end
    end
    -- (1.8.9) a reputation reward: the standing it needs, yours, and the vendor
    if TRM.db.tipQuest ~= false and TRM.Rep and TRM.Rep:Available() then
        local id = tonumber(link:match("item:(%d+)"))
        local r = id and TRM.Rep:ForItem(id)
        if r then
            Head()
            local need, at, ok = TRM.Rep.Lines(r)
            tooltip:AddLine(L2("Reputation: ", "Reputação: ") .. need, ok and 0.5 or 1, ok and 0.88 or 0.82, ok and 0.6 or 0, true)
            if at then tooltip:AddLine(L2("Sold by ", "Vendido por ") .. at, 0.8, 0.8, 0.8, true) end
        end
    end

    -- (1.8.8) for sale now, from Spirit Watch (only when it has a current deal)
    if TRM.db.tipAH ~= false and TRM.SWDeal then
        local d = TRM:SWDeal(link)
        if d then
            Head()
            local text, r, g, b = TRM:SWDealText(d)
            tooltip:AddLine(text, r, g, b, true)
        end
    end
    if header or added then tooltip:Show() end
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
                            TRM:Print(string.format(L2("regen upgrade in your bags: %s  |cff3fe08a+%.0f score|r (%s)",
                                "melhoria de regeneração nas suas bolsas: %s  |cff3fe08a+%.0f de pontuação|r (%s)"),
                                link, gain, PoolName(pool)))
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
