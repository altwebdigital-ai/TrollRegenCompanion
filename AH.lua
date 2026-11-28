-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...

-- Auction house scan. Reads a full scan of the auction house (one we start, or
-- one another addon such as Auctionator just ran), keeps the cheapest buyout of
-- every warrior Spirit / HP5 item, and ranks the upgrades over what you wear.
-- Random-suffix items ("of the Whale", "of the Boar") count with their real
-- stats here, because an auction's item link carries the suffix.
-- Each scan also feeds a price history, so an item listed far under its usual
-- price is flagged as a deal.

local AH = {}
local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end
TRM.AH = AH

local COOLDOWN = 15 * 60        -- the server allows one full scan per 15 minutes
local RESPONSE_TIMEOUT = 20     -- no answer by then: probably on cooldown
local LOAD_WAIT = 4             -- seconds for item data the client didn't have yet
local OTHER_SCAN_SETTLE = 3     -- wait after another addon's scan before reading it
local READ_BATCH = 400          -- auction rows read per frame
local EVAL_BATCH = 50           -- distinct items checked per frame
local HISTORY_SIZE = 8          -- lowest price of the last N scans per item
local DEAL_PCT = 40             -- this much under the usual price = a deal

AH.state = "idle"               -- idle | waiting | reading
AH.open = false

local GetInfoInstant = GetItemInfoInstant or (C_Item and C_Item.GetItemInfoInstant)

-------------------------------------------------------------------------------
-- Helpers
-------------------------------------------------------------------------------
function TRM.Money(copper)
    copper = math.floor(copper or 0)
    local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    if g > 0 then
        return string.format("|cffffd700%dg|r |cffc7c7cf%02ds|r", g, s)
    elseif s > 0 then
        return string.format("|cffc7c7cf%ds|r |cffeda55f%02dc|r", s, c)
    end
    return string.format("|cffeda55f%dc|r", c)
end

local function Status(text)
    AH.status = text
    if TRM.RefreshAHTab then TRM:RefreshAHTab() end
end

local function HasData()
    return C_AuctionHouse and C_AuctionHouse.GetNumReplicateItems
        and (C_AuctionHouse.GetNumReplicateItems() or 0) > 0
end

function AH:Saved()
    local s = TRM.db.ah
    if not s then
        s = {}
        TRM.db.ah = s
    end
    s.items = s.items or {}
    TRM.db.ahHistory = TRM.db.ahHistory or {}
    return s
end

function AH:CooldownLeft()
    return math.max(0, COOLDOWN - (time() - (TRM.db.ahLastScan or 0)))
end

function AH:Busy()
    return self.state ~= "idle"
end

function AH:AuctionatorInstalled()
    return _G.Auctionator ~= nil
end

-------------------------------------------------------------------------------
-- Scanning
-------------------------------------------------------------------------------
function AH:Start(force)
    if not self.open then
        return Status(L2("Open the auction house first.", "Abra a casa de leilões primeiro."))
    end
    if not (C_AuctionHouse and C_AuctionHouse.ReplicateItems) then
        return Status(L2("This client has no full auction house scan.", "Este cliente não tem varredura completa da casa de leilões."))
    end
    if self:Busy() then return end
    local left = self:CooldownLeft()
    if left > 0 and not force then
        if HasData() then
            return self:Read("last scan")
        end
        return Status(string.format(L2("A new full scan is possible in %d:%02d (server limit of one per 15 min).",
            "Uma nova varredura completa será possível em %d:%02d (o servidor permite uma a cada 15 minutos)."),
            math.floor(left / 60), left % 60))
    end

    self.token = (self.token or 0) + 1
    local token = self.token
    self.state = "waiting"
    local previous = TRM.db.ahLastScan
    TRM.db.ahLastScan = time()

    local ok, err, source
    if TRM.db.ahScanner == "auctionator" and self:AuctionatorInstalled() then
        source = "Auctionator"
        ok, err = pcall(function()
            local ref = Auctionator.State and Auctionator.State.FullScanFrameRef
            if not ref then error("its scanner isn't ready") end
            if ref.CanInitiate and not ref:CanInitiate() then error("it is still waiting for its own 15 min limit") end
            ref:InitiateScan()
        end)
        if not ok then
            TRM:Print(L2("Auctionator couldn't scan (", "O Auctionator não conseguiu varrer (") .. tostring(err) .. L2("); scanning directly.", "); varrendo diretamente."))
        end
    end
    if not ok then
        source = "Troll Regen Companion"
        ok, err = pcall(C_AuctionHouse.ReplicateItems)
    end
    if not ok then
        self.state = "idle"
        TRM.db.ahLastScan = previous       -- nothing reached the server: no 15 min wait
        return Status(L2("Couldn't start a scan: ", "Não foi possível começar a varredura: ") .. tostring(err))
    end
    self.source = source
    Status(string.format(L2("Scanning with %s - waiting for the server...", "Varrendo com %s - esperando o servidor..."), source))
    C_Timer.After(RESPONSE_TIMEOUT, function()
        if self.token == token and self.state == "waiting" then
            self.state = "idle"
            if HasData() then
                self:Read("last scan")
            else
                Status(L2("No answer from the server - the scan is probably on cooldown.", "Sem resposta do servidor - a varredura provavelmente está em recarga."))
            end
        end
    end)
end

-- Reads every auction row the client holds, then checks each distinct item.
function AH:Read(source)
    self.token = (self.token or 0) + 1
    local token = self.token
    self.state = "reading"
    self.source = source or self.source
    local total = C_AuctionHouse.GetNumReplicateItems() or 0
    local me = UnitName("player")
    local SlotOK = TRM.Scanner.WarriorSlotOK
    local cheapest, waiting = {}, {}
    local read = 0
    local Evaluate

    local function consider(index, buyout)
        local link = C_AuctionHouse.GetReplicateItemLink(index)
        if link and (not cheapest[link] or buyout < cheapest[link]) then
            cheapest[link] = buyout
        end
    end

    local function batch()
        if self.token ~= token then return end
        local stop = math.min(read + READ_BATCH, total) - 1
        for i = read, stop do
            -- name, texture, count, quality, canUse, level, levelType, minBid, minIncrement,
            -- buyout, bidAmount, highBidder, bidder, owner, ownerFull, saleStatus, itemID, hasAllInfo
            local _, _, count, _, _, _, _, _, _, buyout, _, _, _, owner, _, _, itemID, hasAll =
                C_AuctionHouse.GetReplicateItemInfo(i)
            if itemID and buyout and buyout > 0 and (count or 1) <= 1 and owner ~= me then
                local _, _, _, equipLoc, _, classID, subclassID = GetInfoInstant(itemID)
                if equipLoc and SlotOK(equipLoc, classID, subclassID) then
                    if hasAll then
                        consider(i, buyout)
                    else
                        waiting[#waiting + 1] = { i, buyout }
                        if C_Item and C_Item.RequestLoadItemDataByID then
                            C_Item.RequestLoadItemDataByID(itemID)
                        end
                    end
                end
            end
        end
        read = stop + 1
        Status(string.format(L2("Reading auctions... %d / %d", "Lendo os leilões... %d / %d"), read, total))
        if read < total then
            C_Timer.After(0, batch)
        elseif #waiting > 0 then
            Status(string.format(L2("Loading %d items from the server...", "Carregando %d itens do servidor..."), #waiting))
            C_Timer.After(LOAD_WAIT, function()
                if self.token ~= token then return end
                for _, w in ipairs(waiting) do consider(w[1], w[2]) end
                Evaluate()
            end)
        else
            Evaluate()
        end
    end

    -- Distinct items -> warrior Spirit / HP5 records, one per variant (item +
    -- suffix name), keeping the cheapest copy.
    Evaluate = function()
        local links = {}
        for link in pairs(cheapest) do links[#links + 1] = link end
        local variants, pos = {}, 1
        local function step()
            if self.token ~= token then return end
            local stop = math.min(pos + EVAL_BATCH - 1, #links)
            for k = pos, stop do
                local link = links[k]
                local record = TRM.Scanner.EvaluateLink(link)
                if record then
                    local name = TRM.API.GetItemInfo(link)
                    local key = (link:match("item:(%d+)") or "?") .. ":" .. (name or "")
                    local price = cheapest[link]
                    local v = variants[key]
                    if not v or price < v.p then
                        variants[key] = { k = key, l = link, p = price, r = record }
                    end
                end
            end
            pos = stop + 1
            Status(string.format(L2("Checking gear... %d / %d", "Conferindo os equipamentos... %d / %d"), math.min(pos - 1, #links), #links))
            if pos <= #links then
                C_Timer.After(0, step)
            else
                local list = {}
                for _, v in pairs(variants) do list[#list + 1] = v end
                self:Finish(list, total)
            end
        end
        step()
    end

    if total == 0 then
        self.state = "idle"
        return Status(L2("The auction house data is empty.", "Os dados da casa de leilões estão vazios."))
    end
    batch()
end

function AH:Finish(list, total)
    self.state = "idle"
    self.lastFinish = GetTime()
    self.lastReadCount = total
    local s = self:Saved()
    if #list == 0 and #s.items > 0 then
        -- no Spirit gear at all is no real picture of the auction house: keep the last one
        return Status(L2("This scan had no Spirit gear in it - keeping the previous results.", "Esta varredura não tinha equipamento de Espírito - os resultados anteriores ficam."))
    end
    -- price history: the usual price is judged from earlier scans only
    local hist = TRM.db.ahHistory
    for _, v in ipairs(list) do
        local h = hist[v.k]
        v.u = AH.UsualPrice(h)
        h = h or {}
        table.insert(h, 1, v.p)
        while #h > HISTORY_SIZE do table.remove(h) end
        hist[v.k] = h
    end
    s.items = list
    s.time = time()
    TRM.db.ahLive = nil      -- this scan is newer than every price Auctionator saw before
    s.total = total
    s.source = self.source
    Status(nil)
    TRM:Print(string.format(L2("auction scan done: %d Spirit / HP5 warrior items for sale.",
        "varredura do leilão concluída: %d itens de Espírito / HP5 para guerreiro à venda."), #list))
    -- wishlist items for sale: an alert for each
    if TRM.Wish and TRM.Wish.CheckAuctions then TRM:Safe("wishlist auctions", TRM.Wish.CheckAuctions, TRM.Wish) end
    TRM:Safe("cheap alerts", AH.CheckCheap, AH)
    if TRM.RefreshAHTab then TRM:RefreshAHTab() end
end

-- Median of the earlier lowest prices; nil with fewer than two scans.
function AH.UsualPrice(h)
    if not h or #h < 2 then return nil end
    local t = {}
    for i, p in ipairs(h) do t[i] = p end
    table.sort(t)
    local n = #t
    if n % 2 == 1 then return t[(n + 1) / 2] end
    return (t[n / 2] + t[n / 2 + 1]) / 2
end

-------------------------------------------------------------------------------
-- Results: upgrades over what you wear, per gear-tab slot
-------------------------------------------------------------------------------
AH.ROWS = {
    { pool = "Head", label = "Head", inv = 1 }, { pool = "Neck", label = "Neck", inv = 2 },
    { pool = "Shoulder", label = "Shoulder", inv = 3 }, { pool = "Back", label = "Back", inv = 15 },
    { pool = "Chest", label = "Chest", inv = 5 }, { pool = "Wrist", label = "Wrist", inv = 9 },
    { pool = "Hands", label = "Hands", inv = 10 }, { pool = "Waist", label = "Waist", inv = 6 },
    { pool = "Legs", label = "Legs", inv = 7 }, { pool = "Feet", label = "Feet", inv = 8 },
    { pool = "Finger", label = "Rings", inv = 11 }, { pool = "Trinket", label = "Trinkets", inv = 13 },
    { pool = "OneHand", label = "One-Hand", inv = 16 }, { pool = "TwoHand", label = "Two-Hand", inv = 16 },
    { pool = "SecondaryHand", label = "Off Hand", inv = 17 }, { pool = "Shield", label = "Shield", inv = 17 },
    { pool = "Ranged", label = "Ranged", inv = 18 },
}

-- Score of what you wear now for one pool.
local function Baseline(pool, eq)
    local function sc(k) return eq[k] and eq[k].score or 0 end
    local function has(k) return eq[k] and eq[k].link end
    if pool == "Finger" then return math.min(sc("Finger0"), sc("Finger1")) end
    if pool == "Trinket" then return math.min(sc("Trinket0"), sc("Trinket1")) end
    if pool == "TwoHand" and not has("TwoHand") then
        return sc("OneHand") + math.max(sc("Shield"), sc("SecondaryHand"))
    end
    if pool == "OneHand" and not has("OneHand") then return sc("TwoHand") end
    -- off hand: a shield and an off-hand weapon go in the same slot, so either
    -- one must beat what is there now; with a two-hander on, it must beat that
    -- (the empty row used to score 0, so every one of them looked like an upgrade)
    if pool == "Shield" or pool == "SecondaryHand" then
        if has("TwoHand") then return sc("TwoHand") end
        return math.max(sc("Shield"), sc("SecondaryHand"))
    end
    return sc(pool)
end
AH.Baseline = Baseline

-------------------------------------------------------------------------------
-- Auctionator prices. The auction house's full list (our scan and Auctionator's
-- full scan both read it) can be minutes old and still hold auctions already
-- bought; a search shows what is really there. So:
--   * every Auctionator search is read as it ends: each item variant on our
--     list gets the lowest buyout the search found, by its exact name (suffix
--     included), and a variant the search no longer finds while other copies of
--     the same item are there is marked sold;
--   * every price Auctionator records (its full scans too) is kept;
--   * with nothing newer this session, Auctionator's own price from today wins
--     over a scan of ours from an earlier day.
-- TRM.db.ahLive[our key] = { price (0 = sold), time seen }.
-------------------------------------------------------------------------------
local CALLER = "TrollRegenCompanion"
local liveKey, liveFor = {}, nil   -- Auctionator db key -> our variant key
local liveRefresh = false

local function BuildLiveKeys()
    local s = TRM.db.ah
    if not (s and s.items and s.time) or liveFor == s.time then return end
    local util = _G.Auctionator and Auctionator.Utilities
    if not (util and util.DBKeyFromLink) then return end
    liveFor = s.time
    liveKey = {}
    for _, e in ipairs(s.items) do
        if e.k and e.l then
            local k = e.k
            -- the first key is the exact variant (with its suffix); the rest are broader
            pcall(util.DBKeyFromLink, e.l, function(keys)
                local key = keys and keys[1]
                if key then liveKey[key] = k end
            end)
        end
    end
end

local function LiveChanged()
    if liveRefresh or not C_Timer then return end
    liveRefresh = true
    C_Timer.After(1, function()
        liveRefresh = false
        TRM:Safe("cheap alerts", AH.CheckCheap, AH)
        if TRM.RefreshAHTab then TRM:RefreshAHTab() end
    end)
end

local function SetLive(k, price)
    TRM.db.ahLive = TRM.db.ahLive or {}
    TRM.db.ahLive[k] = { price, time() }
    LiveChanged()
end

local function OnAuctionatorPrice(_, dbKey, price)
    if not (dbKey and price and price > 0) then return end
    BuildLiveKeys()
    local k = liveKey[dbKey]
    if k then SetLive(k, price) end
end

-- An Auctionator search ended: results = { { itemLink, info = GetAuctionItemInfo(...) }, ... }
local function OnAuctionatorSearch(results)
    local s = TRM.db.ah
    if type(results) ~= "table" or not (s and s.items) then return end
    local low, searched = {}, {}
    for _, entry in ipairs(results) do
        local link, info = entry.itemLink, entry.info
        local id = type(link) == "string" and link:match("item:(%d+)")
        if id and type(info) == "table" then
            searched[id] = true
            local count, buyout = tonumber(info[3]) or 0, tonumber(info[10]) or 0
            local name = info[1] or TRM.API.GetItemInfo(link)
            if name and count > 0 and buyout > 0 then
                local key = id .. ":" .. name
                local unit = math.ceil(buyout / count)
                if not low[key] or unit < low[key] then low[key] = unit end
            end
        end
    end
    for _, e in ipairs(s.items) do
        local id = e.k and e.k:match("^(%d+):")
        if id and searched[id] then
            -- found: its lowest price now; not found while the item was: sold
            SetLive(e.k, low[e.k] or 0)
        end
    end
end

local liveHooked = false
function AH:HookAuctionator()
    if liveHooked then return end
    local A = _G.Auctionator
    local db = A and A.Database
    if not (db and db.SetPrice and hooksecurefunc) then return end
    hooksecurefunc(db, "SetPrice", OnAuctionatorPrice)
    if A.Search and A.Search.GroupResultsForDB then
        hooksecurefunc(A.Search, "GroupResultsForDB", function(results)
            TRM:Safe("auctionator search", OnAuctionatorSearch, results)
        end)
    end
    liveHooked = true
end

-- Auctionator's own price for a link when it saw the item today (nil otherwise).
local function AuctionatorToday(link)
    local api = _G.Auctionator and Auctionator.API and Auctionator.API.v1
    if not (link and api and api.GetAuctionPriceByItemLink and api.GetAuctionAgeByItemLink) then return nil end
    local ok, age = pcall(api.GetAuctionAgeByItemLink, CALLER, link)
    if not (ok and age == 0) then return nil end
    local ok2, price = pcall(api.GetAuctionPriceByItemLink, CALLER, link)
    if ok2 and type(price) == "number" and price > 0 then return price end
end

-- Price of one saved entry. Returns price (nil = sold since the scan), time seen.
function AH:LivePrice(e, scanTime)
    scanTime = scanTime or 0
    local live = e.k and TRM.db.ahLive and TRM.db.ahLive[e.k]
    if live and live[2] > scanTime then
        if live[1] == 0 then return nil, live[2] end
        return live[1], live[2]
    end
    -- a scan of ours from an earlier day: Auctionator's price from today is newer
    if date("%Y%m%d", scanTime) ~= date("%Y%m%d") then
        local p = AuctionatorToday(e.l)
        if p then return p, time() end
    end
    return e.p, scanTime
end

-- Lowest price of an item variant: price, when it was seen, usual price.
function AH:PriceFor(link)
    local s = TRM.db.ah
    if not (s and s.items and s.time) then return nil end
    if self.priceMapTime ~= s.time then
        self.priceMap = {}
        for _, e in ipairs(s.items) do
            if e.k then self.priceMap[e.k] = e end
        end
        self.priceMapTime = s.time
    end
    local name = TRM.API.GetItemInfo(link)
    if not name then return nil end
    local e = self.priceMap[(link:match("item:(%d+)") or "?") .. ":" .. name]
    if e then
        local p, t = self:LivePrice(e, s.time)
        return p, t, e.u
    end
end

-- { byPool = { [pool] = offers }, deals = offers, pending = n, count = n }
-- offer = { item, price, gain, ratio (gain per gold), usual, dealPct, best }
function AH:Results()
    local s = self:Saved()
    local level = UnitLevel("player")
    local ahead = TRM.db.ahAhead and 5 or 0
    local maxPrice = (tonumber(TRM.db.ahMaxPrice) or 0) * 10000
    -- what you wear; cleared when your gear or the weights change
    TRM.equippedCache = TRM.equippedCache or TRM:EquippedSpirit()
    local eq = TRM.equippedCache
    local otherFaction = UnitFactionGroup("player") == "Alliance" and "Frostwolf" or "Stormpike"
    local byPool, all, pending = {}, {}, 0
    for _, e in ipairs(s.items) do
        local item, pools = TRM:MakeItem(nil, e.r, e.l)
        -- Auctionator's newer price for this item, when it has one
        local price, seen = self:LivePrice(e, s.time)
        if not item and pools == "notready" then
            pending = pending + 1
        elseif item and price and item.level <= level + ahead and TRM:ItemTypeAllowed(item)
            and not (item.name or ""):find(otherFaction)
            and (maxPrice <= 0 or price <= maxPrice) then
            item.source = TRM.SourceFor(item.id, item.bind)
            for _, pool in ipairs(pools) do
                local gain = item.score - Baseline(pool, eq)
                if gain > 0.05 then
                    local o = {
                        item = item, price = price, gain = gain, pool = pool,
                        ratio = gain / math.max(price / 10000, 0.01),
                        usual = e.u,
                        above = item.level > level,
                        live = seen ~= s.time,
                    }
                    if e.u and e.u > 0 then
                        o.dealPct = math.floor((1 - price / e.u) * 100 + 0.5)
                    end
                    byPool[pool] = byPool[pool] or {}
                    table.insert(byPool[pool], o)
                    all[#all + 1] = o
                end
            end
        end
    end
    -- the most upgrade per gold in each slot is its "best deal"
    for _, list in pairs(byPool) do
        local best
        for _, o in ipairs(list) do
            if not o.above and (not best or o.ratio > best.ratio) then best = o end
        end
        if best then best.best = true end
    end
    -- deals across all slots: best value first, and anything far under its usual price
    local deals = {}
    for _, o in ipairs(all) do
        if o.best or AH.IsDeal(o) then deals[#deals + 1] = o end
    end
    table.sort(deals, function(a, b) return a.ratio > b.ratio end)
    return { byPool = byPool, deals = deals, pending = pending, count = #s.items }
end

AH.SORTS = {
    value = function(a, b) return a.ratio > b.ratio end,
    gain = function(a, b)
        if a.gain ~= b.gain then return a.gain > b.gain end
        return a.price < b.price
    end,
    price = function(a, b) return a.price < b.price end,
}

-- True when an offer is cheap enough to shout about.
function AH.IsDeal(o)
    local pct = tonumber(TRM.db and TRM.db.ahDealPct) or DEAL_PCT
    return o.dealPct and o.dealPct >= pct and true or false
end

-------------------------------------------------------------------------------
-- Cheap alerts: Ankh of Life, Lifestone and the items of your BiS set, when
-- one is for sale far under its usual price (the same rule as DEAL). An item
-- is told again only when it gets cheaper than the last time.
-------------------------------------------------------------------------------
local WATCH_NAMES = { ["Ankh of Life"] = true, ["Lifestone"] = true }
local bisIDs, bisAt = {}, 0

local function BisWatch()
    if GetTime() - bisAt < 60 then return bisIDs end
    bisAt = GetTime()
    bisIDs = {}
    local ok, set = pcall(TRM.BuildBisSet, TRM)
    if ok and type(set) == "table" then
        for _, it in pairs(set) do
            if type(it) == "table" and it.id then bisIDs[it.id] = true end
        end
    end
    return bisIDs
end

-- A cheap item goes on its own Auctionator shopping list ("Troll Regen - Cheap"),
-- by its exact name, kept apart from the cart's list so neither wipes the other.
AH.CHEAP_LIST = "Troll Regen - Cheap"
function AH:AddToCheapList(name)
    local api = _G.Auctionator and Auctionator.API and Auctionator.API.v1
    if not (name and api and api.CreateShoppingList) then return false end
    local search = name
    if api.ConvertToSearchString then
        local ok, s = pcall(api.ConvertToSearchString, CALLER, { searchString = name, isExact = true })
        if ok and type(s) == "string" and s ~= "" then search = s end
    end
    local items = {}
    if api.GetShoppingListItems then
        local ok, list = pcall(api.GetShoppingListItems, CALLER, self.CHEAP_LIST)
        if ok and type(list) == "table" then
            for _, s in ipairs(list) do
                if s == search then return true end      -- already there
                items[#items + 1] = s
            end
        end
    end
    items[#items + 1] = search
    return (pcall(api.CreateShoppingList, CALLER, self.CHEAP_LIST, items))
end

function AH:CheckCheap()
    local s = TRM.db.ah
    if not (s and s.items and s.time and TRM.Wish and TRM.Wish.Alert) then return end
    local pct = tonumber(TRM.db.ahDealPct) or DEAL_PCT
    local count = GetItemCount or (C_Item and C_Item.GetItemCount)
    local bis = TRM.BuildBisSet and BisWatch() or {}
    TRM.db.ahCheapTold = TRM.db.ahCheapTold or {}
    local told, present = TRM.db.ahCheapTold, {}
    for _, e in ipairs(s.items) do
        if e.k then present[e.k] = true end
    end
    for k in pairs(told) do
        if not present[k] then told[k] = nil end    -- gone from the auction house: forget it
    end
    for _, e in ipairs(s.items) do
        local id = tonumber((e.k or ""):match("^(%d+):"))
        local name = e.l and TRM.API.GetItemInfo(e.l)
        if id and (bis[id] or (name and WATCH_NAMES[name])) and not (count and (count(id) or 0) > 0) then
            local price = self:LivePrice(e, s.time)
            if e.u and e.u > 0 and price and price <= e.u * (1 - pct / 100)
                and (not told[e.k] or price < told[e.k]) then
                told[e.k] = price
                local listed = name and self:AddToCheapList(name)
                TRM.Wish:Alert(id, "cheap", string.format("%s (usually %s)%s", TRM.Money(price), TRM.Money(e.u),
                    listed and " - on your Auctionator list \"" .. self.CHEAP_LIST .. "\"" or ""))
            end
        end
    end
end

-------------------------------------------------------------------------------
-- Open an item in the auction house's Buy tab
-------------------------------------------------------------------------------
function AH:Search(item)
    if not (item and item.name and AuctionHouseFrame and AuctionHouseFrame:IsShown()) then
        return TRM:Print(L2("open the auction house to search for ", "abra a casa de leilões para procurar ") .. tostring(item and item.name))
    end
    pcall(function()
        if AuctionHouseFrameDisplayMode then
            AuctionHouseFrame:SetDisplayMode(AuctionHouseFrameDisplayMode.Buy)
        end
        local bar = AuctionHouseFrame.SearchBar
        bar.SearchBox:SetText('"' .. item.name .. '"')
        bar:StartSearch()
    end)
end

-------------------------------------------------------------------------------
-- Events and the button on the auction house window
-------------------------------------------------------------------------------
local ahButton
-- The auction house window is a load-on-demand part of the game UI: it may not
-- exist yet when AUCTION_HOUSE_SHOW arrives, so this is retried for a moment.
local function ShowAHButton(tries)
    -- (1.6.1) with Spirit Watch on, its round icon in the title bar does this job
    if _G.SpiritWatch then
        if ahButton then ahButton:Hide() end
        return
    end
    local host = _G.AuctionHouseFrame or _G.AuctionFrame
    if not host then
        if (tries or 0) < 20 and C_Timer then
            C_Timer.After(0.1, function() ShowAHButton((tries or 0) + 1) end)
        end
        return
    end
    if not ahButton then
        ahButton = CreateFrame("Button", "TrollRegenCompanionAHButton", host, "UIPanelButtonTemplate")
        ahButton:SetSize(110, 22)
        ahButton:SetText(L2("Spirit Scan", "Buscar Espírito"))
        -- (1.6.1) in the title bar, next to the close button: under the window
        -- it sat on Auctionator's tabs
        local close = host.CloseButton or _G[(host:GetName() or "") .. "CloseButton"]
        if close then
            ahButton:SetPoint("RIGHT", close, "LEFT", -4, 0)
        else
            ahButton:SetPoint("TOPRIGHT", host, "TOPRIGHT", -30, 2)
        end
        ahButton:SetFrameStrata("HIGH")
        ahButton:SetScript("OnClick", function()
            -- opens the tab and runs the same scan as its Scan AH button
            TRM:OpenBook("ah", true)
            if AH.open and not AH:Busy() then
                if IsShiftKeyDown() then AH:Start(true) else AH:Start() end
            end
        end)
        ahButton:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:AddLine("Troll Regen Companion", 1, 0.82, 0)
            GameTooltip:AddLine(L2("Spirit & HP5 upgrades for sale, and deals under the usual price.",
                "Melhorias de Espírito e HP5 à venda, e ofertas abaixo do preço normal."), 1, 1, 1, true)
            GameTooltip:Show()
        end)
        ahButton:SetScript("OnLeave", GameTooltip_Hide)
    end
    ahButton:SetShown(TRM.db.ahButton ~= false)
end

function TRM:InitAH()
    local f = CreateFrame("Frame")
    f:RegisterEvent("AUCTION_HOUSE_SHOW")
    f:RegisterEvent("AUCTION_HOUSE_CLOSED")
    pcall(f.RegisterEvent, f, "REPLICATE_ITEM_LIST_UPDATE")
    f:SetScript("OnEvent", function(_, event)
        if event == "AUCTION_HOUSE_SHOW" then
            AH.open = true
            TRM:Safe("auctionator prices", AH.HookAuctionator, AH)
            TRM:Safe("auction button", ShowAHButton, 0)
            if TRM.RefreshAHTab then TRM:RefreshAHTab() end
        elseif event == "AUCTION_HOUSE_CLOSED" then
            AH.open = false
            if AH.state ~= "idle" then
                AH.token = (AH.token or 0) + 1
                AH.state = "idle"
                Status(L2("The auction house closed before the scan finished.", "A casa de leilões fechou antes de a varredura terminar."))
            elseif TRM.RefreshAHTab then
                TRM:RefreshAHTab()
            end
        elseif event == "REPLICATE_ITEM_LIST_UPDATE" then
            if not AH.open then return end
            if AH.state == "waiting" then
                if HasData() then TRM:Safe("auction scan", AH.Read, AH) end
                return
            end
            -- another addon scanned: read it once it settles (Options -> Auction house)
            if AH:Busy() or TRM.db.ahUseOther == false then return end
            if AH.lastFinish and GetTime() - AH.lastFinish < 10 then return end
            AH.otherToken = (AH.otherToken or 0) + 1
            local token = AH.otherToken
            C_Timer.After(OTHER_SCAN_SETTLE, function()
                if AH.otherToken ~= token or AH:Busy() or not AH.open then return end
                local n = C_AuctionHouse.GetNumReplicateItems() or 0
                if n == 0 or n == AH.lastReadCount then return end
                TRM.db.ahLastScan = time()
                TRM:Safe("auction scan", AH.Read, AH, "another addon's scan")
            end)
        end
    end)
end

TRM.loadedFiles = TRM.loadedFiles or {}
TRM.loadedFiles["AH.lua"] = true
