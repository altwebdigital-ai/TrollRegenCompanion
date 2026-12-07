-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

-------------------------------------------------------------------------------
-- /trc export (2.7 rewrite): the saved Spirit / HP5 gear list written into the
-- account SavedVariables (TrollRegenCompanionDB.export) so it can be read
-- outside the game. The game writes the file on /reload or logout.
-------------------------------------------------------------------------------
local MAX_TRIES = 6
local RETRY_DELAY = 2

-- slot column by equip location (English data values, not translated)
local SLOT_NAME = {
    INVTYPE_HEAD = "Head", INVTYPE_NECK = "Neck", INVTYPE_SHOULDER = "Shoulder", INVTYPE_CLOAK = "Back",
    INVTYPE_CHEST = "Chest", INVTYPE_ROBE = "Chest", INVTYPE_WRIST = "Wrist", INVTYPE_HAND = "Hands",
    INVTYPE_WAIST = "Waist", INVTYPE_LEGS = "Legs", INVTYPE_FEET = "Feet", INVTYPE_FINGER = "Ring",
    INVTYPE_TRINKET = "Trinket", INVTYPE_WEAPON = "One-Hand", INVTYPE_WEAPONMAINHAND = "Main Hand",
    INVTYPE_2HWEAPON = "Two-Hand", INVTYPE_WEAPONOFFHAND = "Off Hand", INVTYPE_SHIELD = "Shield",
    INVTYPE_RANGED = "Ranged", INVTYPE_RANGEDRIGHT = "Ranged", INVTYPE_THROWN = "Thrown",
}
local ARMOR_NAME = { [1] = "Cloth", [2] = "Leather", [3] = "Mail", [4] = "Plate", [6] = "Shield" }

-- exported columns taken straight from the record (scanner record positions)
local RECORD_COLUMNS = { spi = 1, sta = 2, str = 3, agi = 4, armor = 5, hp5 = 6, hit = 7, crit = 8,
    def = 9, hitPct = 10, critPct = 11, bind = 14 }

-- the record's stats as an item-like table, for TRM:ItemScore
local function ScoreInput(record)
    local E = TRM.ItemEngine
    local map = E and E.RECORD_SLOT
    local out = {}
    if map then
        for field, pos in pairs(map) do out[field] = tonumber(record[pos]) or 0 end
    end
    return out
end

local function RowFor(id, record)
    local api = TRM.API and TRM.API.GetItemInfo
    if not api then return nil end
    local ok, name, _, quality, iLevel, reqLevel, _, subType, _, loc, _, _, classID, subclassID = pcall(api, id)
    if not ok or type(name) ~= "string" or name == "" or name:match("^Item #?%d+$") then return nil end
    local row = {
        id = id, name = name, quality = quality, ilvl = iLevel, req = reqLevel,
        slot = SLOT_NAME[loc] or loc,
        type = (classID == 4 and ARMOR_NAME[subclassID]) or subType,
    }
    for col, pos in pairs(RECORD_COLUMNS) do row[col] = tonumber(record[pos]) or 0 end
    if TRM.ItemScore then
        local okScore, score = pcall(TRM.ItemScore, TRM, ScoreInput(record))
        if okScore then row.score = score end
    end
    return row
end

local function RowOrder(a, b)
    local sa, sb = tostring(a.slot or ""), tostring(b.slot or "")
    if sa ~= sb then return sa < sb end
    if a.spi ~= b.spi then return a.spi > b.spi end
    return a.id < b.id
end

function TRM:ExportItems(attempt)
    attempt = tonumber(attempt) or 1
    local db = TRM.db
    if not db then return end
    local rows, missing = {}, 0
    for id, record in pairs(type(db.items) == "table" and db.items or {}) do
        local row = type(record) == "table" and RowFor(id, record)
        if row then
            rows[#rows + 1] = row
        else
            missing = missing + 1
            if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
        end
    end
    -- names still on their way: wait a little (at most five times) and try again
    if missing > 0 and attempt < MAX_TRIES and C_Timer and C_Timer.After then
        if attempt == 1 then
            TRM:Print(string.format(L2("Waiting for %d item names from the server...",
                "Aguardando %d nomes de itens do servidor..."), missing))
        end
        C_Timer.After(RETRY_DELAY, function() TRM:ExportItems(attempt + 1) end)
        return
    end
    table.sort(rows, RowOrder)
    db.export = { date = date("%Y-%m-%d %H:%M"), count = #rows, items = rows }
    local note = ""
    if missing > 0 then
        note = string.format(L2(" (%d not loaded yet; export again to add them)",
            " (%d ainda não carregaram; exporte de novo para incluí-los)"), missing)
    end
    TRM:Print(string.format(L2("Export ready: %d Spirit items%s. The file is written on /reload or when you log out.",
        "Exportação pronta: %d itens de Espírito%s. O arquivo é gravado no /reload ou quando você sai do jogo."),
        #rows, note))
end

TRM.loadedFiles = TRM.loadedFiles or {}
TRM.loadedFiles["Export.lua"] = true
