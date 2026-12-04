-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local Skin = TRM.Skin
local BK = TRM.BookUI
local ShowLink = BK.ShowLink

local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end
local SLOT_PT = {
    Head = "Cabeça", Neck = "Pescoço", Shoulder = "Ombros", Back = "Costas", Chest = "Peito", Wrist = "Pulsos",
    Hands = "Mãos", Waist = "Cintura", Legs = "Pernas", Feet = "Pés", Rings = "Anéis", Trinkets = "Berloques",
    ["One-Hand"] = "Uma mão", ["Two-Hand"] = "Duas mãos", ["Off Hand"] = "Mão secundária", Shield = "Escudo",
    Ranged = "À distância", Other = "Outros",
}

-------------------------------------------------------------------------------
-- (1.8.3) Items the game hasn't sent yet: asked for, and the open page is
-- redrawn once one of them arrives (it used to stay "item 12345" with a "?").
-------------------------------------------------------------------------------
-- waitItems[id]: when it was asked for, or "failed" when the game said it has
-- no such item (never asked again: no endless redraws)
local waitItems = {}
local RETRY = 10
function BK.WaitItem(id)
    if type(id) ~= "number" then return end
    local w = waitItems[id]
    if w == "failed" or (w and GetTime() - w < RETRY) then return end
    waitItems[id] = GetTime()
    if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
end

-- (2.1.0) true once the game said it has no such item (stop counting it as loading)
function BK.ItemFailed(id)
    return waitItems[id] == "failed"
end

local redrawSoon = false
function TRM:OnBookItemInfo(id, success)
    if not (id and waitItems[id]) or waitItems[id] == "failed" then return end
    if success == false then
        waitItems[id] = "failed"
        return
    end
    waitItems[id] = nil
    if redrawSoon or not (C_Timer and C_Timer.After) then return end
    redrawSoon = true
    C_Timer.After(0.3, function()
        redrawSoon = false
        TRM:RefreshBook()
    end)
end

-- the item's icon even before the game sent the item (it's in the client)
function BK.ItemIconFor(id)
    local get = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
    local ok, icon = false, nil
    if get and id then ok, icon = pcall(get, id) end
    return ok and icon or nil
end

-------------------------------------------------------------------------------
-- Wishlist: starred items, where they drop, their auction price, and Farm.
-------------------------------------------------------------------------------
local function BuildWishlist(page)
    local title = Skin.Text(page, "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 8, -6)
    title:SetText(L2("Wishlist", "Lista de desejos"))
    page.hint = Skin.Text(page, "GameFontHighlightSmall")
    -- (1.9.5) its own line under the title, wrapped at the page width (PT is longer)
    page.hint:SetPoint("TOPLEFT", 8, -28)
    page.hint:SetPoint("TOPRIGHT", -8, -28)
    page.hint:SetJustifyH("LEFT")
    page.hint:SetWordWrap(true)
    page.hint:SetTextColor(0.75, 0.70, 0.58)
    page.hint:SetText(L2("Star items anywhere (click the star or right-click the row). Farm: the boss becomes your target. Map: opens the quest's zone.",
        "Marque itens em qualquer lugar (clique na estrela ou com o botão direito na linha). Farmar: o chefe vira seu alvo. Mapa: abre a zona da missão."))

    page.list = Skin.List(page, 44, 10, function(parent)
        local r = Skin.ItemRow(parent, 44)
        -- Farm (boss drop) or Map (quest reward: (2.2.0) opens its zone)
        r.go = Skin.Button(r.fg, L2("Farm", "Farmar"), 64, 22, function(btn)
            if btn.quest then
                TRM.Quest:ShowOnMap(btn.quest)
            elseif btn.id then
                TRM.Wish:Farm(btn.id)
            end
        end)
        r.go:SetPoint("RIGHT", r, "RIGHT", -10, 0)
        r.go:HookScript("OnEnter", function(btn)
            GameTooltip:SetOwner(btn, "ANCHOR_TOP")
            GameTooltip:SetText(btn.quest and L2("Open the quest's zone on your world map", "Abre a zona da missão no seu mapa-múndi")
                or L2("Make the boss that drops it your farm target", "Torna o chefe que dropa o item o seu alvo de farm"), 1, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        -- Wowhead: the quest's page, to read player comments and tips
        r.web = Skin.Button(r.fg, "Wowhead", 76, 22, function(btn)
            if btn.quest then ShowLink(TRM.Quest.WowheadURL(btn.quest), btn) end
        end)
        r.web:SetPoint("RIGHT", r.go, "LEFT", -6, 0)
        r.web:HookScript("OnEnter", function(btn)
            GameTooltip:SetOwner(btn, "ANCHOR_TOP")
            GameTooltip:SetText(L2("The quest on Wowhead (copy the link): player comments and tips. Classic data - WoW Forever can differ.",
                "A missão no Wowhead (copie o link): comentários e dicas de jogadores. Dados do Classic - o WoW Forever pode ser diferente."), 1, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        r.right:ClearAllPoints()
        r.right:SetPoint("TOPRIGHT", r.web, "TOPLEFT", -10, 0)
        r.right2:ClearAllPoints()
        r.right2:SetPoint("BOTTOMRIGHT", r.web, "BOTTOMLEFT", -10, -2)
        r:SetScript("OnClick", function(self, button)
            if self.link and IsModifiedClick("CHATLINK") and ChatEdit_InsertLink then
                ChatEdit_InsertLink(self.link)
            elseif self.link and IsModifiedClick("DRESSUP") and DressUpItemLink then
                DressUpItemLink(self.link)      -- (2.3.1) ctrl-click tries it on
            elseif button ~= "RightButton" and self.deal then
                -- (1.8.8) for sale now: the deal opens in Spirit Watch
                TRM:SWOpen(self.deal)
            end
        end)
        r:SetScript("OnEnter", function(self)
            if not self.itemId then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if self.link then
                GameTooltip:SetHyperlink(self.link)
            else
                -- (2.3.1) not loaded yet: its name, or a loading line
                GameTooltip:AddLine(self.itemName or L2("Loading the item...", "Carregando o item..."), 1, 1, 1)
                if self.itemName then GameTooltip:AddLine(L2("Loading the item...", "Carregando o item..."), 0.6, 0.6, 0.6) end
            end
            if self.deal then
                GameTooltip:AddLine(L2("Click: open the deal in Spirit Watch", "Clique: abrir o negócio no Spirit Watch"), 0.5, 0.88, 0.6)
            end
            if self.gotId then
                GameTooltip:AddLine(L2("Shift+right-click: still need it", "Shift + clique direito: ainda preciso"), 0.5, 0.88, 0.6)
            end
            -- the quest behind it and its zone ((2.2.0) TRC's item database:
            -- no giver, level or objectives there)
            local q = self.quest
            if q then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine(string.format(L2("Quest: %s", "Missão: %s"), q.name), 1, 0.82, 0)
                local where = TRM.Quest.Where(q)
                if where then GameTooltip:AddLine(L2("Zone: ", "Zona: ") .. where, 1, 1, 1, true) end
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine(L2("Quest data: TRC's item database (wowsims)", "Dados de missões: banco de itens do TRC (wowsims)"), 0.5, 0.5, 0.5)
            end
            GameTooltip:AddLine(L2("Right-click: remove", "Clique direito: remover"), 0.7, 0.7, 0.7)   -- (2.3.1)
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", GameTooltip_Hide)
        -- (1.9.4) Shift+right-click on a "Got it" row: still need it. Any other
        -- right-click keeps the star toggle from Skin.ItemRow.
        local skinUp = r:GetScript("OnMouseUp")
        r:SetScript("OnMouseUp", function(self, button)
            if button == "RightButton" and IsShiftKeyDown() and self.gotId then
                TRM.Wish:Unget(self.gotId)
                return
            end
            if skinUp then skinUp(self, button) end
        end)
        return r
    end, function(r, e)
        -- a slot header ("Head  2 items"): a quiet line, no icon or buttons
        local isHeader = e.header ~= nil
        r.icon:SetShown(not isHeader)
        r.iconBorder:SetShown(not isHeader)
        r.sub:SetShown(not isHeader)
        r.right:SetShown(not isHeader)
        r.right2:SetShown(not isHeader)
        r.bar:SetShown(not isHeader)
        if r.SetBackdropColor then
            if isHeader then
                r:SetBackdropColor(0, 0, 0, 0)
                r:SetBackdropBorderColor(0, 0, 0, 0)
            else
                r:SetBackdropColor(Skin.IRON_2[1], Skin.IRON_2[2], Skin.IRON_2[3], 0.97)
                r:SetBackdropBorderColor(Skin.ROW_EDGE[1], Skin.ROW_EDGE[2], Skin.ROW_EDGE[3], 1)
            end
        end
        if isHeader then
            r.link, r.quest, r.deal, r.gotId, r.itemId, r.itemName = nil, nil, nil, nil, nil, nil
            r:SetStar(nil)
            r.go:Hide()
            r.web:Hide()
            r.left:ClearAllPoints()
            r.left:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 6, 6)
            r.left:SetPoint("RIGHT", r, "RIGHT", -8, 0)
            r.left:SetText(string.format(L2("%s%s|r  |cffa09d97%d item%s|r", "%s%s|r  |cffa09d97%d ite%s|r"), Skin.HEX.accent, L2(e.header, SLOT_PT[e.header] or e.header), e.n,
                L2(e.n > 1 and "s" or "", e.n > 1 and "ns" or "m")))
            r.light:SetShown(false)
            if not r.rule then
                r.rule = Skin.Hairline(r, Skin.LINE, 1, "ARTWORK")
                r.rule:SetPoint("BOTTOMLEFT", 6, 2)
                r.rule:SetPoint("BOTTOMRIGHT", -6, 2)
            end
            r.rule:Show()
            return
        end
        if r.rule then r.rule:Hide() end
        r.light:SetShown(true)
        r.left:ClearAllPoints()
        r.left:SetPoint("TOPLEFT", r, "TOPLEFT", 7 + (44 - 12) + 9, -5)
        r.left:SetPoint("RIGHT", r.right, "LEFT", -8, 0)
        local name, link, quality, iLevel, reqLevel, _, _, _, _, icon = TRM.API.GetItemInfo(e.id)
        if not name then
            BK.WaitItem(e.id)
            local byID = C_Item and C_Item.GetItemNameByID
            local ok, n = false, nil
            if byID then ok, n = pcall(byID, e.id) end
            name = ok and n or nil
        end
        r.link = link
        r.itemId, r.itemName = e.id, name     -- (2.3.1) for the tooltip of an item not loaded yet
        r.gotId = e.got and e.id or nil     -- (1.9.4) for "still need it"
        r:SetStar(e.id)
        r.bar:SetValue(0)
        r.icon:SetTexture(icon or BK.ItemIconFor(e.id) or "Interface\\Icons\\INV_Misc_QuestionMark")
        r.icon:SetDesaturated(false)
        local hex, qr, qg, qb = "ffffffff", 1, 1, 1
        if quality and TRM.API.GetItemQualityColor then
            local cr, cg, cb, h = TRM.API.GetItemQualityColor(quality)
            if cr then qr, qg, qb = cr, cg, cb end
            hex = h or hex
        end
        r.iconBorder:SetVertexColor(qr, qg, qb, 1)
        r.left:SetText(string.format("|c%s%s|r", hex, name or ("item " .. e.id)))
        local boss, dungeon, source = TRM.Wish:DropFor(e.id)
        -- a quest reward ((2.2.0) TRC's item database): the quest and its zone
        local quest = not boss and TRM.Quest and TRM.Quest:ForItem(e.id)[1] or nil
        r.quest = quest
        -- (1.8.9) a quartermaster's reward: the standing it needs and the vendor
        local rep = not boss and not quest and TRM.Rep and TRM.Rep:ForItem(e.id) or nil
        local repLine
        if rep then
            local need, at = TRM.Rep.Lines(rep)
            repLine = need .. (at and (" - " .. at) or "")
        end
        local where = boss and string.format("%s, %s", boss.name, dungeon.name)
            or (quest and TRM.Quest.Line(quest)) or repLine or source
            or (TRM.ItemSource and TRM.ItemSource:Text(e.id))           -- (2.2.0) crafted, a vendor, a drop elsewhere...
            or L2("drop not known yet", "drop ainda desconhecido")
        local lvl = (iLevel or reqLevel) and TRM.EstimateLevel(iLevel, reqLevel)
        r.sub:SetText((lvl and (L2("lvl ", "nível ") .. lvl .. "  -  ") or "") .. Skin.HEX.accent .. where .. "|r")
        -- (1.8.8) Spirit Watch's deal (a real seller now) wins over the scan price
        local deal = not e.got and TRM.SWDeal and TRM:SWDeal(e.id) or nil
        r.deal = deal and e.id or nil
        local SWm = _G.SpiritWatch and _G.SpiritWatch.Market
        local price = deal and deal.price or (link and SWm and SWm:PriceFor(link))
        r.right:SetText(price and TRM.Money(price) or "")
        if e.got then
            r.right2:SetText(L2("|cff3fe08aGot it|r", "|cff3fe08aConseguido|r"))
        elseif deal and deal.verdict == "BUY" then
            r.right2:SetText(L2("|cff7fd99aCheap on the AH now|r", "|cff7fd99aBarato na AH agora|r"))
        elseif TRM.char.farmItem == e.id then
            r.right2:SetText(L2("|cffffcc4dFarming|r", "|cffffcc4dFarmando|r"))
        elseif deal then
            r.right2:SetText(L2("|cffa09c92On the AH now|r", "|cffa09c92Na AH agora|r"))
        else
            r.right2:SetText("")
        end
        r.go.id = e.id
        r.go.quest = quest
        r.go:SetText(quest and L2("Map", "Mapa") or L2("Farm", "Farmar"))
        r.go:SetShown(boss ~= nil or (quest ~= nil and quest.zoneId ~= nil))
        r.web.quest = quest
        r.web:SetShown(quest ~= nil)
        -- price and status sit right beside the last visible button (no gap
        -- where a hidden button would be)
        local anchor = (quest ~= nil and r.web) or (r.go:IsShown() and r.go) or nil
        r.right:ClearAllPoints()
        r.right2:ClearAllPoints()
        if anchor then
            r.right:SetPoint("TOPRIGHT", anchor, "TOPLEFT", -10, 0)
            r.right2:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMLEFT", -10, -2)
        else
            r.right:SetPoint("TOPRIGHT", r, "TOPRIGHT", -10, -5)
            r.right2:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -10, 6)
        end
    end)
    page.list:SetPoint("TOPLEFT", 4, -58)   -- (1.9.5) was -32: the hint has its own line now
    page.list:SetPoint("BOTTOMRIGHT", -4, 22)
    -- (1.9.4) one quiet note, not per row: prices need Spirit Watch
    page.swNote = Skin.Text(page, "GameFontDisableSmall")
    page.swNote:SetPoint("BOTTOMLEFT", 8, 4)
    page.swNote:SetText(L2("Price: Spirit Watch is off", "Preço: Spirit Watch desligado"))

    page.empty = Skin.Text(page, "GameFontHighlightLarge", nil, "CENTER")
    page.empty:SetPoint("CENTER", 0, 30)
    page.empty:SetTextColor(0.85, 0.79, 0.65)
    page.empty:SetText(L2("Your wishlist is empty.\nClick the star on any item to add it.",
        "Sua lista de desejos está vazia.\nClique na estrela de qualquer item para adicioná-lo."))
    page.emptyBtn = Skin.Button(page, L2("Find Spirit gear", "Achar equipamento de Espírito"), 210, 24, function() TRM:OpenBook("gear") end)
    page.emptyBtn:SetPoint("TOP", page.empty, "BOTTOM", 0, -14)
end

local function RefreshWishlist(page)
    local items = {}
    for id, e in pairs(TRM.Wish:List()) do
        items[#items + 1] = { id = id, got = e.got, t = e.t }
        if not TRM.API.GetItemInfo(id) then BK.WaitItem(id) end
    end
    -- grouped by equipment slot, in character-sheet order; inside a slot,
    -- items you still need first, then the newest
    local SLOT_ORDER = {
        { "Head", { "INVTYPE_HEAD" } }, { "Neck", { "INVTYPE_NECK" } }, { "Shoulder", { "INVTYPE_SHOULDER" } },
        { "Back", { "INVTYPE_CLOAK" } }, { "Chest", { "INVTYPE_CHEST", "INVTYPE_ROBE" } }, { "Wrist", { "INVTYPE_WRIST" } },
        { "Hands", { "INVTYPE_HAND" } }, { "Waist", { "INVTYPE_WAIST" } }, { "Legs", { "INVTYPE_LEGS" } },
        { "Feet", { "INVTYPE_FEET" } }, { "Rings", { "INVTYPE_FINGER" } }, { "Trinkets", { "INVTYPE_TRINKET" } },
        { "One-Hand", { "INVTYPE_WEAPON", "INVTYPE_WEAPONMAINHAND" } }, { "Two-Hand", { "INVTYPE_2HWEAPON" } },
        { "Off Hand", { "INVTYPE_WEAPONOFFHAND", "INVTYPE_HOLDABLE" } }, { "Shield", { "INVTYPE_SHIELD" } },
        { "Ranged", { "INVTYPE_RANGED", "INVTYPE_RANGEDRIGHT", "INVTYPE_THROWN" } },
    }
    local slotOf = {}
    for i, s in ipairs(SLOT_ORDER) do
        for _, loc in ipairs(s[2]) do slotOf[loc] = i end
    end
    local groups = {}
    for _, e in ipairs(items) do
        local loc = select(9, TRM.API.GetItemInfo(e.id))
        local g = slotOf[loc or ""] or (#SLOT_ORDER + 1)        -- not cached yet / other: last
        groups[g] = groups[g] or {}
        table.insert(groups[g], e)
    end
    local rows = {}
    for g = 1, #SLOT_ORDER + 1 do
        local list = groups[g]
        if list then
            table.sort(list, function(a, b)
                if (a.got ~= nil) ~= (b.got ~= nil) then return a.got == nil end
                return (a.t or 0) > (b.t or 0)
            end)
            rows[#rows + 1] = { header = SLOT_ORDER[g] and SLOT_ORDER[g][1] or "Other", n = #list }
            for _, e in ipairs(list) do rows[#rows + 1] = e end
        end
    end
    page.list.items = rows
    page.list:Refresh()
    page.swNote:SetShown(not _G.SpiritWatch and #items > 0)
    local empty = #items == 0
    page.empty:SetShown(empty)
    page.emptyBtn:SetShown(empty)
end

-- what the window and the other tabs call
BK.BuildWishlist = BuildWishlist
BK.RefreshWishlist = RefreshWishlist
