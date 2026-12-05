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
--  (2.2.0) No other add-on is read any more: the live NaowhForever and
--  OneForAll lists are gone, TRC works alone on the two lists above.
-------------------------------------------------------------------------------
local T = {}
TRM.TankBis = T

-- head, neck, shoulder, back, chest, wrist, hands, waist, legs, feet,
-- ring, ring, trinket, trinket, main hand, off hand, ranged (wowsims' order)
T.WOWSIMS = {
    -- (2.3.2) the "P1" (phase 1 raid gear) list is gone: raid drops are not revealed yet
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

-- (2.4.2) MMONerds "Protection Warrior BiS Gear (WoW Forever)", pre-raid
-- list (mmonerds.com/guides/wow-forever-protection-warrior-bis/, updated
-- 28 Nov 2026, read 5 Dec 2026). { id, rank, offensive, faction }: rank as
-- the guide marks it (1 BiS, 2 Great, 3 Good, 4 Option); offensive = the
-- guide's "Offensive" pick; faction = only that side can earn it (the guide's
-- source is an Alliance reputation). Item IDs are the guide's own Wowhead
-- Forever links. Darkmoon Card: Maelstrom is listed, its deck is not.
T.MMONERDS = {
    { 12640, 1 }, { 22411, 2 }, { 226869, 2 }, { 226860, 2 },                       -- head
    { 19491, 1 }, { 22150, 2 }, { 15411, 2 }, { 275736, 2 },                         -- neck
    { 226867, 1 }, { 287022, 1, true }, { 12557, 2 }, { 20517, 2 },                  -- shoulders
    { 272415, 1 }, { 272414, 1, true }, { 18511, 2 }, { 13397, 3 },                  -- back
    { 12895, 1 }, { 226862, 1, true }, { 11726, 2 }, { 226872, 2 },                  -- chest
    { 226865, 1 }, { 12936, 1, true }, { 280010, 2 }, { 13400, 3 },                  -- wrists
    { 226870, 1 }, { 226861, 1, true }, { 14551, 1, true }, { 13162, 2 }, { 280086, 3 }, { 12639, 4 },   -- hands
    { 272403, 1 }, { 276742, 1, true }, { 13142, 2 }, { 226866, 3 },                 -- waist
    { 13498, 1 }, { 22672, 2, nil, "Alliance" }, { 226868, 3 }, { 280024, 3 },       -- legs
    { 287033, 1 }, { 226871, 2 }, { 13259, 3 }, { 13070, 3 },                        -- feet
    { 19325, 1, nil, "Alliance" }, { 272408, 2 }, { 17713, 2 }, { 12548, 2 }, { 13098, 2 }, { 2246, 3 },   -- rings
    { 272437, 1 }, { 18466, 2 }, { 22321, 2 }, { 19289, 2 }, { 272440, 3 }, { 280065, 3 },               -- trinkets
    { 11684, 1 }, { 22384, 2 }, { 13952, 2 }, { 12590, 2 },                          -- one-hand
    { 19321, 1, nil, "Alliance" }, { 1169, 1, true }, { 18696, 2 }, { 18673, 2 },    -- shield
    { 18323, 1 }, { 280020, 2 }, { 19107, 3, nil, "Alliance" }, { 12651, 3 },        -- ranged
}
local GUIDE_RANK = { "BiS", "Great", "Good", "Option" }
local guide        -- id -> entry, built once

local function Guide()
    if guide then return guide end
    guide = {}
    for _, e in ipairs(T.MMONERDS) do guide[e[1]] = e end
    return guide
end

-- Sort key for the "MMONerds guide" set: defensive BiS 2, offensive BiS 3,
-- Great 4 / 5, Good 6 / 7, Option 8 / 9; nil = not on the guide.
function T:GuideKey(id)
    local e = id and Guide()[id]
    return e and (e[2] * 2 + (e[3] and 1 or 0)) or nil
end

-- "MMONerds BiS (offensive)" for an item, or nil
function T:GuideText(id)
    local e = id and Guide()[id]
    if not e then return nil end
    return "MMONerds " .. GUIDE_RANK[e[2]] .. (e[3] and " (offensive)" or "")
end

-- The guide's Alliance-only items are left out for the Horde (and back).
local function WrongFaction(id)
    local e = Guide()[id]
    local mine = UnitFactionGroup and UnitFactionGroup("player")
    return e and e[4] and mine and e[4] ~= mine or false
end
T.WrongFaction = function(_, id) return WrongFaction(id) end

-- id -> { "wowsims Pre-raid", "KallTorak", ... }: built once
local labels

local function Add(map, id, label)
    if type(id) ~= "number" or id <= 0 then return end
    map[id] = map[id] or {}
    for _, l in ipairs(map[id]) do
        if l == label then return end
    end
    table.insert(map[id], label)
end

function T:Labels()
    if labels then return labels end
    local map = {}
    for _, set in ipairs(T.WOWSIMS) do
        for _, id in ipairs(set.ids) do Add(map, id, set.label) end
    end
    for _, id in ipairs(T.KALLTORAK) do Add(map, id, "KallTorak") end
    for _, e in ipairs(T.MMONERDS) do Add(map, e[1], "MMONerds " .. GUIDE_RANK[e[2]]) end
    labels = map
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
    for id in pairs(self:Labels()) do
        local it, why
        if TRM:RaidHidden({ source = TRM.SourceFor and TRM.SourceFor(id) or nil }) then
            it = nil                      -- (2.3.2) raid loot is never listed
        elseif WrongFaction(id) then
            it = nil                      -- (2.4.2) the other side's reputation item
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
