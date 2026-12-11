-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local Skin = TRM.Skin
local BK = TRM.BookUI
local SuffixRoll, SUFFIX_NAMES, pages = BK.SuffixRoll, BK.SUFFIX_NAMES, BK.pages
local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

-------------------------------------------------------------------------------
-- Gear page
-- (2.4.0) Two views: the item list and "Tier 0 / 0.5" (TierSets.lua).
-- (2.4.4) A third view, "Pre-BiS" (the MMONerds pre-raid list, a box per slot;
-- data in TankBis.lua).
-- (2.5.0) The shared layout (Skin.PageHeader / Toolbar / Columns / EmptyState,
-- docs/LAYOUT.md). Every view: the header (0 .. -28: title, one dim line with
-- your Spirit and regen, the view switch on the right), content from y -36.
-- Arithmetic at the smallest page, 834 x 584:
-- Item list view, Columns { 232, "*" } gap 8 (the right column is 594 wide):
--   left   y -36 ..    the slots in three groups (Armor / Rings and trinkets /
--          Weapons): 3 captions x 16 + 19 rows x 24 + 2 x 4 extra between groups
--          = 512 -> the last row ends at y -544 (4 px of its 24 are air)
--   right  (y from its top, -36 on the page)
--          0 .. -22     toolbar  Sort  [Stat] [BoE first]   [Regen|Spirit + Tank|Tank] [Filters (n)]
--          -30 .. -52   toolbar  From  [6 buttons]              [Stat: Any]
--          -60 .. -82   the slot: name, "n items - worn - +N", "1-8 of 34", [Best for level]
--          -84 .. -100  sort headers (Item / Lvl / Source / Score, the rows' own offsets),
--                       16 high around the 12 px labels' old place (-86 .. -98)
--          -102         the list, 8 rows of 36 + 4 = 316 (it is 336 high: 584 - 36 - 102 - 110)
--   (2.5.7) widths on the 594 px right column, Portuguese, estimated at ~5.5 px a
--   letter (Alegreya 11 px): toolbar 1 = "Ordenar" 40 + 4 + Espírito 62 + 8 + BoE
--   primeiro 80 = 194 | Espírito + Tanque 124 + 8 + Filtros 104 = 236 -> 438 + 8,
--   148 px spare; toolbar 2 = "Fonte" 30 + 4 + 6 buttons (48 51 48 48 63 51 = 309)
--   + 5 x 8 = 383, 211 px spare (it used to share its row with Spirit + Tank).
--   Score and Level moved from the Sort buttons into the column headers (click
--   to sort, again to turn it round); Stat and BoE first have no column.
--   (2.8.0) toolbar 1, Portuguese: "Ordenar" 40 + 4 + the Stat sort (the stat's
--   name, Armadura / Espírito ~62, min 64) + 8 + BoE primeiro 80 = 196 | the
--   score switch Regen 48 + Espírito + Tanque ~112 + Tanque ~52 + 2 x 2 = 216,
--   + 8 + Filtros 104 = 328 -> 196 + 8 + 328 = 532, 62 px spare.
--   Toolbar 2 = 383 (above) + 8 + the Stat filter button (fixed: its widest
--   label, "Atributo: Qualquer" ~117) = 508, 86 px spare.
--          foot, from the page's foot: notes 64 (4 lines of 16), 4, the slot's tier
--          pieces 20 (only for slots that have some), 4, the click hint 14, 4 = 110
--          ((2.8.0) with a filter on, the hint line says which, and an 18 px
--          "Reset filters" button sits on its right, 2 px into the air around it)
--   (before: the list started at y -152 and 8 rows fit too; a bigger page adds rows)
-- Tier view: hint line y -36 (16), the grid y -56 (24 + 3 x 72 + 4 = 244), the
--   chain 8 under it at y -308, up to 276 high (it needs ~225).
-- Pre-BiS view: the count line y -36 (16), the grid y -56: boxes 272 x 99 (3 x 5,
--   8 apart): 56 + 5 x 99 + 4 x 8 = 583.
-- The less-used switches (the level window, HP5 gear, Show hidden, armor
-- types, Types...) live in the Filters drop-down; (2.8.0) the Stat filter has
-- its own drop-down under its button.
-------------------------------------------------------------------------------
local selectedSlot = 1
local gearView = "list"         -- "list", "tiers" or "guide" (this session)

local PAGE_W, PAGE_H = 834, 584 -- the smallest page: the sizes used before it is laid out
local CONTENT_TOP = Skin.CONTENT_TOP   -- -36: every view starts here, under the header
local SLOT_X, SLOT_W = 24, 208  -- slot rows (their 20 px icon sits at x 0, 4 px left of them)
local SLOT_COL_W = SLOT_X + SLOT_W   -- 232: the left column
local ROW_PITCH = 24            -- a slot row: 20 high + 4 of air
local LABEL_W = 48              -- the group label column of the Filters menu and the tier strip (BK.ArmorToggles' Show: is 44 + 8: its buttons line up)
local FILTER_W = 104            -- the Filters button (fixed so "Filters" and "Filters (2)" take the same room)
local SIDE_W = 124              -- "Best for level"
local STAT_W = 104              -- the Stat filter button's least width (its widest label wins, so it never jumps)
local LEVEL_BOX_W = 28          -- the level range boxes (2 digits)
-- the foot of the item list, from the page's foot: notes 64 + 4, tier strip 20 + 4, hint 14 + 4
local NOTES_H, STRIP_H, HINT_H = 64, 20, 14
local LIST_BOTTOM = NOTES_H + Skin.GAP_S + STRIP_H + Skin.GAP_S + HINT_H + Skin.GAP_S    -- 110
-- list row columns (offsets from the row's right edge come from Skin.Columns in
-- BuildGear): level 36, source 148, score 48, 8 px between them; the item
-- column takes the rest (284 px at the smallest page)
local ROW_H = 36
local C_TEXT_X = 40             -- the icon (24) and its padding (7 + 9)
local C_LVL_W, C_SRC_W, C_SCORE_W = 36, 148, 48
local ROW_PAD = 9               -- a row's right padding
local LIST_ROW_R = 5            -- Skin.List: a row ends 5 px inside the list
-- the slot groups of the left column (index of the first slot of each)
local SLOT_GROUPS = {
    { first = 1, en = "Armor", pt = "Armadura" },
    { first = 11, en = "Rings and trinkets", pt = "Anéis e berloques" },
    { first = 15, en = "Weapons", pt = "Armas" },
}

-- buttons after a row label (the Filters menu), each fitted to its text; shrunk
-- evenly (labels cut short) only when the row would run past `room` px
local function FlowRow(label, buttons, room, minW)
    local widths, total = {}, 0
    for i, b in ipairs(buttons) do
        widths[i] = Skin.FitButton(b, minW)
        total = total + widths[i] + Skin.GAP_S
    end
    local k = (total > room and total > 0) and (room / total) or 1
    local prev = label
    for i, b in ipairs(buttons) do
        if k < 1 then b:SetWidth(math.floor(widths[i] * k)) end
        b:ClearAllPoints()
        b:SetPoint("LEFT", prev, "RIGHT", Skin.GAP_S, 0)
        prev = b
    end
    return prev
end

-- (2.5.7) the sorts the column headers own, and their first direction (numbers
-- high to low, words A to Z); "stat" and "bind" stay toolbar buttons
local HEADER_SORTS = {
    name = { desc = false }, level = { desc = true }, source = { desc = false }, score = { desc = true },
}

-- a row's source column: the kind (Quest, Drop... or the tier tag) over the place
local function SourceTexts(item)
    local tier = TRM.Tiers and TRM.Tiers:TagText(item.id)
    local kind = TRM.SourceKind(item)
    local kindText
    for _, d in ipairs(TRM.GEAR_FROM) do
        if d[1] == kind then kindText = L2(d[2], d[3]) end
    end
    if tier and not item.source then kindText = TRM.Tiers:Tag(item.id) end
    return kindText or L2("Other", "Outros"), item.source or (tier and TRM.Tiers:SourceShort(item.id))
        or (TRM.TankBis and TRM.TankBis.SourceText and TRM.TankBis:SourceText(item.id)) or ""
end

-- (2.5.7) the list in the header's order (root Gear.lua's GearList already
-- sorted it for "stat" and "bind"). Ties: score high to low, then level low
-- to high, then the id, so the order never jumps between redraws.
local function SortList(list, key, desc)
    if not HEADER_SORTS[key] then return end
    for _, it in ipairs(list) do
        if key == "name" then
            it.sortVal = (it.name or ""):lower()
        elseif key == "source" then
            local a, b = SourceTexts(it)
            it.sortVal = (a .. "\001" .. b):lower()
        elseif key == "level" then
            it.sortVal = it.level or 0
        else
            it.sortVal = it.score or 0
        end
    end
    table.sort(list, function(a, b)
        if a.sortVal ~= b.sortVal then
            if desc then return a.sortVal > b.sortVal end
            return a.sortVal < b.sortVal
        end
        if (a.score or 0) ~= (b.score or 0) then return (a.score or 0) > (b.score or 0) end
        if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) < (b.level or 0) end
        return (a.id or 0) < (b.id or 0)
    end)
end

-- flips one on/off filter: the cached index is built again with it
local function FlipGearSetting(key)
    TRM.gearIndex = nil
    local gs = TRM:GearSettings()
    gs[key] = not gs[key]
    return TRM:RefreshGearTab()
end

local function GearToggle(page, label, key, tip)
    local btn = Skin.Button(page, label, 60, 20, function() FlipGearSetting(key) end, tip)
    btn.key = key
    return btn
end

-- (2.8.0) a Stat filter key's name (TRM.GEAR_STATS), in the language in use
local function StatName(key)
    for _, d in ipairs(TRM.GEAR_STATS or {}) do
        if d[1] == key then return L2(d[2], d[3]) end
    end
    return key
end

-- (2.8.0) a list row's stat line, by the score in use. Short labels keep it on
-- one row: Sta Def Arm Blk Dge Par (PT Vig Def Arm Blq Esq Apa).
local ROW_STAT_ORDER = {
    regen = { "spi", "hp5", "sta", "def" },
    hybrid = { "spi", "hp5", "sta", "def", "block", "dodge", "parry" },
    tank = { "sta", "def", "armor", "block", "dodge", "parry", "spi", "hp5" },
}
local ROW_STAT_WORD = {
    sta = { "Sta", "Vig" }, def = { "Def", "Def" }, armor = { "Arm", "Arm" }, str = { "Str", "For" },
    block = { "Blk", "Blq" }, dodge = { "Dge", "Esq" }, parry = { "Par", "Apa" }, hp5 = { "HP5", "HP5" },
}
local GREEN, GOLD_HEX = "ff3fe08a", "ffffd100"

-- 5 -> "5", 1.5 -> "1.5" (PT "1,5")
local function Pct(v)
    local s = (v == math.floor(v)) and tostring(v) or string.format("%.1f", v)
    if TRM.db and TRM.db.lang == "pt" then s = s:gsub("%.", ",") end
    return s .. "%"
end

-- one stat of a row ("12 Sta", "1% Dge", "5%/30 Blk"); nil when the item has none
-- (Spirit says 0 in the Regen and Spirit + Tank scores, as before)
local function RowStat(it, key, mode, colour)
    local text
    if key == "block" then
        local pct, val = it.blockPct or 0, it.blockValue or 0
        if pct <= 0 and val <= 0 then return nil end
        text = (pct > 0 and Pct(pct) or "") .. ((pct > 0 and val > 0) and "/" or "") .. (val > 0 and tostring(val) or "")
            .. " " .. L2("Blk", "Blq")
    elseif key == "dodge" or key == "parry" then
        local v = (key == "dodge" and it.dodgePct or it.parryPct) or 0
        if v <= 0 then return nil end
        text = Pct(v) .. " " .. L2(ROW_STAT_WORD[key][1], ROW_STAT_WORD[key][2])
    elseif key == "spi" then
        local v = it.spi or 0
        if v <= 0 and (mode == "tank" or colour == GOLD_HEX) then return nil end
        text = mode == "tank" and string.format(L2("%d Spi", "%d Esp"), v) or string.format(L2("%d Spirit", "%d de Espírito"), v)
        colour = colour or GREEN
    else
        local v = tonumber(it[key]) or 0
        if v <= 0 then return nil end
        local word = ROW_STAT_WORD[key]
        text = word and (string.format("%d ", v) .. L2(word[1], word[2])) or string.format("%d %s", v, StatName(key))
        if key == "hp5" then colour = colour or GREEN end
    end
    return colour and ("|c" .. colour .. text .. "|r") or text
end

-- the row's stats: the Stat filter's first (gold), then the score's own order
local function RowStatBits(bits, it, mode, statKey)
    local first = (statKey and statKey ~= "any") and statKey or nil
    if first then bits[#bits + 1] = RowStat(it, first, mode, GOLD_HEX) end
    for _, key in ipairs(ROW_STAT_ORDER[mode] or ROW_STAT_ORDER.regen) do
        if key ~= first then bits[#bits + 1] = RowStat(it, key, mode) end
    end
end

-- (2.8.0) the filters away from their default, as one short line ("" for none)
local function ActiveFilterText(g)
    local parts = {}
    if g.stat and g.stat ~= "any" then parts[#parts + 1] = StatName(g.stat) end
    if g.levelMode == "usable" then
        parts[#parts + 1] = L2("Usable now", "Usável agora")
    elseif g.levelMode == "near" or g.levelMode == "range" then
        local lo, hi = TRM:GearLevelWindow()
        local span = (lo and tostring(lo) or "1") .. "-" .. (hi and tostring(hi) or "?")
        parts[#parts + 1] = (g.levelMode == "near" and L2("Near my level ", "Perto do meu nível ") or L2("Levels ", "Níveis ")) .. span
    end
    if not g.hp5 then parts[#parts + 1] = L2("No HP5 gear", "Sem equipamento HP5") end
    if g.showHidden then parts[#parts + 1] = L2("Hidden shown", "Escondidos à vista") end
    if g.from and g.from ~= "all" then
        for _, d in ipairs(TRM.GEAR_FROM or {}) do
            if d[1] == g.from then parts[#parts + 1] = L2("From: ", "Fonte: ") .. L2(d[2], d[3]) end
        end
    end
    if #parts == 0 then return "" end
    return "|cffffd100" .. L2("Filters:", "Filtros:") .. "|r " .. table.concat(parts, "  -  ")
end

-- (2.5.7) the pre-BiS list, shown without the name of the site or of anyone
-- (user rule): a short tag in the rank's colour ("Pre-BiS" for the list's BiS,
-- then Great / Good / Option), and one dim tooltip line
local function GuideTagText(id)
    local TB = TRM.TankBis
    local e = TB and TB.GuideEntry and TB:GuideEntry(id)
    if not e then return nil end
    local name = e[2] == 1 and L2("Pre-BiS", "Pré-BiS") or TB:RankName(e[2])
    return "|c" .. (TB.RANK_HEX[e[2]] or "ffffffff") .. name .. "|r"
end

-- the guide's rank (when withRank: the item tooltip hook already adds it to
-- hyperlink tooltips) and where it comes from
local function GuideLines(id, withRank)
    local TB = TRM.TankBis
    local e = TB and TB.GuideEntry and TB:GuideEntry(id)
    if not e then return end
    if withRank then
        GameTooltip:AddLine(L2("Pre-BiS rank: ", "Classificação pré-BiS: ") .. TB:RankName(e[2])
            .. (e[3] and L2(" (offensive)", " (ofensiva)") or ""), 0.6, 0.6, 0.6, true)
    end
    local src = TB.SourceText and TB:SourceText(id)
    if src then GameTooltip:AddLine(L2("Where: ", "Onde: ") .. src, 0.86, 0.79, 0.63, true) end
end

-- A game string by its global name (the client's own words), else our fallback
local function GameText(name, fallback)
    local v = _G[name]
    return type(v) == "string" and v or fallback
end

-- the item's quality colour (r, g, b, "aarrggbb"), with a default when the API is missing
local function QualityColour(quality, fallbackR, fallbackG, fallbackB)
    local qc = TRM.API and TRM.API.GetItemQualityColor
    if qc then
        local ok, r, g, b, code = pcall(qc, quality)
        if ok and r then return r, g, b, code end
    end
    return fallbackR, fallbackG, fallbackB, nil
end

local QUESTION_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"

-- Shift-click (the game's CHATLINK binding) puts the link in the chat when
-- the item has one; Ctrl-click (DRESSUP) tries it on. True when one ran.
local MODIFIER_CLICKS = {
    { "CHATLINK", function(it)
        if not (it.link and ChatEdit_InsertLink) then return false end
        ChatEdit_InsertLink(it.link)
        return true
    end },
    { "DRESSUP", function(it)
        if not DressUpItemLink then return false end
        DressUpItemLink(it.link or ("item:" .. it.id))
        return true
    end },
}
local function ModifierClick(it)
    for _, m in ipairs(MODIFIER_CLICKS) do
        if IsModifiedClick(m[1]) and m[2](it) then return true end
    end
    return false
end

-- A list row's bar tint: grey when hidden, gold on the slot's target, the
-- accent when you can wear it now, dim grey above your level.
local ROW_TINTS = {
    hidden = { 0.3, 0.3, 0.3, 0.12 },
    target = { 0.95, 0.75, 0.2, 0.28 },
    above = { 0.4, 0.4, 0.4, 0.12 },
}
local function ItemBarTint(item, isTarget, myLevel)
    local t = (item.hidden and ROW_TINTS.hidden) or (isTarget and ROW_TINTS.target)
        or ((item.level or 0) > myLevel and ROW_TINTS.above) or nil
    if t then return t[1], t[2], t[3], t[4] end
    return Skin.ACCENT[1], Skin.ACCENT[2], Skin.ACCENT[3], 0.16
end

-- the best score in a list, never under 1 (the bars divide by it)
local function TopScore(list)
    local top = 1
    for i = 1, #list do top = math.max(top, list[i].score or 0) end
    return top
end

-- The game has not sent this item yet: draw its tooltip from TRC's own record,
-- in the order and colours of the game's item tooltip.
local function StaticItemLines(it)
    local r, g, b = QualityColour(it.quality or 3, 0, 0.44, 0.87)
    GameTooltip:SetText(it.name or "?", r, g, b)
    if it.bind == 1 then
        GameTooltip:AddLine(GameText("ITEM_BIND_ON_PICKUP", L2("Binds when picked up", "Vinculado quando coletado")), 1, 1, 1)
    end
    local loc = it.equipLoc or (it.known and it.known.loc)
    GameTooltip:AddDoubleLine(loc and GameText(loc, "") or "", it.armorType and TRM.Translate(it.armorType) or "", 1, 1, 1, 1, 1, 1)
    if (it.armor or 0) > 0 then
        GameTooltip:AddLine(string.format(GameText("ARMOR_TEMPLATE", L2("%d Armor", "%d de Armadura")), it.armor), 1, 1, 1)
    end
    local mainStats = {
        { "str", "+%d Strength", "+%d de Força" }, { "agi", "+%d Agility", "+%d de Agilidade" },
        { "sta", "+%d Stamina", "+%d de Vigor" }, { "spi", "+%d Spirit", "+%d de Espírito" },
    }
    for _, ms in ipairs(mainStats) do
        local v = it[ms[1]] or 0
        if v > 0 then GameTooltip:AddLine(string.format(L2(ms[2], ms[3]), v), 1, 1, 1) end
    end
    -- equip effects in the game's green
    if (it.hitPct or 0) > 0 then
        GameTooltip:AddLine(string.format(L2("Equip: Improves your chance to hit by %s%%.", "Equipado: Aumenta em %s%% a sua chance de acerto."), it.hitPct), 0.12, 1, 0)
    end
    if (it.hp5 or 0) > 0 then
        GameTooltip:AddLine(string.format(L2("Equip: Restores %s health per 5 sec.", "Equipado: Restaura %s de vida a cada 5 segundos."), it.hp5), 0.12, 1, 0)
    end
    if (it.reqLevel or 0) > 0 then
        GameTooltip:AddLine(string.format(GameText("ITEM_MIN_LEVEL", L2("Requires Level %d", "Requer nível %d")), it.reqLevel), 1, 1, 1)
    end
    GameTooltip:AddLine(L2("(The game has not loaded this item yet: these stats are from TRC's item list.)",
        "(O jogo ainda não carregou este item: estes atributos vêm da lista de itens do TRC.)"), 0.6, 0.6, 0.6, true)
end

-- the stats the score counts, as one short grey line ((2.8.0) the Tank score
-- leads with the tank stats and says Spirit and HP5 are not counted)
local function ScoredStatsText(it)
    local bits = {}
    local function Put(fmtEN, fmtPT, ...) bits[#bits + 1] = string.format(L2(fmtEN, fmtPT), ...) end
    local plainTank = TRM:ScoreMode() == "tank"
    if (it.dps or 0) > 0 then Put("%.1f DPS (weight %.1f)", "%.1f DPS (peso %.1f)", it.dps, TRM:Weights().dps or 0) end
    if plainTank then
        if (it.sta or 0) > 0 then Put("Stamina %d", "Vigor %d", it.sta) end
        if (it.def or 0) > 0 then Put("Defense %d", "Defesa %d", it.def) end
        if (it.armor or 0) > 0 then Put("Armor %d", "Armadura %d", it.armor) end
        if (it.dodgePct or 0) > 0 then Put("Dodge %s%%", "Esquiva %s%%", it.dodgePct) end
        if (it.parryPct or 0) > 0 then Put("Parry %s%%", "Aparar %s%%", it.parryPct) end
        if (it.blockPct or 0) > 0 then Put("Block %s%%", "Bloqueio %s%%", it.blockPct) end
        if (it.blockValue or 0) > 0 then Put("Block value %d", "Valor de bloqueio %d", it.blockValue) end
        if (it.str or 0) > 0 then Put("Strength %d", "Força %d", it.str) end
        if (it.agi or 0) > 0 then Put("Agility %d", "Agilidade %d", it.agi) end
        if (it.hit or 0) > 0 or (it.hitPct or 0) > 0 then bits[#bits + 1] = L2("Hit", "Acerto") end
        local text = table.concat(bits, ", ")
        if (it.spi or 0) > 0 or (it.hp5 or 0) > 0 then
            text = text .. (text ~= "" and "; " or "") .. string.format(L2("not counted: Spirit %d, HP5 %d", "fora da conta: Espírito %d, HP5 %d"),
                it.spi or 0, it.hp5 or 0)
        end
        return text
    end
    if (it.spi or 0) > 0 then Put("Spirit %d", "Espírito %d", it.spi) end
    -- HP5 at the Regen score's default 2 Spirit each
    if (it.hp5 or 0) > 0 then Put("HP5 %d (as %d Spirit)", "HP5 %d (como %d de Espírito)", it.hp5, it.hp5 * 2) end
    if (it.sta or 0) > 0 then Put("Stamina %d", "Vigor %d", it.sta) end
    if (it.str or 0) > 0 then Put("Strength %d", "Força %d", it.str) end
    if (it.agi or 0) > 0 then Put("Agility %d", "Agilidade %d", it.agi) end
    if (it.hit or 0) > 0 or (it.hitPct or 0) > 0 then bits[#bits + 1] = L2("Hit", "Acerto") end
    -- (1.9.9) the tank stats the Spirit + Tank score counts
    if (it.armor or 0) > 0 then Put("Armor %d", "Armadura %d", it.armor) end
    if (it.def or 0) > 0 then Put("Defense %d", "Defesa %d", it.def) end
    if (it.dodgePct or 0) > 0 then Put("Dodge %s%%", "Esquiva %s%%", it.dodgePct) end
    if (it.parryPct or 0) > 0 then Put("Parry %s%%", "Aparar %s%%", it.parryPct) end
    if (it.blockPct or 0) > 0 then Put("Block %s%%", "Bloqueio %s%%", it.blockPct) end
    if (it.blockValue or 0) > 0 then Put("Block value %d", "Valor de bloqueio %d", it.blockValue) end
    return table.concat(bits, ", ")
end

-- the From: filter's word for an item's source kind
local function KindWord(it)
    local kind = TRM.SourceKind(it)
    for _, d in ipairs(TRM.GEAR_FROM or {}) do
        if d[1] == kind then return L2(d[2], d[3]) end
    end
    return nil
end

-- Hover on an item row: the item, then why TRC ranks it where it does.
local function ExplainItem(owner, it)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    -- a hyperlink for an item the game has not sent would show nothing
    local head = it.static and StaticItemLines or nil
    if head then head(it) else GameTooltip:SetHyperlink("item:" .. it.id) end
    -- gold label / white value pairs: where from, the score, the source kind
    local facts = {}
    if it.source then facts[#facts + 1] = { L2("Where from", "Origem"), TRM.Translate(it.source) } end
    facts[#facts + 1] = { TRM:ScoreName(), string.format("%.1f", it.score or 0) }
    local kindWord = KindWord(it)
    if kindWord then facts[#facts + 1] = { L2("Comes from", "Vem de"), kindWord } end
    GameTooltip:AddLine(" ")
    for _, f in ipairs(facts) do GameTooltip:AddDoubleLine(f[1], f[2], 1, 0.82, 0, 1, 1, 1) end
    local summary = ScoredStatsText(it)
    if summary ~= "" then GameTooltip:AddLine(summary, 0.7, 0.7, 0.7, true) end
    if it.estimated then
        GameTooltip:AddLine(L2("No level requirement on this item (often a quest reward): the level shown is estimated from its item level.",
            "Este item não exige nível (muitas vezes é recompensa de missão): o nível mostrado é estimado pelo nível do item."), 0.6, 0.6, 0.6, true)
    end
    -- (2.4.0) a Tier 0 / 0.5 piece: its set and where it comes from
    if TRM.Tiers then TRM.Tiers:AddTooltip(it.id) end
    -- (2.4.4) on the pre-raid list: where it comes from ((2.5.7) no site name;
    -- the rank line comes with the item tooltip, or here for a stored one)
    GuideLines(it.id, it.static)
    GameTooltip:AddLine(" ")
    Skin.AddClickHint(GameTooltip, "Click: set as the slot's target  -  Shift-click: link  -  Ctrl-click: try on  -  Right-click: "
        .. (it.hidden and "unhide" or "hide"),
        "Clique: definir como alvo do espaço  -  Shift + clique: link  -  Ctrl + clique: provar  -  Botão direito: "
        .. (it.hidden and "mostrar de novo" or "esconder"))
    GameTooltip:Show()
end

-------------------------------------------------------------------------------
-- (2.4.0) Tier 0 / 0.5 pieces: a grid cell (icon over two lines) and a slot
-- chip (icon and one line, under the item list). Same clicks everywhere:
-- left = wishlist, right = farm the Tier 0 boss, ctrl = try on, shift = link.
-------------------------------------------------------------------------------
local CHECK = "Interface\\RaidFrame\\ReadyCheck-Ready"
local STAR = "Interface\\Common\\FavoritesIcon"
local CELL_ICON = 32
local CELL_H = CELL_ICON + 28      -- icon + two lines under it
local GRID_LABEL_W = 104           -- the set names on the left of the grid
local GRID_HEAD = 24               -- the slot names over the grid
local GRID_STEP = CELL_H + 12      -- one set row: the cell (its text runs to ~64 px) and air
local TIER_GRID_Y = CONTENT_TOP - Skin.LINE_H - Skin.GAP_S   -- the grid under the hint line: -56

local function TierEnter(self)
    local Tiers = TRM.Tiers
    if not (Tiers and self.id) then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if self.link then
        GameTooltip:SetHyperlink(self.link)      -- TRC's own lines (Regen / Tank) come with it
    else
        GameTooltip:SetText(self.name or (L2("Item ", "Item ") .. tostring(self.id)), 1, 1, 1)
        GameTooltip:AddLine(L2("Loading the item...", "Carregando o item..."), 0.6, 0.6, 0.6)
    end
    Tiers:AddTooltip(self.id, true)
    GameTooltip:Show()
end

local function TierClick(self, button)
    if TRM.Tiers then TRM.Tiers:Click(self.id, button, self.link) end
end

-- the icon, its quality edge, the owned check and the wishlist star
local function TierIcon(f, holder, size, markSize)
    f.border = Skin.Fill(holder, Skin.LINE[1], Skin.LINE[2], Skin.LINE[3], 1, "BACKGROUND")
    f.border:SetPoint("TOPLEFT", -2, 2)
    f.border:SetPoint("BOTTOMRIGHT", 2, -2)
    f.icon = holder:CreateTexture(nil, "ARTWORK")
    f.icon:SetAllPoints()
    f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.hl = f:CreateTexture(nil, "HIGHLIGHT")
    f.hl:SetTexture(Skin.FLAT)
    f.hl:SetVertexColor(1, 0.95, 0.8, 0.16)
    f.hl:SetAllPoints(holder)
    f.check = holder:CreateTexture(nil, "OVERLAY")
    f.check:SetTexture(CHECK)
    f.check:SetSize(markSize, markSize)
    f.check:SetPoint("BOTTOMRIGHT", markSize * 0.3, -markSize * 0.3)
    f.star = holder:CreateTexture(nil, "OVERLAY")
    f.star:SetTexture(STAR)
    f.star:SetSize(markSize - 2, markSize - 2)
    f.star:SetPoint("TOPLEFT", -markSize * 0.3, markSize * 0.3)
    holder:SetSize(size, size)
    f:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    f:SetScript("OnClick", TierClick)
    f:SetScript("OnEnter", TierEnter)
    f:SetScript("OnLeave", GameTooltip_Hide)
end

-- name, link and icon of a piece (asks the game when it isn't loaded), then
-- the owned / wishlist marks
local function PaintTier(f, id)
    local GetInfo = TRM.API and TRM.API.GetItemInfo     -- the old global can be nil on this client
    local name, link, quality, tex
    if GetInfo then
        local ok, n, l, q, _, _, _, _, _, _, t = pcall(GetInfo, id)
        if ok then name, link, quality, tex = n, l, q, t end
    end
    if not name and BK.WaitItem then BK.WaitItem(id) end
    f.id, f.name, f.link = id, name, link
    f.icon:SetTexture(tex or (BK.ItemIconFor and BK.ItemIconFor(id)) or "Interface\\Icons\\INV_Misc_QuestionMark")
    f.have = TRM.Tiers:Have(id)
    f.icon:SetDesaturated(not f.have)
    f.icon:SetAlpha(f.have and 1 or 0.72)
    local q = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    if q and f.have then
        f.border:SetVertexColor(q.r, q.g, q.b, 1)
    elseif q then
        f.border:SetVertexColor(q.r * 0.6, q.g * 0.6, q.b * 0.6, 1)
    else
        f.border:SetVertexColor(Skin.LINE[1], Skin.LINE[2], Skin.LINE[3], 1)
    end
    f.check:SetShown(f.have and true or false)
    f.star:SetShown(TRM.Wish and TRM.Wish:Has(id) or false)
end

local function MakeCell(parent)
    local c = CreateFrame("Button", nil, parent)
    c:SetSize(CELL_ICON + 20, CELL_H)
    local holder = CreateFrame("Frame", nil, c)
    holder:SetPoint("TOP", 0, 0)
    TierIcon(c, holder, CELL_ICON, 16)
    c.line1 = Skin.RoleText(c, "small", "CENTER")
    c.line1:SetPoint("TOP", holder, "BOTTOM", 0, -5)
    c.line1:SetWordWrap(false)
    c.line2 = Skin.RoleText(c, "small", "CENTER")
    c.line2:SetPoint("TOP", c.line1, "BOTTOM", 0, -2)
    c.line2:SetWordWrap(false)
    return c
end

local function FillCell(c, id)
    local Tiers = TRM.Tiers
    PaintTier(c, id)
    c.line1:SetText(Tiers:SourceShort(id) or "?")
    c.line1:SetTextColor(Skin.BEIGE_DIM[1], Skin.BEIGE_DIM[2], Skin.BEIGE_DIM[3])
    -- Tank % against what you wear (TRC's own weights)
    local pct = (c.have ~= 2) and Tiers:TankPct(c.link) or nil
    if c.have == 2 then
        c.line2:SetText(L2("worn", "em uso"))
        c.line2:SetTextColor(0.3, 1, 0.45)
    elseif pct then
        c.line2:SetText(string.format("%s %+.1f%%", L2("Tank", "Tanque"), pct))
        if pct > 0.05 then
            c.line2:SetTextColor(0.3, 1, 0.45)
        elseif pct < -0.05 then
            c.line2:SetTextColor(1, 0.4, 0.35)
        else
            c.line2:SetTextColor(0.6, 0.6, 0.6)
        end
    else
        c.line2:SetText("")
    end
end

local function MakeChip(parent)
    local c = CreateFrame("Button", nil, parent)
    c:SetHeight(20)
    local holder = CreateFrame("Frame", nil, c)
    holder:SetPoint("LEFT", 2, 0)
    TierIcon(c, holder, 18, 12)
    c.text = Skin.RoleText(c, "small")
    c.text:SetPoint("LEFT", holder, "RIGHT", 7, 0)
    c.text:SetPoint("RIGHT", -2, 0)
    c.text:SetWordWrap(false)
    return c
end

local function FillChip(c, id)
    local Tiers = TRM.Tiers
    PaintTier(c, id)
    c.text:SetText((Tiers:TagText(id) or "") .. "  |cffb4ab98" .. (Tiers:SourceShort(id) or "") .. "|r")
end

local function Box(parent)
    local f = CreateFrame("Frame", nil, parent, Skin.TEMPLATE)
    if f.SetBackdrop then
        Skin.Rounded(f, 6)
        f:SetBackdropColor(Skin.BOX[1], Skin.BOX[2], Skin.BOX[3], 0.88)
        f:SetBackdropBorderColor(Skin.BOX_EDGE[1], Skin.BOX_EDGE[2], Skin.BOX_EDGE[3], 1)
    end
    Skin.Corners(f, 5, Skin.BEIGE, 0.45, 4)
    return f
end

-------------------------------------------------------------------------------
-- the "Tier 0 / 0.5" view: 3 sets x 8 slots, then the Tier 0.5 chain
-------------------------------------------------------------------------------
local function BuildTierView(page)
    local tv = CreateFrame("Frame", nil, page)
    tv:SetAllPoints()
    tv:Hide()
    page.tierView = tv
    if not TRM.Tiers then
        -- a new file: it needs a full game restart (a /reload doesn't load it)
        tv.missing = Skin.EmptyState(tv, "The tier sets are in a new file: close the game and open it again (a /reload doesn't load new files).",
            "Os conjuntos tier estão num arquivo novo: feche o jogo e abra de novo (um /reload não carrega arquivos novos).", {})
        tv.missing:SetTitle("Tier sets not loaded", "Conjuntos tier não carregados")
        return
    end
    local T = TRM.Tiers
    tv.hint = Skin.HintLine(tv, "", "")
    tv.hint:SetPoint("TOPLEFT", tv, "TOPLEFT", 0, CONTENT_TOP)
    tv.hint:SetPoint("RIGHT", tv, "RIGHT", 0, 0)
    tv.hint:SetHeight(Skin.LINE_H)

    -- the grid under the hint line (16 + 4): y -56
    local grid = Box(tv)
    grid:SetPoint("TOPLEFT", 0, TIER_GRID_Y)
    grid:SetPoint("RIGHT", tv, "RIGHT", 0, 0)
    grid:SetHeight(GRID_HEAD + #T.SETS * GRID_STEP + 4)
    tv.grid = grid
    tv.heads, tv.rows = {}, {}
    for i, s in ipairs(T.SLOTS) do
        local h = Skin.RoleText(grid, "label", "CENTER")
        h:SetWordWrap(false)
        h.slot = s
        tv.heads[i] = h
    end
    for r, set in ipairs(T.SETS) do
        local y = -(GRID_HEAD + (r - 1) * GRID_STEP + 4)
        local row = { set = set, cells = {} }
        row.icon = grid:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(22, 22)
        row.icon:SetTexture(set.icon)
        row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        row.icon:SetPoint("TOPLEFT", 12, y - 4)
        row.name = Skin.RoleText(grid, "body")
        row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 8, 1)
        row.sub = Skin.RoleText(grid, "small")
        row.sub:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -2)
        row.count = Skin.RoleText(grid, "small")
        row.count:SetPoint("TOPLEFT", row.icon, "BOTTOMLEFT", 0, -8)
        if r > 1 then
            row.sep = Skin.Hairline(grid, Skin.LINE, 0.9, "BORDER")
            row.sep:SetPoint("TOPLEFT", 10, y + 4)
            row.sep:SetPoint("TOPRIGHT", -10, y + 4)
            row.sep:SetHeight(1)
        end
        for i = 1, #T.SLOTS do row.cells[i] = MakeCell(grid) end
        tv.rows[r] = row
    end

    local chain = Box(tv)
    chain:SetPoint("TOPLEFT", grid, "BOTTOMLEFT", 0, -Skin.GAP)
    chain:SetPoint("RIGHT", tv, "RIGHT", 0, 0)
    tv.chain = chain
    tv.chainTitle = Skin.RoleText(chain, "section")
    tv.chainTitle:SetPoint("TOPLEFT", Skin.PAD, -8)
    tv.chainInfo = Skin.RoleText(chain, "small")
    tv.chainInfo:SetPoint("TOPLEFT", Skin.PAD, -28)
    tv.chainInfo:SetPoint("RIGHT", chain, "RIGHT", -Skin.PAD, 0)
    tv.chainInfo:SetJustifyH("LEFT")
    tv.chainInfo:SetWordWrap(true)
    tv.stages = {}
    for i = 1, #T.STAGES do
        local s = {}
        s.num = Skin.RoleText(chain, "section", "CENTER")
        s.num:SetWidth(22)
        s.head = Skin.RoleText(chain, "body")
        s.head:SetJustifyH("LEFT")
        s.head:SetWordWrap(false)
        s.need = Skin.RoleText(chain, "meta")
        s.need:SetJustifyH("LEFT")
        s.need:SetWordWrap(true)
        s.done = Skin.RoleText(chain, "small", "RIGHT")
        tv.stages[i] = s
    end
    tv.source = Skin.RoleText(chain, "hint")
    tv.source:SetJustifyH("LEFT")
    tv.source:SetWordWrap(false)
    Skin.HoverText(tv.source)
end

local function RefreshTierView(page)
    local tv = page.tierView
    local T = TRM.Tiers
    if tv and tv.missing then tv.missing:Relayout() end
    if not (tv and tv.grid and T) then return end
    local pt = TRM.db and TRM.db.lang == "pt"
    tv.hint:SetText(L2("Check: you have it. Star: on your wishlist. Click a piece to star it; right-click a Tier 0 piece to farm its boss; Ctrl: try on; Shift: link. Tank %: against what you wear.",
        "Visto: você tem. Estrela: na lista de desejos. Clique numa peça para marcar; clique direito numa peça Tier 0 para farmar o chefe; Ctrl: provar; Shift: linkar. Tanque %: contra o que você usa."))

    -- columns: the set names, then 8 equal columns over the rest of the box
    local w = tv.grid:GetWidth() or 0
    if w < 200 then w = page:GetWidth() or 0 end
    if w < 200 then w = PAGE_W end                 -- not laid out yet: the page at the smallest window
    local colW = math.max(CELL_ICON + 10, (w - GRID_LABEL_W - 12) / #T.SLOTS)
    for i, h in ipairs(tv.heads) do
        h:ClearAllPoints()
        h:SetPoint("TOP", tv.grid, "TOPLEFT", GRID_LABEL_W + (i - 0.5) * colW, -8)
        h:SetWidth(colW - 4)
        h:SetText(pt and h.slot.pt or h.slot.en)
    end
    for r, row in ipairs(tv.rows) do
        local set = row.set
        row.name:SetText(pt and set.label[2] or set.label[1])
        row.sub:SetText(pt and set.sub[2] or set.sub[1])
        row.sub:SetTextColor(set.tank and 0.45 or 0.75, set.tank and 0.8 or 0.7, set.tank and 1 or 0.58)
        local n = 0
        for i, c in ipairs(row.cells) do
            c:ClearAllPoints()
            c:SetPoint("TOP", tv.grid, "TOPLEFT", GRID_LABEL_W + (i - 0.5) * colW, -(GRID_HEAD + (r - 1) * GRID_STEP + 4))
            c:SetWidth(colW - 4)
            c.line1:SetWidth(colW - 6)
            c.line2:SetWidth(colW - 6)
            FillCell(c, set.ids[i])
            if c.have then n = n + 1 end
        end
        row.count:SetText(string.format("%d / %d", n, #T.SLOTS))
        row.count:SetTextColor(n == #T.SLOTS and 0.3 or 0.75, n == #T.SLOTS and 1 or 0.7, n == #T.SLOTS and 0.45 or 0.58)
    end

    -- the chain: the four stages in two columns (1 2 / 3 4)
    tv.chainTitle:SetText(L2("The Tier 0.5 quest chain", "A corrente de missões do Tier 0.5"))
    tv.chainInfo:SetText(T:ChainText())
    local y = 28 + (tv.chainInfo:GetStringHeight() or 24) + 8
    local GAP = 16
    local chainW = tv.chain:GetWidth() or 0
    if chainW < 200 then chainW = w end
    local stageW = math.max(220, (chainW - 24 - GAP) / 2)
    local rowH = 0
    for i, s in ipairs(tv.stages) do
        local st = T.STAGES[i]
        local col = (i - 1) % 2
        local x = 12 + col * (stageW + GAP)
        s.num:ClearAllPoints()
        s.num:SetPoint("TOPLEFT", tv.chain, "TOPLEFT", x - 4, -y + 2)
        s.num:SetText(tostring(i))
        s.head:ClearAllPoints()
        s.head:SetPoint("TOPLEFT", tv.chain, "TOPLEFT", x + 24, -y)
        s.head:SetWidth(stageW - 24 - 44)
        s.head:SetText(st.name .. "  |cffa09c92- " .. (pt and st.slots[2] or st.slots[1]) .. "|r")
        s.done:ClearAllPoints()
        s.done:SetPoint("TOPRIGHT", tv.chain, "TOPLEFT", x + stageW, -y)
        if T:StageDone(i) then
            s.done:SetText(L2("done", "feita"))
            s.done:SetTextColor(0.3, 1, 0.45)
        else
            s.done:SetText("")
        end
        s.need:ClearAllPoints()
        s.need:SetPoint("TOPLEFT", s.head, "BOTTOMLEFT", 0, -4)
        s.need:SetWidth(stageW - 24)
        s.need:SetText(T:StageNeed(i))
        rowH = math.max(rowH, (s.head:GetStringHeight() or 14) + 4 + (s.need:GetStringHeight() or 14) + 8)
        if col == 1 or i == #tv.stages then
            y = y + rowH
            rowH = 0
        end
    end
    tv.source:ClearAllPoints()
    tv.source:SetPoint("TOPLEFT", tv.chain, "TOPLEFT", 12, -y)
    tv.source:SetPoint("RIGHT", tv.chain, "RIGHT", -12, 0)
    tv.source:SetText(T:SourcesText())
    y = y + 14 + 8
    -- never past the page's foot (the smallest window has room to spare)
    -- 584 - 56 - 244 - 8 = 276 at the smallest page; the chain needs ~225 (EN)
    local ph = page:GetHeight() or 0
    if ph < 200 then ph = PAGE_H end
    local room = ph + TIER_GRID_Y - tv.grid:GetHeight() - Skin.GAP
    tv.chain:SetHeight(room > 80 and math.min(y, room) or y)
end

-------------------------------------------------------------------------------
-- (2.4.4) the "Pre-BiS" view: the MMONerds Protection Warrior pre-raid list,
-- one box per guide slot (15) in a 3 x 5 grid over the whole page:
--   y -36   one line: "x of 15 slots have the guide's BiS" (left), the rank
--           colours (right; hover: what the marks and clicks do)
--   y -56   the grid. Box = (page - 2 x 8) / 3 wide, (page - 56 - 4 x 8) / 5
--           high: 272 x 99 at the smallest page (834 x 584); the last row
--           ends at 56 + 5 x 99 + 4 x 8 = 583.
--   a box   slot name (y -8, left), what you have (right); the options in
--           the guide's order from y -28: icon (34 px at the smallest page,
--           edge in the rank's colour, check = yours, star = wishlist, "Off"
--           = offensive pick) and the rank under it.
-- Clicks as on the tier grid (TRM.Tiers:Click): left = wishlist, right = farm
-- its boss (when a boss drops it), ctrl = try on, shift = link.
-------------------------------------------------------------------------------
local GUIDE_COLS, GUIDE_GAP = 3, 8
local GUIDE_HEAD_H = Skin.LINE_H + Skin.GAP_S   -- the count line (16) and 4 px under it
local GUIDE_CELL_Y = -28           -- the icons' top inside a box
local GUIDE_CELL_GAP = 8           -- between two icons
local GUIDE_MAX = 6                -- the most options a guide slot has (rings, trinkets, hands)
local GUIDE_PAD = Skin.PAD             -- text and icons inside a box

local function GuideEnter(self)
    local TB = TRM.TankBis
    if not (TB and self.id) then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if self.link then
        GameTooltip:SetHyperlink(self.link)
    else
        GameTooltip:SetText(self.name or (L2("Item ", "Item ") .. tostring(self.id)), 1, 1, 1)
        GameTooltip:AddLine(L2("Loading the item...", "Carregando o item..."), 0.6, 0.6, 0.6)
    end
    GuideLines(self.id, true)
    local Tiers = TRM.Tiers
    if Tiers and Tiers:Piece(self.id) then
        Tiers:AddTooltip(self.id)                   -- a Tier 0.5 piece: its stage (and whether you have it)
    else
        local have = TB:Have(self.id)
        if have == 2 then
            GameTooltip:AddLine(L2("You wear it", "Você está usando"), 0.3, 1, 0.45)
        elseif have == 1 then
            GameTooltip:AddLine(L2("In your bags or bank", "Nas suas bolsas ou banco"), 0.3, 1, 0.45)
        end
    end
    GameTooltip:AddLine(" ")
    local boss = Tiers and select(3, Tiers:DropText(self.id))
    local wished = TRM.Wish and TRM.Wish:Has(self.id)
    Skin.AddClickHint(GameTooltip,
        (wished and "Click: remove from the wishlist" or "Click: add to the wishlist") .. "  -  Shift-click: link  -  Ctrl-click: try on"
            .. (boss and "  -  Right-click: make its boss your farm target" or ""),
        (wished and "Clique: tirar da lista de desejos" or "Clique: pôr na lista de desejos") .. "  -  Shift + clique: link  -  Ctrl + clique: provar"
            .. (boss and "  -  Botão direito: o chefe vira seu alvo de farm" or ""))
    GameTooltip:Show()
end

local function MakeGuideCell(parent)
    local c = CreateFrame("Button", nil, parent)
    local holder = CreateFrame("Frame", nil, c)
    holder:SetPoint("TOP", 0, 0)
    TierIcon(c, holder, 35, 14)
    c.holder = holder
    c:SetScript("OnEnter", GuideEnter)            -- the guide's lines, not the tier set's
    -- "Off" on the icon's foot: the guide's offensive pick
    c.offBg = Skin.Fill(holder, 0, 0, 0, 0.78, "ARTWORK")
    c.offBg:SetDrawLayer("ARTWORK", 7)           -- over the icon, under the text
    c.off = Skin.Text(holder, "GameFontHighlightSmall", 9, "CENTER")      -- a 9 px badge on the icon, not a text role
    c.off:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT", 1, 1)
    c.off:SetText("Off")
    c.offBg:SetPoint("TOPLEFT", c.off, "TOPLEFT", -1, 1)
    c.offBg:SetPoint("BOTTOMRIGHT", c.off, "BOTTOMRIGHT", 1, -1)
    c.rank = Skin.RoleText(c, "small", "CENTER")
    c.rank:SetPoint("TOP", holder, "BOTTOM", 0, -4)
    c.rank:SetWordWrap(false)
    return c
end

-- e = { id, rank, offensive } from TankBis.MMONERDS
local function FillGuideCell(c, e)
    local TB = TRM.TankBis
    local id = e[1]
    local GetInfo = TRM.API and TRM.API.GetItemInfo
    local name, link, tex
    if GetInfo then
        local ok, n, l, _, _, _, _, _, _, _, t = pcall(GetInfo, id)
        if ok then name, link, tex = n, l, t end
    end
    if not name and BK.WaitItem then BK.WaitItem(id) end
    c.id, c.name, c.link = id, name, link
    c.icon:SetTexture(tex or (BK.ItemIconFor and BK.ItemIconFor(id)) or "Interface\\Icons\\INV_Misc_QuestionMark")
    c.have = TB:Have(id)
    c.icon:SetDesaturated(false)
    c.icon:SetAlpha(c.have and 1 or 0.82)
    local rgb = TB.RANK_RGB[e[2]] or Skin.LINE
    c.border:SetVertexColor(rgb[1], rgb[2], rgb[3], c.have and 1 or 0.8)
    c.check:SetShown(c.have and true or false)
    c.star:SetShown(TRM.Wish and TRM.Wish:Has(id) or false)
    c.off:SetShown(e[3] and true or false)
    c.offBg:SetShown(e[3] and true or false)
    c.rank:SetText(TB:RankName(e[2]))
    c.rank:SetTextColor(rgb[1], rgb[2], rgb[3])
end

local function BuildGuideView(page)
    local gv = CreateFrame("Frame", nil, page)
    gv:SetAllPoints()
    gv:Hide()
    page.guideView = gv
    local TB = TRM.TankBis
    if not (TB and TB.GuideSlots) then
        gv.missing = Skin.EmptyState(gv, "The pre-BiS list didn't load (TankBis.lua).", "A lista pré-BiS não carregou (TankBis.lua).", {})
        return
    end
    gv.legend = Skin.RoleText(gv, "small", "RIGHT")
    gv.legend:SetPoint("TOPRIGHT", gv, "TOPRIGHT", 0, CONTENT_TOP)
    gv.legend:SetHeight(Skin.LINE_H)
    gv.legend:SetWordWrap(false)
    -- the legend's mouse-over: what the marks and the clicks mean, and the source
    local help = CreateFrame("Frame", nil, gv)
    help:SetAllPoints(gv.legend)
    help:EnableMouse(true)
    help:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
        GameTooltip:SetText(L2("Pre-BiS list", "Lista pré-BiS"), 1, 0.82, 0)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L2("Each box is one slot, its options in the guide's order. The edge and the word under an icon give the guide's rank; \"Off\" marks the offensive pick.",
            "Cada caixa é um espaço, com as opções na ordem do guia. A borda e a palavra sob o ícone dão a classificação do guia; \"Off\" marca a escolha ofensiva."), 1, 1, 1, true)
        GameTooltip:AddLine(L2("Check: you have it (worn, bags or bank). Star: on your wishlist. The other faction's reputation items are left out.",
            "Visto: você tem (em uso, bolsas ou banco). Estrela: na lista de desejos. Itens de reputação da outra facção ficam de fora."), 1, 1, 1, true)
        GameTooltip:AddLine(L2("Click: wishlist   Right-click: farm its boss   Ctrl: try on   Shift: link",
            "Clique: lista de desejos   Clique direito: farmar o chefe   Ctrl: provar   Shift: linkar"), 0.5, 0.88, 0.6, true)
        GameTooltip:Show()
    end)
    help:SetScript("OnLeave", GameTooltip_Hide)
    gv.head = Skin.RoleText(gv, "body")
    gv.head:SetPoint("TOPLEFT", gv, "TOPLEFT", 0, CONTENT_TOP)
    gv.head:SetPoint("RIGHT", gv.legend, "LEFT", -Skin.GAP_L, 0)
    gv.head:SetHeight(Skin.LINE_H)
    gv.head:SetWordWrap(false)
    Skin.HoverText(gv.head)

    gv.boxes = {}
    for i = 1, #TB.MMONERDS_SLOTS do
        local b = Box(gv)
        b.state = Skin.RoleText(b, "small", "RIGHT")
        b.state:SetPoint("TOPRIGHT", b, "TOPRIGHT", -GUIDE_PAD, -9)
        b.state:SetWidth(120)
        b.state:SetWordWrap(false)
        b.name = Skin.RoleText(b, "section")
        b.name:SetPoint("TOPLEFT", b, "TOPLEFT", GUIDE_PAD, -8)
        b.name:SetPoint("RIGHT", b.state, "LEFT", -Skin.GAP, 0)
        b.name:SetWordWrap(false)
        b.cells = {}
        for k = 1, GUIDE_MAX do b.cells[k] = MakeGuideCell(b) end
        gv.boxes[i] = b
    end
end

local function RefreshGuideView(page)
    local gv = page.guideView
    local TB = TRM.TankBis
    if not (gv and gv.boxes and TB) then return end
    local slots = TB:GuideSlots()
    local best, any, total = TB:GuideProgress(slots)
    gv.head:SetText(string.format(L2("|cffffd100%d|r of %d slots have the guide's BiS", "|cffffd100%d|r de %d espaços com o BiS do guia"), best, total)
        .. (any > best and string.format(L2("  |cffa09c92-  %d more have another of its picks|r", "  |cffa09c92-  mais %d com outra escolha dele|r"), any - best) or ""))
    gv.legend:SetText(TB:RankText(1) .. "    " .. TB:RankText(2) .. "    " .. TB:RankText(3) .. "    " .. TB:RankText(4)
        .. "    |cffa09c92" .. L2("Off = offensive pick", "Off = escolha ofensiva") .. "|r")

    -- the grid from the page's real size (834 x 584 until it is laid out)
    local W, H = page:GetWidth() or 0, page:GetHeight() or 0
    if W < 200 then W = PAGE_W end
    if H < 200 then H = PAGE_H end
    local top = -CONTENT_TOP + GUIDE_HEAD_H
    local rows = math.ceil(#gv.boxes / GUIDE_COLS)
    local boxW = math.floor((W - (GUIDE_COLS - 1) * GUIDE_GAP) / GUIDE_COLS)
    local boxH = math.floor((H - top - (rows - 1) * GUIDE_GAP) / rows)
    -- icons: six fit the box's width (12 px padding each side), the icon, 4 px
    -- and the rank line (12) fit under the name; 24 to 40 px
    local icon = math.floor(math.min((boxW - 2 * GUIDE_PAD - (GUIDE_MAX - 1) * GUIDE_CELL_GAP) / GUIDE_MAX,
        boxH + GUIDE_CELL_Y - 4 - 12 - 8))
    icon = math.max(24, math.min(40, icon))
    local step = icon + GUIDE_CELL_GAP
    for i, b in ipairs(gv.boxes) do
        local col, row = (i - 1) % GUIDE_COLS, math.floor((i - 1) / GUIDE_COLS)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", gv, "TOPLEFT", col * (boxW + GUIDE_GAP), -(top + row * (boxH + GUIDE_GAP)))
        b:SetSize(boxW, boxH)
        local s = slots[i]
        b.name:SetText(s and s.name or "")
        if s and s.owned and s.owned == s.best then
            b.state:SetText("|cff6fdc8c" .. L2("BiS: yours", "BiS: você tem") .. "|r")
        elseif s and s.owned then
            b.state:SetText(L2("you have: ", "você tem: ") .. TB:RankText(s.owned))
        else
            b.state:SetText("|cffa09c92" .. L2("none yet", "nenhum ainda") .. "|r")
        end
        for k, c in ipairs(b.cells) do
            local e = s and s.items[k]
            if e then
                c:ClearAllPoints()
                c:SetPoint("TOPLEFT", b, "TOPLEFT", GUIDE_PAD + (k - 1) * step - 3, GUIDE_CELL_Y)
                c:SetSize(icon + 6, icon + 16)
                c.holder:SetSize(icon, icon)
                c.rank:SetWidth(icon + 6)
                FillGuideCell(c, e)
                c:Show()
            else
                c:Hide()
            end
        end
    end
end

-------------------------------------------------------------------------------
-- (2.4.4) the item list view's Filters drop-down: the switches that change
-- rarely. Panel padding 14 (the wood frame is 7):
--   y -14   "Filters" (title)                                          x (close)
--   y -38   Level:   [All|Usable now|Near my level|Range]  [min] - [max]   ((2.8.0))
--   y -62   Filter:  HP5 gear / Show hidden
--   y -86   Show:    Cloth / Leather / Mail / Plate
--   y -110           Types...  (weapon and armor types, in Options)
-- 144 high; as wide as its widest row + 28 (the level row, ~460 in Portuguese:
-- 48 + 4 + ~300 + 8 + 28 + 4 + 8 + 4 + 28; the range boxes keep their room
-- while hidden, so the menu does not jump).
-------------------------------------------------------------------------------
local MENU_PAD = 14
local MENU_ROW = 24             -- the menu's rows: 20 high buttons, 4 of air
local DASH_W = 8                -- the "-" between the range boxes

-- a row label of a drop-down (the LABEL_W column)
local function MenuLabel(menu, row, en, pt)
    local label = Skin.RoleText(menu, "label")
    label:SetPoint("TOPLEFT", MENU_PAD, -MENU_PAD - row * MENU_ROW)
    label:SetSize(LABEL_W, 20)
    label:SetJustifyV("MIDDLE")
    label:SetWordWrap(false)
    label:SetText(L2(en, pt))
    return label
end

-- a drop-down panel under its button: title, close, DIALOG strata, shut when
-- the list view goes (another view or another tab)
local function DropPanel(lv, button, h, titleEN, titlePT)
    local menu = Skin.Panel(nil, lv, 400, h, 0.98)
    menu:SetFrameStrata("DIALOG")
    menu:EnableMouse(true)
    menu:SetPoint("TOPRIGHT", button, "BOTTOMRIGHT", 0, -4)
    menu:Hide()
    menu.title = Skin.RoleText(menu, "section")
    menu.title:SetPoint("TOPLEFT", MENU_PAD, -MENU_PAD)
    menu.title:SetText(L2(titleEN, titlePT))
    menu.close = Skin.CloseButton(menu, function() menu:Hide() end)
    menu.close:SetPoint("TOPRIGHT", -12, -12)       -- inside the frame's corner ornament
    lv:HookScript("OnHide", function() menu:Hide() end)
    return menu
end

-- (2.8.0) the level range boxes: two digits; Enter or leaving the box saves
-- (empty = no limit on that side)
local function LevelBox(menu, key, tipEN, tipPT)
    local box = CreateFrame("EditBox", nil, menu, Skin.TEMPLATE)
    box:SetSize(LEVEL_BOX_W, 20)
    box:SetAutoFocus(false)
    box:SetNumeric(true)
    box:SetMaxLetters(2)
    box:SetFontObject("GameFontHighlightSmall")
    if Skin.OwnFonts() then box:SetFont(Skin.FONT_BODY, 12, "") end
    box:SetJustifyH("CENTER")
    box:SetTextInsets(2, 2, 0, 0)
    if box.SetBackdrop then
        Skin.Rounded(box, 4)
        box:SetBackdropColor(Skin.FIELD[1], Skin.FIELD[2], Skin.FIELD[3], 0.95)
        box:SetBackdropBorderColor(Skin.FIELD_EDGE[1], Skin.FIELD_EDGE[2], Skin.FIELD_EDGE[3], 1)
    end
    box.key = key
    local function Shown()
        local v = TRM:GearSettings()[key]
        return v and tostring(v) or ""
    end
    box.Shown = Shown
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEscapePressed", function(self)
        self:SetText(Shown())
        self:ClearFocus()
    end)
    box:SetScript("OnEditFocusGained", function(self)
        if self.SetBackdropBorderColor then self:SetBackdropBorderColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], 1) end
        self:HighlightText()
    end)
    box:SetScript("OnEditFocusLost", function(self)
        if self.SetBackdropBorderColor then self:SetBackdropBorderColor(Skin.FIELD_EDGE[1], Skin.FIELD_EDGE[2], Skin.FIELD_EDGE[3], 1) end
        self:HighlightText(0, 0)
        local n = tonumber(self:GetText() or "")
        if n and n < 1 then n = nil end
        local g = TRM:GearSettings()
        if g[key] ~= n then
            g[key] = n
            local list = pages.gear and pages.gear.items
            if list then list.offset = 0 end
        end
        TRM:RefreshGearTab()
    end)
    box:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L2(tipEN, tipPT), 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    box:SetScript("OnLeave", GameTooltip_Hide)
    return box
end

local function BuildFilterMenu(page, lv)
    local menu = DropPanel(lv, page.filterBtn, 2 * MENU_PAD + 4 * MENU_ROW + 20, "Filters", "Filtros")

    -- (2.8.0) the level window replaces the one "Hide above level" switch
    menu.levelLabel = MenuLabel(menu, 1, "Level:", "Nível:")
    menu.levelSeg = Skin.Segmented(menu, {
        { "all", L2("All", "Todos"), L2("Every level", "Todos os níveis") },
        { "usable", L2("Usable now", "Usável agora"), L2("Only items you can use now (your level and under)",
            "Só os itens que você já pode usar (o seu nível e abaixo)") },
        { "near", L2("Near my level", "Perto do meu nível"),
            string.format(L2("%d below to %d above your level", "De %d abaixo a %d acima do seu nível"), TRM.NEAR_BELOW or 10, TRM.NEAR_ABOVE or 2) },
        { "range", L2("Range", "Faixa"), L2("Only the levels you type in the two boxes (Enter saves; empty = no limit)",
            "Só os níveis que você digitar nas duas caixas (Enter salva; vazio = sem limite)") },
    }, 40, function(key)
        local g = TRM:GearSettings()
        -- a first Range starts from the near window, ready to change
        if key == "range" and not g.levelMin and not g.levelMax then
            local mine = UnitLevel("player") or 60
            g.levelMin = math.max(1, mine - (TRM.NEAR_BELOW or 10))
            g.levelMax = mine + (TRM.NEAR_ABOVE or 2)
        end
        g.levelMode = key
        page.items.offset = 0
        TRM:RefreshGearTab()
    end)
    menu.levelSeg:SetPoint("LEFT", menu.levelLabel, "RIGHT", Skin.GAP_S, 0)
    menu.minBox = LevelBox(menu, "levelMin", "The lowest level listed (empty = no limit). Enter saves.",
        "O menor nível listado (vazio = sem limite). Enter salva.")
    menu.minBox:SetPoint("LEFT", menu.levelSeg, "RIGHT", Skin.GAP, 0)
    menu.dash = Skin.RoleText(menu, "hint", "CENTER")
    menu.dash:SetWidth(DASH_W)
    menu.dash:SetText("-")
    menu.dash:SetPoint("LEFT", menu.minBox, "RIGHT", Skin.GAP_S, 0)
    menu.maxBox = LevelBox(menu, "levelMax", "The highest level listed (empty = no limit). Enter saves.",
        "O maior nível listado (vazio = sem limite). Enter salva.")
    menu.maxBox:SetPoint("LEFT", menu.dash, "RIGHT", Skin.GAP_S, 0)

    menu.toggleLabel = MenuLabel(menu, 2, "Filter:", "Filtro:")
    menu.toggles = {
        GearToggle(menu, "HP5 gear", "hp5", L2("Include HP5 items (1 HP5 counts as 2 Spirit)", "Incluir itens com HP5 (1 de HP5 vale 2 de Espírito)")),
        GearToggle(menu, "Show hidden", "showHidden", L2("Show items you hid (right-click to unhide)", "Mostrar os itens que você escondeu (clique direito para mostrar de novo)")),
    }

    menu.armorBar = BK.ArmorToggles(menu)
    menu.armorBar:SetPoint("TOPLEFT", MENU_PAD, -MENU_PAD - 3 * MENU_ROW)

    menu.typesBtn = Skin.Button(menu, "Types...", 64, 20, function()
        if TRM.OpenOptions then
            local cur = BK.book.current       -- (1.9.5) back to this tab when the options close
            menu:Hide()
            BK.book:Hide()             -- the options panel opens underneath otherwise
            TRM:OpenOptions("weapons", cur)
        end
    end, L2("Choose which weapon and armor types are listed (Options -> Troll Warrior Companion -> Weapons and armor)",
        "Escolha quais tipos de arma e de armadura aparecem (Opções -> Troll Warrior Companion -> Armas e armaduras)"))
    menu.typesBtn:SetPoint("TOPLEFT", MENU_PAD + LABEL_W + 4, -MENU_PAD - 4 * MENU_ROW)

    -- sizes from the real labels (PT is longer)
    function menu:Layout()
        local g = TRM:GearSettings()
        local segW = Skin.FitSegmented(self.levelSeg, 40, 20)
        self.levelSeg:Select(g.levelMode or "all")
        local range = g.levelMode == "range"
        for _, box in ipairs({ self.minBox, self.maxBox }) do
            if not box:HasFocus() then box:SetText(box.Shown()) end
            box:SetShown(range)
        end
        self.dash:SetShown(range)
        local row1 = LABEL_W + Skin.GAP_S + segW + Skin.GAP + 2 * LEVEL_BOX_W + DASH_W + 2 * Skin.GAP_S
        FlowRow(self.toggleLabel, self.toggles, 2000, 60)       -- never shrunk: the menu grows instead
        local row2 = LABEL_W
        for _, b in ipairs(self.toggles) do row2 = row2 + 4 + (b:GetWidth() or 60) end
        Skin.FitButton(self.typesBtn, 64)
        local w = math.max(row1, row2, self.armorBar:GetWidth() or 338, LABEL_W + 4 + self.typesBtn:GetWidth(), 220)
        self:SetWidth(math.ceil(w) + 2 * MENU_PAD)
        for _, b in ipairs(self.toggles) do b:SetSelected(g[b.key] and true or false) end
        self.armorBar:Update()
    end
    menu:SetScript("OnShow", function(self)
        if page.statMenu then page.statMenu:Hide() end      -- they would overlap
        self:Layout()
        page.filterBtn:SetSelected(true)
    end)
    menu:SetScript("OnHide", function(self)
        -- a range box being typed in saves now
        for _, box in ipairs({ self.minBox, self.maxBox }) do
            if box:HasFocus() then box:ClearFocus() end
        end
        page.filterBtn:SetSelected(false)
    end)
    page.filterMenu = menu
end

-------------------------------------------------------------------------------
-- (2.8.0) the Stat filter's drop-down: one button per TRM.GEAR_STATS entry in
-- two columns (5 rows of 24 under the title), each as wide as the widest label.
--   y -14  "Stat" (title)                     x (close)
--   y -38 .. -134  [Any stat] [Spirit] / [HP5] [Stamina] / ...
-- 2 x 14 + 24 + 5 x 24 - 4 = 168 high.
-------------------------------------------------------------------------------
local STAT_COLS = 2

local function BuildStatMenu(page, lv)
    local rows = math.ceil(#TRM.GEAR_STATS / STAT_COLS)
    local menu = DropPanel(lv, page.statBtn, 2 * MENU_PAD + MENU_ROW + rows * MENU_ROW - 4, "Stat", "Atributo")
    menu.buttons = {}
    for i, d in ipairs(TRM.GEAR_STATS) do
        local tip = d[1] == "any" and L2("Every item, whatever its stats", "Todos os itens, sejam quais forem os atributos")
            or string.format(L2("Only items with %s. The Stat sort orders by it.", "Só os itens com %s. A ordem Atributo segue ele."), L2(d[2], d[3]))
        local b = Skin.Button(menu, L2(d[2], d[3]), 80, 20, function()
            local g = TRM:GearSettings()
            g.stat = d[1]
            page.items.offset = 0
            menu:Hide()
            TRM:RefreshGearTab()
        end, tip)
        b.key = d[1]
        b.index = i
        menu.buttons[i] = b
    end
    function menu:Layout()
        local bw = 80
        for _, b in ipairs(self.buttons) do bw = math.max(bw, Skin.FitButton(b, 80)) end
        local cur = TRM:GearSettings().stat or "any"
        for _, b in ipairs(self.buttons) do
            local col = (b.index - 1) % STAT_COLS
            local row = math.floor((b.index - 1) / STAT_COLS)
            b:SetWidth(bw)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", MENU_PAD + col * (bw + Skin.GAP_S), -MENU_PAD - (row + 1) * MENU_ROW)
            b:SetSelected(b.key == cur)
        end
        self:SetWidth(math.max(160, STAT_COLS * bw + (STAT_COLS - 1) * Skin.GAP_S) + 2 * MENU_PAD)
    end
    menu:SetScript("OnShow", function(self)
        if page.filterMenu then page.filterMenu:Hide() end
        self:Layout()
        page.statBtn:SetSelected(true)
    end)
    menu:SetScript("OnHide", function()
        page.statBtn:SetSelected((TRM:GearSettings().stat or "any") ~= "any")
    end)
    page.statMenu = menu
end

-------------------------------------------------------------------------------
-- the header (every view) and the item list view
-------------------------------------------------------------------------------
local function BuildGear(page)
    -- the header: title, your Spirit and regen as its dim line (the score
    -- formula on hover), the view switch as its action
    page.head = Skin.PageHeader(page, "Gear finder", "Achar equipamento")
    page.view = Skin.Segmented(page.head, {
        { "list", L2("Item list", "Lista de itens"), L2("Slots, filters and the item list", "Espaços, filtros e a lista de itens") },
        { "tiers", L2("Tier 0 / 0.5", "Tier 0 / 0.5"), L2("The warrior dungeon sets: Tier 0 (Valor) and Tier 0.5 (Heroism, Tank and Damage), with the Tier 0.5 quest chain",
            "Os conjuntos de masmorra do guerreiro: Tier 0 (Valor) e Tier 0.5 (Heroism, Tanque e Dano), com a corrente de missões do Tier 0.5") },
        { "guide", L2("Pre-BiS", "Pré-BiS"), L2("The Protection Warrior pre-raid list: every slot's options, ranked, and what you already have",
            "A lista pré-raide de Guerreiro Proteção: as opções de cada espaço, classificadas, e o que você já tem") },
    }, 100, function(key)
        gearView = key
        TRM:RefreshGearTab()
    end)
    page.head:AddAction(page.view, 60)
    page.head.subHover:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
        GameTooltip:SetText(page.head.sub:GetText() or "", 1, 1, 1, 1, true)
        if page.formula then GameTooltip:AddLine(page.formula, 0.86, 0.79, 0.63, true) end
        GameTooltip:Show()
    end)

    local lv = CreateFrame("Frame", nil, page)
    lv:SetAllPoints()
    page.listView = lv

    -- two columns under the header: the slots (232) and the rest
    local pageCols = Skin.Columns(lv, { SLOT_COL_W, "*", gap = Skin.GAP })
    local left = CreateFrame("Frame", nil, lv)
    pageCols:Place(left, 1, CONTENT_TOP, 0)
    local rc = CreateFrame("Frame", nil, lv)
    pageCols:Place(rc, 2, CONTENT_TOP, 0)       -- y 0 of rc is the page's -36
    page.rightCol = rc

    -- the list row's right-hand columns, from Skin.Columns on the row's width
    -- (the offsets from the row's right edge do not depend on the page's width)
    local rowCols = Skin.Columns(nil, { "*", C_LVL_W, C_SRC_W, C_SCORE_W, gap = Skin.GAP })
    rowCols:Layout(PAGE_W - SLOT_COL_W - Skin.GAP)
    local SCORE_R = ROW_PAD + rowCols:R(4)      -- 9
    local SRC_R = ROW_PAD + rowCols:R(3)        -- 65
    local LVL_R = ROW_PAD + rowCols:R(2)        -- 221
    local TEXT_R = ROW_PAD + rowCols:R(1)       -- 265: the item column ends here

    -- left column: the slots in three groups, a caption over each
    page.slots, page.slotCaps = {}, {}
    -- a click selects the slot for the list on the right (this session only)
    local function OnSlotRowClick(row)
        selectedSlot = row.slotIndex
        local list = page.items
        if list then list.offset = 0 end
        TRM:RefreshGearTab()
    end
    local y, gi = 0, 0
    for i in ipairs(TRM.Slots) do
        local g = SLOT_GROUPS[gi + 1]
        if g and g.first == i then
            gi = gi + 1
            if gi > 1 then y = y - Skin.GAP_S end       -- 8 px between groups (the row's 4 + 4)
            local cap = Skin.RoleText(left, "label")
            cap:SetPoint("TOPLEFT", left, "TOPLEFT", 0, y)
            cap:SetWidth(SLOT_COL_W)
            cap:SetWordWrap(false)
            cap.group = g
            page.slotCaps[gi] = cap
            y = y - Skin.LINE_H
        end
        local r = Skin.BarRow(left, Skin.ROW_S)
        r.slotIndex = i
        r:SetScript("OnClick", OnSlotRowClick)
        r:SetWidth(SLOT_W)
        r:SetPoint("TOPLEFT", left, "TOPLEFT", SLOT_X, y)
        local pic = r:CreateTexture(nil, "ARTWORK")
        pic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        pic:SetPoint("RIGHT", r, "LEFT", -4, 0)
        pic:SetSize(20, 20)
        r.icon = pic
        page.slots[i] = r
        y = y - ROW_PITCH
    end

    -- toolbar 1: Sort [Stat] [BoE first] ...  [Regen|Spirit + Tank|Tank] [Filters]
    -- (2.5.7) Score and Level sort from their column headers; the sorts with
    -- no column stay here. (2.8.0) The Stat sort's label is the stat it uses.
    local tbSort = Skin.Toolbar(rc, 0)
    tbSort:Label("Sort", "Ordenar")
    page.sortBtns = {}
    for _, def in ipairs(TRM.GEAR_SORTS) do
        if not HEADER_SORTS[def[1]] then
            local isStat = def[1] == "stat"
            local b = Skin.Button(tbSort, def[2], 52, Skin.ROW, function()
                local g = TRM:GearSettings()
                g.sort, g.sortDesc = def[1], nil
                page.items.offset = 0
                TRM:RefreshGearTab()
            end, isStat and L2("Most of this stat first: the Stat filter's stat, else Spirit (Stamina in the Tank score). The column headers sort too: click Item, Lvl, Source or Score.",
                "Mais deste atributo primeiro: o do filtro Atributo, senão Espírito (Vigor na pontuação de Tanque). Os títulos das colunas também ordenam: clique em Item, Nív, Fonte ou Pontos.")
                or L2("Bind on equip items first (you can buy them), then by score.",
                    "Itens vinculados ao equipar primeiro (dá para comprar), depois pela pontuação."))
            b.key = def[1]
            page.sortBtns[#page.sortBtns + 1] = b
            tbSort:Add(b, { min = isStat and 64 or 52 })
        end
    end
    page.filterBtn = Skin.Button(tbSort, L2("Filters", "Filtros"), FILTER_W, Skin.ROW, function()
        page.filterMenu:SetShown(not page.filterMenu:IsShown())
    end, L2("Level window, HP5 gear, hidden items, armor and weapon types",
        "Faixa de nível, equipamento HP5, itens escondidos, tipos de armadura e de arma"))
    tbSort:AddRight(page.filterBtn, { min = FILTER_W })

    -- toolbar 2: From ...   ((1.9.9) where the items come from)
    local tbFrom = Skin.Toolbar(rc, tbSort)
    tbFrom:Label("From", "Fonte")
    page.fromBtns = {}
    for _, d in ipairs(TRM.GEAR_FROM) do
        local b = Skin.Button(tbFrom, L2(d[2], d[3]), 48, Skin.ROW, function()
            TRM:GearSettings().from = d[1]
            TRM:RefreshGearTab()
        end, L2(d[4], d[5]))
        b.key = d[1]
        page.fromBtns[#page.fromBtns + 1] = b
        tbFrom:Add(b, { min = 48 })
    end
    -- (2.8.0) the Stat filter on the right of From: fixed at its widest label
    -- (set in the refresh), so "Stat: Any" and "Stat: Defense" take the same room
    page.statBtn = Skin.Button(tbFrom, L2("Stat: Any", "Atributo: Qualquer"), STAT_W, Skin.ROW, function()
        page.statMenu:SetShown(not page.statMenu:IsShown())
    end, L2("List only items with one stat (Defense, Block, Spirit...). The Stat sort orders by it.",
        "Listar só os itens com um atributo (Defesa, Bloqueio, Espírito...). A ordem Atributo segue ele."))
    tbFrom:AddRight(page.statBtn, { fixed = true, min = STAT_W })
    page.tbFrom = tbFrom

    -- (2.5.7) the score switch beside Filters: the From buttons have the row to
    -- themselves. (2.8.0) Three scores (root Gear.lua's TRM.SCORE_MODES), used by
    -- every list, target and upgrade.
    local modeDefs = {}
    for _, d in ipairs(TRM.SCORE_MODES) do
        modeDefs[#modeDefs + 1] = { d[1], L2(d[2], d[3]), L2(d[4], d[5]) }
    end
    page.scoreSeg = Skin.Segmented(tbSort, modeDefs, 44, function(key)
        if key ~= TRM:ScoreMode() then
            page.items.offset = 0
            TRM:SetScoreMode(key)
        end
    end)
    tbSort:AddRight(page.scoreSeg, { min = 44 })

    BuildFilterMenu(page, lv)
    BuildStatMenu(page, lv)

    -- the slot's heading (a third toolbar row): its name, the item count, the
    -- rows shown, Best for level
    local tbSlot = Skin.Toolbar(rc, tbFrom)
    local function FollowBest()
        local targets = TRM:GearSettings().targets
        targets[TRM.Slots[selectedSlot].key] = nil
        TRM:RefreshGearTab()
    end
    page.autoBtn = Skin.Button(tbSlot, L2("Best for level", "Melhor para o nível"), SIDE_W, Skin.ROW, FollowBest, L2("Forget your choice for this slot and follow the best item for your level", "Esquece a sua escolha neste espaço e segue o melhor item para o seu nível"))
    tbSlot:AddRight(page.autoBtn, { min = SIDE_W })
    page.slotTitle = Skin.RoleText(rc, "section")
    page.slotTitle:SetPoint("LEFT", tbSlot, "LEFT", 0, 0)
    page.slotTitle:SetWordWrap(false)
    page.slotInfo = Skin.RoleText(rc, "hint")
    page.slotInfo:SetPoint("LEFT", page.slotTitle, "RIGHT", Skin.GAP_L, 0)
    page.slotInfo:SetWordWrap(false)
    Skin.HoverText(page.slotInfo)

    -- (2.5.7) sort headers, on the rows' own right-hand offsets: 16 high, around
    -- the 12 px label band 4 under the heading (y -84 .. -100; the list at -102)
    local COLS_Y = tbSlot.top - Skin.ROW - Skin.GAP_S           -- -86: the labels' top
    local LIST_TOP = COLS_Y - 12 - Skin.GAP_S                   -- -102
    local HEAD_Y = COLS_Y + 2                                   -- -84: the 16 px header's top
    local function OnSort(key, desc)
        local g = TRM:GearSettings()
        if key == nil then key, desc = "score", true end         -- right-click: the default order
        g.sort, g.sortDesc = key, desc
        page.items.offset = 0
        TRM:RefreshGearTab()
    end
    local function ColHead(en, pt, key, justify, rightX, w, tipEN, tipPT)
        local h = Skin.SortHeader(rc, en, pt, key, OnSort, { justify = justify, desc = HEADER_SORTS[key].desc,
            kind = HEADER_SORTS[key].desc and "number" or "text", tipEN = tipEN, tipPT = tipPT })
        h:SetWidth(w)
        h:SetPoint("TOPRIGHT", rc, "TOPRIGHT", -(LIST_ROW_R + rightX), HEAD_Y)
        return h
    end
    page.colItem = Skin.SortHeader(rc, "Item", "Item", "name", OnSort, { justify = "LEFT", kind = "text" })
    page.colItem:SetPoint("TOPLEFT", rc, "TOPLEFT", C_TEXT_X, HEAD_Y)
    page.colItem:SetPoint("TOPRIGHT", rc, "TOPRIGHT", -(LIST_ROW_R + TEXT_R), HEAD_Y)
    page.colLvl = ColHead("Lvl", "Nív", "level", "CENTER", LVL_R, C_LVL_W,
        "The level you can wear it at (~ = estimated from the item level).", "O nível em que dá para usar (~ = estimado pelo nível do item).")
    page.colSrc = ColHead("Source", "Fonte", "source", "LEFT", SRC_R, C_SRC_W,
        "Where it comes from: the kind (Quest, Drop...), then the place.", "De onde vem: o tipo (Missão, Drop...), depois o lugar.")
    page.colScore = ColHead("Score", "Pontos", "score", "RIGHT", SCORE_R, C_SCORE_W,
        "The score by your weights, and the gain over what you wear here.", "A pontuação pelos seus pesos, e o ganho sobre o que você usa aqui.")
    page.colHeads = { page.colItem, page.colLvl, page.colSrc, page.colScore }

    local function ItemRowEnter(row)
        if row.item then ExplainItem(row, row.item) end
    end
    -- Click: the slot's target (a second click lets it go). Right-click: hide
    -- or unhide, and it stops being the target either way. Shift / Ctrl first.
    local function ItemRowClick(row, button)
        local it = row.item
        if not it or ModifierClick(it) then return end
        local gs = TRM:GearSettings()
        local slotKey = TRM.Slots[selectedSlot].key
        local wasTarget = page.targetId == it.id
        local hideToggle = button == "RightButton"
        if hideToggle then gs.hidden[it.id] = (not gs.hidden[it.id]) or nil end
        if wasTarget then
            gs.targets[slotKey] = nil
        elseif not hideToggle then
            gs.targets[slotKey] = it.id
        end
        TRM:RefreshGearTab()
        -- the hint under the cursor follows the new state
        if row:IsMouseOver() then ItemRowEnter(row) end
    end
    page.items = Skin.List(rc, ROW_H, 8, function(parent)
        local r = Skin.ItemRow(parent, ROW_H)
        -- (1.8.6) right-click here hides the item; the star stays on its own button
        r.noRightStar = true
        r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        -- the four columns: item (name over tags and stats), level, source, score
        r.right:ClearAllPoints()
        r.right:SetPoint("TOPRIGHT", r, "TOPRIGHT", -SCORE_R, -5)
        r.right:SetWidth(C_SCORE_W)
        r.right:SetWordWrap(false)
        r.right2:ClearAllPoints()
        r.right2:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -SCORE_R, 6)
        r.right2:SetWidth(C_SCORE_W)
        r.right2:SetWordWrap(false)
        r.src1 = Skin.Text(r.fg, "GameFontHighlightSmall")
        r.src1:SetPoint("TOPRIGHT", r, "TOPRIGHT", -SRC_R, -6)
        r.src1:SetWidth(C_SRC_W)
        r.src1:SetWordWrap(false)
        r.src1:SetTextColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3])
        r.src2 = Skin.Text(r.fg, "GameFontHighlightSmall")
        r.src2:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -SRC_R, 6)
        r.src2:SetWidth(C_SRC_W)
        r.src2:SetWordWrap(false)
        r.src2:SetTextColor(Skin.BEIGE_DIM[1], Skin.BEIGE_DIM[2], Skin.BEIGE_DIM[3])
        r.lvl = Skin.Text(r.fg, "GameFontHighlight", nil, "CENTER")
        r.lvl:SetPoint("RIGHT", r, "RIGHT", -LVL_R, 0)
        r.lvl:SetWidth(C_LVL_W)
        r.lvl:SetWordWrap(false)
        r.left:ClearAllPoints()
        r.left:SetPoint("TOPLEFT", r, "TOPLEFT", C_TEXT_X, -5)
        r.left:SetPoint("RIGHT", r, "RIGHT", -TEXT_R, 0)
        r.sub:ClearAllPoints()
        r.sub:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", C_TEXT_X, 6)
        r.sub:SetPoint("RIGHT", r, "RIGHT", -TEXT_R, 0)
        r:SetScript("OnClick", ItemRowClick)
        r:SetScript("OnEnter", ItemRowEnter)
        r:SetScript("OnLeave", GameTooltip_Hide)
        return r
    end, function(r, item)
        r.item = item
        r:SetStar(item.id)
        local myLevel = UnitLevel("player") or 1
        local isTarget = page.targetId == item.id
        -- the bar: score against the best of the list; its colour says what the row is
        r.bar:SetStatusBarColor(ItemBarTint(item, isTarget, myLevel))
        r.bar:SetValue((item.score or 0) / (page.maxScore or 1))
        local qr, qg, qb, code = QualityColour(item.quality or 1, 1, 1, 1)
        r.iconBorder:SetVertexColor(qr, qg, qb, 1)
        r.icon:SetDesaturated(item.hidden and true or false)
        r.icon:SetTexture(item.icon or QUESTION_ICON)
        local nameHex = item.hidden and "ff777777" or code or "ffffffff"
        -- line 1: a tick on the slot's target, then the name in its colour
        r.left:SetText((isTarget and "|TInterface\\RaidFrame\\ReadyCheck-Ready:14|t " or "")
            .. "|c" .. nameHex .. (item.name or "?") .. "|r")
        -- line 2: tags (Tier 0 / 0.5 set, (2.4.4) pre-BiS rank), then the stats
        local bits = {}
        local tierTag = TRM.Tiers and TRM.Tiers:TagText(item.id)
        if tierTag then bits[#bits + 1] = tierTag end
        local guideTag = GuideTagText(item.id)
        if guideTag then bits[#bits + 1] = guideTag end
        if (item.dps or 0) > 0 then bits[#bits + 1] = string.format("%.1f dps", item.dps) end
        -- (2.8.0) by the score in use; the Stat filter's stat first, in gold
        RowStatBits(bits, item, page.scoreMode or "regen", page.statKey)
        if item.armorType == "Mail" then
            bits[#bits + 1] = L2("Mail", "Malha")
        elseif item.armorType == "Leather" then
            bits[#bits + 1] = L2("Leather", "Couro")
        end
        if item.hidden then bits[#bits + 1] = L2("hidden", "escondido") end
        r.sub:SetText(table.concat(bits, "  "))
        -- level column: "~" when estimated; light red when above you
        r.lvl:SetText((item.estimated and "~" or "") .. tostring(item.level or 0))
        if (item.level or 0) > myLevel then
            r.lvl:SetTextColor(1, 0.48, 0.42)
        else
            r.lvl:SetTextColor(1, 1, 1)
        end
        -- source column: the kind over the place
        local kindText, placeText = SourceTexts(item)
        r.src1:SetText(kindText)
        r.src2:SetText(placeText)
        -- score column: the score over the gain on what you wear in this slot
        r.right:SetText(string.format("|cffffd100%.0f|r", item.score or 0))
        local gain = (item.score or 0) - (page.wornScore or 0)
        if gain > 0.5 then
            r.right2:SetText(string.format("|cff6fdc8c+%.0f|r", gain))
        elseif gain < -0.5 then
            r.right2:SetText(string.format("|cffa09c92%.0f|r", gain))
        else
            r.right2:SetText("|cffa09c92=|r")
        end
    end)
    page.items:SetPoint("TOPLEFT", rc, "TOPLEFT", 0, LIST_TOP)
    page.items:SetPoint("BOTTOMRIGHT", rc, "BOTTOMRIGHT", 0, LIST_BOTTOM)
    -- the list's "1-8 of 34" goes up into the slot's heading, left of Best for level
    page.items.footer:ClearAllPoints()
    page.items.footer:SetPoint("RIGHT", page.autoBtn, "LEFT", -Skin.GAP, 0)
    page.slotInfo:SetPoint("RIGHT", page.items.footer, "LEFT", -Skin.GAP, 0)

    -- the foot: the click hint once, the slot's Tier 0 / 0.5 pieces, then the notes
    page.hint = Skin.HintLine(rc, "Click: set as the slot's target  -  Shift-click: link  -  Ctrl-click: try on  -  Right-click: hide",
        "Clique: definir como alvo do espaço  -  Shift + clique: link  -  Ctrl + clique: provar  -  Botão direito: esconder")
    page.hint:SetPoint("TOPLEFT", page.items, "BOTTOMLEFT", 0, -Skin.GAP_S)
    page.hint:SetPoint("RIGHT", rc, "RIGHT", 0, 0)
    page.hint:SetHeight(HINT_H)
    -- (2.8.0) with a filter on, the hint line says which and this button resets
    -- them: 18 high, centred on the 14 px line (2 px into the air on each side)
    page.resetBtn = Skin.Button(rc, L2("Reset filters", "Limpar filtros"), 80, 18, function()
        TRM:ResetGearFilters()
        page.items.offset = 0
        TRM:RefreshGearTab()
    end, L2("Every filter back to its default: Stat: Any, Level: All, HP5 gear on, hidden items out, From: All (armor types stay as they are)",
        "Todos os filtros de volta ao padrão: Atributo: Qualquer, Nível: Todos, equipamento HP5 ligado, itens escondidos fora, Fonte: Todos (os tipos de armadura ficam como estão)"))
    page.resetBtn:SetHeight(18)
    page.resetBtn:SetPoint("TOPRIGHT", page.items, "BOTTOMRIGHT", 0, -(Skin.GAP_S - 2))
    page.resetBtn:Hide()
    local strip = CreateFrame("Frame", nil, rc)
    strip:SetHeight(STRIP_H)
    strip:SetPoint("TOPLEFT", page.hint, "BOTTOMLEFT", 0, -Skin.GAP_S)
    strip:SetPoint("RIGHT", rc, "RIGHT", 0, 0)
    strip.label = Skin.RoleText(strip, "label")
    strip.label:SetPoint("LEFT", 0, 0)
    strip.label:SetSize(LABEL_W, STRIP_H)
    strip.label:SetJustifyV("MIDDLE")
    strip.label:SetWordWrap(false)
    strip.chips = {}
    for i = 1, 3 do strip.chips[i] = MakeChip(strip) end
    strip:Hide()
    page.tierStrip = strip

    page.notes = Skin.RoleText(rc, "small")
    page.notes:SetPoint("RIGHT", rc, "RIGHT", 0, 0)
    page.notes:SetJustifyV("TOP")
    page.notes:SetHeight(NOTES_H)
    page.notes:SetSpacing(4)
    -- (2.3.1) one line each, never wrapped (the last one was lost); the mouse-over has the full text
    page.notes:SetWordWrap(false)
    Skin.HoverText(page.notes)

    -- (2.3.1) the list is empty (strict filters): say so, and (2.4.4) one click to loosen them
    -- ((2.8.0) the same reset as the foot's button: Stat and Level too)
    page.empty = Skin.EmptyState(page.items, "", "", {
        { "Loosen the filters", "Afrouxar os filtros", function()
            TRM:ResetGearFilters()
            page.items.offset = 0
            TRM:RefreshGearTab()
        end, "Stat: Any, Level: All, HP5 gear on, hidden items out, From: All (armor types stay as they are)",
            "Atributo: Qualquer, Nível: Todos, equipamento HP5 ligado, itens escondidos fora, Fonte: Todos (os tipos de armadura ficam como estão)" },
    })
    page.empty:Hide()

    BuildTierView(page)
    BuildGuideView(page)
end

-- (1.8.6) The score formula from the weights really in use, so a change in
-- Options or /trm weight shows here; "your weights" when any differs.
-- (1.9.9) The score's name, for labels. (2.8.0) Three: Regen, Spirit + Tank, Tank.
local SCORE_NAMES = {
    regen = { "Regen score", "Pontuação de regen" },
    hybrid = { "Spirit + Tank score", "Pontuação Espírito + Tanque" },
    tank = { "Tank score", "Pontuação de tanque" },
}
function TRM:ScoreName()
    local n = SCORE_NAMES[self:ScoreMode()] or SCORE_NAMES.regen
    return L2(n[1], n[2])
end

function TRM:ScoreFormulaText()
    local w = self:Weights()
    local pt = TRM.db and TRM.db.lang == "pt"
    local function N(v)
        local s = string.format("%.2f", v):gsub("0+$", ""):gsub("%.$", "")
        return pt and s:gsub("%.", ",") or s
    end
    local function Term(v, en, ptName)
        if (v or 0) <= 0 then return nil end
        local name = pt and ptName or en
        return v == 1 and name or (N(v) .. "x " .. name)
    end
    -- (2.8.0) the Tank score is the same sum with Spirit and HP5 left out
    local mode = self:ScoreMode()
    local plain = mode == "tank"
    local tw = mode ~= "regen" and self:TankWeights()
    if tw then
        local parts = {}
        for _, s in ipairs({
            { "spi", "Spirit", "Espírito" }, { "hp5", "HP5", "HP5" }, { "sta", "Sta", "Vigor" }, { "armor", "Armor", "Armadura" },
            { "def", "Def", "Defesa" }, { "agi", "Agi", "Agilidade" }, { "str", "Str", "Força" },
        }) do
            if not (plain and (s[1] == "spi" or s[1] == "hp5")) then
                parts[#parts + 1] = Term(tw[s[1]], s[2], s[3])
            end
        end
        if (tw.dodgePct or 0) + (tw.parryPct or 0) + (tw.blockPct or 0) + (tw.blockValue or 0) > 0 then
            parts[#parts + 1] = L2("dodge/parry/block", "esquiva/aparar/bloqueio")
        end
        local text = self:ScoreName() .. " = " .. table.concat(parts, " + ")
        if (w.dps or 0) > 0 then
            text = text .. L2(", weapons + ", ", armas + ") .. N(w.dps) .. "x DPS"
        end
        if plain then text = text .. L2(" (Spirit and HP5 not counted)", " (Espírito e HP5 fora da conta)") end
        return text .. L2(" (Options -> Tank weights)", " (Opções -> Pesos de tanque)")
    end
    local parts = {}
    for _, t in ipairs({
        { w.spi, "Spirit", "Espírito" }, { w.hp5, "HP5", "HP5" }, { w.sta, "Sta", "Vigor" },
        { w.str, "Str", "Força" }, { w.agi, "Agi", "Agilidade" }, { w.def, "Def", "Defesa" },
    }) do
        parts[#parts + 1] = Term(t[1], t[2], t[3])
    end
    if (w.hit or 0) > 0 or (w.crit or 0) > 0 or (w.hitPct or 0) > 0 or (w.critPct or 0) > 0 then
        parts[#parts + 1] = L2("hit/crit", "acerto/crítico")
    end
    local text = L2("Score = ", "Pontuação = ") .. table.concat(parts, " + ")
    if (w.dps or 0) > 0 then
        text = text .. L2(", weapons + ", ", armas + ") .. N(w.dps) .. "x DPS"
    end
    local custom = false
    for k, v in pairs(self.db.weights or {}) do
        if TRM.DEFAULT_WEIGHTS[k] and v ~= TRM.DEFAULT_WEIGHTS[k] then custom = true end
    end
    return text .. (custom and L2("  |cffffd100(your weights)|r", "  |cffffd100(seus pesos)|r") or "") .. " (/trm weight)"
end

function TRM:RefreshGearTab()
    local page = pages.gear
    -- (2.5.7) only a built page on screen: IsShown stayed true with the window
    -- closed, so the scan rebuilt the whole list every 2 s for nobody (and an
    -- unbuilt page has nothing to fill). Opening the tab refreshes it.
    if not page or not page:IsVisible() or not (BK.IsBuilt and BK.IsBuilt("gear")) then
        return
    end
    self:Safe("Gear finder tab", TRM.RefreshGearTabUnsafe, self)
end

-- (2.4.0) Gear finder opened on its "Tier 0 / 0.5" view (BiS Set's set progress line)
function BK.ShowGearTiers()
    gearView = "tiers"
    TRM:OpenBook("gear", true)
end

-- Weapon rows share inventory slots 16 and 17: a worn weapon's picture shows
-- only on the rows of its kind (equip locations are game facts). A row with
-- nothing of its kind shows the best item, else a stand-in, greyed.
local ROW_WEAPON_KINDS = {
    OneHand = { INVTYPE_WEAPON = true, INVTYPE_WEAPONMAINHAND = true },
    TwoHand = { INVTYPE_2HWEAPON = true },
    SecondaryHand = { INVTYPE_WEAPON = true, INVTYPE_WEAPONOFFHAND = true },
    Shield = { INVTYPE_SHIELD = true },
}
local ROW_STAND_IN = {
    OneHand = "Interface\\Icons\\INV_Sword_04", TwoHand = "Interface\\Icons\\INV_Sword_39",
    SecondaryHand = "Interface\\Icons\\INV_Sword_05", Shield = "Interface\\Icons\\INV_Shield_06",
}
local EMPTY_SLOT_ICON = "Interface\\PaperDoll\\UI-Backpack-EmptySlot"
local NOTHING_WORN = { spi = 0, score = 0 }

-- the equip location of what is worn in an inventory slot; nil when unknown
local function WornEquipLoc(inv)
    local link = GetInventoryItemLink("player", inv)
    local lookup = GetItemInfoInstant or (C_Item and C_Item.GetItemInfoInstant)
    if not (link and lookup) then return nil end
    local ok, _, _, _, loc = pcall(lookup, link)
    if ok and type(loc) == "string" then return loc end
    return nil
end

-- a slot row's picture, and whether it is the worn item's own
local function SlotRowIcon(slot, best)
    local tex = slot.inv and GetInventoryItemTexture("player", slot.inv)
    local kinds = ROW_WEAPON_KINDS[slot.key]
    if tex and kinds then
        local loc = WornEquipLoc(slot.inv)
        if loc and not kinds[loc] then tex = nil end      -- another kind of weapon
    end
    if tex then return tex, true end
    return (best and best.icon) or ROW_STAND_IN[slot.key] or EMPTY_SLOT_ICON, false
end

-- the selected slot's tier pieces under the list (hidden for slots with none);
-- the notes start under them, or in their place under the click hint
local function RefreshTierStrip(page, slot)
    local strip = page.tierStrip
    local pieces = TRM.Tiers and TRM.Tiers:ForSlot(slot.key)
    page.notes:ClearAllPoints()
    page.notes:SetPoint("RIGHT", page.rightCol, "RIGHT", 0, 0)
    if not pieces then
        strip:Hide()
        page.notes:SetPoint("TOPLEFT", page.hint, "BOTTOMLEFT", 0, -Skin.GAP_S)
        return
    end
    strip.label:SetText(L2("Tier:", "Tier:"))
    local w = strip:GetWidth() or 0
    if w < 200 then w = PAGE_W - SLOT_COL_W - Skin.GAP end
    local chipW = math.floor((w - LABEL_W - Skin.GAP_S) / 3) - Skin.GAP_S
    local prev = strip.label
    for i, c in ipairs(strip.chips) do
        local p = pieces[i]
        c:ClearAllPoints()
        c:SetPoint("LEFT", prev, "RIGHT", Skin.GAP_S, 0)
        c:SetWidth(chipW)
        FillChip(c, p.id)
        prev = c
    end
    strip:Show()
    page.notes:SetPoint("TOPLEFT", strip, "BOTTOMLEFT", 0, -Skin.GAP_S)
end

-- What is still on its way: the game-data read, else item names in flight.
local function LoadingPrefix(namesWaiting)
    local scan = TRM.Scanner
    if scan and scan.Progress then
        local ok, pct, found, done = pcall(scan.Progress, scan)
        if ok and done == false then
            return string.format(L2("|cffffd100Reading game data: %d%% (%d items so far)|r   ",
                "|cffffd100Lendo os dados do jogo: %d%% (%d itens até agora)|r   "), pct or 0, found or 0)
        end
    end
    if (namesWaiting or 0) > 0 then
        return string.format(L2("|cffffd100waiting for %d item names...|r   ", "|cffffd100aguardando %d nomes de itens...|r   "), namesWaiting)
    end
    return ""
end

-- The Gear finder's repaint, with no guard: the window calls it for the open
-- tab; scans and events go through RefreshGearTab, which checks first.
function TRM:RefreshGearTabUnsafe()
    local page = pages.gear
    if not (page and page.head) then return end
    local g = self:GearSettings()
    local level = UnitLevel("player") or 1
    local _, namesWaiting = self:BuildGearIndex()
    local equipped, gearSpirit = self:EquippedSpirit()
    equipped = equipped or {}
    local spirit = self:GetSpirit() or 0
    local m = self:Current() or {}

    -- header: one dim line (what is loading, your Spirit, regen, the score's name);
    -- the score formula on hover
    -- ((2.8.0) in the Tank score: your tank stats from the character sheet instead)
    local mode = self:ScoreMode()
    page.scoreMode = mode
    page.head:SetTitle("Gear finder", "Achar equipamento")
    local tankLine = mode == "tank" and self:TankStatsText() or ""
    if tankLine ~= "" then
        page.head:SetSubtitle(LoadingPrefix(namesWaiting) .. tankLine .. "   ·   |cffa09c92" .. self:ScoreName() .. "|r")
    else
        page.head:SetSubtitle(LoadingPrefix(namesWaiting) .. string.format(
            L2("Gear Spirit |cff3fe08a%d|r   ·   Spirit in total |cffffffff%d|r   ·   In-combat regen |cffffffff%s|r / min   ·   |cffa09c92%s|r",
                "Espírito do equipamento |cff3fe08a%d|r   ·   Espírito total |cffffffff%d|r   ·   Regen em combate |cffffffff%s|r / min   ·   |cffa09c92%s|r"),
            gearSpirit or 0, spirit, TRM.FormatNumber(m.combatPerMin or 0), self:ScoreName()))
    end
    page.formula = self:ScoreFormulaText()

    -- (2.4.0) the views; (2.4.4) three of them
    page.view:Select(gearView)
    page.listView:SetShown(gearView == "list")
    page.tierView:SetShown(gearView == "tiers")
    page.guideView:SetShown(gearView == "guide")
    if gearView == "tiers" then
        RefreshTierView(page)
        return
    elseif gearView == "guide" then
        RefreshGuideView(page)
        return
    end

    -- (2.5.7) the sort: a column header (arrow) or a toolbar button (Stat, BoE first)
    local sortKey = g.sort or "score"
    local sortDesc = g.sortDesc
    if sortDesc == nil then
        if HEADER_SORTS[sortKey] then sortDesc = HEADER_SORTS[sortKey].desc else sortDesc = true end
    end
    local statKey = g.stat or "any"
    page.statKey = statKey
    for _, b in ipairs(page.sortBtns) do
        b:SetSelected(b.key == sortKey)
        -- (2.8.0) the Stat sort reads as the stat it uses
        if b.key == "stat" then b:SetText(StatName(self:SortStat())) end
    end
    Skin.SetSortState(page.colHeads, HEADER_SORTS[sortKey] and sortKey or nil, sortDesc)
    for _, b in ipairs(page.fromBtns) do b:SetSelected(b.key == (g.from or "all")) end
    page.scoreSeg:Select(mode)
    -- the Filters button counts the switches inside its menu away from their default
    local n = ((g.levelMode or "all") ~= "all" and 1 or 0) + (g.hp5 and 0 or 1) + (g.showHidden and 1 or 0)
    page.filterBtn:SetText(n > 0 and string.format(L2("Filters (%d)", "Filtros (%d)"), n) or L2("Filters", "Filtros"))
    if page.filterMenu:IsShown() then page.filterMenu:Layout() end
    -- (2.8.0) the Stat filter button: as wide as its widest label (once per language)
    local lang = (TRM.db and TRM.db.lang) or "en"
    if page.statBtnLang ~= lang then
        page.statBtnLang = lang
        local widest = STAT_W
        for _, d in ipairs(TRM.GEAR_STATS) do
            page.statBtn:SetText(L2("Stat: ", "Atributo: ") .. (d[1] == "any" and L2("Any", "Qualquer") or L2(d[2], d[3])))
            widest = math.max(widest, math.ceil(Skin.TextWidth(page.statBtn.text)) + 18)
        end
        page.statBtn:SetWidth(widest)
        page.tbFrom:Layout()
    end
    page.statBtn:SetText(L2("Stat: ", "Atributo: ") .. (statKey == "any" and L2("Any", "Qualquer") or StatName(statKey)))
    page.statBtn:SetSelected(statKey ~= "any" or page.statMenu:IsShown())
    if page.statMenu:IsShown() then page.statMenu:Layout() end
    for gi, cap in ipairs(page.slotCaps) do
        cap:SetText(L2(SLOT_GROUPS[gi].en, SLOT_GROUPS[gi].pt))
    end

    -- the slot column: each bar is what you wear against the best for your level
    -- (gold = the slot you look at, wine = an upgrade is waiting, green = fine)
    local TICK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:11|t"
    for i, slot in ipairs(TRM.Slots) do
        local row = page.slots[i]
        local wornScore = (equipped[slot.key] or NOTHING_WORN).score or 0
        local top = self:BestForSlot(slot, level, true)
        local topScore = top and top.score or 0
        local behind = topScore > wornScore + 0.5
        local fill
        if topScore > 0 then
            fill = math.min(1, wornScore / topScore)
        else
            fill = wornScore > 0 and 1 or 0
        end
        row.bar:SetValue(fill)
        if i == selectedSlot then
            row.bar:SetStatusBarColor(0.95, 0.75, 0.2, 0.55)
        elseif behind then
            row.bar:SetStatusBarColor(0.55, 0.09, 0.12, 0.75)
        else
            row.bar:SetStatusBarColor(Skin.ACCENT[1], Skin.ACCENT[2], Skin.ACCENT[3], 0.45)
        end
        local label = TRM.Translate(slot.label)
        if g.targets[slot.key] then label = label .. " " .. TICK end      -- your own choice here
        row.left:SetText(label)
        local pic, own = SlotRowIcon(slot, top)
        row.icon:SetTexture(pic)
        row.icon:SetDesaturated(not own)
        local gainText = behind and string.format("  |cffffd100(+%.0f)|r", topScore - wornScore) or ""
        row.right:SetText(string.format("%.0f / %.0f", wornScore, topScore) .. gainText)
    end

    local slot = TRM.Slots[selectedSlot]
    local best, nextUp, manual = self:BestForSlot(slot, level, true)
    page.targetId = best and best.id
    page.wornScore = (equipped[slot.key] or NOTHING_WORN).score or 0
    local list = self:GearList(slot, true)
    SortList(list, sortKey, sortDesc)
    page.maxScore = TopScore(list)
    -- the slot's heading and the column labels
    page.slotTitle:SetText(TRM.Translate(slot.label))
    page.slotInfo:SetText(string.format(L2("%d items  -  worn: %.0f  -  +N = gain over it", "%d itens  -  em uso: %.0f  -  +N = ganho sobre ele"),
        #list, page.wornScore))
    page.colItem:SetLabel("Item", "Item")
    page.colLvl:SetLabel("Lvl", "Nív")
    page.colSrc:SetLabel("Source", "Fonte")
    page.colScore:SetLabel("Score", "Pontos")
    page.items.items = list
    page.items:Refresh()
    -- (2.3.1)
    page.empty:Set("Nothing in this slot with the current filters.\nTry Stat: Any, Level: All or From: All, or add armor types under Filters.",
        "Nada neste espaço com os filtros atuais.\nTente Atributo: Qualquer, Nível: Todos ou Fonte: Todos, ou inclua tipos de armadura em Filtros.")
    page.empty:SetShown(#list == 0)
    page.autoBtn:SetSelected(not manual)
    RefreshTierStrip(page, slot)
    -- (2.8.0) the hint line: the filters that are on (and Reset), else the click hint
    local active = self:GearFilterCount() > 0 and ActiveFilterText(g) or ""
    page.hint:ClearAllPoints()
    page.hint:SetPoint("TOPLEFT", page.items, "BOTTOMLEFT", 0, -Skin.GAP_S)
    if active ~= "" then
        Skin.FitButton(page.resetBtn, 72)
        page.resetBtn:Show()
        page.hint:SetPoint("RIGHT", page.resetBtn, "LEFT", -Skin.GAP, 0)
        page.hint:SetText(active)
    else
        page.resetBtn:Hide()
        page.hint:SetPoint("RIGHT", page.rightCol, "RIGHT", 0, 0)
        page.hint:SetText(L2("Click: set as the slot's target  -  Shift-click: link  -  Ctrl-click: try on  -  Right-click: hide",
            "Clique: definir como alvo do espaço  -  Shift + clique: link  -  Ctrl + clique: provar  -  Botão direito: esconder"))
    end

    -- the notes under the list: one line each, never wrapped (full text on hover)
    local lines = {}
    local function Note(text) lines[#lines + 1] = text end
    local function Lvl(it) return (it.estimated and "~" or "") .. tostring(it.level or 0) end
    if best then
        local whereFrom = best.source and ("  |cffb4ab98" .. TRM.Translate(best.source) .. "|r") or ""
        -- (2.8.0) the stats the score in use leads with
        local statPart
        if mode == "tank" then
            statPart = string.format(L2("%d Stamina, %d Defense", "%d de Vigor, %d de Defesa"), best.sta or 0, best.def or 0)
        else
            statPart = string.format(L2("%d Spirit", "%d de Espírito"), best.spi or 0)
                .. ((best.hp5 or 0) > 0 and string.format(", %d HP5", best.hp5) or "")
        end
        Note(string.format(L2("|cff3fe08aAim for%s:|r %s (score %.0f, %s, level %s)%s",
                "|cff3fe08aMirar em%s:|r %s (pontuação %.0f, %s, nível %s)%s"),
            manual and L2(" (your choice)", " (sua escolha)") or "", best.name or "?", best.score or 0,
            statPart, Lvl(best), whereFrom))
    end
    if nextUp then
        Note(string.format(L2("|cffffd100Later:|r %s (score %.0f, level %s)", "|cffffd100Depois:|r %s (pontuação %.0f, nível %s)"),
            nextUp.name or "?", self:ItemScore(nextUp), Lvl(nextUp)))
    end
    local roll = SuffixRoll and SuffixRoll(slot.key, level)
    if roll then
        Note(string.format(L2("|cffffd100Spirit suffixes:|r %s, |cff3fe08a%s Spirit|r on this slot at your level",
                "|cffffd100Sufixos de Espírito:|r %s, |cff3fe08a%s de Espírito|r neste espaço no seu nível"),
            TRM.Translate(SUFFIX_NAMES or ""), roll))
    end
    local enchants = TRM.Guide and TRM.Guide.Enchants and TRM.Guide.Enchants[slot.key]
    if enchants and #enchants > 0 then
        local named = {}
        for _, e in ipairs(enchants) do named[#named + 1] = string.format("%s +%d", tostring(e[1]), e[2] or 0) end
        Note(L2("|cffb4ab98Spirit enchants:|r ", "|cffb4ab98Encantamentos de Espírito:|r ") .. table.concat(named, ", "))
    end
    page.notes:SetText(table.concat(lines, "\n"))
end

-- what the window and the other tabs call
BK.BuildGear = BuildGear
