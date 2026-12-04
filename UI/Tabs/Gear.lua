-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local Skin = TRM.Skin
local BK = TRM.BookUI
local SuffixRoll, SUFFIX_NAMES, pages = BK.SuffixRoll, BK.SUFFIX_NAMES, BK.pages
local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

-------------------------------------------------------------------------------
-- Gear page
-------------------------------------------------------------------------------
local selectedSlot = 1

local function GearToggle(page, label, w, key, tip)
    local b = Skin.Button(page, label, w, 18, function()
        local g = TRM:GearSettings()
        g[key] = not g[key]
        TRM.gearIndex = nil
        TRM:RefreshGearTab()
    end, tip)
    b.key = key
    return b
end

local function GearRowTooltip(self)
    local it = self.item
    if not it then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if it.static then
        -- the game doesn't know this item yet: show our stored tooltip
        local r, g, b = 0, 0.44, 0.87
        if TRM.API.GetItemQualityColor then r, g, b = TRM.API.GetItemQualityColor(it.quality or 3) end
        GameTooltip:AddLine(it.name, r, g, b)
        if it.bind == 1 then GameTooltip:AddLine(L2("Binds when picked up", "Vinculado quando coletado"), 1, 1, 1) end
        GameTooltip:AddDoubleLine(_G[it.known.loc or ""] or "", it.armorType or "", 1, 1, 1, 1, 1, 1)
        if it.armor > 0 then GameTooltip:AddLine(it.armor .. L2(" Armor", " de Armadura"), 1, 1, 1) end
        for _, st in ipairs({ { "str", L2("Strength", "de Força") }, { "agi", L2("Agility", "de Agilidade") }, { "sta", L2("Stamina", "de Vigor") }, { "spi", L2("Spirit", "de Espírito") } }) do
            if (it[st[1]] or 0) > 0 then GameTooltip:AddLine("+" .. it[st[1]] .. " " .. st[2], 1, 1, 1) end
        end
        if it.hitPct > 0 then GameTooltip:AddLine(string.format(L2("Equip: Improves your chance to hit by %s%%.", "Equipado: Aumenta em %s%% a sua chance de acerto."), it.hitPct), 0.12, 1, 0) end
        if it.hp5 > 0 then GameTooltip:AddLine(string.format(L2("Equip: Restores %s health per 5 sec.", "Equipado: Restaura %s de vida a cada 5 segundos."), it.hp5), 0.12, 1, 0) end
        if it.reqLevel > 0 then GameTooltip:AddLine(L2("Requires Level ", "Requer nível ") .. it.reqLevel, 1, 1, 1) end
        GameTooltip:AddLine(L2("(Your game hasn't been sent this item yet; stats from our item list.)",
            "(O seu jogo ainda não recebeu este item; atributos da nossa lista de itens.)"), 0.6, 0.6, 0.6, true)
    else
        GameTooltip:SetHyperlink("item:" .. it.id)
    end
    GameTooltip:AddLine(" ")
    if it.source then
        GameTooltip:AddDoubleLine(L2("Source", "Fonte"), TRM.Translate(it.source), 1, 0.82, 0, 1, 1, 1)
    end
    GameTooltip:AddDoubleLine(TRM:ScoreName(), string.format("%.1f", it.score or 0), 1, 0.82, 0, 1, 1, 1)
    local kind = TRM.SourceKind(it)
    for _, d in ipairs(TRM.GEAR_FROM) do
        if d[1] == kind then GameTooltip:AddDoubleLine(L2("Comes from", "Vem de"), L2(d[2], d[3]), 1, 0.82, 0, 1, 1, 1) end
    end
    local parts = {}
    if (it.dps or 0) > 0 then parts[#parts + 1] = string.format("%.1f DPS (x%.1f)", it.dps, TRM:Weights().dps) end
    if it.spi > 0 then parts[#parts + 1] = it.spi .. L2(" Spi", " de Espírito") end
    if it.hp5 > 0 then parts[#parts + 1] = it.hp5 .. " HP5 (= " .. it.hp5 * 2 .. L2(" Spi)", " de Espírito)") end
    if it.sta > 0 then parts[#parts + 1] = it.sta .. L2(" Sta", " de Vigor") end
    if it.str > 0 then parts[#parts + 1] = it.str .. L2(" Str", " de Força") end
    if it.agi > 0 then parts[#parts + 1] = it.agi .. L2(" Agi", " de Agilidade") end
    if (it.hit or 0) + (it.hitPct or 0) > 0 then parts[#parts + 1] = L2("Hit", "Acerto") end
    -- (1.9.9) the tank stats the Spirit + Tank score counts
    if (it.armor or 0) > 0 then parts[#parts + 1] = it.armor .. L2(" Armor", " de Armadura") end
    if (it.def or 0) > 0 then parts[#parts + 1] = it.def .. L2(" Def", " de Defesa") end
    if (it.dodgePct or 0) > 0 then parts[#parts + 1] = it.dodgePct .. L2("% Dodge", "% de Esquiva") end
    if (it.parryPct or 0) > 0 then parts[#parts + 1] = it.parryPct .. L2("% Parry", "% de Aparar") end
    if (it.blockPct or 0) > 0 then parts[#parts + 1] = it.blockPct .. L2("% Block", "% de Bloqueio") end
    if (it.blockValue or 0) > 0 then parts[#parts + 1] = it.blockValue .. L2(" Block value", " de valor de bloqueio") end
    GameTooltip:AddLine(table.concat(parts, ", "), 0.7, 0.7, 0.7, true)
    if it.estimated then
        GameTooltip:AddLine(L2("No required level (likely a quest reward): level shown is the item level.",
            "Sem nível exigido (provavelmente uma recompensa de missão): o nível mostrado é o nível do item."), 0.6, 0.6, 0.6, true)
    end
    GameTooltip:AddLine(L2("|cffffd100Left-click:|r make this the slot's target", "|cffffd100Clique esquerdo:|r tornar este item o alvo do espaço"), 1, 1, 1)
    GameTooltip:AddLine(L2("|cffffd100Right-click:|r ", "|cffffd100Clique direito:|r ")
        .. (it.hidden and L2("unhide", "mostrar de novo") or L2("hide this item", "esconder este item")), 1, 1, 1)
    GameTooltip:Show()
end

local function BuildGear(page)
    page.summary = Skin.Text(page, "GameFontHighlightSmall")
    page.summary:SetPoint("TOPLEFT", 8, -6)
    page.summary:SetPoint("RIGHT", -8, 0)
    page.summary2 = Skin.Text(page, "GameFontDisableSmall")
    page.summary2:SetPoint("TOPLEFT", 8, -20)
    page.summary2:SetPoint("RIGHT", -8, 0)

    page.slots = {}
    for i, slot in ipairs(TRM.Slots) do
        local r = Skin.BarRow(page, 20)
        r:SetPoint("TOPLEFT", 32, -40 - (i - 1) * 22)
        r:SetWidth(212)
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(20, 20)
        r.icon:SetPoint("RIGHT", r, "LEFT", -3, 0)
        r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        r.slotIndex = i
        r:SetScript("OnClick", function(self)
            selectedSlot = self.slotIndex
            TRM:RefreshGearTab()
        end)
        page.slots[i] = r
    end

    -- sort buttons
    local sortLabel = Skin.Text(page, "GameFontNormalSmall")
    sortLabel:SetPoint("TOPLEFT", 262, -44)
    sortLabel:SetText("Sort:")
    sortLabel:SetWidth(48)       -- Sort: / Filter: / Show: share one column
    page.sortBtns = {}
    local prev = sortLabel
    for _, def in ipairs(TRM.GEAR_SORTS) do
        local b = Skin.Button(page, def[2], def[1] == "bind" and 76 or 58, 18, function()
            TRM:GearSettings().sort = def[1]
            TRM:RefreshGearTab()
        end)
        b:SetPoint("LEFT", prev, "RIGHT", 4, 0)
        b.key = def[1]
        page.sortBtns[#page.sortBtns + 1] = b
        prev = b
    end
    page.raidBtn = GearToggle(page, "Raids", 54, "raids", L2("Show raid loot (MC, Onyxia, ZG, BWL, AQ, Naxx, world bosses)",
        "Mostrar o loot de raid (MC, Onyxia, ZG, BWL, AQ, Naxx, chefes mundiais)"))
    page.raidBtn:SetPoint("LEFT", prev, "RIGHT", 10, 0)
    -- filter toggles
    page.toggles = {
        GearToggle(page, "Hide above level", 112, "hideAbove", L2("Only list items you can use now", "Listar só os itens que você já pode usar")),
        GearToggle(page, "HP5 gear", 70, "hp5", L2("Include HP5 items (1 HP5 counts as 2 Spirit)", "Incluir itens com HP5 (1 de HP5 vale 2 de Espírito)")),
        GearToggle(page, "Show hidden", 86, "showHidden", L2("Show items you hid (right-click to unhide)", "Mostrar os itens que você escondeu (clique direito para mostrar de novo)")),
    }
    local filterLabel = Skin.Text(page, "GameFontNormalSmall")
    filterLabel:SetPoint("TOPLEFT", 262, -70)
    filterLabel:SetWidth(48)
    filterLabel:SetText(L2("Filter:", "Filtro:"))
    page.toggles[1]:SetPoint("LEFT", filterLabel, "RIGHT", 4, 0)
    page.toggles[2]:SetPoint("LEFT", page.toggles[1], "RIGHT", 4, 0)
    page.toggles[3]:SetPoint("LEFT", page.toggles[2], "RIGHT", 4, 0)
    page.typesBtn = Skin.Button(page, "Types...", 64, 18, function()
        if TRM.OpenOptions then
            local cur = BK.book.current       -- (1.9.5) back to this tab when the options close
            BK.book:Hide()             -- the options panel opens underneath otherwise
            TRM:OpenOptions("weapons", cur)
        end
    end, L2("Choose which weapon and armor types are listed (Options -> Troll Regen Companion -> Weapons and armor)",
        "Escolha quais tipos de arma e de armadura aparecem (Opções -> Troll Regen Companion -> Armas e armaduras)"))
    page.typesBtn:SetPoint("LEFT", page.toggles[3], "RIGHT", 4, 0)
    page.autoBtn = Skin.Button(page, "Best for level", 104, 18, function()
        local slot = TRM.Slots[selectedSlot]
        TRM:GearSettings().targets[slot.key] = nil
        TRM:RefreshGearTab()
    end, L2("Clear your pick for this slot and use the best item for your level", "Desfaz a sua escolha neste espaço e usa o melhor item para o seu nível"))
    page.autoBtn:SetPoint("LEFT", page.typesBtn, "RIGHT", 4, 0)
    -- armor types at a glance: Cloth / Leather / Mail / Plate, any mix
    page.armorBar = BK.ArmorToggles(page)
    -- on its own line: next to the toggles it ran past the window's edge
    page.armorBar:SetPoint("TOPLEFT", 262, -90)

    -- (1.9.9) where the items come from, and the score: Spirit + Tank or Regen
    local fromLabel = Skin.Text(page, "GameFontNormalSmall")
    fromLabel:SetPoint("TOPLEFT", 262, -114)
    fromLabel:SetWidth(48)
    fromLabel:SetText(L2("From:", "Fonte:"))
    page.fromBtns = {}
    prev = fromLabel
    for _, d in ipairs(TRM.GEAR_FROM) do
        local b = Skin.Button(page, L2(d[2], d[3]), d[1] == "boe" and 70 or 56, 18, function()
            TRM:GearSettings().from = d[1]
            TRM:RefreshGearTab()
        end, L2(d[4], d[5]))
        b:SetPoint("LEFT", prev, "RIGHT", 4, 0)
        b.key = d[1]
        page.fromBtns[#page.fromBtns + 1] = b
        prev = b
    end
    page.tankBtn = Skin.Button(page, L2("Spirit + Tank", "Espírito + Tanque"), 112, 18, function()
        TRM.db.scoreTank = not TRM:ScoreTank()
        TRM:InvalidateScores()
        if TRM.RefreshBook then TRM:RefreshBook() else TRM:RefreshGearTab() end
    end, L2("On: the score counts Spirit and HP5 first, then the tank stats (Stamina, armor, Defense, dodge, parry, block) by your Tank weights. Off: your Regen weights only. Used by every list, target and upgrade.",
        "Ligado: a pontuação conta Espírito e HP5 primeiro, depois os atributos de tanque (Vigor, armadura, Defesa, esquiva, aparar, bloqueio) pelos seus pesos de tanque. Desligado: só os seus pesos de regeneração. Vale para todas as listas, alvos e melhorias."))
    page.tankBtn:SetPoint("LEFT", prev, "RIGHT", 10, 0)

    page.items = Skin.List(page, 36, 9, function(parent)
        local r = Skin.ItemRow(parent, 36)
        -- (1.8.6) right-click here hides the item; the star stays on its own button
        r.noRightStar = true
        r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        r:SetScript("OnEnter", GearRowTooltip)
        r:SetScript("OnLeave", GameTooltip_Hide)
        r:SetScript("OnClick", function(self, mouse)
            local it = self.item
            if not it then return end
            if IsModifiedClick("CHATLINK") and it.link and ChatEdit_InsertLink then
                ChatEdit_InsertLink(it.link)
                return
            end
            -- (2.3.1) ctrl-click tries the item on
            if IsModifiedClick("DRESSUP") and DressUpItemLink then
                DressUpItemLink(it.link or ("item:" .. it.id))
                return
            end
            local g = TRM:GearSettings()
            local slot = TRM.Slots[selectedSlot]
            if mouse == "RightButton" then
                g.hidden[it.id] = not g.hidden[it.id] or nil
                if g.targets[slot.key] == it.id then g.targets[slot.key] = nil end
            else
                g.targets[slot.key] = (g.targets[slot.key] ~= it.id) and it.id or nil
            end
            TRM:RefreshGearTab()
            GearRowTooltip(self)
        end)
        return r
    end, function(r, item)
        r.item = item
        r:SetStar(item.id)
        local lvl = UnitLevel("player")
        r.bar:SetValue((item.score or 0) / (page.maxScore or 1))
        if item.hidden then
            r.bar:SetStatusBarColor(0.3, 0.3, 0.3, 0.12)
        elseif item.id == page.targetId then
            r.bar:SetStatusBarColor(0.95, 0.75, 0.2, 0.28)
        elseif item.level <= lvl then
            r.bar:SetStatusBarColor(Skin.ACCENT[1], Skin.ACCENT[2], Skin.ACCENT[3], 0.16)
        else
            r.bar:SetStatusBarColor(0.4, 0.4, 0.4, 0.12)
        end
        local qr, qg, qb, hex = 1, 1, 1, "ffffffff"
        if TRM.API.GetItemQualityColor then
            local cr, cg, cb, h = TRM.API.GetItemQualityColor(item.quality or 1)
            if cr then qr, qg, qb = cr, cg, cb end
            hex = h or hex
        end
        if item.hidden then hex = "ff777777" end
        r.icon:SetTexture(item.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        r.icon:SetDesaturated(item.hidden and true or false)
        r.iconBorder:SetVertexColor(qr, qg, qb, 1)
        local mark = item.id == page.targetId and "|TInterface\\RaidFrame\\ReadyCheck-Ready:14|t " or ""
        r.left:SetText(string.format("%s|c%s%s|r", mark, hex, item.name or "?"))
        -- detail line: level (grey when above you), where it comes from, armor type
        local lvColor = item.level <= lvl and "ffffffff" or "ffff6060"
        local parts = { string.format(L2("|c%slvl %s%d|r", "|c%snível %s%d|r"), lvColor, item.estimated and "~" or "", item.level) }
        if item.source then
            parts[#parts + 1] = "|cffc8a060" .. item.source .. "|r"
        else
            -- (1.9.9) no source in our list: (2.2.0) what TRC's item database says
            local kind = TRM.SourceKind(item)
            for _, d in ipairs(TRM.GEAR_FROM) do
                if d[1] == kind and kind ~= "other" then parts[#parts + 1] = "|cffc8a060" .. L2(d[2], d[3]) .. "|r" end
            end
        end
        if item.armorType == "Mail" or item.armorType == "Leather" then parts[#parts + 1] = TRM.Translate(item.armorType) end
        if item.hidden then parts[#parts + 1] = L2("hidden", "escondido") end
        r.sub:SetText(table.concat(parts, "  -  "))
        r.right:SetText(string.format("|cffffd100%.0f|r", item.score or 0))
        local stats = {}
        if (item.dps or 0) > 0 then stats[#stats + 1] = string.format("%.1f dps", item.dps) end
        stats[#stats + 1] = "|cff3fe08a" .. item.spi .. L2(" spi|r", " de Espírito|r")
        if item.hp5 > 0 then stats[#stats + 1] = "|cff3fe08a" .. item.hp5 .. " hp5|r" end
        if (item.sta or 0) > 0 then stats[#stats + 1] = item.sta .. L2(" sta", " de Vigor") end
        if (item.def or 0) > 0 then stats[#stats + 1] = item.def .. L2(" def", " de Defesa") end
        r.right2:SetText(table.concat(stats, "  "))
    end)
    page.items:SetPoint("TOPLEFT", 262, -138)
    page.items:SetPoint("BOTTOMRIGHT", -8, 104)

    page.notes = Skin.Text(page, "GameFontHighlightSmall")
    page.notes:SetPoint("TOPLEFT", page.items, "BOTTOMLEFT", 0, -20)
    page.notes:SetPoint("RIGHT", -10, 0)
    page.notes:SetJustifyV("TOP")
    page.notes:SetHeight(80)
    page.notes:SetSpacing(4)
    -- (2.3.1) one line each, never wrapped (the last one was lost); the mouse-over has the full text
    page.notes:SetWordWrap(false)
    Skin.HoverText(page.notes)

    -- (2.3.1) the list is empty (strict filters): say so and what to do
    page.empty = Skin.Text(page, "GameFontHighlight", nil, "CENTER")
    page.empty:SetPoint("CENTER", page.items, "CENTER", 0, 0)
    page.empty:SetWidth(380)
    page.empty:SetTextColor(Skin.BEIGE_DIM[1], Skin.BEIGE_DIM[2], Skin.BEIGE_DIM[3])
    page.empty:Hide()
end

-- (1.8.6) The score formula from the weights really in use, so a change in
-- Options or /trm weight shows here; "your weights" when any differs.
-- (1.9.9) The score's name, for labels: Spirit + Tank, or Regen.
function TRM:ScoreName()
    return self:ScoreTank() and L2("Spirit + Tank score", "Pontuação Espírito + Tanque")
        or L2("Regen warrior score", "Pontuação de regen do guerreiro")
end

function TRM:ScoreFormulaText()
    local w = self:Weights()
    local pt = TRM.db and TRM.db.lang == "pt"
    local function N(v)
        local s = string.format("%.2f", v):gsub("0+$", ""):gsub("%.$", "")
        return pt and s:gsub("%.", ",") or s
    end
    local function Term(v, en, ptName)
        if (v or 0) <= 0 then return nil end
        local name = pt and ptName or en
        return v == 1 and name or (N(v) .. "x " .. name)
    end
    local tw = self:ScoreTank() and self:TankWeights()
    if tw then
        local parts = {}
        for _, s in ipairs({
            { "spi", "Spirit", "Espírito" }, { "hp5", "HP5", "HP5" }, { "sta", "Sta", "Vigor" }, { "armor", "Armor", "Armadura" },
            { "def", "Def", "Defesa" }, { "agi", "Agi", "Agilidade" }, { "str", "Str", "Força" },
        }) do
            parts[#parts + 1] = Term(tw[s[1]], s[2], s[3])
        end
        if (tw.dodgePct or 0) + (tw.parryPct or 0) + (tw.blockPct or 0) + (tw.blockValue or 0) > 0 then
            parts[#parts + 1] = L2("dodge/parry/block", "esquiva/aparar/bloqueio")
        end
        local text = L2("Spirit + Tank score = ", "Pontuação Espírito + Tanque = ") .. table.concat(parts, " + ")
        if (w.dps or 0) > 0 then
            text = text .. L2(", weapons + ", ", armas + ") .. N(w.dps) .. "x DPS"
        end
        return text .. L2(" (Options -> Tank weights)", " (Opções -> Pesos de tanque)")
    end
    local parts = {}
    for _, t in ipairs({
        { w.spi, "Spirit", "Espírito" }, { w.hp5, "HP5", "HP5" }, { w.sta, "Sta", "Vigor" },
        { w.str, "Str", "Força" }, { w.agi, "Agi", "Agilidade" }, { w.def, "Def", "Defesa" },
    }) do
        parts[#parts + 1] = Term(t[1], t[2], t[3])
    end
    if (w.hit or 0) > 0 or (w.crit or 0) > 0 or (w.hitPct or 0) > 0 or (w.critPct or 0) > 0 then
        parts[#parts + 1] = L2("hit/crit", "acerto/crítico")
    end
    local text = L2("Score = ", "Pontuação = ") .. table.concat(parts, " + ")
    if (w.dps or 0) > 0 then
        text = text .. L2(", weapons + ", ", armas + ") .. N(w.dps) .. "x DPS"
    end
    local custom = false
    for k, v in pairs(self.db.weights or {}) do
        if TRM.DEFAULT_WEIGHTS[k] and v ~= TRM.DEFAULT_WEIGHTS[k] then custom = true end
    end
    return text .. (custom and L2("  |cffffd100(your weights)|r", "  |cffffd100(seus pesos)|r") or "") .. " (/trm weight)"
end

function TRM:RefreshGearTab()
    local page = pages.gear
    if not page or not page:IsShown() then
        return
    end
    self:Safe("gear tab", TRM.RefreshGearTabUnsafe, self)
end

-- Which equipped weapon types belong to each weapon row, and a stand-in icon.
local ROW_LOCS = {
    OneHand = { INVTYPE_WEAPON = true, INVTYPE_WEAPONMAINHAND = true },
    TwoHand = { INVTYPE_2HWEAPON = true },
    SecondaryHand = { INVTYPE_WEAPON = true, INVTYPE_WEAPONOFFHAND = true },
    Shield = { INVTYPE_SHIELD = true },
}
local ROW_ICONS = {
    OneHand = "Interface\\Icons\\INV_Sword_04",
    TwoHand = "Interface\\Icons\\INV_Sword_39",
    SecondaryHand = "Interface\\Icons\\INV_Sword_05",
    Shield = "Interface\\Icons\\INV_Shield_06",
}

function TRM:RefreshGearTabUnsafe()
    local page = pages.gear
    local g = self:GearSettings()
    local level = UnitLevel("player")
    local _, waiting = self:BuildGearIndex()
    local equipped, total = self:EquippedSpirit()
    local spirit = self:GetSpirit()
    local m = self:Current()
    -- (2.3.1) built with L2: it was English only
    page.summary:SetText(string.format(L2("Spirit from gear: |cff3fe08a%d|r    Total Spirit: |cffffffff%d|r    Combat regen: |cffffffff%s|r per minute",
        "Espírito do equipamento: |cff3fe08a%d|r    Espírito total: |cffffffff%d|r    Regen em combate: |cffffffff%s|r por minuto"),
        total, spirit, TRM.FormatNumber(m.combatPerMin)))
    local status = ""
    if TRM.Scanner then
        local pct, found, done = TRM.Scanner:Progress()
        if not done then
            status = string.format(L2("|cffffd100Scanning game data: %d%% (%d found)|r   ", "|cffffd100Lendo os dados do jogo: %d%% (%d encontrados)|r   "), pct, found)
        elseif waiting > 0 then
            status = string.format(L2("|cffffd100loading %d item names...|r   ", "|cffffd100carregando %d nomes de itens...|r   "), waiting)
        end
    end
    page.summary2:SetText(status .. self:ScoreFormulaText())

    for _, b in ipairs(page.sortBtns) do b:SetSelected(b.key == g.sort) end
    for _, b in ipairs(page.fromBtns) do b:SetSelected(b.key == (g.from or "all")) end
    page.tankBtn:SetSelected(self:ScoreTank())
    for _, b in ipairs(page.toggles) do b:SetSelected(g[b.key] and true or false) end
    page.raidBtn:SetSelected(g.raids and true or false)

    for i, slot in ipairs(TRM.Slots) do
        local r = page.slots[i]
        local eq = equipped[slot.key]
        local best = self:BestForSlot(slot, level, true)
        local bestScore = best and best.score or 0
        r.bar:SetValue(bestScore > 0 and math.min(1, eq.score / bestScore) or (eq.score > 0 and 1 or 0))
        if i == selectedSlot then
            r.bar:SetStatusBarColor(0.95, 0.75, 0.2, 0.55)
        elseif bestScore > eq.score + 0.5 then
            r.bar:SetStatusBarColor(0.55, 0.09, 0.12, 0.75)
        else
            r.bar:SetStatusBarColor(Skin.ACCENT[1], Skin.ACCENT[2], Skin.ACCENT[3], 0.45)
        end
        r.left:SetText(TRM.Translate(slot.label) .. (g.targets[slot.key] and " |TInterface\\RaidFrame\\ReadyCheck-Ready:11|t" or ""))
        -- Weapon rows share an inventory slot: only show the equipped item's
        -- icon when it is that kind of weapon, else the row's best item, greyed.
        local tex = GetInventoryItemTexture("player", slot.inv)
        if tex and ROW_LOCS[slot.key] then
            local link = GetInventoryItemLink("player", slot.inv)
            local GetInstant = GetItemInfoInstant or (C_Item and C_Item.GetItemInfoInstant)
            local loc = link and GetInstant and select(4, GetInstant(link))
            if not (loc and ROW_LOCS[slot.key][loc]) then tex = nil end
        end
        local shown = tex or (best and best.icon) or ROW_ICONS[slot.key]
        r.icon:SetTexture(shown or "Interface\\PaperDoll\\UI-Backpack-EmptySlot")
        r.icon:SetDesaturated(not tex)
        local up = bestScore > eq.score + 0.5 and string.format("  |cffffd100(+%.0f)|r", bestScore - eq.score) or ""
        r.right:SetText(string.format("%.0f / %.0f%s", eq.score, bestScore, up))
    end

    local slot = TRM.Slots[selectedSlot]
    local best, nextUp, manual = self:BestForSlot(slot, level, true)
    page.targetId = best and best.id
    local list = self:GearList(slot, true)
    local maxScore = 1
    for _, it in ipairs(list) do if (it.score or 0) > maxScore then maxScore = it.score end end
    page.maxScore = maxScore
    page.items.items = list
    page.items:Refresh()
    -- (2.3.1)
    page.empty:SetText(L2("Nothing in this slot with the current filters.\nLoosen them: turn off \"Hide above level\", pick From: All, or add armor types.",
        "Nada neste espaço com os filtros atuais.\nAfrouxe-os: desligue \"Esconder acima do nível\", escolha Fonte: Todos ou inclua tipos de armadura."))
    page.empty:SetShown(#list == 0)
    page.autoBtn:SetSelected(not manual)

    local notes = {}
    if best then
        notes[#notes + 1] = string.format(L2("|cff3fe08aTarget now%s:|r %s (score %.0f, %d spi%s, lvl %s%d)%s",
                "|cff3fe08aAlvo agora%s:|r %s (pontuação %.0f, %d de Espírito%s, nível %s%d)%s"),
            manual and L2(" (your pick)", " (sua escolha)") or "", best.name, best.score or 0, best.spi,
            best.hp5 > 0 and (", " .. best.hp5 .. " hp5") or "", best.estimated and "~" or "", best.level,
            best.source and ("  |cffb4ab98" .. best.source .. "|r") or "")
    end
    if nextUp then
        notes[#notes + 1] = string.format(L2("|cffffd100Next upgrade:|r %s (score %.0f, lvl %s%d)",
            "|cffffd100Próxima melhoria:|r %s (pontuação %.0f, nível %s%d)"), nextUp.name,
            self:ItemScore(nextUp), nextUp.estimated and "~" or "", nextUp.level)
    end
    local roll = SuffixRoll(slot.key, level)
    if roll then
        notes[#notes + 1] = string.format(L2("|cffffd100Spirit suffixes:|r %s  ->  |cff3fe08a%s Spirit|r on this slot at your level",
            "|cffffd100Sufixos de Espírito:|r %s  ->  |cff3fe08a%s de Espírito|r neste espaço no seu nível"),
            SUFFIX_NAMES, roll)
    end
    local ench = TRM.Guide.Enchants[slot.key]
    if ench then
        local parts = {}
        for _, e in ipairs(ench) do parts[#parts + 1] = string.format("%s +%d", e[1], e[2]) end
        notes[#notes + 1] = L2("|cffb4ab98Enchants:|r ", "|cffb4ab98Encantamentos:|r ") .. table.concat(parts, ", ")
    end
    page.notes:SetText(table.concat(notes, "\n"))
end

-- what the window and the other tabs call
BK.BuildGear = BuildGear
