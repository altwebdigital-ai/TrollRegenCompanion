-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...

-------------------------------------------------------------------------------
-- (2.1.0) Warrior tank items for the BiS Set tab's two tank sets:
--   Gold farm       Spirit, HP5 and Defense count double: room after room, solo
--   Raid / Dungeon  your Tank weights; Spirit and HP5 count a quarter
-- The Spirit gear list only holds items with Spirit or HP5, so the tank picks
-- below are added to it. Only item IDs live here: stats, names and slots come
-- from the game itself (GetItemInfo / GetItemStats).
--
-- Sources:
--  * wowsims (github.com/wowsims/forever, ui/specs/warrior/protection/gear_sets),
--    Protection Warrior presets: P1 BiS, Pre-raid, Pre-BiS balanced and
--    offensive. Read on 2026-12-04.
--  * KallTorak's "Onde fica cada item" item guide (researched 2026-03-12):
--    his level 60 picks and the level 44-45 ones. Items whose ID could not be
--    confirmed are left out (Garrett Family Crest, Ankh of Life, Vanguard
--    Legplates, Toy Soldier, Bloodsport Band).
--  * Live, only when those add-ons are on and share their data:
--    NaowhForever's Protection Warrior pre-raid list, OneForAll's pre-raid
--    list. Read at runtime, never copied here.
-------------------------------------------------------------------------------
local T = {}
TRM.TankBis = T

-- head, neck, shoulder, back, chest, wrist, hands, waist, legs, feet,
-- ring, ring, trinket, trinket, main hand, off hand, ranged (wowsims' order)
T.WOWSIMS = {
    { key = "p1", label = "wowsims P1", raid = true, ids = { 12620, 18404, 12625, 10148, 11604, 16735, 16737, 13077, 12619, 13070, 18879, 15855, 10659, 10779, 12774, 16998, 16996 } },
    { key = "preraid", label = "wowsims Pre-raid", ids = { 12620, 22150, 12625, 10148, 11604, 16735, 16737, 13077, 12619, 13070, 272409, 15855, 10659, 10779, 12774, 16998, 16996 } },
    { key = "prebis", label = "wowsims Pre-BiS", ids = { 12640, 275736, 226867, 272415, 226862, 226865, 226870, 272403, 13498, 287033, 272408, 19325, 272437, 18466, 11684, 19321, 18323 } },
    { key = "prebisOff", label = "wowsims Pre-BiS (offensive)", ids = { 12640, 15411, 287022, 272414, 226862, 12936, 226861, 276742, 13498, 287033, 272408, 19325, 272437, 22321, 11684, 19321, 18323 } },
}

-- KallTorak's guide: Helm of Valor, Fury Visor, Lifeblood Amulet, Big Bad
-- Pauldrons, Fluctuating Cloak, Burnished Pridescales, Bracers of Heroism,
-- Lightforge Gauntlets, Belt of Heroism, Girdle of Extracted Answers,
-- Silvershell Leggings, Direwing Legguards, Silverrune Greaves, Necromantic
-- Band, Frostwolf Insignia Rank 6, Mirah's Song, Thrash Blade, Runeblade of
-- Baron Rivendare, Flightblade Throwing Axe
T.KALLTORAK = { 16731, 20521, 9641, 9476, 18382, 280073, 226863, 16724, 226864, 276742,
    10633, 13075, 277242, 18760, 17909, 15806, 17705, 13505, 13173 }

-- id -> { "wowsims P1", "KallTorak", ... }: built once, again when a live list shows up
-- raidOnly[id]: listed only by a raid-phase list (wowsims "P1" is phase 1
-- raid gear), so it hides with the "Include raids" switch off like raid loot
local labels, liveSig, raidOnly

local function Add(map, id, label)
    if type(id) ~= "number" then return end
    id = math.abs(id)              -- OneForAll marks the slot's own pick with a minus
    if id == 0 then return end
    map[id] = map[id] or {}
    for _, l in ipairs(map[id]) do
        if l == label then return end
    end
    table.insert(map[id], label)
end

-- NaowhForever: _G.NaowhForever.BiSData.specs[i] = { key = "protection-warrior", preRaid = { [invSlot] = { ids } } }
local function NaowhList()
    local nf = _G.NaowhForever
    local specs = type(nf) == "table" and type(nf.BiSData) == "table" and nf.BiSData.specs
    if type(specs) ~= "table" then return nil end
    for _, s in ipairs(specs) do
        if type(s) == "table" and s.key == "protection-warrior" and type(s.preRaid) == "table" then
            return s.preRaid
        end
    end
end

-- OneForAll, only if it shares its lists: BIS_LISTS.WARRIOR.Protection.preraid[slot] = { ids }
local function OneForAllList()
    local o = _G.OneForAll
    local b = type(o) == "table" and type(o.BIS_LISTS) == "table" and o.BIS_LISTS.WARRIOR
    local p = type(b) == "table" and type(b.Protection) == "table" and b.Protection.preraid
    return type(p) == "table" and p or nil
end

function T:Labels()
    local naowh, ofa = NaowhList(), OneForAllList()
    local sig = (naowh and "n" or "") .. (ofa and "o" or "")
    if labels and sig == liveSig then return labels end
    local map, notRaid = {}, {}
    for _, set in ipairs(T.WOWSIMS) do
        for _, id in ipairs(set.ids) do
            Add(map, id, set.label)
            if not set.raid then notRaid[id] = true end
        end
    end
    for _, id in ipairs(T.KALLTORAK) do notRaid[id] = true end
    for _, id in ipairs(T.KALLTORAK) do Add(map, id, "KallTorak") end
    -- live lists: the slot's own pick and the next two alternatives
    if naowh then
        for _, list in pairs(naowh) do
            if type(list) == "table" then
                for i = 1, math.min(3, #list) do
                    Add(map, list[i], "Naowh")
                    if type(list[i]) == "number" then notRaid[math.abs(list[i])] = true end
                end
            end
        end
    end
    if ofa then
        for _, list in pairs(ofa) do
            if type(list) == "table" then
                for i = 1, math.min(3, #list) do
                    Add(map, list[i], "OneForAll")
                    if type(list[i]) == "number" then notRaid[math.abs(list[i])] = true end
                end
            end
        end
    end
    raidOnly = {}
    for id in pairs(map) do
        if not notRaid[id] then raidOnly[id] = true end
    end
    labels, liveSig = map, sig
    return map
end

-- "wowsims P1, KallTorak" for an item, or nil
function T:LabelFor(id)
    local l = id and self:Labels()[id]
    return l and table.concat(l, ", ") or nil
end

-- Built items, kept: an item's stats never change. Score is worked out by
-- whoever ranks them (weights can change).
local built = {}

local function Build(id)
    local b = built[id]
    if b ~= nil then return b end
    local _, link = TRM.API.GetItemInfo(id)
    if not link then return nil, "notready" end
    local it, pools = TRM:MakeItem(id, {})
    if not it then
        if pools == "notready" then return nil, "notready" end
        built[id] = false           -- not for a warrior: don't ask again
        return false
    end
    local st = TRM:LinkStatsRaw(link)
    for _, k in ipairs({ "spi", "sta", "str", "agi", "armor", "hp5", "hit", "crit", "def", "hitPct", "critPct",
        "dps", "ap", "dodgePct", "parryPct", "blockPct", "blockValue" }) do
        it[k] = st[k] or 0
    end
    local kn = TRM.KnownItems and TRM.KnownItems[id]
    it.source = TRM.SourceFor(id, it.bind) or (kn and kn.source) or nil
    it.pools = pools
    it.score = TRM:ItemScore(it)
    built[id] = it
    return it
end

-- Every listed tank item for a gear pool ("Head", "Finger", "OneHand"...),
-- plus how many are still on their way from the game.
function T:ForPool(pool)
    local out, pending = {}, 0
    local BK = TRM.BookUI
    local raids = TRM:GearSettings().raids
    for id in pairs(self:Labels()) do
        local it, why
        if raidOnly[id] and not raids then
            it = nil                      -- raid gear, "Include raids" off
        elseif BK and BK.ItemFailed and BK.ItemFailed(id) then
            it = nil                      -- the game doesn't know this ID: stop waiting for it
        else
            it, why = Build(id)
        end
        if it then
            for _, p in ipairs(it.pools) do
                if p == pool then
                    out[#out + 1] = it
                    break
                end
            end
        elseif why == "notready" then
            pending = pending + 1
            if BK and BK.WaitItem then BK.WaitItem(id) end    -- redraws when it arrives
        end
    end
    return out, pending
end

-- After the gear settings change (mail / leather caps): build again.
function T:Reset()
    wipe(built)
    labels = nil
end
