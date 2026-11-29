-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...

-- (1.8.0) The auction house lives in Spirit Watch now (its own add-on): the
-- scan, prices, deals, sellers and offers. What stays here is part of the
-- gear score, shared by the item tooltip, Easy upgrades and Spirit Watch:
--   AH.ROWS      the gear slots ("pools") in paper-doll order
--   AH.Baseline  the score of what you wear for a pool (what an item must beat)
--   TRM.Money    copper as gold / silver / copper text

local AH = {}
TRM.AH = AH

-- (1.8.6) the game's way, like Spirit Watch: the number, then its coin, no
-- "00" parts (42 silver, not "42s 00c"); copper is dropped next to gold.
local COIN = {
    g = "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t",
    s = "|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t",
    c = "|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t",
}
function TRM.Money(copper)
    copper = math.floor(copper or 0)
    local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    if g > 0 then
        return s > 0 and string.format("%d%s %d%s", g, COIN.g, s, COIN.s) or string.format("%d%s", g, COIN.g)
    elseif s > 0 then
        return c > 0 and string.format("%d%s %d%s", s, COIN.s, c, COIN.c) or string.format("%d%s", s, COIN.s)
    end
    return string.format("%d%s", c, COIN.c)
end

AH.ROWS = {
    { pool = "Head", label = "Head", inv = 1 }, { pool = "Neck", label = "Neck", inv = 2 },
    { pool = "Shoulder", label = "Shoulder", inv = 3 }, { pool = "Back", label = "Back", inv = 15 },
    { pool = "Chest", label = "Chest", inv = 5 }, { pool = "Wrist", label = "Wrist", inv = 9 },
    { pool = "Hands", label = "Hands", inv = 10 }, { pool = "Waist", label = "Waist", inv = 6 },
    { pool = "Legs", label = "Legs", inv = 7 }, { pool = "Feet", label = "Feet", inv = 8 },
    { pool = "Finger", label = "Rings", inv = 11 }, { pool = "Trinket", label = "Trinkets", inv = 13 },
    { pool = "OneHand", label = "One-Hand", inv = 16 }, { pool = "TwoHand", label = "Two-Hand", inv = 16 },
    { pool = "SecondaryHand", label = "Off Hand", inv = 17 }, { pool = "Shield", label = "Shield", inv = 17 },
    { pool = "Ranged", label = "Ranged", inv = 18 },
}

-- Score of what you wear now for one pool.
local function Baseline(pool, eq)
    local function sc(k) return eq[k] and eq[k].score or 0 end
    local function has(k) return eq[k] and eq[k].link end
    if pool == "Finger" then return math.min(sc("Finger0"), sc("Finger1")) end
    if pool == "Trinket" then return math.min(sc("Trinket0"), sc("Trinket1")) end
    if pool == "TwoHand" and not has("TwoHand") then
        return sc("OneHand") + math.max(sc("Shield"), sc("SecondaryHand"))
    end
    if pool == "OneHand" and not has("OneHand") then return sc("TwoHand") end
    -- off hand: a shield and an off-hand weapon go in the same slot, so either
    -- one must beat what is there now; with a two-hander on, it must beat that
    if pool == "Shield" or pool == "SecondaryHand" then
        if has("TwoHand") then return sc("TwoHand") end
        return math.max(sc("Shield"), sc("SecondaryHand"))
    end
    return sc(pool)
end
AH.Baseline = Baseline

-- Opens Spirit Watch (the auction house add-on), or says where to get it.
function TRM:OpenSpiritWatch()
    local SW = _G.SpiritWatch
    if SW and SW.UI then
        SW.UI:Show()
        SW.UI:SetPage("upgrades")
        return true
    end
    self:Print((self.db and self.db.lang == "pt")
        and "a casa de leilões agora fica no add-on Spirit Watch (pasta SpiritWatch) - ative ele."
        or "the auction house is in the Spirit Watch add-on now (SpiritWatch folder) - turn it on.")
    return false
end

TRM.loadedFiles = TRM.loadedFiles or {}
TRM.loadedFiles["AH.lua"] = true
