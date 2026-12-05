-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

-------------------------------------------------------------------------------
-- Quality of life, TRC's own code (it reads no other add-on):
--   vendor   auto repair, auto sell grey items (Shift skips both)
--   loot     quick autoloot, items looted / money / XP for the Farm session
--   gear     durability warning
--   quests   auto accept and turn in (Shift skips), "best to sell" reward mark
--   bags     free slots, a warning at 0 free and an offer (Yes / No) to
--            delete the cheapest grey item
--   screen   coordinates under the minimap, red error spam hidden in combat
-- Settings: TRM.db.qol (Options -> Troll Warrior Companion -> Quality of life).
-- Nothing here calls a protected function; vendor actions and deleting are
-- skipped while InCombatLockdown() (LootSlot is not protected).
-------------------------------------------------------------------------------

local QoL = {}
TRM.QoL = QoL

local DEFAULTS = {
    repair = true, sellJunk = true, quickLoot = true, durability = true, durabilityPct = 20,
    autoQuest = true, vendorPrice = true, itemLevel = true, questSellMark = true, bagWarn = true,
    coords = true, hideErrors = false, swapDiff = true,
}
QoL.DEFAULTS = DEFAULTS

local FEED_MAX = 10          -- items kept in the session's loot feed (newest first)
local COORD_EVERY = 0.25     -- coordinates: at most 4 updates a second
local POOR = (Enum and Enum.ItemQuality and Enum.ItemQuality.Poor) or 0
local SLOT_ITEM = (Enum and Enum.LootSlotType and Enum.LootSlotType.Item) or 1

function QoL.Get(key)
    local q = TRM.db and TRM.db.qol
    local v = q and q[key]
    if v == nil then return DEFAULTS[key] end
    return v
end

local function Fill()
    if not TRM.db then return end
    if type(TRM.db.qol) ~= "table" then TRM.db.qol = {} end
    for k, v in pairs(DEFAULTS) do
        if TRM.db.qol[k] == nil then TRM.db.qol[k] = v end
    end
end

local function Num(v)
    if TRM.IsNumber and TRM.IsNumber(v) then return v end
    return nil
end

local function Str(v)
    if type(v) ~= "string" or (issecretvalue and issecretvalue(v)) then return nil end
    return v
end

local function InCombat()
    return InCombatLockdown and InCombatLockdown() and true or false
end

local function Shift()
    return IsShiftKeyDown and IsShiftKeyDown() and true or false
end

local function Money(copper)
    if TRM.Money then return TRM.Money(copper) end
    return tostring(math.floor(copper or 0)) .. "c"
end

-- vendor sell price of one item (GetItemInfo field 11), nil while uncached
local function SellPrice(item)
    local get = TRM.API and TRM.API.GetItemInfo
    if not get or not item then return nil end
    local ok, name, _, _, _, _, _, _, _, _, _, price = pcall(get, item)
    if not ok or not name then return nil end
    return Num(price) or 0
end
QoL.SellPrice = SellPrice

-------------------------------------------------------------------------------
-- Bags (C_Container when the client has it, else the old globals)
-------------------------------------------------------------------------------
local CT = C_Container
local LAST_BAG = NUM_BAG_SLOTS or 4

local function NumSlots(bag)
    local ok, n
    if CT and CT.GetContainerNumSlots then
        ok, n = pcall(CT.GetContainerNumSlots, bag)
    elseif GetContainerNumSlots then
        ok, n = pcall(GetContainerNumSlots, bag)
    end
    return (ok and Num(n)) or 0
end

-- link, count, quality, locked, itemID, noValue
local function SlotInfo(bag, slot)
    if CT and CT.GetContainerItemInfo then
        local ok, info = pcall(CT.GetContainerItemInfo, bag, slot)
        if not ok or type(info) ~= "table" then return nil end
        return Str(info.hyperlink), Num(info.stackCount) or 1, Num(info.quality), info.isLocked, Num(info.itemID), info.hasNoValue
    end
    if GetContainerItemInfo then
        local ok, _, count, locked, quality, _, _, link, _, noValue, id = pcall(GetContainerItemInfo, bag, slot)
        if not ok then return nil end
        return Str(link), Num(count) or 1, Num(quality), locked, Num(id), noValue
    end
    return nil
end

local function UseSlot(bag, slot)
    if CT and CT.UseContainerItem then
        CT.UseContainerItem(bag, slot)
    elseif UseContainerItem then
        UseContainerItem(bag, slot)
    end
end

local function PickupSlot(bag, slot)
    if CT and CT.PickupContainerItem then
        CT.PickupContainerItem(bag, slot)
    elseif PickupContainerItem then
        PickupContainerItem(bag, slot)
    end
end

-- free slots in the bags that take any item (quivers, soul and ammo bags left out)
function QoL:FreeSlots()
    local free = 0
    for bag = 0, LAST_BAG do
        local ok, n, kind
        if CT and CT.GetContainerNumFreeSlots then
            ok, n, kind = pcall(CT.GetContainerNumFreeSlots, bag)
        elseif GetContainerNumFreeSlots then
            ok, n, kind = pcall(GetContainerNumFreeSlots, bag)
        end
        n = ok and Num(n)
        if n and (kind == nil or kind == 0) then free = free + n end
    end
    return free
end

-- quality of a bag item: the container's, else GetItemInfo's
local function Quality(q, link)
    if q and q >= 0 then return q end
    local get = TRM.API and TRM.API.GetItemInfo
    if get and link then
        local ok, _, _, iq = pcall(get, link)
        if ok then return Num(iq) end
    end
    return nil
end

-- every grey item with a vendor price: { bag, slot, link, id, count, value }
local function GreyItems()
    local out = {}
    for bag = 0, LAST_BAG do
        for slot = 1, NumSlots(bag) do
            local link, count, quality, locked, id, noValue = SlotInfo(bag, slot)
            if link and not locked and not noValue and Quality(quality, link) == POOR then
                local price = SellPrice(link)
                if price then
                    out[#out + 1] = { bag = bag, slot = slot, link = link, id = id, count = count or 1, value = price * (count or 1) }
                end
            end
        end
    end
    return out
end

-------------------------------------------------------------------------------
-- 1, 2. Vendor: sell grey items, then repair (Shift skips both)
-------------------------------------------------------------------------------
local merchantOpen = false

local function SellJunk()
    local list = GreyItems()
    local n, total = 0, 0
    for _, e in ipairs(list) do
        if e.value > 0 then
            UseSlot(e.bag, e.slot)
            n = n + e.count
            total = total + e.value
        end
    end
    if n > 0 then
        TRM:Print(string.format(L2("sold %d grey item(s) for %s.", "vendeu %d item(ns) cinza por %s."), n, Money(total)))
    end
end

local function Repair(retry)
    if not (CanMerchantRepair and CanMerchantRepair()) or not GetRepairAllCost then return end
    local ok, cost, can = pcall(GetRepairAllCost)
    cost = ok and Num(cost)
    if not cost or cost <= 0 or not can then return end
    if (Num(GetMoney()) or 0) >= cost then
        RepairAllItems()
        TRM:Print(string.format(L2("repaired everything for %s.", "reparou tudo por %s."), Money(cost)))
    elseif not retry and C_Timer and C_Timer.After then
        -- the grey items just sold pay out a moment later: one more try
        C_Timer.After(1, function()
            if merchantOpen and not InCombat() then TRM:Safe("auto repair", Repair, true) end
        end)
    else
        TRM:Print(string.format(L2("not enough money to repair (%s).", "dinheiro insuficiente para reparar (%s)."), Money(cost)))
    end
end

local function OnMerchant()
    if Shift() or InCombat() then return end
    if QoL.Get("sellJunk") then TRM:Safe("sell junk", SellJunk) end
    if QoL.Get("repair") then TRM:Safe("auto repair", Repair) end
end

-------------------------------------------------------------------------------
-- Farm session numbers: money, XP, items looted (TRM.char.farmSession, kept
-- by the Farm tab: running = start and no stop)
-------------------------------------------------------------------------------
local function Running()
    local s = TRM.char and TRM.char.farmSession
    if s and s.start and not s.stop then return s end
    return nil
end

local track = { money = nil, xp = nil, xpMax = nil, loginXP = 0, loginAt = nil }

local function NoteMoney()
    local now = GetMoney and Num(GetMoney())
    if not now then return end
    local before = track.money
    track.money = now
    if not before or merchantOpen then return end      -- vendor sells and repairs left out
    local s = Running()
    if s then s.money = (s.money or 0) + (now - before) end
end

-- XP gained since the last PLAYER_XP_UPDATE. A level reached shows as the XP
-- going down or the level's XP size changing (UnitLevel can lag behind).
local function NoteXP()
    local cur, max = Num(UnitXP("player")), Num(UnitXPMax("player"))
    if not (cur and max) then return end
    if track.xp and track.xpMax then
        local gain
        if cur < track.xp or max ~= track.xpMax then
            gain = math.max(0, track.xpMax - track.xp) + cur     -- a level was reached
        else
            gain = cur - track.xp
        end
        if gain > 0 then
            track.loginXP = track.loginXP + gain
            local s = Running()
            if s then s.xp = (s.xp or 0) + gain end
        end
    end
    track.xp, track.xpMax = cur, max
end

-- money, xp, items looted, seconds of the session (running or the last one)
function QoL:SessionStats(s)
    s = s or (TRM.char and TRM.char.farmSession)
    if not (s and s.start) then return nil end
    local elapsed = math.max(0, (s.stop or time()) - s.start)
    return s.money or 0, s.xp or 0, s.loot or 0, elapsed
end

-- the session's loot feed, newest first: { link, n }
function QoL:LootFeed(s)
    s = s or (TRM.char and TRM.char.farmSession)
    return (s and s.feed) or {}
end

-- XP per hour: the Farm session while it runs (after a minute), else since
-- login. Returns perHour, label (nil when there is nothing to say yet).
function QoL:XPRate()
    local s = Running()
    if s then
        local _, xp, _, elapsed = self:SessionStats(s)
        if elapsed >= 60 and xp > 0 then
            return xp * 3600 / elapsed, L2("Farm session", "sessão de farm")
        end
    end
    if track.loginAt then
        local elapsed = GetTime() - track.loginAt
        if elapsed >= 60 and track.loginXP > 0 then
            return track.loginXP * 3600 / elapsed, L2("since login", "desde o login")
        end
    end
    return nil
end

-------------------------------------------------------------------------------
-- 3. Quick autoloot, and the items looted for the session
-------------------------------------------------------------------------------
local lootSlots = {}       -- [slot] = { link, n } of the open loot window
local lootDone = false

local function SlotIsItem(i)
    if GetLootSlotType then
        local ok, t = pcall(GetLootSlotType, i)
        if ok and Num(t) then return t == SLOT_ITEM end
    end
    return Str(GetLootSlotLink and GetLootSlotLink(i)) ~= nil
end

local function SnapshotLoot()
    wipe(lootSlots)
    local n = Num(GetNumLootItems and GetNumLootItems()) or 0
    for i = 1, n do
        if SlotIsItem(i) then
            local ok, _, _, qty = pcall(GetLootSlotInfo, i)
            local okL, link = pcall(GetLootSlotLink, i)
            lootSlots[i] = { link = okL and Str(link) or nil, n = (ok and Num(qty)) or 1 }
        end
    end
end

local function QuickLoot()
    if lootDone or not QoL.Get("quickLoot") then return end
    local auto = GetCVarBool and GetCVarBool("autoLootDefault") and true or false
    local flip = IsModifiedClick and IsModifiedClick("AUTOLOOTTOGGLE") and true or false
    if auto == flip then return end           -- autoloot is off for this window
    lootDone = true
    local free = QoL:FreeSlots()
    local n = Num(GetNumLootItems and GetNumLootItems()) or 0
    -- one pass, last slot first; items stop when the bags are full (the
    -- game's own autoloot still stacks what fits), no retry on "inventory full"
    for i = n, 1, -1 do
        local ok, _, _, _, _, _, locked = pcall(GetLootSlotInfo, i)
        if ok and not locked then
            if SlotIsItem(i) then
                if free > 0 then
                    free = free - 1
                    LootSlot(i)
                end
            else
                LootSlot(i)
            end
        end
    end
end

local function OnSlotCleared(slot)
    local e = slot and lootSlots[slot]
    if not e then return end
    lootSlots[slot] = nil
    local s = Running()
    if not s then return end
    s.loot = (s.loot or 0) + e.n
    if e.link then
        s.feed = s.feed or {}
        table.insert(s.feed, 1, { link = e.link, n = e.n })
        while #s.feed > FEED_MAX do table.remove(s.feed) end
    end
end

-------------------------------------------------------------------------------
-- 4. Durability: once per crossing of the threshold, back after a repair
-------------------------------------------------------------------------------
local duraWarned = false

local function CheckDurability()
    if not QoL.Get("durability") or not GetInventoryItemDurability then return end
    local lowest, lowSlot
    for slot = 1, 18 do
        local ok, cur, max = pcall(GetInventoryItemDurability, slot)
        cur, max = ok and Num(cur), ok and Num(max)
        if cur and max and max > 0 then
            local pct = cur / max * 100
            if not lowest or pct < lowest then lowest, lowSlot = pct, slot end
        end
    end
    local limit = tonumber(QoL.Get("durabilityPct")) or DEFAULTS.durabilityPct
    if not lowest or lowest > limit then
        duraWarned = false
        return
    end
    if duraWarned then return end
    duraWarned = true
    local link = Str(GetInventoryItemLink("player", lowSlot)) or L2("an item", "um item")
    TRM:Print(string.format(L2("durability low: %s at %d%%. Repair soon.", "durabilidade baixa: %s em %d%%. Repare logo."), link, math.floor(lowest + 0.5)))
    if UIErrorsFrame and UIErrorsFrame.AddMessage then
        UIErrorsFrame:AddMessage(string.format(L2("Durability low: %d%%", "Durabilidade baixa: %d%%"), math.floor(lowest + 0.5)), 1, 0.25, 0.25, 1)
    end
end

-------------------------------------------------------------------------------
-- 8. Quest reward: mark the choice with the highest vendor price
-------------------------------------------------------------------------------
local mark          -- our coin frame, parented to the chosen reward button

local function ChoiceButton(i)
    local rf = QuestInfoRewardsFrame
    if rf and type(rf.RewardButtons) == "table" then
        for _, b in pairs(rf.RewardButtons) do
            if type(b) == "table" and b.type == "choice" and b.GetID and b:GetID() == i and b.IsShown and b:IsShown() then
                return b
            end
        end
    end
    for _, name in ipairs({ "QuestInfoRewardsFrameQuestInfoItem" .. i, "QuestInfoItem" .. i, "QuestRewardItem" .. i }) do
        local b = _G[name]
        if type(b) == "table" and b.IsShown and b:IsShown() then return b end
    end
    return nil
end

local function HideMark()
    if mark then mark:Hide() end
end

-- best choice index, its link and value; nil when an item isn't cached yet
local function BestChoice()
    local n = Num(GetNumQuestChoices and GetNumQuestChoices()) or 0
    local best, bestLink, bestValue, missing = nil, nil, 0, false
    for i = 1, n do
        local okL, link = pcall(GetQuestItemLink, "choice", i)
        link = okL and Str(link)
        local okI, _, _, count = pcall(GetQuestItemInfo, "choice", i)
        count = (okI and Num(count)) or 1
        local price = link and SellPrice(link)
        if not price then
            missing = true
        elseif price * count > bestValue then
            best, bestLink, bestValue = i, link, price * count
        end
    end
    return best, bestLink, bestValue, missing, n
end

local function MarkBest(try)
    HideMark()
    if not QoL.Get("questSellMark") then return end
    local best, link, value, missing, n = BestChoice()
    if n < 2 then return end
    if missing and (try or 0) < 3 and C_Timer and C_Timer.After then
        C_Timer.After(0.3, function() TRM:Safe("quest reward price", MarkBest, (try or 0) + 1) end)
        return
    end
    if not best then return end
    local btn = ChoiceButton(best)
    if not btn then return end
    if not mark then
        mark = CreateFrame("Frame")
        mark:SetSize(16, 16)
        if mark.EnableMouse then mark:EnableMouse(false) end      -- the button keeps its clicks
        local t = mark:CreateTexture(nil, "OVERLAY")
        t:SetAllPoints()
        t:SetTexture("Interface\\MoneyFrame\\UI-GoldIcon")
        mark.tex = t
    end
    mark:SetParent(btn)
    mark:SetFrameLevel((btn:GetFrameLevel() or 0) + 5)
    mark:ClearAllPoints()
    mark:SetPoint("TOPLEFT", btn, "TOPLEFT", -4, 4)
    mark:Show()
    TRM:Print(string.format(L2("best reward to sell: %s (%s).", "melhor recompensa para vender: %s (%s)."), link or "?", Money(value)))
end

-------------------------------------------------------------------------------
-- 9. Auto accept and turn in (Shift skips). With 2+ reward choices the
-- player picks; repeatable and grey (trivial) quests are not picked from a
-- gossip list.
-------------------------------------------------------------------------------
local function QuestOn()
    return QoL.Get("autoQuest") and not Shift()
end

local function OnQuestDetail()
    if not QuestOn() or not AcceptQuest then return end
    AcceptQuest()
end

local function OnQuestProgress()
    if not QuestOn() or not (IsQuestCompletable and CompleteQuest) then return end
    if GetQuestMoneyToGet then
        local ok, m = pcall(GetQuestMoneyToGet)
        if ok and Num(m) and m > 0 then return end           -- it costs money: the player decides
    end
    if IsQuestCompletable() then CompleteQuest() end
end

local function OnQuestComplete()
    TRM:Safe("quest reward mark", MarkBest, 0)
    if not QuestOn() or not GetQuestReward then return end
    local n = Num(GetNumQuestChoices and GetNumQuestChoices()) or 0
    if n <= 1 then GetQuestReward(n) end
end

local function OnQuestGreeting()
    if not QuestOn() then return end
    local na = Num(GetNumActiveQuests and GetNumActiveQuests()) or 0
    for i = 1, na do
        local ok, _, done = pcall(GetActiveTitle, i)
        if ok and done == true and SelectActiveQuest then
            SelectActiveQuest(i)
            return
        end
    end
    local nv = Num(GetNumAvailableQuests and GetNumAvailableQuests()) or 0
    for i = 1, nv do
        local trivial, repeatable = false, false
        if GetAvailableQuestInfo then
            local ok, t, _, r = pcall(GetAvailableQuestInfo, i)
            if ok then trivial, repeatable = t == true, r == true end
        end
        if not trivial and not repeatable and SelectAvailableQuest then
            SelectAvailableQuest(i)
            return
        end
    end
end

local function OnGossip()
    if not QuestOn() then return end
    local G = C_GossipInfo
    if not G then return end
    if G.GetActiveQuests and G.SelectActiveQuest then
        local ok, list = pcall(G.GetActiveQuests)
        if ok and type(list) == "table" then
            for i, q in ipairs(list) do
                if type(q) == "table" and q.isComplete == true then
                    pcall(G.SelectActiveQuest, Num(q.questID) or i)
                    return
                end
            end
        end
    end
    -- (2.4.1) a new quest is picked only when the NPC has nothing else to
    -- talk about: an innkeeper / vendor / flight master keeps its menu
    local okO, opts = pcall(function() return G.GetOptions and G.GetOptions() end)
    if not okO or (type(opts) == "table" and #opts > 0) or (opts == nil and not G.GetOptions) then return end
    if G.GetAvailableQuests and G.SelectAvailableQuest then
        local ok, list = pcall(G.GetAvailableQuests)
        if ok and type(list) == "table" then
            for i, q in ipairs(list) do
                if type(q) == "table" and not q.isTrivial and not q.repeatable and not q.isIgnored then
                    pcall(G.SelectAvailableQuest, Num(q.questID) or i)
                    return
                end
            end
        end
    end
end

-------------------------------------------------------------------------------
-- 10. Bags full: a warning, and an offer to delete the cheapest grey item
-------------------------------------------------------------------------------
local lastFree
local offerPending = false

local function DeleteSlot(e)
    if InCombat() then
        TRM:Print(L2("can't delete items in combat.", "não dá para apagar itens em combate."))
        return
    end
    local link, _, _, locked = SlotInfo(e.bag, e.slot)
    if link ~= e.link or locked then
        TRM:Print(L2("that item moved: nothing deleted.", "esse item mudou de lugar: nada foi apagado."))
        return
    end
    if (CursorHasItem and CursorHasItem()) or (GetCursorInfo and GetCursorInfo()) then
        TRM:Print(L2("empty your cursor first: nothing deleted.", "esvazie o cursor primeiro: nada foi apagado."))
        return
    end
    PickupSlot(e.bag, e.slot)
    local kind, id = nil, nil
    if GetCursorInfo then kind, id = GetCursorInfo() end
    if kind == "item" and (not e.id or id == e.id) and DeleteCursorItem then
        DeleteCursorItem()
        TRM:Print(string.format(L2("deleted %s.", "apagou %s."), e.link))
    elseif ClearCursor then
        ClearCursor()
    end
end

local function OfferDelete()
    offerPending = false
    if not QoL.Get("bagWarn") or not (StaticPopupDialogs and StaticPopup_Show) then return end
    if QoL:FreeSlots() > 0 then return end
    local cheapest
    for _, e in ipairs(GreyItems()) do
        if not cheapest or e.value < cheapest.value then cheapest = e end
    end
    if not cheapest then return end
    StaticPopupDialogs.TROLLREGENCOMPANION_DELETEGREY = StaticPopupDialogs.TROLLREGENCOMPANION_DELETEGREY or {
        button1 = YES or "Yes", button2 = NO or "No",
        timeout = 0, whileDead = false, hideOnEscape = true, preferredIndex = 3,
    }
    local d = StaticPopupDialogs.TROLLREGENCOMPANION_DELETEGREY
    d.text = (string.format(L2("Your bags are full. Delete %s (worth %s), your cheapest grey item?",
        "Suas bolsas estão cheias. Apagar %s (vale %s), o seu item cinza mais barato?"), cheapest.link, Money(cheapest.value)):gsub("%%", "%%%%"))
    d.OnAccept = function() TRM:Safe("delete grey item", DeleteSlot, cheapest) end
    StaticPopup_Show("TROLLREGENCOMPANION_DELETEGREY")
end

local function CheckBags()
    local free = QoL:FreeSlots()
    local before = lastFree
    lastFree = free
    if not QoL.Get("bagWarn") or not before then return end
    if free == 0 and before > 0 then
        TRM:Print(L2("your bags are full.", "suas bolsas estão cheias."))
        if InCombat() then
            offerPending = true              -- asked when combat ends
        else
            OfferDelete()
        end
    end
end

-------------------------------------------------------------------------------
-- 11. Coordinates under the minimap
-------------------------------------------------------------------------------
local coordFrame

local function CoordText()
    local M = C_Map
    if not (M and M.GetBestMapForUnit and M.GetPlayerMapPosition) then return nil end
    local ok, map = pcall(M.GetBestMapForUnit, "player")
    if not ok or not Num(map) then return nil end
    local okP, pos = pcall(M.GetPlayerMapPosition, map, "player")
    if not okP or type(pos) ~= "table" or not pos.GetXY then return nil end
    local okX, x, y = pcall(pos.GetXY, pos)
    x, y = okX and Num(x), okX and Num(y)
    if not x or not y or (x == 0 and y == 0) then return nil end
    return string.format("%.1f, %.1f", x * 100, y * 100)
end

local function ApplyCoords()
    local on = QoL.Get("coords") and QoL.started
    if not on then
        if coordFrame then coordFrame:Hide() end
        return
    end
    if not coordFrame then
        local parent = Minimap or UIParent
        coordFrame = CreateFrame("Frame", nil, parent)
        coordFrame:SetSize(90, 14)
        if Minimap then
            coordFrame:SetPoint("TOP", Minimap, "BOTTOM", 0, -16)
        else
            coordFrame:SetPoint("TOP", UIParent, "TOP", 0, -200)
        end
        if coordFrame.EnableMouse then coordFrame:EnableMouse(false) end
        local fs = coordFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        fs:SetAllPoints()
        fs:SetJustifyH("CENTER")
        coordFrame.text = fs
        local acc = 0
        coordFrame:SetScript("OnUpdate", function(self, elapsed)
            acc = acc + elapsed
            if acc < COORD_EVERY then return end
            acc = 0
            local ok, t = pcall(CoordText)
            self.text:SetText((ok and t) or "")
        end)
    end
    coordFrame:Show()
end

-------------------------------------------------------------------------------
-- 12. Red error spam hidden in combat (UI_ERROR_MESSAGE only; yellow info
-- messages and TRC's own warnings stay)
-------------------------------------------------------------------------------
local errorsMuted = false

local function MuteErrors(mute)
    local f = UIErrorsFrame
    if not (f and f.RegisterEvent and f.UnregisterEvent) then return end
    if mute and not errorsMuted then
        local ok, reg = pcall(f.IsEventRegistered, f, "UI_ERROR_MESSAGE")
        if ok and reg then
            pcall(f.UnregisterEvent, f, "UI_ERROR_MESSAGE")
            errorsMuted = true
        end
    elseif not mute and errorsMuted then
        pcall(f.RegisterEvent, f, "UI_ERROR_MESSAGE")
        errorsMuted = false
    end
end

-------------------------------------------------------------------------------
-- Settings changes from Options
-------------------------------------------------------------------------------
function QoL.Set(key, v)
    Fill()
    if not (TRM.db and TRM.db.qol) then return end
    TRM.db.qol[key] = v
    if key == "coords" then
        ApplyCoords()
    elseif key == "hideErrors" then
        MuteErrors(v and InCombat())
    elseif key == "durability" or key == "durabilityPct" then
        duraWarned = false
        if QoL.started then TRM:Safe("durability", CheckDurability) end
    end
end

-------------------------------------------------------------------------------
-- 13. (2.5.4) Gear swap: what you gained or lost, the moment you change gear.
-- A snapshot of your stats is kept (login, buffs settling, after each swap);
-- when gear changes, the new totals are compared with it a moment later
-- (a set swap fires several events) and printed. Regen uses TRM:Model with
-- the gear HP5 read again from the items, so the numbers are the addon's own.
-------------------------------------------------------------------------------
local swapSnap, swapPending, snapPending

local function StatOf(i)
    local ok, _, stat = pcall(UnitStat, "player", i)
    return ok and Num(stat) or nil
end

local function GearHP5()
    if not TRM.LinkStats then return nil end
    local n = 0
    for slot = 1, 18 do
        local link = GetInventoryItemLink("player", slot)
        if link then n = n + (TRM:LinkStats(link).hp5 or 0) end
    end
    return n
end

local function Snapshot()
    local spi = TRM.GetSpirit and TRM:GetSpirit()
    local gearHP5 = GearHP5()
    if not (Num(spi) and gearHP5) then return nil end
    local hp5 = gearHP5 + (TRM.buffHP5Cache or 0)
    local armor
    if UnitArmor then
        local ok, base, eff = pcall(UnitArmor, "player")
        armor = ok and (Num(eff) or Num(base)) or nil
    end
    local m = TRM.Model and TRM:Model(spi, hp5)
    return { spi = spi, hp5 = hp5, sta = StatOf(3), str = StatOf(1), agi = StatOf(2), armor = armor,
        combat = m and Num(m.combatHPS), ooc = m and Num(m.oocHPS) }
end

local function TakeSnapshot()
    snapPending = false
    if swapPending then return end
    swapSnap = Snapshot() or swapSnap
end

local function Later(sec, fn)
    if C_Timer and C_Timer.After then C_Timer.After(sec, fn) else fn() end
end

local function ReportSwap()
    swapPending = false
    local before, after = swapSnap, Snapshot()
    swapSnap = after or swapSnap
    if not (QoL.Get("swapDiff") and before and after) then return end
    local parts = {}
    local function Add(key, en, pt)
        local a, b = after[key], before[key]
        if a and b and math.floor(a - b + 0.5) ~= 0 then
            local d = math.floor(a - b + 0.5)
            parts[#parts + 1] = (d > 0 and "|cff7fd99a+" or "|cffe8a080") .. d .. "|r " .. L2(en, pt)
        end
    end
    Add("spi", "Spirit", "Espírito")
    Add("hp5", "HP5", "HP5")
    Add("sta", "Stamina", "Vigor")
    Add("str", "Strength", "Força")
    Add("agi", "Agility", "Agilidade")
    Add("armor", "Armor", "Armadura")
    if #parts == 0 then return end
    local line = L2("Gear swap: ", "Troca de equipamento: ") .. table.concat(parts, ", ")
    if after.combat and before.combat then
        local dc, dooc = after.combat - before.combat, (after.ooc or 0) - (before.ooc or 0)
        if math.abs(dc) >= 0.05 or math.abs(dooc) >= 0.05 then
            line = line .. string.format(L2("  ->  regen %s%+.1f|r hp/s in combat, %s%+.1f|r out of combat",
                "  ->  regen %s%+.1f|r hp/s em combate, %s%+.1f|r fora de combate"),
                dc >= 0 and "|cff7fd99a" or "|cffe8a080", dc, dooc >= 0 and "|cff7fd99a" or "|cffe8a080", dooc)
        end
    end
    TRM:Print(line)
end

local function OnGearChanged()
    if swapPending then return end
    swapPending = true
    Later(0.6, function() TRM:Safe("gear swap", ReportSwap) end)
end

local function OnAura(unit)
    if unit ~= "player" or swapPending or snapPending then return end
    snapPending = true
    Later(0.5, function() TRM:Safe("gear swap", TakeSnapshot) end)
end

-------------------------------------------------------------------------------
-- Events
-------------------------------------------------------------------------------
local ev = CreateFrame("Frame")
QoL.frame = ev

local EVENTS = {
    "MERCHANT_SHOW", "MERCHANT_CLOSED", "PLAYER_MONEY", "PLAYER_XP_UPDATE",
    "LOOT_READY", "LOOT_OPENED", "LOOT_SLOT_CLEARED", "LOOT_CLOSED", "UPDATE_INVENTORY_DURABILITY",
    "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE", "QUEST_GREETING", "QUEST_FINISHED", "GOSSIP_SHOW",
    "BAG_UPDATE_DELAYED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
    "PLAYER_EQUIPMENT_CHANGED", "UNIT_AURA",
}

local function Start()
    if QoL.started then return end
    local _, class = UnitClass("player")
    if class ~= "WARRIOR" then return end      -- the addon stays idle off warriors
    QoL.started = true
    Fill()
    for _, e in ipairs(EVENTS) do pcall(ev.RegisterEvent, ev, e) end
    track.loginAt = GetTime()
    track.money = GetMoney and Num(GetMoney())
    NoteXP()
    lastFree = QoL:FreeSlots()
    ApplyCoords()
    TRM:Safe("durability", CheckDurability)
    Later(2, function() TRM:Safe("gear swap", TakeSnapshot) end)     -- stats settle after login
end

ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function(_, event, arg1)
    if event == "PLAYER_LOGIN" then
        TRM:Safe("quality of life", Start)
    elseif event == "MERCHANT_SHOW" then
        merchantOpen = true
        TRM:Safe("vendor", OnMerchant)
    elseif event == "MERCHANT_CLOSED" then
        merchantOpen = false
    elseif event == "PLAYER_MONEY" then
        TRM:Safe("session money", NoteMoney)
    elseif event == "PLAYER_XP_UPDATE" then
        TRM:Safe("session XP", NoteXP)
    elseif event == "LOOT_READY" or event == "LOOT_OPENED" then
        TRM:Safe("loot", SnapshotLoot)
        TRM:Safe("quick loot", QuickLoot)
    elseif event == "LOOT_SLOT_CLEARED" then
        TRM:Safe("loot feed", OnSlotCleared, arg1)
    elseif event == "LOOT_CLOSED" then
        wipe(lootSlots)
        lootDone = false
    elseif event == "UPDATE_INVENTORY_DURABILITY" then
        TRM:Safe("durability", CheckDurability)
    elseif event == "QUEST_DETAIL" then
        HideMark()
        TRM:Safe("auto quest", OnQuestDetail)
    elseif event == "QUEST_PROGRESS" then
        HideMark()
        TRM:Safe("auto quest", OnQuestProgress)
    elseif event == "QUEST_COMPLETE" then
        -- the game fills the reward buttons in its own handler: next frame
        if C_Timer and C_Timer.After then
            C_Timer.After(0, function() TRM:Safe("auto quest", OnQuestComplete) end)
        else
            TRM:Safe("auto quest", OnQuestComplete)
        end
    elseif event == "QUEST_GREETING" then
        TRM:Safe("auto quest", OnQuestGreeting)
    elseif event == "GOSSIP_SHOW" then
        TRM:Safe("auto quest", OnGossip)
    elseif event == "QUEST_FINISHED" then
        HideMark()
    elseif event == "PLAYER_EQUIPMENT_CHANGED" then
        OnGearChanged()
    elseif event == "UNIT_AURA" then
        OnAura(arg1)
    elseif event == "BAG_UPDATE_DELAYED" then
        TRM:Safe("bag space", CheckBags)
    elseif event == "PLAYER_REGEN_DISABLED" then
        if QoL.Get("hideErrors") then MuteErrors(true) end
    elseif event == "PLAYER_REGEN_ENABLED" then
        MuteErrors(false)
        if offerPending then TRM:Safe("bag space", OfferDelete) end
    end
end)

TRM.loadedFiles = TRM.loadedFiles or {}
TRM.loadedFiles["QoL.lua"] = true
