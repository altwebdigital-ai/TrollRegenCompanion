-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...

-- (2.2.0) Where a quest reward comes from, read from TRC's own item
-- database (TRM.ItemSource, Data/ItemDB.lua from wowsims): the quest's name,
-- its zone and the faction that can take it. No other add-on is asked any
-- more. The database has no quest chains, quest levels or quest-giver
-- coordinates: those parts are gone (Chain returns nil), nothing is made up.

local Q = {}
local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end
TRM.Quest = Q

local cache = {}
TRM.memCaches = TRM.memCaches or {}     -- (2.5.7) name -> { get, clear }: TRM:MemReport and Optimize now
TRM.memCaches["Quest rewards"] = { function() return cache end, function() wipe(cache) end }

function Q:Available()
    return TRM.ItemSource ~= nil and TRM.ItemSource:Available()
end

local function ZoneName(areaId)
    if TRM.ItemSource then return TRM.ItemSource.ZoneName(areaId) end
    return nil
end

-- Quests that reward this item, your faction's first.
-- Each: { id, name, zone, zoneId, areaId, side }
function Q:ForItem(itemId)
    if not itemId then return {} end
    local hit = cache[itemId]
    if hit then return hit end
    if not self:Available() then return {} end
    local out = {}
    for _, q in ipairs(TRM.ItemSource:List(itemId, "quest")) do
        local zid = (q.zoneId and q.zoneId > 0) and q.zoneId or nil
        out[#out + 1] = { id = q.questId, name = q.name or (L2("Quest ", "Missão ") .. tostring(q.questId)),
            zone = q.zone, zoneId = zid, areaId = zid, side = q.side }
    end
    cache[itemId] = out
    return out
end

-- (2.2.0) Quest chains aren't in TRC's data: nothing to show.
function Q:Chain()
    return nil
end

function Q.ChainLine()
    return nil
end

-- "Westfall" (the database has the quest's zone, not the giver's spot)
function Q.Where(e)
    return e and e.zone or nil
end

-- One line: "Quest: Sweet Amber (Westfall)"
function Q.Line(e)
    local s = string.format(L2("Quest: %s", "Missão: %s"), e.name or "?")
    local w = Q.Where(e)
    if w then s = s .. " (" .. w .. ")" end
    return s
end

-- The game's map for an area: the zone map with the same name (the game's
-- own map list).
local mapByName
local function UiMapForArea(areaId)
    local names = {}
    if C_Map and C_Map.GetAreaInfo then
        local ok, n = pcall(C_Map.GetAreaInfo, areaId)
        if ok and type(n) == "string" and n ~= "" then names[#names + 1] = n end
    end
    local own = ZoneName(areaId)
    if own then names[#names + 1] = own end
    if #names == 0 or not (C_Map and C_Map.GetMapChildrenInfo) then return nil end
    if not mapByName then
        mapByName = {}
        for _, root in ipairs({ 1414, 1415, 947 }) do          -- Kalimdor, Eastern Kingdoms, Azeroth
            local ok, list = pcall(C_Map.GetMapChildrenInfo, root, nil, true)
            if ok and type(list) == "table" then
                for _, m in ipairs(list) do
                    if m.name and not mapByName[m.name:lower()] then mapByName[m.name:lower()] = m.mapID end
                end
            end
        end
    end
    for _, n in ipairs(names) do
        local id = mapByName[n:lower()]
        if id then return id end
    end
    return nil
end
Q.UiMapForArea = UiMapForArea

-- (2.2.0) Opens the world map on the quest's zone and says where it is.
-- No pin: TRC's data has no quest-giver coordinates.
function Q:ShowOnMap(e)
    if not (e and e.zoneId) then return false end
    local uiMap = UiMapForArea(e.zoneId)
    TRM:Print(string.format(L2("|cffffd100%s|r is a quest in %s.", "|cffffd100%s|r é uma missão em %s."), e.name or "?",
        e.zone or L2("an unknown place", "um local desconhecido")))
    if type(uiMap) == "number" and OpenWorldMap then
        pcall(OpenWorldMap, uiMap)
        return true
    end
    return false
end

-- A Wowhead link to read comments and tips (Classic data; WoW Forever can differ).
function Q.WowheadURL(e)
    return "https://www.wowhead.com/classic/quest=" .. e.id
end

-------------------------------------------------------------------------------
-- Easy upgrades: items from the add-on's gear list that beat what you wear
-- (your weights), near your level, and come from a quest (guaranteed, per
-- TRC's item database) or from a boss in the Dungeons tab. Nothing guessed:
-- an item only shows when its source is known.
-------------------------------------------------------------------------------
function TRM:EasyUpgrades()
    local index = self.BuildGearIndex and self:BuildGearIndex()
    if not index then return {}, {} end
    local level = UnitLevel("player")
    -- (1.7.0) how far above your level to look: set on the Easy upgrades tab
    local ahead = tonumber(self.db.upgradeAhead) or 2
    local eq = self:EquippedSpirit()
    local quests, bosses, seen, reps = {}, {}, {}, {}
    -- rings and trinkets: an upgrade must beat the weaker of the two you wear
    local weakest = {}
    for _, slot in ipairs(TRM.Slots) do
        local pool = slot.pool or slot.key
        local sc = eq[slot.key] and eq[slot.key].score or 0
        if weakest[pool] == nil or sc < weakest[pool] then weakest[pool] = sc end
    end
    -- never suggest what you already have (equipped, bags or bank)
    local count = GetItemCount or (C_Item and C_Item.GetItemCount)
    local function Owned(id)
        if not count then return false end
        local ok, n = pcall(count, id, true)
        return ok and (n or 0) > 0
    end
    for _, slot in ipairs(TRM.Slots) do
        local pool = slot.pool or slot.key
        local src = index[pool] or {}
        -- weapons compare with what you wield (a two-hander against one-hand
        -- and off-hand items), the same rule as the Auction House tab
        local cur = (TRM.AH and TRM.AH.Baseline) and TRM.AH.Baseline(pool, eq) or weakest[pool] or 0
        for _, it in ipairs(src) do
            if not seen[it.id] and not Owned(it.id) and it.level and it.level <= level + ahead and it.level >= level - 12
                and self:ItemTypeAllowed(it) and (it.score or 0) > cur + 0.5 then
                local e = { it = it, gain = it.score - cur, slot = slot.label }
                local q = Q:Available() and Q:ForItem(it.id)[1] or nil
                -- (1.8.9) a quartermaster's reward ((2.2.0) TRC's item database)
                local rep = not q and TRM.Rep and TRM.Rep:ForItem(it.id) or nil
                if q then
                    seen[it.id] = true
                    e.quest = q
                    quests[#quests + 1] = e
                elseif rep then
                    seen[it.id] = true
                    e.rep = rep
                    reps[#reps + 1] = e
                else
                    local boss, dungeon
                    if TRM.Wish then boss, dungeon = TRM.Wish:DropFor(it.id) end
                    if boss and dungeon and not dungeon.noLevel and level >= (dungeon.min or 0) - 3 and level <= TRM.Dungeon:Top(dungeon) + 5 then
                        seen[it.id] = true
                        e.boss, e.dungeon = boss, dungeon
                        bosses[#bosses + 1] = e
                    end
                end
            end
        end
    end
    local function byGain(a, b) return a.gain > b.gain end
    table.sort(quests, byGain)
    table.sort(bosses, byGain)
    table.sort(reps, byGain)
    -- (1.7.0) crafted upgrades ((2.2.0) TRC's item database), not already listed above
    local crafts = {}
    if TRM.Craft then
        for _, c in ipairs((TRM.Craft:Upgrades(ahead))) do
            if not seen[c.it.id] then
                seen[c.it.id] = true
                crafts[#crafts + 1] = { it = c.it, gain = c.gain, slot = c.it.equipLoc and _G[c.it.equipLoc] or "", craft = c }
            end
        end
    end
    return quests, bosses, crafts, reps
end

-------------------------------------------------------------------------------
-- (1.8.9) Reputation rewards. (2.2.0) From TRC's own item database: the
-- faction, the standing the item needs (the game's 1-8, 5 = Friendly) and the
-- quartermaster selling it (name and zone; the database has no coordinates).
-- The other faction's rewards are left out.
-------------------------------------------------------------------------------
local Rep = {}
TRM.Rep = Rep

function Rep:Available()
    return TRM.ItemSource ~= nil and TRM.ItemSource:Available()
end

-- itemID -> { faction, factionID, rank (game standing 1-8 needed), vendors = { {name, zone, zoneId} } } or nil
local repCache = {}
TRM.memCaches["Reputation rewards"] = { function() return repCache end, function() wipe(repCache) end }
function Rep:ForItem(id)
    if not id or not self:Available() then return nil end
    local hit = repCache[id]
    if hit ~= nil then return hit or nil end
    local IS = TRM.ItemSource
    local r = IS:List(id, "rep")[1]
    if not r then
        repCache[id] = false
        return nil
    end
    local vendors = {}
    for _, v in ipairs(IS:List(id, "vendor")) do
        vendors[#vendors + 1] = { name = v.npc, zone = v.zone, zoneId = v.zoneId, npcId = v.npcId }
    end
    local e = { faction = r.faction or ("#" .. tostring(r.factionId)), factionID = r.factionId, rank = r.level, vendors = vendors }
    repCache[id] = e
    return e
end

-- the game's name for a standing (1-8), in the client's language
function Rep.StandingName(st)
    local g = st and rawget(_G, "FACTION_STANDING_LABEL" .. st)
    if type(g) == "string" then return g end
    local EN = { "Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honored", "Revered", "Exalted" }
    return EN[st or 0] or "?"
end

-- your standing with a faction now (1-8), or nil
function Rep.Yours(factionID)
    if C_Reputation and C_Reputation.GetFactionDataByID then
        local ok, d = pcall(C_Reputation.GetFactionDataByID, factionID)
        if ok and type(d) == "table" and d.reaction and d.reaction > 0 then return d.reaction end
    end
    if GetFactionInfoByID then
        local ok, _, _, st = pcall(GetFactionInfoByID, factionID)
        if ok and st then return st end
    end
    return nil
end

-- "Honored with Darkspear Raiders (you: Friendly)" and "Creeg Bothunk, The Barrens"
function Rep.Lines(e)
    local yours = e.factionID and Rep.Yours(e.factionID)
    local need = string.format(L2("%s with %s", "%s com %s"), Rep.StandingName(e.rank), e.faction or "?")
    local you
    if yours and e.rank then
        you = yours >= e.rank and L2("|cff7fd99ayou have it|r", "|cff7fd99avocê já tem|r")
            or string.format(L2("you: %s", "você: %s"), Rep.StandingName(yours))
    end
    local v = e.vendors and e.vendors[1]
    local at = v and (v.name or "?") .. (v.zone and (", " .. v.zone) or "") or nil
    return need .. (you and (" (" .. you .. ")") or ""), at, (yours and e.rank and yours >= e.rank) or false
end

-- (2.2.0) the quartermaster's zone on your world map (no pin: TRC's data
-- has no coordinates)
function Rep.ShowVendor(e)
    local v = e and e.vendors and e.vendors[1]
    if not v then return false end
    TRM:Print(string.format(L2("|cffffd100%s|r is in %s.", "|cffffd100%s|r fica em %s."), v.name or "?", v.zone or L2("an unknown place", "um local desconhecido")))
    local uiMap = v.zoneId and UiMapForArea(v.zoneId)
    if type(uiMap) == "number" and OpenWorldMap then
        pcall(OpenWorldMap, uiMap)
        return true
    end
    return false
end

TRM.loadedFiles = TRM.loadedFiles or {}
TRM.loadedFiles["QuestSource.lua"] = true
