-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

-------------------------------------------------------------------------------
-- Marker bar: easy marking for a tank who pulls rooms.
--   row 1  mark a mob with a raid icon (Star .. Skull) or clear its mark
--   row 2  place a ground (world) marker, or clear them all
--   row 3  ping your target: attack, warning, on my way, assist
-- Every action button is a SecureActionButtonTemplate running a macro, so it
-- works in combat. Secure attributes are only written out of combat: the bar
-- is built at PLAYER_LOGIN, or when combat ends if the UI loaded in combat.
--
-- What the macros rely on (Blizzard's Forever UI source, 1.60.1):
--   /tm  [conditions] N   SetRaidTarget(unit, N); "!N" never toggles the mark
--                         off, "0" clears it; no unit -> "target".
--   /wm  [@cursor] N      PlaceRaidMarker(N, "cursor"): placed at the cursor;
--                         without @cursor the game shows a placement reticle.
--   /cwm N | ALL          ClearRaidMarker(N); the localized word ALL clears all.
--   /ping [cond] 1..4     1 attack, 2 warning, 3 on my way, 4 assist. With
--                         conditions that find no unit it sends nothing.
-- World marker IDs are not raid icon IDs: 1 blue square, 2 green triangle,
-- 3 purple diamond, 4 red cross, 5 yellow star, 6 orange circle, 7 silver
-- moon, 8 white skull.
--
-- Key bindings (Bindings.xml) click the named TrollRegen* buttons made here.
-- Those buttons are never hidden and have no size: a bound key clicks them,
-- the mouse never can. The bar's own buttons are separate (no names).
--
-- The mark RING (the main way, the bar is secondary): a circle of the 8 raid
-- icons around the cursor. Double-click a mob (Ctrl + double-click: pings),
-- or hold the "Marker wheel" key and release over an icon. Tabs on top switch
-- the same ring to ground markers or pings.
-- Why every ring icon is a secure button (Blizzard's Forever UI source):
--   SetRaidTarget, PlaceRaidMarker, ClearRaidMarker and C_Ping.SendMacroPing
--   are all HasRestrictions (protected) in the API docs, so only a
--   SecureActionButton ("raidtarget", "worldmarker", "/ping" macro) may call
--   them. The ring is a secure header: a key may open it in combat, and it
--   is placed at the cursor by the restricted SetPoint(..., "$cursor").
--   A double-click is seen by insecure code (GLOBAL_MOUSE_DOWN/UP events):
--   it may open the ring only OUT of combat (insecure code cannot show a
--   protected frame in combat). In combat the key opens it, on your target.
-- What the player sees (icons, glow, names) is drawn by an insecure layer
-- that only changes alpha and text, which is allowed in combat.
-------------------------------------------------------------------------------

local Markers = {}
TRM.Markers = Markers

local FLAT = "Interface\\Buttons\\WHITE8X8"
local RAID_ICON = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_"
local CLEAR_ICON = "Interface\\Buttons\\UI-GroupLoot-Pass-Up"

-- raid icon index -> name
local ICON_NAME = {
    { "Star", "Estrela" }, { "Circle", "Círculo" }, { "Diamond", "Losango" }, { "Triangle", "Triângulo" },
    { "Moon", "Lua" }, { "Square", "Quadrado" }, { "Cross", "X" }, { "Skull", "Caveira" },
}
-- raid icon index -> the ground marker with the same picture
local ICON_TO_WORLD = { 5, 6, 3, 2, 7, 1, 4, 8 }
local WORLD_TO_ICON = { 6, 4, 3, 7, 1, 2, 5, 8 }
local WORLD_NAME = {   -- by raid icon index
    { "Yellow star", "Estrela amarela" }, { "Orange circle", "Círculo laranja" },
    { "Purple diamond", "Losango roxo" }, { "Green triangle", "Triângulo verde" },
    { "Silver moon", "Lua prateada" }, { "Blue square", "Quadrado azul" },
    { "Red cross", "X vermelho" }, { "White skull", "Caveira branca" },
}

-- The four marks a tank uses most get their own key.
local TARGET_KEYS = {
    { name = "TrollRegenMarkSkull", icon = 8 },
    { name = "TrollRegenMarkCross", icon = 7 },
    { name = "TrollRegenMarkMoon", icon = 5 },
    { name = "TrollRegenMarkSquare", icon = 6 },
}
local KEY_TOGGLE = "TrollRegenMarksToggle"
local KEY_CLEAR = "TrollRegenMarkClear"
local KEY_WORLD = "TrollRegenWorldMark"          -- .. 1 to 4
local KEY_WORLD_CLEAR = "TrollRegenWorldMarkClear"
local KEY_WHEEL = "TrollRegenMarkWheel"          -- hold: the mark ring
local KEY_GROUND_WHEEL = "TrollRegenGroundWheel"  -- press: the ground marker ring
local RING_CLOSE = "TrollRegenMarkRingClose"     -- Esc clicks it while the ring is open

local function BindingOf(buttonName) return "CLICK " .. buttonName .. ":LeftButton" end

local PINGS = {
    { arg = 1, key = "Attack", en = "Attack", pt = "Atacar", file = "Interface\\Icons\\Ability_Warrior_Charge",
      tip = { "Tells the group to attack your target.", "Diz ao grupo para atacar o seu alvo." } },
    { arg = 2, key = "Warning", en = "Warning", pt = "Alerta", file = "Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew",
      tip = { "Warns the group about your target.", "Avisa o grupo sobre o seu alvo." } },
    { arg = 3, key = "OnMyWay", en = "On my way", pt = "A caminho", file = "Interface\\Icons\\Ability_Rogue_Sprint",
      tip = { "Tells the group you are heading to your target.", "Diz ao grupo que você está indo até o seu alvo." } },
    { arg = 4, key = "Assist", en = "Assist", pt = "Ajudar", file = "Interface\\Icons\\Spell_Holy_SealOfSalvation",
      tip = { "Asks the group for help on your target.", "Pede ajuda ao grupo no seu alvo." } },
}

local VALID_POINT = {
    TOPLEFT = true, TOP = true, TOPRIGHT = true, LEFT = true, CENTER = true, RIGHT = true,
    BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true,
}

local BTN, GAP, ROW_GAP, LABEL_W, TITLE_H, CLEAR_GAP = 22, 3, 4, 44, 16, 5
local AMBER = { 0.95, 0.76, 0.36 }

local bar, title, pendingBuild, built, toggleBtn
local rowLabels = {}
local ring, ringBuilt, ev

-------------------------------------------------------------------------------
-- Saved settings: TRM.db.markers = { shown, point, x, y, scale, dclick }
-- (dclick: double-click a mob opens the mark ring; on unless turned off)
-------------------------------------------------------------------------------
local function Settings()
    if not TRM.db then return { shown = false, point = "CENTER", x = 0, y = -180, scale = 1, dclick = true } end
    TRM.db.markers = type(TRM.db.markers) == "table" and TRM.db.markers or {}
    local m = TRM.db.markers
    m.shown = m.shown == true
    m.dclick = m.dclick ~= false
    if type(m.scale) ~= "number" or m.scale < 0.5 or m.scale > 2 then m.scale = 1 end
    if not VALID_POINT[m.point] or type(m.x) ~= "number" or type(m.y) ~= "number" then
        m.point, m.x, m.y = "CENTER", 0, -180
    end
    return m
end

-------------------------------------------------------------------------------
-- Key binding rows (Blizzard's Keybindings page reads these when it builds
-- its rows). Set at load with the game's language, again at login with the
-- add-on's own EN/PT choice.
-------------------------------------------------------------------------------
local function LB(en, pt)
    local usePt
    if TRM.db and TRM.db.lang then
        usePt = TRM.db.lang == "pt"
    else
        usePt = GetLocale and GetLocale() == "ptBR"
    end
    return usePt and pt or en
end

local function SetBindingLabels()
    BINDING_HEADER_TROLLREGEN = "Troll Warrior Companion"
    _G["BINDING_NAME_" .. BindingOf(KEY_WHEEL)] = LB("Marker wheel (hold)", "Roda de marcas (segure)")
    _G["BINDING_NAME_" .. BindingOf(KEY_GROUND_WHEEL)] = LB("Ground marker wheel", "Roda de marcas no chão")
    _G["BINDING_NAME_" .. BindingOf(KEY_TOGGLE)] = LB("Show / hide the marker bar", "Mostrar / esconder a barra de marcas")
    for _, k in ipairs(TARGET_KEYS) do
        local n = ICON_NAME[k.icon]
        _G["BINDING_NAME_" .. BindingOf(k.name)] = LB("Mark ", "Marcar ") .. LB(n[1], n[2])
            .. LB(" (mob under the mouse, else target)", " (mob sob o mouse, senão o alvo)")
    end
    _G["BINDING_NAME_" .. BindingOf(KEY_CLEAR)] = LB("Clear the mark (mob under the mouse, else target)",
        "Tirar a marca (mob sob o mouse, senão o alvo)")
    for w = 1, 4 do
        local n = WORLD_NAME[WORLD_TO_ICON[w]]
        _G["BINDING_NAME_" .. BindingOf(KEY_WORLD .. w)] = LB("Ground marker: ", "Marca no chão: ") .. LB(n[1], n[2])
            .. LB(" (at the cursor)", " (no cursor)")
    end
    _G["BINDING_NAME_" .. BindingOf(KEY_WORLD_CLEAR)] = LB("Clear all ground markers", "Limpar todas as marcas no chão")
end
SetBindingLabels()

-------------------------------------------------------------------------------
-- Helpers
-------------------------------------------------------------------------------
-- The client's own slash word (Blizzard sets SLASH_<NAME>1), English otherwise.
local function Cmd(global, fallback)
    local s = _G[global]
    return (type(s) == "string" and s:sub(1, 1) == "/") and s or fallback
end

local function Colour(key, fallback)
    local Skin = TRM.Skin
    return (Skin and Skin[key]) or fallback
end

local function Leading()
    return (UnitIsGroupLeader and UnitIsGroupLeader("player"))
        or (UnitIsGroupAssistant and UnitIsGroupAssistant("player"))
        or (IsEveryoneAssistant and IsEveryoneAssistant())
end

local function InRaid() return IsInRaid and IsInRaid() end

-- the requirement line under a mark's tooltip, amber when it is not met now
local function TargetNote()
    if InRaid() and not Leading() then
        return { L2("In a raid you need leader or assist to mark.", "Em raide você precisa ser líder ou assistente para marcar."), AMBER }
    end
    return { L2("Works solo and in a party; in a raid it needs leader or assist.",
        "Funciona sozinho e em grupo; em raide precisa de líder ou assistente."), Colour("BEIGE_DIM", { 0.6, 0.56, 0.47 }) }
end

local function WorldNote()
    if not (IsInGroup and IsInGroup()) then
        return { L2("You are not in a group: ground markers only work in a party or raid.",
            "Você não está em grupo: marcas no chão só funcionam em grupo ou raide."), AMBER }
    elseif InRaid() and not Leading() then
        return { L2("In a raid you need leader or assist to place them.",
            "Em raide você precisa ser líder ou assistente para colocá-las."), AMBER }
    end
    return { L2("Needs a group (in a raid: leader or assist).", "Precisa de grupo (em raide: líder ou assistente)."),
        Colour("BEIGE_DIM", { 0.6, 0.56, 0.47 }) }
end

local function KeyLine(binding, label)
    local key = GetBindingKey and GetBindingKey(binding)
    local dim = Colour("BEIGE_DIM", { 0.6, 0.56, 0.47 })
    if key then
        local text = (GetBindingText and GetBindingText(key)) or key
        return { (label or L2("Key: ", "Tecla: ")) .. text, Colour("ACCENT", { 0.42, 0.88, 0.54 }) }
    end
    return { L2("No key yet: set one in Key Bindings > Troll Warrior Companion.",
        "Sem tecla ainda: defina em Teclas de atalho > Troll Warrior Companion."), dim }
end

-- self.tip() returns { title, line, line, ... }; a line is { text, colour }
local function ShowTip(self)
    if not self.tip then return end
    local t = self.tip()
    if not t then return end
    local gold = Colour("GOLD", { 0.93, 0.80, 0.52 })
    local text = Colour("TEXT", { 0.93, 0.91, 0.86 })
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(t[1], gold[1], gold[2], gold[3])
    for i = 2, #t do
        local line = t[i]
        if type(line) == "table" then
            local c = line[2] or text
            GameTooltip:AddLine(line[1], c[1], c[2], c[3], true)
        elseif line then
            GameTooltip:AddLine(line, text[1], text[2], text[3], true)
        end
    end
    GameTooltip:Show()
end

local function HideTip() GameTooltip:Hide() end

local function Say(en, pt)
    if TRM.Print then TRM:Print(L2(en, pt)) end
end

-- one line per session, only while the wheel key is not bound
local hinted
local function WheelHint()
    if hinted then return end
    if GetBindingKey and GetBindingKey(BindingOf(KEY_WHEEL)) then return end
    hinted = true
    Say('Tip: double-click a mob to open the mark ring (Ctrl + double-click: pings). For combat, bind a key: Key Bindings > Troll Warrior Companion > "Marker wheel (hold)".',
        'Dica: clique duas vezes num mob para abrir o anel de marcas (Ctrl + duplo clique: pings). Para o combate, defina uma tecla: Teclas de atalho > Troll Warrior Companion > "Roda de marcas (segure)".')
end

-------------------------------------------------------------------------------
-- Secure buttons
-------------------------------------------------------------------------------
-- A key-only button: named (the binding clicks it by name), no size, never
-- hidden. Plain "type"/"macrotext" match any mouse button and any modifier,
-- so a key bound with Shift/Ctrl/Alt still runs it. Registered for press and
-- release: SecureActionButton_OnClick acts once, on the press or the release
-- as the player's "cast on key down" option (ActionButtonUseKeyDown) says.
-- Made once: a build that is tried again reuses the same named button.
local keyButtons = {}
local function KeyButton(name, macro)
    local b = keyButtons[name]
    if not b then
        b = CreateFrame("Button", name, UIParent, "SecureActionButtonTemplate")
        b:RegisterForClicks("AnyUp", "AnyDown")
        keyButtons[name] = b
    end
    b:SetAttribute("type", "macro")
    b:SetAttribute("macrotext", macro)
    return b
end

-- A bar button: plain textures on a secure button (no Skin.Button, which is
-- insecure). "*macrotext1" / "*macrotext2": left / right click, any modifier.
-- Keys and mouse clicks both act once: on the press or on the release, as
-- the ActionButtonUseKeyDown setting says.
local function BarButton(parent, left, right, tip)
    local b = CreateFrame("Button", nil, parent, "SecureActionButtonTemplate")
    b:SetSize(BTN, BTN)
    b:RegisterForClicks("AnyUp", "AnyDown")
    b:SetAttribute("type", "macro")
    b:SetAttribute("*macrotext1", left)
    if right then b:SetAttribute("*macrotext2", right) end
    local edge = Colour("BTN_EDGE", { 0.27, 0.26, 0.24 })
    local fill = Colour("IRON_2", { 0.085, 0.086, 0.092 })
    b.edge = b:CreateTexture(nil, "BACKGROUND", nil, 0)
    b.edge:SetTexture(FLAT)
    b.edge:SetAllPoints()
    b.edge:SetVertexColor(edge[1], edge[2], edge[3], 1)
    b.fill = b:CreateTexture(nil, "BACKGROUND", nil, 1)
    b.fill:SetTexture(FLAT)
    b.fill:SetPoint("TOPLEFT", 1, -1)
    b.fill:SetPoint("BOTTOMRIGHT", -1, 1)
    b.fill:SetVertexColor(fill[1], fill[2], fill[3], 1)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 2, -2)
    b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetTexture(FLAT)
    hl:SetPoint("TOPLEFT", 1, -1)
    hl:SetPoint("BOTTOMRIGHT", -1, 1)
    hl:SetVertexColor(1, 1, 1, 0.16)
    b:SetScript("OnMouseDown", function(self) self.icon:SetVertexColor(0.65, 0.65, 0.65) end)
    b:SetScript("OnMouseUp", function(self) self.icon:SetVertexColor(1, 1, 1) end)
    b.tip = tip
    b:SetScript("OnEnter", ShowTip)
    b:SetScript("OnLeave", HideTip)
    b:SetFrameLevel(parent:GetFrameLevel() + 3)
    return b
end

local function SetIconFile(b, file, crop)
    b.icon:SetTexture(file)
    if crop then b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
end

-------------------------------------------------------------------------------
-- Position
-------------------------------------------------------------------------------
local function Place()
    local m = Settings()
    bar:SetScale(m.scale)
    bar:ClearAllPoints()
    bar:SetPoint(m.point, UIParent, m.point, m.x, m.y)
end

-- saved as TOPLEFT of UIParent, in the bar's own scale
local function SavePosition()
    local left, top = bar:GetLeft(), bar:GetTop()
    if not (left and top) then return end
    local k = UIParent:GetEffectiveScale() / bar:GetEffectiveScale()
    local m = Settings()
    m.point = "TOPLEFT"
    m.x = left - (UIParent:GetLeft() or 0) * k
    m.y = top - (UIParent:GetTop() or 0) * k
    Place()
end

local function StopMoving()
    if bar and bar.moving and not InCombatLockdown() then
        bar.moving = nil
        bar:StopMovingOrSizing()
        SavePosition()
    end
end

-------------------------------------------------------------------------------
-- Texts that follow the EN/PT switch
-------------------------------------------------------------------------------
local function RefreshTexts()
    if title then title:SetText(L2("Marks", "Marcas")) end
    for _, r in ipairs(rowLabels) do r.fs:SetText(L2(r.en, r.pt)) end
    SetBindingLabels()
end

-------------------------------------------------------------------------------
-- Build (out of combat only)
-------------------------------------------------------------------------------
local function Build()
    if bar or InCombatLockdown() then return end
    local Skin = TRM.Skin
    local m = Settings()
    local TM = Cmd("SLASH_TARGET_MARKER1", "/tm")
    local WM = Cmd("SLASH_WORLD_MARKER1", "/wm")
    local CWM = Cmd("SLASH_CLEAR_WORLD_MARKER1", "/cwm")
    local PING = Cmd("SLASH_PING1", "/ping")
    local allWord = (type(ALL) == "string" and ALL ~= "") and ALL or "all"
    -- keys: the mob under the mouse, else your target. The bar: your target
    -- (the mouse is on the bar, not on a mob, when you click it).
    -- (harm,nodead: a mouse resting on a party frame never marks the healer)
    local UNIT = " [@mouseover,harm,nodead][@target,exists] "
    local BAR_UNIT = " [@target,exists] "

    local hasWorld = type(PlaceRaidMarker) == "function" and type(ClearRaidMarker) == "function"
    local numWorld = math.min(8, tonumber(NUM_WORLD_RAID_MARKERS) or 8)
    local hasPing = type(C_Ping) == "table" and type(SLASH_PING1) == "string"
    if hasPing and C_Ping.IsPingSystemEnabled then
        local ok, on = pcall(C_Ping.IsPingSystemEnabled)
        if ok and on == false then hasPing = false end
    end

    -- the bar: explicitly protected, so a secure click can show or hide it
    bar = CreateFrame("Frame", nil, UIParent, "SecureHandlerStateTemplate")
    bar:SetFrameStrata("MEDIUM")
    bar:SetClampedToScreen(true)
    bar:SetMovable(true)
    bar:Hide()

    local bevel = Skin and Skin.Bevel and Skin.Bevel()
    local PAD = bevel and 12 or 8
    local nRows = 1 + (hasWorld and 1 or 0) + (hasPing and 1 or 0)
    local width = PAD * 2 + LABEL_W + 9 * BTN + 8 * GAP + CLEAR_GAP
    local height = PAD * 2 + TITLE_H + nRows * BTN + (nRows - 1) * ROW_GAP
    bar:SetSize(width, height)

    -- the look, on an insecure child (Skin.Panel), which also takes the drag
    local skin
    if Skin and Skin.Panel then
        skin = Skin.Panel(nil, bar, width, height, 0.95)
        if skin.corners4 then
            for _, t in ipairs(skin.corners4) do t:SetSize(12, 12) end   -- a small bar: small brackets
        end
    else
        skin = CreateFrame("Frame", nil, bar)
        local bg = skin:CreateTexture(nil, "BACKGROUND")
        bg:SetTexture(FLAT)
        bg:SetAllPoints()
        bg:SetVertexColor(0.055, 0.056, 0.060, 0.95)
    end
    skin:ClearAllPoints()
    skin:SetAllPoints(bar)
    skin:SetFrameLevel(bar:GetFrameLevel())
    skin:EnableMouse(true)
    skin:RegisterForDrag("LeftButton")
    skin:SetScript("OnDragStart", function()
        if IsShiftKeyDown() and not InCombatLockdown() then
            bar.moving = true
            bar:StartMoving()
        end
    end)
    skin:SetScript("OnDragStop", StopMoving)
    skin.tip = function()
        return { L2("Marks", "Marcas"),
            { L2("Easier: double-click a mob for the mark ring (Ctrl + double-click: pings), or hold the mark wheel key.",
                "Mais fácil: clique duas vezes num mob para o anel de marcas (Ctrl + duplo clique: pings), ou segure a tecla da roda de marcas."),
                Colour("ACCENT", { 0.42, 0.88, 0.54 }) },
            KeyLine(BindingOf(KEY_WHEEL), L2("Mark wheel key (hold, works in combat): ", "Tecla da roda de marcas (segure, funciona em combate): ")),
            { L2("Shift + drag to move it (out of combat).", "Shift + arrastar para mover (fora de combate).") },
            { L2("Right-click a mark or a ground marker to clear that one.",
                "Clique direito numa marca ou marca no chão para tirar só ela.") },
            KeyLine(BindingOf(KEY_TOGGLE), L2("Show / hide key (works in combat): ", "Tecla mostrar / esconder (funciona em combate): ")) }
    end
    skin:SetScript("OnEnter", ShowTip)
    skin:SetScript("OnLeave", HideTip)

    -- title
    if Skin and Skin.Text then
        title = Skin.Text(skin, "GameFontNormalSmall", 11)
    else
        title = skin:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    end
    local gold = Colour("GOLD", { 0.93, 0.80, 0.52 })
    title:SetTextColor(gold[1], gold[2], gold[3])
    title:SetPoint("TOPLEFT", bar, "TOPLEFT", PAD, -PAD + 2)

    -- close X: a secure click, so it also works in combat
    local close = CreateFrame("Button", nil, bar, "SecureHandlerClickTemplate")
    close:SetSize(16, 16)
    close:SetPoint("TOPRIGHT", bar, "TOPRIGHT", -PAD + 3, -PAD + 4)
    close:SetFrameLevel(bar:GetFrameLevel() + 3)
    close:RegisterForClicks("LeftButtonUp")
    close:SetFrameRef("bar", bar)
    close:SetAttribute("_onclick", [[ self:GetFrameRef("bar"):Hide() ]])
    local red, redHi = Colour("RED", { 0.45, 0.10, 0.08 }), Colour("RED_HI", { 0.60, 0.14, 0.10 })
    close.bg = close:CreateTexture(nil, "BACKGROUND")
    close.bg:SetTexture(FLAT)
    close.bg:SetAllPoints()
    close.bg:SetVertexColor(red[1], red[2], red[3], bevel and 1 or 0)
    close.x = close:CreateFontString(nil, "OVERLAY")
    close.x:SetFont("Fonts\\FRIZQT__.TTF", 12, "")
    close.x:SetPoint("CENTER", 0, 1)
    close.x:SetText("x")
    close.x:SetTextColor(1, 0.93, 0.8)
    close:SetScript("OnEnter", function(self)
        self.bg:SetVertexColor(redHi[1], redHi[2], redHi[3], 1)
        ShowTip(self)
    end)
    close:SetScript("OnLeave", function(self)
        self.bg:SetVertexColor(red[1], red[2], red[3], bevel and 1 or 0)
        HideTip()
    end)
    close.tip = function()
        return { L2("Close", "Fechar"), KeyLine(BindingOf(KEY_TOGGLE), L2("Open it again with: ", "Abra de novo com: ")) }
    end

    local function RowLabel(row, en, pt)
        local fs
        if Skin and Skin.Text then
            fs = Skin.Text(skin, "GameFontDisableSmall", 10)
        else
            fs = skin:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        end
        fs:SetWidth(LABEL_W - 4)
        fs:SetJustifyH("LEFT")
        fs:SetPoint("LEFT", bar, "TOPLEFT", PAD, -(PAD + TITLE_H + (row - 1) * (BTN + ROW_GAP) + BTN / 2))
        rowLabels[#rowLabels + 1] = { fs = fs, en = en, pt = pt }
    end

    local function At(b, row, col, afterGap)
        b:SetPoint("TOPLEFT", bar, "TOPLEFT",
            PAD + LABEL_W + (col - 1) * (BTN + GAP) + (afterGap and CLEAR_GAP or 0),
            -(PAD + TITLE_H + (row - 1) * (BTN + ROW_GAP)))
    end

    local keyFor = {}                        -- raid icon -> its key button
    for _, k in ipairs(TARGET_KEYS) do keyFor[k.icon] = k.name end

    -- row 1: mark the mob
    local row = 1
    RowLabel(row, "Mobs", "Mobs")
    local clearMark = TM .. BAR_UNIT .. "0"
    for i = 1, 8 do
        local n = ICON_NAME[i]
        local b = BarButton(bar, TM .. BAR_UNIT .. "!" .. i, clearMark, function()
            local t = { L2("Mark: ", "Marcar: ") .. L2(n[1], n[2]),
                { L2("Puts this icon on your target. Right-click clears your target's mark.",
                    "Põe este ícone no seu alvo. Clique direito tira a marca do alvo.") },
                TargetNote() }
            if keyFor[i] then
                t[#t + 1] = KeyLine(BindingOf(keyFor[i]), L2("Key (mob under the mouse, else target): ",
                    "Tecla (mob sob o mouse, senão o alvo): "))
            end
            return t
        end)
        SetIconFile(b, RAID_ICON .. i)
        At(b, row, i)
    end
    local b = BarButton(bar, clearMark, nil, function()
        return { L2("Clear the mark", "Tirar a marca"),
            { L2("Removes the icon from your target.", "Tira o ícone do seu alvo.") },
            TargetNote(),
            KeyLine(BindingOf(KEY_CLEAR), L2("Key (mob under the mouse, else target): ", "Tecla (mob sob o mouse, senão o alvo): ")) }
    end)
    SetIconFile(b, CLEAR_ICON)
    At(b, row, 9, true)

    -- the mark keys
    for _, k in ipairs(TARGET_KEYS) do KeyButton(k.name, TM .. UNIT .. "!" .. k.icon) end
    KeyButton(KEY_CLEAR, TM .. UNIT .. "0")

    -- row 2: ground markers, in the same order as the marks above
    if hasWorld then
        row = row + 1
        RowLabel(row, "Ground", "Chão")
        local clearAll = CWM .. " " .. allWord
        local col = 0
        for i = 1, 8 do
            local w = ICON_TO_WORLD[i]
            if w <= numWorld then
                col = col + 1
                local n = WORLD_NAME[i]
                local wb = BarButton(bar, WM .. " " .. w, CWM .. " " .. w, function()
                    local t = { L2("Ground marker: ", "Marca no chão: ") .. L2(n[1], n[2]),
                        { L2("Click, then click the ground to place it. Right-click removes this one.",
                            "Clique e depois clique no chão para colocar. Clique direito tira esta.") },
                        WorldNote() }
                    if w <= 4 then
                        t[#t + 1] = KeyLine(BindingOf(KEY_WORLD .. w), L2("Key (placed at the cursor): ", "Tecla (coloca no cursor): "))
                    end
                    return t
                end)
                SetIconFile(wb, RAID_ICON .. i)
                At(wb, row, col)
            end
        end
        local cb = BarButton(bar, clearAll, nil, function()
            return { L2("Clear all ground markers", "Limpar todas as marcas no chão"),
                WorldNote(),
                KeyLine(BindingOf(KEY_WORLD_CLEAR)) }
        end)
        SetIconFile(cb, CLEAR_ICON)
        At(cb, row, 9, true)

        for w = 1, math.min(4, numWorld) do KeyButton(KEY_WORLD .. w, WM .. " [@cursor] " .. w) end
        KeyButton(KEY_WORLD_CLEAR, clearAll)
    end

    -- row 3: pings on your target
    if hasPing then
        row = row + 1
        RowLabel(row, "Ping", "Ping")
        local atlasFor = {}
        if C_Ping.GetDefaultPingOptions then
            local ok, list = pcall(C_Ping.GetDefaultPingOptions)
            if ok and type(list) == "table" then
                for _, d in ipairs(list) do
                    if type(d) == "table" and d.type ~= nil and d.uiTextureKitID then
                        atlasFor[d.type] = "Ping_Wheel_Icon_" .. tostring(d.uiTextureKitID)
                    end
                end
            end
        end
        local kinds = Enum and Enum.PingSubjectType
        for i, p in ipairs(PINGS) do
            local pb = BarButton(bar, PING .. BAR_UNIT .. p.arg, nil, function()
                return { L2("Ping: ", "Ping: ") .. L2(p.en, p.pt),
                    { L2(p.tip[1], p.tip[2]) },
                    { L2("Needs a target; with none, nothing is sent. For a ping on the ground, use the game's own Ping keys (Key Bindings > Ping System).",
                        "Precisa de um alvo; sem alvo nada é enviado. Para um ping no chão, use as teclas de Ping do próprio jogo (Teclas de atalho > Sistema de Ping)."),
                        Colour("BEIGE_DIM", { 0.6, 0.56, 0.47 }) } }
            end)
            local atlas = kinds and kinds[p.key] ~= nil and atlasFor[kinds[p.key]]
            local hasAtlas = atlas and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas)
            if hasAtlas then
                pb.icon:SetAtlas(atlas)
            else
                SetIconFile(pb, p.file, p.file:find("\\Icons\\", 1, true) ~= nil)
            end
            At(pb, row, i)
        end
    end

    -- the show / hide key: a secure click, so it works in combat. A bound key
    -- sends a press and then a release; it toggles on the press, or on the
    -- release when no press came first (a client that only sends releases).
    -- Made once; each build points it at the new bar.
    if not toggleBtn then
        toggleBtn = CreateFrame("Button", KEY_TOGGLE, UIParent, "SecureHandlerClickTemplate")
        toggleBtn:RegisterForClicks("AnyUp", "AnyDown")
        toggleBtn:SetAttribute("_onclick", [[
            local act
            if down then
                pressSeen = true
                act = true
            elseif pressSeen then
                pressSeen = nil
            else
                act = true
            end
            local b = self:GetFrameRef("bar")
            if act and b then
                if b:IsShown() then b:Hide() else b:Show() end
            end
        ]])
    end
    toggleBtn:SetFrameRef("bar", bar)

    -- remember shown / hidden (IsShown: hiding the whole UI does not count)
    bar:HookScript("OnShow", function()
        Settings().shown = true
        RefreshTexts()
        if ringBuilt then WheelHint() end
    end)
    bar:HookScript("OnHide", function(self)
        Settings().shown = self:IsShown() and true or false
        local owner = GameTooltip:GetOwner()
        if owner and (owner == skin or (owner.GetParent and owner:GetParent() == bar)) then HideTip() end
    end)

    if TRM.SetLanguage and hooksecurefunc then
        hooksecurefunc(TRM, "SetLanguage", RefreshTexts)
    end

    Place()
    RefreshTexts()
    built = true
    if m.shown then bar:Show() end
end

-------------------------------------------------------------------------------
-- The mark ring (see the top of the file for why it is built this way)
-------------------------------------------------------------------------------
local R, ICON, ICON_BIG, HIT, DEAD = 55, 30, 40, 34, 16
local RING_SIZE = 2 * (R + 29)                     -- the circle and a little air
local DISC = "Interface\\CharacterFrame\\TempPortraitAlphaMask"   -- a white disc, tinted
local SLOT_ICON = { 8, 7, 5, 6, 1, 2, 3, 4 }       -- clockwise from the top: Skull, Cross, Moon, Square, then the rest
local PING_SLOT = { 1, 3, 5, 7 }                   -- PINGS order: attack top, warning right, on my way bottom, assist left
local DCLICK_TIME, PRESS_TIME = 0.35, 0.3
local DARK = { 0.035, 0.034, 0.04 }

local ringItems, itemByKey, ringTabs = {}, {}, {}
local hub, wheelKey, groundKey, ringText, ringUnitText
local combatHinted
local dc = {}         -- double-click state

-- slot 1 at the top, clockwise; 0 is the centre
local function SlotXY(slot)
    if slot == 0 then return 0, 0 end
    local a = math.rad(90 - (slot - 1) * 45)
    return R * math.cos(a), R * math.sin(a)
end

local function PingAvailable()
    local has = type(C_Ping) == "table" and type(SLASH_PING1) == "string"
    if has and C_Ping.IsPingSystemEnabled then
        local ok, on = pcall(C_Ping.IsPingSystemEnabled)
        if ok and on == false then has = false end
    end
    return has
end

-- the game's own ping picture, when the client has it
local function PingAtlas(p)
    local kinds = Enum and Enum.PingSubjectType
    if not (kinds and kinds[p.key] ~= nil and C_Ping.GetDefaultPingOptions) then return end
    local ok, list = pcall(C_Ping.GetDefaultPingOptions)
    if not ok or type(list) ~= "table" then return end
    for _, d in ipairs(list) do
        if type(d) == "table" and d.type == kinds[p.key] and d.uiTextureKitID then
            local atlas = "Ping_Wheel_Icon_" .. tostring(d.uiTextureKitID)
            if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas) then return atlas end
        end
    end
end

-- "mouseover" changes as soon as the mouse moves onto the ring, so the ring
-- keeps a token that stays on the same unit. Out of combat only (UnitIsUnit
-- may answer with a hidden value in combat: then it simply does not match).
local function IsMouseover(u)
    return UnitIsUnit(u, "mouseover") == true
end

local function Same(u)
    if not UnitExists(u) then return false end
    local ok, same = pcall(IsMouseover, u)
    return ok and same
end

local STABLE = { "target", "focus", "player", "pet", "pettarget" }
local function StableUnit()
    if not UnitExists("mouseover") then
        return UnitExists("target") and "target" or nil
    end
    for _, u in ipairs(STABLE) do if Same(u) then return u end end
    for i = 1, 40 do
        local u = "nameplate" .. i
        if Same(u) then return u end
    end
    for i = 1, 4 do
        if Same("party" .. i) then return "party" .. i end
        if Same("party" .. i .. "target") then return "party" .. i .. "target" end
    end
    for i = 1, 40 do
        if Same("raid" .. i) then return "raid" .. i end
        if Same("raid" .. i .. "target") then return "raid" .. i .. "target" end
    end
    return UnitExists("target") and "target" or nil
end

-- Restricted snippets. The ring keeps its state in attributes:
--   trcunit  the unit the marks and pings go to ("none": nothing)
--   trcmode  "mark", "ground" or "ping"
--   trchow   "click" (stays open, closes after a pick) or "hold" (a held key)
-- _open (ring): unit, mode, how
local RING_OPEN = [[
    local unit, mode, how = ...
    unit = unit or "none"
    if mode == "ground" and not self:GetFrameRef("g9") then mode = "mark" end
    if mode == "ping" and not self:GetFrameRef("p1") then mode = "mark" end
    self:SetAttribute("trcunit", unit)
    self:SetAttribute("trchow", how)
    for i = 1, 9 do
        local b = self:GetFrameRef("m" .. i)
        if b then b:SetAttribute("unit", unit) end
    end
    local cmd = self:GetAttribute("pingcmd")
    for i = 1, 4 do
        local b = self:GetFrameRef("p" .. i)
        if b then b:SetAttribute("macrotext", cmd .. " [@" .. unit .. ",exists] " .. b:GetAttribute("pingarg")) end
    end
    self:ClearAllPoints()
    self:SetPoint("CENTER", "$cursor")
    self:Show()
    self:RunAttribute("_mode", mode)
    if how == "hold" then
        self:UnregisterAutoHide()
    else
        self:RegisterAutoHide(1.5)
        for i = 1, 3 do
            local t = self:GetFrameRef("tab" .. i)
            if t then self:AddToAutoHide(t) end
        end
    end
]]

-- _mode (ring): show the buttons of one mode
local RING_MODE = [[
    local mode = ...
    self:SetAttribute("trcmode", mode)
    for i = 1, 9 do
        local m, g = self:GetFrameRef("m" .. i), self:GetFrameRef("g" .. i)
        if m then if mode == "mark" then m:Show() else m:Hide() end end
        if g then if mode == "ground" then g:Show() else g:Hide() end end
    end
    for i = 1, 4 do
        local p = self:GetFrameRef("p" .. i)
        if p then if mode == "ping" then p:Show() else p:Hide() end end
    end
]]

-- _pick (ring): the button in the mouse's direction from the centre, by
-- angle; nothing inside the dead zone. A big invisible "zone" frame gives the
-- mouse position (GetMousePosition answers only inside the frame).
local RING_PICK = [[
    local mode = self:GetAttribute("trcmode")
    local zone = self:GetFrameRef("zone")
    local x, y = zone:GetMousePosition()
    if not x then return end
    local dx, dy = (x - 0.5) * zone:GetWidth(), (y - 0.5) * zone:GetHeight()
    if dx * dx + dy * dy < ]] .. (DEAD * DEAD) .. [[ then return end
    local t = math.deg(math.atan2(dx, dy))
    if t < 0 then t = t + 360 end
    local key
    if mode == "ping" then
        key = "p" .. (floor((t + 45) / 90) % 4 + 1)
    elseif mode == "ground" then
        key = "g" .. (floor((t + 22.5) / 45) % 8 + 1)
    else
        key = "m" .. (floor((t + 22.5) / 45) % 8 + 1)
    end
    local b = self:GetFrameRef(key)
    if b and b:IsShown() then return key end
]]

-- a ring button (header: the ring): left click acts and closes the ring;
-- any other button only closes it; no unit -> nothing happens
local PICK_PRE = [[
    if button ~= "LeftButton" then
        control:Hide()
        return false
    end
    if self:GetAttribute("trcneedsunit") and not UnitExists(control:GetAttribute("trcunit") or "none") then
        control:Hide()
        return false
    end
    return nil, "picked"
]]
local PICK_POST = [[ control:Hide() ]]

-- the held key (header: hub). Press: open the ring at the cursor on the unit
-- found out of combat (trcpre), else your target. Release: copy the picked
-- button's action onto this button, which then runs it (on the release).
local HOLD_PRE = [[
    local r = control:GetFrameRef("ring")
    if not r then return false end
    if down then
        self:SetAttribute("type", nil)
        local u = r:GetAttribute("trcpre")
        r:SetAttribute("trcpre", nil)
        if not u then u = SecureCmdOptionParse("[@target,exists] target; none") end
        r:RunAttribute("_open", u, IsControlKeyDown() and "ping" or "mark", "hold")
        return false
    end
    if not r:IsShown() then return false end
    local key = r:RunAttribute("_pick")
    local b = key and r:GetFrameRef(key)
    if not b or (b:GetAttribute("trcneedsunit") and not UnitExists(r:GetAttribute("trcunit") or "none")) then
        r:Hide()
        return false
    end
    self:SetAttribute("type", b:GetAttribute("type"))
    self:SetAttribute("unit", b:GetAttribute("unit"))
    self:SetAttribute("action", b:GetAttribute("action"))
    self:SetAttribute("marker", b:GetAttribute("marker"))
    self:SetAttribute("macrotext", b:GetAttribute("macrotext"))
    return nil, "picked"
]]
local HOLD_POST = [[
    local r = control:GetFrameRef("ring")
    if r then r:Hide() end
]]

-- the ground ring key: a press opens it (or closes it when it is open)
local GROUND_CLICK = [[
    local act
    if down then
        pressSeen = true
        act = true
    elseif pressSeen then
        pressSeen = nil
    else
        act = true
    end
    local r = self:GetFrameRef("ring")
    if not (act and r) then return end
    if r:IsShown() and r:GetAttribute("trcmode") == "ground" then
        r:Hide()
    else
        r:RunAttribute("_open", SecureCmdOptionParse("[@target,exists] target; none"), "ground", "click")
    end
]]

-- the item the mouse points at: by direction for a held key, else hovered
local function RingHot(fx)
    local mode = ring:GetAttribute("trcmode")
    if ring:GetAttribute("trchow") == "hold" then
        local cx, cy = fx:GetCenter()
        if not cx then return end
        local s = fx:GetEffectiveScale()
        local x, y = GetCursorPosition()
        local dx, dy = x / s - cx, y / s - cy
        if dx * dx + dy * dy < DEAD * DEAD or math.abs(dx) > 450 or math.abs(dy) > 450 then return end
        local t = math.deg(math.atan2(dx, dy))
        if t < 0 then t = t + 360 end
        local key
        if mode == "ping" then
            key = "p" .. (math.floor((t + 45) / 90) % 4 + 1)
        else
            key = (mode == "ground" and "g" or "m") .. (math.floor((t + 22.5) / 45) % 8 + 1)
        end
        local it = itemByKey[key]
        if it and it.btn:IsShown() then return it end
        return
    end
    for _, it in ipairs(ringItems) do
        if it.btn:IsShown() and it.btn:IsMouseOver() then return it end
    end
end

local function RingTexts(hot)
    local mode = ring:GetAttribute("trcmode")
    local gold = Colour("GOLD", { 0.93, 0.80, 0.52 })
    local dim = Colour("BEIGE_DIM", { 0.6, 0.56, 0.47 })
    if hot then
        ringText:SetText(hot.name())
        ringText:SetTextColor(gold[1], gold[2], gold[3])
    else
        ringText:SetText((mode == "ground" and L2("Ground markers", "Marcas no chão"))
            or (mode == "ping" and L2("Ping", "Ping")) or L2("Mark", "Marcar"))
        ringText:SetTextColor(dim[1], dim[2], dim[3])
    end
    for _, t in ipairs(ringTabs) do
        t.fs:SetText(L2(t.en, t.pt))
        if t.mode == mode then
            t.fs:SetTextColor(gold[1], gold[2], gold[3])
            t.bg:SetVertexColor(0.16, 0.13, 0.08, 0.92)
            t.line:SetVertexColor(gold[1], gold[2], gold[3], 0.9)
        else
            t.fs:SetTextColor(dim[1], dim[2], dim[3])
            t.bg:SetVertexColor(DARK[1], DARK[2], DARK[3], t.btn:IsMouseOver() and 0.95 or 0.75)
            t.line:SetVertexColor(gold[1], gold[2], gold[3], 0)
        end
    end
    -- the second line: who gets it, or why nothing will happen
    local text, c
    if mode == "ground" then
        if not (IsInGroup and IsInGroup()) then
            text, c = L2("Needs a group", "Precisa de grupo"), AMBER
        elseif InRaid() and not Leading() then
            text, c = L2("Raid: needs leader or assist", "Raide: precisa de líder ou assistente"), AMBER
        else
            text, c = L2("Pick one, then click the ground", "Escolha uma e clique no chão"), dim
        end
    else
        local u = ring:GetAttribute("trcunit")
        if not (u and u ~= "none" and UnitExists(u)) then
            text, c = L2("No target", "Sem alvo"), AMBER
        elseif mode == "mark" and InRaid() and not Leading() then
            text, c = L2("Raid: needs leader or assist", "Raide: precisa de líder ou assistente"), AMBER
        else
            -- the name may be a hidden value in combat: a font string can show it, Lua must not touch it
            local w = Colour("TEXT", { 0.93, 0.91, 0.86 })
            ringUnitText:SetTextColor(w[1], w[2], w[3])
            local ok, name = pcall(UnitName, u)
            -- issecretvalue first: a secret is never compared, only handed to SetText
            local has = ok and ((issecretvalue and issecretvalue(name)) or name ~= nil)
            if not (has and pcall(ringUnitText.SetText, ringUnitText, name)) then
                ringUnitText:SetText("")
            end
            return
        end
    end
    ringUnitText:SetTextColor(c[1], c[2], c[3])
    ringUnitText:SetText(text)
end

-- the insecure layer: fade in, the pointed icon grows (a bigger copy fades
-- in) and glows, its name shows under the ring. Only alpha and text change.
local function RingUpdate(self, elapsed)
    if not ring then return end
    local now = GetTime()
    local a = (now - (self.t0 or 0)) / 0.12
    if a < 1 then self:SetAlpha(a) elseif self:GetAlpha() < 1 then self:SetAlpha(1) end
    local hot = RingHot(self)
    local step = math.min(1, elapsed * 16)
    for _, it in ipairs(ringItems) do
        local on = it.btn:IsShown()
        if on ~= it.on then
            it.on = on
            it.icon:SetShown(on)
            it.big:SetShown(on)
            it.glow:SetShown(on)
            it.k = 0
            it.icon:SetAlpha(1)
            it.big:SetAlpha(0)
            it.glow:SetAlpha(0)
        end
        if on then
            local goal = (it == hot) and 1 or 0
            if it.k ~= goal then
                it.k = it.k + (goal - it.k) * step
                if math.abs(goal - it.k) < 0.03 then it.k = goal end
                it.icon:SetAlpha(1 - it.k)
                it.big:SetAlpha(it.k)
                it.glow:SetAlpha(0.45 * it.k)
            end
        end
    end
    if hot ~= self.hot or now >= (self.textAt or 0) then
        self.hot = hot
        self.textAt = now + 0.25
        RingTexts(hot)
    end
end

-- the keys and the header that wraps the held key: made once, pointed at
-- the current ring on every build
local function EnsureKeys()
    if not hub then
        hub = CreateFrame("Frame", nil, UIParent, "SecureHandlerBaseTemplate")
    end
    if not wheelKey then
        wheelKey = CreateFrame("Button", KEY_WHEEL, UIParent, "SecureActionButtonTemplate")
        wheelKey:RegisterForClicks("AnyDown", "AnyUp")
        wheelKey:SetAttribute("useOnKeyDown", false)     -- the action runs on the release
        hub:WrapScript(wheelKey, "OnClick", HOLD_PRE, HOLD_POST)
        -- out of combat, the mob under the mouse is found before the press reaches the ring
        wheelKey:HookScript("PreClick", function(_, _, down)
            if down and ring and not InCombatLockdown() then
                ring:SetAttribute("trcpre", StableUnit() or "none")
            end
        end)
    end
    if not groundKey then
        groundKey = CreateFrame("Button", KEY_GROUND_WHEEL, UIParent, "SecureHandlerClickTemplate")
        groundKey:RegisterForClicks("AnyUp", "AnyDown")
        groundKey:SetAttribute("_onclick", GROUND_CLICK)
    end
    hub:SetFrameRef("ring", ring)
    groundKey:SetFrameRef("ring", ring)
end

local function BuildRing()
    if ring or InCombatLockdown() then return end
    local Skin = TRM.Skin
    local gold = Colour("GOLD", { 0.93, 0.80, 0.52 })
    local hasWorld = type(PlaceRaidMarker) == "function" and type(ClearRaidMarker) == "function"
    local numWorld = math.min(8, tonumber(NUM_WORLD_RAID_MARKERS) or 8)
    local hasPing = PingAvailable()
    wipe(ringItems)
    wipe(itemByKey)
    wipe(ringTabs)

    ring = CreateFrame("Frame", nil, UIParent, "SecureHandlerShowHideTemplate")
    ring:Hide()
    ring:SetSize(RING_SIZE, RING_SIZE)
    ring:SetFrameStrata("DIALOG")
    ring:SetClampedToScreen(true)
    ring:SetPoint("CENTER")
    ring:SetAttribute("pingcmd", Cmd("SLASH_PING1", "/ping"))
    ring:SetAttribute("trcmode", "mark")
    ring:SetAttribute("trcunit", "none")
    ring:SetAttribute("_open", RING_OPEN)
    ring:SetAttribute("_mode", RING_MODE)
    ring:SetAttribute("_pick", RING_PICK)
    -- Esc closes it while it is open
    ring:SetAttribute("_onshow", [[ self:SetBindingClick(true, "ESCAPE", "]] .. RING_CLOSE .. [[", "LeftButton") ]])
    ring:SetAttribute("_onhide", [[ self:ClearBindings() self:UnregisterAutoHide() ]])

    -- the empty part of the ring: a click there (or Esc) closes it
    local close = CreateFrame("Button", RING_CLOSE, ring, "SecureHandlerClickTemplate")
    close:SetAllPoints()
    close:RegisterForClicks("AnyUp")
    close:SetFrameRef("ring", ring)
    close:SetAttribute("_onclick", [[ self:GetFrameRef("ring"):Hide() ]])

    local zone = CreateFrame("Frame", nil, ring, "SecureFrameTemplate")
    zone:SetSize(900, 900)
    zone:SetPoint("CENTER")
    ring:SetFrameRef("zone", zone)

    -- the look: an insecure layer over invisible secure buttons
    local fx = CreateFrame("Frame", nil, ring)
    fx:SetAllPoints()
    fx:SetFrameLevel(ring:GetFrameLevel() + 8)
    local function Disc(size, c, alpha, sub)
        local t = fx:CreateTexture(nil, "BACKGROUND", nil, sub)
        t:SetTexture(DISC)
        t:SetSize(size, size)
        t:SetPoint("CENTER")
        t:SetVertexColor(c[1], c[2], c[3], alpha)
        return t
    end
    local outer = 2 * (R + 23)
    Disc(outer + 2, gold, 0.8, 0)             -- a thin gold ring ...
    Disc(outer - 1, DARK, 0.9, 1)             -- ... around a soft dark circle
    Disc(ICON + 12, gold, 0.35, 2)            -- a small hub in the centre
    Disc(ICON + 10, DARK, 0.95, 3)

    local function Item(key, btn, x, y, nameFn, setTex, size)
        size = size or ICON
        local big = size + (ICON_BIG - ICON)
        local it = { key = key, btn = btn, name = nameFn, k = 0 }
        it.glow = fx:CreateTexture(nil, "ARTWORK", nil, 0)
        it.glow:SetTexture(DISC)
        it.glow:SetBlendMode("ADD")
        it.glow:SetVertexColor(gold[1], gold[2], gold[3], 1)
        it.glow:SetSize(big + 14, big + 14)
        it.glow:SetPoint("CENTER", fx, "CENTER", x, y)
        it.icon = fx:CreateTexture(nil, "ARTWORK", nil, 2)
        it.icon:SetSize(size, size)
        it.icon:SetPoint("CENTER", fx, "CENTER", x, y)
        it.big = fx:CreateTexture(nil, "ARTWORK", nil, 3)
        it.big:SetSize(big, big)
        it.big:SetPoint("CENTER", fx, "CENTER", x, y)
        setTex(it.icon)
        setTex(it.big)
        it.glow:Hide()
        it.icon:Hide()
        it.big:Hide()
        ringItems[#ringItems + 1] = it
        itemByKey[key] = it
    end

    local function RingButton(key, slot, size)
        local b = CreateFrame("Button", nil, ring, "SecureActionButtonTemplate")
        local x, y = SlotXY(slot)
        b:SetSize(size, size)
        b:SetPoint("CENTER", ring, "CENTER", x, y)
        b:SetFrameLevel(ring:GetFrameLevel() + 4)
        b:RegisterForClicks("AnyUp")
        b:SetAttribute("useOnKeyDown", false)    -- act on the release, whatever the key-down option says
        b:Hide()
        ring:SetFrameRef(key, b)
        ring:WrapScript(b, "OnClick", PICK_PRE, PICK_POST)
        return b, x, y
    end

    local function RaidTex(i) return function(t) t:SetTexture(RAID_ICON .. i) end end
    local function ClearTex(t) t:SetTexture(CLEAR_ICON) end

    -- mobs: "raidtarget"/"set" never toggles a mark off (SecureTemplates.lua)
    for slot = 1, 8 do
        local i = SLOT_ICON[slot]
        local n = ICON_NAME[i]
        local b, x, y = RingButton("m" .. slot, slot, HIT)
        b:SetAttribute("type", "raidtarget")
        b:SetAttribute("action", "set")
        b:SetAttribute("marker", i)
        b:SetAttribute("trcneedsunit", true)
        Item("m" .. slot, b, x, y, function() return L2(n[1], n[2]) end, RaidTex(i))
    end
    local mc = RingButton("m9", 0, ICON)
    mc:SetAttribute("type", "raidtarget")
    mc:SetAttribute("action", "clear")
    mc:SetAttribute("trcneedsunit", true)
    Item("m9", mc, 0, 0, function() return L2("Clear the mark", "Tirar a marca") end, ClearTex, ICON - 6)

    -- ground: "worldmarker"/"set" = PlaceRaidMarker(N): the game shows the
    -- placement circle, then you click the ground; the centre clears them all
    if hasWorld then
        for slot = 1, 8 do
            local i = SLOT_ICON[slot]
            local w = ICON_TO_WORLD[i]
            if w <= numWorld then
                local n = WORLD_NAME[i]
                local b, x, y = RingButton("g" .. slot, slot, HIT)
                b:SetAttribute("type", "worldmarker")
                b:SetAttribute("action", "set")
                b:SetAttribute("marker", w)
                Item("g" .. slot, b, x, y, function() return L2("Ground: ", "Chão: ") .. L2(n[1], n[2]) end, RaidTex(i))
            end
        end
        local gc = RingButton("g9", 0, ICON)
        gc:SetAttribute("type", "worldmarker")
        gc:SetAttribute("action", "clear")      -- no marker: ClearRaidMarker(nil) clears all
        Item("g9", gc, 0, 0, function() return L2("Clear all ground markers", "Limpar todas as marcas no chão") end, ClearTex, ICON - 6)
    end

    -- pings on the ring's unit: "/ping [@unit,exists] N" (C_Ping.SendMacroPing is protected)
    if hasPing then
        for idx, p in ipairs(PINGS) do
            local b, x, y = RingButton("p" .. idx, PING_SLOT[idx], HIT)
            b:SetAttribute("type", "macro")
            b:SetAttribute("pingarg", p.arg)
            b:SetAttribute("trcneedsunit", true)
            local atlas = PingAtlas(p)
            Item("p" .. idx, b, x, y, function() return L2("Ping: ", "Ping: ") .. L2(p.en, p.pt) end, function(t)
                if atlas then
                    t:SetAtlas(atlas)
                else
                    t:SetTexture(p.file)
                    if p.file:find("\\Icons\\", 1, true) then t:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
                end
            end)
        end
    end

    -- the names under the ring
    if Skin and Skin.Text then
        ringText = Skin.Text(fx, "GameFontNormal", 12, "CENTER")
    else
        ringText = fx:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        ringText:SetJustifyH("CENTER")
    end
    ringText:SetWidth(240)
    ringText:SetPoint("TOP", fx, "CENTER", 0, -(R + 27))
    -- plain font string: a unit name may be a hidden value, which Skin.Text's
    -- translation would try to read
    ringUnitText = fx:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ringUnitText:SetJustifyH("CENTER")
    ringUnitText:SetWidth(240)
    ringUnitText:SetPoint("TOP", ringText, "BOTTOM", 0, -2)

    -- the tabs above the ring: Mobs / Ground / Ping
    local modes = { { mode = "mark", en = "Mobs", pt = "Mobs" } }
    if hasWorld then modes[#modes + 1] = { mode = "ground", en = "Ground", pt = "Chão" } end
    if hasPing then modes[#modes + 1] = { mode = "ping", en = "Ping", pt = "Ping" } end
    if #modes > 1 then
        local TAB_W, TAB_H = 50, 16
        for i, d in ipairs(modes) do
            local x = (i - (#modes + 1) / 2) * (TAB_W + 4)
            local tb = CreateFrame("Button", nil, ring, "SecureHandlerClickTemplate")
            tb:SetSize(TAB_W, TAB_H)
            tb:SetPoint("BOTTOM", ring, "CENTER", x, R + 27)
            tb:SetFrameLevel(ring:GetFrameLevel() + 4)
            tb:RegisterForClicks("AnyUp")
            tb:SetFrameRef("ring", ring)
            tb:SetAttribute("trcmode", d.mode)
            tb:SetAttribute("_onclick", [[ self:GetFrameRef("ring"):RunAttribute("_mode", self:GetAttribute("trcmode")) ]])
            ring:SetFrameRef("tab" .. i, tb)
            local t = { btn = tb, mode = d.mode, en = d.en, pt = d.pt }
            t.bg = fx:CreateTexture(nil, "BORDER", nil, 0)
            t.bg:SetTexture(FLAT)
            t.bg:SetSize(TAB_W, TAB_H)
            t.bg:SetPoint("BOTTOM", fx, "CENTER", x, R + 27)
            t.line = fx:CreateTexture(nil, "BORDER", nil, 1)
            t.line:SetTexture(FLAT)
            t.line:SetSize(TAB_W - 10, 1)
            t.line:SetPoint("BOTTOM", t.bg, "BOTTOM", 0, 1)
            if Skin and Skin.Text then
                t.fs = Skin.Text(fx, "GameFontNormalSmall", 10, "CENTER")
            else
                t.fs = fx:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            end
            t.fs:SetPoint("CENTER", t.bg, "CENTER", 0, 1)
            ringTabs[#ringTabs + 1] = t
        end
    end

    fx:SetScript("OnShow", function(self)
        self.t0 = GetTime()
        self.hot = false
        self.textAt = 0
        self:SetAlpha(0)
    end)
    fx:SetScript("OnUpdate", RingUpdate)
    fx:SetScript("OnHide", function() dc.guardUntil = nil end)

    EnsureKeys()
    ringBuilt = true
end

-- out of combat: open the ring at the cursor (insecure code may show a
-- protected frame only out of combat)
local function OpenRing(mode)
    if not ringBuilt or InCombatLockdown() then return false end
    ring:SetAttribute("trcopen-unit", StableUnit() or "none")
    ring:SetAttribute("trcopen-mode", mode or "mark")
    ring:Execute([[ self:RunAttribute("_open", self:GetAttribute("trcopen-unit"), self:GetAttribute("trcopen-mode"), "click") ]])
    -- the ring opens with the cursor on its centre: for a moment the centre
    -- ("clear") is not clickable, so a third click of a quick triple-click
    -- cannot clear the mark (it lands on the empty ring and closes it)
    local centre = itemByKey.m9 and itemByKey.m9.btn
    if centre and centre:IsShown() and C_Timer and C_Timer.After then
        centre:Hide()
        local stamp = GetTime() + 0.4
        dc.guardUntil = stamp
        C_Timer.After(0.4, function()
            if dc.guardUntil == stamp and not InCombatLockdown() and ring:IsShown()
                and ring:GetAttribute("trcmode") == "mark" then
                centre:Show()
            end
        end)
    end
    return true
end

-------------------------------------------------------------------------------
-- Double-click a mob (GLOBAL_MOUSE_DOWN / UP: only watched, a click is never
-- taken away from the game). Two short left clicks on the same unit within
-- DCLICK_TIME open the ring; Ctrl held = the ping ring.
-------------------------------------------------------------------------------
local function MouseoverGUID()
    local ok, g = pcall(UnitGUID, "mouseover")
    if not ok or (issecretvalue and issecretvalue(g)) or g == nil then return nil end
    return g
end

local function RingUnderMouse()
    if ring:IsMouseOver() then return true end
    for _, t in ipairs(ringTabs) do
        if t.btn:IsMouseOver() then return true end
    end
    return false
end

local function OnMouseDown(button)
    -- a click outside closes it (in combat: Esc, a click on the ring, or moving away)
    if ring:IsShown() and not InCombatLockdown() and not RingUnderMouse() then ring:Hide() end
    if button == "LeftButton" then dc.downT = GetTime() end
end

local function OnMouseUp(button)
    if button ~= "LeftButton" or not Settings().dclick then return end
    local now = GetTime()
    local short = dc.downT and now - dc.downT < PRESS_TIME
    dc.downT = nil
    if not short or ring:IsShown() or not UnitExists("mouseover")
        or (SpellIsTargeting and SpellIsTargeting()) or (GetCursorInfo and GetCursorInfo()) then
        dc.t = nil
        return
    end
    local x, y = GetCursorPosition()
    local g = MouseoverGUID()
    if dc.t and now - dc.t <= DCLICK_TIME and math.abs(x - dc.x) + math.abs(y - dc.y) < 16 and g == dc.g then
        dc.t = nil
        if InCombatLockdown() then
            if not combatHinted then
                combatHinted = true
                Say('In combat Blizzard lets only a key open the mark ring: hold "Marker wheel (hold)" (Key Bindings > Troll Warrior Companion).',
                    'Em combate a Blizzard só deixa uma tecla abrir o anel de marcas: segure "Roda de marcas (segure)" (Teclas de atalho > Troll Warrior Companion).')
            end
            return
        end
        OpenRing(IsControlKeyDown() and "ping" or "mark")
    else
        dc.t, dc.x, dc.y, dc.g = now, x, y, g
    end
end

-------------------------------------------------------------------------------
-- Build both (out of combat). A half-built piece is dropped, so the next
-- try builds it again; the named key buttons are made once and re-pointed.
-------------------------------------------------------------------------------
local function TryBuild()
    if bar and ring then return end
    if InCombatLockdown() then
        pendingBuild = true
        return
    end
    pendingBuild = nil
    if not bar then
        if TRM.Safe then TRM:Safe("marker bar", Build) else Build() end
        if bar and not built then
            bar:Hide()
            bar = nil
            if toggleBtn then toggleBtn:SetAttribute("frameref-bar", nil) end
        end
    end
    if not ring then
        if TRM.Safe then TRM:Safe("marker ring", BuildRing) else BuildRing() end
        if ring and not ringBuilt then
            ring:Hide()
            ring = nil
            if hub then hub:SetAttribute("frameref-ring", nil) end
            if groundKey then groundKey:SetAttribute("frameref-ring", nil) end
        end
    end
    if ringBuilt and ev then
        ev:RegisterEvent("GLOBAL_MOUSE_DOWN")
        ev:RegisterEvent("GLOBAL_MOUSE_UP")
    end
end

local function IsWarrior()
    local _, class = UnitClass("player")
    return class == "WARRIOR"
end

-------------------------------------------------------------------------------
-- API
-------------------------------------------------------------------------------
function Markers:Toggle()
    if not bar then
        if not IsWarrior() then
            Say("The marker bar is for Warriors: this character is idle.", "A barra de marcas é para Guerreiros: este personagem fica parado.")
            return
        end
        if InCombatLockdown() then
            pendingBuild = true
            Say("The marker bar is ready when combat ends.", "A barra de marcas fica pronta quando o combate acabar.")
            return
        end
        TryBuild()
        if not bar then
            Say("The marker bar could not be built (see the error above); /trc marks tries again.",
                "A barra de marcas não pôde ser montada (veja o erro acima); /trc marks tenta de novo.")
            return
        end
    end
    if InCombatLockdown() then
        Say("In combat the marker bar opens and closes with its key (Key Bindings > Troll Warrior Companion).",
            "Em combate a barra de marcas abre e fecha pela tecla (Teclas de atalho > Troll Warrior Companion).")
        return
    end
    if ringBuilt then WheelHint() end
    if bar:IsShown() then bar:Hide() else bar:Show() end
end

function Markers:IsShown()
    return bar and bar:IsShown() or false
end

-- out of combat: scale 0.5 .. 2
function Markers:SetScale(s)
    s = tonumber(s)
    if not (bar and s) or InCombatLockdown() then return end
    Settings().scale = math.max(0.5, math.min(2, s))
    Place()
end

-- out of combat: back to the default place and size
function Markers:Reset()
    if not bar or InCombatLockdown() then return end
    local m = Settings()
    m.point, m.x, m.y, m.scale = "CENTER", 0, -180, 1
    Place()
end

-- Opens the mark ring at the cursor ("down" or nil; "up" does nothing: an
-- insecure call may not mark, so the player clicks an icon). Out of combat
-- only; in combat the "Marker wheel (hold)" key does it.
function Markers:Wheel(keystate)
    if keystate == "up" then return false end
    if not ringBuilt then
        if not IsWarrior() then
            Say("The mark ring is for Warriors: this character is idle.", "O anel de marcas é para Guerreiros: este personagem fica parado.")
            return false
        end
        TryBuild()                     -- in combat: built when combat ends
        if not ringBuilt then
            if InCombatLockdown() then
                Say("The mark ring is ready when combat ends.", "O anel de marcas fica pronto quando o combate acabar.")
            else
                Say("The mark ring could not be built (see the error above); /trc marks ring tries again.",
                    "O anel de marcas não pôde ser montado (veja o erro acima); /trc marks ring tenta de novo.")
            end
            return false
        end
    end
    if InCombatLockdown() then
        Say('In combat the mark ring opens with its key: "Marker wheel (hold)" (Key Bindings > Troll Warrior Companion).',
            'Em combate o anel de marcas abre pela tecla: "Roda de marcas (segure)" (Teclas de atalho > Troll Warrior Companion).')
        return false
    end
    return OpenRing("mark")
end

-- mode: "mark", "ground" or "ping"; out of combat only
function Markers:OpenRing(mode)
    return OpenRing(mode)
end

-- double-click a mob to open the ring: on / off (nil = switch); saved
function Markers:DoubleClick(on)
    local m = Settings()
    if on == nil then on = not m.dclick end
    m.dclick = on and true or false
    if m.dclick then
        Say("Double-click a mob to open the mark ring: on.", "Duplo clique num mob para abrir o anel de marcas: ligado.")
    else
        Say("Double-click to mark: off (the mark wheel key still works).", "Duplo clique para marcar: desligado (a tecla da roda de marcas continua funcionando).")
    end
    return m.dclick
end

function Markers:IsDoubleClick()
    return Settings().dclick
end

-------------------------------------------------------------------------------
-- Events
-------------------------------------------------------------------------------
ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:RegisterEvent("PLAYER_REGEN_DISABLED")
ev:SetScript("OnEvent", function(_, event, arg1)
    if event == "GLOBAL_MOUSE_UP" then
        if ringBuilt then OnMouseUp(arg1) end
    elseif event == "GLOBAL_MOUSE_DOWN" then
        if ringBuilt then OnMouseDown(arg1) end
    elseif event == "PLAYER_LOGIN" then
        SetBindingLabels()
        if not IsWarrior() then return end      -- idle, like the rest of the add-on
        TryBuild()
    elseif event == "PLAYER_REGEN_ENABLED" then
        if pendingBuild then TryBuild() end
    elseif event == "PLAYER_REGEN_DISABLED" then
        -- fires just before the lockdown: the last moment to drop a drag
        StopMoving()
        dc.t = nil
    end
end)

TRM.loadedFiles = TRM.loadedFiles or {}
TRM.loadedFiles["Markers.lua"] = true
