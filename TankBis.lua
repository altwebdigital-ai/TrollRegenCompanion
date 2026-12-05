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
--  * (2.5.7) TRC tank list (Data/TankItems.lua, made by tools/gen_tankitems.py
--    from wowsims' item database): a few hundred plate / mail / jewelry /
--    one-hand / shield / ranged pieces with tank stats, the best per slot and
--    5-level band, plus every warrior-only item (Diamond Flask...). It also
--    feeds the Gear finder index (Gear.lua BuildGearIndex, via T:IndexItems).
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

-- The guide's Alliance-only items are left out for the Horde (and back);
-- (2.5.7) so are the TRC tank list's one-side items (TRM.TankItemsSide).
local function WrongFaction(id)
    local e = Guide()[id]
    local side = (e and e[4]) or (TRM.TankItemsSide and TRM.TankItemsSide[id])
    local mine = UnitFactionGroup and UnitFactionGroup("player")
    return side and mine and side ~= mine or false
end
T.WrongFaction = function(_, id) return WrongFaction(id) end

-- (2.4.4) where the guide says each item comes from (its own words, shortened)
T.MMONERDS_SRC = {
    [12640] = "Crafted (Blacksmithing)", [22411] = "Baron Rivendare, Stratholme", [226869] = "Tier 0.5 questline", [226860] = "Tier 0.5 questline",
    [19491] = "Darkmoon Faire, 1200 tickets", [22150] = "Quest: Falrin's Vendetta", [15411] = "Quest: In Dreams", [275736] = "Quest: Work Well Done",
    [226867] = "Tier 0.5 questline", [287022] = "Alcaz Prison", [12557] = "Princess Moira Bronzebeard, Blackrock Depths", [20517] = "Quest: Voodoo Feathers",
    [272415] = "75 Tarnished Undermine Reals", [272414] = "75 Tarnished Undermine Reals", [18511] = "Crafted (Leatherworking)", [13397] = "Stonespine, Stratholme",
    [12895] = "Quest: Breastplate of the Chromatic Flight", [226862] = "Tier 0.5 questline", [11726] = "Gorosh the Dervish, Blackrock Depths", [226872] = "Tier 0.5 questline",
    [226865] = "Tier 0.5 questline", [12936] = "Warchief Rend Blackhand, Blackrock Spire", [280010] = "Titanosaur, The Shaper's Terrace", [13400] = "Timmy the Cruel, Stratholme",
    [226870] = "Tier 0.5 questline", [226861] = "Tier 0.5 questline", [14551] = "World drop (BoE)", [13162] = "Overlord Wyrmthalak, Blackrock Spire",
    [280086] = "Tunnelweb Matriarch, Blackmaw Hold", [12639] = "Crafted (Blacksmithing)",
    [272403] = "100 Tarnished Undermine Reals", [276742] = "The Questioner, Alcaz Prison", [13142] = "General Drakkisath, Blackrock Spire", [226866] = "Tier 0.5 questline",
    [13498] = "Goraluk Anvilcrack, Blackrock Spire", [22672] = "Exalted with Silverwing Sentinels", [226868] = "Tier 0.5 questline", [280024] = "Nanaya, The Shaper's Terrace",
    [287033] = "Blackmaw Hold", [226871] = "Tier 0.5 questline", [13259] = "Urok Doomhowl, Blackrock Spire", [13070] = "World drop",
    [19325] = "Exalted with Stormpike Guard", [272408] = "75 Tarnished Undermine Reals", [17713] = "Princess Theradras, Maraudon", [12548] = "Quest: The Princess's Surprise",
    [13098] = "General Drakkisath, Blackrock Spire", [2246] = "World drop (BoE)",
    [272437] = "125 Tarnished Undermine Reals", [18466] = "Quest: Codex of Defense", [22321] = "Overlord Wyrmthalak, Blackrock Spire", [19289] = "Darkmoon Faire: Elementals Deck",
    [272440] = "125 Tarnished Undermine Reals", [280065] = "Blackmaw Behemoth, Blackmaw Hold",
    [11684] = "Emperor Dagran Thaurissan, Blackrock Depths", [22384] = "Crafted (Blacksmithing)", [13952] = "Ras Frostwhisper, Scholomance", [12590] = "Warchief Rend Blackhand, Blackrock Spire",
    [19321] = "Exalted with Stormpike Guard", [1169] = "World drop (BoE)", [18696] = "Ras Frostwhisper, Scholomance", [18673] = "Avalanchion, Azshara",
    [18323] = "Zevrim Thornhoof, Dire Maul", [280020] = "Thunderhoof, The Shaper's Terrace", [19107] = "Hero of the Stormpike", [12651] = "Shadow Hunter Vosh'gajin, Blackrock Spire",
}
-- the guide's slots, in its order: { label, ids in the guide's order }
T.MMONERDS_SLOTS = {
    { "Head", { 12640, 22411, 226869, 226860 } }, { "Neck", { 19491, 22150, 15411, 275736 } },
    { "Shoulder", { 226867, 287022, 12557, 20517 } }, { "Back", { 272415, 272414, 18511, 13397 } },
    { "Chest", { 12895, 226862, 11726, 226872 } }, { "Wrist", { 226865, 12936, 280010, 13400 } },
    { "Hands", { 226870, 226861, 14551, 13162, 280086, 12639 } }, { "Waist", { 272403, 276742, 13142, 226866 } },
    { "Legs", { 13498, 22672, 226868, 280024 } }, { "Feet", { 287033, 226871, 13259, 13070 } },
    { "Finger", { 19325, 272408, 17713, 12548, 13098, 2246 } }, { "Trinket", { 272437, 18466, 22321, 19289, 272440, 280065 } },
    { "One-Hand", { 11684, 22384, 13952, 12590 } }, { "Shield", { 19321, 1169, 18696, 18673 } },
    { "Ranged", { 18323, 280020, 19107, 12651 } },
}
function T:GuideEntry(id) return id and Guide()[id] end
function T:GuideSource(id) return id and T.MMONERDS_SRC[id] end

-------------------------------------------------------------------------------
-- (2.4.4) Helpers for the guide's own spaces: Gear finder's "Pre-BiS" view
-- (a box per slot), the guide tags on list rows and Easy upgrades' "Pre-BiS
-- options" group. Display only: the lists above stay as the guide has them.
-------------------------------------------------------------------------------
local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

T.GUIDE_NAME = "MMONerds Protection Warrior pre-raid BiS (28 Nov 2026)"
-- rank colours: BiS gold, Great purple, Good blue, Option grey
T.RANK_RGB = { { 0.93, 0.76, 0.30 }, { 0.76, 0.48, 1.00 }, { 0.30, 0.64, 1.00 }, { 0.62, 0.62, 0.62 } }
T.RANK_HEX = { "ffedc24d", "ffc27bff", "ff4da3ff", "ff9e9e9e" }
local RANK_PT = { "BiS", "Ótimo", "Bom", "Opção" }
local SLOT_NAMES = {
    Head = { "Head", "Cabeça" }, Neck = { "Neck", "Pescoço" }, Shoulder = { "Shoulders", "Ombros" },
    Back = { "Back", "Costas" }, Chest = { "Chest", "Peito" }, Wrist = { "Wrists", "Pulsos" },
    Hands = { "Hands", "Mãos" }, Waist = { "Waist", "Cintura" }, Legs = { "Legs", "Pernas" },
    Feet = { "Feet", "Pés" }, Finger = { "Rings", "Anéis" }, Trinket = { "Trinkets", "Berloques" },
    ["One-Hand"] = { "One-Hand", "Uma mão" }, Shield = { "Shield", "Escudo" }, Ranged = { "Ranged", "À distância" },
}

-- "BiS" / "Great" / "Good" / "Option" (PT when PT is on)
function T:RankName(rank)
    if not GUIDE_RANK[rank or 0] then return "" end
    return L2(GUIDE_RANK[rank], RANK_PT[rank])
end

function T:RankText(rank)
    return "|c" .. (T.RANK_HEX[rank or 0] or "ffffffff") .. self:RankName(rank) .. "|r"
end

-- the guide tag for a list row: "MMONerds Great" (+ " Off") in the rank's colour; nil off the guide
function T:GuideTag(id)
    local e = id and Guide()[id]
    if not e then return nil end
    return "|c" .. T.RANK_HEX[e[2]] .. "MMONerds " .. self:RankName(e[2]) .. (e[3] and " Off" or "") .. "|r"
end

function T:SlotName(label)
    local n = SLOT_NAMES[label]
    return n and L2(n[1], n[2]) or label
end

-- the guide's source text; PT turns the common English words around it
-- (item, quest, NPC and place names stay as the game client shows them)
function T:SourceText(id)
    local s = id and T.MMONERDS_SRC[id]
    if not s or not (TRM.db and TRM.db.lang == "pt") then return s end
    s = s:gsub("^Crafted %((.-)%)", "Fabricado (%1)"):gsub("^Quest: ", "Missão: ")
        :gsub("^World drop %(BoE%)", "Drop do mundo (BoE)"):gsub("^World drop", "Drop do mundo")
        :gsub("^Exalted with ", "Exaltado com "):gsub("^Tier 0%.5 questline", "Corrente de missões do Tier 0.5")
        :gsub("tickets$", "bilhetes")
    return s
end

-- 2 = worn, 1 = bags or bank, nil = not yours (the same check as the tier sets)
function T:Have(id)
    if TRM.Tiers and TRM.Tiers.Have then return TRM.Tiers:Have(id) end
    local get = (C_Item and C_Item.GetItemCount) or GetItemCount
    local ok, n = pcall(get, id, true)
    return (ok and type(n) == "number" and n > 0) and 1 or nil
end

-- The 15 guide slots for this character, the other side's reputation items
-- left out: { label, name, items = { { id, rank, offensive } }, best = the
-- slot's best rank, owned = the best rank you have (or nil) }.
function T:GuideSlots()
    local out = {}
    for _, s in ipairs(T.MMONERDS_SLOTS) do
        local slot = { label = s[1], name = self:SlotName(s[1]), items = {} }
        for _, id in ipairs(s[2]) do
            local e = Guide()[id]
            if e and not WrongFaction(id) then
                slot.items[#slot.items + 1] = e
                if not slot.best or e[2] < slot.best then slot.best = e[2] end
                if self:Have(id) and (not slot.owned or e[2] < slot.owned) then slot.owned = e[2] end
            end
        end
        out[#out + 1] = slot
    end
    return out
end

-- slots where you have the slot's best rank, slots with any guide pick, total
function T:GuideProgress(slots)
    slots = slots or self:GuideSlots()
    local best, any = 0, 0
    for _, s in ipairs(slots) do
        if s.owned then
            any = any + 1
            if s.owned == s.best then best = best + 1 end
        end
    end
    return best, any, #slots
end

-- the next picks of a slot you don't have: better ranked than the best you
-- own, in the guide's order, at most max of them
function T:NextOptions(slot, max)
    local out = {}
    if slot.owned and slot.owned <= slot.best then return out end
    for _, e in ipairs(slot.items) do
        if (not slot.owned or e[2] < slot.owned) and not self:Have(e[1]) then
            out[#out + 1] = e
            if #out >= (max or 2) then break end
        end
    end
    return out
end

-- The guide's lines for an item tooltip that is already open (GameTooltip).
function T:AddGuideTooltip(id)
    local e = id and Guide()[id]
    if not e then return end
    local c = T.RANK_RGB[e[2]]
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(string.format(L2("Pre-BiS guide: %s%s", "Guia pré-BiS: %s%s"), self:RankName(e[2]),
        e[3] and L2(" (offensive pick)", " (escolha ofensiva)") or ""), c[1], c[2], c[3])
    local src = self:SourceText(id)
    if src then GameTooltip:AddLine(L2("Where: ", "Onde: ") .. src, 1, 0.82, 0, true) end
    GameTooltip:AddLine(L2("Source: ", "Fonte: ") .. T.GUIDE_NAME, 0.6, 0.6, 0.6, true)
end

-- id -> { "wowsims Pre-raid", "KallTorak", ..., "TRC tank list" }: built once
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
    -- (2.5.7) TRC's own tank list (Data/TankItems.lua)
    for _, id in ipairs(TRM.TankItems or {}) do Add(map, id, "TRC tank list") end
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
TRM.memCaches = TRM.memCaches or {}     -- (2.5.7) name -> { get, clear }: TRM:MemReport and Optimize now
TRM.memCaches["Tank list items (TankBis)"] = { function() return built end, function() T:Reset() end }
-- (2.5.7) ids that never list for this character (raid loot, the other
-- side's items, IDs the game doesn't know): decided once, not every refresh
local skipped = {}

-- (2.5.7) Asking the game for items, capped: the tank list is a few hundred
-- IDs, so at most REQ_MAX new requests a second, and an ID already asked for
-- is not asked again for REQ_RETRY seconds (BK.WaitItem redraws the open page
-- when one arrives, and the next refresh asks for the next batch).
local REQ_MAX, REQ_RETRY = 25, 10
local asked, reqStart, reqCount = {}, 0, 0
local function Request(id)
    local BK = TRM.BookUI
    if not (BK and BK.WaitItem) then return end
    local now = GetTime()
    if asked[id] and now - asked[id] < REQ_RETRY then return end
    if now - reqStart >= 1 then reqStart, reqCount = now, 0 end
    if reqCount >= REQ_MAX then return end
    reqCount = reqCount + 1
    asked[id] = now
    BK.WaitItem(id)
end

-- true while the game has not sent the item yet (asked without calling
-- GetItemInfo, which would send its own request past the cap above)
local function NotCached(id)
    local f = C_Item and C_Item.IsItemDataCachedByID
    if not f then return false end
    local ok, cached = pcall(f, id)
    return ok and cached == false
end

local function Build(id)
    local b = built[id]
    if b ~= nil then return b end
    if NotCached(id) then return nil, "notready" end
    local _, link = TRM.API.GetItemInfo(id)
    if not link then return nil, "notready" end
    -- (2.5.7) keepMail: tank staples such as Savage Gladiator Chain are mail
    -- past the mail cap; the Gear finder index applies the cap itself (IndexItems)
    local it, pools = TRM:MakeItem(id, {}, nil, true)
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
    if TRM.SlimItem then it = TRM.SlimItem(it) end      -- (2.5.7) zero stats not stored (Gear.lua)
    local kn = TRM.KnownItems and TRM.KnownItems[id]
    it.source = TRM.SourceFor(id, it.bind) or (kn and kn.source) or nil
    it.pools = pools
    it.score = TRM:ItemScore(it)
    built[id] = it
    return it
end

-- One listed id: its built item; or nil, "notready" while the game hasn't
-- sent it (asked for, capped); or nil when it never lists for you.
local function Get(id)
    local b = built[id]
    if b then return b end                -- built: the checks below already passed
    if b == false or skipped[id] then return nil end
    local BK = TRM.BookUI
    if TRM:RaidHidden({ source = TRM.SourceFor and TRM.SourceFor(id) or nil }) then
        skipped[id] = true                -- (2.3.2) raid loot is never listed
        return nil
    elseif WrongFaction(id) then
        skipped[id] = true                -- (2.4.2) the other side's item
        return nil
    elseif BK and BK.ItemFailed and BK.ItemFailed(id) then
        skipped[id] = true                -- the game doesn't know this ID: stop waiting for it
        return nil
    end
    local it, why = Build(id)
    if why == "notready" then Request(id) end    -- redraws when it arrives
    return it, why
end

-- Every listed tank item for a gear pool ("Head", "Finger", "OneHand"...),
-- plus how many are still on their way from the game.
function T:ForPool(pool)
    local out, pending = {}, 0
    for id in pairs(self:Labels()) do
        local it, why = Get(id)
        if it then
            for _, p in ipairs(it.pools) do
                if p == pool then
                    out[#out + 1] = it
                    break
                end
            end
        elseif why == "notready" then
            pending = pending + 1
        end
    end
    return out, pending
end

-- (2.5.7) The TRC tank list for the Gear finder index (Gear.lua
-- BuildGearIndex), so Gear finder and Easy upgrades offer them too: built
-- items with the mail cap applied, and how many are still loading. skip[id]:
-- already handled by the index (the Spirit list); known[id]: the index shows
-- it from its own data while loading, so it isn't counted as loading.
function T:IndexItems(skip, known)
    local out, pending = {}, 0
    local g = TRM:GearSettings()
    for _, id in ipairs(TRM.TankItems or {}) do
        if not (skip and skip[id]) then
            local it, why = Get(id)
            if it then
                if not (g.capMail and it.armorType == "Mail" and it.level > TRM.MAIL_MAX_LEVEL) then
                    out[#out + 1] = it
                end
            elseif why == "notready" and not (known and known[id]) then
                pending = pending + 1
            end
        end
    end
    return out, pending
end

-- After the gear settings change (mail / leather caps): build again.
function T:Reset()
    wipe(built)
    wipe(skipped)
    labels = nil
end
