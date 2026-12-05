-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local Skin = TRM.Skin
local BK = TRM.BookUI

-------------------------------------------------------------------------------
-- Calculator tab: opens the "Worth swapping?" window (UI/CalcWindow.lua) and
-- lists your last comparisons with their verdict.
--
-- (2.5.0) Layout on the shared system (docs/LAYOUT.md). Arithmetic on the
-- smallest page, 834 x 584:
--   header 28 + 8: "Calculator", subtitle "Worth swapping?", [Clear history]     y 0 .. -36
--   parchment card 80: logo 48, head + 2 lines, [Open the window] (primary)       -36 .. -116
--     inside: logo centred (16 above it), head 14 + 4 + text 32 (2 lines) from its top: 16 + 50 = 66 <= 80 - 12
--   Section "Your last comparisons", 8 under the card, to the foot: -124 .. 0 = 460;
--     content 460 - 28 - 12 = 420 -> (420 + 4) / 34 = 12 rows of 30
--   a row, Columns { "*", 240, 40 } gap 8 inset 12: mark + text | verdict | time
-------------------------------------------------------------------------------
local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

local CARD_H, LOGO = 80, 48
local ROW_H = 30
local ROWC = Skin.Columns(nil, { "*", 240, 40, gap = Skin.GAP, inset = Skin.PAD }):Layout(834)

-- the card's button and the empty state's: open the window, or turn it back
-- on first when it was turned off in Options
local function OpenOrEnable(page)
    if TRM.db.calcWindow == false then
        TRM.db.calcWindow = true
        if TRM.hud and TRM.hud.calcBtn then TRM.hud.calcBtn:SetShown(true) end
        BK.RefreshCalculator(page)
    end
    TRM:OpenCalculator()
end

local function VerdictWord(e)
    local up, even = e.total > 0.005, math.abs(e.total) <= 0.005
    if even then return L2("|cffbbbbbbEven|r", "|cffbbbbbbEmpate|r"), 0 end
    if up then return L2("|cff7fd99aGain|r", "|cff7fd99aGanha|r"), 1 end
    return L2("|cffdb867aLose|r", "|cffdb867aPerde|r"), -1
end

local function BuildCalculator(page)
    local h = Skin.PageHeader(page, "Calculator", "Calculadora", L2("Worth swapping?", "Compensa trocar?"))
    page.header = h
    page.clearBtn = Skin.Button(page, L2("Clear history", "Limpar histórico"), 60, Skin.ROW, function()
        TRM:Confirm(L2("Delete every saved comparison?", "Apagar todas as comparações salvas?"), function()
            TRM.char.calcLog = {}
            BK.RefreshCalculator(page)
        end)
    end, L2("Delete the list of your last comparisons (asks first)", "Apaga a lista das suas últimas comparações (pergunta antes)"))
    h:AddAction(page.clearBtn)

    -- the launcher: a parchment card with the window's idea and its button
    local card = Skin.Card(page)
    card:SetPoint("TOPLEFT", page, "TOPLEFT", 0, h.bottom)
    card:SetPoint("TOPRIGHT", page, "TOPRIGHT", 0, h.bottom)
    card:SetHeight(CARD_H)
    card.icon = card:CreateTexture(nil, "ARTWORK")
    card.icon:SetTexture(Skin.LOGO)
    card.icon:SetSize(LOGO, LOGO)
    card.icon:SetPoint("LEFT", Skin.PAD, 0)
    card.open = Skin.Button(card, "", 120, Skin.ROW, function() OpenOrEnable(page) end)
    card.open:SetPoint("RIGHT", -Skin.PAD - 4, 0)       -- 4: the card's darker edge
    card.open:SetPrimary(true)
    -- text on parchment: the roles' fonts in ink colours
    card.head = Skin.RoleText(card, "section")
    card.head:SetPoint("TOPLEFT", card.icon, "TOPRIGHT", Skin.PAD, 0)
    card.head:SetPoint("RIGHT", card.open, "LEFT", -Skin.GAP_L, 0)
    card.head:SetWordWrap(false)
    card.head:SetTextColor(Skin.INK[1], Skin.INK[2], Skin.INK[3])
    card.head:SetShadowOffset(0, 0)
    card.text = Skin.RoleText(card, "body")
    card.text:SetPoint("TOPLEFT", card.head, "BOTTOMLEFT", 0, -Skin.GAP_S)
    card.text:SetPoint("RIGHT", card.open, "LEFT", -Skin.GAP_L, 0)
    card.text:SetHeight(32)                             -- two lines
    card.text:SetJustifyV("TOP")
    card.text:SetWordWrap(true)
    if card.text.SetMaxLines then card.text:SetMaxLines(2) end
    card.text:SetTextColor(Skin.INK_DIM[1], Skin.INK_DIM[2], Skin.INK_DIM[3])
    card.text:SetShadowOffset(0, 0)
    page.card = card

    -- the last comparisons
    local sec = Skin.Section(page, "Your last comparisons", "Suas últimas comparações")
    sec:SetPoint("TOPLEFT", card, "BOTTOMLEFT", 0, -Skin.GAP)
    sec:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0)
    page.logSec = sec
    page.log = Skin.List(sec.content, ROW_H, 12, function(parent)
        local r = CreateFrame("Button", nil, parent, Skin.TEMPLATE)
        r:SetHeight(ROW_H)
        if r.SetBackdrop then
            Skin.Rounded(r, 6)
            r:SetBackdropColor(Skin.IRON_2[1], Skin.IRON_2[2], Skin.IRON_2[3], 0.95)
            r:SetBackdropBorderColor(Skin.ROW_EDGE[1], Skin.ROW_EDGE[2], Skin.ROW_EDGE[3], 1)
        end
        -- a small square in the verdict's colour (the verdict word says it too)
        r.mark = Skin.Fill(r, 1, 1, 1, 1, "ARTWORK")
        r.mark:SetSize(8, 8)
        r.mark:SetPoint("LEFT", ROWC:X(1), 0)
        -- (2.3.1) the time of the comparison, at the row's right edge
        r.when = Skin.RoleText(r, "meta", "RIGHT")
        r.when:SetPoint("RIGHT", r, "RIGHT", -ROWC:R(3), 0)
        r.when:SetWidth(ROWC:W(3))
        r.when:SetWordWrap(false)
        r.verdict = Skin.RoleText(r, "body", "RIGHT")
        r.verdict:SetPoint("RIGHT", r, "RIGHT", -ROWC:R(2), 0)
        r.verdict:SetWidth(ROWC:W(2))
        r.verdict:SetWordWrap(false)
        r.text = Skin.RoleText(r, "body")
        r.text:SetPoint("LEFT", r.mark, "RIGHT", Skin.GAP, 0)
        r.text:SetPoint("RIGHT", r.verdict, "LEFT", -Skin.GAP, 0)
        r.text:SetWordWrap(false)
        r:SetScript("OnClick", function(self)
            if self.e and self.e.newLink then TRM:OpenCalculator(self.e.newLink) end
        end)
        r:SetScript("OnEnter", function(self)
            local e = self.e
            if not e then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if e.newLink then
                GameTooltip:SetHyperlink(e.newLink)
                GameTooltip:AddLine(" ")
            else
                GameTooltip:AddLine(e.new or "?", 1, 1, 1)
            end
            GameTooltip:AddDoubleLine(L2("Compared with", "Comparado com"), e.old or "?", 1, 0.82, 0, 1, 1, 1)
            GameTooltip:AddDoubleLine(VerdictWord(e), string.format("%+.2f hp/s%s", e.total,
                (e.hp or 0) ~= 0 and string.format("  /  %+d HP", e.hp) or ""), 1, 1, 1, 1, 1, 1)
            if e.t then GameTooltip:AddDoubleLine(L2("When", "Quando"), date("%H:%M", e.t), 1, 0.82, 0, 1, 1, 1) end
            GameTooltip:AddLine(" ")
            if e.newLink then
                Skin.AddClickHint(GameTooltip, "Click: open it again in the window", "Clique: abrir de novo na janela")
            else
                Skin.AddClickHint(GameTooltip, "Typed numbers: nothing to open again", "Números digitados: nada para abrir de novo")
            end
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", GameTooltip_Hide)
        r.hl = r:CreateTexture(nil, "HIGHLIGHT")
        r.hl:SetTexture(Skin.FLAT)
        r.hl:SetVertexColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], 0.08)
        r.hl:SetPoint("TOPLEFT", 2, -2)
        r.hl:SetPoint("BOTTOMRIGHT", -2, 2)
        return r
    end, function(r, e)
        r.e = e
        local word, sign = VerdictWord(e)
        if sign == 0 then
            r.mark:SetVertexColor(0.6, 0.6, 0.6, 1)
        elseif sign > 0 then
            r.mark:SetVertexColor(0.45, 0.88, 0.55, 1)
        else
            r.mark:SetVertexColor(0.85, 0.35, 0.3, 1)
        end
        r.when:SetText(e.t and date("%H:%M", e.t) or "")
        r.text:SetText(string.format("%s  |cffa09d97%s|r  %s", e.new, L2("vs", "contra"), e.old))
        r.verdict:SetText(string.format("%s  %+.2f hp/s%s", word, e.total,
            (e.hp or 0) ~= 0 and string.format("  |cffa09c92%+d HP|r", e.hp) or ""))
    end)
    page.log:SetAllPoints(sec.content)
    sec:TakeFooter(page.log)
    -- first use: how a comparison gets here
    page.empty = Skin.EmptyState(sec.content, "Drag an item into the window, or shift-click one while it is open.",
        "Arraste um item para a janela, ou dê Shift + clique em um enquanto ela está aberta.", {
            { "Open the window", "Abrir a janela", function() OpenOrEnable(page) end },
        })
    page.empty:SetTitle("No comparison yet.", "Nenhuma comparação ainda.")
    page.empty:Hide()
end

local function RefreshCalculator(page)
    local h = page.header
    h:SetTitle("Calculator", "Calculadora")
    h:SetSubtitle(L2("Worth swapping?", "Compensa trocar?"))
    local card = page.card
    card.head:SetText(L2("The \"Worth swapping?\" window", "A janela \"Compensa trocar?\""))
    card.text:SetText(L2("Open the window and drag the new item in: your item in that slot fills in by itself, and you see right away if you gain or lose health per second.",
        "Abra a janela e arraste o item novo: o seu item daquele espaço entra sozinho, e você vê na hora se ganha ou perde vida por segundo."))
    -- (1.8.6) turned off in Options: the button turns it back on and opens it
    local enabled = TRM.db.calcWindow ~= false
    card.open:SetText(enabled and L2("Open the window", "Abrir a janela") or L2("Turn it on", "Ligar a calculadora"))
    Skin.FitButton(card.open, 120, 240)
    page.empty.buttons[1]:SetText(enabled and L2("Open the window", "Abrir a janela") or L2("Turn it on", "Ligar a calculadora"))
    page.logSec:SetTitle("Your last comparisons", "Suas últimas comparações")
    local items = TRM.char.calcLog or {}
    page.logSec:SetNote(#items > 0 and L2("Click: open it again", "Clique: abrir de novo") or "")
    page.log.items = items
    page.log:Refresh()
    page.clearBtn:SetText(L2("Clear history", "Limpar histórico"))
    page.clearBtn:SetShown(#items > 0)
    page.empty:SetShown(#items == 0)
    if #items == 0 then page.empty:Relayout() end
end

BK.BuildCalculator = BuildCalculator
BK.RefreshCalculator = RefreshCalculator
