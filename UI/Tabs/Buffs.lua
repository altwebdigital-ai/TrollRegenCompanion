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
        -- (2.5.1) MetaGoblin's level 25 Troll warrior ("I Think I've Broken WoW Forever...", YouTube,
        -- 19 Nov 2026): his character sheet at 8:28 shows Spirit 61, HP5 183; he pulls 6-8 mobs of his level
        GameTooltip:AddLine(L2("- MetaGoblin (video, 19 Nov): level 25 Troll warrior, Spirit 61 + HP5 183, pulls 6-8 mobs of his level.",
            "- MetaGoblin (vídeo, 19 nov): guerreiro Troll nível 25, Espírito 61 + HP5 183, puxa 6-8 mobs do nível dele."), 0.8, 0.8, 0.8, true)
        local function Match(mg)
            if not mg then return end
            GameTooltip:AddDoubleLine(L2("  His combat regen / yours", "  Regen em combate dele / sua"),
                string.format("%.1f / %.1f hp/s", mg.target, mg.mine), 0.8, 0.8, 0.8,
                mg.mine >= mg.target and 0.3 or 1, mg.mine >= mg.target and 1 or 0.6, 0.3)
            if mg.mine < mg.target then
                GameTooltip:AddDoubleLine(L2("  To match him", "  Para igualar"),
                    string.format(L2("+%d Spirit or +%d HP5", "+%d Espírito ou +%d HP5"), mg.addSpi or 0, mg.addHP5 or 0),
                    0.8, 0.8, 0.8, 1, 1, 1)
            end
        end
        Match(page.meta and page.meta.mg)
        -- (2.5.2) KallTorak: "How I turned my Troll Warrior into a health regen god" (YouTube, c-epowtr3r8):
        -- at 17:16 his own regen meter shows 37.1 hp/s in combat, 117.6 out of combat (level 60, Alcaz Prison)
        GameTooltip:AddLine(L2("- KallTorak (video, level 60, Alcaz Prison): his regen meter shows 37.1 hp/s in combat, 117.6 out of combat.",
            "- KallTorak (vídeo, nível 60, Alcaz Prison): o medidor dele mostra 37,1 hp/s em combate, 117,6 fora de combate."), 0.8, 0.8, 0.8, true)
        Match(page.meta and page.meta.kt)
        GameTooltip:AddLine(L2("Spirit regen stops in combat for 10 s after Bloodrage; HP5 keeps ticking.",
            "A regen de Espírito para por 10 s depois do Bloodrage; o HP5 continua."), 0.6, 0.6, 0.6, true)
    end
end

local function ToggleOptional()
    TRM.db.showOptional = not TRM.db.showOptional
    TRM:MarkBuffsDirty()
    TRM:ScanBuffs()
    TRM:OnBuffsChanged()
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
        r.icon = Skin.Icon(r, 22)
        r.icon:SetPoint("LEFT", 2, 0)
        r.icon:EnableMouse(false)
        r.label = Skin.RoleText(r, "body")
        r.label:SetPoint("LEFT", r.icon, "RIGHT", Skin.GAP, 0)
        r.label:SetWidth(NAME_W)
        r.label:SetWordWrap(false)
        r.status = Skin.RoleText(r, "small")
        r.status:SetPoint("LEFT", r.label, "RIGHT", Skin.GAP, 0)
        r.status:SetPoint("RIGHT", r, "RIGHT", -Skin.GAP, 0)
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
        return r
    end, function(r, cat)
        local state = TRM.buffState
        r.cat = cat
        local s = state[cat.key]
        local on = s and s.have
        r.icon.tex:SetTexture((s and s.auras[1] and s.auras[1].icon) or cat.icon)
        r.icon.tex:SetDesaturated(not on)
        r.label:SetText(cat.label .. (cat.optional and L2(" |cffa09c92(optional)|r", " |cffa09c92(opcional)|r") or ""))
        -- the word carries the state (never colour alone); canon colours only
        if on and s.auras[1] then
            local a = s.auras[1]
            local left = (a.expires and a.expires > 0) and (L2(" - ", " - faltam ") .. TRM.FormatTime(a.expires - GetTime()) .. L2(" left", "")) or ""
            r.status:SetText(L2("|cff3fe08aActive:|r ", "|cff3fe08aAtivo:|r ") .. a.name .. left)
        elseif on then
            r.status:SetText(L2("|cff3fe08aActive|r ", "|cff3fe08aAtivo|r ") .. (cat.note or ""))
        else
            local best = TRM:BestOption(cat)
            r.status:SetText(L2("|cffff6e62Missing|r", "|cffff6e62Faltando|r") .. (best and ("  ->  " .. best[1] .. " |cffa09c92(" .. TRM.Translate(best[3]) .. ")|r") or ""))
        end
    end)
    page.list:SetAllPoints(sec.content)
    sec:TakeFooter(page.list)
    page.empty = Skin.EmptyState(sec.content, nil, nil, {
        { "Show optional", "Mostrar opcionais", ToggleOptional },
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
    page.bloodrage.text:SetText(BAD_HEX .. "Bloodrage|r  " .. L2("turns off ALL Spirit regen for 10 sec after each cast, before or mid pull. Only HP5 keeps ticking.",
        "desliga TODA a regen de Espírito por 10 segundos depois de cada uso, antes ou no meio da luta. Só o HP5 continua curando."))
    page.empty.buttons[1]:SetText(L2("Show optional", "Mostrar opcionais"))
    page.empty:SetTitle("No buffs to track at your level.", "Nenhum buff para acompanhar no seu nível.")
    page.empty:Set("Spirit buffs, foods and elixirs show up here as you level.",
        "Buffs, comidas e elixires de Espírito aparecem aqui conforme você sobe de nível.")
end

local function RefreshBuffs(page)
    ApplyLanguage(page)
    TRM:ScanBuffs()
    local state = TRM.buffState
    local cats = TRM:VisibleCategories()
    local spirit, base, pos = TRM:GetSpirit()
    local hp5, gear5, buff5 = TRM:GetHP5()
    local m = TRM:Current()
    page.big[1].v:SetText(tostring(spirit))
    page.big[2].v:SetText(tostring(hp5))
    page.big[3].v:SetText(string.format("|cff3fe08a+%.1f|r", pos * m.hpsPerSpiritCombat))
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
    -- (2.5.1) the reference players in the same formula as yours: MetaGoblin's
    -- sheet (Spirit 61, HP5 183); KallTorak's measured 37.1 hp/s in combat (his meter, level 60)
    local mine = m and m.combatHPS
    local function Ref(rs, rh, measured)
        local okM, target = true, measured
        if not measured then okM, target = pcall(function() return TRM:Model(rs, rh).combatHPS end) end
        if not (okM and TRM.IsNumber(target) and TRM.IsNumber(mine)) then return nil end
        local needS = TRM:SpiritForHPS(target, hp5)
        local needH = TRM:HP5ForHPS(target, spirit)
        return { target = target, mine = mine,
            addSpi = needS and math.max(0, needS - spirit) or nil, addHP5 = needH and math.max(0, needH - hp5) or nil }
    end
    page.meta = { mg = Ref(61, 183), kt = Ref(nil, nil, 37.1) }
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
