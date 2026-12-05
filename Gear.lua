-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...

-- Spirit gear database: indexes the items Scanner.lua found, by slot.

TRM.Slots = {
    { key = "Head", label = "Head", inv = 1 },
    { key = "Neck", label = "Neck", inv = 2 },
    { key = "Shoulder", label = "Shoulder", inv = 3 },
    { key = "Back", label = "Back", inv = 15 },
    { key = "Chest", label = "Chest", inv = 5 },
    { key = "Wrist", label = "Wrist", inv = 9 },
    { key = "Hands", label = "Hands", inv = 10 },
    { key = "Waist", label = "Waist", inv = 6 },
    { key = "Legs", label = "Legs", inv = 7 },
    { key = "Feet", label = "Feet", inv = 8 },
    { key = "Finger0", label = "Ring 1", inv = 11, pool = "Finger" },
    { key = "Finger1", label = "Ring 2", inv = 12, pool = "Finger" },
    { key = "Trinket0", label = "Trinket 1", inv = 13, pool = "Trinket" },
    { key = "Trinket1", label = "Trinket 2", inv = 14, pool = "Trinket" },
    { key = "OneHand", label = "One-Hand", inv = 16, weapon = "1H" },
    { key = "TwoHand", label = "Two-Hand", inv = 16, weapon = "2H" },
    { key = "SecondaryHand", label = "Off Hand", inv = 17, offhand = "weapon" },
    { key = "Shield", label = "Shield", inv = 17, offhand = "shield" },
    { key = "Ranged", label = "Ranged", inv = 18 },
}

-- Each equip location feeds one or more slot lists. One-handers also show
-- under Off Hand (warriors dual wield); held-in-off-hand caster items are out.
local LOC_TO_POOLS = {
    INVTYPE_WEAPON = { "OneHand", "SecondaryHand" },
    INVTYPE_WEAPONMAINHAND = { "OneHand" },
    INVTYPE_2HWEAPON = { "TwoHand" },
    INVTYPE_WEAPONOFFHAND = { "SecondaryHand" },
    INVTYPE_SHIELD = { "Shield" },
}
local LOC_TO_POOL = {
    INVTYPE_HEAD = "Head", INVTYPE_NECK = "Neck", INVTYPE_SHOULDER = "Shoulder",
    INVTYPE_CLOAK = "Back", INVTYPE_CHEST = "Chest", INVTYPE_ROBE = "Chest",
    INVTYPE_WRIST = "Wrist", INVTYPE_HAND = "Hands", INVTYPE_WAIST = "Waist",
    INVTYPE_LEGS = "Legs", INVTYPE_FEET = "Feet", INVTYPE_FINGER = "Finger",
    INVTYPE_TRINKET = "Trinket",
    INVTYPE_RANGED = "Ranged", INVTYPE_RANGEDRIGHT = "Ranged", INVTYPE_THROWN = "Ranged",
}

local ARMOR_NAMES = { [1] = "Cloth", [2] = "Leather", [3] = "Mail", [4] = "Plate", [6] = "Shield" }
local KNOWN_SUB = { Cloth = 1, Leather = 2, Mail = 3, Plate = 4, Shield = 6 }   -- KnownItems "type" -> subclass

function TRM.PoolsForLoc(loc)
    return LOC_TO_POOLS[loc] or (LOC_TO_POOL[loc] and { LOC_TO_POOL[loc] }) or nil
end

-- Weapon and armor types the player can switch on or off (Options -> Weapons
-- and armor). Saved per character in GearSettings().allow; default on, cloth off.
TRM.TYPE_DEFS = {
    weapons = {
        { key = "axe1", label = "One-Handed Axes", class = 2, sub = 0 },
        { key = "mace1", label = "One-Handed Maces", class = 2, sub = 4 },
        { key = "sword1", label = "One-Handed Swords", class = 2, sub = 7 },
        { key = "axe2", label = "Two-Handed Axes", class = 2, sub = 1 },
        { key = "mace2", label = "Two-Handed Maces", class = 2, sub = 5 },
        { key = "sword2", label = "Two-Handed Swords", class = 2, sub = 8 },
        { key = "polearm", label = "Polearms", class = 2, sub = 6 },
        { key = "staff", label = "Staves", class = 2, sub = 10 },
        { key = "dagger", label = "Daggers", class = 2, sub = 15 },
        { key = "fist", label = "Fist Weapons", class = 2, sub = 13 },
        { key = "bow", label = "Bows", class = 2, sub = 2 },
        { key = "crossbow", label = "Crossbows", class = 2, sub = 18 },
        { key = "gun", label = "Guns", class = 2, sub = 3 },
        { key = "thrown", label = "Thrown", class = 2, sub = 16 },
    },
    armor = {
        { key = "cloth", label = "Cloth", class = 4, sub = 1, default = false },
        { key = "leather", label = "Leather", class = 4, sub = 2 },
        { key = "mail", label = "Mail", class = 4, sub = 3 },
        { key = "plate", label = "Plate", class = 4, sub = 4 },
        { key = "shield", label = "Shields", class = 4, sub = 6 },
    },
}
local TYPE_BY_CLASS = {}
for _, group in pairs(TRM.TYPE_DEFS) do
    for _, d in ipairs(group) do
        TYPE_BY_CLASS[d.class * 100 + d.sub] = d
    end
end

function TRM:TypeEnabled(def)
    local v = self:GearSettings().allow[def.key]
    if v == nil then
        return def.default ~= false
    end
    return v
end

function TRM:SetTypeEnabled(key, on)
    self:GearSettings().allow[key] = on and true or false
    self.gearIndex = nil
end

-- False when the item's weapon or armor type is switched off. Cloaks (cloth in
-- the item data), necks, rings and trinkets always pass.
function TRM:ItemTypeAllowed(it)
    if it.equipLoc == "INVTYPE_CLOAK" or not it.classID then
        return true
    end
    local def = TYPE_BY_CLASS[it.classID * 100 + (it.subclassID or -1)]
    return not def or self:TypeEnabled(def)
end

-- Warriors can't use: wands (2/19), librams/idols/totems/relics (4/7-11),
-- and held-in-off-hand caster items are pointless for regen tanks but allowed.
local function WarriorCanUse(classID, subclassID, equipLoc)
    if classID == 2 and subclassID == 19 then
        return false
    end
    -- Cloth and leather pass here; the player's type switches (ItemTypeAllowed)
    -- and the level caps in MakeItem decide whether they show.
    if classID == 4 and subclassID and subclassID >= 7 then
        return false
    end
    return true
end

TRM.gearIndex = nil
-- Short "where from" tag: dungeon, Crafted, Quest, PvP, or BoE.
function TRM.SourceFor(id, bind)
    local s = TRM.Sources and TRM.Sources[id]
    if s then return s end
    -- (1.8.9) a reputation reward ((2.2.0) TRC's item database): "Darkspear Raiders, Honored"
    local r = TRM.Rep and TRM.Rep:ForItem(id)
    if r then return (r.faction or "?") .. ", " .. TRM.Rep.StandingName(r.rank) end
    if bind == 2 then return "BoE" end
    return nil
end

-- Raid loot is hidden unless the player turns on "Raids" (raids open later).
TRM.RAID_SOURCES = { MC = true, Ony = true, ZG = true, BWL = true, AQ20 = true, AQ40 = true,
    Naxx = true, ["World Boss"] = true, Hyjal = true }
function TRM:RaidHidden(it)
    -- (2.3.2) always hidden: raid drops are not revealed on WoW Forever yet
    return it.source and TRM.RAID_SOURCES[it.source] or false
end

TRM.MAIL_MAX_LEVEL = 50     -- warriors wear plate past this
TRM.LEATHER_MAX_LEVEL = 40  -- leather only while it still competes with mail

-- Items with no required level (mostly quest rewards) list at about the level
-- you can get them: the quest sits a few levels under the reward's item level.
-- (Using the item level itself hid rewards like Amberglow Talisman, ilvl 44,
-- from a level 39 who could already wear it.)
local QUEST_LEVEL_OFFSET = 6
function TRM.EstimateLevel(iLevel, reqLevel)
    if reqLevel and reqLevel > 0 then
        return reqLevel
    end
    -- Options -> Gear list can turn the estimate off (back to the item level)
    local offset = (TRM.db and TRM.db.estimateQuestLevel == false) and 0 or QUEST_LEVEL_OFFSET
    return math.max(1, math.min((iLevel or 0) - offset, 60))
end
local pending = 0
local gearDirty = true

-------------------------------------------------------------------------------
-- Scoring: one number that ranks gear for a Spirit-stacking Troll warrior.
-- Spirit is the core stat; 1 HP5 = 2 Spirit (about equal for in-combat regen);
-- the rest keep solid warrior pieces (like Direwing Legguards) above
-- Spirit-only ones. Tune with /trm weight <stat> <value>.
-------------------------------------------------------------------------------
TRM.DEFAULT_WEIGHTS = {
    spi = 1.0, hp5 = 2.0, sta = 0.75, str = 0.6, agi = 0.5,
    hit = 0.5, crit = 0.5, def = 0.3, hitPct = 6, critPct = 6, armor = 0,
    dps = 3.0,      -- weapons: damage matters most, Spirit breaks ties
}

-- Cached: ItemScore runs for every item in a list, so don't rebuild this table
-- each time. Anything that changes a weight must clear TRM.weightsCache.
function TRM:Weights()
    if self.weightsCache then
        return self.weightsCache
    end
    self.db.weights = self.db.weights or {}
    local w = {}
    for k, v in pairs(TRM.DEFAULT_WEIGHTS) do
        w[k] = self.db.weights[k] or v
    end
    self.weightsCache = w
    return w
end

-- After a weight changes: every cached score is stale.
function TRM:InvalidateScores()
    self.weightsCache = nil
    self.tankWeightsCache = nil
    self.gearIndex = nil
    self.equippedCache = nil
    if self.tooltipCache then wipe(self.tooltipCache) end
    if self.TankBis then self.TankBis:Reset() end      -- (2.1.0) the BiS tank items too
end

-- The Regen score alone: your Stat weights page (the item tooltip's Regen line).
function TRM:RegenScore(it)
    local w = self:Weights()
    return (it.spi or 0) * w.spi + (it.hp5 or 0) * w.hp5 + (it.sta or 0) * w.sta
        + (it.str or 0) * w.str + (it.agi or 0) * w.agi + (it.hit or 0) * w.hit
        + (it.crit or 0) * w.crit + (it.def or 0) * w.def + (it.hitPct or 0) * w.hitPct
        + (it.critPct or 0) * w.critPct + (it.armor or 0) * w.armor + (it.dps or 0) * w.dps
end

-- (1.9.9) Spirit + Tank: on by default (the user is a regen warrior tank).
-- Off: the Regen score as before. Switch: Gear finder tab, or Options.
function TRM:ScoreTank()
    return not (self.db and self.db.scoreTank == false)
end

-- Your Tank weights (Options -> Tank weights; Spirit and HP5 follow your
-- Regen weights there), cached like Weights().
function TRM:TankWeights()
    if self.tankWeightsCache then return self.tankWeightsCache end
    local C = self.SpecCompare
    if not (C and C.Weights) then return nil end
    self.tankWeightsCache = C:Weights("prot")
    return self.tankWeightsCache
end

-- One number that ranks gear everywhere (lists, targets, upgrades, BiS):
-- Spirit + Tank = Spirit and HP5 first, then Stamina, armor, Defense,
-- dodge, parry, block (your Tank weights), plus weapon DPS (your Regen DPS
-- weight). Spirit + Tank off: the Regen score.
function TRM:ItemScore(it)
    local tw = self:ScoreTank() and self:TankWeights()
    if not tw then return self:RegenScore(it) end
    local s = (it.dps or 0) * (self:Weights().dps or 0)
    for k, w in pairs(tw) do
        if k ~= "dps" then s = s + (it[k] or 0) * w end      -- DPS counted once, above
    end
    return s
end

-- (1.9.9) Where an item comes from, for the Gear finder tab's "From:" filter:
-- quest, craft, drop, pvp, rep, boe (world drop / auction house) or other.
-- Our source list first, then (2.2.0) TRC's own item database
-- (TRM.ItemSource: quest, craft, rep, drop, vendor, pvp), then the bind
-- type. No other add-on is asked, so the answer is final the first time.
local KIND_OF_SOURCE = { Quest = "quest", Crafted = "craft", PvP = "pvp" }
function TRM.SourceKind(it)
    if it.kind then return it.kind end
    local id = it.id
    local kn = TRM.KnownItems and id and TRM.KnownItems[id]
    local src = (TRM.Sources and TRM.Sources[id]) or (it.known and it.known.source) or (kn and kn.source)
    local k = type(src) == "string" and (KIND_OF_SOURCE[src] or "drop") or nil
    local IS = TRM.ItemSource
    if not k and id and IS then
        k = IS:Kind(id)
        -- a world drop that binds on equip: found anywhere, bought on the AH
        if k == "drop" and it.bind == 2 and IS:WorldDropOnly(id) then k = "boe" end
        -- a plain vendor item: "Other" (the filter has no vendor button)
        if k == "vendor" then k = "other" end
    end
    -- bind on pickup with no quest, recipe or vendor behind it: a drop
    if not k and it.bind == 1 then k = "drop" end
    if not k and it.bind == 2 then k = "boe" end
    k = k or "other"
    it.kind = k
    return k
end

-- The "From:" buttons: key, English, Portuguese, tooltip
TRM.GEAR_FROM = {
    { "all", "All", "Todos", "Every source", "Todas as fontes" },
    { "quest", "Quest", "Missão", "Quest rewards (TRC's item database)", "Recompensas de missão (banco de itens do TRC)" },
    { "craft", "Craft", "Craft", "Crafted by a profession (TRC's item database)", "Feitos por profissão (banco de itens do TRC)" },
    { "drop", "Drop", "Drop", "Dungeon, raid and boss drops", "Drops de masmorra, raide e chefe" },
    { "boe", "BoE / AH", "BoE / AH", "Bind on equip with no known source: world drops, buy them on the auction house", "Vincula ao equipar sem fonte conhecida: drops do mundo, compre na casa de leilões" },
    { "other", "Other", "Outros", "PvP, reputation, vendors and unknown sources", "PvP, reputação, vendedores e fontes desconhecidas" },
}
function TRM:FromOK(it)
    local f = self:GearSettings().from
    if not f or f == "all" then return true end
    local k = TRM.SourceKind(it)
    if f == "other" then return k == "pvp" or k == "rep" or k == "other" end
    return k == f
end

-- Per-character gear tab settings.
function TRM:GearSettings()
    local g = self.char.gear
    if not g then
        g = { sort = "score", hideAbove = false, hp5 = true, showHidden = false, hidden = {}, targets = {} }
        self.char.gear = g
    end
    g.hidden = g.hidden or {}
    g.targets = g.targets or {}
    if g.hp5 == nil then g.hp5 = true end
    g.allow = g.allow or {}
    if g.leather == false and g.allow.leather == nil then g.allow.leather = false end   -- old gear-tab switch
    g.leather = nil
    if g.capLeather == nil then g.capLeather = true end
    if g.capMail == nil then g.capMail = true end
    return g
end

function TRM:MarkGearDirty()
    gearDirty = true
    self.equippedCache = nil
    if self.TankBis then self.TankBis:Reset() end      -- (2.1.0) mail / leather caps may have changed
    if self.RefreshGearTab then
        self:RefreshGearTab()
    end
end

function TRM:OnItemInfo()
    if pending > 0 then
        self.gearIndex = nil
        if not self.itemInfoTimer and C_Timer then
            self.itemInfoTimer = true
            C_Timer.After(1, function()
                TRM.itemInfoTimer = nil
                if TRM.RefreshGearTab then TRM:RefreshGearTab() end
            end)
        end
    end
end

local BIND_TEXT = { [1] = "BoP", [2] = "BoE", [3] = "BoU", [4] = "Quest" }

-- (2.5.7) Gear entries keep only the stats they have: a stat that is 0 is not
-- stored and reads as 0 through a shared metatable (twoHand / estimated false
-- are left out too: nil reads the same). A full entry had 35+ keys, a 64-slot
-- hash (~2.6 KB); most items carry 3 to 6 stats, so about half that, for every
-- item in the gear lists, the tank list, tier pieces and tooltips.
local STAT_KEYS = { "spi", "sta", "str", "agi", "armor", "hp5", "hit", "crit", "def", "hitPct", "critPct",
    "dps", "ap", "dodgePct", "parryPct", "blockPct", "blockValue" }
local IS_STAT = {}
for _, k in ipairs(STAT_KEYS) do IS_STAT[k] = true end
local DROP_FALSE = { twoHand = true, estimated = true }
local ITEM_MT = { __index = function(_, k) if IS_STAT[k] then return 0 end end }
TRM.ITEM_STAT_KEYS = STAT_KEYS
-- A slim copy of a gear entry (built anew: a Lua table never shrinks).
function TRM.SlimItem(src)
    local out = {}
    for k, v in pairs(src) do
        if not ((IS_STAT[k] and v == 0) or (DROP_FALSE[k] and v == false)) then out[k] = v end
    end
    return setmetatable(out, ITEM_MT)
end

-- One gear entry from a saved stat record `s`. itemRef is an item ID or link
-- (an auction's link keeps its random suffix, so its name says "of the Whale").
-- Returns item, pools; or nil, "notready" while the game hasn't sent the item;
-- or nil when it doesn't belong in the lists. (2.5.7) keepMail: skip the mail
-- level cap (TankBis: tank staples such as Savage Gladiator Chain are mail).
function TRM:MakeItem(id, s, itemRef, keepMail)
    local name, link, quality, iLevel, reqLevel, _, _, _, equipLoc, texture, _, classID, subclassID, bind =
        TRM.API.GetItemInfo(itemRef or id)
    if not name or name:find("^Item #?%d+$") or not equipLoc or equipLoc == "" then
        return nil, "notready"
    end
    id = id or tonumber((link or ""):match("item:(%d+)"))
    local pools = TRM.PoolsForLoc(equipLoc)
    if not pools or not WarriorCanUse(classID, subclassID, equipLoc) then
        return nil
    end
    iLevel, reqLevel = iLevel or 0, reqLevel or 0
    local level = TRM.EstimateLevel(iLevel, reqLevel)
    local g = self:GearSettings()
    if classID == 4 and equipLoc ~= "INVTYPE_CLOAK" then
        -- warriors are in plate by these levels
        if subclassID == 3 and g.capMail and not keepMail and level > TRM.MAIL_MAX_LEVEL then return nil end
        if subclassID == 2 and g.capLeather and level > TRM.LEATHER_MAX_LEVEL then return nil end
    end
    local item = {
        id = id, name = name, link = link, quality = quality or 1,
        iLevel = iLevel, reqLevel = reqLevel, level = level, estimated = reqLevel == 0,
        icon = texture, bind = bind or 0, bindText = BIND_TEXT[bind or 0] or "",
        spi = s[1] or 0, sta = s[2] or 0, str = s[3] or 0, agi = s[4] or 0, armor = s[5] or 0,
        hp5 = s[6] or 0, hit = s[7] or 0, crit = s[8] or 0, def = s[9] or 0,
        hitPct = s[10] or 0, critPct = s[11] or 0, dps = s[15] or 0,
        -- (1.9.9) tank stats (records from before rules 12 have none until re-checked)
        ap = s[16] or 0, dodgePct = s[17] or 0, parryPct = s[18] or 0, blockPct = s[19] or 0, blockValue = s[20] or 0,
        armorType = classID == 4 and equipLoc ~= "INVTYPE_CLOAK" and ARMOR_NAMES[subclassID] or nil,
        twoHand = equipLoc == "INVTYPE_2HWEAPON",
        classID = classID, subclassID = subclassID, equipLoc = equipLoc,
    }
    item = TRM.SlimItem(item)
    item.score = self:ItemScore(item)
    return item, pools
end

function TRM:BuildGearIndex()
    if self.gearIndex then
        return self.gearIndex, pending
    end
    local index = {}
    pending = 0
    local added = {}
    local known = TRM.KnownItems or {}
    -- the other faction's Alterac Valley gear (Stormpike for Horde, Frostwolf
    -- for Alliance). Kept in the saved list for alts, just not shown.
    local otherFaction = UnitFactionGroup("player") == "Alliance" and "Frostwolf" or "Stormpike"
    for id, s in pairs(TRM.db.items or {}) do
        local name, link, quality, iLevel, reqLevel, _, _, _, equipLoc, texture, _, classID, subclassID, bind = TRM.API.GetItemInfo(id)
        -- Forever answers "Item 12345" until the real data is cached.
        if not name or name:find("^Item #?%d+$") or not equipLoc or equipLoc == "" then
            if not known[id] then pending = pending + 1 end
        elseif TRM.IsFakeItem(name) or TRM.IsExcludedItem(name) or not TRM.WarriorAllowed(id) then
            TRM.db.items[id] = nil      -- drop it from the saved database too
        elseif name:find(otherFaction) then
            -- not for this faction: skip
        else
            local item, pools = self:MakeItem(id, s)
            if item then
                item.source = TRM.SourceFor(id, bind)
                    or (known[id] and known[id].source)
                added[id] = true
                for _, pool in ipairs(pools) do
                    index[pool] = index[pool] or {}
                    table.insert(index[pool], item)
                end
            end
        end
    end
    -- (2.5.7) TRC's tank list (Data/TankItems.lua), so Gear finder and Easy
    -- upgrades offer tank pieces with no Spirit too. TankBis builds them (lazy,
    -- kept, requests capped) and applies raid, side and mail-cap rules; the
    -- type switches and level filters apply in GearList / BestForSlot as for
    -- every item. Spirit + Tank off: only the ones with Spirit or HP5 (and
    -- the rest is not counted as loading).
    local TB = self.TankBis
    if TB and TB.IndexItems then
        local tankOn = self:ScoreTank()
        local extra, waiting = TB:IndexItems(TRM.db.items, known)
        pending = pending + waiting     -- (2.6.0) always: a late item with Spirit / HP5 must rebuild the index
        for _, item in ipairs(extra) do
            if not added[item.id] and (tankOn or item.spi > 0 or item.hp5 > 0)
                and not TRM.IsFakeItem(item.name) and not TRM.IsExcludedItem(item.name)
                and not item.name:find(otherFaction) then
                added[item.id] = true
                for _, pool in ipairs(item.pools) do
                    index[pool] = index[pool] or {}
                    table.insert(index[pool], item)
                end
            end
        end
    end
    -- Known items the game hasn't described yet: show them from our own data.
    local GetIcon = C_Item and C_Item.GetItemIconByID
    for id, k in pairs(known) do
        local pools = not added[id] and (LOC_TO_POOLS[k.loc] or (LOC_TO_POOL[k.loc] and { LOC_TO_POOL[k.loc] }))
        local kLevel = TRM.EstimateLevel(k.ilvl, k.req)
        local g = self:GearSettings()
        if pools and k.type == "Mail" and g.capMail and kLevel > TRM.MAIL_MAX_LEVEL then
            pools = nil
        end
        if pools and k.type == "Leather" and g.capLeather and kLevel > TRM.LEATHER_MAX_LEVEL then
            pools = nil
        end
        if pools then
            local item = {
                id = id, name = k.name, link = nil, quality = k.q or 3, static = true, known = k,
                iLevel = k.ilvl or 0, reqLevel = k.req or 0, level = kLevel,
                estimated = not (k.req and k.req > 0), icon = GetIcon and GetIcon(id) or "Interface\\Icons\\INV_Misc_QuestionMark",
                bind = k.bind or 0, bindText = BIND_TEXT[k.bind or 0] or "",
                spi = k.spi or 0, sta = k.sta or 0, str = k.str or 0, agi = k.agi or 0, armor = k.armor or 0,
                hp5 = k.hp5 or 0, hit = k.hit or 0, crit = k.crit or 0, def = k.def or 0,
                hitPct = k.hitPct or 0, critPct = k.critPct or 0, dps = k.dps or 0,
                ap = k.ap or 0, dodgePct = k.dodgePct or 0, parryPct = k.parryPct or 0, blockPct = k.blockPct or 0, blockValue = k.blockValue or 0,
                armorType = k.type, twoHand = k.loc == "INVTYPE_2HWEAPON",
                classID = KNOWN_SUB[k.type] and 4 or nil, subclassID = KNOWN_SUB[k.type], equipLoc = k.loc,
                source = TRM.SourceFor(id, k.bind) or k.source,
            }
            item = TRM.SlimItem(item)
            item.score = self:ItemScore(item)
            for _, pool in ipairs(pools) do
                index[pool] = index[pool] or {}
                table.insert(index[pool], item)
            end
        end
    end
    -- Ranked items (Stormpike / Frostwolf Insignia Rank 1-6): keep only the
    -- highest rank of each, since the ranks are one upgraded trinket.
    for pool, list in pairs(index) do
        local best = {}
        for _, item in ipairs(list) do
            local base, rank = (item.name or ""):match("^(.-)%s*Rank (%d+)$")
            if base and base:find("Insignia") then
                rank = tonumber(rank)
                if not best[base] or rank > best[base].rank then
                    best[base] = { rank = rank, item = item }
                end
            end
        end
        if next(best) then
            local kept = {}
            for _, item in ipairs(list) do
                local base = (item.name or ""):match("^(.-)%s*Rank %d+$")
                if not (base and best[base]) or best[base].item == item then
                    table.insert(kept, item)
                end
            end
            index[pool] = kept
        end
    end
    self.gearIndex = index
    return index, pending
end

local SORTS = {
    score = function(a, b)
        if a.score ~= b.score then return a.score > b.score end
        return a.level < b.level
    end,
    spirit = function(a, b)
        if a.spi ~= b.spi then return a.spi > b.spi end
        return a.score > b.score
    end,
    level = function(a, b)
        if a.level ~= b.level then return a.level > b.level end
        return a.score > b.score
    end,
    bind = function(a, b)
        local ab, bb = a.bind == 2 and 0 or 1, b.bind == 2 and 0 or 1
        if ab ~= bb then return ab < bb end
        return a.score > b.score
    end,
}
TRM.GEAR_SORTS = { { "score", "Score" }, { "spirit", "Spirit" }, { "level", "Level" }, { "bind", "BoE first" } }

-- The list shown for a slot after filters and sorting.
function TRM:GearList(slot, forDisplay)
    local g = self:GearSettings()
    local index = self:BuildGearIndex()
    local src = index[slot.pool or slot.key] or {}
    local level = UnitLevel("player")
    local out = {}
    for _, it in ipairs(src) do
        local hidden = g.hidden[it.id]
        local ok = (g.hp5 or it.spi > 0)
            and (not g.hideAbove or it.level <= level)
            and not self:RaidHidden(it)
            and self:ItemTypeAllowed(it)
            and self:FromOK(it)
            and (not hidden or (forDisplay and g.showHidden))
        if ok then
            it.hidden = hidden       -- it.score was set when the index was built
            out[#out + 1] = it
        end
    end
    table.sort(out, SORTS[g.sort] or SORTS.score)
    return out
end

-- An item link's stats never change: read once, kept. The score is worked
-- out again on every call (your weights can change).
-- (2.5.7) at most LINK_STATS_MAX links (each entry is a ~20-field table, ~1 KB:
-- 3000 was up to ~3 MB of item links hovered once)
local statsCache, statsCount = {}, 0
local LINK_STATS_MAX = 500
TRM.memCaches = TRM.memCaches or {}     -- (2.5.7) name -> { get, clear }: TRM:MemReport and Optimize now
TRM.memCaches["Item link stats (LinkStats)"] = { function() return statsCache end, function() wipe(statsCache) statsCount = 0 end }
function TRM:LinkStats(link)
    if not link then return self:LinkStatsRaw(link) end
    local it = statsCache[link]
    if not it then
        it = self:LinkStatsRaw(link)
        if statsCount >= LINK_STATS_MAX then wipe(statsCache) statsCount = 0 end
        statsCache[link] = it
        statsCount = statsCount + 1
    end
    it.score = self:ItemScore(it)
    return it
end

-- Score for an equipped item link (stats + HP5 from its tooltip).
function TRM:LinkStatsRaw(link)
    local GetItemStats = TRM.API.GetItemStats
    local st = (link and GetItemStats and GetItemStats(link)) or {}
    local it = {
        spi = st.ITEM_MOD_SPIRIT_SHORT or 0, sta = st.ITEM_MOD_STAMINA_SHORT or 0,
        str = st.ITEM_MOD_STRENGTH_SHORT or 0, agi = st.ITEM_MOD_AGILITY_SHORT or 0,
        hp5 = st.ITEM_MOD_HEALTH_REGEN_SHORT or st.ITEM_MOD_HEALTH_REGENERATION_SHORT or 0,
        hit = st.ITEM_MOD_HIT_RATING_SHORT or 0, crit = st.ITEM_MOD_CRIT_RATING_SHORT or 0,
        def = st.ITEM_MOD_DEFENSE_SKILL_RATING_SHORT or 0, hitPct = 0, critPct = 0,
        dps = st.ITEM_MOD_DAMAGE_PER_SECOND_SHORT or 0,
        armor = st.RESISTANCE0_NAME or 0,
        -- for the Tank comparison in item tooltips
        ap = (st.ITEM_MOD_ATTACK_POWER_SHORT or 0) + (st.ITEM_MOD_MELEE_ATTACK_POWER_SHORT or 0),
        dodgePct = 0, parryPct = 0, blockPct = 0, blockValue = st.ITEM_MOD_BLOCK_VALUE_SHORT or 0,
    }
    local tipHp5 = 0
    if link and C_TooltipInfo and C_TooltipInfo.GetHyperlink then
        local ok, data = pcall(C_TooltipInfo.GetHyperlink, link)
        if ok and data and data.lines then
            for _, line in ipairs(data.lines) do
                local l = line.leftText and line.leftText:lower()
                if l and l:find("^equip:") then
                    local hp = l:match("(%d+) health per 5") or l:match("(%d+) health every 5")
                    if hp then tipHp5 = tipHp5 + tonumber(hp) end
                    local hit = l:match("chance to hit by ([%d%.]+)%%")
                    if hit then it.hitPct = it.hitPct + tonumber(hit) end
                    local crit = l:match("critical strike by ([%d%.]+)%%")
                    if crit then it.critPct = it.critPct + tonumber(crit) end
                    local ap = l:match("%+(%d+) attack power")
                    if ap and it.ap == 0 then it.ap = tonumber(ap) end
                    local dodge = l:match("dodge an attack by ([%d%.]+)%%")
                    if dodge then it.dodgePct = it.dodgePct + tonumber(dodge) end
                    local parry = l:match("parry an attack by ([%d%.]+)%%")
                    if parry then it.parryPct = it.parryPct + tonumber(parry) end
                    local block = l:match("block attacks with a shield by ([%d%.]+)%%")
                    if block then it.blockPct = it.blockPct + tonumber(block) end
                    local bv = l:match("block value of your shield by (%d+)")
                    if bv and it.blockValue == 0 then it.blockValue = tonumber(bv) end
                end
            end
        end
    end
    it.hp5 = math.max(it.hp5, tipHp5)   -- same HP5, two places: count it once
    it.score = self:ItemScore(it)
    return it
end

function TRM:ItemSpirit(link)
    local GetItemStats = TRM.API.GetItemStats
    if not link or not GetItemStats then
        return 0
    end
    local stats = GetItemStats(link)
    return stats and (stats.ITEM_MOD_SPIRIT_SHORT or 0) or 0
end

-- Equipped items per slot (spirit and score) and total gear Spirit.
function TRM:EquippedSpirit()
    local out, total = {}, 0
    local GetInstant = GetItemInfoInstant or (C_Item and C_Item.GetItemInfoInstant)
    local counted = {}
    for _, slot in ipairs(TRM.Slots) do
        local link = GetInventoryItemLink("player", slot.inv)
        if slot.weapon and link and GetInstant then
            -- Only the row matching what's equipped (1H vs 2H) gets the weapon.
            local _, _, _, loc = GetInstant(link)
            if (slot.weapon == "2H") ~= (loc == "INVTYPE_2HWEAPON") then
                link = nil
            end
        end
        if slot.offhand and link and GetInstant then
            -- Off-hand slot: a shield shows on the Shield row, a weapon on Off Hand.
            local _, _, _, loc = GetInstant(link)
            if (slot.offhand == "shield") ~= (loc == "INVTYPE_SHIELD") then
                link = nil
            end
        end
        local st = link and self:LinkStats(link) or { spi = 0, score = 0 }
        out[slot.key] = { link = link, spi = st.spi, score = st.score }
        if not counted[slot.inv] and link then
            counted[slot.inv] = true
            total = total + st.spi
        end
    end
    return out, total
end

-- Target for a slot: your own pick if you made one, else the best score at
-- or below `level`. Also returns the next upgrade within 10 levels.
-- (1.9.9) useFrom: only from the Gear finder tab's "From:" choice.
function TRM:BestForSlot(slot, level, useFrom)
    local g = self:GearSettings()
    local index = self:BuildGearIndex()
    local src = index[slot.pool or slot.key]
    if not src then
        return nil
    end
    local best, manual
    local pick = g.targets[slot.key]
    if pick then
        for _, it in ipairs(src) do
            if it.id == pick then
                best, manual = it, true
                break
            end
        end
    end
    if not best then
        for _, it in ipairs(src) do
            if not g.hidden[it.id] and (g.hp5 or it.spi > 0) and it.level <= level and not self:RaidHidden(it)
                and self:ItemTypeAllowed(it) and (not useFrom or self:FromOK(it)) then
                if not best or it.score > best.score then
                    best = it
                end
            end
        end
    end
    local floor = best and best.score or 0
    local nextUp
    for _, it in ipairs(src) do
        if not g.hidden[it.id] and (g.hp5 or it.spi > 0) and it.level > level and it.level <= level + 10
            and not self:RaidHidden(it)
            and self:ItemTypeAllowed(it)
            and (not useFrom or self:FromOK(it))
            and it.score > floor then
            if not nextUp or it.level < nextUp.level then
                nextUp = it
            end
        end
    end
    return best, nextUp, manual
end
