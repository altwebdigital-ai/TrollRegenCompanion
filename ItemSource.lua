-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
TRM.memMarks = TRM.memMarks or {}     -- (2.5.7) Lua memory while the files load (TRM:MemReport)
TRM.memMarks[#TRM.memMarks + 1] = { "Locale + ItemDB + TankItems", collectgarbage("count") }

-------------------------------------------------------------------------------
-- (2.2.0) Where an item comes from, read from TRC's own item database
-- (Data/ItemDB.lua, generated from wowsims' MIT data). TRC no longer asks
-- any other add-on: quests, recipes, reputation, vendors and boss drops all
-- come from here.
--
--   IS:Get(id)   -> list of { kind = "drop" | "quest" | "vendor" | "craft" | "rep" | "pvp", ... }
--   IS:List(id, kind) -> the entries of one kind you can get (your faction first)
--   IS:Kind(id)  -> "quest" / "craft" / "rep" / "drop" / "vendor" / "pvp" / nil
--   IS:Text(id)  -> one short line ("Quest: Sweet Amber (Westfall)")
--
-- Quest, vendor and reputation entries carry a side (0 both, 1 Alliance,
-- 2 Horde): the other faction's entries are left out, yours come first.
-------------------------------------------------------------------------------
local IS = {}
TRM.ItemSource = IS

local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

-- Names compared loosely: case, punctuation and a leading "The" don't matter.
function IS.Norm(s)
    s = tostring(s or ""):lower():gsub("^the ", ""):gsub("[^%w]", "")
    return s
end

local function DB()
    local db = TRM.ItemDB
    if type(db) == "table" and type(db.items) == "table" then return db end
end

function IS:Available()
    return DB() ~= nil
end

-- 1 Alliance, 2 Horde, nil when the game hasn't said yet
local mySide
local function MySide()
    if mySide then return mySide end
    local f = UnitFactionGroup and UnitFactionGroup("player")
    if f == "Alliance" then mySide = 1 elseif f == "Horde" then mySide = 2 end
    return mySide
end
IS.MySide = MySide

-- side 0 / nil = both factions; unknown player faction: everything passes
local function SideOK(side)
    local me = MySide()
    return not side or side == 0 or not me or side == me
end
IS.SideOK = SideOK

-- The zone's name: our database first, else the game's own area name.
function IS.ZoneName(zoneId)
    if not zoneId or zoneId == 0 then return nil end
    local db = DB()
    local z = db and db.zones and db.zones[zoneId]
    if z then return z end
    if C_Map and C_Map.GetAreaInfo then
        local ok, name = pcall(C_Map.GetAreaInfo, zoneId)
        if ok and type(name) == "string" and name ~= "" then return name end
    end
    return nil
end

function IS.NpcName(npcId)
    local db = DB()
    local n = db and db.npcs and db.npcs[npcId]
    return n and n[1] or nil
end

function IS.NpcZone(npcId)
    local db = DB()
    local n = db and db.npcs and db.npcs[npcId]
    return n and n[2] or nil
end

function IS.FactionName(factionId)
    local db = DB()
    return db and db.factions and db.factions[factionId] or nil
end

function IS.ProfessionName(index)
    local db = DB()
    return db and db.professions and db.professions[index] or nil
end

-- Portuguese names of the professions (the game's own pt-BR words)
IS.PROF_PT = {
    Alchemy = "Alquimia", Blacksmithing = "Ferraria", Enchanting = "Encantamento", Engineering = "Engenharia",
    Herbalism = "Herborismo", Inscription = "Escrivania", Jewelcrafting = "Joalheria", Leatherworking = "Couraria",
    Mining = "Mineração", Skinning = "Esfolamento", Tailoring = "Alfaiataria",
}

-------------------------------------------------------------------------------
-- Parsing: the flat list of one item into entries, kept once parsed
-------------------------------------------------------------------------------
local cache = {}
local index
TRM.memCaches = TRM.memCaches or {}     -- (2.5.7) name -> { get, clear }: TRM:MemReport and Optimize now
TRM.memCaches["Item sources (parsed)"] = { function() return cache end, function() wipe(cache) end }
TRM.memCaches["Item sources (indexes)"] = { function() return index end, function() index = nil end }

function IS:Get(id)
    if type(id) ~= "number" then return {} end
    local hit = cache[id]
    if hit then return hit end
    local db = DB()
    local raw = db and db.items[id]
    local out = {}
    if type(raw) == "table" then
        local i, n = 1, #raw
        while i <= n do
            local k = raw[i]
            if k == "d" then
                local npcId, zoneId = raw[i + 1], raw[i + 2]
                out[#out + 1] = { kind = "drop", npcId = npcId, npc = IS.NpcName(npcId), zoneId = zoneId }
                i = i + 3
            elseif k == "w" then
                out[#out + 1] = { kind = "drop", world = true, zoneId = raw[i + 1], what = raw[i + 2] }
                i = i + 3
            elseif k == "q" then
                out[#out + 1] = { kind = "quest", questId = raw[i + 1], name = raw[i + 2], zoneId = raw[i + 3], side = raw[i + 4] }
                i = i + 5
            elseif k == "v" then
                out[#out + 1] = { kind = "vendor", npcId = raw[i + 1], npc = raw[i + 2], zoneId = raw[i + 3], side = raw[i + 4] }
                i = i + 5
            elseif k == "c" then
                out[#out + 1] = { kind = "craft", profIndex = raw[i + 1], profession = IS.ProfessionName(raw[i + 1]), spellId = raw[i + 2] }
                i = i + 3
            elseif k == "r" then
                out[#out + 1] = { kind = "rep", factionId = raw[i + 1], faction = IS.FactionName(raw[i + 1]), level = raw[i + 2], side = raw[i + 3] }
                i = i + 4
            elseif k == "p" then
                out[#out + 1] = { kind = "pvp" }
                i = i + 1
            else
                break                 -- an unknown letter: stop rather than misread the rest
            end
        end
    end
    for _, e in ipairs(out) do e.zone = IS.ZoneName(e.zoneId) end
    cache[id] = out
    return out
end

-- The entries of one kind you can get: the other faction's left out, your
-- faction's own entries before the shared ones.
function IS:List(id, kind)
    local mine, both = {}, {}
    for _, e in ipairs(self:Get(id)) do
        if e.kind == kind and SideOK(e.side) then
            if e.side and e.side ~= 0 then mine[#mine + 1] = e else both[#both + 1] = e end
        end
    end
    for _, e in ipairs(both) do mine[#mine + 1] = e end
    return mine
end

-- The main way to get an item, for filters: a sure source first.
local ORDER = { "quest", "craft", "rep", "drop", "vendor", "pvp" }
function IS:Kind(id)
    for _, k in ipairs(ORDER) do
        if #self:List(id, k) > 0 then return k end
    end
    return nil
end

-- true when every drop of the item is a world drop (no boss, no dungeon)
function IS:WorldDropOnly(id)
    local any = false
    for _, e in ipairs(self:List(id, "drop")) do
        if not (e.world and (e.zoneId or 0) == 0) then return false end
        any = true
    end
    return any
end

-------------------------------------------------------------------------------
-- Text
-------------------------------------------------------------------------------
local WHAT = {
    ["Trash"] = { "trash mobs", "mobs comuns" },
    ["World Drop"] = { "world drop", "drop do mundo" },
    ["Multiple NPCs"] = { "several mobs", "vários mobs" },
}

function IS.StandingName(level)
    local g = level and rawget(_G, "FACTION_STANDING_LABEL" .. level)
    if type(g) == "string" then return g end
    local db = DB()
    return db and db.repLevels and db.repLevels[level or 0] or "?"
end

function IS.ProfName(prof)
    if not prof then return "?" end
    return L2(prof, IS.PROF_PT[prof] or prof)
end

-- One entry as a short line.
function IS.EntryText(e)
    if not e then return nil end
    if e.kind == "quest" then
        return string.format(L2("Quest: %s", "Missão: %s"), e.name or "?") .. (e.zone and (" (" .. e.zone .. ")") or "")
    elseif e.kind == "drop" then
        if e.world then
            local w = WHAT[e.what or ""]
            local what = w and L2(w[1], w[2]) or e.what or "?"
            if (e.zoneId or 0) == 0 or not e.zone then
                return L2("Drop: ", "Drop: ") .. what
            end
            return string.format(L2("Drop: %s, %s", "Drop: %s, %s"), what, e.zone)
        end
        return string.format(L2("Drop: %s", "Drop: %s"), e.npc or (L2("NPC ", "NPC ") .. tostring(e.npcId)))
            .. (e.zone and (", " .. e.zone) or "")
    elseif e.kind == "vendor" then
        return string.format(L2("Sold by %s", "Vendido por %s"), e.npc or "?") .. (e.zone and (", " .. e.zone) or "")
    elseif e.kind == "craft" then
        return IS.ProfName(e.profession)
    elseif e.kind == "rep" then
        return (e.faction or "?") .. " - " .. IS.StandingName(e.level)
    elseif e.kind == "pvp" then
        return L2("PvP reward", "Recompensa de PvP")
    end
    return nil
end

function IS:Text(id)
    local k = self:Kind(id)
    if not k then return nil end
    local list = self:List(id, k)
    -- a boss before a "several mobs" line
    if k == "drop" then
        for _, e in ipairs(list) do
            if not e.world then return IS.EntryText(e) end
        end
    end
    return IS.EntryText(list[1])
end

-------------------------------------------------------------------------------
-- Indexes over the whole database, built once on first use
-------------------------------------------------------------------------------
function IS:Index()
    if index then return index end
    local db = DB()
    if not db then return nil end
    local byNpc, byZone, dropZone, crafted, npcByName = {}, {}, {}, {}, {}
    local function AddDrop(z, id)
        local t = dropZone[z]
        if not t then
            t = {}
            dropZone[z] = t
        end
        if t[#t] ~= id then t[#t + 1] = id end
    end
    for id, raw in pairs(db.items) do
        local i, n = 1, #raw
        while i <= n do
            local k = raw[i]
            if k == "d" then
                local npc = raw[i + 1]
                byNpc[npc] = byNpc[npc] or {}
                table.insert(byNpc[npc], id)
                AddDrop(raw[i + 2], id)
                i = i + 3
            elseif k == "w" then
                local z = raw[i + 1]
                byZone[z] = byZone[z] or {}
                table.insert(byZone[z], id)
                AddDrop(z, id)
                i = i + 3
            elseif k == "q" or k == "v" then
                i = i + 5
            elseif k == "c" then
                if not crafted[id] then crafted[id] = { prof = IS.ProfessionName(raw[i + 1]), spellId = raw[i + 2] } end
                i = i + 3
            elseif k == "r" then
                i = i + 4
            elseif k == "p" then
                i = i + 1
            else
                break
            end
        end
    end
    for npcId, t in pairs(db.npcs or {}) do
        local key = IS.Norm(t[1])
        npcByName[key] = npcByName[key] or {}
        table.insert(npcByName[key], npcId)
    end
    index = { byNpc = byNpc, byZone = byZone, dropZone = dropZone, crafted = crafted, npcByName = npcByName }
    return index
end

-- NPC ids with this name (loose match), or {}
function IS:NpcIdsByName(name)
    local x = self:Index()
    return x and x.npcByName[IS.Norm(name)] or {}
end

-- items an NPC drops, or {}
function IS:ItemsForNpc(npcId)
    local x = self:Index()
    return x and x.byNpc[npcId] or {}
end

-- items dropped by "trash" / "several mobs" in a zone, or {}
function IS:ItemsForZone(zoneId)
    local x = self:Index()
    return x and x.byZone[zoneId] or {}
end

-- every item dropped in a zone (bosses and trash), or {}
function IS:ItemsDroppedInZone(zoneId)
    local x = self:Index()
    return x and x.dropZone[zoneId] or {}
end

-- zone ids whose name matches (loosely): "Hall of Thanes" = "The Hall of Thanes"
function IS:ZoneIdsByName(name)
    local db = DB()
    local out = {}
    if not (db and name) then return out end
    local want = IS.Norm(name)
    for zid, zname in pairs(db.zones or {}) do
        if IS.Norm(zname) == want then out[#out + 1] = zid end
    end
    return out
end

-- every crafted item: { [itemId] = { prof = "Blacksmithing", spellId } }
function IS:Crafted()
    local x = self:Index()
    return x and x.crafted or {}
end

TRM.loadedFiles = TRM.loadedFiles or {}
TRM.loadedFiles["ItemSource.lua"] = true
