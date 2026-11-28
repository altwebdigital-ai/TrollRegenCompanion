-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...

-- Item comparison for item tooltips (a regen troll first: Spirit and HP5 lead
-- every spec): how much an item gains or loses over
-- what you wear in that slot, for three ways to play a warrior:
--   Regen       the add-on's own Spirit-stacking score (your weights, /trm weight)
--   Fury        damage: Strength, Attack Power, crit, hit, weapon DPS
--   Protection  survival: Stamina, armor, Defense, avoidance, block
-- plus a warning when the armor is a lighter type than you can wear.
--
-- The Fury and Protection weights are rough, simple rules of thumb (one
-- point of Strength = 1, the rest relative to it); they rank items, they
-- are not a simulation. The percent is the change in that score for the slot.

local C = {}
TRM.SpecCompare = C

C.PROFILES = {
    { key = "regen", name = "Regen", pt = "Regeneração" },
    -- A regen troll first: Spirit and HP5 take your Regen weights in both
    -- (see C:Weights); the combat stats below come after them.
    { key = "fury", name = "Fury", pt = "Fúria",
      w = { str = 0.6, ap = 0.3, agi = 0.4, critPct = 8, hitPct = 8, sta = 0.4, dps = 3.0 } },
    { key = "prot", name = "Protection", pt = "Proteção",
      w = { sta = 0.75, armor = 0.03, def = 0.6, agi = 0.4, str = 0.3, ap = 0.15, dodgePct = 6, parryPct = 6,
            blockPct = 5, blockValue = 0.25, hitPct = 4 } },
}

-- equip location -> inventory slot(s) it competes for
local SLOTS = {
    INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 },
    INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 },
    INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 }, INVTYPE_CLOAK = { 15 },
    INVTYPE_WEAPON = { 16, 17 }, INVTYPE_WEAPONMAINHAND = { 16 }, INVTYPE_2HWEAPON = { 16 },
    INVTYPE_SHIELD = { 17 }, INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_HOLDABLE = { 17 },
    INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 },
}

local ARMOR_NAME = { "Cloth", "Leather", "Mail", "Plate" }
local ARMOR_NAME_PT = { "tecido", "couro", "malha", "placas" }
local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end
local ARMOR_SLOTS = {
    INVTYPE_HEAD = true, INVTYPE_SHOULDER = true, INVTYPE_CHEST = true, INVTYPE_ROBE = true, INVTYPE_WAIST = true,
    INVTYPE_LEGS = true, INVTYPE_FEET = true, INVTYPE_WRIST = true, INVTYPE_HAND = true,
}

local statCache = {}
local function Stats(link)
    local s = statCache[link]
    if not s then
        s = TRM:LinkStats(link)
        statCache[link] = s
    end
    return s
end
-- gear changes: equipped items are read again
local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
f:SetScript("OnEvent", function() wipe(statCache) end)

-- Every stat a Fury or Protection weight can be set for (Options -> Fury &
-- Prot weights, or /trm specweight fury str 1.2).
C.STATS = {
    { "str", "Strength" }, { "agi", "Agility" }, { "sta", "Stamina" }, { "ap", "Attack Power" },
    { "critPct", "% Crit" }, { "hitPct", "% Hit" }, { "dps", "Weapon DPS" }, { "armor", "Armor" },
    { "def", "Defense" }, { "dodgePct", "% Dodge" }, { "parryPct", "% Parry" }, { "blockPct", "% Block" },
    { "blockValue", "Block value" }, { "hp5", "HP5" }, { "spi", "Spirit" },
}

-- Your weights for a way to play: the built-in values with your changes on top.
function C:Weights(key)
    local base = key == "fury" and C.PROFILES[2].w or C.PROFILES[3].w
    local mine = TRM.db.specWeights and TRM.db.specWeights[key] or {}
    local regen = TRM:Weights()
    local w = {}
    for _, s in ipairs(C.STATS) do
        local k = s[1]
        -- Spirit and HP5 are the priority in every spec: unless you set them
        -- here, they follow your Regen weights
        local default = (k == "spi" or k == "hp5") and (regen[k] or 0) or (base[k] or 0)
        w[k] = mine[k] ~= nil and mine[k] or default
    end
    return w
end

function C:SetWeight(key, stat, value)
    TRM.db.specWeights = TRM.db.specWeights or {}
    TRM.db.specWeights[key] = TRM.db.specWeights[key] or {}
    TRM.db.specWeights[key][stat] = value
end

function C:ResetWeights(key)
    if TRM.db.specWeights then TRM.db.specWeights[key] = nil end
end

local function Score(profile, it)
    if profile.key == "regen" then return TRM:ItemScore(it) end       -- your Regen weights (Stat weights page)
    local s = 0
    for k, w in pairs(C:Weights(profile.key)) do s = s + (it[k] or 0) * w end
    return s
end

-- The heaviest armor type a warrior can wear now: Mail, then Plate at 40.
function C.BestArmor()
    return UnitLevel("player") >= 40 and 4 or 3
end

-- Lines for an item link: { armorWarn = text or nil, rows = { {name, pct or nil, newSlot} } }
function C:Compare(link)
    local GetInstant = GetItemInfoInstant or (C_Item and C_Item.GetItemInfoInstant)
    if not (link and GetInstant) then return nil end
    local _, _, _, equipLoc, _, classID, subclassID = GetInstant(link)
    local slots = equipLoc and SLOTS[equipLoc]
    if not slots then return nil end
    local out = { rows = {} }

    if classID == 4 and ARMOR_SLOTS[equipLoc] and subclassID and subclassID >= 1 and subclassID <= 4 then
        local best = C.BestArmor()
        if subclassID < best then
            out.armorWarn = string.format(L2("Not your armor type (you can wear %s)", "Não é o seu tipo de armadura (você pode usar %s)"), L2(ARMOR_NAME[best], ARMOR_NAME_PT[best]))
        end
    end

    local new = Stats(link)
    -- what you wear there: the weaker of two slots for rings, trinkets and
    -- one-handers; main + off hand together against a two-hander
    local worn = {}
    for _, inv in ipairs(slots) do
        local l = GetInventoryItemLink("player", inv)
        if l == link then return nil end                     -- this is the item you wear
        worn[#worn + 1] = l and Stats(l) or false
    end
    local offWith2H
    if equipLoc == "INVTYPE_2HWEAPON" then
        local off = GetInventoryItemLink("player", 17)
        offWith2H = off and Stats(off) or nil
    end

    -- the whole set you wear, per way to play: the percent is measured against
    -- it, so a weak slot doesn't turn a small gain into "+700%"
    local wornAll = {}
    for inv = 1, 18 do
        local l = GetInventoryItemLink("player", inv)
        if l and inv ~= 4 then wornAll[#wornAll + 1] = Stats(l) end      -- 4: shirt
    end

    for _, p in ipairs(C.PROFILES) do
        local ns = Score(p, new)
        local cur
        for _, w in ipairs(worn) do
            local s = w and Score(p, w) or 0
            if offWith2H and w then s = s + Score(p, offWith2H) end
            if cur == nil or s < cur then cur = s end
        end
        cur = cur or 0
        local total = 0
        for _, w in ipairs(wornAll) do total = total + Score(p, w) end
        local row = { name = (TRM.db.lang == "pt") and p.pt or p.name }
        if total <= 0.01 then
            row.newSlot = ns > 0
        else
            row.pct = (ns - cur) / total * 100
        end
        out.rows[#out.rows + 1] = row
    end
    return out
end

-- Adds the lines to a tooltip (Head() writes the add-on's title once).
function C:AddLines(tooltip, link, Head)
    local ok, r = pcall(self.Compare, self, link)
    if not ok or not r then return end
    Head()
    if r.armorWarn then tooltip:AddLine(r.armorWarn, 1, 0.25, 0.2) end
    for _, row in ipairs(r.rows) do
        if row.pct then
            local p = row.pct
            local cr, cg, cb = 0.6, 0.6, 0.6
            if p > 0.05 then cr, cg, cb = 0.3, 1, 0.4 elseif p < -0.05 then cr, cg, cb = 1, 0.35, 0.3 end
            tooltip:AddDoubleLine(row.name, string.format("%+.1f%%", p), 1, 1, 1, cr, cg, cb)
        elseif row.newSlot then
            tooltip:AddDoubleLine(row.name, L2("empty slot", "espaço vazio"), 1, 1, 1, 0.3, 1, 0.4)
        end
    end
end

TRM.loadedFiles = TRM.loadedFiles or {}
TRM.loadedFiles["SpecCompare.lua"] = true
