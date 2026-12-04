-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local Skin = TRM.Skin
local BK = TRM.BookUI

local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

-------------------------------------------------------------------------------
-- Buffs page
-------------------------------------------------------------------------------
local function BuildBuffs(page)
    -- (2.3.2) layout: a headline box (Spirit, HP5, what buffs add, then the
    -- breakdown), a section header with the active count, then one row per buff
    local head = Skin.Inset(page)
    head:SetPoint("TOPLEFT", 8, -4)
    head:SetPoint("RIGHT", page, "RIGHT", -8, 0)
    head:SetHeight(62)
    page.head = head
    page.big = {}
    -- (2.4.1) wider: the label carries the goal ("Espírito  meta 312")
    local bigDefs = { { 12, 132, "Spirit", "Espírito" }, { 152, 120, "HP5", "HP5" },
        { 280, 220, "Combat hp/s from buffs", "hp/s em combate dos buffs" } }
    for i, def in ipairs(bigDefs) do
        local col = CreateFrame("Frame", nil, head)
        col:SetSize(def[2], 38)
        col:SetPoint("TOPLEFT", def[1], -6)
        col.v = Skin.Text(col, "GameFontHighlightLarge")
        col.v:SetFont("Fonts\\ARIALN.TTF", 22, "")
        col.v:SetPoint("TOPLEFT", 0, 0)
        col.l = Skin.Text(col, "GameFontDisableSmall")
        col.l:SetPoint("TOPLEFT", 0, -26)
        col.l:SetWidth(def[2])
        col.l:SetWordWrap(false)
        col.l:SetText(L2(def[3], def[4]))
        col.base = L2(def[3], def[4])
        page.big[i] = col
    end
    -- (2.4.1) Spirit / HP5: the good zone from our references, on hover
    for i = 1, 2 do
        local col = page.big[i]
        col:EnableMouse(true)
        col:SetScript("OnEnter", function(self)
            local z = page.zone
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
            GameTooltip:AddLine(i == 1 and L2("Spirit: the good zone", "Espírito: a zona boa") or L2("HP5: the good zone", "HP5: a zona boa"), 1, 0.82, 0)
            if z and z.needSpi then
                GameTooltip:AddLine(string.format(L2("KallTorak's guide goal: regen %d%% of your max HP per minute in combat (%d HP: %.1f hp/s).",
                    "Meta do guia do KallTorak: regenerar %d%% da sua vida máxima por minuto em combate (%d de vida: %.1f hp/s)."),
                    z.pct, z.maxHP, z.goalHPS), 0.9, 0.9, 0.9, true)
                GameTooltip:AddLine(" ")
                if i == 1 then
                    GameTooltip:AddDoubleLine(L2("Spirit for the goal (with your HP5)", "Espírito para a meta (com o seu HP5)"),
                        string.format("%d", z.needSpi), 0.8, 0.8, 0.8, 1, 1, 1)
                    GameTooltip:AddDoubleLine(L2("You have", "Você tem"), string.format("%d", z.spirit), 0.8, 0.8, 0.8,
                        z.spirit >= z.needSpi and 0.3 or 1, z.spirit >= z.needSpi and 1 or 0.6, 0.3)
                else
                    GameTooltip:AddDoubleLine(L2("HP5 for the goal (with your Spirit)", "HP5 para a meta (com o seu Espírito)"),
                        string.format("%d", z.needHP5 or 0), 0.8, 0.8, 0.8, 1, 1, 1)
                    GameTooltip:AddDoubleLine(L2("You have", "Você tem"), string.format("%d", z.hp5), 0.8, 0.8, 0.8,
                        z.hp5 >= (z.needHP5 or 0) and 0.3 or 1, z.hp5 >= (z.needHP5 or 0) and 1 or 0.6, 0.3)
                end
            else
                GameTooltip:AddLine(L2("Needs your max HP (shown out of combat) and Troll in-combat regen.",
                    "Precisa da sua vida máxima (aparece fora de combate) e da regen em combate de Troll."), 0.8, 0.8, 0.8, true)
            end
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(L2("References", "Referências"), 1, 0.82, 0)
            GameTooltip:AddLine(L2("- KallTorak's guide: every 20 HP5 cuts about 44 Spirit from the goal.",
                "- Guia do KallTorak: cada 20 de HP5 tira cerca de 44 de Espírito da meta."), 0.8, 0.8, 0.8, true)
            GameTooltip:AddLine(L2("- Kami (KamiLabs): a level 25 Troll warrior with 183 HP5 pulled 6-8 mobs of his level.",
                "- Kami (KamiLabs): um guerreiro Troll nível 25 com 183 de HP5 puxava 6-8 mobs do nível dele."), 0.8, 0.8, 0.8, true)
            GameTooltip:AddLine(L2("Spirit regen stops in combat for 10 s after Bloodrage; HP5 keeps ticking.",
                "A regen de Espírito para por 10 s depois do Bloodrage; o HP5 continua."), 0.6, 0.6, 0.6, true)
            GameTooltip:Show()
        end)
        col:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    page.detail = Skin.Text(head, "GameFontHighlightSmall")
    page.detail:SetPoint("TOPLEFT", 12, -46)
    page.detail:SetPoint("RIGHT", head, "RIGHT", -12, 0)
    page.detail:SetWordWrap(false)
    page.detail:SetTextColor(Skin.BEIGE_DIM[1] + 0.12, Skin.BEIGE_DIM[2] + 0.12, Skin.BEIGE_DIM[3] + 0.1)
    Skin.HoverText(page.detail)
    page.toggle = Skin.Button(head, "Show optional", 150, 20, function()
        TRM.db.showOptional = not TRM.db.showOptional
        TRM:MarkBuffsDirty()
        TRM:ScanBuffs()
        TRM:OnBuffsChanged()
    end)
    page.toggle:SetPoint("TOPRIGHT", -12, -8)

    -- section header
    local sh = Skin.Text(page, "GameFontNormal")
    sh:SetPoint("TOPLEFT", 12, -74)
    sh:SetText(L2("Buffs", "Buffs"))
    sh:SetTextColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3])
    page.count = Skin.Text(page, "GameFontHighlightSmall", nil, "RIGHT")
    page.count:SetPoint("TOPRIGHT", -12, -76)
    local rule = Skin.Hairline(page, Skin.LINE, 1)
    rule:SetPoint("TOPLEFT", 8, -90)
    rule:SetPoint("RIGHT", page, "RIGHT", -8, 0)
    page.empty = Skin.Text(page, "GameFontHighlight", nil, "CENTER")
    page.empty:SetPoint("TOP", page, "TOP", 0, -140)
    page.empty:SetWidth(460)
    page.empty:SetTextColor(Skin.BEIGE_DIM[1], Skin.BEIGE_DIM[2], Skin.BEIGE_DIM[3])
    page.empty:SetText(L2("No buffs to track yet.", "Nenhum buff para acompanhar ainda."))
    page.empty:Hide()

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
        r:SetHeight(26)
        r:SetPoint("TOPLEFT", 8, -96 - (i - 1) * 28)
        r:SetPoint("RIGHT", page, "RIGHT", -8, 0)
        r.bg = Skin.Fill(r, 1, 1, 1, 0.04)
        r.bg:SetAllPoints()
        r.icon = Skin.Icon(r, 22)
        r.icon:SetPoint("LEFT", 2, 0)
        r.icon:EnableMouse(false)
        r.label = Skin.Text(r, "GameFontNormal")
        r.label:SetPoint("LEFT", r.icon, "RIGHT", 8, 0)
        r.label:SetWidth(260)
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
    page.big[1].v:SetText(tostring(spirit))
    page.big[2].v:SetText(tostring(hp5))
    page.big[3].v:SetText(string.format("|cff3fe08a+%.1f|r", pos * m.hpsPerSpiritCombat))
    -- (2.4.1) the guide goal (Data/Guide.lua targetPctPerMin) at your max HP
    local _, maxHP = TRM.Health()
    local pct = TRM.Guide.Formula.targetPctPerMin
    local z
    if TRM.IsNumber(maxHP) and maxHP > 0 and pct then
        local goalHPS = maxHP * pct / 60
        local needSpi = TRM:SpiritForCombatPct(maxHP, pct, hp5)
        if needSpi then
            z = { pct = pct * 100, maxHP = maxHP, goalHPS = goalHPS, needSpi = math.ceil(needSpi), spirit = spirit, hp5 = hp5,
                needHP5 = TRM:HP5ForHPS(goalHPS, spirit) }
        end
    end
    page.zone = z
    if z then
        local okS, okH = spirit >= z.needSpi, hp5 >= (z.needHP5 or 0)
        page.big[1].l:SetText(page.big[1].base .. (okS and "  |cff7fd99a" or "  |cffe8a080")
            .. string.format(L2("goal %d", "meta %d"), z.needSpi) .. "|r")
        page.big[2].l:SetText(page.big[2].base .. (okH and "  |cff7fd99a" or "  |cffe8a080")
            .. string.format(L2("goal %d", "meta %d"), z.needHP5 or 0) .. "|r")
    else
        page.big[1].l:SetText(page.big[1].base)
        page.big[2].l:SetText(page.big[2].base)
    end
    page.detail:SetText(string.format(L2("Spirit: base %d, gear/enchants %d, buffs +%d   -   HP5: gear %d, buffs %d",
            "Espírito: base %d, equipamento/encantamentos %d, buffs +%d   -   HP5: equipamento %d, buffs %d"),
        base, math.max(0, spirit - base - pos), pos, gear5, buff5))
    local active = 0
    for _, c in ipairs(cats) do
        local st = state[c.key]
        if st and st.have then active = active + 1 end
    end
    page.count:SetText(string.format(L2("%d of %d active", "%d de %d ativos"), active, math.min(#cats, #page.rows)))
    page.empty:SetShown(#cats == 0)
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
