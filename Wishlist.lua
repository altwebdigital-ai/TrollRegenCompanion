-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...

-- Wishlist and item farming. Star an item anywhere it's listed; the Wishlist
-- page shows where it drops and its auction price. "Farm" finds the boss that
-- drops it and makes that boss your farm target. When it lands in your bags,
-- you're told once.

local W = {}
TRM.Wish = W

local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

function W:List()
    TRM.char.wishlist = TRM.char.wishlist or {}
    return TRM.char.wishlist
end

function W:Has(id)
    return id ~= nil and self:List()[id] ~= nil
end

function W:Count()
    local n = 0
    for _ in pairs(self:List()) do n = n + 1 end
    return n
end

-- (1.9.4) "Still need it": undo "Got it". stillNeed stops the bag check from
-- marking it again while the item is still in your bags.
function W:Unget(id)
    local e = id and self:List()[id]
    if not e or not e.got then return end
    e.got = nil
    e.stillNeed = true
    if TRM.RefreshBook then TRM:RefreshBook() end
end

function W:Toggle(id)
    if not id then return end
    local list = self:List()
    if list[id] then
        list[id] = nil
        if TRM.char.farmItem == id then TRM.char.farmItem = nil end
    else
        list[id] = { t = time() }
    end
    if TRM.RefreshBook then TRM:RefreshBook() end
end

-- The boss that drops an item, from the Dungeons data and loot tables.
-- (2.2.0) The list hides raids unless the gear settings include them: the
-- cache is kept for one setting and starts over when "Include raids" changes.
local dropCache, cacheRaids = {}, nil
TRM.memCaches = TRM.memCaches or {}     -- (2.5.7) name -> { get, clear }: TRM:MemReport and Optimize now
TRM.memCaches["Wishlist drop sources"] = { function() return dropCache end, function() dropCache, cacheRaids = {}, nil end }
function W:DropFor(id)
    local D = TRM.Dungeon
    local raids = D and D.RaidsOn and D.RaidsOn() or false
    if raids ~= cacheRaids then
        dropCache, cacheRaids = {}, raids
    end
    local hit = dropCache[id]
    if hit == nil then
        hit = false
        if D then
            for _, d in ipairs(D:List()) do
                for _, b in ipairs(d.bosses) do
                    for _, l in ipairs(D:Loot(d, b)) do
                        if l.id == id then
                            hit = { boss = b, dungeon = d }
                            break
                        end
                    end
                    if hit then break end
                end
                if hit then break end
            end
        end
        dropCache[id] = hit
    end
    if hit then return hit.boss, hit.dungeon end
    return nil, nil, TRM.SourceFor and TRM.SourceFor(id)
end

-- (2.4.0) Where an item comes from, for grouping: "drop" (a boss of the
-- Dungeons tab), "quest", "rep", then what TRC's item database says
-- ("craft", "vendor", "pvp", "drop" elsewhere), else "other". The second value
-- sorts inside a group (dungeon + boss, or the quest's name).
function W:SourceKind(id)
    local boss, dungeon = self:DropFor(id)
    if boss then return "drop", ((dungeon and dungeon.name) or "") .. " " .. (boss.name or "") end
    local q = TRM.Quest and TRM.Quest.ForItem and TRM.Quest:ForItem(id)
    if q and q[1] then return "quest", q[1].name or "" end
    if TRM.Rep and TRM.Rep.ForItem and TRM.Rep:ForItem(id) then return "rep", "" end
    local IS = TRM.ItemSource
    if IS and IS.Available and IS:Available() then
        local k = IS:Kind(id)
        if k then return k, "" end
    end
    return "other", ""
end

-- (2.4.0) "equipped" / "bags" (bags or bank) when you have the item now, "got"
-- when it was marked as got earlier, nil when you still need it. "Still
-- need it" (Shift+right-click) wins over what is in your bags.
function W:State(id, e)
    e = e or self:List()[id]
    if not e then return nil end
    if not e.stillNeed then
        if IsEquippedItem and IsEquippedItem(id) then return "equipped" end
        local count = GetItemCount or (C_Item and C_Item.GetItemCount)
        if count and (count(id, true) or 0) > 0 then return "bags" end
    end
    if e.got then return "got" end
    return nil
end

-- (2.4.0) Stop farming: clears the farm target (and the farmed item with it).
function W:StopFarm()
    if TRM.Dungeon and TRM.Dungeon.SetTarget then
        TRM.Dungeon:SetTarget(nil)
    end
    TRM.char.farmItem = nil
    if TRM.RefreshBook then TRM:RefreshBook() end
end

-- Make the boss that drops this item your farm target.
function W:Farm(id)
    local boss, dungeon, source = self:DropFor(id)
    local name = TRM.API.GetItemInfo(id) or ("item " .. id)
    if boss then
        TRM.char.farmItem = id
        TRM.Dungeon:SetTarget(dungeon.key, boss.name)
        TRM:Print(string.format(L2("farming %s: %s in %s is your target now.", "farmando %s: %s em %s agora é o seu alvo."), name, boss.name, dungeon.name))
    else
        TRM:Print(string.format(L2("%s: no boss in the Dungeons tab is known to drop it%s.", "%s: nenhum chefe da aba Masmorras é conhecido por dropar este item%s."), name,
            source and (L2(" (source: ", " (fonte: ") .. source .. ")") or ""))
    end
end

-------------------------------------------------------------------------------
-- Alerts: a wished item dropped, is up for a roll, went to someone else, is
-- on the auction house, or reached your bags. A toast at the top of the
-- screen (icon, what happened, a sound) and a chat line. Options -> Display.
-------------------------------------------------------------------------------
local toast
local recent = {}          -- id..kind -> time, so one drop alerts once

local function Toast()
    if toast then return toast end
    local Skin = TRM.Skin
    toast = Skin.Panel("TrollRegenCompanionWishToast", UIParent, 380, 64, 0.97)
    toast:SetFrameStrata("HIGH")
    toast:SetPoint("TOP", UIParent, "TOP", 0, -140)
    toast:EnableMouse(true)
    toast.icon = toast:CreateTexture(nil, "ARTWORK")
    toast.icon:SetSize(40, 40)
    toast.icon:SetPoint("LEFT", 12, 0)
    toast.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    toast.edge = toast:CreateTexture(nil, "BORDER")
    toast.edge:SetTexture(Skin.FLAT)
    toast.edge:SetPoint("TOPLEFT", toast.icon, -1, 1)
    toast.edge:SetPoint("BOTTOMRIGHT", toast.icon, 1, -1)
    toast.head = Skin.Text(toast, "GameFontNormal")
    toast.head:SetPoint("TOPLEFT", toast.icon, "TOPRIGHT", 12, -2)
    toast.head:SetPoint("RIGHT", -14, 0)
    toast.head:SetWordWrap(false)
    toast.head:SetTextColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3])
    toast.item = Skin.Text(toast, "GameFontHighlight")
    toast.item:SetPoint("TOPLEFT", toast.head, "BOTTOMLEFT", 0, -4)
    toast.item:SetPoint("RIGHT", -14, 0)
    toast.item:SetWordWrap(false)
    toast:SetScript("OnMouseUp", function(self) self:Hide() TRM:OpenBook("wishlist") end)
    toast:SetScript("OnEnter", function(self)
        if self.link then
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:SetHyperlink(self.link)
            GameTooltip:AddLine(L2("Click: open the wishlist", "Clique: abrir a lista de desejos"), 0.6, 0.6, 0.6)
            GameTooltip:Show()
        end
    end)
    toast:SetScript("OnLeave", GameTooltip_Hide)
    toast:Hide()
    return toast
end

-- kind: "loot" | "roll" | "other" | "ah" | "bags" | "cheap" (BiS / Ankh / Lifestone under its usual price)
function W:Alert(id, kind, extra)
    if TRM.db.wishAlert == false then return end
    local key = id .. kind
    if recent[key] and GetTime() - recent[key] < 60 then return end
    recent[key] = GetTime()
    local name, link, quality, _, _, _, _, _, _, icon = TRM.API.GetItemInfo(id)
    local HEAD = {
        loot = L2("Wishlist item dropped - loot it!", "Item da lista de desejos caiu - pegue o loot!"),
        roll = L2("Wishlist item up for a roll!", "Item da lista de desejos em rolagem!"),
        other = L2("Wishlist item went to ", "Item da lista de desejos foi para ") .. (extra or L2("someone", "outra pessoa")),
        ah = L2("Wishlist item on the auction house", "Item da lista de desejos no leilão") .. (extra and (": " .. extra) or ""),
        cheap = L2("Cheap on the auction house", "Barato no leilão") .. (extra and (": " .. extra) or ""),
        bags = L2("Wishlist: you got it!", "Lista de desejos: você conseguiu!"),
    }
    local t = Toast()
    t.link = link
    t.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    local r, g, b = 1, 1, 1
    if quality and TRM.API.GetItemQualityColor then r, g, b = TRM.API.GetItemQualityColor(quality) end
    t.edge:SetVertexColor(r or 1, g or 1, b or 1, 1)
    t.head:SetText(HEAD[kind] or L2("Wishlist", "Lista de desejos"))
    t.item:SetText(link or name or ("item " .. id))
    t:SetAlpha(1)
    t:Show()
    -- fade out after 7 s
    t.shownAt = GetTime()
    t:SetScript("OnUpdate", function(self)
        local age = GetTime() - self.shownAt
        if age > 7 then
            self:SetAlpha(math.max(0, 1 - (age - 7)))
            if age > 8 then self:Hide() self:SetScript("OnUpdate", nil) end
        end
    end)
    if TRM.db.wishSound ~= false and PlaySound then
        local kit = SOUNDKIT and (SOUNDKIT.RAID_WARNING or SOUNDKIT.READY_CHECK)
        pcall(PlaySound, kit or 8959, "Master")
    end
    TRM:Print(L2("|cff3fe08awishlist:|r ", "|cff3fe08alista de desejos:|r ") .. (HEAD[kind] or "") .. " " .. (link or ("item " .. id)))
end

local function ItemID(link)
    return link and tonumber(link:match("item:(%d+)"))
end

-- Told once when a wished item reaches your bags.
local function CheckBags()
    local list = TRM.char and TRM.char.wishlist
    if not list then return end
    local count = GetItemCount or (C_Item and C_Item.GetItemCount)
    if not count then return end
    for id, e in pairs(list) do
        if e.stillNeed and (count(id) or 0) == 0 then e.stillNeed = nil end   -- (1.9.4) a new pickup counts again
        if not e.got and not e.stillNeed and (count(id) or 0) > 0 then
            e.got = time()
            W:Alert(id, "bags")
            if TRM.char.farmItem == id then
                TRM.char.farmItem = nil
            end
        end
    end
end

-- The loot window: is a wished item in it?
local function CheckLoot()
    local n = GetNumLootItems and GetNumLootItems() or 0
    for i = 1, n do
        local id = ItemID(GetLootSlotLink and GetLootSlotLink(i))
        if id and W:Has(id) and not W:List()[id].got then W:Alert(id, "loot") end
    end
end

-- Group rolls and other players' loot lines in chat.
local function CheckRoll(rollID)
    local id = ItemID(GetLootRollItemLink and GetLootRollItemLink(rollID))
    if id and W:Has(id) and not W:List()[id].got then W:Alert(id, "roll") end
end

local function CheckLootChat(msg)
    if type(msg) ~= "string" or (issecretvalue and issecretvalue(msg)) then return end
    local id = ItemID(msg)
    if not (id and W:Has(id)) or W:List()[id].got then return end
    -- "Name receives loot: [Item]." - your own loot is told by the bags check
    local who = msg:match("^(%S+) receives? loot") or msg:match("^(%S+) won")
    if who and who ~= "You" and who ~= UnitName("player") then W:Alert(id, "other", who) end
end

function TRM:InitWishlist()
    local f = CreateFrame("Frame")
    f:RegisterEvent("BAG_UPDATE_DELAYED")
    f:RegisterEvent("LOOT_READY")
    pcall(f.RegisterEvent, f, "LOOT_OPENED")
    pcall(f.RegisterEvent, f, "START_LOOT_ROLL")
    f:RegisterEvent("CHAT_MSG_LOOT")
    local pending
    f:SetScript("OnEvent", function(_, event, a1)
        if event == "LOOT_READY" or event == "LOOT_OPENED" then
            TRM:Safe("wishlist loot", CheckLoot)
        elseif event == "START_LOOT_ROLL" then
            TRM:Safe("wishlist roll", CheckRoll, a1)
        elseif event == "CHAT_MSG_LOOT" then
            TRM:Safe("wishlist loot chat", CheckLootChat, a1)
        elseif not pending then
            pending = true
            C_Timer.After(1, function()
                pending = nil
                TRM:Safe("wishlist", CheckBags)
            end)
        end
    end)
end

TRM.loadedFiles = TRM.loadedFiles or {}
TRM.loadedFiles["Wishlist.lua"] = true
