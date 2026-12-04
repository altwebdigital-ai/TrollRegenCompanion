-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local Skin = TRM.Skin
local BK = TRM.BookUI

-------------------------------------------------------------------------------
-- (2.3.0) Tier 0 / 0.5: the warrior dungeon sets on one page.
-- Rows: Tier 0 (Battlegear of Valor) and the two Tier 0.5 sets WoW Forever
-- gives a warrior (Battlegear of Heroism, Tank and Damage versions). Columns:
-- the 8 slots. Each piece shows whether you have it (worn, bags or bank),
-- where it comes from and how it compares with what you wear (Tank %).
-- Under the grid: the Tier 0.5 quest chain, stage by stage.
--
-- Item ids and the Tier 0 drops: TRC's item database (wowsims db.json).
-- Tier 0.5 stages, the NPCs and what each stage asks: the WoW Forever guides
-- of warcrafttavern.com and guided.news (named on the page). Nothing guessed.
-------------------------------------------------------------------------------
local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

local SLOTS = {
    { "Head", "Cabeça" }, { "Shoulder", "Ombros" }, { "Chest", "Peito" }, { "Wrist", "Pulsos" },
    { "Hands", "Mãos" }, { "Waist", "Cintura" }, { "Legs", "Pernas" }, { "Feet", "Pés" },
}

-- stage of the Tier 0.5 chain that upgrades each slot (index into STAGES)
local STAGE_OF = { 4, 3, 4, 1, 2, 2, 3, 3 }

-- ids per slot, in the SLOTS order
local SETS = {
    { key = "t0", label = { "Tier 0", "Tier 0" }, sub = { "Valor", "Valor" },
      icon = "Interface\\Icons\\INV_Helmet_03",
      ids = { 16731, 16733, 16730, 16735, 16737, 16736, 16732, 16734 } },
    { key = "tank", label = { "Tier 0.5", "Tier 0.5" }, sub = { "Tank", "Tanque" }, tank = true,
      icon = "Interface\\Icons\\INV_Shield_06",
      ids = { 226869, 226867, 226872, 226865, 226870, 226866, 226868, 226871 } },
    { key = "dps", label = { "Tier 0.5", "Tier 0.5" }, sub = { "Damage", "Dano" },
      icon = "Interface\\Icons\\INV_Sword_27",
      ids = { 226860, 226858, 226862, 226863, 226861, 226864, 226859, 226857 } },
}

-- The four exchange quests (each one also needs the quests before it).
local STAGES = {
    { name = "An Earnest Proposition", slots = { "Wrist", "Pulsos" },
      need = { "Tier 0 bracers, 20 gold and 15 %s; then Mux Manascrambler's quests in Gadgetzan (Tanaris).",
               "Braçadeiras Tier 0, 20 de ouro e 15 %s; depois as missões de Mux Manascrambler em Gadgetzan (Tanaris)." } },
    { name = "Just Compensation", slots = { "Waist and hands", "Cintura e mãos" },
      need = { "Tier 0 belt and gauntlets.", "Cinto e manoplas Tier 0." } },
    { name = "Anthion's Parting Words", slots = { "Feet, legs and shoulders", "Pés, pernas e ombros" },
      need = { "Anthion Harmon's quests (Stratholme, Dire Maul); Tier 0 boots, legplates and spaulders, and the Top Piece of Lord Valthalak's Amulet.",
               "Missões de Anthion Harmon (Stratholme, Dire Maul); botas, perneiras e espaldares Tier 0, e o Top Piece of Lord Valthalak's Amulet." } },
    { name = "Saving the Best for Last", slots = { "Head and chest", "Cabeça e peito" },
      need = { "Bodley's quests at Upper Blackrock Spire (Lord Valthalak); Tier 0 helm and breastplate. Honored with the Argent Dawn for the Hallowed Brazier.",
               "Missões de Bodley no Upper Blackrock Spire (Lord Valthalak); elmo e peitoral Tier 0. Honrado com a Argent Dawn para o Hallowed Brazier." } },
}

local ICON = 34
local LABEL_W = 104                -- the row names on the left
local CELL_H = ICON + 30           -- icon + two lines under it
local CHECK = "Interface\\RaidFrame\\ReadyCheck-Ready"
local STAR = "Interface\\Common\\FavoritesIcon"

local GetCount = (C_Item and C_Item.GetItemCount) or GetItemCount
local IsEquipped = (C_Item and C_Item.IsEquippedItem) or IsEquippedItem

-- 2 = worn, 1 = in bags or bank, nil = not yours
local function Have(id)
    local ok, worn = pcall(IsEquipped, id)
    if ok and worn then return 2 end
    local ok2, n = pcall(GetCount, id, true)
    if ok2 and type(n) == "number" and n > 0 then return 1 end
    return nil
end

local function Horde()
    return UnitFactionGroup and UnitFactionGroup("player") == "Horde"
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

local function SectionTitle(parent, text)
    local fs = Skin.Text(parent, "GameFontNormal")
    Skin.TitleFont(fs, 16)
    fs:SetTextColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3])
    fs:SetText(text)
    return fs
end

-- where a Tier 0 piece drops, short (the boss, or "trash") and long (the tooltip)
local function DropText(id)
    local IS = TRM.ItemSource
    if not (IS and IS.List) then return nil, nil end
    local ok, list = pcall(IS.List, IS, id, "drop")
    if not ok or type(list) ~= "table" or #list == 0 then return nil, nil end
    local boss
    for _, e in ipairs(list) do
        if not e.world and e.npc then boss = e.npc; break end
    end
    local long = {}
    for _, e in ipairs(list) do long[#long + 1] = IS.EntryText(e) end
    -- third value: a boss drops it (so it can be your farm target)
    return boss or L2("Trash drops", "Drop de trash"), long, boss ~= nil
end

-- the Tank % against what you wear in that slot (nil until the item is loaded)
local function TankPct(link)
    local C = TRM.SpecCompare
    if not (C and link) then return nil end
    local ok, r = pcall(C.Compare, C, link)
    if not ok or type(r) ~= "table" then return nil end
    for _, row in ipairs(r.rows or {}) do
        if row.key == "prot" then return row.pct end
    end
    return nil
end

-------------------------------------------------------------------------------
-- one piece
-------------------------------------------------------------------------------
local function MakeCell(parent)
    local c = CreateFrame("Button", nil, parent)
    c:SetSize(ICON + 20, CELL_H)
    c:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local holder = CreateFrame("Frame", nil, c)
    holder:SetSize(ICON, ICON)
    holder:SetPoint("TOP", 0, 0)
    c.border = Skin.Fill(holder, Skin.LINE[1], Skin.LINE[2], Skin.LINE[3], 1, "BACKGROUND")
    c.border:SetPoint("TOPLEFT", -2, 2)
    c.border:SetPoint("BOTTOMRIGHT", 2, -2)
    c.icon = holder:CreateTexture(nil, "ARTWORK")
    c.icon:SetAllPoints()
    c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    -- on the Button (it gets the mouse), over the icon
    c.hl = c:CreateTexture(nil, "HIGHLIGHT")
    c.hl:SetTexture(Skin.FLAT)
    c.hl:SetVertexColor(1, 0.95, 0.8, 0.16)
    c.hl:SetAllPoints(holder)
    c.check = holder:CreateTexture(nil, "OVERLAY")
    c.check:SetTexture(CHECK)
    c.check:SetSize(18, 18)
    c.check:SetPoint("BOTTOMRIGHT", 5, -5)
    c.star = holder:CreateTexture(nil, "OVERLAY")
    c.star:SetTexture(STAR)
    c.star:SetSize(16, 16)
    c.star:SetPoint("TOPLEFT", -5, 5)
    c.line1 = Skin.Text(c, "GameFontHighlightSmall", nil, "CENTER")
    c.line1:SetPoint("TOP", holder, "BOTTOM", 0, -5)
    c.line1:SetWordWrap(false)
    c.line2 = Skin.Text(c, "GameFontHighlightSmall", nil, "CENTER")
    c.line2:SetPoint("TOP", c.line1, "BOTTOM", 0, -2)
    c.line2:SetWordWrap(false)

    c:SetScript("OnClick", function(self, button)
        local id = self.id
        if not id then return end
        if self.link and IsModifiedClick("CHATLINK") and ChatEdit_InsertLink then
            ChatEdit_InsertLink(self.link)
        elseif self.link and IsModifiedClick("DRESSUP") and DressUpItemLink then
            DressUpItemLink(self.link)
        elseif button == "RightButton" then
            -- a Tier 0 boss becomes your farm target
            if self.farm and TRM.Wish and TRM.Wish.Farm then TRM.Wish:Farm(id) end
        elseif TRM.Wish then
            TRM.Wish:Toggle(id)
        end
    end)
    c:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if self.link then
            GameTooltip:SetHyperlink(self.link)      -- TRC's own lines (Regen / Tank) come with it
        else
            GameTooltip:SetText(self.name or (L2("Item ", "Item ") .. tostring(self.id)), 1, 1, 1)
            GameTooltip:AddLine(L2("Loading the item...", "Carregando o item..."), 0.6, 0.6, 0.6)
        end
        GameTooltip:AddLine(" ")
        if self.have == 2 then
            GameTooltip:AddLine(L2("You wear it", "Você está usando"), 0.3, 1, 0.45)
        elseif self.have == 1 then
            GameTooltip:AddLine(L2("In your bags or bank", "Nas suas bolsas ou banco"), 0.3, 1, 0.45)
        end
        if self.drops then
            for _, line in ipairs(self.drops) do GameTooltip:AddLine(line, 1, 0.82, 0, true) end
        end
        if self.stage then
            local s = STAGES[self.stage]
            GameTooltip:AddLine(string.format(L2("Stage %d: %s", "Etapa %d: %s"), self.stage, s.name), 1, 0.82, 0)
            GameTooltip:AddLine(L2("Turn in the Tier 0 piece of this slot and choose this version.",
                "Entregue a peça Tier 0 deste espaço e escolha esta versão."), 0.8, 0.8, 0.8, true)
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(TRM.Wish and TRM.Wish:Has(self.id)
            and L2("Click: remove from the wishlist", "Clique: tirar da lista de desejos")
            or L2("Click: add to the wishlist", "Clique: pôr na lista de desejos"), 0.5, 0.88, 0.6)
        if self.farm then
            GameTooltip:AddLine(L2("Right-click: make its boss your farm target", "Clique direito: o chefe vira seu alvo de farm"), 0.5, 0.88, 0.6)
        end
        GameTooltip:AddLine(L2("Ctrl-click: try it on", "Ctrl + clique: provar"), 0.5, 0.88, 0.6)
        GameTooltip:Show()
    end)
    c:SetScript("OnLeave", GameTooltip_Hide)
    return c
end

local function FillCell(c, id, set, slotIndex)
    c.id = id
    local GetInfo = TRM.API and TRM.API.GetItemInfo     -- the old global can be nil on this client
    local name, link, quality, tex
    if GetInfo then
        local ok, n, l, q, _, _, _, _, _, _, t = pcall(GetInfo, id)
        if ok then name, link, quality, tex = n, l, q, t end
    end
    if not name then BK.WaitItem(id) end
    c.name, c.link = name, link
    c.icon:SetTexture(tex or BK.ItemIconFor(id) or "Interface\\Icons\\INV_Misc_QuestionMark")
    c.have = Have(id)
    c.icon:SetDesaturated(not c.have)
    c.icon:SetAlpha(c.have and 1 or 0.72)
    local q = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    if q and c.have then
        c.border:SetVertexColor(q.r, q.g, q.b, 1)
    elseif q then
        c.border:SetVertexColor(q.r * 0.6, q.g * 0.6, q.b * 0.6, 1)
    else
        c.border:SetVertexColor(Skin.LINE[1], Skin.LINE[2], Skin.LINE[3], 1)
    end
    c.check:SetShown(c.have and true or false)
    c.star:SetShown(TRM.Wish and TRM.Wish:Has(id) or false)

    c.drops, c.stage, c.farm = nil, nil, false
    if set.key == "t0" then
        local short, long, boss = DropText(id)
        c.drops = long
        c.farm = boss and true or false
        c.line1:SetText(short or "?")
    else
        c.stage = STAGE_OF[slotIndex]
        c.line1:SetText(string.format(L2("Stage %d", "Etapa %d"), c.stage))
    end
    c.line1:SetTextColor(Skin.BEIGE_DIM[1], Skin.BEIGE_DIM[2], Skin.BEIGE_DIM[3])

    -- Tank % against what you wear (TRC's own weights)
    local pct = (c.have ~= 2) and TankPct(link) or nil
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

-------------------------------------------------------------------------------
-- the page
-------------------------------------------------------------------------------
local function BuildTiers(page)
    page.title = Skin.Text(page, "GameFontNormalLarge")
    page.title:SetPoint("TOPLEFT", 8, -6)
    page.title:SetText(L2("Tier 0 / 0.5 - warrior dungeon sets", "Tier 0 / 0.5 - conjuntos de masmorra do guerreiro"))
    page.hint = Skin.Text(page, "GameFontHighlightSmall")
    page.hint:SetPoint("TOPLEFT", 8, -28)
    page.hint:SetPoint("TOPRIGHT", -8, -28)
    page.hint:SetJustifyH("LEFT")
    page.hint:SetWordWrap(true)
    page.hint:SetTextColor(0.75, 0.70, 0.58)

    -- the grid
    local grid = Box(page)
    grid:SetPoint("TOPLEFT", 0, -58)
    grid:SetPoint("RIGHT", page, "RIGHT", 0, 0)
    grid:SetHeight(26 + #SETS * (CELL_H + 8) + 8)
    page.grid = grid
    page.heads, page.rows = {}, {}
    for i, s in ipairs(SLOTS) do
        local h = Skin.Text(grid, "GameFontNormalSmall", nil, "CENTER")
        h:SetTextColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3])
        page.heads[i] = h
        h.slot = s
    end
    for r, set in ipairs(SETS) do
        local row = { set = set, cells = {} }
        row.icon = grid:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(22, 22)
        row.icon:SetTexture(set.icon)
        row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        row.icon:SetPoint("TOPLEFT", 12, -(26 + (r - 1) * (CELL_H + 8) + 8))
        row.name = Skin.Text(grid, "GameFontNormal")
        row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 7, 1)
        row.name:SetTextColor(Skin.TEXT[1], Skin.TEXT[2], Skin.TEXT[3])
        row.sub = Skin.Text(grid, "GameFontHighlightSmall")
        row.sub:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -2)
        row.count = Skin.Text(grid, "GameFontHighlightSmall")
        row.count:SetPoint("TOPLEFT", row.icon, "BOTTOMLEFT", 0, -10)
        if r > 1 then
            row.sep = Skin.Hairline(grid, Skin.LINE, 0.9, "BORDER")
            row.sep:SetPoint("TOPLEFT", 10, -(26 + (r - 1) * (CELL_H + 8)))
            row.sep:SetPoint("TOPRIGHT", -10, -(26 + (r - 1) * (CELL_H + 8)))
            row.sep:SetHeight(1)
        end
        for i = 1, #SLOTS do row.cells[i] = MakeCell(grid) end
        page.rows[r] = row
    end

    -- the Tier 0.5 chain
    local chain = Box(page)
    chain:SetPoint("TOPLEFT", grid, "BOTTOMLEFT", 0, -10)
    chain:SetPoint("RIGHT", page, "RIGHT", 0, 0)
    page.chain = chain
    page.chainTitle = SectionTitle(chain, L2("The Tier 0.5 quest chain", "A corrente de missões do Tier 0.5"))
    page.chainTitle:SetPoint("TOPLEFT", 12, -10)
    page.chainInfo = Skin.Text(chain, "GameFontHighlightSmall")
    page.chainInfo:SetPoint("TOPLEFT", 12, -32)
    page.chainInfo:SetPoint("RIGHT", chain, "RIGHT", -12, 0)
    page.chainInfo:SetJustifyH("LEFT")
    page.chainInfo:SetWordWrap(true)
    page.stages = {}
    for i = 1, #STAGES do
        local s = {}
        s.num = Skin.Text(chain, "GameFontNormalLarge", nil, "CENTER")
        s.num:SetWidth(22)
        s.num:SetTextColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3])
        s.head = Skin.Text(chain, "GameFontNormal")
        s.head:SetJustifyH("LEFT")
        s.head:SetTextColor(Skin.TEXT[1], Skin.TEXT[2], Skin.TEXT[3])
        s.need = Skin.Text(chain, "GameFontHighlightSmall")
        s.need:SetJustifyH("LEFT")
        s.need:SetWordWrap(true)
        s.need:SetTextColor(Skin.BEIGE_DIM[1] + 0.12, Skin.BEIGE_DIM[2] + 0.12, Skin.BEIGE_DIM[3] + 0.12)
        s.done = Skin.Text(chain, "GameFontHighlightSmall", nil, "RIGHT")
        page.stages[i] = s
    end
    page.source = Skin.Text(chain, "GameFontDisableSmall")
    page.source:SetJustifyH("LEFT")
    page.source:SetWordWrap(true)
end

-- a stage counts as done when you have every slot of it in one of the two 0.5 sets
local function StageDone(stage)
    for i, st in ipairs(STAGE_OF) do
        if st == stage then
            if not (Have(SETS[2].ids[i]) or Have(SETS[3].ids[i])) then return false end
        end
    end
    return true
end

local function RefreshTiers(page)
    if not page.grid then return end
    local pt = TRM.db and TRM.db.lang == "pt"
    page.title:SetText(L2("Tier 0 / 0.5 - warrior dungeon sets", "Tier 0 / 0.5 - conjuntos de masmorra do guerreiro"))
    page.hint:SetText(L2("Green check: you have it. Star: on your wishlist. Click a piece to star it; right-click a Tier 0 piece to farm its boss. Tank %: against what you wear.",
        "Visto verde: você tem. Estrela: na lista de desejos. Clique numa peça para marcar; clique direito numa peça Tier 0 para farmar o chefe. Tanque %: contra o que você usa."))

    -- columns: the label, then 8 equal columns over the rest of the box
    local w = page.grid:GetWidth() or 0
    if w < 200 then w = page:GetWidth() or 0 end
    if w < 200 then w = 834 end                    -- not laid out yet: the page at the smallest window
    local colW = math.max(ICON + 10, (w - LABEL_W - 12) / #SLOTS)
    for i, h in ipairs(page.heads) do
        h:ClearAllPoints()
        h:SetPoint("TOP", page.grid, "TOPLEFT", LABEL_W + (i - 0.5) * colW, -9)
        h:SetWidth(colW - 4)
        h:SetText(pt and h.slot[2] or h.slot[1])
    end
    for r, row in ipairs(page.rows) do
        local set = row.set
        row.name:SetText(pt and set.label[2] or set.label[1])
        row.sub:SetText(pt and set.sub[2] or set.sub[1])
        row.sub:SetTextColor(set.tank and 0.45 or 0.75, set.tank and 0.8 or 0.7, set.tank and 1 or 0.58)
        local n = 0
        for i, c in ipairs(row.cells) do
            c:ClearAllPoints()
            c:SetPoint("TOP", page.grid, "TOPLEFT", LABEL_W + (i - 0.5) * colW, -(26 + (r - 1) * (CELL_H + 8) + 8))
            c:SetWidth(colW - 4)
            c.line1:SetWidth(colW - 6)
            c.line2:SetWidth(colW - 6)
            FillCell(c, set.ids[i], set, i)
            if c.have then n = n + 1 end
        end
        row.count:SetText(string.format("%d / %d", n, #SLOTS))
        row.count:SetTextColor(n == #SLOTS and 0.3 or 0.75, n == #SLOTS and 1 or 0.7, n == #SLOTS and 0.45 or 0.58)
    end

    -- the chain
    local horde = Horde()
    page.chainInfo:SetText(string.format(L2(
        "From level 58. Every stage starts and ends with %s. Each turn-in gives up the Tier 0 piece and lets you pick the Tank or the Damage version: read the stats before you choose, a stage can't be undone for free.",
        "A partir do nível 58. Toda etapa começa e termina com %s. Cada entrega troca a peça Tier 0 e deixa você escolher a versão Tanque ou Dano: leia os atributos antes, uma etapa não se desfaz de graça."),
        horde and "Mokvar (Grommash Hold, Orgrimmar)" or "Deliana (High Seat, Ironforge)"))
    local y = 32 + (page.chainInfo:GetStringHeight() or 24) + 10
    -- item names as the game client shows them (English)
    local samples = horde and "Silithus Venom Samples" or "Winterspring Blood Samples"
    -- the four stages in two columns (1 2 / 3 4): the page fits the smallest window
    local GAP = 18
    local chainW = page.chain:GetWidth() or 0
    if chainW < 200 then chainW = w end
    local colW = math.max(220, (chainW - 24 - GAP) / 2)
    local rowH = 0
    for i, s in ipairs(page.stages) do
        local st = STAGES[i]
        local col = (i - 1) % 2
        local x = 12 + col * (colW + GAP)
        s.num:ClearAllPoints()
        s.num:SetPoint("TOPLEFT", page.chain, "TOPLEFT", x - 4, -y + 2)
        s.num:SetText(tostring(i))
        s.head:ClearAllPoints()
        s.head:SetPoint("TOPLEFT", page.chain, "TOPLEFT", x + 24, -y)
        s.head:SetWidth(colW - 24 - 44)
        s.head:SetText(st.name .. "  |cffa09c92- " .. (pt and st.slots[2] or st.slots[1]) .. "|r")
        s.done:ClearAllPoints()
        s.done:SetPoint("TOPRIGHT", page.chain, "TOPLEFT", x + colW, -y)
        if StageDone(i) then
            s.done:SetText(L2("done", "feita"))
            s.done:SetTextColor(0.3, 1, 0.45)
        else
            s.done:SetText("")
        end
        s.need:ClearAllPoints()
        s.need:SetPoint("TOPLEFT", s.head, "BOTTOMLEFT", 0, -3)
        s.need:SetWidth(colW - 24)
        local need = pt and st.need[2] or st.need[1]
        if i == 1 then need = string.format(need, samples) end
        s.need:SetText(need)
        rowH = math.max(rowH, (s.head:GetStringHeight() or 14) + 3 + (s.need:GetStringHeight() or 14) + 12)
        if col == 1 or i == #page.stages then
            y = y + rowH
            rowH = 0
        end
    end
    page.source:ClearAllPoints()
    page.source:SetPoint("TOPLEFT", page.chain, "TOPLEFT", 12, -y)
    page.source:SetPoint("RIGHT", page.chain, "RIGHT", -12, 0)
    page.source:SetText(L2("Sources: the WoW Forever Tier 0.5 guides of warcrafttavern.com and guided.news; items and drops: TRC's item database (wowsims). Check the quest text in game.",
        "Fontes: guias de Tier 0.5 do WoW Forever da warcrafttavern.com e da guided.news; itens e drops: banco de itens do TRC (wowsims). Confira o texto da missão no jogo."))
    y = y + (page.source:GetStringHeight() or 14) + 12
    page.chain:SetHeight(y)
end

BK.BuildTiers = BuildTiers
BK.RefreshTiers = RefreshTiers

TRM.loadedFiles = TRM.loadedFiles or {}
TRM.loadedFiles["UI/Tabs/Tiers.lua"] = true
