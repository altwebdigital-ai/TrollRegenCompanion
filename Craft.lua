-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...

-- Crafting (1.7.0). Every recipe of the game read live from OneForAll
-- (Smoergi), nothing copied: what a recipe makes, the profession, the skill it
-- needs and where the recipe comes from (vendor with zone and spot, drop, or
-- known from the start). Crossed with your Regen score, it finds the crafted
-- items that are Spirit / HP5 upgrades for you, and names the item a dungeon
-- recipe makes. Without OneForAll this part stays quiet.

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
}
Craft.PT = {
    Tailoring = "Alfaiataria", Blacksmithing = "Ferraria", Leatherworking = "Couraria", Engineering = "Engenharia",
    Alchemy = "Alquimia", Enchanting = "Encantamento", Cooking = "Culinária", ["First Aid"] = "Primeiros Socorros",
    FirstAid = "Primeiros Socorros",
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

function Craft:Source()
    local o = _G.OneForAll
    if type(o) == "table" and type(o.PROFESSION_RECIPES) == "table" then return o end
end

function Craft:Available()
    return self:Source() ~= nil
end

-- recipe item -> { prof, e } and crafted item -> { prof, e }, built once
function Craft:Index()
    if self.index then return self.index end
    local o = self:Source()
    if not o then return nil end
    local byRecipe, byItem = {}, {}
    for prof, list in pairs(o.PROFESSION_RECIPES) do
        if type(list) == "table" then
            for _, e in ipairs(list) do
                if type(e) == "table" then
                    local r = { prof = prof, e = e }
                    if type(e.ri) == "number" then byRecipe[e.ri] = r end
                    if type(e.i) == "number" and not byItem[e.i] then byItem[e.i] = r end
                end
            end
        end
    end
    self.index = { byRecipe = byRecipe, byItem = byItem }
    return self.index
end

function Craft:ForRecipe(id)
    local x = self:Index()
    return x and x.byRecipe[id]
end

function Craft:ForItem(id)
    local x = self:Index()
    return x and x.byItem[id]
end

-- your skill in a profession (nil = you don't have it)
function Craft:MySkill(prof)
    -- (1.8.1) OneForAll reads professions the way this client lists them (GetProfessions)
    local o = self:Source()
    if o and o.ProfSkill then
        local ok, rank = pcall(o.ProfSkill, prof == "FirstAid" and "First Aid" or prof)
        if ok and type(rank) == "number" then return rank end
    end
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

local function MySide()
    return UnitFactionGroup("player") == "Horde" and "H" or "A"
end

-- the first vendor of your faction for a recipe, or nil
local function Vendor(e)
    local v = type(e.src) == "table" and e.src.v
    if type(v) ~= "table" then return nil end
    local side = MySide()
    local first, n = nil, 0
    for _, s in ipairs(v) do
        -- (1.8.1) "AH" = a neutral vendor (Booty Bay, Gadgetzan...): both factions
        if type(s) == "table" and (not s.fac or s.fac == side or s.fac == "AH") then
            first = first or s
            n = n + 1
        end
    end
    if first then return first, n end
end
Craft.Vendor = Vendor

-- Where the recipe comes from, in one short line.
function Craft.SourceText(e)
    if e.start then return L2("known from the start", "conhecida desde o início") end
    local v, n = Vendor(e)
    if v then
        return string.format(L2("Recipe: vendor %s, %s", "Receita: vendedor %s, %s"), tostring(v[2]), tostring(v[3]))
            .. ((n or 1) > 1 and string.format(L2(" (+%d more)", " (+%d outros)"), n - 1) or "")
    end
    local d = type(e.src) == "table" and e.src.d
    if type(d) == "table" and type(d[1]) == "table" then
        return string.format(L2("Recipe drops from %s, %s", "A receita cai de %s, %s"), tostring(d[1][2]), tostring(d[1][3]))
            .. (#d > 1 and string.format(L2(" (+%d more)", " (+%d outros)"), #d - 1) or "")
    end
    local q = type(e.src) == "table" and e.src.qs
    if type(q) == "table" and type(q[1]) == "table" then
        return string.format(L2("Recipe: quest %s", "Receita: missão %s"), tostring(q[1][2] or q[1][1]))
    end
    if e.ri then return L2("Recipe: source not listed", "Receita: fonte não listada") end
    return L2("Recipe: trainer", "Receita: instrutor")
end

-- Marks a recipe vendor on the map (Map button).
function Craft.ShowVendor(e)
    local v = Vendor(e)
    if not v then return false end
    local name, zone, map, x, y = v[2], v[3], v[4], v[5], v[6]
    local placed = false
    if type(map) == "number" and type(x) == "number" and type(y) == "number"
        and C_Map and C_Map.SetUserWaypoint and UiMapPoint then
        placed = pcall(function()
            C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(map, x / 100, y / 100))
            if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
                C_SuperTrack.SetSuperTrackedUserWaypoint(true)
            end
        end)
    end
    TRM:Print(string.format(L2("|cffffd100%s|r sells the recipe in %s%s.", "|cffffd100%s|r vende a receita em %s%s."),
        tostring(name), tostring(zone), type(x) == "number" and string.format(" (%.1f, %.1f)", x, y or 0) or "")
        .. (placed and L2(" Marked on your map.", " Marcado no seu mapa.") or ""))
    return placed
end

-- Crafted items that beat what you wear (your weights), from (level - 12) to
-- (level + ahead), of the armor types switched on, not already owned.
-- { { it, gain, prof, e, skill }, ... } best first; second value = items still loading.
function Craft:Upgrades(ahead)
    local o = self:Source()
    if not (o and TRM.ItemUpgradeFor) then return {}, 0 end
    local level = UnitLevel("player")
    ahead = ahead or 2
    local side = MySide()
    local count = GetItemCount or (C_Item and C_Item.GetItemCount)
    local info = GetItemInfoInstant or (C_Item and C_Item.GetItemInfoInstant)
    local out, pending, skills = {}, 0, {}
    for prof, list in pairs(o.PROFESSION_RECIPES) do
        if type(list) == "table" then
            for _, e in ipairs(list) do
                local id = type(e) == "table" and e.i
                if type(id) == "number" and (not e.side or e.side == side) then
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
    local o = self:Source()
    local index = TRM.BuildGearIndex and TRM:BuildGearIndex()
    if not (o and index and TRM.ItemUpgradeFor) then return {}, 0 end
    local side = MySide()
    local info = GetItemInfoInstant or (C_Item and C_Item.GetItemInfoInstant)
    local out, pending, skills, seen = {}, 0, {}, {}
    for prof, list in pairs(o.PROFESSION_RECIPES) do
        if type(list) == "table" then
            for _, e in ipairs(list) do
                local id = type(e) == "table" and e.i
                if type(id) == "number" and not seen[id] and (not e.side or e.side == side) then
                    local _, _, _, equipLoc = info(id)
                    if equipLoc and equipLoc ~= "" and equipLoc ~= "INVTYPE_BAG" then
                        local ok, gain, item, pools = pcall(TRM.ItemUpgradeFor, "item:" .. id)
                        if ok and item and item.level and TRM:ItemTypeAllowed(item) then
                            seen[id] = true
                            local best = 0
                            for _, pool in ipairs(type(pools) == "table" and pools or {}) do
                                for _, x in ipairs(index[pool] or {}) do
                                    if x.id ~= id and x.level and x.level <= item.level and (x.score or 0) > best
                                        and not self:ForItem(x.id) then
                                        best = x.score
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

-- (1.8.1) true when you know the recipe (OneForAll keeps the list), nil = unknown
function Craft:Knows(prof, e)
    -- read OneForAll's saved list directly (never create entries in it); an
    -- empty list means it hasn't read your trade skill window yet: unknown
    local db = _G.OneForAllCharDB
    local p = e.s and type(db) == "table" and type(db.professions) == "table"
        and db.professions[prof == "FirstAid" and "First Aid" or prof]
    if type(p) ~= "table" or type(p.known) ~= "table" or next(p.known) == nil then return nil end
    return p.known[e.s] == true
end

-- One line about a crafted upgrade: profession, skill, you, recipe source.
function Craft.Line(c)
    local e = c.e
    local you
    if c.skill then
        local knows = Craft:Knows(c.prof, e)
        if knows or e.start then
            you = L2("|cff3fe08ayou can make it|r", "|cff3fe08avocê já pode fazer|r")
        elseif e.req and c.skill >= e.req then
            you = L2("|cffffd100skill high enough - learn the recipe|r", "|cffffd100perícia suficiente - aprenda a receita|r")
        else
            you = string.format(L2("you have %d", "você tem %d"), c.skill)
        end
    else
        you = L2("|cff9d9d9dnot your profession|r", "|cff9d9d9dnão é sua profissão|r")
    end
    return string.format("%s%s %s · %s · %s", Craft.ProfTag(c.prof), Craft.ProfName(c.prof),
        e.req and tostring(e.req) or "?", you, Craft.SourceText(e))
end

TRM.loadedFiles = TRM.loadedFiles or {}
TRM.loadedFiles["Craft.lua"] = true
