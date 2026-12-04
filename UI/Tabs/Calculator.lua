-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local Skin = TRM.Skin
local BK = TRM.BookUI

-------------------------------------------------------------------------------
-- Calculator tab: opens the "Worth swapping?" window (UI/CalcWindow.lua) and
-- lists your last comparisons with their verdict.
-------------------------------------------------------------------------------
local function PT() return TRM.db and TRM.db.lang == "pt" end
local function L(en, pt) return PT() and pt or en end

local function BuildCalculator(page)
    page.title = Skin.Text(page, "GameFontNormal")
    Skin.TitleFont(page.title, 17)
    page.title:SetTextColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3])
    page.title:SetPoint("TOPLEFT", 6, -4)

    -- the launcher: a parchment card with the window's idea and its button
    local card = Skin.Card(page)
    card:SetPoint("TOPLEFT", 0, -34)
    card:SetPoint("RIGHT", page, "RIGHT", -4, 0)
    card:SetHeight(96)
    card.icon = card:CreateTexture(nil, "ARTWORK")
    card.icon:SetTexture(Skin.LOGO)
    card.icon:SetSize(56, 56)
    card.icon:SetPoint("LEFT", 16, 0)
    card.head = card:CreateFontString(nil, "OVERLAY")
    Skin.TitleFont(card.head, 19)
    card.head:SetPoint("TOPLEFT", card.icon, "TOPRIGHT", 16, -4)
    card.head:SetTextColor(Skin.INK[1], Skin.INK[2], Skin.INK[3])
    card.head:SetShadowOffset(0, 0)
    card.text = card:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    Skin.Restyle(card.text, "GameFontHighlight")
    card.text:SetPoint("TOPLEFT", card.head, "BOTTOMLEFT", 0, -6)
    card.text:SetPoint("RIGHT", card, "RIGHT", -190, 0)
    card.text:SetJustifyH("LEFT")
    card.text:SetSpacing(2)
    card.text:SetTextColor(Skin.INK_DIM[1], Skin.INK_DIM[2], Skin.INK_DIM[3])
    card.text:SetShadowOffset(0, 0)
    card.open = Skin.Button(card, "", 160, 28, function()
        if TRM.db.calcWindow == false then
            TRM.db.calcWindow = true
            if TRM.hud and TRM.hud.calcBtn then TRM.hud.calcBtn:SetShown(true) end
            BK.RefreshCalculator(page)
        end
        TRM:OpenCalculator()
    end)
    card.open:SetPoint("RIGHT", -18, 0)
    card.open:SetPrimary(true)
    page.card = card

    -- the last comparisons
    page.logTitle = Skin.Text(page, "GameFontNormal")
    page.logTitle:SetPoint("TOPLEFT", card, "BOTTOMLEFT", 4, -18)
    page.logTitle:SetTextColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3])
    page.log = Skin.List(page, 30, 12, function(parent)
        local r = CreateFrame("Button", nil, parent, Skin.TEMPLATE)
        r:SetHeight(30)
        if r.SetBackdrop then
            Skin.Rounded(r, 6)
            r:SetBackdropColor(Skin.IRON_2[1], Skin.IRON_2[2], Skin.IRON_2[3], 0.95)
            r:SetBackdropBorderColor(Skin.ROW_EDGE[1], Skin.ROW_EDGE[2], Skin.ROW_EDGE[3], 1)
        end
        r.mark = Skin.Fill(r, 1, 1, 1, 1, "ARTWORK")
        r.mark:SetSize(8, 8)
        r.mark:SetPoint("LEFT", 12, 0)
        -- (2.3.1) the time of the comparison, at the row's right edge
        r.when = Skin.Text(r, "GameFontDisableSmall", nil, "RIGHT")
        r.when:SetPoint("RIGHT", -14, 0)
        r.when:SetWidth(36)
        r.verdict = Skin.Text(r, "GameFontNormal", nil, "RIGHT")
        r.verdict:SetPoint("RIGHT", r.when, "LEFT", -10, 0)
        r.verdict:SetWidth(240)
        r.text = Skin.Text(r, "GameFontHighlight")
        r.text:SetPoint("LEFT", r.mark, "RIGHT", 10, 0)
        r.text:SetPoint("RIGHT", r.verdict, "LEFT", -10, 0)
        r.text:SetWordWrap(false)
        r:SetScript("OnClick", function(self)
            if self.e and self.e.newLink then TRM:OpenCalculator(self.e.newLink) end
        end)
        r.hl = r:CreateTexture(nil, "HIGHLIGHT")
        r.hl:SetTexture(Skin.FLAT)
        r.hl:SetVertexColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], 0.06)
        r.hl:SetPoint("TOPLEFT", 2, -2)
        r.hl:SetPoint("BOTTOMRIGHT", -2, 2)
        return r
    end, function(r, e)
        r.e = e
        local up, even = e.total > 0.005, math.abs(e.total) <= 0.005
        r.mark:SetVertexColor(even and 0.6 or (up and 0.45 or 0.85), even and 0.6 or (up and 0.88 or 0.35), even and 0.6 or (up and 0.55 or 0.3), 1)
        r.when:SetText(e.t and date("%H:%M", e.t) or "")
        r.text:SetText(string.format("%s  |cffa09d97%s|r  %s", e.new, L("vs", "contra"), e.old))
        r.verdict:SetText(string.format("%s  %+.2f hp/s%s",
            even and L("|cffbbbbbbEVEN|r", "|cffbbbbbbEMPATE|r") or (up and L("|cff7fd99aGAIN|r", "|cff7fd99aGANHA|r") or L("|cffdb867aLOSE|r", "|cffdb867aPERDE|r")),
            e.total, (e.hp or 0) ~= 0 and string.format("  |cffa09c92%+d HP|r", e.hp) or ""))
    end)
    page.log:SetPoint("TOPLEFT", page.logTitle, "BOTTOMLEFT", -4, -8)
    page.log:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -4, 20)
    page.empty = Skin.Text(page, "GameFontHighlight", nil, "CENTER")
    page.empty:SetPoint("TOP", page.logTitle, "BOTTOM", 0, -40)
    page.empty:SetPoint("LEFT", page, "LEFT", 0, 0)
    page.empty:SetPoint("RIGHT", page, "RIGHT", 0, 0)
    page.empty:SetTextColor(Skin.BEIGE_DIM[1], Skin.BEIGE_DIM[2], Skin.BEIGE_DIM[3])
end

local function RefreshCalculator(page)
    page.title:SetText(L("Calculator", "Calculadora"))
    local card = page.card
    card.head:SetText(L("Worth swapping?", "Compensa trocar?"))
    card.text:SetText(L("Open the window and drag the new item in: your item in that slot fills in by itself, and you see right away if you gain or lose health per second.",
        "Abra a janela e arraste o item novo: o seu item daquele espaço entra sozinho, e você vê na hora se ganha ou perde vida por segundo."))
    -- (1.8.6) turned off in Options: the button turns it back on and opens it
    local enabled = TRM.db.calcWindow ~= false
    card.open:SetText(enabled and L("Open the window", "Abrir a janela") or L("Turn it on", "Ligar a calculadora"))
    page.logTitle:SetText(L("Your last comparisons  (click one to open it again)", "Suas últimas comparações  (clique para abrir de novo)"))
    local items = TRM.char.calcLog or {}
    page.log.items = items
    page.log:Refresh()
    page.empty:SetText(#items == 0 and L("No comparison yet.", "Nenhuma comparação ainda.") or "")
end

BK.BuildCalculator = BuildCalculator
BK.RefreshCalculator = RefreshCalculator
