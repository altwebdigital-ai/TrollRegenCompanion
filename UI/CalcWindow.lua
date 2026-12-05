-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local Skin = TRM.Skin

-------------------------------------------------------------------------------
-- "Worth swapping?" - a small window you drag items into.
-- Drop the new item on the right: your item in that slot fills the left by
-- itself (drop another one there to compare with something else). The
-- verdict is in health per second, with your own numbers:
--   Spirit and HP5 -> regen in combat (calibrated at your level)
--   Armor          -> physical damage you no longer take (measured in your fights)
--   Stamina        -> health, shown apart
-- Every finished comparison is kept (Calculator tab).
--
-- (2.5.0) Layout (docs/LAYOUT.md), 440 x 324:
--   title band 32 (logo 24, TitleFont 16, close), hairline at -32
--   mode switch 22 at -40, centred                                   -40 .. -62
--   body -70 .. -194 (124): drag mode = label 12 + 6 + slot 56 + 6 + name 12 + 3 + stats 12 (-70 .. -177);
--     typed mode = header 18 + 5 rows x 20 = 118 (-70 .. -188), Columns { 150, 96, 96 } gap 8, centred (inset 41)
--   verdict card 110, 12 from the edges -> -202 .. -312: 8 under the body
-------------------------------------------------------------------------------
local win
local slots = {}

local function PT() return TRM.db and TRM.db.lang == "pt" end
local function L2(en, pt) return PT() and pt or en end

local WIN_W, WIN_H = 440, 324
local TITLE_H = 32
local MODE_Y = -40
local BODY_Y = -70
local CARD_H = 110

local INV = { INVTYPE_HEAD = 1, INVTYPE_NECK = 2, INVTYPE_SHOULDER = 3, INVTYPE_CHEST = 5, INVTYPE_ROBE = 5,
    INVTYPE_WAIST = 6, INVTYPE_LEGS = 7, INVTYPE_FEET = 8, INVTYPE_WRIST = 9, INVTYPE_HAND = 10, INVTYPE_FINGER = 11,
    INVTYPE_TRINKET = 13, INVTYPE_CLOAK = 15, INVTYPE_WEAPON = 16, INVTYPE_WEAPONMAINHAND = 16, INVTYPE_2HWEAPON = 16,
    INVTYPE_SHIELD = 17, INVTYPE_WEAPONOFFHAND = 17, INVTYPE_HOLDABLE = 17, INVTYPE_RANGED = 18, INVTYPE_RANGEDRIGHT = 18,
    INVTYPE_THROWN = 18 }
local PAIR = { [11] = 12, [13] = 14, [16] = 17 }       -- rings, trinkets, one-handers: the weaker of the two

-- What you wear in the new item's slot (the weaker one where there are two).
local function WornFor(link)
    local GetInstant = GetItemInfoInstant or (C_Item and C_Item.GetItemInfoInstant)
    local loc = link and GetInstant and select(4, GetInstant(link))
    local inv = loc and INV[loc]
    if not inv then return nil end
    local a = GetInventoryItemLink("player", inv)
    local other = PAIR[inv] and loc ~= "INVTYPE_2HWEAPON" and loc ~= "INVTYPE_WEAPONMAINHAND" and GetInventoryItemLink("player", PAIR[inv])
    if a and other then
        local sa, so = TRM.Smart:SpiritHPS(TRM:LinkStats(a).spi, TRM:LinkStats(a).hp5), TRM.Smart:SpiritHPS(TRM:LinkStats(other).spi, TRM:LinkStats(other).hp5)
        return so < sa and other or a
    end
    return a or other
end

local function StatLine(link)
    if not link then return "" end
    local st = TRM:LinkStats(link)
    local parts = {}
    if (st.spi or 0) ~= 0 then parts[#parts + 1] = st.spi .. L2(" Spirit", " Espírito") end
    if (st.hp5 or 0) ~= 0 then parts[#parts + 1] = st.hp5 .. " HP5" end
    if (st.sta or 0) ~= 0 then parts[#parts + 1] = st.sta .. L2(" Sta", " Vigor") end
    if (st.armor or 0) ~= 0 then parts[#parts + 1] = st.armor .. L2(" armor", " armadura") end
    return #parts > 0 and table.concat(parts, "  /  ") or L2("no regen stats", "sem atributos de regeneração")
end

-- The comparison, or nil until both sides hold an item.
-- Two ways to use it: drag items in, or type the numbers.
-- (2.5.0) the way you used last is remembered (TRM.db.calcMode, nil = drag)
local function Mode()
    return (TRM.db and TRM.db.calcMode == "type") and "type" or "drag"
end
local TYPED = { { "spi", "Spirit", "Espírito" }, { "str", "Strength", "Força" }, { "sta", "Stamina", "Vigor" },
    { "agi", "Agility", "Agilidade" }, { "hp5", "HP5", "HP5" } }
local typed = { {}, {} }        -- [side][stat] = EditBox

local function TypedStats(i)
    local v = { armor = 0 }
    for _, s in ipairs(TYPED) do v[s[1]] = tonumber(typed[i][s[1]] and typed[i][s[1]]:GetText()) or 0 end
    return v
end

local function Compare()
    local sa, sb
    if Mode() == "type" then
        sa, sb = TypedStats(1), TypedStats(2)
        local any = false
        for _, s in ipairs(TYPED) do
            if sa[s[1]] ~= 0 or sb[s[1]] ~= 0 then any = true end
        end
        if not any then return nil end
    else
        local a, b = slots[1].link, slots[2].link
        if not (a and b) then return nil end
        sa, sb = TRM:LinkStats(a), TRM:LinkStats(b)
    end
    local S = TRM.Smart
    local r = {}
    r.dSpi, r.dHp5 = (sb.spi or 0) - (sa.spi or 0), (sb.hp5 or 0) - (sa.hp5 or 0)
    r.dSta, r.dArmor = (sb.sta or 0) - (sa.sta or 0), (sb.armor or 0) - (sa.armor or 0)
    -- Agility gives 2 armor a point (the game's rule); Strength heals nothing,
    -- so it shows in the score line (your weights) only
    r.dAgi, r.dStr = (sb.agi or 0) - (sa.agi or 0), (sb.str or 0) - (sa.str or 0)
    r.dArmor = r.dArmor + 2 * r.dAgi
    r.score = TRM:ItemScore(sb) - TRM:ItemScore(sa)
    r.regen = S:SpiritHPS(r.dSpi, r.dHp5)
    local phys, _, fights = S:DamageTaken()
    r.phys, r.fights = phys, fights
    -- armor is weighed from your measured damage; nil = not measured yet
    local armorHPS = r.dArmor ~= 0 and S:ArmorHPS(r.dArmor, phys) or nil
    r.armorUnknown = r.dArmor ~= 0 and armorHPS == nil
    r.armorHPS = armorHPS or 0
    r.total = r.regen + r.armorHPS
    r.hp = r.dSta * 10
    return r
end

local function Save(r)
    local function nm(l) return (l and TRM.API.GetItemInfo(l)) or "?" end
    TRM.char.calcLog = TRM.char.calcLog or {}
    local new, old = nm(slots[2].link), nm(slots[1].link)
    if Mode() == "type" then
        local function sum(v) return string.format(L2("%d Spi %d HP5", "%d Espírito %d HP5"), v.spi, v.hp5) end
        new, old = sum(TypedStats(2)), sum(TypedStats(1))
    end
    local top = TRM.char.calcLog[1]
    if top and top.new == new and top.old == old then table.remove(TRM.char.calcLog, 1) end
    table.insert(TRM.char.calcLog, 1, { new = new, old = old, total = r.total, hp = r.hp, t = time(), newLink = slots[2].link })
    while #TRM.char.calcLog > 20 do table.remove(TRM.char.calcLog) end
end

local function Update()
    if not win then return end
    local mode = Mode()
    local drag = mode == "drag"
    win.mode:Select(mode)
    win.mode.buttons[1]:SetText(L2("Drag items", "Arrastar itens"))
    win.mode.buttons[2]:SetText(L2("Type numbers", "Digitar números"))
    Skin.FitSegmented(win.mode, 120, Skin.ROW)
    win.typePanel:SetShown(not drag)
    for _, s in ipairs(slots) do
        for _, w in ipairs({ s.button, s.label, s.hint, s.name, s.stats }) do w:SetShown(drag) end
    end
    win.arrow:SetShown(drag)
    if not drag then
        win.typePanel.head1:SetText(L2("You wear", "Você usa"))
        win.typePanel.head2:SetText(L2("New item", "Item novo"))
        for k, s in ipairs(TYPED) do win.typePanel.labels[k]:SetText(PT() and s[3] or s[2]) end
    end
    for i, s in ipairs(slots) do
        local link = s.link
        local quality, icon
        if link then
            local _
            _, _, quality, _, _, _, _, _, _, icon = TRM.API.GetItemInfo(link)
        end
        s.icon:SetTexture(icon or nil)
        s.icon:SetShown(icon ~= nil)
        s.empty:SetShown(not link)
        s.hint:SetShown(drag and not link)
        local r, g, b = 0.3, 0.3, 0.3
        if quality and TRM.API.GetItemQualityColor then r, g, b = TRM.API.GetItemQualityColor(quality) end
        s.edge:SetVertexColor(link and r or Skin.BEIGE[1], link and g or Skin.BEIGE[2], link and b or Skin.BEIGE[3], link and 1 or 0.35)
        s.name:SetText(link or "")
        s.stats:SetText(StatLine(link))
        s.label:SetText(i == 1 and L2("You wear", "Você usa") or L2("New item", "Item novo"))
        s.hint:SetText(L2("Drop an item here", "Arraste um item aqui"))
    end
    win.title:SetText(L2("Worth swapping?", "Compensa trocar?"))
    local r = Compare()
    local v = win.verdict
    if not r then
        if drag then
            v.big:SetText(slots[2].link and L2("Drop your item on the left", "Arraste o seu item para a esquerda")
                or L2("Drop the new item on the right", "Arraste o item novo para a direita"))
            v.why:SetText(L2("Your item in that slot fills in by itself.", "O seu item daquele espaço entra sozinho."))
        else
            v.big:SetText(L2("Type the stats of both items", "Digite os atributos dos dois itens"))
            v.why:SetText(L2("Leave a box empty for 0.", "Uma caixa vazia conta como 0."))
        end
        v.big:SetTextColor(0.32, 0.22, 0.11)   -- (1.9.3) INK_DIM, darker
        v.foot:SetText("")
        return
    end
    local up, even = r.total > 0.005, math.abs(r.total) <= 0.005
    if even then
        v.big:SetText(string.format(L2("About even  %+.2f hp/s", "Quase igual  %+.2f hp/s"), r.total))
        v.big:SetTextColor(Skin.INK[1], Skin.INK[2], Skin.INK[3])
    elseif up then
        v.big:SetText(string.format(L2("You gain  %+.2f hp/s", "Você ganha  %+.2f hp/s"), r.total))
        v.big:SetTextColor(0.03, 0.30, 0.10)   -- (1.9.3) GREEN_INK
    else
        v.big:SetText(string.format(L2("You lose  %+.2f hp/s", "Você perde  %+.2f hp/s"), r.total))
        v.big:SetTextColor(0.52, 0.06, 0.04)   -- (1.9.3) BLOOD
    end
    local parts = { string.format(L2("regen %+.2f (%+d Spirit, %+d HP5)", "regeneração %+.2f (%+d Espírito, %+d HP5)"), r.regen, r.dSpi, r.dHp5) }
    if r.dArmor ~= 0 then
        parts[#parts + 1] = r.armorUnknown and string.format(L2("%+d armor not counted yet", "%+d de armadura ainda não conta"), r.dArmor)
            or string.format(L2("damage saved %+.2f", "dano evitado %+.2f"), r.armorHPS)
    end
    if r.hp ~= 0 then parts[#parts + 1] = string.format(L2("health %+d", "vida %+d"), r.hp) end
    v.why:SetText(table.concat(parts, "   /   "))
    -- the score by your weights (Strength and Agility count here)
    local note = r.armorUnknown and L2("  -  fight 3-5 times to weigh armor", "  -  lute 3-5 vezes para pesar a armadura") or ""
    v.foot:SetText(string.format(L2("Score by your weights: %+.0f", "Pontuação pelos seus pesos: %+.0f"), r.score or 0) .. note)
    if drag then
        Save(r)
        if TRM.RefreshBook then TRM:RefreshBook() end
    end
end

local function Put(i, link)
    slots[i].link = link
    if i == 2 and link then
        -- your item in that slot, unless you put one there yourself
        if not slots[1].manual then slots[1].link = WornFor(link) end
    end
    if i == 1 then slots[1].manual = link ~= nil end
    Update()
end

-- An item on the cursor (dragged from bags, the bank, a loot window...).
local function CursorItem()
    if not GetCursorInfo then return nil end
    local kind, a, b = GetCursorInfo()
    if kind == "item" then return b or (a and select(2, TRM.API.GetItemInfo(a))) end
end

local function MakeSlot(parent, i)
    local s = {}
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(56, 56)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    s.edge = Skin.Fill(b, Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], 0.35, "BACKGROUND")
    s.edge:SetPoint("TOPLEFT", -2, 2)
    s.edge:SetPoint("BOTTOMRIGHT", 2, -2)
    s.bg = Skin.Fill(b, 0, 0, 0, 0.85, "BORDER")
    s.bg:SetAllPoints()
    s.empty = b:CreateTexture(nil, "ARTWORK")
    s.empty:SetTexture("Interface\\PaperDoll\\UI-Backpack-EmptySlot")
    s.empty:SetAllPoints()
    s.empty:SetAlpha(0.6)
    s.icon = b:CreateTexture(nil, "ARTWORK", nil, 1)
    s.icon:SetAllPoints()
    s.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    s.hl = b:CreateTexture(nil, "HIGHLIGHT")
    s.hl:SetTexture(Skin.FLAT)
    s.hl:SetVertexColor(1, 1, 1, 0.12)
    s.hl:SetAllPoints()
    s.label = Skin.RoleText(parent, "label", "CENTER")
    s.label:SetPoint("BOTTOM", b, "TOP", 0, 6)
    s.hint = Skin.RoleText(parent, "hint", "CENTER")
    s.hint:SetPoint("TOP", b, "BOTTOM", 0, -6)
    s.name = Skin.RoleText(parent, "small", "CENTER")
    s.name:SetPoint("TOP", b, "BOTTOM", 0, -6)
    s.name:SetWidth(170)
    s.name:SetWordWrap(false)
    s.stats = Skin.RoleText(parent, "hint", "CENTER")
    s.stats:SetPoint("TOP", s.name, "BOTTOM", 0, -3)
    s.stats:SetWidth(170)
    s.stats:SetWordWrap(false)
    local function take()
        local link = CursorItem()
        if link then
            ClearCursor()
            Put(i, link)
            return true
        end
    end
    b:SetScript("OnReceiveDrag", take)
    b:SetScript("OnClick", function(_, button)
        if take() then return end
        if button == "RightButton" then Put(i, nil) end        -- right-click empties it
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if s.link then
            GameTooltip:SetHyperlink(s.link)
            GameTooltip:AddLine(" ")
            Skin.AddClickHint(GameTooltip, "Drop or shift-click another item: replace  -  Right-click: empty",
                "Solte ou dê Shift + clique em outro item: trocar  -  Botão direito: esvaziar")
        else
            GameTooltip:SetText(L2("Drag an item here (or shift-click one)", "Arraste um item aqui (ou Shift+clique em um)"), 1, 1, 1)
        end
        GameTooltip:Show()
        win.hover = i
    end)
    b:SetScript("OnLeave", function() GameTooltip_Hide() win.hover = nil end)
    s.button = b
    slots[i] = s
    return s
end

local function Create()
    win = Skin.Panel("TrollRegenCompanionCalc", UIParent, WIN_W, WIN_H, 0.97)
    win:SetPoint("CENTER", UIParent, "CENTER", 260, 60)
    win:SetFrameStrata("DIALOG")
    win:SetClampedToScreen(true)
    win:SetMovable(true)
    win:EnableMouse(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", win.StartMoving)
    win:SetScript("OnDragStop", win.StopMovingOrSizing)
    tinsert(UISpecialFrames, "TrollRegenCompanionCalc")
    Skin.Art(win, 110, 0.15)
    -- title band: logo, the window title (TitleFont 16), close; a hairline under it
    local logo = win:CreateTexture(nil, "ARTWORK")
    logo:SetTexture(Skin.LOGO)
    logo:SetSize(24, 24)
    logo:SetPoint("LEFT", win, "TOPLEFT", 10, -TITLE_H / 2)
    win.title = win:CreateFontString(nil, "OVERLAY")
    Skin.TitleFont(win.title, 16)
    win.title:SetTextColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3])
    win.title:SetPoint("LEFT", logo, "RIGHT", 6, 0)
    local close = Skin.CloseButton(win, function() win:Hide() end)
    close:SetPoint("RIGHT", win, "TOPRIGHT", -6, -TITLE_H / 2)
    local rule = Skin.Hairline(win, Skin.LINE, 1)
    rule:SetPoint("TOPLEFT", 5, -TITLE_H)
    rule:SetPoint("TOPRIGHT", -5, -TITLE_H)

    -- drag mode: two slots, the arrow between them; each slot's label sits
    -- 18 above it (12 text + 6), so the slots start 18 under the body's top
    local slotTop = BODY_Y - 18
    local a = MakeSlot(win, 1)
    a.button:SetPoint("TOP", win, "TOP", -110, slotTop)
    local b = MakeSlot(win, 2)
    b.button:SetPoint("TOP", win, "TOP", 110, slotTop)
    local arrow = win:CreateTexture(nil, "ARTWORK")
    arrow:SetTexture("Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up")
    arrow:SetSize(30, 30)
    arrow:SetPoint("CENTER", win, "TOP", 0, slotTop - 28)
    win.arrow = arrow

    -- two ways to use it, side by side under the title (fitted to the PT labels in Update)
    win.mode = Skin.Segmented(win, { { "drag", "Drag items" }, { "type", "Type numbers" } }, 120, function(k)
        TRM.db.calcMode = k ~= "drag" and k or nil
        Update()
    end)
    win.mode:SetPoint("TOP", win, "TOP", 0, MODE_Y)
    Skin.FitSegmented(win.mode, 120, Skin.ROW)

    -- typing: Spirit, Strength, Stamina, Agility, HP5 for each side, in a
    -- label column and two box columns, centred in the window
    local cols = Skin.Columns(nil, { 150, 96, 96, gap = Skin.GAP, inset = math.floor((WIN_W - 150 - 96 - 96 - 2 * Skin.GAP) / 2) })
    cols:Layout(WIN_W)
    local tp = CreateFrame("Frame", nil, win)
    tp:SetPoint("TOPLEFT", 0, BODY_Y)
    tp:SetPoint("TOPRIGHT", 0, BODY_Y)
    tp:SetHeight(118)
    tp.labels = {}
    tp.head1 = Skin.RoleText(tp, "label", "CENTER")
    tp.head1:SetPoint("TOP", tp, "TOPLEFT", cols:X(2) + cols:W(2) / 2, 0)
    tp.head2 = Skin.RoleText(tp, "label", "CENTER")
    tp.head2:SetPoint("TOP", tp, "TOPLEFT", cols:X(3) + cols:W(3) / 2, 0)
    -- the boxes in typing order: down "You wear", then down "New item".
    -- Tab / Enter: next box (Shift-Tab: the one before); Enter on the last one
    -- and ESC let go of the keyboard
    local order = {}
    local function Focus(box, step)
        for i, o in ipairs(order) do
            if o == box then
                local nxt = order[i + step]
                if nxt then nxt:SetFocus() else box:ClearFocus() end
                return
            end
        end
    end
    local function Box()
        local bx = CreateFrame("EditBox", nil, tp, Skin.TEMPLATE)
        bx:SetSize(cols:W(2), 18)
        bx:SetAutoFocus(false)
        bx:SetFontObject("GameFontHighlight")
        bx:SetJustifyH("CENTER")
        bx:SetMaxLetters(4)
        if bx.SetBackdrop then
            Skin.Rounded(bx, 6)
            bx:SetBackdropColor(Skin.FIELD[1], Skin.FIELD[2], Skin.FIELD[3], 0.95)
            bx:SetBackdropBorderColor(Skin.FIELD_EDGE[1], Skin.FIELD_EDGE[2], Skin.FIELD_EDGE[3], 1)
        end
        bx:SetScript("OnEscapePressed", bx.ClearFocus)
        bx:SetScript("OnEnterPressed", function(self) Focus(self, 1) end)
        bx:SetScript("OnTabPressed", function(self) Focus(self, IsShiftKeyDown() and -1 or 1) end)
        bx:SetScript("OnTextChanged", function(_, user) if user then Update() end end)
        bx:SetScript("OnEditFocusGained", function(self)
            if self.SetBackdropBorderColor then self:SetBackdropBorderColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], 1) end
            self:HighlightText()
        end)
        bx:SetScript("OnEditFocusLost", function(self)
            if self.SetBackdropBorderColor then self:SetBackdropBorderColor(Skin.FIELD_EDGE[1], Skin.FIELD_EDGE[2], Skin.FIELD_EDGE[3], 1) end
            self:HighlightText(0, 0)
        end)
        return bx
    end
    for k, s in ipairs(TYPED) do
        local y = -18 - (k - 1) * 20
        local lbl = Skin.RoleText(tp, "small", "RIGHT")
        lbl:SetPoint("TOPRIGHT", tp, "TOPLEFT", cols:X(1) + cols:W(1), y - 3)
        tp.labels[k] = lbl
        for side = 1, 2 do
            local bx = Box()
            bx:SetPoint("TOPLEFT", tp, "TOPLEFT", cols:X(side + 1), y)
            typed[side][s[1]] = bx
        end
    end
    for side = 1, 2 do
        for _, s in ipairs(TYPED) do order[#order + 1] = typed[side][s[1]] end
    end
    tp:Hide()
    win.typePanel = tp

    -- the verdict, on parchment, at the foot
    local v = Skin.Card(win)
    v:SetPoint("BOTTOMLEFT", 12, 12)
    v:SetPoint("BOTTOMRIGHT", -12, 12)
    v:SetHeight(CARD_H)
    -- the headline: the hp/s number (number role), coloured by the verdict
    v.big = Skin.RoleText(v, "number", "CENTER")
    v.big:SetPoint("TOP", 0, -12)
    v.big:SetShadowOffset(0, 0)
    v.why = Skin.RoleText(v, "small", "CENTER")
    v.why:SetPoint("TOP", v.big, "BOTTOM", 0, -6)
    v.why:SetWidth(WIN_W - 32)
    v.why:SetHeight(24)          -- (2.3.1) two lines (the PT text was cut)
    v.why:SetJustifyV("TOP")
    v.why:SetWordWrap(true)
    v.why:SetTextColor(Skin.INK[1], Skin.INK[2], Skin.INK[3])
    v.why:SetShadowOffset(0, 0)
    v.foot = Skin.RoleText(v, "small", "CENTER")
    v.foot:SetPoint("TOP", v.why, "BOTTOM", 0, -4)
    v.foot:SetWidth(WIN_W - 32)
    v.foot:SetHeight(24)         -- (2.3.1) two lines: the armor warning was hidden
    v.foot:SetJustifyV("TOP")
    v.foot:SetWordWrap(true)
    v.foot:SetTextColor(0.32, 0.22, 0.11)   -- (1.9.3) INK_DIM, darker
    v.foot:SetShadowOffset(0, 0)
    win.verdict = v
    win:Hide()
end

-- shift-click while hovering a slot (or with the window open: into "new item")
hooksecurefunc("ChatEdit_InsertLink", function(link)
    -- (2.3.1) not when a chat edit box is active: that shift-click is for the chat
    local chat = ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow()
    if chat and chat.IsShown and not chat:IsShown() then chat = nil end
    if win and win:IsShown() and not chat and type(link) == "string" and link:find("item:") then
        Put(win.hover or 2, link)
    end
end)

function TRM:OpenCalculator(link)
    if TRM.db.calcWindow == false then
        TRM:Print(L2("the calculator window is off (Options -> Display).", "a janela da calculadora está desligada (Opções -> Exibição)."))
        return
    end
    if not win then Create() end
    win:Show()
    if link then Put(2, link) else Update() end
end

function TRM:ToggleCalculator()
    if win and win:IsShown() then win:Hide() else self:OpenCalculator() end
end

TRM.loadedFiles = TRM.loadedFiles or {}
TRM.loadedFiles["UI/CalcWindow.lua"] = true
