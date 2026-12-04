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
-------------------------------------------------------------------------------
local win
local slots = {}

local function PT() return TRM.db and TRM.db.lang == "pt" end
local function L(en, pt) return PT() and pt or en end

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
    if (st.spi or 0) ~= 0 then parts[#parts + 1] = st.spi .. L(" Spirit", " Espírito") end
    if (st.hp5 or 0) ~= 0 then parts[#parts + 1] = st.hp5 .. " HP5" end
    if (st.sta or 0) ~= 0 then parts[#parts + 1] = st.sta .. L(" Sta", " Vigor") end
    if (st.armor or 0) ~= 0 then parts[#parts + 1] = st.armor .. L(" armor", " armadura") end
    return #parts > 0 and table.concat(parts, "  /  ") or L("no regen stats", "sem atributos de regeneração")
end

-- The comparison, or nil until both sides hold an item.
-- Two ways to use it: drag items in, or type the numbers.
local mode = "drag"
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
    if mode == "type" then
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
    if mode == "type" then
        local function sum(v) return string.format(L("%d Spi %d HP5", "%d Espírito %d HP5"), v.spi, v.hp5) end
        new, old = sum(TypedStats(2)), sum(TypedStats(1))
    end
    local top = TRM.char.calcLog[1]
    if top and top.new == new and top.old == old then table.remove(TRM.char.calcLog, 1) end
    table.insert(TRM.char.calcLog, 1, { new = new, old = old, total = r.total, hp = r.hp, t = time(), newLink = slots[2].link })
    while #TRM.char.calcLog > 20 do table.remove(TRM.char.calcLog) end
end

local function Update()
    if not win then return end
    local drag = mode == "drag"
    win.mode:Select(mode)
    win.mode.buttons[1]:SetText(L("Drag items", "Arrastar itens"))
    win.mode.buttons[2]:SetText(L("Type numbers", "Digitar números"))
    win.typePanel:SetShown(not drag)
    for _, s in ipairs(slots) do
        for _, w in ipairs({ s.button, s.label, s.hint, s.name, s.stats }) do w:SetShown(drag) end
    end
    win.arrow:SetShown(drag)
    if not drag then
        win.typePanel.head1:SetText(L("You wear", "Você usa"))
        win.typePanel.head2:SetText(L("New item", "Item novo"))
        for k, s in ipairs(TYPED) do win.typePanel.labels[k]:SetText(PT() and s[3] or s[2]) end
    end
    for i, s in ipairs(slots) do
        local link = s.link
        local _, _, quality, _, _, _, _, _, _, icon = link and TRM.API.GetItemInfo(link)
        s.icon:SetTexture(icon or nil)
        s.icon:SetShown(icon ~= nil)
        s.empty:SetShown(not link)
        s.hint:SetShown(drag and not link)
        local r, g, b = 0.3, 0.3, 0.3
        if quality and TRM.API.GetItemQualityColor then r, g, b = TRM.API.GetItemQualityColor(quality) end
        s.edge:SetVertexColor(link and r or Skin.BEIGE[1], link and g or Skin.BEIGE[2], link and b or Skin.BEIGE[3], link and 1 or 0.35)
        s.name:SetText(link or "")
        s.stats:SetText(StatLine(link))
        s.label:SetText(i == 1 and L("You wear", "Você usa") or L("New item", "Item novo"))
        s.hint:SetText(L("Drop an item here", "Arraste um item aqui"))
    end
    win.title:SetText(L("Worth swapping?", "Compensa trocar?"))
    local r = Compare()
    local v = win.verdict
    if not r then
        if drag then
            v.big:SetText(slots[2].link and L("Drop your item on the left", "Arraste o seu item para a esquerda")
                or L("Drop the new item on the right", "Arraste o item novo para a direita"))
            v.why:SetText(L("Your item in that slot fills in by itself.", "O seu item daquele espaço entra sozinho."))
        else
            v.big:SetText(L("Type the stats of both items", "Digite os atributos dos dois itens"))
            v.why:SetText(L("Leave a box empty for 0.", "Uma caixa vazia conta como 0."))
        end
        v.big:SetTextColor(0.32, 0.22, 0.11)   -- (1.9.3) INK_DIM, darker
        v.foot:SetText("")
        return
    end
    local up, even = r.total > 0.005, math.abs(r.total) <= 0.005
    if even then
        v.big:SetText(string.format(L("ABOUT EVEN  %+.2f hp/s", "QUASE IGUAL  %+.2f hp/s"), r.total))
        v.big:SetTextColor(Skin.INK[1], Skin.INK[2], Skin.INK[3])
    elseif up then
        v.big:SetText(string.format(L("YOU GAIN  %+.2f hp/s", "VOCÊ GANHA  %+.2f hp/s"), r.total))
        v.big:SetTextColor(0.03, 0.30, 0.10)   -- (1.9.3) GREEN_INK
    else
        v.big:SetText(string.format(L("YOU LOSE  %+.2f hp/s", "VOCÊ PERDE  %+.2f hp/s"), r.total))
        v.big:SetTextColor(0.52, 0.06, 0.04)   -- (1.9.3) BLOOD
    end
    local parts = { string.format(L("regen %+.2f (%+d Spirit, %+d HP5)", "regeneração %+.2f (%+d Espírito, %+d HP5)"), r.regen, r.dSpi, r.dHp5) }
    if r.dArmor ~= 0 then
        parts[#parts + 1] = r.armorUnknown and string.format(L("%+d armor not counted yet", "%+d de armadura ainda não conta"), r.dArmor)
            or string.format(L("damage saved %+.2f", "dano evitado %+.2f"), r.armorHPS)
    end
    if r.hp ~= 0 then parts[#parts + 1] = string.format(L("health %+d", "vida %+d"), r.hp) end
    v.why:SetText(table.concat(parts, "   /   "))
    -- the score by your weights (Strength and Agility count here)
    local note = r.armorUnknown and L("  -  fight 3-5 times to weigh armor", "  -  lute 3-5 vezes para pesar a armadura") or ""
    v.foot:SetText(string.format(L("Score by your weights: %+.0f", "Pontuação pelos seus pesos: %+.0f"), r.score or 0) .. note)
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
    s.label = Skin.Text(parent, "GameFontNormalSmall", nil, "CENTER")
    s.label:SetPoint("BOTTOM", b, "TOP", 0, 6)
    s.label:SetTextColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3])
    s.hint = Skin.Text(parent, "GameFontDisableSmall", nil, "CENTER")
    s.hint:SetPoint("TOP", b, "BOTTOM", 0, -6)
    s.name = Skin.Text(parent, "GameFontHighlightSmall", nil, "CENTER")
    s.name:SetPoint("TOP", b, "BOTTOM", 0, -6)
    s.name:SetWidth(170)
    s.name:SetWordWrap(false)
    s.stats = Skin.Text(parent, "GameFontDisableSmall", nil, "CENTER")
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
            GameTooltip:AddLine(L("Right-click: empty", "Botão direito: esvaziar"), 0.6, 0.6, 0.6)
        else
            GameTooltip:SetText(L("Drag an item here (or shift-click one)", "Arraste um item aqui (ou Shift+clique em um)"), 1, 1, 1)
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
    win = Skin.Panel("TrollRegenCompanionCalc", UIParent, 440, 316, 0.97)   -- (2.3.1) 24 px taller: the verdict has two-line notes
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
    local logo = win:CreateTexture(nil, "ARTWORK")
    logo:SetTexture(Skin.LOGO)
    logo:SetSize(24, 24)
    logo:SetPoint("TOPLEFT", 10, -6)
    win.title = win:CreateFontString(nil, "OVERLAY")
    Skin.TitleFont(win.title, 16)
    win.title:SetTextColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3])
    win.title:SetPoint("LEFT", logo, "RIGHT", 6, 0)
    local close = Skin.CloseButton(win, function() win:Hide() end)
    close:SetPoint("TOPRIGHT", -6, -6)
    local rule = Skin.Hairline(win, Skin.LINE, 1)
    rule:SetPoint("TOPLEFT", 5, -34)
    rule:SetPoint("TOPRIGHT", -5, -34)

    local a = MakeSlot(win, 1)
    a.button:SetPoint("TOP", win, "TOP", -110, -88)
    local b = MakeSlot(win, 2)
    b.button:SetPoint("TOP", win, "TOP", 110, -88)
    local arrow = win:CreateTexture(nil, "ARTWORK")
    arrow:SetTexture("Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up")
    arrow:SetSize(30, 30)
    arrow:SetPoint("CENTER", win, "TOP", 0, -116)
    win.arrow = arrow

    -- two ways to use it, side by side under the title
    win.mode = Skin.Segmented(win, { { "drag", "Drag items" }, { "type", "Type numbers" } }, 120, function(k)
        mode = k
        Update()
    end)
    win.mode:SetPoint("TOP", win, "TOP", 0, -40)

    -- typing: Spirit, Strength, Stamina, Agility, HP5 for each side
    local tp = CreateFrame("Frame", nil, win)
    tp:SetPoint("TOPLEFT", 16, -70)
    tp:SetPoint("TOPRIGHT", -16, -70)
    tp:SetHeight(120)
    tp.labels = {}
    tp.head1 = Skin.Text(tp, "GameFontNormalSmall", nil, "CENTER")
    tp.head1:SetPoint("TOP", tp, "TOPLEFT", 228, 0)
    tp.head1:SetTextColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3])
    tp.head2 = Skin.Text(tp, "GameFontNormalSmall", nil, "CENTER")
    tp.head2:SetPoint("TOP", tp, "TOPLEFT", 330, 0)
    tp.head2:SetTextColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3])
    local function Box()
        local b = CreateFrame("EditBox", nil, tp, Skin.TEMPLATE)
        b:SetSize(84, 18)
        b:SetAutoFocus(false)
        b:SetFontObject("GameFontHighlight")
        b:SetJustifyH("CENTER")
        b:SetMaxLetters(4)
        if b.SetBackdrop then
            Skin.Rounded(b, 6)
            b:SetBackdropColor(Skin.FIELD[1], Skin.FIELD[2], Skin.FIELD[3], 0.95)
            b:SetBackdropBorderColor(Skin.FIELD_EDGE[1], Skin.FIELD_EDGE[2], Skin.FIELD_EDGE[3], 1)
        end
        b:SetScript("OnEscapePressed", b.ClearFocus)
        b:SetScript("OnEnterPressed", b.ClearFocus)
        b:SetScript("OnTextChanged", function(_, user) if user then Update() end end)
        b:SetScript("OnEditFocusGained", function(self)
            if self.SetBackdropBorderColor then self:SetBackdropBorderColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], 1) end
        end)
        b:SetScript("OnEditFocusLost", function(self)
            if self.SetBackdropBorderColor then self:SetBackdropBorderColor(Skin.FIELD_EDGE[1], Skin.FIELD_EDGE[2], Skin.FIELD_EDGE[3], 1) end
        end)
        return b
    end
    for k, s in ipairs(TYPED) do
        local y = -18 - (k - 1) * 20
        local lbl = Skin.Text(tp, "GameFontHighlightSmall", nil, "RIGHT")
        lbl:SetPoint("TOPRIGHT", tp, "TOPLEFT", 170, y - 3)
        lbl:SetTextColor(Skin.BEIGE_DIM[1] + 0.15, Skin.BEIGE_DIM[2] + 0.15, Skin.BEIGE_DIM[3] + 0.12)
        tp.labels[k] = lbl
        for side = 1, 2 do
            local b = Box()
            b:SetPoint("TOP", tp, "TOPLEFT", side == 1 and 228 or 330, y)
            typed[side][s[1]] = b
        end
    end
    tp:Hide()
    win.typePanel = tp

    -- the verdict, on parchment
    local v = Skin.Card(win)
    v:SetPoint("BOTTOMLEFT", 12, 12)
    v:SetPoint("BOTTOMRIGHT", -12, 12)
    v:SetHeight(110)
    v.big = v:CreateFontString(nil, "OVERLAY")
    Skin.TitleFont(v.big, 20)
    v.big:SetPoint("TOP", 0, -12)
    v.big:SetShadowOffset(0, 0)
    v.why = v:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    Skin.Restyle(v.why, "GameFontHighlightSmall")
    v.why:SetPoint("TOP", v.big, "BOTTOM", 0, -6)
    v.why:SetWidth(408)
    v.why:SetHeight(24)          -- (2.3.1) two lines (the PT text was cut)
    v.why:SetJustifyV("TOP")
    v.why:SetWordWrap(true)
    v.why:SetTextColor(Skin.INK[1], Skin.INK[2], Skin.INK[3])
    v.why:SetShadowOffset(0, 0)
    v.foot = v:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    Skin.Restyle(v.foot, "GameFontHighlightSmall")
    v.foot:SetPoint("TOP", v.why, "BOTTOM", 0, -4)
    v.foot:SetWidth(408)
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
        TRM:Print(L("the calculator window is off (Options -> Display).", "a janela da calculadora está desligada (Opções -> Exibição)."))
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
