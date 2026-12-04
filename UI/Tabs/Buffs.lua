-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local Skin = TRM.Skin
local BK = TRM.BookUI

local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

-------------------------------------------------------------------------------
-- Buffs page
-------------------------------------------------------------------------------
local function BuildBuffs(page)
    -- (2.3.1) two lines: the numbers that matter (Spirit, HP5, what buffs add) big,
    -- the breakdown small under them (one long small line wrapped in PT)
    page.summary = Skin.Text(page, "GameFontHighlight")
    page.summary:SetPoint("TOPLEFT", 8, -4)
    page.summary:SetPoint("RIGHT", -120, 0)
    page.summary:SetWordWrap(false)
    page.detail = Skin.Text(page, "GameFontHighlightSmall")
    page.detail:SetPoint("TOPLEFT", 8, -22)
    page.detail:SetPoint("RIGHT", -120, 0)
    page.detail:SetWordWrap(false)
    page.detail:SetTextColor(Skin.BEIGE_DIM[1] + 0.12, Skin.BEIGE_DIM[2] + 0.12, Skin.BEIGE_DIM[3] + 0.1)
    Skin.HoverText(page.detail)
    page.toggle = Skin.Button(page, "Show optional", 108, 18, function()
        TRM.db.showOptional = not TRM.db.showOptional
        TRM:MarkBuffsDirty()
        TRM:ScanBuffs()
        TRM:OnBuffsChanged()
    end)
    page.toggle:SetPoint("TOPRIGHT", -8, -20)
    -- Bloodrage warning along the bottom
    local br = CreateFrame("Frame", nil, page)
    br:SetPoint("BOTTOMLEFT", 8, 4)
    br:SetPoint("BOTTOMRIGHT", -8, 4)
    br:SetHeight(34)
    br.bg = Skin.Fill(br, 0.45, 0.06, 0.04, 0.35)
    br.bg:SetAllPoints()
    br.icon = br:CreateTexture(nil, "ARTWORK")
    br.icon:SetSize(28, 28)
    br.icon:SetPoint("LEFT", 4, 0)
    br.icon:SetTexture("Interface\\Icons\\Ability_Racial_BloodRage")
    br.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    br.title = Skin.Text(br, "GameFontNormalLarge")
    br.title:SetPoint("LEFT", br.icon, "RIGHT", 8, 0)
    br.title:SetText("|cffff6e60Bloodrage|r")
    br.text = Skin.Text(br, "GameFontHighlight")
    br.text:SetPoint("LEFT", br.title, "RIGHT", 10, 0)
    br.text:SetPoint("RIGHT", -6, 0)
    br.text:SetJustifyH("LEFT")
    br.text:SetText(L2("turns off ALL Spirit regen for 10 sec after each cast, before or mid pull. Only HP5 keeps ticking.",
        "desliga TODA a regen de Espírito por 10 segundos depois de cada uso, antes ou no meio da luta. Só o HP5 continua curando."))
    page.bloodrage = br

    page.rows = {}
    for i = 1, 11 do
        local r = CreateFrame("Button", nil, page)
        r:SetHeight(24)
        r:SetPoint("TOPLEFT", 8, -40 - (i - 1) * 26)
        r:SetPoint("RIGHT", page, "RIGHT", -8, 0)
        r.bg = Skin.Fill(r, 1, 1, 1, 0.04)
        r.bg:SetAllPoints()
        r.icon = Skin.Icon(r, 22)
        r.icon:SetPoint("LEFT", 2, 0)
        r.icon:EnableMouse(false)
        r.label = Skin.Text(r, "GameFontNormal")
        r.label:SetPoint("LEFT", r.icon, "RIGHT", 8, 0)
        r.label:SetWidth(220)
        r.label:SetWordWrap(false)
        r.status = Skin.Text(r, "GameFontHighlightSmall")
        r.status:SetPoint("LEFT", r.label, "RIGHT", 6, 0)
        r.status:SetPoint("RIGHT", -8, 0)
        r.status:SetWordWrap(false)
        r:SetScript("OnEnter", function(self)
            if not self.cat then return end
            TRM:BuffTooltip(self.cat, self)
            if self.cat.options then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine(L2("All options:", "Todas as opções:"), 1, 0.82, 0)
                local lvl = UnitLevel("player")
                for _, o in ipairs(self.cat.options) do
                    local ok = o[2] <= lvl
                    GameTooltip:AddDoubleLine(string.format("%s (%d)", o[1], o[2]), TRM.Translate(o[3]),
                        ok and 1 or 0.5, ok and 1 or 0.5, ok and 1 or 0.5, 0.6, 0.9, 0.6)
                end
                GameTooltip:Show()
            end
        end)
        r:SetScript("OnLeave", GameTooltip_Hide)
        page.rows[i] = r
    end
end

local function RefreshBuffs(page)
    TRM:ScanBuffs()
    local state = TRM.buffState
    local cats = TRM:VisibleCategories()
    local spirit, base, pos = TRM:GetSpirit()
    local hp5, gear5, buff5 = TRM:GetHP5()
    local m = TRM:Current()
    page.summary:SetText(string.format(L2("Spirit %d   HP5 %d   |cff3fe08a+%.1f combat hp/s from buffs|r",
            "Espírito %d   HP5 %d   |cff3fe08a+%.1f hp/s em combate dos buffs|r"),
        spirit, hp5, pos * m.hpsPerSpiritCombat))
    page.detail:SetText(string.format(L2("Spirit: base %d, gear/enchants %d, buffs +%d   -   HP5: gear %d, buffs %d",
            "Espírito: base %d, equipamento/encantamentos %d, buffs +%d   -   HP5: equipamento %d, buffs %d"),
        base, math.max(0, spirit - base - pos), pos, gear5, buff5))
    page.toggle:SetText(TRM.db.showOptional and L2("Hide optional", "Esconder opcionais") or L2("Show optional", "Mostrar opcionais"))
    for i, r in ipairs(page.rows) do
        local cat = cats[i]
        r.cat = cat
        if cat then
            local s = state[cat.key]
            local on = s and s.have
            r.icon.tex:SetTexture((s and s.auras[1] and s.auras[1].icon) or cat.icon)
            r.icon.tex:SetDesaturated(not on)
            r.label:SetText(cat.label .. (cat.optional and L2(" |cff9d9d9d(optional)|r", " |cff9d9d9d(opcional)|r") or ""))
            if on and s.auras[1] then
                local a = s.auras[1]
                local left = (a.expires and a.expires > 0) and (L2(" - ", " - faltam ") .. TRM.FormatTime(a.expires - GetTime()) .. L2(" left", "")) or ""
                r.status:SetText(L2("|cff3fe08aActive:|r ", "|cff3fe08aAtivo:|r ") .. a.name .. left)
                r.bg:SetVertexColor(0.2, 0.9, 0.4, 0.07)
            elseif on then
                r.status:SetText(L2("|cff3fe08aActive|r ", "|cff3fe08aAtivo|r ") .. (cat.note or ""))
                r.bg:SetVertexColor(0.2, 0.9, 0.4, 0.07)
            else
                local best = TRM:BestOption(cat)
                r.status:SetText(L2("|cffff6e62Missing|r", "|cffff6e62Faltando|r") .. (best and ("  ->  " .. best[1] .. " |cff9c9c9c(" .. TRM.Translate(best[3]) .. ")|r") or ""))
                r.bg:SetVertexColor(1, 0.3, 0.3, 0.06)
            end
            r:Show()
        else
            r:Hide()
        end
    end
end

-- what the window and the other tabs call
BK.BuildBuffs = BuildBuffs
BK.RefreshBuffs = RefreshBuffs
