-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...

-- Crafting (1.7.0). (2.2.0) Every crafted item comes from TRC's own item
-- database (TRM.ItemSource, Data/ItemDB.lua from wowsims): the item, its
-- profession and the recipe's spell. No other add-on is read any more.
-- The database doesn't say the skill a recipe needs or where the recipe is
-- found (vendor, drop...): those lines are gone rather than guessed.
-- Crossed with your score, it finds the crafted items that are upgrades for
-- you, and names the item a dungeon recipe makes (by the recipe's name).

local Craft = {}
TRM.Craft = Craft
local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

-- the game's own profession icons
Craft.ICONS = {
    Tailoring = "Interface\\Icons\\Trade_Tailoring", Blacksmithing = "Interface\\Icons\\Trade_BlackSmithing",
    Leatherworking = "Interface\\Icons\\Trade_LeatherWorking", Engineering = "Interface\\Icons\\Trade_Engineering",
    Alchemy = "Interface\\Icons\\Trade_Alchemy", Enchanting = "Interface\\Icons\\Trade_Engraving",
    Cooking = "Interface\\Icons\\INV_Misc_Food_15", ["First Aid"] = "Interface\\Icons\\Spell_Holy_SealOfSacrifice",
    FirstAid = "Interface\\Icons\\Spell_Holy_SealOfSacrifice",
    Jewelcrafting = "Interface\\Icons\\INV_Misc_Gem_01", Mining = "Interface\\Icons\\Trade_Mining",
    Herbalism = "Interface\\Icons\\Trade_Herbalism", Skinning = "Interface\\Icons\\INV_Misc_Pelt_Wolf_01",
    Inscription = "Interface\\Icons\\INV_Inscription_Tradeskill01",
}
Craft.PT = {
    Tailoring = "Alfaiataria", Blacksmithing = "Ferraria", Leatherworking = "Couraria", Engineering = "Engenharia",
    Alchemy = "Alquimia", Enchanting = "Encantamento", Cooking = "Culinária", ["First Aid"] = "Primeiros Socorros",
    FirstAid = "Primeiros Socorros", Jewelcrafting = "Joalheria", Mining = "Mineração", Herbalism = "Herborismo",
    Skinning = "Esfolamento", Inscription = "Escrivania",
}
Craft.HEADER_ICON = "Interface\\Icons\\Trade_BlackSmithing"
Craft.RECIPE_ICON = "Interface\\Icons\\INV_Scroll_03"

function Craft.ProfName(prof)
    return L2(prof == "FirstAid" and "First Aid" or prof, Craft.PT[prof] or prof)
end

function Craft.ProfIcon(prof)
    return Craft.ICONS[prof] or Craft.RECIPE_ICON
end

-- "|T...|t " for a profession, to sit inside a line of text
function Craft.ProfTag(prof)
    return "|T" .. Craft.ProfIcon(prof) .. ":14:14:0:0:64:64:5:59:5:59|t "
end

-- (2.2.0) TRC's own item database (truthy when it is loaded)
function Craft:Source()
    local IS = TRM.ItemSource
    if IS and IS:Available() then return IS end
end

function Craft:Available()
    return self:Source() ~= nil
end

-- crafted item -> { prof, e = { i = itemID, s = spellID } }, built once
function Craft:Index()
    if self.index then return self.index end
    local IS = self:Source()
    if not IS then return nil end
    local byItem = {}
    for id, c in pairs(IS:Crafted()) do
        if c.prof then byItem[id] = { prof = c.prof, e = { i = id, s = c.spellId } } end
    end
    self.index = { byItem = byItem }
    return self.index
end

function Craft:ForItem(id)
    local x = id and self:Index()
    return x and x.byItem[id]
end

-- (2.2.0) A recipe item -> what it makes, by name: "Pattern: Mooncloth
-- Robe" makes "Mooncloth Robe". Only names the game has already sent count,
-- so the list grows as items load (looked at again at most every 10 s).
local byName, byNameAt, byNameMissing = {}, 0, true
local function NameIndex()
    local x = Craft:Index()
    if not x then return byName end
    if byNameMissing and GetTime() - byNameAt > 10 then
        byNameAt, byNameMissing = GetTime(), false
        for id, r in pairs(x.byItem) do
            local name = TRM.API.GetItemInfo(id)
            if name then
                byName[name:lower()] = byName[name:lower()] or r
            else
                byNameMissing = true
            end
        end
    end
    return byName
end

function Craft:ForRecipe(id)
    local name = id and TRM.API.GetItemInfo(id)
    if not name then return nil end
    local made = name:match("^[^:]+:%s*(.+)$")
    if not made then return nil end
    return NameIndex()[made:lower()]
end

-- your skill in a profession (nil = you don't have it)
function Craft:MySkill(prof)
    if GetProfessions and GetProfessionInfo then
        local list = { GetProfessions() }
        local want1, want2 = prof == "FirstAid" and "First Aid" or prof, Craft.PT[prof]
        for k = 1, 6 do
            if list[k] then
                local ok, name, _, rank = pcall(GetProfessionInfo, list[k])
                if ok and (name == want1 or name == want2) then return rank end
            end
        end
    end
    if not (GetNumSkillLines and GetSkillLineInfo) then return nil end
    local want1, want2 = prof == "FirstAid" and "First Aid" or prof, Craft.PT[prof]
    for i = 1, GetNumSkillLines() do
        local ok, name, header, _, rank = pcall(GetSkillLineInfo, i)
        if ok and not header and (name == want1 or name == want2) then return rank end
    end
    return nil
end

-- (2.2.0) Where a recipe is found isn't in TRC's data: no vendor to mark.
local function Vendor()
    return nil
end
Craft.Vendor = Vendor

-- Where the recipe comes from: not in TRC's data (nil = say nothing).
function Craft.SourceText()
    return nil
end

function Craft.ShowVendor()
    return false
end

-- Crafted items that beat what you wear (your weights), from (level - 12) to
-- (level + ahead), of the armor types switched on, not already owned.
-- { { it, gain, prof, e, skill }, ... } best first; second value = items still loading.
function Craft:Upgrades(ahead)
    local x = self:Index()
    if not (x and TRM.ItemUpgradeFor) then return {}, 0 end
    local level = UnitLevel("player")
    ahead = ahead or 2
    local count = GetItemCount or (C_Item and C_Item.GetItemCount)
    local info = GetItemInfoInstant or (C_Item and C_Item.GetItemInfoInstant)
    local out, pending, skills = {}, 0, {}
    for id, r in pairs(x.byItem) do
        local prof, e = r.prof, r.e
        local _, _, _, equipLoc = info(id)
        if equipLoc and equipLoc ~= "" and equipLoc ~= "INVTYPE_BAG" then
            local ok, gain, item = pcall(TRM.ItemUpgradeFor, "item:" .. id)
            if ok and item then
                local owned = false
                if count then
                    local ok2, n = pcall(count, id, true)
                    owned = ok2 and (n or 0) > 0
                end
                if not owned and item.level and item.level <= level + ahead and item.level >= level - 12
                    and TRM:ItemTypeAllowed(item) and (gain or 0) > 0.5 then
                    if skills[prof] == nil then skills[prof] = self:MySkill(prof) or false end
                    out[#out + 1] = { it = item, gain = gain, prof = prof, e = e, skill = skills[prof] or nil }
                end
            elseif ok and not TRM.API.GetItemInfo(id) then
                pending = pending + 1
                if C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
            end
        end
    end
    table.sort(out, function(a, b) return a.gain > b.gain end)
    return out, pending
end

-- (1.9.0) The crafting guide: every crafted Spirit / HP5 piece of the armor
-- and weapon types you use, from level 1 to 60, each measured against the
-- best item that is NOT crafted, of the same slot, wearable at its level
-- (the add-on's gear list, your weights). "Outlier" = 20% or more above it,
-- or nothing else exists for that slot by then. Worked out at most every 30 s.
-- { { it, prof, e, skill, gain (vs what you wear), best (other score), pct, outlier }, ... }
Craft.OUTLIER_PCT = 20
function Craft:Guide()
    -- the cache follows the armor / weapon types switched on, and is short
    -- while item data is still arriving
    local sig = {}
    for _, group in pairs(TRM.TYPE_DEFS or {}) do
        for _, def in ipairs(group) do sig[#sig + 1] = tostring(TRM:TypeEnabled(def)) end
    end
    sig = table.concat(sig, ",")
    local ttl = (self.guidePending or 0) > 0 and 3 or 30
    if self.guide and self.guideSig == sig and GetTime() - (self.guideAt or 0) < ttl then return self.guide, self.guidePending end
    self.guideSig = sig
    local x = self:Index()
    local index = TRM.BuildGearIndex and TRM:BuildGearIndex()
    if not (x and index and TRM.ItemUpgradeFor) then return {}, 0 end
    local info = GetItemInfoInstant or (C_Item and C_Item.GetItemInfoInstant)
    local out, pending, skills = {}, 0, {}
    for id, r in pairs(x.byItem) do
        local prof, e = r.prof, r.e
        local _, _, _, equipLoc = info(id)
        if equipLoc and equipLoc ~= "" and equipLoc ~= "INVTYPE_BAG" then
            local ok, gain, item, pools = pcall(TRM.ItemUpgradeFor, "item:" .. id)
            if ok and item and item.level and TRM:ItemTypeAllowed(item) then
                local best = 0
                for _, pool in ipairs(type(pools) == "table" and pools or {}) do
                    for _, it in ipairs(index[pool] or {}) do
                        if it.id ~= id and it.level and it.level <= item.level and (it.score or 0) > best
                            and not self:ForItem(it.id) then
                            best = it.score
                        end
                    end
                end
                local pct = best > 0 and ((item.score or 0) / best - 1) * 100 or nil
                if skills[prof] == nil then skills[prof] = self:MySkill(prof) or false end
                out[#out + 1] = { it = item, prof = prof, e = e, skill = skills[prof] or nil, gain = gain,
                    best = best, pct = pct, outlier = (best == 0) or (pct or 0) >= Craft.OUTLIER_PCT }
            elseif ok and not item and not TRM.API.GetItemInfo(id) then
                pending = pending + 1
                if C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
            end
        end
    end
    table.sort(out, function(a, b)
        if a.it.level ~= b.it.level then return a.it.level < b.it.level end
        return (a.it.score or 0) > (b.it.score or 0)
    end)
    self.guide, self.guidePending, self.guideAt = out, pending, GetTime()
    return out, pending
end

-- (1.8.1) true when you know the recipe, nil = unknown. (2.2.0) Asked of
-- the game itself (the recipe's spell), never of another add-on.
function Craft:Knows(_, e)
    if e and e.s and IsPlayerSpell then
        local ok, known = pcall(IsPlayerSpell, e.s)
        if ok and known then return true end
    end
    return nil
end

-- One line about a crafted upgrade: profession, your skill, can you make it.
-- (2.2.0) The skill the recipe needs and its source aren't in TRC's data.
function Craft.Line(c)
    local you
    if c.skill then
        if Craft:Knows(c.prof, c.e) then
            you = L2("|cff3fe08ayou can make it|r", "|cff3fe08avocê já pode fazer|r")
        else
            you = string.format(L2("you have %d", "você tem %d"), c.skill)
        end
    else
        you = L2("|cff9d9d9dnot your profession|r", "|cff9d9d9dnão é sua profissão|r")
    end
    return string.format("%s%s · %s", Craft.ProfTag(c.prof), Craft.ProfName(c.prof), you)
end

TRM.loadedFiles = TRM.loadedFiles or {}
TRM.loadedFiles["Craft.lua"] = true
