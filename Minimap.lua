-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

-------------------------------------------------------------------------------
-- The round icon on the minimap's rim. Click: the regen window. Right-click:
-- the Companion. Hold and drag: it slides along the rim, and where it stops is
-- saved as an angle (degrees, 0 = east, counter-clockwise).
--
-- MinimapButtons.lua (the button bag) finds this button by its global name,
-- may re-parent it into its grid and takes its OnDragStart script away while
-- it holds it. So: keep the name, keep it a plain unprotected Button of normal
-- size, drag only through the drag scripts, place it only with anchors.
-------------------------------------------------------------------------------
local BUTTON_NAME = "TrollRegenCompanionMinimapButton"
local ICON = "Interface\\AddOns\\TrollRegenCompanion\\Art\\MinimapIcon"
local MINIMAP_ART = "Interface\\Minimap\\"

-- The button's look, bottom layer first, from the client's own minimap art:
-- a dark disc, our icon on it (kept as b.icon), the tracking ring over both.
-- x / y: offset of the top-left corner from the button's top-left corner.
local BUTTON_ART = {
    { layer = "BACKGROUND", file = MINIMAP_ART .. "UI-Minimap-Background", size = 20, x = 7, y = -5 },
    { layer = "ARTWORK", file = ICON, size = 22, x = 5, y = -4, field = "icon" },
    { layer = "OVERLAY", file = MINIMAP_ART .. "MiniMap-TrackingBorder", size = 53, x = 0, y = 0 },
}
local DEFAULT_ANGLE = 200       -- lower left, where few other icons sit
local OUTSIDE = 10              -- how far past the minimap's edge the centre rides
local GOLD = "|cffffd100"

local button                    -- made once by TRM:InitMinimap

local function SavedAngle()
    local a = TRM.db and TRM.db.minimapAngle
    if type(a) ~= "number" then return DEFAULT_ANGLE end
    return a
end

-- Centre the button on the circle around the minimap at the saved angle.
local function PutOnRim(b)
    local map = _G.Minimap
    if not map then return end
    local w = map:GetWidth()
    if type(w) ~= "number" or w <= 0 then w = 140 end
    local radius = w / 2 + OUTSIDE
    local theta = math.rad(SavedAngle())
    b:ClearAllPoints()
    b:SetPoint("CENTER", map, "CENTER", math.cos(theta) * radius, math.sin(theta) * radius)
end

-- While dragging (OnUpdate): the angle from the minimap's centre to the
-- cursor, saved at once, and the button follows on the rim.
local function TrackCursor(b)
    local map = _G.Minimap
    if not map then return end
    local mx, my = map:GetCenter()
    local scale = map:GetEffectiveScale()
    if not (mx and my and scale and scale > 0) then return end
    local cx, cy = GetCursorPosition()
    local deg = math.deg(math.atan2(cy / scale - my, cx / scale - mx)) % 360
    if TRM.db then TRM.db.minimapAngle = deg end
    PutOnRim(b)
end

local function DragBegin(b) b:SetScript("OnUpdate", TrackCursor) end
local function DragEnd(b) b:SetScript("OnUpdate", nil) end

local function Clicked(_, mouse)
    if mouse == "RightButton" then
        TRM:OpenBook()
    elseif TRM.ToggleHUD then
        TRM:ToggleHUD()
    end
end

-- one tooltip line: a gold action word, then what it does in white
local function HintLine(tip, action, effect)
    tip:AddLine(GOLD .. action .. "|r " .. effect, 1, 1, 1)
end

local function ShowTip(b)
    local tip = GameTooltip
    tip:SetOwner(b, "ANCHOR_LEFT")
    tip:AddLine("Troll Warrior Companion")
    local ok, now = pcall(TRM.Current, TRM)
    if ok and type(now) == "table" and type(now.combatHPS) == "number" and type(now.oocHPS) == "number" then
        tip:AddDoubleLine(L2("Fight regen", "Regen em luta"), string.format("%.1f hp/s", now.combatHPS), 1, 0.4, 0.35, 1, 1, 1)
        tip:AddDoubleLine(L2("Rest regen", "Regen em descanso"), string.format("%.1f hp/s", now.oocHPS), 0.25, 0.88, 0.54, 1, 1, 1)
    end
    tip:AddLine(" ")
    HintLine(tip, L2("Click:", "Clique:"), L2("open or close the regen window", "abre ou fecha a janela de regen"))
    HintLine(tip, L2("Right-click:", "Botão direito:"), L2("the Companion window (/trc)", "a janela do Companion (/trc)"))
    HintLine(tip, L2("Hold and drag:", "Segure e arraste:"), L2("slide it around the minimap", "desliza em volta do minimapa"))
    tip:Show()
end

local function HideTip() GameTooltip:Hide() end

function TRM:InitMinimap()
    local map = _G.Minimap
    if button or not map then return end
    local b = CreateFrame("Button", BUTTON_NAME, map)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:SetSize(31, 31)
    for _, piece in ipairs(BUTTON_ART) do
        local tex = b:CreateTexture(nil, piece.layer)
        tex:SetPoint("TOPLEFT", b, "TOPLEFT", piece.x, piece.y)
        tex:SetSize(piece.size, piece.size)
        tex:SetTexture(piece.file)
        if piece.field then b[piece.field] = tex end
    end
    b:SetHighlightTexture(MINIMAP_ART .. "UI-Minimap-ZoomButton-Highlight")

    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnClick", Clicked)
    b:SetScript("OnDragStart", DragBegin)
    b:SetScript("OnDragStop", DragEnd)
    b:SetScript("OnEnter", ShowTip)
    b:SetScript("OnLeave", HideTip)

    button = b
    PutOnRim(b)
    if TRM.db and TRM.db.minimapHidden then b:Hide() else b:Show() end
end

-- Options checkbox: silent.
function TRM:SetMinimapShown(on)
    if TRM.db then TRM.db.minimapHidden = not on end
    if button then
        if on then button:Show() else button:Hide() end
    end
end

-- /trm minimap: flip, and say so.
function TRM:ToggleMinimapButton()
    if not TRM.db then return end
    local hide = not TRM.db.minimapHidden
    TRM.db.minimapHidden = hide
    if button then
        if hide then button:Hide() else button:Show() end
    end
    if hide then
        self:Print(L2("Minimap icon off. Type /trm minimap to bring it back.", "Ícone do minimapa desligado. Digite /trm minimap para trazer de volta."))
    else
        self:Print(L2("Minimap icon on.", "Ícone do minimapa ligado."))
    end
end
