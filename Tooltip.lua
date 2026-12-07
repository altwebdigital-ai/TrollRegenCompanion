-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...

-- Item tooltips and the bag alert.
--   - TRM.ItemUpgradeFor(link): how much an item beats what you wear (shared by
--     the tabs, Craft, quest sources and Spirit Watch).
--   - The tooltip post-call: pre-BiS rank, item level, vendor price, then the
--     add-on's own block (regen / upgrade, Tank / Regen, worth it, quest,
--     reputation, Spirit Watch deal) under one header added on first use.
--   - The bag alert: one chat line per new upgrade that reaches your bags.

local floor = math.floor

local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

local function Num(v)
    if TRM.IsNumber then return TRM.IsNumber(v) end
    return type(v) == "number"
end

-- a part is on unless its setting is exactly false
local function PartOn(key)
    return TRM.db[key] ~= false
end

local function PlayerLevel()
    local lv = UnitLevel("player")
    return Num(lv) and lv or 60
end

-------------------------------------------------------------------------------
-- Gear entries: link -> { item, pools }, or false for "not regen gear".
-- "Not ready" answers are never stored, so the item is asked again later.
-- The whole table is dropped every EVAL_LIMIT evaluations (cheap bound).
-------------------------------------------------------------------------------
local EVAL_LIMIT = 400
local evaluations = 0

local function Store()
    local t = TRM.tooltipCache
    if type(t) ~= "table" then
        t = {}
        TRM.tooltipCache = t
    end
    return t
end
Store()

-- -> entry | nil, "notready" | nil, "no"
local function EntryFor(link)
    local store = Store()
    local known = store[link]
    if known then return known end
    if known == false then return nil, "no" end
    if evaluations >= EVAL_LIMIT then
        wipe(store)
        evaluations = 0
    end
    evaluations = evaluations + 1
    local record, why = TRM.Scanner.EvaluateLink(link)
    if not record then
        if why == "notready" then return nil, "notready" end
        store[link] = false
        return nil, "no"
    end
    local item, pools = TRM:MakeItem(nil, record, link)
    if not item then
        if pools == "notready" then return nil, "notready" end
        store[link] = false
        return nil, "no"
    end
    local entry = { item = item, pools = pools or {} }
    store[link] = entry
    return entry
end

TRM.memCaches = TRM.memCaches or {}
TRM.memCaches["Tooltip items"] = {
    function() return TRM.tooltipCache end,
    function()
        wipe(Store())
        evaluations = 0
    end,
}

-- the snapshot of what is worn, filled when someone cleared it
local function Equipped()
    if not TRM.equippedCache then TRM.equippedCache = TRM:EquippedSpirit() end
    return TRM.equippedCache
end

-- Largest (score - worn baseline) over the entry's pools; the first pool wins
-- a tie. No pools: 0 and no pool.
local function BestGain(entry)
    local eq = Equipped() or {}
    local top, where
    for _, pool in ipairs(entry.pools) do
        local g = (entry.item.score or 0) - TRM.AH.Baseline(pool, eq)
        if top == nil or g > top then top, where = g, pool end
    end
    return top or 0, where
end

-- nil, or gain, item, pools. No level or type filter: callers choose.
function TRM.ItemUpgradeFor(link)
    local entry = EntryFor(link)
    if not entry then return nil end
    local gain = BestGain(entry)
    return gain, entry.item, entry.pools
end

-------------------------------------------------------------------------------
-- Slot words inside a sentence
-------------------------------------------------------------------------------
local SLOT_PT = {
    Head = "cabeça", Neck = "pescoço", Shoulder = "ombros", Back = "costas",
    Chest = "peito", Wrist = "pulsos", Hands = "mãos", Waist = "cintura",
    Legs = "pernas", Feet = "pés", Finger = "anéis", Trinket = "berloques",
    OneHand = "arma de uma mão", TwoHand = "arma de duas mãos",
    SecondaryHand = "mão secundária", Shield = "escudo", Ranged = "arma à distância",
}

local function SlotWord(pool)
    if not pool then return "" end
    if TRM.db and TRM.db.lang == "pt" and SLOT_PT[pool] then return SLOT_PT[pool] end
    for _, row in ipairs(TRM.AH.ROWS) do
        if row.pool == pool then return row.label:lower() end
    end
    return tostring(pool):lower()
end

-------------------------------------------------------------------------------
-- Tooltip lines
-------------------------------------------------------------------------------
local function IdOf(link)
    local id = link:match("item:(%d+)")
    return id and tonumber(id) or nil
end

-- hp/s that one point of Spirit gives in combat (model at 100 Spirit, 0 HP5)
local function CombatRatePerSpirit()
    local ok, m = pcall(TRM.Model, TRM, 100, 0)
    local r = ok and type(m) == "table" and m.hpsPerSpiritCombat
    return Num(r) and r or 0
end

-- Part A: lines straight under the game's (no header). Returns true if any.
local function AddPlainLines(tip, link, id)
    local added = false
    local TB = TRM.TankBis
    if id and TB and TB.GuideEntry and TB.RankName then
        local e = TB:GuideEntry(id)
        if e then
            local txt = L2("Pre-BiS rank: ", "Classificação pré-BiS: ") .. TB:RankName(e[2])
            if e[3] then txt = txt .. L2(" (offensive)", " (ofensiva)") end
            tip:AddLine(txt, 0.6, 0.6, 0.6)
            added = true
        end
    end
    local wantLevel = TRM.QoL and TRM.QoL.Get("itemLevel")
    local wantPrice = TRM.QoL and TRM.QoL.Get("vendorPrice")
    if not (wantLevel or wantPrice) then return added end
    local ok, _, _, _, iLevel, _, _, _, _, equipLoc, _, sellPrice = pcall(TRM.API.GetItemInfo, link)
    if not ok then return added end
    if wantLevel and Num(iLevel) and iLevel > 0 and type(equipLoc) == "string" and equipLoc ~= ""
        and equipLoc ~= "INVTYPE_NON_EQUIP_IGNORE" and equipLoc ~= "INVTYPE_NON_EQUIP" then
        tip:AddLine(string.format(L2("Item level %d", "Nível do item %d"), iLevel), 1, 0.82, 0)
        added = true
    end
    local atVendor = MerchantFrame and MerchantFrame:IsShown()
    if wantPrice and not atVendor and Num(sellPrice) and sellPrice > 0 then
        local txt = L2("Sell price: ", "Preço de venda: ") .. TRM.Money(sellPrice)
        local okO, owner = pcall(tip.GetOwner, tip)
        local okC, stack = pcall(function() return owner and owner.count end)
        if okO and okC and Num(stack) and stack > 1 then
            txt = txt .. string.format(L2("  (stack of %d: %s)", "  (pilha de %d: %s)"), stack, TRM.Money(sellPrice * stack))
        end
        tip:AddLine(txt, 1, 1, 1)
        added = true
    end
    return added
end

-- Regen and upgrade lines for a regen item of an allowed type.
local function AddRegenLines(tip, link, Head)
    local entry = EntryFor(link)
    if not entry or not TRM:ItemTypeAllowed(entry.item) then return end
    local it = entry.item
    local spi, hp5 = it.spi or 0, it.hp5 or 0
    Head()
    tip:AddLine(string.format(L2("Regen in combat: %.2f hp/s (Spirit %d, HP5 %d)", "Regeneração em combate: %.2f hp/s (Espírito %d, HP5 %d)"),
        spi * CombatRatePerSpirit() + hp5 / 5, spi, hp5), 0.8, 0.8, 0.8)
    local gain, pool = BestGain(entry)
    if gain > 0.05 then
        tip:AddLine(string.format(L2("Better than your %s: +%.0f score", "Melhor que o item de %s: +%.0f de pontuação"), SlotWord(pool), gain), 0.3, 1, 0.4)
    else
        tip:AddLine(string.format(L2("Not an upgrade: %.0f score against your current gear", "Não é melhoria: %.0f de pontuação contra o seu equipamento atual"), gain), 0.6, 0.6, 0.6)
    end
    if Num(it.level) and it.level > PlayerLevel() then
        tip:AddLine(string.format(L2("Needs level %s%d", "Requer nível %s%d"), it.estimated and "~" or "", it.level), 1, 0.4, 0.4)
    end
end

local function AddQuestLines(tip, id, Head)
    local Q = TRM.Quest
    if not (id and Q and Q:Available()) then return end
    local list = Q:ForItem(id)
    if not list or not list[1] then return end
    Head()
    local first = list[1]
    tip:AddLine(string.format(L2("Quest reward: %s", "Recompensa da missão: %s"), first.name or "?"), 1, 0.82, 0)
    local where = Q.Where and Q.Where(first)
    if where then tip:AddLine(L2("Zone: ", "Zona: ") .. where, 0.8, 0.8, 0.8, true) end
    local more = #list - 1
    if more == 1 then
        tip:AddLine(L2("+1 more quest rewards it", "+1 outra missão dá o item"), 0.6, 0.6, 0.6)
    elseif more > 1 then
        tip:AddLine(string.format(L2("+%d more quests reward it", "+%d outras missões dão o item"), more), 0.6, 0.6, 0.6)
    end
end

local function AddRepLines(tip, id, Head)
    local R = TRM.Rep
    if not (id and R and R:Available()) then return end
    local e = R:ForItem(id)
    if not e then return end
    local need, vendor, met = R.Lines(e)
    Head()
    if met then
        tip:AddLine(L2("Reputation: ", "Reputação: ") .. tostring(need), 0.5, 0.88, 0.6, true)
    else
        tip:AddLine(L2("Reputation: ", "Reputação: ") .. tostring(need), 1, 0.82, 0, true)
    end
    if vendor then tip:AddLine(L2("Sold by ", "Vendido por ") .. vendor, 0.8, 0.8, 0.8, true) end
end

local function AddDealLine(tip, link, Head)
    local deal = TRM:SWDeal(link)
    if not deal then return end
    local text, r, g, b = TRM:SWDealText(deal)
    Head()
    tip:AddLine(text, r, g, b, true)
end

local function OnItemTooltip(tip)
    if tip ~= GameTooltip and tip ~= ItemRefTooltip then return end
    if not (TRM.ready and TRM.db) then return end
    local ok, _, link = pcall(tip.GetItem, tip)
    if not ok or type(link) ~= "string" then return end
    if issecretvalue and issecretvalue(link) then return end
    local id = IdOf(link)

    local grew = AddPlainLines(tip, link, id)
    local headed = false
    local function Head()
        if headed then return end
        headed, grew = true, true
        tip:AddLine(" ")
        tip:AddLine("Troll Warrior Companion", 0.25, 0.88, 0.54)
    end

    if PartOn("tipUpgrade") then AddRegenLines(tip, link, Head) end
    if PartOn("tipSpecs") and TRM.SpecCompare then TRM.SpecCompare:AddLines(tip, link, Head) end
    if PartOn("tipSmart") and TRM.Smart then TRM.Smart:AddLines(tip, link, Head) end
    if PartOn("tipQuest") then
        AddQuestLines(tip, id, Head)
        AddRepLines(tip, id, Head)
    end
    if PartOn("tipAH") and TRM.SWDeal then AddDealLine(tip, link, Head) end

    if grew then tip:Show() end
end

-------------------------------------------------------------------------------
-- Bag alert: the first pass after login only learns what is already there;
-- later passes announce links never seen this session.
-------------------------------------------------------------------------------
local seenLinks = {}
local learned = false
local waiting = false

-- One link not met before: remember it (unless its item data isn't in yet)
-- and, once the first pass is done, call out a regen upgrade you can wear.
local function NoteBagLink(link, myLevel)
    local entry, why = EntryFor(link)
    if not entry then
        if why ~= "notready" then seenLinks[link] = true end
        return
    end
    seenLinks[link] = true
    local it = entry.item
    if not learned or (it.level or 0) > myLevel or not TRM:ItemTypeAllowed(it) then return end
    local gain, pool = BestGain(entry)
    if not (gain > 0.05) then return end
    TRM:Print(string.format(L2("%s in your bags is a regen upgrade: |cff3fe08a+%.0f score|r (%s)",
        "%s nas suas bolsas é uma melhoria de regeneração: |cff3fe08a+%.0f de pontuação|r (%s)"),
        link, gain, SlotWord(pool)))
end

-- Calls visit(link) for every item link in the backpack and the four bags;
-- false when this client has no container API to read them with.
local function EachBagLink(visit)
    local api = C_Container
    local slotCount = api and api.GetContainerNumSlots
    local linkAt = api and api.GetContainerItemLink
    if not (slotCount and linkAt) then return false end
    for bag = 0, 4 do
        local last = slotCount(bag) or 0
        for slot = 1, last do
            local link = linkAt(bag, slot)
            if type(link) == "string" then visit(link) end
        end
    end
    return true
end

local function LookAtBags()
    waiting = false
    if TRM.ready and TRM.db.chatAlert ~= false then
        local myLevel = PlayerLevel()
        local read = EachBagLink(function(link)
            if not seenLinks[link] then NoteBagLink(link, myLevel) end
        end)
        if not read then return end
    end
    learned = true
end

local function QueueBagLook(delay)
    if waiting then return end
    waiting = true
    C_Timer.After(delay, function() TRM:Safe("bag alert", LookAtBags) end)
end

-- Item tooltips get our lines through the client's tooltip data hooks (an
-- error inside our part never breaks the tooltip itself).
local function SafeItemLines(tip) pcall(OnItemTooltip, tip) end

local function HookItemTooltips()
    local kinds = Enum and Enum.TooltipDataType
    local itemKind = kinds and kinds.Item
    local proc = TooltipDataProcessor
    local addPostCall = proc and proc.AddTooltipPostCall
    if itemKind == nil or not addPostCall then return end
    addPostCall(itemKind, SafeItemLines)
end

function TRM:InitTooltip()
    HookItemTooltips()
    local bagWatch = CreateFrame("Frame")
    bagWatch:SetScript("OnEvent", function() QueueBagLook(1.5) end)
    bagWatch:RegisterEvent("BAG_UPDATE_DELAYED")
    QueueBagLook(5)
end

TRM.loadedFiles = TRM.loadedFiles or {}
TRM.loadedFiles["Tooltip.lua"] = true
