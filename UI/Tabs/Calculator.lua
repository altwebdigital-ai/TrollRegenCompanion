-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local Skin = TRM.Skin
local BK = TRM.BookUI

-------------------------------------------------------------------------------
-- Quick calculator: is it worth swapping? Your item on the left, the new one
-- on the right (shift-click an item into either side, or type the numbers).
-- Everything becomes health per second with your own numbers:
--   Spirit and HP5 -> regen in combat (the regen formula, calibrated at your level)
--   Armor          -> physical damage you no longer take (measured in your fights)
--   Stamina        -> health (10 HP a point), shown apart
-- The last comparisons stay listed with their verdict.
-------------------------------------------------------------------------------
local STATS = { { "spi", "Spirit", "Espirito" }, { "hp5", "HP5", "HP5" }, { "sta", "Stamina", "Stamina" }, { "armor", "Armor", "Armadura" } }
local sides = {}            -- [1] you wear, [2] new item: { link, boxes = { stat -> EditBox } }

local function PT() return TRM.db and TRM.db.lang == "pt" end
local function L(en, pt) return PT() and pt or en end

local function Values(side)
    local v = {}
    for _, s in ipairs(STATS) do v[s[1]] = tonumber(side.boxes[s[1]]:GetText()) or 0 end
    return v
end

-- The comparison: { regen, armorHPS, total, hp, measured }
local function Compare()
    local a, b = Values(sides[1]), Values(sides[2])
    local S = TRM.Smart
    local r = {}
    r.dSpi, r.dHp5, r.dSta, r.dArmor = b.spi - a.spi, b.hp5 - a.hp5, b.sta - a.sta, b.armor - a.armor
    r.regen = S:SpiritHPS(r.dSpi, r.dHp5)
    local phys, _, fights = S:DamageTaken()
    r.measured, r.phys = fights, phys
    r.armorHPS = (r.dArmor ~= 0) and S:ArmorHPS(r.dArmor, phys) or 0
    r.total = r.regen + (r.armorHPS or 0)
    r.hp = r.dSta * 10
    return r
end

local function Fill(side, link)
    side.link = link
    local st = link and TRM:LinkStats(link) or {}
    for _, s in ipairs(STATS) do
        local n = st[s[1]] or 0
        side.boxes[s[1]]:SetText(n ~= 0 and tostring(math.floor(n + 0.5)) or "")
    end
    local name, _, quality, _, _, _, _, _, _, icon = link and TRM.API.GetItemInfo(link)
    side.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    side.name:SetText(link or L("Click here, then shift-click an item (or type below)", "Clique aqui e faca Shift+clique num item (ou digite abaixo)"))
end

-- shift-clicking an item while a calculator box has the focus fills that side
local focusedSide
local function SideHasFocus(side)
    for _, b in pairs(side.boxes) do if b:HasFocus() then return true end end
    return false
end
hooksecurefunc("ChatEdit_InsertLink", function(link)
    if focusedSide and SideHasFocus(focusedSide) and type(link) == "string" and link:find("item:") then
        Fill(focusedSide, link)
        if TRM.RefreshBook then TRM:RefreshBook() end
    end
end)

-- A small number field: rounded, right-aligned, Enter or Tab moves on.
local function NumBox(parent, onChange)
    local b = CreateFrame("EditBox", nil, parent, Skin.TEMPLATE)
    b:SetSize(80, 20)
    b:SetAutoFocus(false)
    b:SetFontObject("GameFontHighlight")
    b:SetJustifyH("RIGHT")
    b:SetTextInsets(6, 8, 0, 0)
    b:SetMaxLetters(5)
    if b.SetBackdrop then
        b:SetBackdrop(Skin.ROUND_SM)
        b:SetBackdropColor(Skin.FIELD[1], Skin.FIELD[2], Skin.FIELD[3], 0.95)
        b:SetBackdropBorderColor(Skin.FIELD_EDGE[1], Skin.FIELD_EDGE[2], Skin.FIELD_EDGE[3], 1)
    end
    b:SetScript("OnEscapePressed", b.ClearFocus)
    b:SetScript("OnEnterPressed", b.ClearFocus)
    b:SetScript("OnTextChanged", function(_, user) if user then onChange() end end)
    b:SetScript("OnEditFocusGained", function(self)
        if self.SetBackdropBorderColor then self:SetBackdropBorderColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], 1) end
    end)
    b:SetScript("OnEditFocusLost", function(self)
        if self.SetBackdropBorderColor then self:SetBackdropBorderColor(Skin.FIELD_EDGE[1], Skin.FIELD_EDGE[2], Skin.FIELD_EDGE[3], 1) end
    end)
    return b
end

local function SideBox(page, idx, x)
    local side = { boxes = {} }
    local f = CreateFrame("Frame", nil, page, Skin.TEMPLATE)
    f:SetPoint("TOPLEFT", x, -34)
    f:SetSize(330, 182)
    if f.SetBackdrop then
        f:SetBackdrop(Skin.ROUND_SM)
        f:SetBackdropColor(Skin.BOX[1], Skin.BOX[2], Skin.BOX[3], 0.92)
        f:SetBackdropBorderColor(Skin.BOX_EDGE[1], Skin.BOX_EDGE[2], Skin.BOX_EDGE[3], 1)
    end
    side.title = Skin.Text(f, "GameFontNormal")
    side.title:SetPoint("TOPLEFT", 12, -10)
    side.title:SetTextColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3])
    -- the item: click to focus, then shift-click any item in bags, chat or the add-on
    local slot = CreateFrame("Button", nil, f)
    slot:SetPoint("TOPLEFT", 12, -30)
    slot:SetPoint("RIGHT", -12, 0)
    slot:SetHeight(32)
    side.icon = slot:CreateTexture(nil, "ARTWORK")
    side.icon:SetSize(28, 28)
    side.icon:SetPoint("LEFT", 0, 0)
    side.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    side.name = Skin.Text(slot, "GameFontHighlightSmall")
    side.name:SetPoint("LEFT", side.icon, "RIGHT", 8, 0)
    side.name:SetPoint("RIGHT", 0, 0)
    side.name:SetWordWrap(false)
    slot:SetScript("OnEnter", function()
        if side.link then
            GameTooltip:SetOwner(slot, "ANCHOR_RIGHT")
            GameTooltip:SetHyperlink(side.link)
            GameTooltip:Show()
        end
    end)
    slot:SetScript("OnLeave", GameTooltip_Hide)
    for i, s in ipairs(STATS) do
        local lbl = Skin.Text(f, "GameFontHighlightSmall")
        lbl:SetPoint("TOPLEFT", 14, -74 - (i - 1) * 24)
        lbl:SetTextColor(Skin.BEIGE_DIM[1] + 0.15, Skin.BEIGE_DIM[2] + 0.15, Skin.BEIGE_DIM[3] + 0.12)
        local box = NumBox(f, function() if TRM.RefreshBook then TRM:RefreshBook() end end)
        box:SetPoint("TOPLEFT", 130, -70 - (i - 1) * 24)
        box:HookScript("OnEditFocusGained", function() focusedSide = side end)
        side.boxes[s[1]] = box
        side["lbl" .. i] = lbl
    end
    slot:SetScript("OnClick", function()
        focusedSide = side
        side.boxes.spi:SetFocus()
        TRM:Print(L("now shift-click an item to fill this side.", "agora faca Shift+clique num item para preencher este lado."))
    end)
    side.frame = f
    sides[idx] = side
    return side
end

local function BuildCalculator(page)
    page.title = Skin.Text(page, "GameFontNormal")
    page.title:SetFont("Fonts\\MORPHEUS.TTF", 17, "")
    page.title:SetTextColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3])
    page.title:SetPoint("TOPLEFT", 6, -4)
    page.hint = Skin.Text(page, "GameFontDisableSmall")
    page.hint:SetPoint("LEFT", page.title, "RIGHT", 14, -1)
    SideBox(page, 1, 0)
    SideBox(page, 2, 346)
    page.mine = Skin.Button(page, "", 160, 20, function()
        -- your item in the same slot as the new one
        local link = sides[2].link
        local GetInstant = GetItemInfoInstant or (C_Item and C_Item.GetItemInfoInstant)
        local loc = link and GetInstant and select(4, GetInstant(link))
        local SLOT = { INVTYPE_HEAD = 1, INVTYPE_NECK = 2, INVTYPE_SHOULDER = 3, INVTYPE_CHEST = 5, INVTYPE_ROBE = 5,
            INVTYPE_WAIST = 6, INVTYPE_LEGS = 7, INVTYPE_FEET = 8, INVTYPE_WRIST = 9, INVTYPE_HAND = 10, INVTYPE_FINGER = 11,
            INVTYPE_TRINKET = 13, INVTYPE_CLOAK = 15, INVTYPE_WEAPON = 16, INVTYPE_WEAPONMAINHAND = 16, INVTYPE_2HWEAPON = 16,
            INVTYPE_SHIELD = 17, INVTYPE_WEAPONOFFHAND = 17, INVTYPE_HOLDABLE = 17, INVTYPE_RANGED = 18, INVTYPE_RANGEDRIGHT = 18 }
        local inv = loc and SLOT[loc]
        if inv then
            Fill(sides[1], GetInventoryItemLink("player", inv))
            TRM:RefreshBook()
        else
            TRM:Print(L("put the new item on the right first.", "coloque o item novo na direita primeiro."))
        end
    end)
    page.mine:SetPoint("TOPLEFT", sides[1].frame, "BOTTOMLEFT", 0, -6)
    page.clear = Skin.Button(page, "", 90, 20, function()
        Fill(sides[1], nil)
        Fill(sides[2], nil)
        TRM:RefreshBook()
    end)
    page.clear:SetPoint("LEFT", page.mine, "RIGHT", 6, 0)

    -- the verdict
    local res = CreateFrame("Frame", nil, page, Skin.TEMPLATE)
    res:SetPoint("TOPLEFT", sides[2].frame, "TOPRIGHT", 16, 0)
    res:SetPoint("RIGHT", page, "RIGHT", -4, 0)
    res:SetHeight(182)
    if res.SetBackdrop then
        res:SetBackdrop(Skin.ROUND_SM)
        res:SetBackdropColor(Skin.BEIGE_DEEP[1], Skin.BEIGE_DEEP[2], Skin.BEIGE_DEEP[3], 1)
        res:SetBackdropBorderColor(Skin.CARD_EDGE[1], Skin.CARD_EDGE[2], Skin.CARD_EDGE[3], 1)
    end
    res.verdict = res:CreateFontString(nil, "OVERLAY")
    res.verdict:SetFont("Fonts\\MORPHEUS.TTF", 22, "")
    res.verdict:SetPoint("TOPLEFT", 14, -14)
    res.verdict:SetPoint("RIGHT", -14, 0)
    res.verdict:SetJustifyH("LEFT")
    res.verdict:SetShadowOffset(0, 0)
    res.lines = {}
    for i = 1, 4 do
        local t = res:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        t:SetPoint("TOPLEFT", 14, -54 - (i - 1) * 20)
        t:SetPoint("RIGHT", -14, 0)
        t:SetJustifyH("LEFT")
        t:SetWordWrap(false)
        t:SetTextColor(Skin.INK[1], Skin.INK[2], Skin.INK[3])
        t:SetShadowOffset(0, 0)
        res.lines[i] = t
    end
    res.save = Skin.Button(res, "", 130, 20, function()
        local r = Compare()
        local function nm(side)
            return side.link and (TRM.API.GetItemInfo(side.link) or "?") or L("typed numbers", "numeros digitados")
        end
        TRM.char.calcLog = TRM.char.calcLog or {}
        table.insert(TRM.char.calcLog, 1, { new = nm(sides[2]), old = nm(sides[1]), total = r.total, hp = r.hp, t = time() })
        while #TRM.char.calcLog > 20 do table.remove(TRM.char.calcLog) end
        TRM:RefreshBook()
    end)
    res.save:SetPoint("BOTTOMLEFT", 12, 10)
    page.res = res

    -- the last comparisons
    page.logTitle = Skin.Text(page, "GameFontNormal")
    page.logTitle:SetPoint("TOPLEFT", page.mine, "BOTTOMLEFT", 2, -18)
    page.logTitle:SetTextColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3])
    page.log = Skin.List(page, 22, 10, function(parent)
        local r = CreateFrame("Frame", nil, parent)
        r:SetHeight(22)
        r.bg = Skin.Fill(r, Skin.IRON_2[1], Skin.IRON_2[2], Skin.IRON_2[3], 0.9)
        r.bg:SetAllPoints()
        r.verdict = Skin.Text(r, "GameFontNormalSmall", nil, "RIGHT")
        r.verdict:SetPoint("RIGHT", -10, 0)
        r.verdict:SetWidth(220)
        r.text = Skin.Text(r, "GameFontHighlightSmall")
        r.text:SetPoint("LEFT", 10, 0)
        r.text:SetPoint("RIGHT", r.verdict, "LEFT", -10, 0)
        r.text:SetWordWrap(false)
        return r
    end, function(r, e)
        r.text:SetText(string.format("%s  |cff77736avs|r  %s", e.new, e.old))
        local up = e.total > 0.005
        r.verdict:SetText(string.format("%s  %+.2f hp/s%s", up and "|cff7fd99aUPGRADE|r" or "|cffd06050" .. L("NOT AN UPGRADE", "NAO E UPGRADE") .. "|r",
            e.total, e.hp ~= 0 and string.format("  %+d HP", e.hp) or ""))
    end)
    page.log:SetPoint("TOPLEFT", page.logTitle, "BOTTOMLEFT", -2, -8)
    page.log:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -4, 20)
    for _, side in ipairs(sides) do Fill(side, nil) end
end

local function RefreshCalculator(page)
    page.title:SetText(L("Quick calculator", "Calculadora rapida"))
    page.hint:SetText(L("Is it worth swapping? Shift-click items in, or type the numbers.",
        "Compensa trocar? Shift+clique nos itens, ou digite os numeros."))
    sides[1].title:SetText(L("You wear", "Voce usa"))
    sides[2].title:SetText(L("New item", "Item novo"))
    for _, side in ipairs(sides) do
        for i, s in ipairs(STATS) do side["lbl" .. i]:SetText(PT() and s[3] or s[2]) end
    end
    page.mine:SetText(L("Use what I wear there", "Usar o que eu visto ali"))
    page.clear:SetText(L("Clear", "Limpar"))
    page.res.save:SetText(L("Save to the list", "Salvar na lista"))
    page.logTitle:SetText(L("Last comparisons", "Ultimas comparacoes"))

    local r = Compare()
    local res = page.res
    local empty = r.dSpi == 0 and r.dHp5 == 0 and r.dSta == 0 and r.dArmor == 0
    if empty then
        res.verdict:SetText(L("Put two items in", "Coloque dois itens"))
        for i = 1, 4 do res.lines[i]:SetText("") end
    else
        local up = r.total > 0.005
        res.verdict:SetText(up and string.format("|cff1f6b2eUPGRADE  %+.2f hp/s|r", r.total)
            or string.format("|cff8a2418%s  %+.2f hp/s|r", L("NOT AN UPGRADE", "NAO E UPGRADE"), r.total))
        res.lines[1]:SetText(string.format(L("Regen: %+.2f hp/s  (%+d Spirit, %+d HP5)", "Regen: %+.2f hp/s  (%+d Espirito, %+d HP5)"), r.regen, r.dSpi, r.dHp5))
        if r.dArmor ~= 0 then
            res.lines[2]:SetText(r.phys and string.format(L("Damage saved: %+.2f hp/s  (%+d armor, %.1f phys dmg/s taken)", "Dano evitado: %+.2f hp/s  (%+d armadura, %.1f dano fisico/s)"),
                r.armorHPS or 0, r.dArmor, r.phys)
                or string.format(L("%+d armor: not counted yet - fight 3-5 times so I can measure your damage", "%+d armadura: ainda nao conta - lute 3-5 vezes para eu medir seu dano"), r.dArmor))
        else
            res.lines[2]:SetText("")
        end
        res.lines[3]:SetText(r.dSta ~= 0 and string.format(L("Health: %+d HP  (%+d Stamina, not in hp/s)", "Vida: %+d  (%+d Stamina, fora do hp/s)"), r.hp, r.dSta) or "")
        local m = TRM:Current()
        res.lines[4]:SetText(string.format(L("1 Spirit = %.3f hp/s in combat for you%s", "1 Espirito = %.3f hp/s em combate para voce%s"),
            TRM.Smart:SpiritHPS(1, 0), (m.calibration and m.calibration ~= 1) and L(" (calibrated)", " (calibrado)") or ""))
    end
    page.log.items = TRM.char.calcLog or {}
    page.log:Refresh()
end

BK.BuildCalculator = BuildCalculator
BK.RefreshCalculator = RefreshCalculator
