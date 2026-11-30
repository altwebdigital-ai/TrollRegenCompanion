-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

-- /trm export: writes every Spirit item the scanner found, with name, slot,
-- armor type, levels and stats, into the saved variables file
-- (WTF\Account\<account>\SavedVariables\TrollRegenCompanion.lua) so it can be
-- reviewed outside the game. The file is written on /reload or logout.

local ARMOR = { [1] = "Cloth", [2] = "Leather", [3] = "Mail", [4] = "Plate", [6] = "Shield" }
local SLOT = {
    INVTYPE_HEAD = "Head", INVTYPE_NECK = "Neck", INVTYPE_SHOULDER = "Shoulder", INVTYPE_CLOAK = "Back",
    INVTYPE_CHEST = "Chest", INVTYPE_ROBE = "Chest", INVTYPE_WRIST = "Wrist", INVTYPE_HAND = "Hands",
    INVTYPE_WAIST = "Waist", INVTYPE_LEGS = "Legs", INVTYPE_FEET = "Feet", INVTYPE_FINGER = "Ring",
    INVTYPE_TRINKET = "Trinket", INVTYPE_WEAPON = "One-Hand", INVTYPE_WEAPONMAINHAND = "Main Hand",
    INVTYPE_2HWEAPON = "Two-Hand", INVTYPE_WEAPONOFFHAND = "Off Hand", INVTYPE_SHIELD = "Shield",
    INVTYPE_RANGED = "Ranged", INVTYPE_RANGEDRIGHT = "Ranged", INVTYPE_THROWN = "Thrown",
}

local function Build()
    local out, missing = {}, 0
    local Request = C_Item and C_Item.RequestLoadItemDataByID
    for id, s in pairs(TRM.db.items or {}) do
        local name, _, quality, iLevel, reqLevel, _, subType, _, equipLoc, _, _, classID, subclassID =
            TRM.API.GetItemInfo(id)
        if name and not name:find("^Item #?%d+$") then
            out[#out + 1] = {
                id = id, name = name, quality = quality, ilvl = iLevel, req = reqLevel,
                slot = SLOT[equipLoc] or equipLoc,
                type = (classID == 4 and ARMOR[subclassID]) or subType,
                spi = s[1], sta = s[2], str = s[3], agi = s[4], armor = s[5],
                hp5 = s[6], hit = s[7], crit = s[8], def = s[9], hitPct = s[10], critPct = s[11],
                bind = s[14], score = TRM.ItemScore and TRM:ItemScore({
                    spi = s[1], sta = s[2], str = s[3], agi = s[4], armor = s[5], hp5 = s[6],
                    hit = s[7], crit = s[8], def = s[9], hitPct = s[10], critPct = s[11], dps = s[15],
                    ap = s[16], dodgePct = s[17], parryPct = s[18], blockPct = s[19], blockValue = s[20] }) or nil,
            }
        else
            missing = missing + 1
            if Request then Request(id) end
        end
    end
    table.sort(out, function(a, b)
        if a.slot ~= b.slot then return tostring(a.slot) < tostring(b.slot) end
        return (a.spi or 0) > (b.spi or 0)
    end)
    return out, missing
end

function TRM:ExportItems(attempt)
    attempt = attempt or 1
    local list, missing = Build()
    if missing > 0 and attempt < 6 and C_Timer then
        if attempt == 1 then
            self:Print(string.format(L2("loading %d item names from the server...", "carregando %d nomes de itens do servidor..."), missing))
        end
        C_Timer.After(2, function() TRM:ExportItems(attempt + 1) end)
        return
    end
    self.db.export = { date = date("%Y-%m-%d %H:%M"), count = #list, items = list }
    self:Print(string.format(L2("exported %d Spirit items%s. Type /reload (or log out) to save the file.", "%d itens de Espírito exportados%s. Digite /reload (ou saia do jogo) para salvar o arquivo."),
        #list, missing > 0 and string.format(L2(" (%d still loading, run again to include them)", " (%d ainda carregando, rode de novo para incluí-los)"), missing) or ""))
end
