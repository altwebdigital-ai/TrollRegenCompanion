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
local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end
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
        local e = { id = qid, name = Call(Quest, "name", qid) or (L2("Quest ", "Missão ") .. qid),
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
        -- (1.8.9) the chain behind it: how many quests, and where it begins
        local chain = Q:Chain(qid)
        if #chain > 1 then
            e.chain = #chain
            local first = chain[1]
            local f = { id = first, name = Call(Quest, "name", first) or (L2("Quest ", "Missão ") .. first),
                level = Call(Quest, "questLevel", first) }
            local fsb = Call(Quest, "startedBy", first) or {}
            local fNpc = type(fsb[1]) == "table" and fsb[1][1]
            local fObj = type(fsb[2]) == "table" and fsb[2][1]
            if fNpc then
                f.starterKind, f.starterId, f.starter = "npc", fNpc, Call(Npc, "name", fNpc)
                f.zone, f.x, f.y, f.areaId = FirstSpawn(Call(Npc, "spawns", fNpc))
            elseif fObj then
                f.starterKind, f.starterId, f.starter = "object", fObj, Call(Obj, "name", fObj)
                f.zone, f.x, f.y, f.areaId = FirstSpawn(Call(Obj, "spawns", fObj))
            end
            e.first = f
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

-- (1.8.9) The quests before this one, oldest first, this one last: Questie's
-- preQuestSingle (any one of them) / preQuestGroup (all of them); the first
-- listed is followed. At most 15 steps, never a loop.
local chainCache = {}
function Q:Chain(qid)
    if chainCache[qid] then return chainCache[qid] end
    local _, Quest = DB()
    local steps, seen, cur = { qid }, { [qid] = true }, qid
    while Quest and #steps < 15 do
        local pre = Call(Quest, "preQuestSingle", cur)
        if type(pre) ~= "table" or not pre[1] then pre = Call(Quest, "preQuestGroup", cur) end
        local p = type(pre) == "table" and pre[1]
        if type(p) ~= "number" or seen[p] then break end
        seen[p] = true
        table.insert(steps, 1, p)
        cur = p
    end
    chainCache[qid] = steps
    return steps
end

-- "Chain of 4 quests: begins with X - NPC, Zone (x, y)" or nil
function Q.ChainLine(e)
    if not (e and e.chain and e.first) then return nil end
    local f = e.first
    local s = string.format(L2("Chain of %d quests: begins with %s", "Cadeia de %d missões: começa com %s"), e.chain, f.name)
    if f.starter then
        s = s .. " - " .. f.starter
        local w = Q.Where(f)
        if w then s = s .. ", " .. w end
    end
    return s
end

-- "Zone (45.2, 61.0)"
function Q.Where(e)
    if not e.zone then return nil end
    if e.x then return string.format("%s (%.1f, %.1f)", e.zone, e.x, e.y) end
    return e.zone .. L2(" (inside the instance)", " (dentro da instância)")
end

-- One line: "Quest: Name (lvl 32) - starts with NPC, Zone (x, y)"
function Q.Line(e)
    local s = string.format(L2("Quest: %s%s", "Missão: %s%s"), e.name, e.level and (L2(" (lvl ", " (nível ") .. e.level .. ")") or "")
    if e.starter then
        s = s .. " - " .. (e.starterKind == "item" and L2("starts from the item ", "começa pelo item ") or L2("starts with ", "começa com ")) .. e.starter
        local w = Q.Where(e)
        if w then s = s .. ", " .. w end
    end
    -- (1.8.9) the last step of a chain says so (the tooltip says where it begins)
    if e.chain then s = s .. string.format(L2("  (last of a %d-quest chain)", "  (última de uma cadeia de %d)"), e.chain) end
    return s
end

-- Pin the quest giver on the world map through Questie (all its spawns).
-- Questie's zone helpers (area -> map, dungeon -> entrance), when loaded.
local function ZoneDB()
    local loader = rawget(_G, "QuestieLoader")
    if not loader then return nil end
    local ok, z = pcall(loader.ImportModule, loader, "ZoneDB")
    if ok and type(z) == "table" and z.GetUiMapIdByAreaId then return z end
end

-- The game's map for an area: Questie's table when it is ready, else the
-- zone map with the same name (the game's own map list).
local mapByName
local function UiMapForArea(Z, areaId)
    if Z then
        local ok, id = pcall(Z.GetUiMapIdByAreaId, Z, areaId)
        if ok and type(id) == "number" and id > 0 then return id end
    end
    local name = ZoneName(areaId)
    if not (name and C_Map and C_Map.GetMapChildrenInfo) then return nil end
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
    return mapByName[name:lower()]
end

-- Puts the game's own waypoint (map pin + the arrow on screen) on the quest
-- giver, or on the dungeon's entrance when the quest starts inside one.
function Q:ShowOnMap(e)
    if not (e and e.starterId) then return false end
    local Z = ZoneDB()
    local areaId, x, y, label = e.areaId, e.x, e.y, nil
    if Z and areaId and not x and Z.GetDungeonLocation then
        -- inside an instance: its entrance { {zoneAreaId, x, y}, ... }
        local ok, loc = pcall(Z.GetDungeonLocation, Z, areaId)
        local first = ok and type(loc) == "table" and loc[1]
        if type(first) == "table" and first[2] then
            areaId, x, y = first[1], first[2], first[3]
            label = string.format(L2("the entrance of %s (the quest starts inside)", "a entrada de %s (a missão começa lá dentro)"), e.zone or L2("the dungeon", "a masmorra"))
        end
    end
    local uiMap = areaId and UiMapForArea(Z, areaId)
    if type(uiMap) == "number" and x and y and C_Map and C_Map.SetUserWaypoint and UiMapPoint then
        local okP, point = pcall(UiMapPoint.CreateFromCoordinates, uiMap, x / 100, y / 100)
        if okP and point and pcall(C_Map.SetUserWaypoint, point) then
            if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
                pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
            end
            if OpenWorldMap then pcall(OpenWorldMap, uiMap) end
            local where = ZoneName(areaId) or e.zone or "?"
            TRM:Print(string.format(L2("waypoint set: %s - %s (%.1f, %.1f).", "ponto marcado: %s - %s (%.1f, %.1f)."), label or e.starter or e.name, where, x, y))
            return true
        end
    end
    -- no pin possible: at least say where it is, and open that zone's map
    local where = (label and ((ZoneName(areaId) or "?") .. (x and string.format(" (%.1f, %.1f)", x, y) or ""))) or Q.Where(e) or L2("location unknown", "local desconhecido")
    TRM:Print(string.format(L2("|cffffd100%s|r is in %s.", "|cffffd100%s|r fica em %s."), label or e.starter or e.name, where))
    if type(uiMap) == "number" and OpenWorldMap then pcall(OpenWorldMap, uiMap) end
    return false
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
                -- (1.8.9) a quartermaster's reward (OneForAll)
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
    table.sort(reps, byGain)
    -- (1.7.0) crafted upgrades (OneForAll's recipes), not already listed above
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
-- (1.8.9) Reputation rewards, read live from OneForAll (Smoergi): its armory
-- data lists each faction's quartermaster items with the standing they need
-- and the vendor's spot (built from the client's database, Wowhead Forever
-- and QuestieDB). Nothing is copied here; without OneForAll this is quiet.
-- OneForAll's item rank is 0-7 (4 = Friendly); the game's standing is 1-8.
-------------------------------------------------------------------------------
local Rep = {}
TRM.Rep = Rep

local function RepSource()
    local o = rawget(_G, "OneForAll")
    if type(o) == "table" and type(o.ARMORY_REPUTATION) == "table" then return o.ARMORY_REPUTATION end
end

function Rep:Available() return RepSource() ~= nil end

-- itemID -> { faction, factionID, rank (game standing 1-8 needed), vendors = { {name, zone, x, y, uiMapID} } }
function Rep:Index()
    if self.index then return self.index end
    local src = RepSource()
    if not src then return nil end
    local mine = UnitFactionGroup and UnitFactionGroup("player")
    local side = mine == "Horde" and "H" or (mine == "Alliance" and "A" or nil)
    local idx = {}
    for _, f in ipairs(src) do
        if type(f) == "table" and f.st ~= 0 and type(f.i) == "table" and (not f.side or not side or f.side == side) then
            local byNpc = {}
            for _, v in ipairs(type(f.v) == "table" and f.v or {}) do
                if type(v) == "table" and v[1] then byNpc[v[1]] = { name = v[2], uiMapID = v[3], x = v[4], y = v[5], zone = v[6] } end
            end
            for _, it in ipairs(f.i) do
                if type(it) == "table" and type(it[1]) == "number" and type(it[6]) == "number" then
                    local vendors = {}
                    for _, npc in ipairs(type(it[8]) == "table" and it[8] or {}) do
                        if byNpc[npc] then vendors[#vendors + 1] = byNpc[npc] end
                    end
                    local e = { faction = f.n, factionID = f.id, rank = it[6] + 1, kind = it[7], vendors = vendors }
                    if not idx[it[1]] then idx[it[1]] = e end
                    for _, variant in ipairs(type(it[9]) == "table" and it[9] or {}) do
                        if type(variant) == "number" and not idx[variant] then idx[variant] = e end
                    end
                end
            end
        end
    end
    self.index = idx
    return idx
end

function Rep:ForItem(id)
    local idx = id and self:Index()
    return idx and idx[id] or nil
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

-- "Honored with Darkspear Raiders (you: Friendly)" and "Creeg Bothunk, The Barrens (65, 34.4)"
function Rep.Lines(e)
    local yours = Rep.Yours(e.factionID)
    local need = string.format(L2("%s with %s", "%s com %s"), Rep.StandingName(e.rank), e.faction or "?")
    local you
    if yours then
        you = yours >= e.rank and L2("|cff7fd99ayou have it|r", "|cff7fd99avocê já tem|r")
            or string.format(L2("you: %s", "você: %s"), Rep.StandingName(yours))
    end
    local v = e.vendors[1]
    local at = v and (v.name or "?") .. (v.zone and (", " .. v.zone) or "") .. (v.x and string.format(" (%.1f, %.1f)", v.x, v.y) or "") or nil
    return need .. (you and (" (" .. you .. ")") or ""), at, yours and yours >= e.rank
end

-- the quartermaster on your map: the game's own waypoint and arrow
function Rep.ShowVendor(e)
    local v = e and e.vendors and e.vendors[1]
    if not v then return false end
    if v.uiMapID and v.x and C_Map and C_Map.SetUserWaypoint and UiMapPoint then
        local okP, point = pcall(UiMapPoint.CreateFromCoordinates, v.uiMapID, v.x / 100, v.y / 100)
        if okP and point and pcall(C_Map.SetUserWaypoint, point) then
            if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true) end
            if OpenWorldMap then pcall(OpenWorldMap, v.uiMapID) end
            TRM:Print(string.format(L2("waypoint set: %s - %s (%.1f, %.1f).", "ponto marcado: %s - %s (%.1f, %.1f)."), v.name or "?", v.zone or "?", v.x, v.y))
            return true
        end
    end
    TRM:Print(string.format(L2("|cffffd100%s|r is in %s.", "|cffffd100%s|r fica em %s."), v.name or "?", v.zone or L2("an unknown place", "um local desconhecido")))
    return false
end

TRM.loadedFiles = TRM.loadedFiles or {}
TRM.loadedFiles["QuestSource.lua"] = true
