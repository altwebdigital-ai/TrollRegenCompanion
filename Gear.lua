-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...

-------------------------------------------------------------------------------
-- Item model of the add-on (2.7 rewrite).
--
-- The scanner (Scanner.lua) saves one number record per qualifying item in
-- TRM.db.items. This file turns those records into item tables, files them
-- under the gear slot lists ("pools"), gives every item one score, picks what
-- each slot list shows, reads the stats of any item link and describes the
-- gear you wear. Spirit Watch builds its auction rows with the same calls,
-- so every public name below keeps its call form and its return shape.
-------------------------------------------------------------------------------

TRM.memCaches = TRM.memCaches or {}
local Engine = TRM.ItemEngine or {}     -- small helpers shared with Scanner.lua
TRM.ItemEngine = Engine

local floor = math.floor

-- true when the client hands us a protected value we must not touch
local function IsSecret(v)
    return issecretvalue ~= nil and issecretvalue(v) and true or false
end

-- GetItemInfo through the Core shim, never raising
local function InfoOf(ref)
    local api = TRM.API and TRM.API.GetItemInfo
    if not api or ref == nil then return nil end
    local ok, name = pcall(api, ref)
    if ok then return name end
    return nil
end
local function FullInfo(ref)
    local api = TRM.API and TRM.API.GetItemInfo
    if not api or ref == nil then return nil end
    local res = { pcall(api, ref) }
    if not res[1] then return nil end
    return unpack(res, 2, 18)
end

-- WoW Forever names an item "Item 12345" / "Item #12345" until its data is in
function Engine.Unnamed(name)
    return type(name) ~= "string" or name == "" or name:match("^Item #?%d+$") ~= nil
end

-------------------------------------------------------------------------------
-- Gear slots, in paper-doll order (game slot ids)
-------------------------------------------------------------------------------
do
    -- key, label, inventory slot, list it reads (default: the key), extra field, its value
    local rows = {
        { "Head", "Head", 1 }, { "Neck", "Neck", 2 }, { "Shoulder", "Shoulder", 3 }, { "Back", "Back", 15 },
        { "Chest", "Chest", 5 }, { "Wrist", "Wrist", 9 }, { "Hands", "Hands", 10 }, { "Waist", "Waist", 6 },
        { "Legs", "Legs", 7 }, { "Feet", "Feet", 8 },
        { "Finger0", "Ring 1", 11, "Finger" }, { "Finger1", "Ring 2", 12, "Finger" },
        { "Trinket0", "Trinket 1", 13, "Trinket" }, { "Trinket1", "Trinket 2", 14, "Trinket" },
        { "OneHand", "One-Hand", 16, nil, "weapon", "1H" }, { "TwoHand", "Two-Hand", 16, nil, "weapon", "2H" },
        { "SecondaryHand", "Off Hand", 17, nil, "offhand", "weapon" }, { "Shield", "Shield", 17, nil, "offhand", "shield" },
        { "Ranged", "Ranged", 18 },
    }
    local slots = {}
    for i, r in ipairs(rows) do
        local s = { key = r[1], label = r[2], inv = r[3], pool = r[4] or r[1] }
        if r[5] then s[r[5]] = r[6] end
        slots[i] = s
    end
    TRM.Slots = slots
end

-- Which slot lists an equip location belongs to (shared lists: read only).
-- A one-hand weapon fits both hands: warriors dual wield.
local LOC_POOLS = {
    INVTYPE_HEAD = { "Head" }, INVTYPE_NECK = { "Neck" }, INVTYPE_SHOULDER = { "Shoulder" },
    INVTYPE_CLOAK = { "Back" }, INVTYPE_CHEST = { "Chest" }, INVTYPE_ROBE = { "Chest" },
    INVTYPE_WRIST = { "Wrist" }, INVTYPE_HAND = { "Hands" }, INVTYPE_WAIST = { "Waist" },
    INVTYPE_LEGS = { "Legs" }, INVTYPE_FEET = { "Feet" }, INVTYPE_FINGER = { "Finger" },
    INVTYPE_TRINKET = { "Trinket" },
    INVTYPE_WEAPON = { "OneHand", "SecondaryHand" }, INVTYPE_WEAPONMAINHAND = { "OneHand" },
    INVTYPE_2HWEAPON = { "TwoHand" }, INVTYPE_WEAPONOFFHAND = { "SecondaryHand" }, INVTYPE_SHIELD = { "Shield" },
    INVTYPE_RANGED = { "Ranged" }, INVTYPE_RANGEDRIGHT = { "Ranged" }, INVTYPE_THROWN = { "Ranged" },
}

function TRM.PoolsForLoc(loc)
    return loc and LOC_POOLS[loc] or nil
end

-------------------------------------------------------------------------------
-- Weapon and armor type switches (Options -> Gear list, the Companion filters)
-------------------------------------------------------------------------------
do
    local function Group(classID, rows)
        local out = {}
        for i, r in ipairs(rows) do
            out[i] = { key = r[1], label = r[2], class = classID, sub = r[3], default = r[4] }
        end
        return out
    end
    TRM.TYPE_DEFS = {
        weapons = Group(2, {
            { "axe1", "One-Handed Axes", 0 }, { "mace1", "One-Handed Maces", 4 }, { "sword1", "One-Handed Swords", 7 },
            { "axe2", "Two-Handed Axes", 1 }, { "mace2", "Two-Handed Maces", 5 }, { "sword2", "Two-Handed Swords", 8 },
            { "polearm", "Polearms", 6 }, { "staff", "Staves", 10 }, { "dagger", "Daggers", 15 },
            { "fist", "Fist Weapons", 13 }, { "bow", "Bows", 2 }, { "crossbow", "Crossbows", 18 },
            { "gun", "Guns", 3 }, { "thrown", "Thrown", 16 },
        }),
        armor = Group(4, {
            { "cloth", "Cloth", 1, false }, { "leather", "Leather", 2 }, { "mail", "Mail", 3 },
            { "plate", "Plate", 4 }, { "shield", "Shields", 6 },
        }),
    }
end

-- "class:subclass" -> switch entry
local typeByPair = {}
for _, group in pairs(TRM.TYPE_DEFS) do
    for _, def in ipairs(group) do typeByPair[def.class .. ":" .. def.sub] = def end
end

-- armor subclass -> the armorType word items carry
local ARMOR_WORD = { [1] = "Cloth", [2] = "Leather", [3] = "Mail", [4] = "Plate", [6] = "Shield" }

-------------------------------------------------------------------------------
-- Per-character Gear finder settings
-------------------------------------------------------------------------------
local looseSettings     -- used only before the saved tables exist

-- (2.8.0) Stat filter of the Gear finder: key, EN, PT. "Has it" filters the
-- list; the Stat sort orders by it. block = block chance or block value.
TRM.GEAR_STATS = {
    { "any", "Any stat", "Qualquer atributo" },
    { "spi", "Spirit", "Espírito" }, { "hp5", "HP5", "HP5" }, { "sta", "Stamina", "Vigor" },
    { "str", "Strength", "Força" }, { "def", "Defense", "Defesa" }, { "armor", "Armor", "Armadura" },
    { "block", "Block", "Bloqueio" }, { "dodge", "Dodge", "Esquiva" }, { "parry", "Parry", "Aparar" },
}
local STAT_KEY = {}
for _, d in ipairs(TRM.GEAR_STATS) do STAT_KEY[d[1]] = d end
-- (2.8.0) Level window: all, usable now, near my level (10 below to 2 above), a range
local LEVEL_MODE = { all = true, usable = true, near = true, range = true }
TRM.NEAR_BELOW, TRM.NEAR_ABOVE = 10, 2

function TRM:GearSettings()
    local char = TRM.char
    if type(char) ~= "table" then
        looseSettings = looseSettings or { sort = "score", hideAbove = false, hp5 = true, showHidden = false,
            hidden = {}, targets = {}, allow = {}, capMail = true, capLeather = true, levelMode = "all", stat = "any" }
        return looseSettings
    end
    local g = char.gear
    if type(g) ~= "table" then
        g = { sort = "score", hideAbove = false, hp5 = true, showHidden = false, hidden = {}, targets = {} }
        char.gear = g
    end
    if type(g.hidden) ~= "table" then g.hidden = {} end
    if type(g.targets) ~= "table" then g.targets = {} end
    if type(g.allow) ~= "table" then g.allow = {} end
    if g.hp5 == nil then g.hp5 = true end
    if g.capLeather == nil then g.capLeather = true end
    if g.capMail == nil then g.capMail = true end
    -- (2.8.0) the level window replaces the one "Hide above level" switch
    -- (hideAbove stays in step with it for Options and older readers)
    if not LEVEL_MODE[g.levelMode] then g.levelMode = g.hideAbove and "usable" or "all" end
    g.hideAbove = g.levelMode == "usable"
    if not STAT_KEY[g.stat] then g.stat = "any" end
    if g.sort == "spirit" then g.sort = "stat" end        -- (2.8.0) the Spirit sort follows the Stat filter
    -- an early version kept one "leather" switch; it now lives with the others
    if g.leather ~= nil then
        if g.leather == false and g.allow.leather == nil then g.allow.leather = false end
        g.leather = nil
    end
    return g
end

function TRM:TypeEnabled(def)
    if not def then return true end
    local saved = TRM:GearSettings().allow[def.key]
    if saved ~= nil then return saved and true or false end
    return def.default ~= false
end

function TRM:SetTypeEnabled(key, on)
    TRM:GearSettings().allow[key] = on and true or false
    TRM.gearIndex = nil
end

function TRM:ItemTypeAllowed(item)
    if type(item) ~= "table" then return false end
    if item.equipLoc == "INVTYPE_CLOAK" then return true end     -- cloth in the data, worn by everyone
    if not item.classID then return true end                     -- necks, rings, trinkets from static data
    local def = typeByPair[item.classID .. ":" .. tostring(item.subclassID)]
    if not def then return true end
    return TRM:TypeEnabled(def)
end

-------------------------------------------------------------------------------
-- Levels: when an item becomes useful, and the mail / leather caps
-------------------------------------------------------------------------------
TRM.MAIL_MAX_LEVEL = 50        -- past this, warriors wear plate
TRM.LEATHER_MAX_LEVEL = 40     -- leather only while mail is not yet worth it

-- Required level when the item has one; else (mostly quest rewards) a guess
-- a few levels under the item level, unless the player turned that off.
function TRM.EstimateLevel(iLevel, reqLevel)
    local req = tonumber(reqLevel) or 0
    if req > 0 then return req end
    local under = (TRM.db and TRM.db.estimateQuestLevel == false) and 0 or 6
    local guess = (tonumber(iLevel) or 0) - under
    if guess < 1 then return 1 end
    if guess > 60 then return 60 end
    return guess
end

-- true when the level caps refuse this armor piece
local function OverCap(classID, subclassID, equipLoc, level, keepMail)
    if classID ~= 4 or equipLoc == "INVTYPE_CLOAK" then return false end
    local g = TRM:GearSettings()
    if subclassID == 3 then
        return (g.capMail and not keepMail and level > TRM.MAIL_MAX_LEVEL) and true or false
    elseif subclassID == 2 then
        return (g.capLeather and level > TRM.LEATHER_MAX_LEVEL) and true or false
    end
    return false
end

-------------------------------------------------------------------------------
-- Where an item comes from: a short label read from TRC's own item database
-- (Data/ItemDB.lua through ItemSource.lua) at run time.
-------------------------------------------------------------------------------
-- Instance short names by zone id (community abbreviations; zone ids are game data)
local ZONE_TAG = {
    [2437] = "RFC", [1581] = "Deadmines", [718] = "WC", [209] = "SFK", [719] = "BFD", [717] = "Stockade",
    [721] = "Gnomer", [491] = "RFK", [722] = "RFD", [1337] = "Uldaman", [1176] = "ZF", [2100] = "Mara",
    [1477] = "ST", [1584] = "BRD", [2017] = "Strat", [2057] = "Scholo",
    [1583] = "BRS", [2557] = "DM", [796] = "SM",               -- several wings: see WING_TAG
    [16919] = "Hall of Thanes", [16611] = "Lordaeron Ruins", [16732] = "Excavation Site",
    [16544] = "Dalaran", [16550] = "Drowned City", [16842] = "Krol'dok", [16620] = "Alcaz Prison",
    [16554] = "Blackmaw Hold", [16667] = "Shaper's Terrace",
    [2717] = "MC", [2159] = "Ony", [1977] = "ZG", [2677] = "BWL", [3429] = "AQ20",
    [3428] = "AQ40", [16076] = "AQ40", [3456] = "Naxx",
}
local WING_TAG = {
    lbrs = "LBRS", ubrs = "UBRS", east = "DM East", west = "DM West", north = "DM North",
    gy = "SM Graveyard", lib = "SM Library", arm = "SM Armory", cath = "SM Cathedral",
}
local ROAMING_BOSS = {
    ["azuregos"] = true, ["lord kazzak"] = true, ["ysondre"] = true,
    ["lethon"] = true, ["emeriss"] = true, ["taerar"] = true,
}

-- Raid loot is not revealed on WoW Forever yet: those labels hide the item.
TRM.RAID_SOURCES = {
    ["MC"] = true, ["Ony"] = true, ["ZG"] = true, ["BWL"] = true, ["AQ20"] = true,
    ["AQ40"] = true, ["Naxx"] = true, ["World Boss"] = true, ["Hyjal"] = true,
}

-- boss NPC id -> wing key, from the item database's dungeon list (built once)
local bossWing
local function WingOfBoss(npcId)
    if not bossWing then
        bossWing = {}
        local list = TRM.ItemDB and TRM.ItemDB.instances
        for _, inst in ipairs(type(list) == "table" and list or {}) do
            if inst.wing and type(inst.bosses) == "table" then
                for i = 1, #inst.bosses, 2 do bossWing[inst.bosses[i]] = inst.wing end
            end
        end
    end
    return npcId and bossWing[npcId]
end

local function DropTag(entry)
    if type(entry.npc) == "string" and ROAMING_BOSS[entry.npc:lower()] then return "World Boss" end
    local tag = ZONE_TAG[entry.zoneId or 0]
    if not tag then return nil end
    local wing = entry.npcId and WingOfBoss(entry.npcId)
    return wing and WING_TAG[wing] or tag
end

-- item id -> label, or false when the database gives none
local sourceTags = {}
TRM.memCaches["Item source labels"] = { function() return sourceTags end, function() wipe(sourceTags) end }

local function DatabaseTag(id)
    local known = sourceTags[id]
    if known ~= nil then return known or nil end
    local IS = TRM.ItemSource
    local tag
    if IS and IS.Available and IS:Available() then
        if #IS:List(id, "craft") > 0 then
            tag = "Crafted"
        elseif #IS:List(id, "pvp") > 0 then
            tag = "PvP"
        else
            for _, e in ipairs(IS:List(id, "drop")) do
                tag = DropTag(e)
                if tag then break end
            end
            if not tag and #IS:List(id, "quest") > 0 then tag = "Quest" end
        end
    end
    sourceTags[id] = tag or false
    return tag
end

function TRM.SourceFor(id, bind)
    id = tonumber(id)
    if id then
        local tag = DatabaseTag(id)
        if tag then return tag end
        local Rep = TRM.Rep
        local rep = Rep and Rep.ForItem and Rep:ForItem(id)
        if rep then
            local standing = Rep.StandingName and Rep.StandingName(rep.rank) or "?"
            return (rep.faction or "?") .. ", " .. standing
        end
    end
    if bind == 2 then return "BoE" end
    return nil
end

function TRM:RaidHidden(item)
    return (item and item.source and TRM.RAID_SOURCES[item.source]) and true or false
end

local TAG_KIND = { Quest = "quest", Crafted = "craft", PvP = "pvp" }

function TRM.SourceKind(item)
    if type(item) ~= "table" then return "other" end
    if item.kind then return item.kind end
    local kind
    local tag = item.id and DatabaseTag(item.id)
    if tag then
        kind = TAG_KIND[tag] or "drop"
    else
        local IS = TRM.ItemSource
        local main = IS and item.id and IS:Kind(item.id)
        if main == "drop" and item.bind == 2 and IS:WorldDropOnly(item.id) then
            kind = "boe"
        elseif main == "vendor" then
            kind = "other"
        elseif main then
            kind = main
        elseif item.bind == 1 then
            kind = "drop"
        elseif item.bind == 2 then
            kind = "boe"
        else
            kind = "other"
        end
    end
    item.kind = kind
    return kind
end

-- The "From:" buttons of the Gear finder: key, EN, PT, EN tip, PT tip
TRM.GEAR_FROM = {
    { "all", "All", "Todos", "Every source", "Todas as fontes" },
    { "quest", "Quest", "Missão", "Quest rewards (TRC's item database)", "Recompensas de missão (banco de itens do TRC)" },
    { "craft", "Craft", "Craft", "Crafted by a profession (TRC's item database)", "Feitos por profissão (banco de itens do TRC)" },
    { "drop", "Drop", "Drop", "Dungeon, raid and boss drops", "Drops de masmorra, raide e chefe" },
    { "boe", "BoE / AH", "BoE / AH", "Bind on equip with no known source: world drops, buy them on the auction house",
        "Vincula ao equipar sem fonte conhecida: drops do mundo, compre na casa de leilões" },
    { "other", "Other", "Outros", "PvP, reputation, vendors and unknown sources", "PvP, reputação, vendedores e fontes desconhecidas" },
}

local LOOSE_KIND = { pvp = true, rep = true, other = true }

function TRM:FromOK(item)
    local want = TRM:GearSettings().from
    if not want or want == "all" then return true end
    local kind = TRM.SourceKind(item)
    if want == "other" then return LOOSE_KIND[kind] == true end
    return kind == want
end

-------------------------------------------------------------------------------
-- Scoring: one number per item (Options -> Stat weights / Tank weights)
-------------------------------------------------------------------------------
-- Design defaults, not measurements. 1 HP5 counts as 2 Spirit (their in-combat
-- regen is close to that); on weapons the damage counts most.
TRM.DEFAULT_WEIGHTS = {
    spi = 1.0, hp5 = 2.0, sta = 0.75, str = 0.6, agi = 0.5, hit = 0.5, crit = 0.5,
    def = 0.3, hitPct = 6, critPct = 6, armor = 0, dps = 3.0,
}

local function Bounded(v)
    if v < 0 then return 0 end
    if v > 10 then return 10 end
    return v
end

function TRM:Weights()
    local cached = TRM.weightsCache
    if cached then return cached end
    local mine
    if TRM.db then
        if type(TRM.db.weights) ~= "table" then TRM.db.weights = {} end
        mine = TRM.db.weights
    end
    cached = {}
    for k, v in pairs(TRM.DEFAULT_WEIGHTS) do
        local own = mine and tonumber(mine[k])
        cached[k] = own and Bounded(own) or v
    end
    TRM.weightsCache = cached
    return cached
end

local REGEN_TERMS = { "spi", "hp5", "sta", "str", "agi", "hit", "crit", "def", "hitPct", "critPct", "armor", "dps" }

function TRM:RegenScore(item)
    local w = TRM:Weights()
    local total = 0
    for _, k in ipairs(REGEN_TERMS) do total = total + (tonumber(item[k]) or 0) * (w[k] or 0) end
    return total
end

-- (2.8.0) Three scores: "regen" (your Regen weights), "hybrid" (Spirit and HP5
-- first, then your Tank weights: the old Spirit + Tank) and "tank" (your Tank
-- weights with Spirit and HP5 left out: a plain tank). db.scoreTank is kept in
-- step (false = regen) for older readers.
TRM.SCORE_MODES = {
    { "regen", "Regen", "Regen", "Your Regen weights only: Spirit and HP5 lead (Options -> Stat weights).",
        "Só os seus pesos de Regen: Espírito e HP5 na frente (Opções -> Pesos de atributo)." },
    { "hybrid", "Spirit + Tank", "Espírito + Tanque", "Spirit and HP5 by your Regen weights, then the tank stats (Stamina, armor, Defense, dodge, parry, block) by your Tank weights.",
        "Espírito e HP5 pelos seus pesos de Regen, depois os atributos de tanque (Vigor, armadura, Defesa, esquiva, aparar, bloqueio) pelos seus pesos de tanque." },
    { "tank", "Tank", "Tanque", "A plain tank: your Tank weights (Stamina, armor, Defense, dodge, parry, block), Spirit and HP5 not counted.",
        "Tanque puro: os seus pesos de tanque (Vigor, armadura, Defesa, esquiva, aparar, bloqueio), sem contar Espírito e HP5." },
}
local SCORE_MODE_OK = { regen = true, hybrid = true, tank = true }

function TRM:ScoreMode()
    local db = TRM.db
    if not db then return "hybrid" end
    if SCORE_MODE_OK[db.scoreMode] then return db.scoreMode end
    return db.scoreTank == false and "regen" or "hybrid"
end

function TRM:SetScoreMode(mode)
    if not (TRM.db and SCORE_MODE_OK[mode]) then return end
    TRM.db.scoreMode = mode
    TRM.db.scoreTank = mode ~= "regen"
    TRM:InvalidateScores()
    if TRM.RefreshBook then TRM:RefreshBook() elseif TRM.RefreshGearTab then TRM:RefreshGearTab() end
end

-- the short name of a score mode (the current one without an argument)
function TRM:ScoreModeLabel(mode)
    mode = mode or TRM:ScoreMode()
    local pt = TRM.db and TRM.db.lang == "pt"
    for _, d in ipairs(TRM.SCORE_MODES) do
        if d[1] == mode then return pt and d[3] or d[2] end
    end
    return mode
end

-- true while a tank score is on (the tank list joins the item lists)
function TRM:ScoreTank()
    return TRM:ScoreMode() ~= "regen"
end

-- The Tank profile's weights (SpecCompare.lua), every value held to 0..10.
function TRM:TankWeights()
    local cached = TRM.tankWeightsCache
    if cached then return cached end
    local SC = TRM.SpecCompare
    if not (SC and SC.Weights) then return nil end
    local ok, w = pcall(SC.Weights, SC, "prot")
    if not ok or type(w) ~= "table" then return nil end
    cached = {}
    for k, v in pairs(w) do cached[k] = Bounded(tonumber(v) or 0) end
    TRM.tankWeightsCache = cached
    return cached
end

function TRM:ItemScore(item)
    if type(item) ~= "table" then return 0 end
    local mode = TRM:ScoreMode()
    local tank = mode ~= "regen" and TRM:TankWeights()
    if not tank then return TRM:RegenScore(item) end
    local plain = mode == "tank"
    local total = (tonumber(item.dps) or 0) * (TRM:Weights().dps or 0)
    for k, w in pairs(tank) do
        if k ~= "dps" and not (plain and (k == "spi" or k == "hp5")) then
            total = total + (tonumber(item[k]) or 0) * w
        end
    end
    return total
end

function TRM:InvalidateScores()
    TRM.weightsCache, TRM.tankWeightsCache = nil, nil
    TRM.gearIndex = nil
    TRM.equippedCache = nil
    if type(TRM.tooltipCache) == "table" then wipe(TRM.tooltipCache) end
    if TRM.TankBis and TRM.TankBis.Reset then TRM.TankBis:Reset() end
end

-------------------------------------------------------------------------------
-- Change notices from Core
-------------------------------------------------------------------------------
local lastPending = 0     -- items still loading in the last index build
local redrawArmed = false

-- gear or level changed
function TRM:MarkGearDirty()
    TRM.equippedCache = nil
    if type(TRM.tooltipCache) == "table" then wipe(TRM.tooltipCache) end   -- tooltip gains compare with worn gear
    if TRM.TankBis and TRM.TankBis.Reset then TRM.TankBis:Reset() end   -- the caps follow your level
    if TRM.RefreshGearTab then TRM:RefreshGearTab() end
end

-- item data arrived: rebuild only if the last index was still waiting for some
function TRM:OnItemInfo()
    if lastPending <= 0 then return end
    TRM.gearIndex = nil
    if redrawArmed then return end
    local function Redraw()
        redrawArmed = false
        if TRM.RefreshGearTab then TRM:RefreshGearTab() end
    end
    if C_Timer and C_Timer.After then
        redrawArmed = true
        C_Timer.After(1, Redraw)
    else
        Redraw()
    end
end

-------------------------------------------------------------------------------
-- Item tables
-------------------------------------------------------------------------------
-- stat fields of an item table, in record order (Scanner.lua, positions 1-11 and 15-20)
local STAT_FIELDS = { "spi", "sta", "str", "agi", "armor", "hp5", "hit", "crit", "def", "hitPct", "critPct",
    "dps", "ap", "dodgePct", "parryPct", "blockPct", "blockValue" }
local RECORD_SLOT = { spi = 1, sta = 2, str = 3, agi = 4, armor = 5, hp5 = 6, hit = 7, crit = 8, def = 9,
    hitPct = 10, critPct = 11, dps = 15, ap = 16, dodgePct = 17, parryPct = 18, blockPct = 19, blockValue = 20 }
Engine.STAT_FIELDS, Engine.RECORD_SLOT = STAT_FIELDS, RECORD_SLOT

-- Slim items leave out zero stats and false flags; a missing stat still reads 0.
local ZERO_STATS = {}
for _, k in ipairs(STAT_FIELDS) do ZERO_STATS[k] = 0 end
local SLIM_META = { __index = ZERO_STATS }
local DROPPED_FLAGS = { twoHand = true, estimated = true }

function TRM.SlimItem(src)
    local out = {}
    for k, v in pairs(src) do
        if not ((ZERO_STATS[k] and v == 0) or (DROPPED_FLAGS[k] and v == false)) then out[k] = v end
    end
    return setmetatable(out, SLIM_META)
end

local BIND_WORD = { [1] = "BoP", [2] = "BoE", [3] = "BoU", [4] = "Quest" }

function TRM:MakeItem(id, record, itemRef, keepMail)
    record = record or {}
    local name, link, quality, iLevel, reqLevel, _, _, _, equipLoc, icon, _, classID, subclassID, bind = FullInfo(itemRef or id)
    if Engine.Unnamed(name) or type(equipLoc) ~= "string" or equipLoc == "" then return nil, "notready" end
    if not id and type(link) == "string" then id = tonumber(link:match("item:(%d+)")) end
    local pools = LOC_POOLS[equipLoc]
    if not pools then return nil end
    if classID == 2 and subclassID == 19 then return nil end            -- wands
    if classID == 4 and (subclassID or 0) >= 7 then return nil end      -- librams, idols, totems, sigils, relics
    iLevel, reqLevel = tonumber(iLevel) or 0, tonumber(reqLevel) or 0
    local level = TRM.EstimateLevel(iLevel, reqLevel)
    if OverCap(classID, subclassID, equipLoc, level, keepMail) then return nil end
    bind = tonumber(bind) or 0
    local item = {
        id = id, name = name, link = link, quality = quality or 1,
        iLevel = iLevel, reqLevel = reqLevel, level = level, estimated = reqLevel <= 0,
        icon = icon, bind = bind, bindText = BIND_WORD[bind] or "",
        armorType = (classID == 4 and equipLoc ~= "INVTYPE_CLOAK") and ARMOR_WORD[subclassID] or nil,
        twoHand = equipLoc == "INVTYPE_2HWEAPON",
        classID = classID, subclassID = subclassID, equipLoc = equipLoc,
    }
    for field, pos in pairs(RECORD_SLOT) do item[field] = tonumber(record[pos]) or 0 end
    item = TRM.SlimItem(item)
    item.score = TRM:ItemScore(item)
    return item, pools
end

-------------------------------------------------------------------------------
-- The gear index: every saved item filed under its slot lists
-------------------------------------------------------------------------------
-- the other faction's Alterac Valley gear, lower case
local function RivalWord()
    local side = UnitFactionGroup and UnitFactionGroup("player")
    return side == "Alliance" and "frostwolf" or "stormpike"
end

local function NameRefused(name)
    return (TRM.IsFakeItem and TRM.IsFakeItem(name)) or (TRM.IsExcludedItem and TRM.IsExcludedItem(name)) or false
end

local function FileUnder(index, item, pools)
    for _, p in ipairs(pools) do
        local list = index[p]
        if not list then
            list = {}
            index[p] = list
        end
        list[#list + 1] = item
    end
end

-- "<base> Rank <n>" with "Insignia" in the base: only the best rank stays
local function KeepBestInsignia(list)
    local best = {}
    for _, it in ipairs(list) do
        local base, rank = (it.name or ""):match("^(.-) Rank (%d+)$")
        if base and base:find("Insignia", 1, true) then
            rank = tonumber(rank)
            if not best[base] or rank > best[base].rank then best[base] = { rank = rank, item = it } end
        end
    end
    if not next(best) then return list end
    local kept = {}
    for _, it in ipairs(list) do
        local base = (it.name or ""):match("^(.-) Rank %d+$")
        local top = base and best[base]
        if not top or top.item == it then kept[#kept + 1] = it end
    end
    return kept
end

local function ByIdAsc(a, b) return (a.id or 0) < (b.id or 0) end

function TRM:BuildGearIndex()
    if TRM.gearIndex then return TRM.gearIndex, lastPending end
    local index, pending, listed = {}, 0, {}
    local saved = TRM.db and TRM.db.items or {}
    local rival = RivalWord()
    for id, record in pairs(saved) do
        local name = InfoOf(id)
        if Engine.Unnamed(name) then
            pending = pending + 1
        elseif NameRefused(name) or (TRM.WarriorAllowed and not TRM.WarriorAllowed(id)) then
            saved[id] = nil                     -- never a warrior item: drop it from the list
        elseif not name:lower():find(rival, 1, true) then
            local item, pools = TRM:MakeItem(id, record)
            if item then
                item.source = TRM.SourceFor(id, item.bind)
                FileUnder(index, item, pools)
                listed[id] = true
            end
        end
    end
    -- the tank list (TankBis.lua, Data/TankItems.lua) joins the same lists
    local TB = TRM.TankBis
    if TB and TB.IndexItems then
        local ok, extra, waiting = pcall(TB.IndexItems, TB, saved, nil)
        if ok then
            pending = pending + (tonumber(waiting) or 0)
            local tankOn = TRM:ScoreTank()
            for _, it in ipairs(type(extra) == "table" and extra or {}) do
                local name = it.name
                if it.id and not listed[it.id] and type(it.pools) == "table"
                    and (tankOn or (it.spi or 0) > 0 or (it.hp5 or 0) > 0)
                    and type(name) == "string" and not NameRefused(name)
                    and not name:lower():find(rival, 1, true) then
                    FileUnder(index, it, it.pools)
                    listed[it.id] = true
                end
            end
        end
    end
    -- id order inside each list, so ties never depend on table order
    for pool, list in pairs(index) do
        table.sort(list, ByIdAsc)
        index[pool] = KeepBestInsignia(list)
    end
    TRM.gearIndex = index
    lastPending = pending
    return index, pending
end

-------------------------------------------------------------------------------
-- What one slot shows
-------------------------------------------------------------------------------
TRM.GEAR_SORTS = { { "score", "Score" }, { "stat", "Stat" }, { "level", "Level" }, { "bind", "BoE on top" } }

-- (2.8.0) An item's amount of a Stat filter key (block: chance first, then value).
function TRM.StatValue(it, key)
    if key == "block" then return (it.blockPct or 0) * 1000 + (it.blockValue or 0) end
    if key == "dodge" then return it.dodgePct or 0 end
    if key == "parry" then return it.parryPct or 0 end
    return tonumber(it[key]) or 0
end

-- the stat the Stat sort uses: the filter's, else Spirit (Stamina in the Tank score)
function TRM:SortStat()
    local st = TRM:GearSettings().stat
    if st and st ~= "any" then return st end
    return TRM:ScoreMode() == "tank" and "sta" or "spi"
end

-- (2.8.0) the Gear finder's level window: min, max (nil = open)
function TRM:GearLevelWindow()
    local g = TRM:GearSettings()
    local mine = UnitLevel("player") or 60
    if g.levelMode == "usable" then return nil, mine end
    if g.levelMode == "near" then return math.max(1, mine - TRM.NEAR_BELOW), mine + TRM.NEAR_ABOVE end
    if g.levelMode == "range" then
        local lo, hi = tonumber(g.levelMin), tonumber(g.levelMax)
        if lo and hi and lo > hi then lo, hi = hi, lo end
        return lo, hi
    end
    return nil, nil
end

-- (2.8.0) how many Gear finder filters are away from their default
function TRM:GearFilterCount()
    local g = TRM:GearSettings()
    local openRange = g.levelMode == "range" and not tonumber(g.levelMin) and not tonumber(g.levelMax)
    return ((g.levelMode ~= "all" and not openRange) and 1 or 0) + (g.hp5 and 0 or 1) + (g.showHidden and 1 or 0)
        + ((g.from and g.from ~= "all") and 1 or 0) + ((g.stat and g.stat ~= "any") and 1 or 0)
end

-- (2.8.0) every Gear finder filter back to its default (armor types stay)
function TRM:ResetGearFilters()
    local g = TRM:GearSettings()
    g.levelMode, g.hideAbove, g.hp5, g.showHidden, g.from, g.stat = "all", false, true, false, "all", "any"
    TRM.gearIndex = nil
end

local ORDER = {
    score = function(a, b)
        if a.score ~= b.score then return a.score > b.score end
        if a.level ~= b.level then return a.level < b.level end
        return (a.id or 0) < (b.id or 0)
    end,
    stat = function(a, b)
        local key = TRM.sortStatKey or "spi"
        local va, vb = TRM.StatValue(a, key), TRM.StatValue(b, key)
        if va ~= vb then return va > vb end
        if a.score ~= b.score then return a.score > b.score end
        return (a.id or 0) < (b.id or 0)
    end,
    level = function(a, b)
        if a.level ~= b.level then return a.level > b.level end
        if a.score ~= b.score then return a.score > b.score end
        return (a.id or 0) < (b.id or 0)
    end,
    bind = function(a, b)
        local ab, bb = a.bind == 2, b.bind == 2
        if ab ~= bb then return ab end
        if a.score ~= b.score then return a.score > b.score end
        return (a.id or 0) < (b.id or 0)
    end,
}

-- shared filters of GearList and BestForSlot
local function Passes(it, g, maxLevel, useFrom)
    if not (g.hp5 or it.spi > 0) then return false end
    if maxLevel and it.level > maxLevel then return false end
    if TRM:RaidHidden(it) or not TRM:ItemTypeAllowed(it) then return false end
    if useFrom and not TRM:FromOK(it) then return false end
    return true
end

function TRM:GearList(slot, forDisplay)
    local index = TRM:BuildGearIndex()
    local g = TRM:GearSettings()
    local low, cap = TRM:GearLevelWindow()
    local showHidden = forDisplay and g.showHidden
    -- (2.8.0) the Stat filter: only items that have it (the Gear finder's list only)
    local need = forDisplay and g.stat ~= "any" and g.stat or nil
    local out = {}
    for _, it in ipairs(index[slot.pool or slot.key] or {}) do
        local hid = g.hidden[it.id] and true or nil
        if Passes(it, g, cap, true) and (not hid or showHidden)
            and (not low or it.level >= low) and (not need or TRM.StatValue(it, need) > 0) then
            it.hidden = hid
            out[#out + 1] = it
        end
    end
    TRM.sortStatKey = TRM:SortStat()
    table.sort(out, ORDER[g.sort] or ORDER.score)
    return out
end

-- The entry with item ID `id` in a slot list, or nil.
local function FindPinned(list, id)
    if not id then return nil end
    for i = 1, #list do
        if list[i].id == id then return list[i] end
    end
    return nil
end

-- Highest score among the items not hidden that pass the filters (the first
-- one wins a tie).
local function TopScoring(list, g, level, useFrom)
    local top, topScore
    for i = 1, #list do
        local it = list[i]
        if (topScore == nil or it.score > topScore) and not g.hidden[it.id] and Passes(it, g, level, useFrom) then
            top, topScore = it, it.score
        end
    end
    return top
end

function TRM:BestForSlot(slot, level, useFrom)
    local list = TRM:BuildGearIndex()[slot.pool or slot.key]
    if not list then return nil end
    local g = TRM:GearSettings()
    level = tonumber(level) or UnitLevel("player") or 60
    -- an item the player pinned for this slot wins outright (even if hidden);
    -- otherwise the top score among the visible items that pass the filters
    local best = FindPinned(list, g.targets[slot.key])
    local manual = best and true or nil
    if not best then best = TopScoring(list, g, level, useFrom) end
    -- the cheapest step up: within 10 levels above, better than best, lowest level first
    local floorScore = best and best.score or 0
    local nextUp
    for _, it in ipairs(list) do
        if not g.hidden[it.id] and it.level > level and it.level <= level + 10 and it.score > floorScore
            and Passes(it, g, nil, useFrom) and (not nextUp or it.level < nextUp.level) then
            nextUp = it
        end
    end
    return best, nextUp, manual
end

-------------------------------------------------------------------------------
-- (2.8.0) Your tank stats now, from the game (character sheet numbers): Defense
-- skill, armor, dodge / parry / block chance, Stamina. nil fields when the game
-- does not say.
-------------------------------------------------------------------------------
local function Call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b = pcall(fn, ...)
    if not ok then return nil end
    return a, b
end

function TRM:TankStatsNow()
    local t = {}
    local base, mod = Call(UnitDefense, "player")
    if base then t.def = (tonumber(base) or 0) + (tonumber(mod) or 0) end
    local _, eff = Call(UnitArmor, "player")
    t.armor = tonumber(eff)
    t.dodge = tonumber((Call(GetDodgeChance)))
    t.parry = tonumber((Call(GetParryChance)))
    t.block = tonumber((Call(GetBlockChance)))
    local _, sta = Call(UnitStat, "player", 3)
    t.sta = tonumber(sta)
    return t
end

-- "Defense 312 - Armor 3400 - Dodge 6.1% - Parry 5.0% - Block 7.2% - Stamina 180"
function TRM:TankStatsText()
    local t = TRM:TankStatsNow()
    local pt = TRM.db and TRM.db.lang == "pt"
    local bits = {}
    local function Put(v, en, ptw, pct)
        if v then
            bits[#bits + 1] = (pt and ptw or en) .. " |cffffffff" .. (pct and string.format("%.1f%%", v) or tostring(math.floor(v + 0.5))) .. "|r"
        end
    end
    Put(t.def, "Defense", "Defesa")
    Put(t.armor, "Armor", "Armadura")
    Put(t.dodge, "Dodge", "Esquiva", true)
    Put(t.parry, "Parry", "Aparar", true)
    Put(t.block, "Block", "Bloqueio", true)
    Put(t.sta, "Stamina", "Vigor")
    return table.concat(bits, "  -  ")
end

-------------------------------------------------------------------------------
-- Stats of any item link (worn gear, tooltips, auction rows)
-------------------------------------------------------------------------------
local function Num(v) return tonumber(v) or 0 end
local function Amount(text, pattern)
    local n = text:match(pattern)
    return tonumber(n) or 0
end

-- Totals of a tooltip's "Equip:" lines (English client text; set bonuses skipped).
-- data: what C_TooltipInfo returns. Missing or unreadable data gives zeros.
function Engine.EquipTotals(data)
    local t = { hp5 = 0, hitPct = 0, critPct = 0, def = 0, ap = 0, dodgePct = 0, parryPct = 0, blockPct = 0,
        blockValue = 0, caster = false }
    local lines = type(data) == "table" and data.lines
    if type(lines) ~= "table" then return t end
    for _, line in ipairs(lines) do
        local text = type(line) == "table" and line.leftText or nil
        if type(text) == "string" and not IsSecret(text) then
            text = text:lower()
            if text:sub(1, 6) == "equip:" then
                if text:find("spell", 1, true) or text:find("healing done", 1, true) or text:find("mana per", 1, true)
                    or text:find("mana every", 1, true) or text:find("ranged attack power", 1, true) then
                    t.caster = true
                end
                local regen = text:match("(%d+) health per 5") or text:match("(%d+) health every 5")
                t.hp5 = t.hp5 + (tonumber(regen) or 0)
                t.hitPct = t.hitPct + Amount(text, "chance to hit by ([%d%.]+)%%")
                t.critPct = t.critPct + Amount(text, "critical strike by ([%d%.]+)%%")
                local def = text:match("increased defense %+(%d+)") or text:match("defense by (%d+)")
                t.def = t.def + (tonumber(def) or 0)
                t.ap = t.ap + Amount(text, "%+(%d+) attack power")
                t.dodgePct = t.dodgePct + Amount(text, "dodge an attack by ([%d%.]+)%%")
                t.parryPct = t.parryPct + Amount(text, "parry an attack by ([%d%.]+)%%")
                t.blockPct = t.blockPct + Amount(text, "block attacks with a shield by ([%d%.]+)%%")
                t.blockValue = t.blockValue + Amount(text, "block value of your shield by (%d+)")
            end
        end
    end
    return t
end

-- The game's stat table read into item field names (no tooltip lines yet).
function Engine.StatBlock(stats)
    stats = type(stats) == "table" and stats or {}
    return {
        spi = Num(stats.ITEM_MOD_SPIRIT_SHORT),
        sta = Num(stats.ITEM_MOD_STAMINA_SHORT),
        str = Num(stats.ITEM_MOD_STRENGTH_SHORT),
        agi = Num(stats.ITEM_MOD_AGILITY_SHORT),
        int = Num(stats.ITEM_MOD_INTELLECT_SHORT),
        hp5 = Num(stats.ITEM_MOD_HEALTH_REGEN_SHORT or stats.ITEM_MOD_HEALTH_REGENERATION_SHORT),
        hit = Num(stats.ITEM_MOD_HIT_RATING_SHORT or stats.ITEM_MOD_HIT_SHORT),
        crit = Num(stats.ITEM_MOD_CRIT_RATING_SHORT or stats.ITEM_MOD_CRIT_SHORT),
        def = Num(stats.ITEM_MOD_DEFENSE_SKILL_RATING_SHORT),
        dps = Num(stats.ITEM_MOD_DAMAGE_PER_SECOND_SHORT),
        armor = Num(stats.RESISTANCE0_NAME),
        ap = Num(stats.ITEM_MOD_ATTACK_POWER_SHORT) + Num(stats.ITEM_MOD_MELEE_ATTACK_POWER_SHORT),
        rangedAp = Num(stats.ITEM_MOD_RANGED_ATTACK_POWER_SHORT),
        blockValue = Num(stats.ITEM_MOD_BLOCK_VALUE_SHORT),
    }
end

function Engine.StatsOf(ref)
    local api = TRM.API and TRM.API.GetItemStats
    if not api or ref == nil then return nil end
    local ok, stats = pcall(api, ref)
    return ok and type(stats) == "table" and stats or nil
end

function TRM:LinkStatsRaw(link)
    local s = Engine.StatBlock(link and Engine.StatsOf(link))
    local tip
    if link and C_TooltipInfo and C_TooltipInfo.GetHyperlink then
        local ok, data = pcall(C_TooltipInfo.GetHyperlink, link)
        if ok then tip = data end
    end
    local eq = Engine.EquipTotals(tip)
    local out = {
        spi = s.spi, sta = s.sta, str = s.str, agi = s.agi,
        hp5 = math.max(s.hp5, eq.hp5),          -- the same bonus described twice: take it once
        hit = s.hit, crit = s.crit, def = s.def, dps = s.dps, armor = s.armor,
        ap = s.ap > 0 and s.ap or eq.ap,
        blockValue = s.blockValue > 0 and s.blockValue or eq.blockValue,
        hitPct = eq.hitPct, critPct = eq.critPct,
        dodgePct = eq.dodgePct, parryPct = eq.parryPct, blockPct = eq.blockPct,
    }
    out.score = TRM:ItemScore(out)
    return out
end

-- A link's stats never change: keep up to 500, then start over.
local linkStats, linkCount = {}, 0
TRM.memCaches["Item link stats (LinkStats)"] = { function() return linkStats end, function() wipe(linkStats) linkCount = 0 end }

function TRM:LinkStats(link)
    if type(link) ~= "string" or IsSecret(link) then return TRM:LinkStatsRaw(nil) end
    local st = linkStats[link]
    if not st then
        if linkCount >= 500 then
            wipe(linkStats)
            linkCount = 0
        end
        st = TRM:LinkStatsRaw(link)
        linkStats[link] = st
        linkCount = linkCount + 1
    end
    st.score = TRM:ItemScore(st)       -- weights may have changed since
    return st
end

-------------------------------------------------------------------------------
-- What you wear
-------------------------------------------------------------------------------
local Instant = GetItemInfoInstant or (C_Item and C_Item.GetItemInfoInstant)

-- Two rows share the main hand and two share the off hand: show the worn item
-- only on the row of its kind.
local function RowWears(slot, link)
    if not (slot.weapon or slot.offhand) or not Instant then return true end
    local ok, _, _, _, loc = pcall(Instant, link)
    if not ok or type(loc) ~= "string" then return true end
    if slot.weapon == "2H" then return loc == "INVTYPE_2HWEAPON" end
    if slot.weapon == "1H" then return loc ~= "INVTYPE_2HWEAPON" end
    if slot.offhand == "shield" then return loc == "INVTYPE_SHIELD" end
    return loc ~= "INVTYPE_SHIELD"
end

function TRM:EquippedSpirit()
    local byKey, total, counted = {}, 0, {}
    for _, slot in ipairs(TRM.Slots) do
        local link = GetInventoryItemLink("player", slot.inv)
        if type(link) ~= "string" or IsSecret(link) or not RowWears(slot, link) then link = nil end
        if link then
            local st = TRM:LinkStats(link)
            byKey[slot.key] = { link = link, spi = st.spi, score = st.score }
            if not counted[slot.inv] then
                counted[slot.inv] = true
                total = total + st.spi
            end
        else
            byKey[slot.key] = { link = nil, spi = 0, score = 0 }
        end
    end
    return byKey, total
end

function TRM:ItemSpirit(link)
    local stats = link and Engine.StatsOf(link)
    return stats and Num(stats.ITEM_MOD_SPIRIT_SHORT) or 0
end

TRM.loadedFiles = TRM.loadedFiles or {}
TRM.loadedFiles["Gear.lua"] = true
