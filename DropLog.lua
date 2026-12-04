-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...

-------------------------------------------------------------------------------
-- (2.2.0) Drop log: TRC measures drop chances itself instead of reading
-- another add-on's numbers. Every corpse you loot counts once as a looted
-- kill of its NPC, and every item seen in it once per corpse. Saved for the
-- whole account:
--   TRM.db.dropLog = { [npcId] = { n = looted kills, name = "Kroog", items = { [itemId] = times seen } } }
-- A chance is only ever "seen in X of N looted kills": with no kills logged
-- there is no number. Corpses with nothing to loot never open a loot window,
-- so they aren't counted (the chance reads a little high early on).
-------------------------------------------------------------------------------
local DL = {}
TRM.DropLog = DL

local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

DL.MAX_ITEMS = 60          -- items kept per NPC (a boss drops far fewer)
DL.MAX_NPCS = 3000         -- NPCs kept in all (new ones past this are skipped)

local function Log()
    if not TRM.db then return nil end
    if type(TRM.db.dropLog) ~= "table" then TRM.db.dropLog = {} end
    return TRM.db.dropLog
end

local function Norm(s)
    if TRM.ItemSource then return TRM.ItemSource.Norm(s) end
    return tostring(s or ""):lower()
end

-- "Creature-0-1-2-3-4567-89AB" -> 4567 (creatures and vehicles only)
function DL.NpcIdFromGUID(guid)
    if type(guid) ~= "string" then return nil end
    local kind, _, _, _, _, id = strsplit("-", guid)
    if kind ~= "Creature" and kind ~= "Vehicle" then return nil end
    return tonumber(id)
end

-- the name of the looted unit, when you have it targeted or under the mouse
local function NameFor(guid)
    for _, unit in ipairs({ "target", "mouseover", "focus" }) do
        local ok, g = pcall(UnitGUID, unit)
        if ok and g == guid then
            local name = UnitName(unit)
            if type(name) == "string" and name ~= "" then return name end
        end
    end
    return nil
end

local function ItemIdFromLink(link)
    return type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
end

-- corpses already counted this session (a reopened loot window, or
-- LOOT_READY then LOOT_OPENED for the same corpse); kept small
local counted, countedN = {}, 0
-- when you last finished skinning / herb gathering / mining: that loot window
-- is a gathering, not a kill's drops
local gatheredAt = 0
local GATHER_SPELLS = { 8613, 2366, 2575 }   -- Skinning, Herb Gathering, Mining (any rank shares the name)
local gatherNames
local function IsGathering(spellId)
    if not gatherNames then
        gatherNames = {}
        for _, id in ipairs(GATHER_SPELLS) do
            local n = GetSpellInfo and GetSpellInfo(id)
            if n then gatherNames[n] = true end
        end
    end
    local n = spellId and GetSpellInfo and GetSpellInfo(spellId)
    return n and gatherNames[n] or false
end
-- names the log learned -> npc ids, built again after a new name is saved
local byName

local function Entry(log, npcId)
    local e = log[npcId]
    if e then return e end
    local n = 0
    for _ in pairs(log) do
        n = n + 1
        if n >= DL.MAX_NPCS then return nil end
    end
    e = { n = 0, items = {} }
    log[npcId] = e
    return e
end

-- Reads the open loot window: which corpses, which items.
function DL:OnLoot()
    local log = Log()
    if not (log and GetNumLootItems and GetLootSourceInfo) then return end
    if GetTime() - gatheredAt < 3 then return end        -- skinning etc., not a kill
    local fresh = {}            -- guid -> { npc, items = {itemId = true} }
    for slot = 1, GetNumLootItems() do
        local src = { GetLootSourceInfo(slot) }
        local itemId = GetLootSlotLink and ItemIdFromLink(GetLootSlotLink(slot))
        -- sources come in pairs: guid, quantity, guid, quantity...
        for i = 1, #src, 2 do
            local guid = src[i]
            if type(guid) == "string" and not counted[guid] then
                local npc = DL.NpcIdFromGUID(guid)
                if npc then
                    local f = fresh[guid]
                    if not f then
                        f = { npc = npc, items = {} }
                        fresh[guid] = f
                    end
                    if itemId then f.items[itemId] = true end
                end
            end
        end
    end
    for guid, f in pairs(fresh) do
        counted[guid] = true
        countedN = countedN + 1
        local e = Entry(log, f.npc)
        if e then
            e.n = (e.n or 0) + 1
            e.items = e.items or {}
            if not e.name then
                e.name = NameFor(guid)
                if e.name then byName = nil end
            end
            local kept = 0
            for _ in pairs(e.items) do kept = kept + 1 end
            for itemId in pairs(f.items) do
                if e.items[itemId] then
                    e.items[itemId] = e.items[itemId] + 1
                elseif kept < DL.MAX_ITEMS then
                    e.items[itemId] = 1
                    kept = kept + 1
                end
            end
        end
    end
    if countedN > 400 then counted, countedN = {}, 0 end
end

-------------------------------------------------------------------------------
-- Reading the log
-------------------------------------------------------------------------------
-- pct, kills, times seen for one NPC; nil when it has no looted kills yet
function DL:Chance(npcId, itemId)
    local log = Log()
    local e = log and npcId and log[npcId]
    if not (e and (e.n or 0) > 0) then return nil end
    local seen = e.items and e.items[itemId] or 0
    return seen / e.n * 100, e.n, seen
end

-- every NPC id known for a name: TRC's item database, plus the ones the log
-- learned from a looted unit with that name
function DL:NpcIdsFor(name)
    local out, seen = {}, {}
    if not name then return out end
    if TRM.ItemSource then
        for _, id in ipairs(TRM.ItemSource:NpcIdsByName(name)) do
            if not seen[id] then seen[id] = true out[#out + 1] = id end
        end
    end
    local log = Log()
    if log and not byName then
        byName = {}
        for id, e in pairs(log) do
            if type(e) == "table" and type(e.name) == "string" then
                local k = Norm(e.name)
                byName[k] = byName[k] or {}
                table.insert(byName[k], id)
            end
        end
    end
    for _, id in ipairs(byName and byName[Norm(name)] or {}) do
        if not seen[id] then
            seen[id] = true
            out[#out + 1] = id
        end
    end
    return out
end

-- All looted kills of a boss by name (its NPC ids added up):
-- kills, { [itemId] = times seen }; kills = 0 when none
function DL:ForName(name)
    local log = Log()
    local kills, items = 0, {}
    if not log then return 0, items end
    for _, id in ipairs(self:NpcIdsFor(name)) do
        local e = log[id]
        if type(e) == "table" and (e.n or 0) > 0 then
            kills = kills + e.n
            for item, c in pairs(e.items or {}) do items[item] = (items[item] or 0) + c end
        end
    end
    return kills, items
end

-- pct, kills, times seen for a boss by name; nil when no kills are logged
function DL:ChanceByName(name, itemId)
    local kills, items = self:ForName(name)
    if kills == 0 then return nil end
    local seen = items[itemId] or 0
    return seen / kills * 100, kills, seen
end

-- "measured: 3 of 20 kills" / "no kills logged yet"
function DL.Text(kills, seen)
    if not kills or kills == 0 then return L2("no kills logged yet", "nenhuma morte registrada ainda") end
    return string.format(L2("measured: %d of %d kills", "medido: %d de %d mortes"), seen or 0, kills)
end

-------------------------------------------------------------------------------
function DL:Init()
    if self.frame then return end
    local f = CreateFrame("Frame")
    pcall(f.RegisterEvent, f, "LOOT_READY")
    pcall(f.RegisterEvent, f, "LOOT_OPENED")
    if not pcall(f.RegisterUnitEvent, f, "UNIT_SPELLCAST_SUCCEEDED", "player") then
        pcall(f.RegisterEvent, f, "UNIT_SPELLCAST_SUCCEEDED")
    end
    f:SetScript("OnEvent", function(_, event, unit, _, spellId)
        if event == "UNIT_SPELLCAST_SUCCEEDED" then
            if unit == "player" and IsGathering(spellId) then gatheredAt = GetTime() end
            return
        end
        TRM:Safe("drop log", DL.OnLoot, DL)
    end)
    self.frame = f
end

TRM.loadedFiles = TRM.loadedFiles or {}
TRM.loadedFiles["DropLog.lua"] = true
