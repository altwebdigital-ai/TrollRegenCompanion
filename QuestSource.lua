-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...

-- Where a quest reward comes from, read from Questie's database (the
-- QuestieDB add-on, built for WoW Forever) when it is installed: the quest,
-- its level, who starts it and where (zone and map coordinates), what it asks
-- for, and a "show on map" through Questie's own map pins.
--
-- Nothing here is copied from Questie or Wowhead: it asks the installed
-- add-on at run time. Without Questie, every call quietly returns nothing.

local Q = {}
TRM.Quest = Q

local cache = {}

local function DB()
    local item, quest, npc, obj = rawget(_G, "ItemDB"), rawget(_G, "QuestDB"), rawget(_G, "NpcDB"), rawget(_G, "ObjectDB")
    if type(item) == "table" and type(quest) == "table" and type(item.questRewards) == "function" then
        return item, quest, npc, obj
    end
end

function Q:Available()
    return DB() ~= nil
end

local function Call(t, field, id)
    local f = t and t[field]
    if type(f) ~= "function" then return nil end
    local ok, v = pcall(f, id)
    if ok then return v end
end

local function ZoneName(areaId)
    if C_Map and C_Map.GetAreaInfo then
        local ok, name = pcall(C_Map.GetAreaInfo, areaId)
        if ok and name and name ~= "" then return name end
    end
    return nil
end

-- The first spawn with real coordinates: zone name, x, y (0-100), areaId.
local function FirstSpawn(spawns)
    if type(spawns) ~= "table" then return nil end
    for areaId, pts in pairs(spawns) do
        local p = type(pts) == "table" and pts[1]
        if p and p[1] and p[1] >= 0 then
            return ZoneName(areaId), p[1], p[2], areaId
        end
    end
    -- only instance spawns ({-1, -1}): name the zone without coordinates
    for areaId in pairs(spawns) do
        return ZoneName(areaId), nil, nil, areaId
    end
end

-- Quests that reward this item, best first (closest to your level).
-- Each: { id, name, level, req, objectives = {lines}, starter, starterKind
-- ("npc" | "object" | "item"), starterId, zone, x, y, areaId, ender, enderZone }
function Q:ForItem(itemId)
    if not itemId then return {} end
    local hit = cache[itemId]
    if hit then return hit end
    local Item, Quest, Npc, Obj = DB()
    if not Item then return {} end
    local out = {}
    -- only quests you can take: Questie keeps the races and classes a quest
    -- allows as bit masks (0 or nil = everyone)
    local _, _, raceID = UnitRace("player")
    local _, _, classID = UnitClass("player")
    local band = bit and bit.band
    local function Allowed(mask, id)
        if not (band and type(mask) == "number" and mask > 0 and id) then return true end
        return band(mask, 2 ^ (id - 1)) ~= 0
    end
    for _, qid in ipairs(Call(Item, "questRewards", itemId) or {}) do
      if Allowed(Call(Quest, "requiredRaces", qid), raceID) and Allowed(Call(Quest, "requiredClasses", qid), classID) then
        local e = { id = qid, name = Call(Quest, "name", qid) or ("Quest " .. qid),
            level = Call(Quest, "questLevel", qid), req = Call(Quest, "requiredLevel", qid),
            objectives = Call(Quest, "objectivesText", qid) }
        local sb = Call(Quest, "startedBy", qid) or {}
        local npcId = type(sb[1]) == "table" and sb[1][1]
        local objId = type(sb[2]) == "table" and sb[2][1]
        local itemStart = type(sb[3]) == "table" and sb[3][1]
        if npcId then
            e.starterKind, e.starterId, e.starter = "npc", npcId, Call(Npc, "name", npcId)
            e.zone, e.x, e.y, e.areaId = FirstSpawn(Call(Npc, "spawns", npcId))
        elseif objId then
            e.starterKind, e.starterId, e.starter = "object", objId, Call(Obj, "name", objId)
            e.zone, e.x, e.y, e.areaId = FirstSpawn(Call(Obj, "spawns", objId))
        elseif itemStart then
            e.starterKind, e.starterId = "item", itemStart
            e.starter = Call(Item, "name", itemStart) or ("item " .. itemStart)
        end
        local fb = Call(Quest, "finishedBy", qid) or {}
        local endNpc = type(fb[1]) == "table" and fb[1][1]
        if endNpc and endNpc ~= npcId then
            e.ender = Call(Npc, "name", endNpc)
            e.enderZone = FirstSpawn(Call(Npc, "spawns", endNpc))
        end
        out[#out + 1] = e
      end
    end
    local lvl = UnitLevel("player")
    table.sort(out, function(a, b)
        return math.abs((a.level or lvl) - lvl) < math.abs((b.level or lvl) - lvl)
    end)
    cache[itemId] = out
    return out
end

-- "Zone (45.2, 61.0)"
function Q.Where(e)
    if not e.zone then return nil end
    if e.x then return string.format("%s (%.1f, %.1f)", e.zone, e.x, e.y) end
    return e.zone .. " (inside the instance)"
end

-- One line: "Quest: Name (lvl 32) - starts with NPC, Zone (x, y)"
function Q.Line(e)
    local s = string.format("Quest: %s%s", e.name, e.level and (" (lvl " .. e.level .. ")") or "")
    if e.starter then
        s = s .. " - " .. (e.starterKind == "item" and "starts from the item " or "starts with ") .. e.starter
        local w = Q.Where(e)
        if w then s = s .. ", " .. w end
    end
    return s
end

-- Pin the quest giver on the world map through Questie (all its spawns).
function Q:ShowOnMap(e)
    if not (e and e.starterId) then return false end
    local loader = rawget(_G, "QuestieLoader")
    local questie = rawget(_G, "Questie")
    if not (loader and questie and questie.API and questie.API.RegisterOnReady) then
        TRM:Print("Questie isn't loaded: " .. (Q.Where(e) or "location unknown") .. ".")
        return false
    end
    questie.API.RegisterOnReady(function()
        local ok, map = pcall(loader.ImportModule, loader, "QuestieMap")
        if not ok or type(map) ~= "table" then return end
        local title = e.name
        local body = string.format("Starts the quest %s (lvl %s) - reward for your wishlist", e.name, tostring(e.level or "?"))
        if e.starterKind == "npc" and map.ShowNPC then
            pcall(map.ShowNPC, map, e.starterId, nil, nil, title, body)
        elseif e.starterKind == "object" and map.ShowObject then
            pcall(map.ShowObject, map, e.starterId, nil, nil, title, body)
        end
    end)
    TRM:Print(string.format("%s marked on your map: %s.", e.starter or e.name, Q.Where(e) or "see the map"))
    return true
end

-- A Wowhead link to read comments and tips (Classic data; WoW Forever can differ).
function Q.WowheadURL(e)
    return "https://www.wowhead.com/classic/quest=" .. e.id
end

-------------------------------------------------------------------------------
-- Easy upgrades: items from the add-on's gear list that beat what you wear
-- (your weights), near your level, and come from a quest (guaranteed, per
-- Questie's database) or from a boss in the Dungeons tab. Nothing guessed:
-- an item only shows when its source is known.
-------------------------------------------------------------------------------
function TRM:EasyUpgrades()
    local index = self.BuildGearIndex and self:BuildGearIndex()
    if not index then return {}, {} end
    local level = UnitLevel("player")
    local eq = self:EquippedSpirit()
    local quests, bosses, seen = {}, {}, {}
    for _, slot in ipairs(TRM.Slots) do
        local src = index[slot.pool or slot.key] or {}
        local cur = eq[slot.key] and eq[slot.key].score or 0
        for _, it in ipairs(src) do
            if not seen[it.id] and it.level and it.level <= level + 2 and it.level >= level - 12
                and self:ItemTypeAllowed(it) and (it.score or 0) > cur + 0.5 then
                local e = { it = it, gain = it.score - cur, slot = slot.label }
                local q = Q:Available() and Q:ForItem(it.id)[1] or nil
                if q then
                    seen[it.id] = true
                    e.quest = q
                    quests[#quests + 1] = e
                else
                    local boss, dungeon = TRM.Wish and TRM.Wish:DropFor(it.id)
                    if boss and dungeon and level >= (dungeon.min or 0) - 3 and level <= (dungeon.max or 99) + 5 then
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
    return quests, bosses
end

TRM.loadedFiles = TRM.loadedFiles or {}
TRM.loadedFiles["QuestSource.lua"] = true
