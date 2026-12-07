-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...

-- Three small services that live together because they all speak "auction":
--   1. TRM.Money: copper -> short coin text (largest coins only).
--   2. TRM.AH: the slot pools in paper-doll order and the worn baseline an item
--      has to beat in a pool (tooltips, quest upgrades and Spirit Watch use it).
--   3. The Spirit Watch bridge: deals, watched-set pieces, opening its window,
--      and one coloured text line for a deal. The auction house itself belongs
--      to Spirit Watch since 1.9.5; without it every bridge call answers
--      "nothing" quietly.

local floor, abs = math.floor, math.abs

local function InPT() return TRM.db and TRM.db.lang == "pt" end
local function L2(en, pt) return InPT() and pt or en end

-------------------------------------------------------------------------------
-- 1. Money text
-------------------------------------------------------------------------------
-- The game can draw coins itself; newer clients keep the function under
-- C_CurrencyInfo, older ones as a plain global. Looked up on each call (cheap)
-- so a client that adds it late still gets it.
local function GameCoinFunction()
    local ci = C_CurrencyInfo
    if type(ci) == "table" and type(ci.GetCoinTextureString) == "function" then
        return ci.GetCoinTextureString
    end
    if type(GetCoinTextureString) == "function" then return GetCoinTextureString end
    return nil
end

-- One "<count><coin icon>" piece. The game's own coin format strings are used
-- when present (they take the count and the icon size; 0 follows the font);
-- otherwise the tag is written here with the coin art path built from its name.
local function CoinPiece(count, coinName, gameFormat)
    if type(gameFormat) == "string" then
        local ok, s = pcall(string.format, gameFormat, count, 0, 0)
        if ok and type(s) == "string" and s ~= "" then return s end
    end
    return count .. "|TInterface\\MoneyFrame\\UI-" .. coinName .. "Icon:0:0:1:0|t"
end

-- Hand-built text for when the game has no coin function (or it failed).
local function PiecesByHand(gold, silver, copper)
    if gold > 0 then
        local text = CoinPiece(gold, "Gold", GOLD_AMOUNT_TEXTURE)
        if silver > 0 then text = text .. " " .. CoinPiece(silver, "Silver", SILVER_AMOUNT_TEXTURE) end
        return text
    end
    if silver > 0 then
        local text = CoinPiece(silver, "Silver", SILVER_AMOUNT_TEXTURE)
        if copper > 0 then text = text .. " " .. CoinPiece(copper, "Copper", COPPER_AMOUNT_TEXTURE) end
        return text
    end
    return CoinPiece(copper, "Copper", COPPER_AMOUNT_TEXTURE)
end

-- 4205 -> "42[s] 5[c]", 123456 -> "12[g] 34[s]" (copper never next to gold),
-- nil -> "0[c]". Fractions are dropped (rounded down). A negative amount gets
-- a leading "-" in front of its absolute value.
function TRM.Money(copper)
    local amount = tonumber(copper) or 0
    local sign = ""
    if amount < 0 then
        sign, amount = "-", -amount
    end
    amount = floor(amount)
    local gold = floor(amount / 10000)
    local silver = floor(amount / 100) % 100
    local bits = amount % 100
    -- only the wanted coins go to the game: with gold showing, copper is cut
    local shown = gold > 0 and (gold * 10000 + silver * 100) or amount
    local draw = GameCoinFunction()
    if draw and shown > 0 then
        local ok, text = pcall(draw, shown, 0)
        if ok and type(text) == "string" and text ~= "" then return sign .. text end
    end
    return sign .. PiecesByHand(gold, silver, bits)
end

-------------------------------------------------------------------------------
-- 2. Slot pools and the worn baseline
-------------------------------------------------------------------------------
local AH = {}
TRM.AH = AH

-- Paper-doll order: left column (no shirt / tabard), right column, weapons.
-- pool = the name TRC and Spirit Watch share; inv = the game's slot number.
AH.ROWS = {}
do
    local list = {
        "Head", "Head", 1,      "Neck", "Neck", 2,          "Shoulder", "Shoulder", 3,
        "Back", "Back", 15,     "Chest", "Chest", 5,        "Wrist", "Wrist", 9,
        "Hands", "Hands", 10,   "Waist", "Waist", 6,        "Legs", "Legs", 7,
        "Feet", "Feet", 8,      "Finger", "Rings", 11,      "Trinket", "Trinkets", 13,
        "OneHand", "One-Hand", 16,      "TwoHand", "Two-Hand", 16,
        "SecondaryHand", "Off Hand", 17, "Shield", "Shield", 17,
        "Ranged", "Ranged", 18,
    }
    for i = 1, #list, 3 do
        AH.ROWS[#AH.ROWS + 1] = { pool = list[i], label = list[i + 1], inv = list[i + 2] }
    end
end

-- what a worn slot entry scores (an empty slot counts 0)
local function Worn(eq, key)
    local e = eq[key]
    return (e and e.score) or 0
end

local function IsWorn(eq, key)
    local e = eq[key]
    return e ~= nil and e.link ~= nil
end

-- The score an item of `pool` has to beat, given the equipped snapshot
-- (slot key -> { link, spi, score }).
function AH.Baseline(pool, equipped)
    local eq = equipped
    -- two of a kind: the new one replaces the weaker
    if pool == "Finger" then return math.min(Worn(eq, "Finger0"), Worn(eq, "Finger1")) end
    if pool == "Trinket" then return math.min(Worn(eq, "Trinket0"), Worn(eq, "Trinket1")) end
    local offHand = math.max(Worn(eq, "Shield"), Worn(eq, "SecondaryHand"))
    if pool == "TwoHand" and not IsWorn(eq, "TwoHand") then
        return Worn(eq, "OneHand") + offHand          -- a two-hander frees both hands
    end
    if pool == "OneHand" and not IsWorn(eq, "OneHand") then
        return Worn(eq, "TwoHand")
    end
    if pool == "Shield" or pool == "SecondaryHand" then
        -- the off-hand slot: whatever sits there now, or the two-hander it would push out
        if IsWorn(eq, "TwoHand") then return Worn(eq, "TwoHand") end
        return offHand
    end
    return Worn(eq, pool)
end

-------------------------------------------------------------------------------
-- 3. Spirit Watch bridge
-------------------------------------------------------------------------------
-- Spirit Watch's API table (1.8.0+), or nil when it is missing or too old.
local function WatchAPI()
    local sw = _G.SpiritWatch
    if type(sw) ~= "table" or type(sw.API) ~= "table" then return nil end
    return sw.API
end

-- Calls API[name](...) protected; returns ok plus the first two results.
local function AskWatch(name, ...)
    local api = WatchAPI()
    local fn = api and api[name]
    if type(fn) ~= "function" then return false end
    local ok, a, b = pcall(fn, ...)
    return ok, a, b, true
end

-- The live deal for a link (that exact variant) or an item ID (Spirit Watch
-- picks the best variant). nil when there is none.
function TRM:SWDeal(itemRef)
    if itemRef == nil then return nil end
    local ok, deal = AskWatch("DealFor", itemRef)
    if ok and type(deal) == "table" and deal.price then return deal end
    return nil
end

-- Pieces of a watched set ("kroldok") and how many you have, or nil.
function TRM:SWSetPieces(setKey)
    local ok, list, have = AskWatch("SetPieces", setKey)
    if ok and type(list) == "table" then return list, have end
    return nil
end

function TRM:SWOpenSet(setKey)
    local ok = AskWatch("OpenSet", setKey)
    return ok and true or false
end

function TRM:SWOpen(itemRef)
    local ok = AskWatch("Open", itemRef)
    return ok and true or false
end

-- verdict -> words and colour
local VERDICTS = {
    BUY    = { en = "BUY",    pt = "COMPRAR", rgb = { 0.50, 0.88, 0.60 } },
    WAIT   = { en = "WAIT",   pt = "ESPERAR", rgb = { 1.00, 0.82, 0.30 } },
    PRICEY = { en = "PRICEY", pt = "CARO",    rgb = { 0.95, 0.52, 0.44 } },
}

-- whole percent, halves away from zero on both sides (-12.5 -> -13, -29 -> -29)
local function WholePct(p)
    local r = floor(abs(p) + 0.5)
    if p < 0 then r = -r end
    return r
end

local function IsPlainNumber(v)
    if TRM.IsNumber then return TRM.IsNumber(v) end
    return type(v) == "number"
end

-- "On the AH now: 42[s] (BUY, -29% vs usual) · <seller>, 4 days"
-- Returns the text and the verdict colour.
function TRM:SWDealText(deal)
    local v = VERDICTS[deal.verdict] or VERDICTS.WAIT
    local word = InPT() and v.pt or v.en
    local versus = ""
    if IsPlainNumber(deal.pct) then
        versus = string.format(L2(", %+d%% vs usual", ", %+d%% do normal"), WholePct(deal.pct))
    end
    local who = ""
    if deal.seller then
        who = " \194\183 " .. tostring(deal.seller)
        local d = deal.days
        if IsPlainNumber(d) and d >= 1 then
            local n = floor(d)
            if n > 1 then
                who = who .. string.format(L2(", %d days", ", há %d dias"), n)
            else
                who = who .. string.format(L2(", %d day", ", há %d dia"), n)
            end
        end
    end
    local text = string.format(L2("On the AH now: %s (%s%s)%s", "Na AH agora: %s (%s%s)%s"),
        TRM.Money(deal.price), word, versus, who)
    return text, v.rgb[1], v.rgb[2], v.rgb[3]
end

-- Brings up Spirit Watch on its upgrades page; false (and a chat hint) when
-- it isn't loaded.
function TRM:OpenSpiritWatch()
    local sw = _G.SpiritWatch
    local ui = type(sw) == "table" and sw.UI
    if ui then
        ui:Show()
        ui:SetPage("upgrades")
        return true
    end
    self:Print(L2("the auction house is in the Spirit Watch add-on now (SpiritWatch folder) - turn it on.",
        "a casa de leilões agora fica no add-on Spirit Watch (pasta SpiritWatch) - ative ele."))
    return false
end

TRM.loadedFiles = TRM.loadedFiles or {}
TRM.loadedFiles["AH.lua"] = true
