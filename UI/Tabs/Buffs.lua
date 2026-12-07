-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local Skin = TRM.Skin
local BK = TRM.BookUI

local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

-------------------------------------------------------------------------------
-- Buffs page
--
-- (2.5.0) Layout on the shared system (docs/LAYOUT.md "Buffs & Food").
-- Arithmetic at the smallest page, 834 x 584:
--   header 28 + GAP 8                       content from y -36
--   stats strip (untitled Section)  80      y -36 .. -116
--     PAD 12 + Stat 40 + GAP_S 4 + detail line 16 + PAD_S 8 = 80
--     (LAYOUT.md said 64: that holds the Stats but not the detail line under them)
--     Columns { 150, 150, "*" } on the content (834 - 24 = 810): 150 | 150 | 494
--   GAP 8
--   "Buffs" Section                  422    y -124 .. -546
--     content 422 - 28 - 12 = 382 -> rows 26 + 4 -> floor(386 / 30) = 12 rows,
--     the rest scrolls (nothing is dropped any more; the "1-12 of 14" count sits in the band)
--     row: icon 22 | name 260 | GAP 8 | status (the rest, ~490)
--   GAP 8
--   Bloodrage note                    30    y -554 .. -584 (icon 20, one line, BAD border, no fill)
-- A bigger window: the list grows, the strip and the note keep their height.
-------------------------------------------------------------------------------
local STRIP_H = Skin.PAD + 40 + Skin.GAP_S + Skin.LINE_H + Skin.PAD_S     -- 80
local NOTE_H = 30
local ROW_H = 26
local NAME_W = 260          -- the buff's name column; the status takes the rest

local BAD_HEX = "|cffff7a6a"
local BAD_RGB = { 1, 0.478, 0.416 }

-- A tooltip that follows the EN/PT switch (Skin.Button's own tip is fixed
-- when the button is made).
local function Tip(frame, en, pt)
    frame:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L2(en, pt), 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
end

-- (2.4.1) Spirit / HP5: the good zone from our references, on hover
local function ZoneTip(page, i)
    return function()
        local z = page.zone
        GameTooltip:AddLine(i == 1 and L2("Spirit: the good zone", "Espírito: a zona boa") or L2("HP5: the good zone", "HP5: a zona boa"), 1, 0.82, 0)
        if z and z.needSpi then
            GameTooltip:AddLine(string.format(L2("Guide goal: regen %d%% of your max HP per minute in combat (%d HP: %.1f hp/s).",
                "Meta do guia: regenerar %d%% da sua vida máxima por minuto em combate (%d de vida: %.1f hp/s)."),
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
        GameTooltip:AddLine(L2("- Public guide data: every 20 HP5 cuts about 44 Spirit from the goal.",
            "- Dados de guia público: cada 20 de HP5 tira cerca de 44 de Espírito da meta."), 0.8, 0.8, 0.8, true)
        GameTooltip:AddLine(L2("Spirit regen stops in combat for 10 s after Bloodrage; HP5 keeps ticking.",
            "A regen de Espírito para por 10 s depois do Bloodrage; o HP5 continua."), 0.6, 0.6, 0.6, true)
    end
end

-- Flip the extras, then redo everything that lists buff categories, in order:
-- drop the cached scan, scan again, redraw the strips and this tab.
local AFTER_TOGGLE = { "MarkBuffsDirty", "ScanBuffs", "OnBuffsChanged" }

local function ToggleOptional()
    local db = TRM.db
    db.showOptional = not db.showOptional
    for _, step in ipairs(AFTER_TOGGLE) do TRM[step](TRM) end
end

local function BuildBuffs(page)
    local head = Skin.PageHeader(page, "Buffs & Food", "Buffs e comida")
    page.head = head
    page.toggle = Skin.Button(head, "Optional", 80, Skin.ROW, ToggleOptional)
    Tip(page.toggle, "Show or hide the optional buffs (selected = shown)", "Mostra ou esconde os buffs opcionais (selecionado = à mostra)")
    head:AddAction(page.toggle)

    -- the stats strip: Spirit (+ goal), HP5 (+ goal), what buffs add, then the breakdown
    local strip = Skin.Section(page, nil, nil, { padBottom = Skin.PAD_S })
    strip:SetPoint("TOPLEFT", page, "TOPLEFT", 0, head.bottom)
    strip:SetPoint("TOPRIGHT", page, "TOPRIGHT", 0, head.bottom)
    strip:SetHeight(STRIP_H)
    page.strip = strip
    local cols = Skin.Columns(strip.content, { 150, 150, "*" })
    page.big = {
        -- (2.4.1) wider: the label carries the goal ("Espírito  meta 312")
        Skin.Stat(strip.content, "Spirit", "Espírito", 150, ZoneTip(page, 1)),
        Skin.Stat(strip.content, "HP5", "HP5", 150, ZoneTip(page, 2)),
        Skin.Stat(strip.content, "Combat hp/s from buffs", "hp/s em combate dos buffs", 300, function()
            GameTooltip:AddLine(L2("Combat hp/s from buffs", "hp/s em combate dos buffs"), 1, 0.82, 0)
            GameTooltip:AddLine(L2("The Spirit your active buffs add, times what one Spirit heals per second in combat (the regen model).",
                "O Espírito que seus buffs ativos dão, vezes o que um ponto de Espírito cura por segundo em combate (o modelo de regen)."), 0.9, 0.9, 0.9, true)
        end),
    }
    for i, s in ipairs(page.big) do cols:Place(s, i, 0) end
    page.detail = Skin.RoleText(strip.content, "meta")
    page.detail:SetPoint("TOPLEFT", strip.content, "TOPLEFT", 0, -(40 + Skin.GAP_S))
    page.detail:SetPoint("RIGHT", strip.content, "RIGHT", 0, 0)
    page.detail:SetWordWrap(false)
    Skin.HoverText(page.detail)

    -- the list of buffs
    local sec = Skin.Section(page, "Buffs", "Buffs")
    sec:SetPoint("TOPLEFT", page, "TOPLEFT", 0, head.bottom - STRIP_H - Skin.GAP)
    sec:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, NOTE_H + Skin.GAP)
    page.sec = sec
    page.list = Skin.List(sec.content, ROW_H, 12, function(parent)
        local r = CreateFrame("Button", nil, parent)
        r:SetHeight(ROW_H)
        r.bg = Skin.Fill(r, 1, 1, 1, 0.04)      -- one neutral tint for every row (no traffic light)
        r.bg:SetAllPoints()
        r.hl = r:CreateTexture(nil, "HIGHLIGHT")
        r.hl:SetTexture(Skin.FLAT)
        r.hl:SetVertexColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], 0.08)
        r.hl:SetAllPoints()
        local icon = Skin.Icon(r, 22)
        icon:EnableMouse(false)         -- the row itself takes the hover
        icon:SetPoint("LEFT", r, "LEFT", 2, 0)
        r.icon = icon
        r.label = Skin.RoleText(r, "body")
        r.label:SetPoint("LEFT", r.icon, "RIGHT", Skin.GAP, 0)
        r.label:SetWidth(NAME_W)
        r.label:SetWordWrap(false)
        r.status = Skin.RoleText(r, "small")
        r.status:SetPoint("LEFT", r.label, "RIGHT", Skin.GAP, 0)
        r.status:SetPoint("RIGHT", r, "RIGHT", -Skin.GAP, 0)
        -- hover: the buff's own tooltip, then every choice the guide lists, by level
        r:SetScript("OnEnter", function(row)
            local cat = row.cat
            if not cat then return end
            TRM:BuffTooltip(cat, row)
            local choices = cat.options
            if not choices or not choices[1] then return end
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(L2("Every choice, by level:", "Todas as escolhas, por nível:"), 1, 0.82, 0)
            local myLevel = UnitLevel("player") or 1
            for _, opt in ipairs(choices) do
                local need = opt[2] or 0
                local shade = (need <= myLevel) and 1 or 0.5
                GameTooltip:AddDoubleLine(string.format("%s (%d)", tostring(opt[1]), need), TRM.Translate(opt[3] or ""),
                    shade, shade, shade, 0.6, 0.9, 0.6)
            end
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", GameTooltip_Hide)
        return r
    end, function(r, cat)
        r.cat = cat
        local entry = (TRM.buffState or {})[cat.key]
        local on = (entry and entry.have) and true or false
        local lead = entry and entry.auras and entry.auras[1]
        r.icon.tex:SetTexture((lead and lead.icon) or cat.icon)
        r.icon.tex:SetDesaturated(not on)
        r.label:SetText(cat.label .. (cat.optional and " |cffa09c92(extra)|r" or ""))
        -- the word states the state (colour only backs it up)
        local status
        if on and lead then
            status = L2("|cff3fe08aOn:|r ", "|cff3fe08aLigado:|r ") .. TRM.BuffAuraName(lead)
            if lead.expires and lead.expires > 0 then
                local togo = TRM.FormatTime(lead.expires - GetTime())
                status = status .. L2(" (" .. togo .. " to go)", " (faltam " .. togo .. ")")
            end
        elseif on then
            status = L2("|cff3fe08aOn|r ", "|cff3fe08aLigado|r ") .. (cat.note or "")
        else
            status = L2("|cffff6e62Not on you|r", "|cffff6e62Você não tem|r")
            local best = TRM:BestOption(cat)
            if best then
                status = status .. "  ->  " .. tostring(best[1]) .. " |cffa09c92(" .. TRM.Translate(best[3] or "") .. ")|r"
            end
        end
        r.status:SetText(status)
    end)
    page.list:SetAllPoints(sec.content)
    sec:TakeFooter(page.list)
    page.empty = Skin.EmptyState(sec.content, nil, nil, {
        { "Show the extras", "Mostrar os extras", ToggleOptional },
    })
    page.empty:Hide()

    -- Bloodrage warning along the foot: a full red border, no red fill
    local br = CreateFrame("Frame", nil, page, Skin.TEMPLATE)
    br:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 0, 0)
    br:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0)
    br:SetHeight(NOTE_H)
    if br.SetBackdrop then
        Skin.Rounded(br, 6)
        br:SetBackdropColor(Skin.INSET[1], Skin.INSET[2], Skin.INSET[3], 0.9)
        br:SetBackdropBorderColor(BAD_RGB[1], BAD_RGB[2], BAD_RGB[3], 0.8)
    end
    br.icon = br:CreateTexture(nil, "ARTWORK")
    br.icon:SetSize(20, 20)
    br.icon:SetPoint("LEFT", br, "LEFT", Skin.PAD_S, 0)
    br.icon:SetTexture("Interface\\Icons\\Ability_Racial_BloodRage")
    br.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    br.text = Skin.RoleText(br, "body")
    br.text:SetPoint("LEFT", br.icon, "RIGHT", Skin.GAP, 0)
    br.text:SetPoint("RIGHT", br, "RIGHT", -Skin.PAD_S, 0)
    br.text:SetWordWrap(false)
    Skin.HoverText(br.text)     -- PT runs about as wide as the page: hover reads it all
    page.bloodrage = br
end

-- missing first, then active, then optional (each in the guide's own order)
local function Ordered(cats, state)
    local out, rank = {}, {}
    for i, c in ipairs(cats) do
        out[i] = c
        local st = state[c.key]
        rank[c] = (c.optional and 20 or 0) + ((st and st.have) and 10 or 0) + i / 1000
    end
    table.sort(out, function(a, b) return rank[a] < rank[b] end)
    return out
end

-- Texts that change only with the EN/PT switch.
local function ApplyLanguage(page)
    local lang = TRM.db.lang
    if page.lang == lang then return end
    page.lang = lang
    page.head:SetTitle("Buffs & Food", "Buffs e comida")
    page.toggle:SetText(L2("Optional", "Opcionais"))
    page.sec:SetTitle("Buffs", "Buffs")
    page.sec:SetNote(L2("Hover: every option", "Passe o mouse: todas as opções"))
    page.bloodrage.text:SetText(BAD_HEX .. "Bloodrage:|r " .. L2("every cast stops ALL Spirit regen for 10 seconds, before or during a pull. HP5 is the only regen left.",
        "cada uso para TODA a regen de Espírito por 10 segundos, antes ou durante a luta. Só o HP5 continua."))
    page.empty.buttons[1]:SetText(L2("Show the extras", "Mostrar os extras"))
    page.empty:SetTitle("No buffs to track at your level.", "Nenhum buff para acompanhar no seu nível.")
    page.empty:Set("Spirit buffs, foods and elixirs show up here as you level.",
        "Buffs, comidas e elixires de Espírito aparecem aqui conforme você sobe de nível.")
end

local function RefreshBuffs(page)
    ApplyLanguage(page)
    TRM:ScanBuffs()
    local state = TRM.buffState or {}
    -- the three big numbers: Spirit, HP5, and the combat hp/s the buffs' Spirit is worth
    local spirit, base, pos = TRM:GetSpirit()
    page.big[1].v:SetText(tostring(spirit))
    local hp5, gear5, buff5 = TRM:GetHP5()
    page.big[2].v:SetText(tostring(hp5))
    local perSpirit = TRM:Current().hpsPerSpiritCombat
    page.big[3].v:SetText(string.format("|cff3fe08a+%.1f|r", pos * perSpirit))
    page.big[3].l:SetText(L2("Combat hp/s from buffs", "hp/s em combate dos buffs"))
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
    local spiL, hp5L = L2("Spirit", "Espírito"), "HP5"
    if z then
        local okS, okH = spirit >= z.needSpi, hp5 >= (z.needHP5 or 0)
        page.big[1].l:SetText(spiL .. (okS and "  |cff7fd99a" or "  |cffe8a080")
            .. string.format(L2("goal %d", "meta %d"), z.needSpi) .. "|r")
        page.big[2].l:SetText(hp5L .. (okH and "  |cff7fd99a" or "  |cffe8a080")
            .. string.format(L2("goal %d", "meta %d"), z.needHP5 or 0) .. "|r")
    else
        page.big[1].l:SetText(spiL)
        page.big[2].l:SetText(hp5L)
    end
    page.detail:SetText(string.format(L2("Spirit: base %d, gear/enchants %d, buffs +%d   -   HP5: gear %d, buffs %d",
            "Espírito: base %d, equipamento/encantamentos %d, buffs +%d   -   HP5: equipamento %d, buffs %d"),
        base, math.max(0, spirit - base - pos), pos, gear5, buff5))

    local cats = TRM:VisibleCategories()
    local active = 0
    for _, c in ipairs(cats) do
        local st = state[c.key]
        if st and st.have then active = active + 1 end
    end
    page.head:SetSubtitle(string.format(L2("%d of %d active", "%d de %d ativos"), active, #cats))
    page.toggle:SetSelected(TRM.db.showOptional and true or false)

    page.list.items = Ordered(cats, state)
    page.list:Refresh()
    if #cats == 0 then
        page.empty.buttons[1]:SetShown(not TRM.db.showOptional)
        page.empty:Show()
    else
        page.empty:Hide()
    end
end

-- what the window and the other tabs call
BK.BuildBuffs = BuildBuffs
BK.RefreshBuffs = RefreshBuffs
