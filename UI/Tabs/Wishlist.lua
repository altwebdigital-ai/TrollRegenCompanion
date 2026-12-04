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
-- (2.4.0) More alive: what you already have is checked and moved to its own
-- group at the bottom, a progress line and bar, two groupings (by slot or by
-- source), Farm / Stop on the row, and the tab redraws by itself when your
-- bags or gear change while it is open.
-------------------------------------------------------------------------------
local SRC_ORDER = { "ah", "drop", "quest", "rep", "craft", "vendor", "pvp", "other" }
local SRC_LABEL = {
    ah = { "For sale now (Spirit Watch)", "À venda agora (Spirit Watch)" },
    drop = { "Dungeon and boss drops", "Drops de masmorra e chefes" },
    quest = { "Quest rewards", "Recompensas de missão" },
    rep = { "Reputation rewards", "Recompensas de reputação" },
    craft = { "Crafted", "Fabricados" },
    vendor = { "Sold by vendors", "Vendidos por vendedores" },
    pvp = { "PvP rewards", "Recompensas de PvP" },
    other = { "Other or unknown source", "Outra fonte ou desconhecida" },
}
local SLOT_ORDER = {
    { "Head", { "INVTYPE_HEAD" } }, { "Neck", { "INVTYPE_NECK" } }, { "Shoulder", { "INVTYPE_SHOULDER" } },
    { "Back", { "INVTYPE_CLOAK" } }, { "Chest", { "INVTYPE_CHEST", "INVTYPE_ROBE" } }, { "Wrist", { "INVTYPE_WRIST" } },
    { "Hands", { "INVTYPE_HAND" } }, { "Waist", { "INVTYPE_WAIST" } }, { "Legs", { "INVTYPE_LEGS" } },
    { "Feet", { "INVTYPE_FEET" } }, { "Rings", { "INVTYPE_FINGER" } }, { "Trinkets", { "INVTYPE_TRINKET" } },
    { "One-Hand", { "INVTYPE_WEAPON", "INVTYPE_WEAPONMAINHAND" } }, { "Two-Hand", { "INVTYPE_2HWEAPON" } },
    { "Off Hand", { "INVTYPE_WEAPONOFFHAND", "INVTYPE_HOLDABLE" } }, { "Shield", { "INVTYPE_SHIELD" } },
    { "Ranged", { "INVTYPE_RANGED", "INVTYPE_RANGEDRIGHT", "INVTYPE_THROWN" } },
}
local SLOT_OF = {}
for i, s in ipairs(SLOT_ORDER) do
    for _, loc in ipairs(s[2]) do SLOT_OF[loc] = i end
end

local function CountText(n)
    return string.format(L2("%d item%s", "%d ite%s"), n, L2(n == 1 and "" or "s", n == 1 and "m" or "ns"))
end

local function BuildWishlist(page)
    local title = Skin.Text(page, "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 8, -4)
    title:SetText(L2("Wishlist", "Lista de desejos"))

    -- how the list is grouped (top right)
    page.view = Skin.Segmented(page, {
        { "slot", L2("By slot", "Por posição"), L2("Group the list by equipment slot, in character-sheet order.",
            "Agrupa a lista por posição do equipamento, na ordem da ficha do personagem.") },
        { "source", L2("By source", "Por fonte"), L2("Group the list by where it comes from: auction house, boss drops, quests, reputation, crafting, vendors.",
            "Agrupa a lista pela origem: leilão, drops de chefes, missões, reputação, craft, vendedores.") },
    }, 112, function(k)
        TRM.db.wishGroup = k
        page.list.offset = 0
        TRM:RefreshBook()
    end)
    page.view:SetPoint("TOPRIGHT", page, "TOPRIGHT", -8, -4)

    -- progress: a thin bar and "3 of 12 obtained"
    page.progBg = Skin.Fill(page, Skin.LINE[1], Skin.LINE[2], Skin.LINE[3], 1, "BACKGROUND")
    page.prog = CreateFrame("StatusBar", nil, page)
    page.prog:SetSize(160, 8)
    page.prog:SetPoint("TOPLEFT", 8, -32)
    page.prog:SetStatusBarTexture(Skin.FLAT)
    page.prog:SetStatusBarColor(0.42, 0.88, 0.54, 0.95)
    page.prog:SetMinMaxValues(0, 1)
    page.progBg:SetPoint("TOPLEFT", page.prog, "TOPLEFT", -1, 1)
    page.progBg:SetPoint("BOTTOMRIGHT", page.prog, "BOTTOMRIGHT", 1, -1)
    page.progIn = Skin.Fill(page, 0, 0, 0, 0.55, "BORDER")
    page.progIn:SetAllPoints(page.prog)
    page.progText = Skin.Text(page, "GameFontHighlightSmall")
    page.progText:SetPoint("LEFT", page.prog, "RIGHT", 8, 0)
    page.progText:SetWordWrap(false)
    page.progText:SetTextColor(Skin.TEXT[1], Skin.TEXT[2], Skin.TEXT[3])

    -- one line of how to use it; hover for all of it
    page.hint = Skin.Text(page, "GameFontHighlightSmall")
    page.hint:SetPoint("TOPLEFT", 8, -48)
    page.hint:SetPoint("RIGHT", page, "RIGHT", -8, 0)
    page.hint:SetHeight(14)
    page.hint:SetWordWrap(false)
    page.hint:SetTextColor(0.75, 0.70, 0.58)
    page.hint:SetText(L2("Star items anywhere (or right-click a row to remove).  Ctrl-click: try on.  Shift-click: link.  Farm: the boss becomes your target.  Map: the quest's zone.",
        "Marque itens em qualquer lugar (ou clique direito na linha para remover).  Ctrl-clique: experimentar.  Shift-clique: link.  Farmar: o chefe vira seu alvo.  Mapa: a zona da missão."))
    Skin.HoverText(page.hint)

    page.list = Skin.List(page, 44, 10, function(parent)
        local r = Skin.ItemRow(parent, 44)
        r.hl:SetVertexColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], 0.12)     -- (2.4.0) clearer hover
        -- Farm (boss drop), Stop (you are farming it) or Map (quest reward: opens its zone)
        r.go = Skin.Button(r.fg, L2("Farm", "Farmar"), 64, 22, function(btn)
            if btn.stop then
                TRM.Wish:StopFarm()
            elseif btn.quest then
                TRM.Quest:ShowOnMap(btn.quest)
            elseif btn.id then
                TRM.Wish:Farm(btn.id)
            end
        end)
        r.go:SetPoint("RIGHT", r, "RIGHT", -8, 0)
        r.go:HookScript("OnEnter", function(btn)
            GameTooltip:SetOwner(btn, "ANCHOR_TOP")
            GameTooltip:SetText(btn.stop and L2("Stop farming: clears your farm target", "Parar de farmar: limpa o seu alvo de farm")
                or btn.quest and L2("Open the quest's zone on your world map", "Abre a zona da missão no seu mapa-múndi")
                or L2("Make the boss that drops it your farm target", "Torna o chefe que dropa o item o seu alvo de farm"), 1, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        r.go:HookScript("OnLeave", GameTooltip_Hide)
        -- Wowhead: the quest's page, to read player comments and tips
        r.web = Skin.Button(r.fg, "Wowhead", 76, 22, function(btn)
            if btn.quest then ShowLink(TRM.Quest.WowheadURL(btn.quest), btn) end
        end)
        r.web:SetPoint("RIGHT", r.go, "LEFT", -4, 0)
        r.web:HookScript("OnEnter", function(btn)
            GameTooltip:SetOwner(btn, "ANCHOR_TOP")
            GameTooltip:SetText(L2("The quest on Wowhead (copy the link): player comments and tips. Classic data - WoW Forever can differ.",
                "A missão no Wowhead (copie o link): comentários e dicas de jogadores. Dados do Classic - o WoW Forever pode ser diferente."), 1, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        r.web:HookScript("OnLeave", GameTooltip_Hide)
        r.right:ClearAllPoints()
        r.right:SetPoint("TOPRIGHT", r.web, "TOPLEFT", -8, 0)
        r.right2:ClearAllPoints()
        r.right2:SetPoint("BOTTOMRIGHT", r.web, "BOTTOMLEFT", -8, -2)
        r:SetScript("OnClick", function(self, button)
            if self.foldKey then
                -- the "Obtained" header folds and unfolds its group
                TRM.db.wishHideDone = not TRM.db.wishHideDone
                TRM:RefreshBook()
            elseif self.link and IsModifiedClick("CHATLINK") and ChatEdit_InsertLink then
                ChatEdit_InsertLink(self.link)
            elseif self.link and IsModifiedClick("DRESSUP") and DressUpItemLink then
                DressUpItemLink(self.link)      -- (2.3.1) ctrl-click tries it on
            elseif button ~= "RightButton" and self.deal then
                -- (1.8.8) for sale now: the deal opens in Spirit Watch
                TRM:SWOpen(self.deal)
            end
        end)
        r:SetScript("OnEnter", function(self)
            if self.foldKey then
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(TRM.db.wishHideDone and L2("Click: show the items you already have", "Clique: mostrar os itens que você já tem")
                    or L2("Click: hide the items you already have", "Clique: esconder os itens que você já tem"), 1, 1, 1, 1, true)
                GameTooltip:Show()
                return
            end
            if not self.itemId then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if self.link then
                GameTooltip:SetHyperlink(self.link)
            else
                -- (2.3.1) not loaded yet: its name, or a loading line
                GameTooltip:AddLine(self.itemName or L2("Loading the item...", "Carregando o item..."), 1, 1, 1)
                if self.itemName then GameTooltip:AddLine(L2("Loading the item...", "Carregando o item..."), 0.6, 0.6, 0.6) end
            end
            -- (2.4.0) the whole source line (the row shows it on one line)
            if self.where then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine(self.where, 0.86, 0.79, 0.63, true)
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
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(L2("Ctrl-click: try on  -  Shift-click: link  -  Right-click: remove", "Ctrl-clique: experimentar  -  Shift-clique: link  -  Clique direito: remover"), 0.7, 0.7, 0.7, true)
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", GameTooltip_Hide)
        -- (1.9.4) Shift+right-click on a "Got it" row: still need it. Any other
        -- right-click keeps the star toggle from Skin.ItemRow.
        local skinUp = r:GetScript("OnMouseUp")
        r:SetScript("OnMouseUp", function(self, button)
            if self.foldKey then return end
            if button == "RightButton" and IsShiftKeyDown() and self.gotId then
                TRM.Wish:Unget(self.gotId)
                return
            end
            if skinUp then skinUp(self, button) end
        end)
        return r
    end, function(r, e)
        -- a group header ("Head  2 items"): a quiet line, no icon or buttons
        local isHeader = e.header ~= nil
        r.icon:SetShown(not isHeader)
        r.iconBorder:SetShown(not isHeader)
        r.sub:SetShown(not isHeader)
        r.right:SetShown(not isHeader)
        r.right2:SetShown(not isHeader)
        r.bar:SetShown(not isHeader)
        r.foldKey = isHeader and e.fold or nil
        r.hl:SetShown(not isHeader or e.fold == true)       -- a header lights up only when it can be clicked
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
            r.link, r.quest, r.deal, r.gotId, r.itemId, r.itemName, r.where = nil, nil, nil, nil, nil, nil, nil
            r:SetStar(nil)
            r.go:Hide()
            r.web:Hide()
            r.left:ClearAllPoints()
            r.left:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 8, 8)
            r.left:SetPoint("RIGHT", r, "RIGHT", -8, 0)
            local mark = e.fold and (e.folded and "[+]  " or "[-]  ") or ""
            r.left:SetText(string.format("%s%s%s|r  |cffa09d97%s|r", Skin.HEX.accent, mark, e.label or "", CountText(e.n)))
            r.light:SetShown(false)
            if not r.rule then
                r.rule = Skin.Hairline(r, Skin.LINE, 1, "ARTWORK")
                r.rule:SetPoint("BOTTOMLEFT", 6, 4)
                r.rule:SetPoint("BOTTOMRIGHT", -6, 4)
            end
            r.rule:Show()
            return
        end
        if r.rule then r.rule:Hide() end
        r.light:SetShown(true)
        local done = e.state ~= nil
        r.left:ClearAllPoints()
        r.left:SetPoint("TOPLEFT", r, "TOPLEFT", 7 + (44 - 12) + 9, -6)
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
        r.bar:SetValue(done and 1 or 0)       -- (2.4.0) a green line under what you have
        r.icon:SetTexture(icon or BK.ItemIconFor(e.id) or "Interface\\Icons\\INV_Misc_QuestionMark")
        r.icon:SetDesaturated(done)
        local hex, qr, qg, qb = "ffffffff", 1, 1, 1
        if quality and TRM.API.GetItemQualityColor then
            local cr, cg, cb, h = TRM.API.GetItemQualityColor(quality)
            if cr then qr, qg, qb = cr, cg, cb end
            hex = h or hex
        end
        r.iconBorder:SetVertexColor(qr, qg, qb, done and 0.5 or 1)
        if done then
            r.left:SetText(string.format("|cffb5ad9c%s|r", name or ("item " .. e.id)))
        else
            r.left:SetText(string.format("|c%s%s|r", hex, name or ("item " .. e.id)))
        end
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
        r.where = where
        local lvl = (iLevel or reqLevel) and TRM.EstimateLevel(iLevel, reqLevel)
        r.sub:SetText((lvl and (L2("lvl ", "nível ") .. lvl .. "  -  ") or "") .. Skin.HEX.accent .. where .. "|r")
        -- (1.8.8) Spirit Watch's deal (a real seller now) wins over the scan price
        local deal = not done and TRM.SWDeal and TRM:SWDeal(e.id) or nil
        r.deal = deal and e.id or nil
        local SWm = _G.SpiritWatch and _G.SpiritWatch.Market
        local price = not done and (deal and deal.price or (link and SWm and SWm:PriceFor(link))) or nil
        r.right:SetText(price and TRM.Money(price) or "")
        local farming = not done and TRM.char.farmItem == e.id
        if done then
            local what = e.state == "equipped" and L2("Equipped", "Equipado") or e.state == "bags" and L2("In your bags", "Nas suas bolsas")
                or L2("Got it", "Conseguido")
            r.right2:SetText("|TInterface\\Buttons\\UI-CheckBox-Check:14:14|t |cff3fe08a" .. what .. "|r")
        elseif deal and deal.verdict == "BUY" then
            r.right2:SetText(L2("|cff7fd99aCheap on the AH now|r", "|cff7fd99aBarato na AH agora|r"))
        elseif farming then
            r.right2:SetText(L2("|cffffcc4dFarming|r", "|cffffcc4dFarmando|r"))
        elseif deal then
            r.right2:SetText(L2("|cffa09c92On the AH now|r", "|cffa09c92Na AH agora|r"))
        else
            r.right2:SetText("")
        end
        -- (2.4.0) the row you are farming gets a gold edge
        if r.SetBackdropBorderColor and farming then
            r:SetBackdropBorderColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], 0.7)
        end
        -- one button: Stop (this is your farm target), Farm (a boss drops it) or Map (a quest reward)
        local stop = farming and boss ~= nil
        r.go.id = e.id
        r.go.stop = stop
        r.go.quest = quest
        r.go:SetText(stop and L2("Stop", "Parar") or quest and L2("Map", "Mapa") or L2("Farm", "Farmar"))
        r.go:SetShown(not done and (boss ~= nil or (quest ~= nil and quest.zoneId ~= nil)))
        r.web.quest = quest
        r.web:SetShown(not done and quest ~= nil)
        -- price and status sit right beside the last visible button (no gap
        -- where a hidden button would be)
        local anchor = (r.web:IsShown() and r.web) or (r.go:IsShown() and r.go) or nil
        r.right:ClearAllPoints()
        r.right2:ClearAllPoints()
        if anchor then
            r.right:SetPoint("TOPRIGHT", anchor, "TOPLEFT", -8, 0)
            r.right2:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMLEFT", -8, -2)
        else
            r.right:SetPoint("TOPRIGHT", r, "TOPRIGHT", -8, -6)
            r.right2:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -8, 6)
        end
    end)
    page.list:SetPoint("TOPLEFT", 4, -68)
    page.list:SetPoint("BOTTOMRIGHT", -4, 24)
    -- (1.9.4) one quiet note, not per row: prices need Spirit Watch
    page.swNote = Skin.Text(page, "GameFontDisableSmall")
    page.swNote:SetPoint("BOTTOMLEFT", 8, 4)
    page.swNote:SetText(L2("Price: Spirit Watch is off", "Preço: Spirit Watch desligado"))

    -- (2.4.0) the empty state says how to fill the list
    page.emptyTitle = Skin.Text(page, "GameFontNormalLarge", nil, "CENTER")
    page.emptyTitle:SetPoint("CENTER", 0, 56)
    page.emptyTitle:SetTextColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3])
    page.emptyTitle:SetText(L2("Your wishlist is empty", "Sua lista de desejos está vazia"))
    page.empty = Skin.Text(page, "GameFontHighlight", nil, "CENTER")
    page.empty:SetPoint("TOP", page.emptyTitle, "BOTTOM", 0, -12)
    page.empty:SetWidth(480)
    page.empty:SetWordWrap(true)
    page.empty:SetTextColor(0.85, 0.79, 0.65)
    page.empty:SetText(L2("Click the star on an item in Gear finder, BiS Set, Dungeons or Easy upgrades, or right-click its row, to add it here. Then this tab shows where it comes from, its price, and ticks it off when you get it.",
        "Clique na estrela de um item em Achar equipamento, Melhor conjunto, Masmorras ou Melhorias fáceis, ou clique com o botão direito na linha, para adicioná-lo aqui. Esta aba mostra de onde ele vem, o preço, e o marca quando você o consegue."))
    page.emptyBtn = Skin.Button(page, L2("Find Spirit gear", "Achar equipamento de Espírito"), 220, 24, function() TRM:OpenBook("gear") end)
    page.emptyBtn:SetPoint("TOPRIGHT", page.empty, "BOTTOM", -4, -16)
    page.emptyBtn2 = Skin.Button(page, L2("Easy upgrades", "Melhorias fáceis"), 160, 24, function() TRM:OpenBook("upgrades") end)
    page.emptyBtn2:SetPoint("TOPLEFT", page.empty, "BOTTOM", 4, -16)
end

local function RefreshWishlist(page)
    local W = TRM.Wish
    local mode = TRM.db.wishGroup == "source" and "source" or "slot"
    local hideDone = TRM.db.wishHideDone and true or false
    page.view:Select(mode)
    local need, have, total = {}, {}, 0
    for id, e in pairs(W:List()) do
        local it = { id = id, got = e.got, t = e.t, state = W:State(id, e) }
        if not TRM.API.GetItemInfo(id) then BK.WaitItem(id) end
        it.loc = select(9, TRM.API.GetItemInfo(id))
        total = total + 1
        if it.state then
            have[#have + 1] = it
        else
            if mode == "source" then
                it.kind, it.sortKey = W:SourceKind(id)
                if TRM.SWDeal and TRM:SWDeal(id) then it.kind = "ah" end
            end
            need[#need + 1] = it
        end
    end
    -- groups in order; inside one, what you are farming first, then by dungeon /
    -- boss or quest (by source), then the newest
    local groups, order = {}, {}
    for _, it in ipairs(need) do
        local g
        if mode == "source" then
            g = it.kind
        else
            g = SLOT_OF[it.loc or ""] or (#SLOT_ORDER + 1)        -- not cached yet / other: last
        end
        groups[g] = groups[g] or {}
        table.insert(groups[g], it)
    end
    if mode == "source" then
        for _, k in ipairs(SRC_ORDER) do order[#order + 1] = k end
    else
        for i = 1, #SLOT_ORDER + 1 do order[#order + 1] = i end
    end
    local farmId = TRM.char.farmItem
    local rows = {}
    for _, g in ipairs(order) do
        local list = groups[g]
        if list then
            table.sort(list, function(a, b)
                local fa, fb = a.id == farmId, b.id == farmId
                if fa ~= fb then return fa end
                if mode == "source" and (a.sortKey or "") ~= (b.sortKey or "") then return (a.sortKey or "") < (b.sortKey or "") end
                if (a.t or 0) ~= (b.t or 0) then return (a.t or 0) > (b.t or 0) end
                return a.id < b.id
            end)
            local label
            if mode == "source" then
                label = L2(SRC_LABEL[g][1], SRC_LABEL[g][2])
            else
                local nm = SLOT_ORDER[g] and SLOT_ORDER[g][1] or "Other"
                label = L2(nm, SLOT_PT[nm] or nm)
            end
            rows[#rows + 1] = { header = tostring(g), label = label, n = #list }
            for _, it in ipairs(list) do rows[#rows + 1] = it end
        end
    end
    -- what you already have: its own group at the bottom, foldable
    if #have > 0 then
        table.sort(have, function(a, b)
            if (a.t or 0) ~= (b.t or 0) then return (a.t or 0) > (b.t or 0) end
            return a.id < b.id
        end)
        rows[#rows + 1] = { header = "done", label = L2("Obtained", "Obtidos"), n = #have, fold = true, folded = hideDone }
        if not hideDone then
            for _, it in ipairs(have) do rows[#rows + 1] = it end
        end
    end
    page.list.items = rows
    page.list:Refresh()
    -- progress
    page.prog:SetValue(total > 0 and (#have / total) or 0)
    page.prog:SetShown(total > 0)
    page.progBg:SetShown(total > 0)
    page.progIn:SetShown(total > 0)
    page.progText:SetShown(total > 0)
    page.progText:SetText(string.format(L2("%d of %d obtained", "%d de %d obtidos"), #have, total))
    page.hint:SetShown(total > 0)
    page.swNote:SetShown(not _G.SpiritWatch and total > 0)
    local empty = total == 0
    page.emptyTitle:SetShown(empty)
    page.empty:SetShown(empty)
    page.emptyBtn:SetShown(empty)
    page.emptyBtn2:SetShown(empty)
    page.view:SetShown(not empty)
end

-- what the window and the other tabs call
BK.BuildWishlist = BuildWishlist
BK.RefreshWishlist = RefreshWishlist

-------------------------------------------------------------------------------
-- (2.4.0) Live: loot, equip or bag an item while the tab is open and it
-- redraws (once, 1.3 s after the last change: the bag check that marks "Got
-- it" runs 1 s after the bags settle). Ignored while the tab is not shown.
-------------------------------------------------------------------------------
local live = CreateFrame("Frame")
live:RegisterEvent("BAG_UPDATE_DELAYED")
live:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
local liveWait = false
live:SetScript("OnEvent", function()
    if liveWait or not (BK.book and BK.book:IsShown() and BK.book.current == "wishlist") then return end
    liveWait = true
    C_Timer.After(1.3, function()
        liveWait = false
        if BK.book and BK.book:IsShown() and BK.book.current == "wishlist" then TRM:RefreshBook() end
    end)
end)
