-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local Skin = TRM.Skin
local BK = TRM.BookUI
local pages = BK.pages
local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

-------------------------------------------------------------------------------
-- Auction House page: Spirit / HP5 upgrades for sale (AH.lua does the scanning)
-------------------------------------------------------------------------------
local ahSelected = "deals"
local AH_SORTS = { { "value", "Best per gold" }, { "gain", "Biggest upgrade" }, { "price", "Cheapest" } }
local POOL_LABEL = {}
for _, row in ipairs(TRM.AH and TRM.AH.ROWS or {}) do POOL_LABEL[row.pool] = row.label end

-- The slot grid follows the character panel: left column, right column, and
-- the weapons along the bottom. Main hand joins one-hand and two-hand; Off Hand
-- is weapons only, and Shield has its own button.
local AH_PANEL = {
    left = { "Head", "Neck", "Shoulder", "Back", "Chest", "Wrist" },
    right = { "Hands", "Waist", "Legs", "Feet", "Finger", "Trinket" },
    bottom = { "MainHand", "OffHand", "Shield", "Ranged" },
}
local AH_COMBINED = { MainHand = { "OneHand", "TwoHand" }, OffHand = { "SecondaryHand" } }
local AH_LABEL = { MainHand = "Main Hand", OffHand = "Off Hand", Finger = "Rings", Trinket = "Trinkets" }
local AH_INV = { MainHand = 16, OffHand = 17 }
for _, row in ipairs(TRM.AH and TRM.AH.ROWS or {}) do
    AH_LABEL[row.pool] = AH_LABEL[row.pool] or row.label
    AH_INV[row.pool] = AH_INV[row.pool] or row.inv
end

local function FormatAgo(sec)
    if sec < 3600 then return string.format("%d min", math.max(1, math.floor(sec / 60))) end
    if sec < 86400 then return string.format("%d h", math.floor(sec / 3600)) end
    return string.format(L2("%d days", "%d dias"), math.floor(sec / 86400))
end

local function QualityOf(it)
    local qr, qg, qb, hex = 1, 1, 1, "ffffffff"
    if TRM.API.GetItemQualityColor then
        local r, g, b, h = TRM.API.GetItemQualityColor(it.quality or 1)
        if r then qr, qg, qb = r, g, b end
        hex = h or hex
    end
    return qr, qg, qb, hex
end

local function OfferTags(o)
    local tags = {}
    if o.best then tags[#tags + 1] = L2("|cff40ff40BEST DEAL|r", "|cff40ff40MELHOR OFERTA|r") end
    if o.live then tags[#tags + 1] = L2("|cff80c0ffAuctionator price|r", "|cff80c0ffpreço do Auctionator|r") end
    if TRM.AH.IsDeal(o) then tags[#tags + 1] = string.format(L2("|cffffd100%d%% under usual|r", "|cffffd100%d%% abaixo do normal|r"), o.dealPct) end
    if o.above then tags[#tags + 1] = L2("|cffff6d6dneeds lvl ", "|cffff6d6dprecisa do nível ") .. o.item.level .. "|r" end
    return table.concat(tags, "  ")
end

local function OfferTooltip(self)
    local o = self.offer
    if not o then return end
    local it = o.item
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if it.link then GameTooltip:SetHyperlink(it.link) else GameTooltip:AddLine(it.name or "?") end
    GameTooltip:AddLine(" ")
    GameTooltip:AddDoubleLine(L2("Buyout", "Arremate"), TRM.Money(o.price), 1, 0.82, 0, 1, 1, 1)
    if o.usual then
        GameTooltip:AddDoubleLine(L2("Usual price (earlier scans)", "Preço normal (varreduras anteriores)"), TRM.Money(o.usual), 1, 0.82, 0, 1, 1, 1)
    end
    GameTooltip:AddDoubleLine(L2("Upgrade over what you wear", "Melhoria sobre o que você usa"), string.format(L2("+%.1f score", "+%.1f de pontuação"), o.gain), 1, 0.82, 0, 0.3, 1, 0.5)
    GameTooltip:AddDoubleLine(L2("Upgrade per gold", "Melhoria por ouro"), string.format("%.1f", o.ratio), 1, 0.82, 0, 1, 1, 1)
    if it.source then GameTooltip:AddDoubleLine(L2("Source", "Fonte"), TRM.Translate(it.source), 1, 0.82, 0, 1, 1, 1) end
    GameTooltip:AddLine(L2("|cffffd100Click:|r find it in the auction house (Buy tab)", "|cffffd100Clique:|r procurar na casa de leilões (aba Comprar)"), 1, 1, 1)
    GameTooltip:AddLine(L2("|cffffd100Shift-click:|r link it in chat", "|cffffd100Shift-clique:|r colocar o link no chat"), 1, 1, 1)
    GameTooltip:Show()
end

local function BuildAH(page)
    page.scanBtn = Skin.Button(page, "Scan AH", 100, 22, function()
        if IsShiftKeyDown() then TRM.AH:Start(true) else TRM.AH:Start() end
    end, L2("Full scan of the auction house (one per 15 minutes).\nWithin that wait it re-reads the last scan.\nShift-click: try a new scan anyway.",
        "Varredura completa da casa de leilões (uma a cada 15 minutos).\nNesse intervalo, relê a última varredura.\nShift-clique: tentar uma nova varredura mesmo assim."))
    page.scanBtn:SetPoint("TOPLEFT", 8, -4)
    page.status = Skin.Text(page, "GameFontHighlightSmall")
    page.status:SetPoint("LEFT", page.scanBtn, "RIGHT", 10, 0)
    page.status:SetPoint("RIGHT", page, "RIGHT", -8, 0)
    page.status:SetWordWrap(false)
    Skin.HoverText(page.status)

    local sortLabel = Skin.Text(page, "GameFontNormalSmall")
    sortLabel:SetPoint("TOPLEFT", 10, -36)
    sortLabel:SetText("Sort:")
    page.sortBtns = {}
    local prev = sortLabel
    for _, d in ipairs(AH_SORTS) do
        local b = Skin.Button(page, d[2], 104, 18, function()
            TRM.db.ahSort = d[1]
            TRM:RefreshAHTab()
        end)
        b:SetPoint("LEFT", prev, "RIGHT", 4, 0)
        b.key = d[1]
        page.sortBtns[#page.sortBtns + 1] = b
        prev = b
    end
    page.aheadBtn = Skin.Button(page, "Up to +5 levels", 104, 18, function()
        TRM.db.ahAhead = not TRM.db.ahAhead
        TRM:RefreshAHTab()
    end, L2("Also list items you can wear within the next 5 levels", "Listar também os itens que você poderá usar nos próximos 5 níveis"))
    page.aheadBtn:SetPoint("LEFT", prev, "RIGHT", 12, 0)
    local priceLabel = Skin.Text(page, "GameFontNormalSmall")
    priceLabel:SetPoint("LEFT", page.aheadBtn, "RIGHT", 14, 0)
    priceLabel:SetText("Max price:")
    local box = CreateFrame("EditBox", nil, page, "InputBoxTemplate")
    box:SetSize(56, 20)
    box:SetPoint("LEFT", priceLabel, "RIGHT", 10, 0)
    box:SetAutoFocus(false)
    box:SetNumeric(true)
    box:SetMaxLetters(6)
    local function save(self)
        TRM.db.ahMaxPrice = tonumber(self:GetText()) or 0
        self:ClearFocus()
        TRM:RefreshAHTab()
    end
    box:SetScript("OnEnterPressed", save)
    box:SetScript("OnEditFocusLost", function(self)
        TRM.db.ahMaxPrice = tonumber(self:GetText()) or 0
    end)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    page.priceBox = box
    local gold = Skin.Text(page, "GameFontHighlightSmall")
    gold:SetPoint("LEFT", box, "RIGHT", 4, 0)
    gold:SetText("|cffffd700gold|r  |cff9c9c9c(0 = no limit)|r")
    -- which armor types to list (the same switches as Spirit Gear), on the top
    -- row at the right: after the price filters it ran past the window edge
    page.armorBar = BK.ArmorToggles(page, function() TRM:RefreshAHTab() end)
    page.armorBar:SetPoint("TOPRIGHT", page, "TOPRIGHT", -8, -5)
    page.status:SetPoint("RIGHT", page.armorBar, "LEFT", -10, 0)

    -- left: best upgrade per slot, laid out like the character panel (left
    -- column, right column, weapons along the bottom); Deals has its own button
    local left = Skin.Inset(page)
    left:SetPoint("TOPLEFT", 4, -60)
    left:SetPoint("BOTTOMLEFT", 4, 4)
    left:SetWidth(480)
    local lt = Skin.Text(left, "GameFontNormal")
    lt:SetPoint("TOPLEFT", 10, -9)
    lt:SetText("Best upgrade per slot")
    page.dealsBtn = Skin.Button(left, "Deals", 120, 20, function()
        ahSelected = "deals"
        TRM:RefreshAHTab()
    end, L2("The best value in every slot, and items far under their usual price", "O melhor custo-benefício em cada espaço, e itens bem abaixo do preço normal"))
    page.dealsBtn:SetPoint("TOPRIGHT", -8, -5)
    page.cells = {}
    local colW = (480 - 24) / 2
    local cells = {}
    for i, key in ipairs(AH_PANEL.left) do cells[#cells + 1] = { key = key, x = 8, y = -32 - (i - 1) * 44, w = colW } end
    for i, key in ipairs(AH_PANEL.right) do cells[#cells + 1] = { key = key, x = 16 + colW, y = -32 - (i - 1) * 44, w = colW } end
    -- weapons: two rows of two, as wide as the slots above (names and prices fit)
    for i, key in ipairs(AH_PANEL.bottom) do
        local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
        cells[#cells + 1] = { key = key, x = 8 + col * (colW + 8), y = -32 - 6 * 44 - 10 - row * 44, w = colW }
    end
    for i, k in ipairs(cells) do
        local c = Skin.ItemRow(left, 40)
        c:SetPoint("TOPLEFT", k.x, k.y)
        c:SetWidth(k.w)
        c.key, c.label, c.inv = k.key, AH_LABEL[k.key] or k.key, AH_INV[k.key]
        c:SetScript("OnClick", function(self)
            ahSelected = self.key
            TRM:RefreshAHTab()
        end)
        c:SetScript("OnEnter", function(self)
            if self.offer and self.key ~= "deals" then OfferTooltip(self) end
        end)
        c:SetScript("OnLeave", GameTooltip_Hide)
        -- the shopping list: checked slots add up in the total below
        local chk = CreateFrame("CheckButton", nil, c.fg, "UICheckButtonTemplate")
        chk:SetSize(18, 18)
        chk:SetPoint("BOTTOMLEFT", c.icon, "BOTTOMLEFT", -6, -6)
        chk:SetFrameLevel(c.fg:GetFrameLevel() + 3)
        chk:SetScript("OnClick", function(self)
            TRM.char.ahSkip = TRM.char.ahSkip or {}
            TRM.char.ahSkip[c.key] = (not self:GetChecked()) or nil
            TRM:RefreshAHTab()
        end)
        chk:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(L2("Count this slot in the shopping total", "Contar este espaço no total de compras"), 1, 1, 1)
            GameTooltip:Show()
        end)
        chk:SetScript("OnLeave", GameTooltip_Hide)
        c.check = chk
        page.cells[i] = c
    end

    -- the total: what buying every checked upgrade would cost
    local cart = CreateFrame("Frame", nil, left, Skin.TEMPLATE)
    -- the full width of the panel, under the two weapon rows (cells end at -32 - 7*44 - 10 - 40)
    local cartTop = -32 - 7 * 44 - 10 - 40 - 14
    cart:SetPoint("TOPLEFT", left, "TOPLEFT", 8, cartTop)
    cart:SetPoint("TOPRIGHT", left, "TOPRIGHT", -8, cartTop)
    cart:SetHeight(62)
    if cart.SetBackdrop then
        Skin.Rounded(cart, 6)
        cart:SetBackdropColor(Skin.BEIGE_DEEP[1], Skin.BEIGE_DEEP[2], Skin.BEIGE_DEEP[3], 1)
        cart:SetBackdropBorderColor(Skin.CARD_EDGE[1], Skin.CARD_EDGE[2], Skin.CARD_EDGE[3], 1)
    end
    cart.total = cart:CreateFontString(nil, "OVERLAY")
    Skin.TitleFont(cart.total, 17)
    cart.total:SetPoint("TOPLEFT", 12, -10)
    cart.total:SetPoint("RIGHT", -140, 0)
    cart.total:SetJustifyH("LEFT")
    cart.total:SetWordWrap(false)
    cart.total:SetTextColor(Skin.INK[1], Skin.INK[2], Skin.INK[3])
    cart.total:SetShadowOffset(0, 0)
    cart.sub = cart:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    Skin.Restyle(cart.sub, "GameFontHighlightSmall")
    cart.sub:SetPoint("TOPLEFT", cart.total, "BOTTOMLEFT", 0, -5)
    cart.sub:SetPoint("RIGHT", -140, 0)
    cart.sub:SetJustifyH("LEFT")
    cart.sub:SetWordWrap(false)
    cart.sub:SetTextColor(Skin.INK_DIM[1], Skin.INK_DIM[2], Skin.INK_DIM[3])
    cart.sub:SetShadowOffset(0, 0)
    local function SetAll(on)
        TRM.char.ahSkip = {}
        if not on then
            for _, c in ipairs(page.cells) do TRM.char.ahSkip[c.key] = true end
        end
        TRM:RefreshAHTab()
    end
    cart.all = Skin.Button(cart, "All", 58, 20, function() SetAll(true) end, L2("Check every slot", "Marcar todos os espaços"))
    cart.all:SetPoint("TOPRIGHT", -72, -10)
    cart.none = Skin.Button(cart, "None", 58, 20, function() SetAll(false) end, L2("Uncheck every slot", "Desmarcar todos os espaços"))
    cart.none:SetPoint("LEFT", cart.all, "RIGHT", 4, 0)
    -- Auctionator shopping list of the checked upgrades (only when it's installed)
    cart.shop = Skin.Button(cart, L2("Shopping list", "Lista de compras"), 120, 20, function() TRM:CartShoppingList(page) end,
        L2("Make an Auctionator shopping list with the checked upgrades", "Criar uma lista de compras do Auctionator com as melhorias marcadas"))
    cart.shop:SetPoint("BOTTOMRIGHT", -8, 8)
    cart.shop:SetPrimary(true)
    page.cart = cart

    -- right: every option for the chosen slot (or all deals)
    page.listTitle = Skin.Text(page, "GameFontNormal")
    page.listTitle:SetPoint("TOPLEFT", 498, -64)
    page.listTitle:SetPoint("RIGHT", -8, 0)
    page.list = Skin.List(page, 36, 8, function(parent)
        local r = Skin.ItemRow(parent, 36)
        r:SetScript("OnEnter", OfferTooltip)
        r:SetScript("OnLeave", GameTooltip_Hide)
        r:SetScript("OnClick", function(self)
            local o = self.offer
            if not o then return end
            if IsModifiedClick("CHATLINK") and o.item.link and ChatEdit_InsertLink then
                ChatEdit_InsertLink(o.item.link)
                return
            end
            TRM.AH:Search(o.item)
        end)
        return r
    end, function(r, o)
        r.offer = o
        local it = o.item
        r:SetStar(it.id)
        r.bar:SetValue((page.maxRatio or 0) > 0 and o.ratio / page.maxRatio or 0)
        if TRM.AH.IsDeal(o) then
            r.bar:SetStatusBarColor(1, 0.82, 0, 0.25)
        elseif o.best then
            r.bar:SetStatusBarColor(0.25, 1, 0.25, 0.2)
        else
            r.bar:SetStatusBarColor(Skin.ACCENT[1], Skin.ACCENT[2], Skin.ACCENT[3], 0.12)
        end
        local qr, qg, qb, hex = QualityOf(it)
        r.icon:SetTexture(it.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        r.icon:SetDesaturated(false)
        r.iconBorder:SetVertexColor(qr, qg, qb, 1)
        r.left:SetText(string.format("|c%s%s|r", hex, it.name or "?"))
        local parts = { string.format(L2("lvl %s%d", "nível %s%d"), it.estimated and "~" or "", it.level) }
        if page.showSlot then parts[#parts + 1] = TRM.Translate(POOL_LABEL[o.pool] or o.pool) end
        local tags = OfferTags(o)
        if tags ~= "" then parts[#parts + 1] = tags end
        r.sub:SetText(table.concat(parts, "  -  "))
        r.right:SetText(TRM.Money(o.price))
        local st = { string.format("|cff3fe08a+%.0f|r", o.gain) }
        if it.spi > 0 then st[#st + 1] = it.spi .. L2(" spi", " de Espírito") end
        if it.hp5 > 0 then st[#st + 1] = it.hp5 .. " hp5" end
        r.right2:SetText(table.concat(st, "  "))
    end)
    page.list:SetPoint("TOPLEFT", 494, -84)
    page.list:SetPoint("BOTTOMRIGHT", -8, 48)
    local legend = Skin.Text(page, "GameFontDisableSmall")
    legend:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 494, 6)
    legend:SetPoint("RIGHT", -8, 0)
    legend:SetText(L2("|cff40ff40BEST DEAL|r most upgrade per gold   -   |cffffd100Gold|r under its usual price   -   Click: find in AH",
        "|cff40ff40MELHOR OFERTA|r mais melhoria por ouro   -   |cffffd100Dourado|r abaixo do preço normal   -   Clique: procurar no leilão"))
end

-- Offers for one cell: Deals, one gear slot, or a weapon cell that joins two.
local function PanelList(res, key, sort)
    if key == "deals" then
        table.sort(res.deals, sort)      -- the Sort buttons apply to Deals too
        return res.deals
    end
    local pools = AH_COMBINED[key]
    if not pools then return res.byPool[key] or {} end
    local out = {}
    for _, pool in ipairs(pools) do
        for _, o in ipairs(res.byPool[pool] or {}) do out[#out + 1] = o end
    end
    table.sort(out, sort)
    return out
end

-- Makes an Auctionator shopping list with the best offer of every checked slot.
function TRM:CartShoppingList(page)
    if not self.AH:AuctionatorInstalled() then return end
    local res = self.AH:Results()
    local sort = self.AH.SORTS[self.db.ahSort or "value"] or self.AH.SORTS.value
    local skip = self.char.ahSkip or {}
    local names, seen = {}, {}
    for _, c in ipairs(page.cells) do
        if not skip[c.key] then
            local top = PanelList(res, c.key, sort)[1]
            if top and top.item.name and not seen[top.item.name] then
                seen[top.item.name] = true
                names[#names + 1] = top.item.name
            end
        end
    end
    if #names == 0 then
        self:Print(L2("Check a slot with an upgrade for sale first.", "Marque primeiro um espaço com uma melhoria à venda."))
        return
    end
    local ok, err = pcall(Auctionator.API.v1.CreateShoppingList, "TrollRegenCompanion", "Troll Regen Companion", names)
    if ok then
        self:Print(string.format(L2("Shopping list made in Auctionator: %d items. Open Auctionator > Shopping.",
            "Lista de compras criada no Auctionator: %d itens. Abra Auctionator > Shopping."), #names))
    else
        self:Print(L2("Auctionator couldn't make the list (", "O Auctionator não conseguiu criar a lista (") .. tostring(err) .. ").")
    end
end

local function RefreshAH(page)
    local AH = TRM.AH
    local s = AH:Saved()
    local status = AH.status
    if not status then
        if s.time then
            status = string.format(L2("Last scan %s ago  -  %d Spirit / HP5 items for sale%s", "Última varredura há %s  -  %d itens de Espírito / HP5 à venda%s"),
                FormatAgo(time() - s.time), #s.items, s.source and ("  |cff9c9c9c(" .. TRM.Translate(s.source) .. ")|r") or "")
        else
            status = L2("No scan yet: open the auction house and press Scan AH.", "Nenhuma varredura ainda: abra a casa de leilões e clique em Escanear leilão.")
        end
        if not AH.open then status = status .. L2("  |cff9c9c9c- auction house closed|r", "  |cff9c9c9c- casa de leilões fechada|r") end
    end
    page.status:SetText(status)
    page.scanBtn:SetEnabled(AH.open and not AH:Busy())
    local sortKey = TRM.db.ahSort or "value"
    for _, b in ipairs(page.sortBtns) do b:SetSelected(b.key == sortKey) end
    page.aheadBtn:SetSelected(TRM.db.ahAhead and true or false)
    if not page.priceBox:HasFocus() then page.priceBox:SetText(tostring(TRM.db.ahMaxPrice or 0)) end

    local res = AH:Results()
    local sort = AH.SORTS[sortKey] or AH.SORTS.value
    for _, list in pairs(res.byPool) do table.sort(list, sort) end

    page.dealsBtn:SetText(string.format(L2("Deals (%d)", "Ofertas (%d)"), #res.deals))
    page.dealsBtn:SetSelected(ahSelected == "deals")
    page.cart.shop:SetShown(AH:AuctionatorInstalled())
    local skip = TRM.char.ahSkip or {}
    local cartN, cartPrice, cartGain, cartSpi, seenItem = 0, 0, 0, 0, {}
    for _, c in ipairs(page.cells) do
        local list = PanelList(res, c.key, sort)
        local top = list[1]
        local selected = c.key == ahSelected
        -- shopping total: every checked slot's best offer (an item counted once)
        c.check:SetShown(top ~= nil)
        c.check:SetChecked(not skip[c.key])
        if top and not skip[c.key] then
            local id = top.item.link or top.item.id
            if not seenItem[id] then
                seenItem[id] = true
                cartN = cartN + 1
                cartPrice = cartPrice + (top.price or 0)
                cartGain = cartGain + (top.gain or 0)
                cartSpi = cartSpi + (top.item.spi or 0)
            end
        end
        if c.SetBackdropBorderColor then
            if selected then
                c:SetBackdropBorderColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3], 1)
            else
                c:SetBackdropBorderColor(Skin.ROW_EDGE[1], Skin.ROW_EDGE[2], Skin.ROW_EDGE[3], 1)
            end
        end
        c.bar:SetValue(0)
        if top then
            c.offer = top
            local qr, qg, qb, hex = QualityOf(top.item)
            c.icon:SetTexture(top.item.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
            c.icon:SetDesaturated(false)
            c.iconBorder:SetVertexColor(qr, qg, qb, 1)
            c.left:SetText(TRM.Translate(c.label) .. (AH.IsDeal(top) and L2("  |cffffd100DEAL|r", "  |cffffd100OFERTA|r") or ""))
            c.sub:SetText(string.format("|c%s%s|r", hex, top.item.name or "?"))
            c.right:SetText(TRM.Money(top.price))
            c.right2:SetText(string.format("|cff3fe08a+%.0f|r", top.gain))
        else
            c.offer = nil
            c.icon:SetTexture(GetInventoryItemTexture("player", c.inv) or "Interface\\PaperDoll\\UI-Backpack-EmptySlot")
            c.icon:SetDesaturated(true)
            c.iconBorder:SetVertexColor(0.3, 0.3, 0.3, 1)
            c.left:SetText("|cff9c9c9c" .. TRM.Translate(c.label) .. "|r")
            c.sub:SetText("no upgrade for sale")
            c.right:SetText("")
            c.right2:SetText("")
        end
    end

    -- the estimate for what you checked
    local cart = page.cart
    local pt = TRM.db.lang == "pt"
    if cartN > 0 then
        cart.total:SetText(string.format(pt and "Comprar os marcados: %s" or "Buy the checked: %s", TRM.Money(cartPrice)))
        cart.sub:SetText(string.format(pt and "%d itens  -  +%.0f de pontuação  -  %d de Espírito nos itens  (preços da última varredura)"
            or "%d items  -  +%.0f score  -  %d Spirit on them  (prices from your last scan)", cartN, cartGain, cartSpi))
    else
        cart.total:SetText(pt and "Nada marcado" or "Nothing checked")
        cart.sub:SetText(pt and "Marque os espaços acima para somar o que você gastaria." or "Check the slots above to add up what you'd spend.")
    end
    cart.all:SetText(pt and "Todos" or "All")
    cart.none:SetText(pt and "Nenhum" or "None")

    local list = PanelList(res, ahSelected, sort)
    page.showSlot = ahSelected == "deals" or AH_COMBINED[ahSelected] ~= nil
    local maxRatio = 0
    for _, o in ipairs(list) do if o.ratio > maxRatio then maxRatio = o.ratio end end
    page.maxRatio = maxRatio
    local title = ahSelected == "deals" and L2("Deals", "Ofertas")
        or (L2("Upgrades for sale: ", "Melhorias à venda: ") .. TRM.Translate(AH_LABEL[ahSelected] or POOL_LABEL[ahSelected] or ahSelected))
    if res.pending > 0 then title = title .. string.format(L2("  |cff9c9c9c(loading %d items...)|r", "  |cff9c9c9c(carregando %d itens...)|r"), res.pending) end
    page.listTitle:SetText(title)
    page.list.items = list
    page.list:Refresh()

    -- items the game hadn't sent yet: look again shortly
    if res.pending > 0 and not page.retry then
        page.retry = true
        C_Timer.After(2, function()
            page.retry = nil
            TRM:RefreshAHTab()
        end)
    end
end

function TRM:RefreshAHTab()
    if BK.book and BK.book:IsShown() and BK.book.current == "ah" then
        self:Safe("auction tab", RefreshAH, pages.ah)
    end
end

-- what the window and the other tabs call
BK.BuildAH = BuildAH
BK.RefreshAH = RefreshAH
