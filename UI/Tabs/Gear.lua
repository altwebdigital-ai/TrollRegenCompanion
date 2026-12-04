-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local Skin = TRM.Skin
local BK = TRM.BookUI
local SuffixRoll, SUFFIX_NAMES, pages = BK.SuffixRoll, BK.SUFFIX_NAMES, BK.pages
local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

-------------------------------------------------------------------------------
-- Gear page
-- (2.4.0) Two views, switched at the top right: the item list (slots on the
-- left, filters grouped in labelled rows, the slot's Tier 0 / 0.5 pieces under
-- the list) and "Tier 0 / 0.5" (the three warrior sets x 8 slots and the
-- Tier 0.5 quest chain; data in TierSets.lua, was its own tab in 2.3.0).
-- Layout on a 4 / 8 px rhythm; it fits the smallest page (834 x 584).
-------------------------------------------------------------------------------
local selectedSlot = 1
local gearView = "list"         -- "list" or "tiers" (this session)

local TOP = -44                 -- first control row and first slot row
local ROW = 24                  -- control rows: 20 high + 4
local SLOT_X, SLOT_W = 32, 212  -- slot rows (their icon sits left of them)
local RIGHT_X = 256             -- the right column
local LABEL_W = 48              -- Sort: / Filter: / From: (Show: is 44 + 8, same column)
local SIDE_W = 124              -- the buttons on the right edge
local LIST_TOP = TOP - 4 * ROW - 8
local LIST_BOTTOM = 108         -- room under the list: tier pieces + 4 note lines

-- a button as wide as its label (PT is longer), at least minW
-- (the unbounded width: a label already cut to the button reads short)
local function TextWidth(fs)
    if not fs then return 0 end
    if fs.GetUnboundedStringWidth then return fs:GetUnboundedStringWidth() or 0 end
    return fs:GetStringWidth() or 0
end

local function FitButton(b, minW)
    local w = math.max(minW or 0, math.ceil(TextWidth(b.text)) + 18)
    b:SetWidth(w)
    return w
end

-- buttons after a row label, each fitted to its text; shrunk evenly (labels
-- cut short) only when the row would run past `room` px
local function FlowRow(label, buttons, room, minW)
    local widths, total = {}, 0
    for i, b in ipairs(buttons) do
        widths[i] = FitButton(b, minW)
        total = total + widths[i] + 4
    end
    local k = (total > room and total > 0) and (room / total) or 1
    local prev = label
    for i, b in ipairs(buttons) do
        if k < 1 then b:SetWidth(math.floor(widths[i] * k)) end
        b:ClearAllPoints()
        b:SetPoint("LEFT", prev, "RIGHT", 4, 0)
        prev = b
    end
    return prev
end

local function RowLabel(parent, text, y)
    local fs = Skin.Text(parent, "GameFontNormalSmall")
    fs:SetPoint("TOPLEFT", RIGHT_X, y)
    fs:SetSize(LABEL_W, 20)
    fs:SetJustifyV("MIDDLE")
    fs:SetWordWrap(false)
    fs:SetText(text)
    return fs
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
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L2("|cffffd100Left-click:|r make this the slot's target", "|cffffd100Clique esquerdo:|r tornar este item o alvo do espaço"), 1, 1, 1)
    GameTooltip:AddLine(L2("|cffffd100Right-click:|r ", "|cffffd100Clique direito:|r ")
        .. (it.hidden and L2("unhide", "mostrar de novo") or L2("hide this item", "esconder este item")), 1, 1, 1)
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
    c.line1 = Skin.Text(c, "GameFontHighlightSmall", nil, "CENTER")
    c.line1:SetPoint("TOP", holder, "BOTTOM", 0, -5)
    c.line1:SetWordWrap(false)
    c.line2 = Skin.Text(c, "GameFontHighlightSmall", nil, "CENTER")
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
    c.text = Skin.Text(c, "GameFontHighlightSmall")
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
        local msg = Skin.Text(tv, "GameFontHighlight")
        msg:SetPoint("TOPLEFT", 8, TOP)
        msg:SetPoint("RIGHT", -8, 0)
        msg:SetText(L2("The tier sets are in a new file: close the game and open it again (a /reload doesn't load new files).",
            "Os conjuntos tier estão num arquivo novo: feche o jogo e abra de novo (um /reload não carrega arquivos novos)."))
        return
    end
    local T = TRM.Tiers
    tv.hint = Skin.Text(tv, "GameFontHighlightSmall")
    tv.hint:SetPoint("TOPLEFT", 8, -40)
    tv.hint:SetPoint("RIGHT", -8, 0)
    tv.hint:SetWordWrap(false)
    tv.hint:SetTextColor(0.75, 0.70, 0.58)
    Skin.HoverText(tv.hint)

    local grid = Box(tv)
    grid:SetPoint("TOPLEFT", 0, -60)
    grid:SetPoint("RIGHT", tv, "RIGHT", 0, 0)
    grid:SetHeight(GRID_HEAD + #T.SETS * GRID_STEP + 4)
    tv.grid = grid
    tv.heads, tv.rows = {}, {}
    for i, s in ipairs(T.SLOTS) do
        local h = Skin.Text(grid, "GameFontNormalSmall", nil, "CENTER")
        h:SetTextColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3])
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
        row.name = Skin.Text(grid, "GameFontNormal")
        row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 8, 1)
        row.name:SetTextColor(Skin.TEXT[1], Skin.TEXT[2], Skin.TEXT[3])
        row.sub = Skin.Text(grid, "GameFontHighlightSmall")
        row.sub:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -2)
        row.count = Skin.Text(grid, "GameFontHighlightSmall")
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
    chain:SetPoint("TOPLEFT", grid, "BOTTOMLEFT", 0, -8)
    chain:SetPoint("RIGHT", tv, "RIGHT", 0, 0)
    tv.chain = chain
    tv.chainTitle = Skin.Text(chain, "GameFontNormal")
    Skin.TitleFont(tv.chainTitle, 15)
    tv.chainTitle:SetTextColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3])
    tv.chainTitle:SetPoint("TOPLEFT", 12, -8)
    tv.chainInfo = Skin.Text(chain, "GameFontHighlightSmall")
    tv.chainInfo:SetPoint("TOPLEFT", 12, -28)
    tv.chainInfo:SetPoint("RIGHT", chain, "RIGHT", -12, 0)
    tv.chainInfo:SetJustifyH("LEFT")
    tv.chainInfo:SetWordWrap(true)
    tv.stages = {}
    for i = 1, #T.STAGES do
        local s = {}
        s.num = Skin.Text(chain, "GameFontNormalLarge", nil, "CENTER")
        s.num:SetWidth(22)
        s.num:SetTextColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3])
        s.head = Skin.Text(chain, "GameFontNormal")
        s.head:SetJustifyH("LEFT")
        s.head:SetWordWrap(false)
        s.head:SetTextColor(Skin.TEXT[1], Skin.TEXT[2], Skin.TEXT[3])
        s.need = Skin.Text(chain, "GameFontHighlightSmall")
        s.need:SetJustifyH("LEFT")
        s.need:SetWordWrap(true)
        s.need:SetTextColor(Skin.BEIGE_DIM[1] + 0.12, Skin.BEIGE_DIM[2] + 0.12, Skin.BEIGE_DIM[3] + 0.12)
        s.done = Skin.Text(chain, "GameFontHighlightSmall", nil, "RIGHT")
        tv.stages[i] = s
    end
    tv.source = Skin.Text(chain, "GameFontDisableSmall")
    tv.source:SetJustifyH("LEFT")
    tv.source:SetWordWrap(false)
    Skin.HoverText(tv.source)
end

local function RefreshTierView(page)
    local tv = page.tierView
    local T = TRM.Tiers
    if not (tv and tv.grid and T) then return end
    local pt = TRM.db and TRM.db.lang == "pt"
    tv.hint:SetText(L2("Check: you have it. Star: on your wishlist. Click a piece to star it; right-click a Tier 0 piece to farm its boss; Ctrl: try on; Shift: link. Tank %: against what you wear.",
        "Visto: você tem. Estrela: na lista de desejos. Clique numa peça para marcar; clique direito numa peça Tier 0 para farmar o chefe; Ctrl: provar; Shift: linkar. Tanque %: contra o que você usa."))

    -- columns: the set names, then 8 equal columns over the rest of the box
    local w = tv.grid:GetWidth() or 0
    if w < 200 then w = page:GetWidth() or 0 end
    if w < 200 then w = 834 end                    -- not laid out yet: the page at the smallest window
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
    local room = (page:GetHeight() or 584) - 60 - tv.grid:GetHeight() - 8
    tv.chain:SetHeight(room > 80 and math.min(y, room) or y)
end

-------------------------------------------------------------------------------
-- the item list view
-------------------------------------------------------------------------------
local function BuildGear(page)
    -- top band: what you wear, the score formula; the view switch on the right
    page.view = Skin.Segmented(page, {
        { "list", L2("Item list", "Lista de itens"), L2("Slots, filters and the item list", "Espaços, filtros e a lista de itens") },
        { "tiers", L2("Tier 0 / 0.5", "Tier 0 / 0.5"), L2("The warrior dungeon sets: Tier 0 (Valor) and Tier 0.5 (Heroism, Tank and Damage), with the Tier 0.5 quest chain",
            "Os conjuntos de masmorra do guerreiro: Tier 0 (Valor) e Tier 0.5 (Heroism, Tanque e Dano), com a corrente de missões do Tier 0.5") },
    }, 112, function(key)
        gearView = key
        TRM:RefreshGearTab()
    end)
    page.view:SetPoint("TOPRIGHT", page, "TOPRIGHT", -8, -4)
    page.summary = Skin.Text(page, "GameFontHighlightSmall")
    page.summary:SetPoint("TOPLEFT", 8, -4)
    page.summary:SetPoint("RIGHT", page.view, "LEFT", -12, 0)
    page.summary:SetWordWrap(false)
    page.summary2 = Skin.Text(page, "GameFontDisableSmall")
    page.summary2:SetPoint("TOPLEFT", 8, -20)
    page.summary2:SetPoint("RIGHT", page.view, "LEFT", -12, 0)
    page.summary2:SetWordWrap(false)
    Skin.HoverText(page.summary2)

    local lv = CreateFrame("Frame", nil, page)
    lv:SetAllPoints()
    page.listView = lv

    -- left column: the slots
    page.slots = {}
    for i in ipairs(TRM.Slots) do
        local r = Skin.BarRow(lv, 20)
        r:SetPoint("TOPLEFT", SLOT_X, TOP - (i - 1) * ROW)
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
    end

    -- right column, four labelled rows: Sort / Filter / Show / From, with the
    -- score switch and the slot's "Best for level" on the right edge
    local room = 834 - RIGHT_X - 8 - (LABEL_W + 4)        -- the row's width at the smallest page
    local sideRoom = room - SIDE_W - 12

    page.tankBtn = Skin.Button(lv, L2("Spirit + Tank", "Espírito + Tanque"), SIDE_W, 20, function()
        TRM.db.scoreTank = not TRM:ScoreTank()
        TRM:InvalidateScores()
        if TRM.RefreshBook then TRM:RefreshBook() else TRM:RefreshGearTab() end
    end, L2("On: the score counts Spirit and HP5 first, then the tank stats (Stamina, armor, Defense, dodge, parry, block) by your Tank weights. Off: your Regen weights only. Used by every list, target and upgrade.",
        "Ligado: a pontuação conta Espírito e HP5 primeiro, depois os atributos de tanque (Vigor, armadura, Defesa, esquiva, aparar, bloqueio) pelos seus pesos de tanque. Desligado: só os seus pesos de regeneração. Vale para todas as listas, alvos e melhorias."))
    page.tankBtn:SetPoint("TOPRIGHT", lv, "TOPRIGHT", -8, TOP)

    local sortLabel = RowLabel(lv, L2("Sort:", "Ordenar:"), TOP)
    page.sortBtns = {}
    for _, def in ipairs(TRM.GEAR_SORTS) do
        local b = Skin.Button(lv, def[2], 52, 20, function()
            TRM:GearSettings().sort = def[1]
            TRM:RefreshGearTab()
        end)
        b.key = def[1]
        page.sortBtns[#page.sortBtns + 1] = b
    end
    FlowRow(sortLabel, page.sortBtns, sideRoom, 52)

    local filterLabel = RowLabel(lv, L2("Filter:", "Filtro:"), TOP - ROW)
    page.toggles = {
        GearToggle(lv, "Hide above level", "hideAbove", L2("Only list items you can use now", "Listar só os itens que você já pode usar")),
        GearToggle(lv, "HP5 gear", "hp5", L2("Include HP5 items (1 HP5 counts as 2 Spirit)", "Incluir itens com HP5 (1 de HP5 vale 2 de Espírito)")),
        GearToggle(lv, "Show hidden", "showHidden", L2("Show items you hid (right-click to unhide)", "Mostrar os itens que você escondeu (clique direito para mostrar de novo)")),
    }
    FlowRow(filterLabel, page.toggles, room, 60)

    -- armor types at a glance: Cloth / Leather / Mail / Plate, any mix, then every type
    page.armorBar = BK.ArmorToggles(lv)
    page.armorBar:SetPoint("TOPLEFT", RIGHT_X, TOP - 2 * ROW)
    page.typesBtn = Skin.Button(lv, "Types...", 64, 20, function()
        if TRM.OpenOptions then
            local cur = BK.book.current       -- (1.9.5) back to this tab when the options close
            BK.book:Hide()             -- the options panel opens underneath otherwise
            TRM:OpenOptions("weapons", cur)
        end
    end, L2("Choose which weapon and armor types are listed (Options -> Troll Regen Companion -> Weapons and armor)",
        "Escolha quais tipos de arma e de armadura aparecem (Opções -> Troll Regen Companion -> Armas e armaduras)"))
    FitButton(page.typesBtn, 64)
    local lastArmor = page.armorBar.buttons and page.armorBar.buttons[#page.armorBar.buttons]
    page.typesBtn:SetPoint("LEFT", lastArmor or page.armorBar, "RIGHT", 8, 0)

    -- (1.9.9) where the items come from
    local fromLabel = RowLabel(lv, L2("From:", "Fonte:"), TOP - 3 * ROW)
    page.fromBtns = {}
    for _, d in ipairs(TRM.GEAR_FROM) do
        local b = Skin.Button(lv, L2(d[2], d[3]), 48, 20, function()
            TRM:GearSettings().from = d[1]
            TRM:RefreshGearTab()
        end, L2(d[4], d[5]))
        b.key = d[1]
        page.fromBtns[#page.fromBtns + 1] = b
    end
    FlowRow(fromLabel, page.fromBtns, sideRoom, 48)
    page.autoBtn = Skin.Button(lv, "Best for level", SIDE_W, 20, function()
        local slot = TRM.Slots[selectedSlot]
        TRM:GearSettings().targets[slot.key] = nil
        TRM:RefreshGearTab()
    end, L2("Clear your pick for this slot and use the best item for your level", "Desfaz a sua escolha neste espaço e usa o melhor item para o seu nível"))
    page.autoBtn:SetPoint("TOPRIGHT", lv, "TOPRIGHT", -8, TOP - 3 * ROW)

    -- a hairline closes the controls group
    local rule = Skin.Hairline(lv, Skin.LINE, 0.9, "BORDER")
    rule:SetPoint("TOPLEFT", RIGHT_X, LIST_TOP + 5)
    rule:SetPoint("TOPRIGHT", -8, LIST_TOP + 5)
    rule:SetHeight(1)

    page.items = Skin.List(lv, 36, 8, function(parent)
        local r = Skin.ItemRow(parent, 36)
        -- (1.8.6) right-click here hides the item; the star stays on its own button
        r.noRightStar = true
        r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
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
        local mark = item.id == page.targetId and "|TInterface\\RaidFrame\\ReadyCheck-Ready:14|t " or ""
        -- (2.4.0) a Tier 0 / 0.5 piece carries its tag after the name
        local tier = TRM.Tiers and TRM.Tiers:TagText(item.id)
        r.left:SetText(string.format("%s|c%s%s|r%s", mark, hex, item.name or "?", tier and ("  " .. tier) or ""))
        -- detail line: level (grey when above you), where it comes from, armor type
        local lvColor = item.level <= lvl and "ffffffff" or "ffff6060"
        local parts = { string.format(L2("|c%slvl %s%d|r", "|c%snível %s%d|r"), lvColor, item.estimated and "~" or "", item.level) }
        if item.source then
            parts[#parts + 1] = "|cffc8a060" .. item.source .. "|r"
        elseif tier then
            parts[#parts + 1] = "|cffc8a060" .. (TRM.Tiers:SourceShort(item.id) or "") .. "|r"
        else
            -- (1.9.9) no source in our list: (2.2.0) what TRC's item database says
            local kind = TRM.SourceKind(item)
            for _, d in ipairs(TRM.GEAR_FROM) do
                if d[1] == kind and kind ~= "other" then parts[#parts + 1] = "|cffc8a060" .. L2(d[2], d[3]) .. "|r" end
            end
        end
        if item.armorType == "Mail" or item.armorType == "Leather" then parts[#parts + 1] = TRM.Translate(item.armorType) end
        if item.hidden then parts[#parts + 1] = L2("hidden", "escondido") end
        r.sub:SetText(table.concat(parts, "  -  "))
        r.right:SetText(string.format("|cffffd100%.0f|r", item.score or 0))
        local stats = {}
        if (item.dps or 0) > 0 then stats[#stats + 1] = string.format("%.1f dps", item.dps) end
        stats[#stats + 1] = "|cff3fe08a" .. item.spi .. L2(" spi|r", " de Espírito|r")
        if item.hp5 > 0 then stats[#stats + 1] = "|cff3fe08a" .. item.hp5 .. " hp5|r" end
        if (item.sta or 0) > 0 then stats[#stats + 1] = item.sta .. L2(" sta", " de Vigor") end
        if (item.def or 0) > 0 then stats[#stats + 1] = item.def .. L2(" def", " de Defesa") end
        r.right2:SetText(table.concat(stats, "  "))
    end)
    page.items:SetPoint("TOPLEFT", RIGHT_X, LIST_TOP)
    page.items:SetPoint("BOTTOMRIGHT", -8, LIST_BOTTOM)

    -- (2.4.0) the slot's Tier 0 / 0.5 pieces, one line under the list
    local strip = CreateFrame("Frame", nil, lv)
    strip:SetHeight(20)
    strip:SetPoint("TOPLEFT", page.items, "BOTTOMLEFT", 0, -18)
    strip:SetPoint("RIGHT", lv, "RIGHT", -8, 0)
    strip.label = Skin.Text(strip, "GameFontNormalSmall")
    strip.label:SetPoint("LEFT", 0, 0)
    strip.label:SetSize(LABEL_W, 20)
    strip.label:SetJustifyV("MIDDLE")
    strip.label:SetWordWrap(false)
    strip.chips = {}
    for i = 1, 3 do strip.chips[i] = MakeChip(strip) end
    strip:Hide()
    page.tierStrip = strip

    page.notes = Skin.Text(lv, "GameFontHighlightSmall")
    page.notes:SetPoint("RIGHT", lv, "RIGHT", -10, 0)
    page.notes:SetJustifyV("TOP")
    page.notes:SetHeight(64)
    page.notes:SetSpacing(4)
    -- (2.3.1) one line each, never wrapped (the last one was lost); the mouse-over has the full text
    page.notes:SetWordWrap(false)
    Skin.HoverText(page.notes)

    -- (2.3.1) the list is empty (strict filters): say so and what to do
    page.empty = Skin.Text(lv, "GameFontHighlight", nil, "CENTER")
    page.empty:SetPoint("CENTER", page.items, "CENTER", 0, 0)
    page.empty:SetWidth(380)
    page.empty:SetTextColor(Skin.BEIGE_DIM[1], Skin.BEIGE_DIM[2], Skin.BEIGE_DIM[3])
    page.empty:Hide()

    BuildTierView(page)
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
    if not page or not page:IsShown() then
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

-- the selected slot's tier pieces under the list (hidden for slots with none)
local function RefreshTierStrip(page, slot)
    local strip = page.tierStrip
    local pieces = TRM.Tiers and TRM.Tiers:ForSlot(slot.key)
    page.notes:ClearAllPoints()
    page.notes:SetPoint("RIGHT", page.listView, "RIGHT", -10, 0)
    if not pieces then
        strip:Hide()
        page.notes:SetPoint("TOPLEFT", page.items, "BOTTOMLEFT", 0, -18)
        return
    end
    strip.label:SetText(L2("Tier:", "Tier:"))
    local w = strip:GetWidth() or 0
    if w < 200 then w = 834 - RIGHT_X - 8 end
    local chipW = math.floor((w - LABEL_W - 4) / 3) - 4
    local prev = strip.label
    for i, c in ipairs(strip.chips) do
        local p = pieces[i]
        c:ClearAllPoints()
        c:SetPoint("LEFT", prev, "RIGHT", 4, 0)
        c:SetWidth(chipW)
        FillChip(c, p.id)
        prev = c
    end
    strip:Show()
    page.notes:SetPoint("TOPLEFT", strip, "BOTTOMLEFT", 0, -6)
end

function TRM:RefreshGearTabUnsafe()
    local page = pages.gear
    local g = self:GearSettings()
    local level = UnitLevel("player")
    local _, waiting = self:BuildGearIndex()
    local equipped, total = self:EquippedSpirit()
    local spirit = self:GetSpirit()
    local m = self:Current()
    -- (2.3.1) built with L2: it was English only
    page.summary:SetText(string.format(L2("Spirit from gear: |cff3fe08a%d|r    Total Spirit: |cffffffff%d|r    Combat regen: |cffffffff%s|r per minute",
        "Espírito do equipamento: |cff3fe08a%d|r    Espírito total: |cffffffff%d|r    Regen em combate: |cffffffff%s|r por minuto"),
        total, spirit, TRM.FormatNumber(m.combatPerMin)))
    local status = ""
    if TRM.Scanner then
        local pct, found, done = TRM.Scanner:Progress()
        if not done then
            status = string.format(L2("|cffffd100Scanning game data: %d%% (%d found)|r   ", "|cffffd100Lendo os dados do jogo: %d%% (%d encontrados)|r   "), pct, found)
        elseif waiting > 0 then
            status = string.format(L2("|cffffd100loading %d item names...|r   ", "|cffffd100carregando %d nomes de itens...|r   "), waiting)
        end
    end
    page.summary2:SetText(status .. self:ScoreFormulaText())

    -- (2.4.0) the two views
    page.view:Select(gearView)
    page.listView:SetShown(gearView ~= "tiers")
    page.tierView:SetShown(gearView == "tiers")
    if gearView == "tiers" then
        RefreshTierView(page)
        return
    end

    for _, b in ipairs(page.sortBtns) do b:SetSelected(b.key == g.sort) end
    for _, b in ipairs(page.fromBtns) do b:SetSelected(b.key == (g.from or "all")) end
    page.tankBtn:SetSelected(self:ScoreTank())
    for _, b in ipairs(page.toggles) do b:SetSelected(g[b.key] and true or false) end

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
    local list = self:GearList(slot, true)
    local maxScore = 1
    for _, it in ipairs(list) do if (it.score or 0) > maxScore then maxScore = it.score end end
    page.maxScore = maxScore
    page.items.items = list
    page.items:Refresh()
    -- (2.3.1)
    page.empty:SetText(L2("Nothing in this slot with the current filters.\nLoosen them: turn off \"Hide above level\", pick From: All, or add armor types.",
        "Nada neste espaço com os filtros atuais.\nAfrouxe-os: desligue \"Esconder acima do nível\", escolha Fonte: Todos ou inclua tipos de armadura."))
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
