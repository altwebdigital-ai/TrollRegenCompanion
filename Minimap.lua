-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

-- Minimap button: left-click toggles the regen window, right-click opens the Companion,
-- drag to move it around the minimap edge.

local ICON = "Interface\\AddOns\\TrollRegenCompanion\\Art\\MinimapIcon"
local button

local function Radius()
    local w = Minimap and Minimap:GetWidth() or 140
    return w / 2 + 10
end

local function Place()
    if not button then
        return
    end
    local angle = math.rad(TRM.db.minimapAngle or 200)
    local r = Radius()
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * r, math.sin(angle) * r)
end

local function DragUpdate()
    local mx, my = Minimap:GetCenter()
    local scale = Minimap:GetEffectiveScale()
    local px, py = GetCursorPosition()
    px, py = px / scale, py / scale
    TRM.db.minimapAngle = math.deg(math.atan2(py - my, px - mx)) % 360
    Place()
end

local function Tooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("Troll Regen Companion")
    local ok, m = pcall(TRM.Current, TRM)
    if ok and m then
        GameTooltip:AddDoubleLine(L2("In combat", "Em combate"), string.format("%.1f hp/s", m.combatHPS), 1, 0.4, 0.35, 1, 1, 1)
        GameTooltip:AddDoubleLine(L2("Out of combat", "Fora de combate"), string.format("%.1f hp/s", m.oocHPS), 0.25, 0.88, 0.54, 1, 1, 1)
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L2("|cffffd100Left-click:|r show or hide the regen window", "|cffffd100Clique esquerdo:|r mostra ou esconde a janela de regeneração"), 1, 1, 1)
    GameTooltip:AddLine(L2("|cffffd100Right-click:|r open the Companion (/trc)", "|cffffd100Clique direito:|r abre o Companion (/trc)"), 1, 1, 1)
    GameTooltip:AddLine(L2("|cffffd100Drag:|r move this button", "|cffffd100Arrastar:|r move este botão"), 1, 1, 1)
    GameTooltip:Show()
end

function TRM:InitMinimap()
    if button or not Minimap then
        return
    end
    button = CreateFrame("Button", "TrollRegenCompanionMinimapButton", Minimap)
    button:SetSize(31, 31)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local bg = button:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetSize(20, 20)
    bg:SetPoint("TOPLEFT", 7, -5)

    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(ICON)
    icon:SetSize(22, 22)
    icon:SetPoint("TOPLEFT", 5, -4)
    button.icon = icon

    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")

    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    button:SetScript("OnClick", function(_, mouse)
        if mouse == "RightButton" then
            TRM:OpenBook("home")
        else
            TRM:ToggleHUD()
        end
    end)
    button:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", DragUpdate)
    end)
    button:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
    end)
    button:SetScript("OnEnter", Tooltip)
    button:SetScript("OnLeave", GameTooltip_Hide)

    Place()
    button:SetShown(not self.db.minimapHidden)
end

function TRM:SetMinimapShown(on)
    self.db.minimapHidden = not on
    if button then
        button:SetShown(on)
    end
end

function TRM:ToggleMinimapButton()
    self.db.minimapHidden = not self.db.minimapHidden
    if button then
        button:SetShown(not self.db.minimapHidden)
    end
    self:Print(self.db.minimapHidden and L2("minimap button hidden (/trm minimap to show).", "botão do minimapa escondido (/trm minimap para mostrar).")
        or L2("minimap button shown.", "botão do minimapa visível."))
end
