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
--          0 .. -22     toolbar  Sort  [Spirit] [BoE first]     [Spirit + Tank] [Filters (n)]
--          -30 .. -52   toolbar  From  [6 buttons]              (nothing on the right)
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
--   to sort, again to turn it round); Spirit and BoE first have no column.
--          foot, from the page's foot: notes 64 (4 lines of 16), 4, the slot's tier
--          pieces 20 (only for slots that have some), 4, the click hint 14, 4 = 110
--   (before: the list started at y -152 and 8 rows fit too; a bigger page adds rows)
-- Tier view: hint line y -36 (16), the grid y -56 (24 + 3 x 72 + 4 = 244), the
--   chain 8 under it at y -308, up to 276 high (it needs ~225).
-- Pre-BiS view: the count line y -36 (16), the grid y -56: boxes 272 x 99 (3 x 5,
--   8 apart): 56 + 5 x 99 + 4 x 8 = 583.
-- The less-used switches (Hide above level, HP5 gear, Show hidden, armor
-- types, Types...) live in the Filters drop-down.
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
local SIDE_W = 124              -- the score switch and "Best for level"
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
-- high to low, words A to Z); "spirit" and "bind" stay toolbar buttons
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
-- sorted it for "spirit" and "bind"). Ties: score high to low, then level low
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

local function GearToggle(page, label, key, tip)
    local b = Skin.Button(page, label, 60, 20, function()
        local g = TRM:GearSettings()
        g[key] = not g[key]
        TRM.gearIndex = nil
        TRM:RefreshGearTab()
    end, tip)
    b.key = key
    return b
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

local function GearRowTooltip(self)
    local it = self.item
    if not it then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if it.static then
        -- the game doesn't know this item yet: show our stored tooltip
        local r, g, b = 0, 0.44, 0.87
        if TRM.API.GetItemQualityColor then r, g, b = TRM.API.GetItemQualityColor(it.quality or 3) end
        GameTooltip:AddLine(it.name, r, g, b)
        if it.bind == 1 then GameTooltip:AddLine(L2("Binds when picked up", "Vinculado quando coletado"), 1, 1, 1) end
        GameTooltip:AddDoubleLine(_G[it.known.loc or ""] or "", it.armorType or "", 1, 1, 1, 1, 1, 1)
        if it.armor > 0 then GameTooltip:AddLine(it.armor .. L2(" Armor", " de Armadura"), 1, 1, 1) end
        for _, st in ipairs({ { "str", L2("Strength", "de Força") }, { "agi", L2("Agility", "de Agilidade") }, { "sta", L2("Stamina", "de Vigor") }, { "spi", L2("Spirit", "de Espírito") } }) do
            if (it[st[1]] or 0) > 0 then GameTooltip:AddLine("+" .. it[st[1]] .. " " .. st[2], 1, 1, 1) end
        end
        if it.hitPct > 0 then GameTooltip:AddLine(string.format(L2("Equip: Improves your chance to hit by %s%%.", "Equipado: Aumenta em %s%% a sua chance de acerto."), it.hitPct), 0.12, 1, 0) end
        if it.hp5 > 0 then GameTooltip:AddLine(string.format(L2("Equip: Restores %s health per 5 sec.", "Equipado: Restaura %s de vida a cada 5 segundos."), it.hp5), 0.12, 1, 0) end
        if it.reqLevel > 0 then GameTooltip:AddLine(L2("Requires Level ", "Requer nível ") .. it.reqLevel, 1, 1, 1) end
        GameTooltip:AddLine(L2("(Your game hasn't been sent this item yet; stats from our item list.)",
            "(O seu jogo ainda não recebeu este item; atributos da nossa lista de itens.)"), 0.6, 0.6, 0.6, true)
    else
        GameTooltip:SetHyperlink("item:" .. it.id)
    end
    GameTooltip:AddLine(" ")
    if it.source then
        GameTooltip:AddDoubleLine(L2("Source", "Fonte"), TRM.Translate(it.source), 1, 0.82, 0, 1, 1, 1)
    end
    GameTooltip:AddDoubleLine(TRM:ScoreName(), string.format("%.1f", it.score or 0), 1, 0.82, 0, 1, 1, 1)
    local kind = TRM.SourceKind(it)
    for _, d in ipairs(TRM.GEAR_FROM) do
        if d[1] == kind then GameTooltip:AddDoubleLine(L2("Comes from", "Vem de"), L2(d[2], d[3]), 1, 0.82, 0, 1, 1, 1) end
    end
    local parts = {}
    if (it.dps or 0) > 0 then parts[#parts + 1] = string.format("%.1f DPS (x%.1f)", it.dps, TRM:Weights().dps) end
    if it.spi > 0 then parts[#parts + 1] = it.spi .. L2(" Spi", " de Espírito") end
    if it.hp5 > 0 then parts[#parts + 1] = it.hp5 .. " HP5 (= " .. it.hp5 * 2 .. L2(" Spi)", " de Espírito)") end
    if it.sta > 0 then parts[#parts + 1] = it.sta .. L2(" Sta", " de Vigor") end
    if it.str > 0 then parts[#parts + 1] = it.str .. L2(" Str", " de Força") end
    if it.agi > 0 then parts[#parts + 1] = it.agi .. L2(" Agi", " de Agilidade") end
    if (it.hit or 0) + (it.hitPct or 0) > 0 then parts[#parts + 1] = L2("Hit", "Acerto") end
    -- (1.9.9) the tank stats the Spirit + Tank score counts
    if (it.armor or 0) > 0 then parts[#parts + 1] = it.armor .. L2(" Armor", " de Armadura") end
    if (it.def or 0) > 0 then parts[#parts + 1] = it.def .. L2(" Def", " de Defesa") end
    if (it.dodgePct or 0) > 0 then parts[#parts + 1] = it.dodgePct .. L2("% Dodge", "% de Esquiva") end
    if (it.parryPct or 0) > 0 then parts[#parts + 1] = it.parryPct .. L2("% Parry", "% de Aparar") end
    if (it.blockPct or 0) > 0 then parts[#parts + 1] = it.blockPct .. L2("% Block", "% de Bloqueio") end
    if (it.blockValue or 0) > 0 then parts[#parts + 1] = it.blockValue .. L2(" Block value", " de valor de bloqueio") end
    GameTooltip:AddLine(table.concat(parts, ", "), 0.7, 0.7, 0.7, true)
    if it.estimated then
        GameTooltip:AddLine(L2("No required level (likely a quest reward): level shown is the item level.",
            "Sem nível exigido (provavelmente uma recompensa de missão): o nível mostrado é o nível do item."), 0.6, 0.6, 0.6, true)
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
--   y -14  "Filters" (title)                                   x (close)
--   y -38  Filter:  Hide above level / HP5 gear / Show hidden
--   y -62  Show:    Cloth / Leather / Mail / Plate
--   y -86           Types...  (weapon and armor types, in Options)
-- 120 high; as wide as its widest row + 28.
-------------------------------------------------------------------------------
local MENU_PAD = 14
local MENU_ROW = 24             -- the menu's rows: 20 high buttons, 4 of air

local function BuildFilterMenu(page, lv)
    local menu = Skin.Panel(nil, lv, 400, 120, 0.98)
    menu:SetFrameStrata("DIALOG")
    menu:EnableMouse(true)
    menu:SetPoint("TOPRIGHT", page.filterBtn, "BOTTOMRIGHT", 0, -4)
    menu:Hide()
    menu.title = Skin.RoleText(menu, "section")
    menu.title:SetPoint("TOPLEFT", MENU_PAD, -MENU_PAD)
    menu.title:SetText(L2("Filters", "Filtros"))
    menu.close = Skin.CloseButton(menu, function() menu:Hide() end)
    menu.close:SetPoint("TOPRIGHT", -12, -12)       -- inside the frame's corner ornament

    local label = Skin.RoleText(menu, "label")
    label:SetPoint("TOPLEFT", MENU_PAD, -MENU_PAD - MENU_ROW)
    label:SetSize(LABEL_W, 20)
    label:SetJustifyV("MIDDLE")
    label:SetWordWrap(false)
    label:SetText(L2("Filter:", "Filtro:"))
    menu.toggles = {
        GearToggle(menu, "Hide above level", "hideAbove", L2("Only list items you can use now", "Listar só os itens que você já pode usar")),
        GearToggle(menu, "HP5 gear", "hp5", L2("Include HP5 items (1 HP5 counts as 2 Spirit)", "Incluir itens com HP5 (1 de HP5 vale 2 de Espírito)")),
        GearToggle(menu, "Show hidden", "showHidden", L2("Show items you hid (right-click to unhide)", "Mostrar os itens que você escondeu (clique direito para mostrar de novo)")),
    }
    menu.toggleLabel = label

    menu.armorBar = BK.ArmorToggles(menu)
    menu.armorBar:SetPoint("TOPLEFT", MENU_PAD, -MENU_PAD - 2 * MENU_ROW)

    menu.typesBtn = Skin.Button(menu, "Types...", 64, 20, function()
        if TRM.OpenOptions then
            local cur = BK.book.current       -- (1.9.5) back to this tab when the options close
            menu:Hide()
            BK.book:Hide()             -- the options panel opens underneath otherwise
            TRM:OpenOptions("weapons", cur)
        end
    end, L2("Choose which weapon and armor types are listed (Options -> Troll Warrior Companion -> Weapons and armor)",
        "Escolha quais tipos de arma e de armadura aparecem (Opções -> Troll Warrior Companion -> Armas e armaduras)"))
    menu.typesBtn:SetPoint("TOPLEFT", MENU_PAD + LABEL_W + 4, -MENU_PAD - 3 * MENU_ROW)

    -- sizes from the real labels (PT is longer)
    function menu:Layout()
        FlowRow(self.toggleLabel, self.toggles, 2000, 60)       -- never shrunk: the menu grows instead
        local right1 = LABEL_W
        for _, b in ipairs(self.toggles) do right1 = right1 + 4 + (b:GetWidth() or 60) end
        Skin.FitButton(self.typesBtn, 64)
        local w = math.max(right1, self.armorBar:GetWidth() or 338, LABEL_W + 4 + self.typesBtn:GetWidth(), 220)
        self:SetWidth(math.ceil(w) + 2 * MENU_PAD)
        for _, b in ipairs(self.toggles) do b:SetSelected(TRM:GearSettings()[b.key] and true or false) end
        self.armorBar:Update()
    end
    menu:SetScript("OnShow", function(self)
        self:Layout()
        page.filterBtn:SetSelected(true)
    end)
    menu:SetScript("OnHide", function() page.filterBtn:SetSelected(false) end)
    lv:HookScript("OnHide", function() menu:Hide() end)     -- another view or another tab
    page.filterMenu = menu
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
        r:SetPoint("TOPLEFT", left, "TOPLEFT", SLOT_X, y)
        r:SetWidth(SLOT_W)
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(20, 20)
        r.icon:SetPoint("RIGHT", r, "LEFT", -4, 0)
        r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        r.slotIndex = i
        r:SetScript("OnClick", function(self)
            selectedSlot = self.slotIndex
            TRM:RefreshGearTab()
        end)
        page.slots[i] = r
        y = y - ROW_PITCH
    end

    -- toolbar 1: Sort [Spirit] [BoE first] ...  [Spirit + Tank] [Filters]
    -- (2.5.7) Score and Level sort from their column headers; the sorts with
    -- no column stay here
    local tbSort = Skin.Toolbar(rc, 0)
    tbSort:Label("Sort", "Ordenar")
    page.sortBtns = {}
    for _, def in ipairs(TRM.GEAR_SORTS) do
        if not HEADER_SORTS[def[1]] then
            local b = Skin.Button(tbSort, def[2], 52, Skin.ROW, function()
                local g = TRM:GearSettings()
                g.sort, g.sortDesc = def[1], nil
                page.items.offset = 0
                TRM:RefreshGearTab()
            end, def[1] == "spirit" and L2("Most Spirit first. The column headers sort too: click Item, Lvl, Source or Score.",
                "Mais Espírito primeiro. Os títulos das colunas também ordenam: clique em Item, Nív, Fonte ou Pontos.")
                or L2("Bind on equip items first (you can buy them), then by score.",
                    "Itens vinculados ao equipar primeiro (dá para comprar), depois pela pontuação."))
            b.key = def[1]
            page.sortBtns[#page.sortBtns + 1] = b
            tbSort:Add(b, { min = 52 })
        end
    end
    page.filterBtn = Skin.Button(tbSort, L2("Filters", "Filtros"), FILTER_W, Skin.ROW, function()
        page.filterMenu:SetShown(not page.filterMenu:IsShown())
    end, L2("Hide above level, HP5 gear, hidden items, armor and weapon types",
        "Esconder acima do nível, equipamento HP5, itens escondidos, tipos de armadura e de arma"))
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
    -- (2.5.7) Spirit + Tank moved up beside Filters: the From buttons have the row to themselves
    page.tankBtn = Skin.Button(tbSort, L2("Spirit + Tank", "Espírito + Tanque"), SIDE_W, Skin.ROW, function()
        TRM.db.scoreTank = not TRM:ScoreTank()
        TRM:InvalidateScores()
        if TRM.RefreshBook then TRM:RefreshBook() else TRM:RefreshGearTab() end
    end, L2("On: the score counts Spirit and HP5 first, then the tank stats (Stamina, armor, Defense, dodge, parry, block) by your Tank weights. Off: your Regen weights only. Used by every list, target and upgrade.",
        "Ligado: a pontuação conta Espírito e HP5 primeiro, depois os atributos de tanque (Vigor, armadura, Defesa, esquiva, aparar, bloqueio) pelos seus pesos de tanque. Desligado: só os seus pesos de regeneração. Vale para todas as listas, alvos e melhorias."))
    tbSort:AddRight(page.tankBtn, { min = SIDE_W })

    BuildFilterMenu(page, lv)

    -- the slot's heading (a third toolbar row): its name, the item count, the
    -- rows shown, Best for level
    local tbSlot = Skin.Toolbar(rc, tbFrom)
    page.autoBtn = Skin.Button(tbSlot, L2("Best for level", "Melhor para o nível"), SIDE_W, Skin.ROW, function()
        local slot = TRM.Slots[selectedSlot]
        TRM:GearSettings().targets[slot.key] = nil
        TRM:RefreshGearTab()
    end, L2("Clear your pick for this slot and use the best item for your level", "Desfaz a sua escolha neste espaço e usa o melhor item para o seu nível"))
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
        r:SetScript("OnEnter", GearRowTooltip)
        r:SetScript("OnLeave", GameTooltip_Hide)
        r:SetScript("OnClick", function(self, mouse)
            local it = self.item
            if not it then return end
            if IsModifiedClick("CHATLINK") and it.link and ChatEdit_InsertLink then
                ChatEdit_InsertLink(it.link)
                return
            end
            -- (2.3.1) ctrl-click tries the item on
            if IsModifiedClick("DRESSUP") and DressUpItemLink then
                DressUpItemLink(it.link or ("item:" .. it.id))
                return
            end
            local g = TRM:GearSettings()
            local slot = TRM.Slots[selectedSlot]
            if mouse == "RightButton" then
                g.hidden[it.id] = not g.hidden[it.id] or nil
                if g.targets[slot.key] == it.id then g.targets[slot.key] = nil end
            else
                g.targets[slot.key] = (g.targets[slot.key] ~= it.id) and it.id or nil
            end
            TRM:RefreshGearTab()
            GearRowTooltip(self)
        end)
        return r
    end, function(r, item)
        r.item = item
        r:SetStar(item.id)
        local lvl = UnitLevel("player")
        r.bar:SetValue((item.score or 0) / (page.maxScore or 1))
        if item.hidden then
            r.bar:SetStatusBarColor(0.3, 0.3, 0.3, 0.12)
        elseif item.id == page.targetId then
            r.bar:SetStatusBarColor(0.95, 0.75, 0.2, 0.28)
        elseif item.level <= lvl then
            r.bar:SetStatusBarColor(Skin.ACCENT[1], Skin.ACCENT[2], Skin.ACCENT[3], 0.16)
        else
            r.bar:SetStatusBarColor(0.4, 0.4, 0.4, 0.12)
        end
        local qr, qg, qb, hex = 1, 1, 1, "ffffffff"
        if TRM.API.GetItemQualityColor then
            local cr, cg, cb, h = TRM.API.GetItemQualityColor(item.quality or 1)
            if cr then qr, qg, qb = cr, cg, cb end
            hex = h or hex
        end
        if item.hidden then hex = "ff777777" end
        r.icon:SetTexture(item.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        r.icon:SetDesaturated(item.hidden and true or false)
        r.iconBorder:SetVertexColor(qr, qg, qb, 1)
        -- item column, line 1: the name (a check on the slot's target)
        local mark = item.id == page.targetId and "|TInterface\\RaidFrame\\ReadyCheck-Ready:14|t " or ""
        r.left:SetText(string.format("%s|c%s%s|r", mark, hex, item.name or "?"))
        -- line 2: the tags (Tier 0 / 0.5 set, (2.4.4) MMONerds rank), then the stats
        local parts = {}
        local tier = TRM.Tiers and TRM.Tiers:TagText(item.id)
        if tier then parts[#parts + 1] = tier end
        local guide = GuideTagText(item.id)
        if guide then parts[#parts + 1] = guide end
        if (item.dps or 0) > 0 then parts[#parts + 1] = string.format("%.1f dps", item.dps) end
        parts[#parts + 1] = "|cff3fe08a" .. item.spi .. L2(" spi|r", " de Espírito|r")
        if item.hp5 > 0 then parts[#parts + 1] = "|cff3fe08a" .. item.hp5 .. " hp5|r" end
        if (item.sta or 0) > 0 then parts[#parts + 1] = item.sta .. L2(" sta", " de Vigor") end
        if (item.def or 0) > 0 then parts[#parts + 1] = item.def .. L2(" def", " de Defesa") end
        if item.armorType == "Mail" or item.armorType == "Leather" then parts[#parts + 1] = TRM.Translate(item.armorType) end
        if item.hidden then parts[#parts + 1] = L2("hidden", "escondido") end
        r.sub:SetText(table.concat(parts, "  "))
        -- level column: red when above you, "~" when estimated
        r.lvl:SetText(string.format("%s%d", item.estimated and "~" or "", item.level))
        if item.level <= lvl then r.lvl:SetTextColor(1, 1, 1) else r.lvl:SetTextColor(1, 0.48, 0.42) end
        -- source column: the kind over the place
        local src1, src2 = SourceTexts(item)
        r.src1:SetText(src1)
        r.src2:SetText(src2)
        -- score column: the score over the gain on what you wear in this slot
        r.right:SetText(string.format("|cffffd100%.0f|r", item.score or 0))
        local d = (item.score or 0) - (page.wornScore or 0)
        if d > 0.5 then
            r.right2:SetText(string.format("|cff6fdc8c+%.0f|r", d))
        elseif d < -0.5 then
            r.right2:SetText(string.format("|cffa09c92%.0f|r", d))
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
    page.empty = Skin.EmptyState(page.items, "", "", {
        { "Loosen the filters", "Afrouxar os filtros", function()
            local g = TRM:GearSettings()
            g.hideAbove, g.hp5, g.from = false, true, "all"
            TRM.gearIndex = nil
            TRM:RefreshGearTab()
        end, "Hide above level off, HP5 gear on, From: All (armor types stay as they are)",
            "Esconder acima do nível desligado, equipamento HP5 ligado, Fonte: Todos (os tipos de armadura ficam como estão)" },
    })
    page.empty:Hide()

    BuildTierView(page)
    BuildGuideView(page)
end

-- (1.8.6) The score formula from the weights really in use, so a change in
-- Options or /trm weight shows here; "your weights" when any differs.
-- (1.9.9) The score's name, for labels: Spirit + Tank, or Regen.
function TRM:ScoreName()
    return self:ScoreTank() and L2("Spirit + Tank score", "Pontuação Espírito + Tanque")
        or L2("Regen warrior score", "Pontuação de regen do guerreiro")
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
    local tw = self:ScoreTank() and self:TankWeights()
    if tw then
        local parts = {}
        for _, s in ipairs({
            { "spi", "Spirit", "Espírito" }, { "hp5", "HP5", "HP5" }, { "sta", "Sta", "Vigor" }, { "armor", "Armor", "Armadura" },
            { "def", "Def", "Defesa" }, { "agi", "Agi", "Agilidade" }, { "str", "Str", "Força" },
        }) do
            parts[#parts + 1] = Term(tw[s[1]], s[2], s[3])
        end
        if (tw.dodgePct or 0) + (tw.parryPct or 0) + (tw.blockPct or 0) + (tw.blockValue or 0) > 0 then
            parts[#parts + 1] = L2("dodge/parry/block", "esquiva/aparar/bloqueio")
        end
        local text = L2("Spirit + Tank score = ", "Pontuação Espírito + Tanque = ") .. table.concat(parts, " + ")
        if (w.dps or 0) > 0 then
            text = text .. L2(", weapons + ", ", armas + ") .. N(w.dps) .. "x DPS"
        end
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
    self:Safe("gear tab", TRM.RefreshGearTabUnsafe, self)
end

-- (2.4.0) Gear finder opened on its "Tier 0 / 0.5" view (BiS Set's set progress line)
function BK.ShowGearTiers()
    gearView = "tiers"
    TRM:OpenBook("gear", true)
end

-- Which equipped weapon types belong to each weapon row, and a stand-in icon.
local ROW_LOCS = {
    OneHand = { INVTYPE_WEAPON = true, INVTYPE_WEAPONMAINHAND = true },
    TwoHand = { INVTYPE_2HWEAPON = true },
    SecondaryHand = { INVTYPE_WEAPON = true, INVTYPE_WEAPONOFFHAND = true },
    Shield = { INVTYPE_SHIELD = true },
}
local ROW_ICONS = {
    OneHand = "Interface\\Icons\\INV_Sword_04",
    TwoHand = "Interface\\Icons\\INV_Sword_39",
    SecondaryHand = "Interface\\Icons\\INV_Sword_05",
    Shield = "Interface\\Icons\\INV_Shield_06",
}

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

function TRM:RefreshGearTabUnsafe()
    local page = pages.gear
    local g = self:GearSettings()
    local level = UnitLevel("player")
    local _, waiting = self:BuildGearIndex()
    local equipped, total = self:EquippedSpirit()
    local spirit = self:GetSpirit()
    local m = self:Current()
    page.head:SetTitle("Gear finder", "Achar equipamento")
    local status = ""
    if TRM.Scanner then
        local pct, found, done = TRM.Scanner:Progress()
        if not done then
            status = string.format(L2("|cffffd100Scanning game data: %d%% (%d found)|r   ", "|cffffd100Lendo os dados do jogo: %d%% (%d encontrados)|r   "), pct, found)
        elseif waiting > 0 then
            status = string.format(L2("|cffffd100loading %d item names...|r   ", "|cffffd100carregando %d nomes de itens...|r   "), waiting)
        end
    end
    -- (2.3.1) built with L2: it was English only. (2.4.4) One line; the formula on hover.
    page.head:SetSubtitle(status .. string.format(L2("Spirit from gear |cff3fe08a%d|r    Total Spirit |cffffffff%d|r    Combat regen |cffffffff%s|r per minute    |cffa09c92%s|r",
        "Espírito do equipamento |cff3fe08a%d|r    Espírito total |cffffffff%d|r    Regen em combate |cffffffff%s|r por minuto    |cffa09c92%s|r"),
        total, spirit, TRM.FormatNumber(m.combatPerMin), self:ScoreName()))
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

    -- (2.5.7) the sort: a column header (arrow) or a toolbar button (Spirit, BoE first)
    local sortKey = g.sort or "score"
    local sortDesc = g.sortDesc
    if sortDesc == nil then
        if HEADER_SORTS[sortKey] then sortDesc = HEADER_SORTS[sortKey].desc else sortDesc = true end
    end
    for _, b in ipairs(page.sortBtns) do b:SetSelected(b.key == sortKey) end
    Skin.SetSortState(page.colHeads, HEADER_SORTS[sortKey] and sortKey or nil, sortDesc)
    for _, b in ipairs(page.fromBtns) do b:SetSelected(b.key == (g.from or "all")) end
    page.tankBtn:SetSelected(self:ScoreTank())
    -- the Filters button counts the switches away from their default
    local n = (g.hideAbove and 1 or 0) + (g.hp5 and 0 or 1) + (g.showHidden and 1 or 0)
    page.filterBtn:SetText(n > 0 and string.format(L2("Filters (%d)", "Filtros (%d)"), n) or L2("Filters", "Filtros"))
    if page.filterMenu:IsShown() then page.filterMenu:Layout() end
    for gi, cap in ipairs(page.slotCaps) do
        cap:SetText(L2(SLOT_GROUPS[gi].en, SLOT_GROUPS[gi].pt))
    end

    for i, slot in ipairs(TRM.Slots) do
        local r = page.slots[i]
        local eq = equipped[slot.key]
        local best = self:BestForSlot(slot, level, true)
        local bestScore = best and best.score or 0
        r.bar:SetValue(bestScore > 0 and math.min(1, eq.score / bestScore) or (eq.score > 0 and 1 or 0))
        if i == selectedSlot then
            r.bar:SetStatusBarColor(0.95, 0.75, 0.2, 0.55)
        elseif bestScore > eq.score + 0.5 then
            r.bar:SetStatusBarColor(0.55, 0.09, 0.12, 0.75)
        else
            r.bar:SetStatusBarColor(Skin.ACCENT[1], Skin.ACCENT[2], Skin.ACCENT[3], 0.45)
        end
        r.left:SetText(TRM.Translate(slot.label) .. (g.targets[slot.key] and " |TInterface\\RaidFrame\\ReadyCheck-Ready:11|t" or ""))
        -- Weapon rows share an inventory slot: only show the equipped item's
        -- icon when it is that kind of weapon, else the row's best item, greyed.
        local tex = GetInventoryItemTexture("player", slot.inv)
        if tex and ROW_LOCS[slot.key] then
            local link = GetInventoryItemLink("player", slot.inv)
            local GetInstant = GetItemInfoInstant or (C_Item and C_Item.GetItemInfoInstant)
            local loc = link and GetInstant and select(4, GetInstant(link))
            if not (loc and ROW_LOCS[slot.key][loc]) then tex = nil end
        end
        local shown = tex or (best and best.icon) or ROW_ICONS[slot.key]
        r.icon:SetTexture(shown or "Interface\\PaperDoll\\UI-Backpack-EmptySlot")
        r.icon:SetDesaturated(not tex)
        local up = bestScore > eq.score + 0.5 and string.format("  |cffffd100(+%.0f)|r", bestScore - eq.score) or ""
        r.right:SetText(string.format("%.0f / %.0f%s", eq.score, bestScore, up))
    end

    local slot = TRM.Slots[selectedSlot]
    local best, nextUp, manual = self:BestForSlot(slot, level, true)
    page.targetId = best and best.id
    page.wornScore = equipped[slot.key] and equipped[slot.key].score or 0
    local list = self:GearList(slot, true)
    SortList(list, sortKey, sortDesc)
    local maxScore = 1
    for _, it in ipairs(list) do if (it.score or 0) > maxScore then maxScore = it.score end end
    page.maxScore = maxScore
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
    page.empty:Set("Nothing in this slot with the current filters.\nLoosen them, pick From: All, or add armor types under Filters.",
        "Nada neste espaço com os filtros atuais.\nAfrouxe-os, escolha Fonte: Todos ou inclua tipos de armadura em Filtros.")
    page.empty:SetShown(#list == 0)
    page.autoBtn:SetSelected(not manual)
    RefreshTierStrip(page, slot)

    local notes = {}
    if best then
        notes[#notes + 1] = string.format(L2("|cff3fe08aTarget now%s:|r %s (score %.0f, %d spi%s, lvl %s%d)%s",
                "|cff3fe08aAlvo agora%s:|r %s (pontuação %.0f, %d de Espírito%s, nível %s%d)%s"),
            manual and L2(" (your pick)", " (sua escolha)") or "", best.name, best.score or 0, best.spi,
            best.hp5 > 0 and (", " .. best.hp5 .. " hp5") or "", best.estimated and "~" or "", best.level,
            best.source and ("  |cffb4ab98" .. best.source .. "|r") or "")
    end
    if nextUp then
        notes[#notes + 1] = string.format(L2("|cffffd100Next upgrade:|r %s (score %.0f, lvl %s%d)",
            "|cffffd100Próxima melhoria:|r %s (pontuação %.0f, nível %s%d)"), nextUp.name,
            self:ItemScore(nextUp), nextUp.estimated and "~" or "", nextUp.level)
    end
    local roll = SuffixRoll(slot.key, level)
    if roll then
        notes[#notes + 1] = string.format(L2("|cffffd100Spirit suffixes:|r %s  ->  |cff3fe08a%s Spirit|r on this slot at your level",
            "|cffffd100Sufixos de Espírito:|r %s  ->  |cff3fe08a%s de Espírito|r neste espaço no seu nível"),
            SUFFIX_NAMES, roll)
    end
    local ench = TRM.Guide.Enchants[slot.key]
    if ench then
        local parts = {}
        for _, e in ipairs(ench) do parts[#parts + 1] = string.format("%s +%d", e[1], e[2]) end
        notes[#notes + 1] = L2("|cffb4ab98Enchants:|r ", "|cffb4ab98Encantamentos:|r ") .. table.concat(parts, ", ")
    end
    page.notes:SetText(table.concat(notes, "\n"))
end

-- what the window and the other tabs call
BK.BuildGear = BuildGear
