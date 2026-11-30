-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local Skin = TRM.Skin
local BK = TRM.BookUI

local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

-------------------------------------------------------------------------------
-- Dungeons page: pick a farm target, see a solo estimate from your own numbers,
-- what's missing, and tips that each carry their author and link.
-------------------------------------------------------------------------------
-- Boss panel content: short readable blocks. Tips are cards (the tip first,
-- the author and video time underneath, a small Link button that opens a copy
-- box only when asked). Mechanics are short lines with one source at the end.

-- One shared "copy this link" box.
local function ShowLink(url, anchor)
    if not BK.linkPopup then
        BK.linkPopup = Skin.Panel("TrollRegenCompanionLinkPopup", UIParent, 380, 56, 0.98)
        BK.linkPopup:SetFrameStrata("TOOLTIP")
        BK.linkPopup:EnableMouse(true)
        local label = Skin.Text(BK.linkPopup, "GameFontNormalSmall")
        label:SetPoint("TOPLEFT", 12, -9)
        label:SetText(L2("Ctrl+C to copy  -  Esc to close", "Ctrl+C para copiar  -  Esc para fechar"))
        local box = CreateFrame("EditBox", nil, BK.linkPopup, "InputBoxTemplate")
        box:SetPoint("BOTTOMLEFT", 16, 9)
        box:SetPoint("BOTTOMRIGHT", -12, 9)
        box:SetHeight(20)
        box:SetAutoFocus(false)
        box:SetFontObject("GameFontHighlightSmall")
        box:SetScript("OnEscapePressed", function() BK.linkPopup:Hide() end)
        box:SetScript("OnEnterPressed", function() BK.linkPopup:Hide() end)
        box:SetScript("OnEditFocusLost", function() BK.linkPopup:Hide() end)
        box:SetScript("OnTextChanged", function(s, user)
            if user then
                s:SetText(s.url)
                s:HighlightText()
            end
        end)
        BK.linkPopup.box = box
        tinsert(UISpecialFrames, "TrollRegenCompanionLinkPopup")
    end
    BK.linkPopup.box.url = url
    BK.linkPopup.box:SetText(url)
    BK.linkPopup:ClearAllPoints()
    BK.linkPopup:SetPoint("BOTTOMRIGHT", anchor, "TOPRIGHT", 0, 4)
    BK.linkPopup:Show()
    BK.linkPopup.box:SetFocus()
    BK.linkPopup.box:HighlightText()
end

-- "Text (3:13-4:00)." -> short text, full text, "3:13-4:00"
local function SplitTip(text)
    local time = text:match("%(([%d:%-, ]+)%)%.?%s*$")
    local body = text
    if time then
        body = text:gsub("%s*%([%d:%-, ]+%)%.?%s*$", "")
        if not body:find("[%.!?]$") then body = body .. "." end
    end
    local short = body
    if #body > 110 then
        local cut = body:find("[%.:] ", 30)
        if cut and cut < 150 then short = body:sub(1, cut) end
    end
    return short, body, time
end

local GOLD_HEX, BRONZE = "ffcc4d", { 0.78, 0.63, 0.38 }

-- Vertical flow inside a scroll frame: headers, lines, tip cards, link rows.
local function NewFlow(content)
    local f = { fs = {}, cards = {}, links = {}, hovers = {}, heads = {}, nfs = 0, ncard = 0, nlink = 0, nhover = 0, nhead = 0, y = 0 }
    function f:Reset()
        for _, x in ipairs(self.heads) do x:Hide() end
        self.nhead = 0
        for _, x in ipairs(self.fs) do x:Hide() end
        for _, c in ipairs(self.cards) do c:Hide() end
        for _, b in ipairs(self.links) do b:Hide() end
        for _, h in ipairs(self.hovers) do h:Hide() end
        self.nfs, self.ncard, self.nlink, self.nhover, self.y = 0, 0, 0, 0, -4
    end
    -- the item's tooltip when the mouse is over the line just written
    -- (shift-click links it in chat)
    function f:ItemHover(fs, itemID)
        self.nhover = self.nhover + 1
        local h = self.hovers[self.nhover]
        if not h then
            h = CreateFrame("Button", nil, content)
            h:SetScript("OnEnter", function(btn)
                GameTooltip:SetOwner(btn, "ANCHOR_RIGHT")
                GameTooltip:SetHyperlink("item:" .. btn.itemID)
                GameTooltip:Show()
            end)
            h:SetScript("OnLeave", GameTooltip_Hide)
            h:SetScript("OnClick", function(btn)
                if IsModifiedClick("CHATLINK") and ChatEdit_InsertLink then
                    local _, link = TRM.API.GetItemInfo(btn.itemID)
                    if link then ChatEdit_InsertLink(link) end
                end
            end)
            self.hovers[self.nhover] = h
        end
        h.itemID = itemID
        h:ClearAllPoints()
        h:SetPoint("TOPLEFT", fs, "TOPLEFT")
        h:SetSize(math.max(20, fs:GetStringWidth()), math.max(12, fs:GetStringHeight()))
        h:Show()
    end
    function f:Width()
        return math.max(120, content:GetWidth() - 12)
    end
    function f:Text(text, font, color, gap, indent)
        self.nfs = self.nfs + 1
        local fs = self.fs[self.nfs]
        if not fs then
            fs = content:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
            fs:SetJustifyH("LEFT")
            -- (1.8.3) drawn from its top: a reused line keeps no old height
            if fs.SetJustifyV then fs:SetJustifyV("TOP") end
            fs:SetSpacing(3)
            self.fs[self.nfs] = fs
        end
        fs:SetFontObject(font or "GameFontHighlight")
        Skin.Restyle(fs, font or "GameFontHighlight")
        -- undo a cut from an earlier use beside a Link button
        fs:SetWordWrap(true)
        if fs.SetMaxLines then fs:SetMaxLines(0) end
        fs:ClearAllPoints()
        -- (1.5.6) a little more air between lines: 5 px unless asked otherwise,
        -- and every gap at least 4 so no two lines touch
        self.y = self.y - math.max(4, gap or 5)
        fs:SetPoint("TOPLEFT", 4 + (indent or 0), self.y)
        fs:SetWidth(self:Width() - (indent or 0))
        fs:SetText(text)
        local c = color or { 0.92, 0.88, 0.78 }
        fs:SetTextColor(c[1], c[2], c[3])
        fs:Show()
        self.y = self.y - fs:GetStringHeight()
        return fs
    end
    -- An accordion section: an icon, the title, a count and a [+]/[-]; a click
    -- folds or opens it (remembered across sessions). Returns true when open,
    -- so the caller writes the section's lines only then.
    function f:Section(key, title, icon, count, foldedByDefault)
        TRM.db.dgFold = TRM.db.dgFold or {}
        local folded = TRM.db.dgFold[key]
        if folded == nil then folded = foldedByDefault and true or false end
        self.nhead = self.nhead + 1
        local h = self.heads[self.nhead]
        if not h then
            h = CreateFrame("Button", nil, content)
            h:SetHeight(26)
            h.bg = h:CreateTexture(nil, "BACKGROUND")
            h.bg:SetAllPoints()
            h.bg:SetTexture(Skin.FLAT)
            h.icon = h:CreateTexture(nil, "ARTWORK")
            h.icon:SetSize(20, 20)
            h.icon:SetPoint("LEFT", 4, 0)
            h.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            h.title = Skin.Text(h, "GameFontNormalLarge")
            h.title:SetPoint("LEFT", h.icon, "RIGHT", 8, 0)
            h.count = Skin.Text(h, "GameFontHighlightSmall")
            h.count:SetPoint("LEFT", h.title, "RIGHT", 8, -1)
            h.chev = Skin.Text(h, "GameFontNormalLarge", nil, "RIGHT")
            h.chev:SetPoint("RIGHT", -8, 0)
            h.line = h:CreateTexture(nil, "ARTWORK")
            h.line:SetTexture(Skin.FLAT)
            h.line:SetHeight(1)
            h.line:SetPoint("BOTTOMLEFT", 2, 0)
            h.line:SetPoint("BOTTOMRIGHT", -2, 0)
            h:SetScript("OnClick", function(btn)
                TRM.db.dgFold[btn.key] = not btn.folded
                if f.onToggle then f.onToggle() end
            end)
            h:SetScript("OnEnter", function(btn) btn.bg:SetVertexColor(1, 0.85, 0.5, 0.10) end)
            h:SetScript("OnLeave", function(btn) btn.bg:SetVertexColor(1, 0.85, 0.5, 0.04) end)
            self.heads[self.nhead] = h
        end
        h.key, h.folded = key, folded
        h.bg:SetVertexColor(1, 0.85, 0.5, 0.04)
        h.line:SetVertexColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3], folded and 0.18 or 0.45)
        h.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        h.title:SetText(title)
        h.title:SetTextColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3])
        h.count:SetText(count and count > 0 and ("|cffa09c92(" .. count .. ")|r") or "")
        h.chev:SetText(folded and "+" or "-")
        h.chev:SetTextColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3])
        self.y = self.y - (self.nhead == 1 and 2 or 12)
        h:ClearAllPoints()
        h:SetPoint("TOPLEFT", 0, self.y)
        h:SetWidth(self:Width() + 6)
        h:Show()
        self.y = self.y - 26 - (folded and 0 or 4)
        return not folded
    end
    function f:Header(text)
        self:Text(text, "GameFontNormalLarge", { Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3] }, 18)
        self.y = self.y - 6
    end
    -- a small wine "Link" button on the line just written
    function f:LinkButton(fs, url)
        self.nlink = self.nlink + 1
        local b = self.links[self.nlink]
        if not b then
            b = Skin.Button(content, "Link", 40, 16, function(btn) ShowLink(btn.url, btn) end,
                L2("Show the link to copy it", "Mostra o link para copiar"))
            self.links[self.nlink] = b
        end
        b.url = url
        -- a line too long for the button beside it is cut to one line with
        -- "...", so the text never runs under the button
        local room = self:Width() - 52
        if fs:GetWidth() > room and fs:GetStringWidth() > room - 4 then
            local before = fs:GetStringHeight()
            fs:SetWidth(room)
            fs:SetWordWrap(false)
            if fs.SetMaxLines then fs:SetMaxLines(1) end
            self.y = self.y + before - fs:GetStringHeight()      -- give back the wrapped lines' space
        end
        b:ClearAllPoints()
        b:SetPoint("LEFT", fs, "LEFT", math.min(fs:GetStringWidth() + 8, room + 8), 0)
        b:Show()
        return b
    end
    -- a tip card: the tip, then "- Author  -  time" and a Link button
    function f:Card(entry)
        self.ncard = self.ncard + 1
        local c = self.cards[self.ncard]
        if not c then
            c = CreateFrame("Frame", nil, content)
            c.bg = c:CreateTexture(nil, "BACKGROUND")
            c.bg:SetAllPoints()
            c.bg:SetTexture(Skin.FLAT)
            c.bg:SetVertexColor(1, 0.9, 0.7, 0.045)
            c.body = c:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
            Skin.Restyle(c.body, "GameFontHighlight")
            c.body:SetJustifyH("LEFT")
            c.body:SetSpacing(2)
            c.body:SetPoint("TOPLEFT", 8, -7)
            c.meta = c:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
            Skin.Restyle(c.meta, "GameFontNormalSmall")
            c.meta:SetJustifyH("LEFT")
            c.meta:SetPoint("TOPLEFT", c.body, "BOTTOMLEFT", 0, -5)
            c.meta:SetTextColor(BRONZE[1], BRONZE[2], BRONZE[3])
            c.link = Skin.Button(c, "Link", 40, 16, function(btn) ShowLink(btn.url, btn) end, L2("Show the link to copy it", "Mostra o link para copiar"))
            c.link:SetPoint("LEFT", c.meta, "RIGHT", 8, 0)
            c:EnableMouse(true)
            c:SetScript("OnEnter", function(self)
                if not self.full or self.full == self.shortText then return end
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:AddLine(self.full, 1, 1, 1, true)
                GameTooltip:Show()
            end)
            c:SetScript("OnLeave", GameTooltip_Hide)
            self.cards[self.ncard] = c
        end
        local short, full, time = SplitTip(entry.text)
        c.full, c.shortText = full, short
        local w = self:Width()
        c:ClearAllPoints()
        self.y = self.y - 5
        c:SetPoint("TOPLEFT", 4, self.y)
        c:SetWidth(w)
        c.body:SetWidth(w - 16)
        c.body:SetText(short ~= full and (short .. L2("  |cffa99b7e(more)|r", "  |cffa99b7e(mais)|r")) or short)
        local s = entry.source
        c.meta:SetText("- " .. (s.author or "?") .. (time and (L2("  -  video ", "  -  vídeo ") .. time) or ""))
        c.link.url = s.url
        local h = 7 + c.body:GetStringHeight() + 5 + math.max(16, c.meta:GetStringHeight()) + 7
        c:SetHeight(h)
        c:Show()
        self.y = self.y - h
    end
    function f:Finish()
        content:SetHeight(math.max(1, -self.y + 10))
    end
    return f
end

local function GradeText(grade, measured)
    local D = TRM.Dungeon
    return string.format("|cff%s%s|r%s", D.COLOR[grade], D.LABEL[grade],
        measured and L2(" |cffaaaaaa(tested)|r", " |cffaaaaaa(testado)|r") or L2(" |cff9c9c9c(estimate)|r", " |cff9c9c9c(estimativa)|r"))
end

local TIP_KINDS = {
    { "tip", "How players beat it", "Interface\\Icons\\INV_Misc_Book_11", "Como os jogadores vencem" },
    { "route", "Getting there", "Interface\\Icons\\INV_Misc_Map_01", "Como chegar" },
    { "consumes", "Consumables", "Interface\\Icons\\INV_Potion_01", "Consumíveis" },
    { "gear", "Gear", "Interface\\Icons\\INV_Chest_Plate06", "Equipamento" },
}

-- section icons on the boss page (the game's own icons)
local ICON = {
    need = "Interface\\Icons\\Spell_Holy_Renew",
    why = "Interface\\Icons\\INV_Misc_Book_09",
    boss = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01",
    spirit = "Interface\\Icons\\Spell_Holy_DivineSpirit",
    loot = "Interface\\Icons\\INV_Misc_Bag_10",
    tries = "Interface\\Icons\\INV_Misc_PocketWatch_01",
    watch = "Interface\\Icons\\INV_Misc_Spyglass_02",
    recipe = "Interface\\Icons\\INV_Scroll_03",
}

local function IsVideoOnly(e)
    return TRM.Dungeon.IsVideo(e)
end

local function RefreshDungeonDetail(page)
    local D = TRM.Dungeon
    local flow = page.flow
    flow:Reset()
    local boss, dungeon
    if BK.dgSelected and BK.bossSelected then boss, dungeon = D:Boss(BK.dgSelected, BK.bossSelected) end
    local det = page.detail
    if not boss then
        det.title:SetText("Pick a boss")
        det.sub:SetText("Choose a dungeon on the left, then a boss.")
        det.grade:SetText("")
        det.targetBtn:Hide()
        det.lootBtn:Hide()
        det.portrait:Hide()
        det.ring:Hide()
        det.badge:Hide()
        flow:Text(L2("Each boss gets a solo check from your own numbers. Set one as your farm target and the regen window shows what's still missing.",
            "Cada chefe ganha uma avaliação de solo com os seus números. Defina um como alvo de farm e a janela de regen mostra o que ainda falta."), nil, nil, 8)
        flow:Finish()
        return
    end
    local key = D.BossKey(dungeon.key, boss.name)
    local p = D:Player()
    local grade, reasons, needs = D:Estimate(boss, p)
    local measured, solos, deaths = D:Measured(key)
    det.title:SetText(boss.name)
    det.title:SetTextColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3])
    local isList = D:IsList(dungeon, boss)
    if isList then
        det.sub:SetText(dungeon.name)
        det.grade:SetText(boss.recipeTab and L2("Recipes of the whole dungeon", "Receitas da masmorra toda")
            or boss.lootChest and L2("Loot chest", "Baú de loot") or L2("Drops from the trash mobs", "Drops dos mobs comuns"))
    else
        det.sub:SetText(string.format(L2("%s  |cff7e7c77|||r  Level %s", "%s  |cff7e7c77|||r  Nível %s"), dungeon.name, boss.level and tostring(boss.level) or "?"))
        det.grade:SetText(GradeText(measured or grade, measured ~= nil))
    end
    local t = TRM.char.farmTarget
    local isTarget = t and t.dungeon == dungeon.key and t.boss == boss.name
    det.targetBtn:SetText(isTarget and "Clear farm target" or "Set as farm target")
    det.targetBtn:Show()
    det.lootBtn:SetShown(#D:LootTable(dungeon, boss) > 0)
    if not D:Portrait(det.portrait, dungeon, boss) then
        det.portrait:SetTexture(dungeon.icon or "Interface\\Icons\\INV_Misc_Map_01")
    end
    det.portrait:Show()
    det.ring:Show()
    det.badge.text:SetText(boss.level and tostring(boss.level) or "?")
    det.badge:SetShown(not isList)
    if BK.lootWin and BK.lootWin:IsShown() then BK.ShowLootWindow(dungeon, boss) end

    -- what's missing: the first thing to read (a list of drops has no grade)
    if isList then needs, reasons, measured = {}, {}, nil end
    if not isList then flow:Section("need", L2("What you need", "O que você precisa"), ICON.need) end
    local parts = {}
    for _, n in ipairs(needs) do
        if not n.info then parts[#parts + 1] = n.text:gsub(" %(.-%)$", "") end
    end
    if isList then
        -- nothing to grade
    elseif #parts == 0 then
        flow:Text(L2("Nothing missing on your numbers.", "Não falta nada nos seus números."), "GameFontHighlightLarge", { 0.4, 0.95, 0.5 }, 4)
    else
        flow:Text(table.concat(parts, "   |cff897a6b-|r   "), "GameFontHighlightLarge", { 1, 0.62, 0.52 }, 4)
    end
    for _, n in ipairs(needs) do
        if n.info then flow:Text(n.text .. L2("  |cff9c9c9c(for reference)|r", "  |cff9c9c9c(para referência)|r"), "GameFontHighlightSmall", { 0.75, 0.7, 0.6 }, 3) end
    end
    if measured then
        flow:Text(string.format(L2("Your tries: |cff3fe08a%d solo|r, |cffff6e5f%d died|r (last 5). They outweigh the estimate.",
            "Suas tentativas: |cff3fe08a%d solo|r, |cffff6e5f%d morte(s)|r (últimas 5). Elas valem mais que a estimativa."), solos, deaths),
            "GameFontHighlightSmall", nil, 6)
    end
    -- the why behind the grade: folded by default (it's the long part)
    if #reasons > 0 and flow:Section("why", L2("Why this grade", "Por que esta nota"), ICON.why, #reasons, true) then
        for _, r in ipairs(reasons) do
            flow:Text("- " .. r, "GameFontHighlightSmall", { 0.80, 0.75, 0.65 }, 4)
        end
    end

    -- (1.9.2) Regen to solo it: you against players who soloed it, with the
    -- numbers their source states. The gap becomes HP5 (1 HP5 = 0.2 hp/s) or
    -- Spirit (this add-on's formula, in combat).
    local solos = not isList and D:SolosFor(boss.name, dungeon.key) or {}
    if #solos > 0 and flow:Section("solo", L2("Regen to solo it", "Regen para solar"), "Interface\\Icons\\Spell_Nature_Rejuvenation", #solos) then
        local p = D:Player()
        local perSpi = p.model and p.model.hpsPerSpiritCombat
        flow:Text(string.format(L2("You now: |cff3fe08a%.1f hp/s|r in combat  (%d Spirit, %d HP5)", "Você agora: |cff3fe08a%.1f hp/s|r em combate  (%d de Espírito, %d de HP5)"),
            p.combatHPS or 0, p.spirit or 0, p.hp5 or 0), "GameFontHighlight", nil, 4)
        for _, s in ipairs(solos) do
            local hps = s.hps or (s.perMin and s.perMin / 60) or nil
            local parts = { s.source.author }
            if s.level then parts[#parts + 1] = string.format(L2("level %s", "nível %s"), tostring(s.level)) end
            if s.spirit then
                parts[#parts + 1] = string.format(L2("%d%s%s Spirit", "%d%s%s de Espírito"), s.spirit,
                    s.spiritMax and ("-" .. s.spiritMax) or "", s.plus and "+" or "")
            end
            if s.hps then parts[#parts + 1] = string.format(L2("%.1f hp/s in combat", "%.1f hp/s em combate"), s.hps) end
            if s.perMin then parts[#parts + 1] = string.format(L2("%s%d HP per minute in combat", "%s%d de vida por minuto em combate"), s.plus and L2("over ", "mais de ") or "", s.perMin) end
            local note = s.note and ("  |cff9c9c9c" .. L2(s.note, s.notePt or s.note) .. "|r") or ""
            local line = flow:Text(table.concat(parts, ", ") .. note, "GameFontHighlightSmall", { 0.85, 0.78, 0.62 }, 3)
            flow:LinkButton(line, s.source.url)
            -- what it takes you to match it
            local gapHps = hps and (hps - (p.combatHPS or 0)) or nil
            local gapSpi = s.spirit and (s.spirit - (p.spirit or 0)) or nil
            if gapHps and gapHps > 0.05 then
                local hp5 = math.ceil(gapHps * 5)
                local spi = perSpi and perSpi > 0 and math.ceil(gapHps / perSpi) or nil
                flow:Text(spi and string.format(L2("To match: +%d HP5, or +%d Spirit", "Para igualar: +%d de HP5, ou +%d de Espírito"), hp5, spi)
                    or string.format(L2("To match: +%d HP5", "Para igualar: +%d de HP5"), hp5), "GameFontHighlightSmall", { 1, 0.62, 0.52 }, 6)
            elseif gapHps then
                flow:Text(L2("Your in-combat regen is already at or above theirs.", "A sua regen em combate já está igual ou acima da deles."), "GameFontHighlightSmall", { 0.4, 0.95, 0.5 }, 6)
            elseif gapSpi and gapSpi > 0 then
                flow:Text(string.format(L2("To match their Spirit: +%d Spirit", "Para igualar o Espírito: +%d de Espírito"), gapSpi), "GameFontHighlightSmall", { 1, 0.62, 0.52 }, 6)
            elseif gapSpi then
                flow:Text(L2("Your Spirit is already at or above theirs.", "O seu Espírito já está igual ou acima do deles."), "GameFontHighlightSmall", { 0.4, 0.95, 0.5 }, 6)
            end
        end
        flow:Text(L2("A reference, not a promise: level, gear, consumables and play count too. Their numbers are what their video or post says.",
            "Uma referência, não uma promessa: nível, equipamento, consumíveis e jogo também contam. Os números são os que o vídeo ou post deles diz."),
            "GameFontDisableSmall", nil, 6)
    end

    -- the boss itself
    local mech = D:MechanicsFor(boss.name)
    if #mech > 0 then
        if flow:Section("boss", L2("The boss", "O chefe"), ICON.boss, #mech) then
            for _, e in ipairs(mech) do flow:Text("- " .. e.text, nil, nil, 4) end
            local s = mech[1].source
            local line = flow:Text(L2("Source: ", "Fonte: ") .. s.author .. L2(", group guide", ", guia de grupo"), "GameFontNormalSmall", BRONZE, 6)
            flow:LinkButton(line, s.url)
            flow.y = flow.y - 4
        end
    end

    -- what players say
    local tips, watch = {}, {}
    for _, e in ipairs(D:TipsFor(boss.name)) do
        if IsVideoOnly(e) then watch[#watch + 1] = e else tips[#tips + 1] = e end
    end
    for _, e in ipairs(D:DungeonTipsFor(dungeon.key)) do
        if IsVideoOnly(e) then watch[#watch + 1] = e else tips[#tips + 1] = e end
    end
    if #tips == 0 then
        if flow:Section("tip", L2("How players beat it", "Como os jogadores vencem"), TIP_KINDS[1][3], 0, true) then
            flow:Text(L2("No player tip for this boss yet.", "Ainda não há dica de jogador para este chefe."), nil, { 0.70, 0.68, 0.62 }, 4)
        end
    else
        local byKind = {}
        for _, e in ipairs(tips) do
            local k = e.kind or "tip"
            byKind[k] = byKind[k] or {}
            table.insert(byKind[k], e)
        end
        for _, kd in ipairs(TIP_KINDS) do
            local list = byKind[kd[1]]
            if list and flow:Section(kd[1], L2(kd[2], kd[4]), kd[3], #list) then
                for _, e in ipairs(list) do flow:Card(e) end
            end
        end
    end

    -- loot worth having
    -- only upgrades over what you wear, of the armor/weapon types switched on
    -- (necks, rings, trinkets and cloaks always pass the type switches)
    -- (1.8.7) up front: only the Spirit / HP5 drops of the armor and weapon
    -- types you use (Options -> Weapons and armor), upgrades first; the whole
    -- loot table is folded below it
    local loot = D:Loot(dungeon, boss)
    local mine = {}
    for _, l in ipairs(loot) do
        local name, link, quality = TRM.API.GetItemInfo(l.id)
        if not name and BK.WaitItem then BK.WaitItem(l.id) end
        local gain, item
        if TRM.ItemUpgradeFor then gain, item = TRM.ItemUpgradeFor(link or ("item:" .. l.id)) end
        -- item data not loaded yet: show it rather than hide a possible upgrade
        if not item or TRM:ItemTypeAllowed(item) then
            mine[#mine + 1] = { l = l, name = name, quality = quality, gain = item and gain or nil, up = item ~= nil and (gain or 0) > 0.05 }
        end
    end
    table.sort(mine, function(a, b)
        if a.up ~= b.up then return a.up end
        return (a.gain or 0) > (b.gain or 0)
    end)
    if #loot > 0 and flow:Section("spirit", L2("Spirit / HP5 loot for you", "Loot de Espírito / HP5 para você"), ICON.spirit, #mine) then
        for _, m in ipairs(mine) do
            local l = m.l
            local hex = "ffffffff"
            if m.quality and TRM.API.GetItemQualityColor then
                local _, _, _, h = TRM.API.GetItemQualityColor(m.quality)
                hex = h or hex
            end
            local stats = {}
            if l.spi > 0 then stats[#stats + 1] = l.spi .. L2(" Spirit", " de Espírito") end
            if l.hp5 > 0 then stats[#stats + 1] = l.hp5 .. " HP5" end
            local tail = ""
            if m.up then
                tail = string.format(L2("  |cffffd100+%.0f over yours|r", "  |cffffd100+%.0f sobre o seu|r"), m.gain)
            elseif m.gain then
                tail = L2("  |cff9c9c9cyou wear better|r", "  |cff9c9c9cvocê usa melhor|r")
            end
            local fs = flow:Text(string.format("%s|c%s%s|r  |cff3fe08a%s|r%s", BK.ItemIconTag(l.id), hex, m.name or ("item " .. l.id), table.concat(stats, ", "), tail), nil, nil, 4)
            flow:ItemHover(fs, l.id)
        end
        if #mine == 0 then
            flow:Text(L2("No Spirit / HP5 drop of the types you use here (Options -> Weapons and armor). All drops are below.",
                "Nenhum drop de Espírito / HP5 dos tipos que você usa aqui (Opções -> Armas e armaduras). Todos os drops estão abaixo."), "GameFontDisableSmall", nil, 3)
        end
    end

    -- (1.9.7) gear-set pieces dropped here (Krol'dok Battlegear): they have no
    -- Spirit, so the regen lists leave them out - here each one says whether
    -- you have it, bind on equip (buy it) or not (farm it), and its price on
    -- the AH now (Spirit Watch). (1.9.8) Below the Spirit loot: a tank set,
    -- with each missing piece's Tank change over what you wear.
    local KNOWN = TRM.Smart and TRM.Smart.KNOWN or {}
    local setHits = {}
    for _, l in ipairs(D:LootTable(dungeon, boss)) do
        local name = TRM.API.GetItemInfo(l.id) or l.name
        for _, si in pairs(KNOWN) do
            for _, pn in ipairs(si.pieces or {}) do
                if name == pn then setHits[#setHits + 1] = { l = l, name = name, si = si } end
            end
        end
    end
    if #setHits > 0 then
        local si = setHits[1].si
        local worn = (TRM.Smart.SetWorn and TRM.Smart:SetWorn(si.name)) or 0
        local pieces = TRM:SWSetPieces("kroldok")
        local byID = {}
        for _, pc in ipairs(pieces or {}) do byID[pc.id] = pc end
        if flow:Section("setpieces", string.format(L2("Tank set: %s", "Set de tanque: %s"), si.name), ICON.loot, #setHits) then
            flow:Text(string.format(L2("You wear %d of %d. 4 pieces: chance on block to heal, doubled in Strongholds and cities.",
                "Você usa %d de %d. 4 peças: chance de curar ao bloquear, dobrada em Strongholds e cidades."), worn, si.total or 5),
                "GameFontHighlightSmall", nil, 3)
            for _, h in ipairs(setHits) do
                local id = h.l.id
                local pc = byID[id]
                local _, link, quality, _, _, _, _, _, _, _, _, _, _, bind = TRM.API.GetItemInfo(id)
                if not link and BK.WaitItem then BK.WaitItem(id) end
                local count = (C_Item and C_Item.GetItemCount) or GetItemCount
                local have = (pc and pc.have) or (count and (count(id, true) or 0) > 0)
                local boe = (pc and pc.boe) or bind == 2
                local hex = "ffffffff"
                if quality and TRM.API.GetItemQualityColor then
                    local _, _, _, hx = TRM.API.GetItemQualityColor(quality)
                    hex = hx or hex
                end
                -- bind on pickup only when the game says so (item data not loaded: nothing said)
                local bindText = boe and L2("  |cff9c9c9c·|r  |cffffd100BoE|r: buyable on the AH", "  |cff9c9c9c·|r  |cffffd100BoE|r: dá para comprar na AH")
                    or (bind == 1 and L2("  |cff9c9c9c·|r  bind on pickup: farm it here", "  |cff9c9c9c·|r  vincula ao pegar: farme aqui")) or ""
                -- (1.9.8) how much a missing piece changes your Tank score
                -- (the item tooltip's Tank line, same weights)
                local tankText = ""
                if link and not have and TRM.SpecCompare then
                    local ok, r = pcall(TRM.SpecCompare.Compare, TRM.SpecCompare, link)
                    for _, row in ipairs(ok and r and r.rows or {}) do
                        if row.key == "prot" and row.pct then
                            local col = row.pct > 0.05 and "ff4cff66" or (row.pct < -0.05 and "ffff5a4c" or "ff9c9c9c")
                            tankText = string.format("  |cff9c9c9c·|r  %s |c%s%+.1f%%|r", L2("Tank", "Tanque"), col, row.pct)
                        end
                    end
                end
                local fs = flow:Text(string.format("%s|c%s%s|r  %s%s%s", BK.ItemIconTag(id), hex, h.name,
                    have and L2("|cff3fe08ayou have it|r", "|cff3fe08avocê tem|r") or L2("|cffffd100missing|r", "|cffffd100falta|r"),
                    bindText, tankText), nil, nil, 4)
                flow:ItemHover(fs, id)
                -- the auction house now, from Spirit Watch
                if boe and not have then
                    local line, r, g, b
                    if pc and pc.price and pc.verdict then
                        line, r, g, b = TRM:SWDealText(pc)
                    elseif pc and pc.price then
                        line = string.format(L2("On the AH now: %s%s (no usual price yet)", "Na AH agora: %s%s (ainda sem preço normal)"),
                            TRM.Money(pc.price), pc.seller and (" · " .. pc.seller) or "")
                    elseif pc and pc.searched then
                        line = L2("Spirit Watch: nobody sells it right now.", "Spirit Watch: ninguém vende agora.")
                    elseif pieces then
                        line = L2("Spirit Watch searches it when you open the auction house (its Krol'dok tab).",
                            "O Spirit Watch procura quando você abre a casa de leilões (aba Krol'dok dele).")
                    else
                        line = L2("Spirit Watch (on, 1.8.5+) shows its price and sellers on the AH.",
                            "O Spirit Watch (ligado, 1.8.5+) mostra o preço e os vendedores na AH.")
                    end
                    local t = flow:Text("      " .. line, "GameFontHighlightSmall", nil, 2)
                    if r then t:SetTextColor(r, g, b) end
                end
            end
            if pieces then
                flow:Text(L2("Sellers, how long they have had it, deposits they lost and an offer: Spirit Watch -> Krol'dok tab.",
                    "Vendedores, há quanto tempo estão com a peça, depósitos perdidos e uma oferta: Spirit Watch -> aba Krol'dok."),
                    "GameFontNormalSmall", BRONZE, 4)
            end
        end
    end

    -- the whole loot table: every drop with its chance. (1.7.0) Recipes have
    -- a section of their own below, folded behind its [+].
    local all, recs = {}, {}
    for _, l in ipairs(D:LootTable(dungeon, boss)) do
        if l.recipe then recs[#recs + 1] = l else all[#all + 1] = l end
    end
    local src = {}
    if _G.ForeverDungeonJournal_NS then src[#src + 1] = "DungeonJournal (Exehn)" end
    if _G.OneForAll and _G.OneForAll.GetDropChance then src[#src + 1] = L2("drop chances: OneForAll (Smoergi)", "chances de drop: OneForAll (Smoergi)") end
    -- (1.8.7) a new key: folded for everyone until opened ([+] remembers it)
    if #all > 0 and flow:Section("allloot", L2("All drops", "Todos os drops"), ICON.loot, #all, true) then
        for _, l in ipairs(all) do
            local name, link, quality = TRM.API.GetItemInfo(l.id)
            if not name and BK.WaitItem then BK.WaitItem(l.id) end
            local hex = "ffffffff"
            if quality and TRM.API.GetItemQualityColor then
                local _, _, _, h = TRM.API.GetItemQualityColor(quality)
                hex = h or hex
            end
            local extra = ""
            if TRM.ItemUpgradeFor then
                local gain, item = TRM.ItemUpgradeFor(link or ("item:" .. l.id))
                if item and gain and gain > 0.05 and TRM:ItemTypeAllowed(item) then
                    extra = string.format(L2("  |cff3fe08a+%.0f score|r", "  |cff3fe08a+%.0f de pontuação|r"), gain)
                end
            end
            local chance = l.chance and string.format("|cffd8c9a3%s%%|r  ",
                l.chance >= 1 and string.format("%.0f", l.chance) or string.format("%.2g", l.chance)) or ""
            local y0 = flow.y
            local fs = flow:Text(string.format("%s%s|c%s%s|r  |cff9c9c9c%s|r%s", chance, BK.ItemIconTag(l.id), hex, name or l.name or ("item " .. l.id),
                l.slot or "", extra), nil, nil, 3)
            -- one line per drop: a long slot is cut, the tooltip has it all
            fs:SetWordWrap(false)
            if fs.SetMaxLines then fs:SetMaxLines(1) end
            local _, size = fs:GetFont()
            flow.y = y0 - 4 - math.max(16, (size or 13) + 3)
            flow:ItemHover(fs, l.id)
        end
        flow:Text(L2("Source: ", "Fonte: ") .. table.concat(src, ", "), "GameFontNormalSmall", BRONZE, 5)
    elseif #all == 0 and #recs == 0 and not (_G.ForeverDungeonJournal_NS or _G.OneForAll) then
        flow:Section("allloot", L2("All drops", "Todos os drops"), ICON.loot)
        flow:Text(L2("Install DungeonJournal or OneForAll to see every drop of this boss here.", "Instale o DungeonJournal ou o OneForAll para ver aqui todos os drops deste chefe."), "GameFontDisableSmall", nil, 4)
    end

    -- recipes: folded by default; each one with what it makes (OneForAll),
    -- the profession and skill, and +score when the item beats what you wear
    if #recs > 0 and flow:Section("recipes", L2("Recipes", "Receitas"), ICON.recipe, #recs, true) then
        local C = TRM.Craft
        for _, l in ipairs(recs) do
            local name = TRM.API.GetItemInfo(l.id)
            if not name and BK.WaitItem then BK.WaitItem(l.id) end
            name = name or l.name or ("item " .. l.id)
            local chance = l.chance and string.format("|cffd8c9a3%s%%|r  ", string.format("%.2g", l.chance)) or ""
            local r = C and C:ForRecipe(l.id)
            local line
            if r and r.e.i then
                local made, mlink, mq = TRM.API.GetItemInfo(r.e.i)
                if not made and BK.WaitItem then BK.WaitItem(r.e.i) end
                local hex = "ffffffff"
                if mq and TRM.API.GetItemQualityColor then
                    local _, _, _, h = TRM.API.GetItemQualityColor(mq)
                    hex = h or hex
                end
                local extra = ""
                if TRM.ItemUpgradeFor then
                    local gain, item = TRM.ItemUpgradeFor(mlink or ("item:" .. r.e.i))
                    if item and gain and gain > 0.05 and TRM:ItemTypeAllowed(item) then
                        extra = string.format(L2("  |cff3fe08a+%.0f score|r", "  |cff3fe08a+%.0f de pontuação|r"), gain)
                    end
                end
                line = string.format("%s%s|cffd8c9a3%s|r  ->  %s|c%s%s|r%s\n|cff9c9c9c%s%s %s|r", chance, BK.ItemIconTag(l.id), name,
                    BK.ItemIconTag(r.e.i), hex, made or r.e.n or ("item " .. r.e.i), extra,
                    C.ProfTag(r.prof), C.ProfName(r.prof), r.e.req and tostring(r.e.req) or "")
            else
                line = string.format("%s%s|cffd8c9a3%s|r  |cff9c9c9c%s|r", chance, BK.ItemIconTag(l.id), name, ((l.slot or ""):gsub("^Recipe, ", "")))
            end
            local fs = flow:Text(line, "GameFontHighlightSmall", { 0.85, 0.82, 0.76 }, 5)
            flow:ItemHover(fs, l.id)
        end
        if not (C and C:Available()) then
            flow:Text(L2("Install OneForAll to see what each recipe makes.", "Instale o OneForAll para ver o que cada receita faz."), "GameFontDisableSmall", nil, 4)
        end
        flow:Text(L2("Source: ", "Fonte: ") .. table.concat(src, ", ") .. (C and C:Available() and L2(", recipes: OneForAll (Smoergi)", ", receitas: OneForAll (Smoergi)") or ""),
            "GameFontNormalSmall", BRONZE, 5)
    end

    -- your tries
    local log = TRM.char.dungeonLog and TRM.char.dungeonLog[key]
    if not flow:Section("tries", L2("Your tries", "Suas tentativas"), ICON.tries, log and #log or 0, not (log and #log > 0)) then
        -- folded
    elseif not log or #log == 0 then
        flow:Text(L2("None yet: fight it and it logs itself (alive = solo, dead = loss).", "Nenhuma ainda: lute com ele e a tentativa fica salva sozinha (vivo = solo, morto = derrota)."), nil, { 0.70, 0.68, 0.62 }, 4)
    else
        for i = 1, math.min(#log, 6) do
            local a = log[i]
            flow:Text(string.format(L2("%s  -  |cff%s%s|r in %s  -  level %d, %d Spirit, %d HP5%s", "%s  -  |cff%s%s|r em %s  -  nível %d, %d de Espírito, %d HP5%s"),
                date(L2("%b %d %H:%M", "%d/%m %H:%M"), a.t or 0),
                a.r == "solo" and "3fe08a" or "ff6a5a", a.r == "solo" and "solo" or L2("died", "morreu"), TRM.FormatTime(a.d or 0),
                a.lvl or 0, a.spi or 0, a.hp5 or 0, a.hps and string.format(", %.1f hp/s", a.hps) or ""), nil, nil, 3)
        end
    end

    -- videos with no written tips: one quiet line each
    if #watch > 0 and flow:Section("watch", L2("Watch", "Assistir"), ICON.watch, #watch, true) then
        for _, e in ipairs(watch) do
            local line = flow:Text(e.source.title or e.source.author, "GameFontHighlightSmall", { 0.8, 0.75, 0.65 }, 4)
            flow:LinkButton(line, e.source.url)
            flow.y = flow.y - 3
        end
    end
    flow:Finish()
end

-- An item's icon as an inline text tag (works before the item is cached).
local function ItemIcon(id)
    local get = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
    return get and get(id) or "Interface\\Icons\\INV_Misc_QuestionMark"
end
function BK.ItemIconTag(id)
    return "|T" .. ItemIcon(id) .. ":16:16:0:0:64:64:5:59:5:59|t "
end

-- The loot table window: every drop of a boss as an item row, with the item's
-- icon in its quality colour, the slot, the drop chance and +score when it
-- beats what you wear. Mouse over: tooltip; shift-click: link; star: wishlist.
local function LootWindow()
    if BK.lootWin then return BK.lootWin end
    local w = Skin.Panel("TRMLootTableWindow", UIParent, 440, 480)
    w:SetPoint("CENTER", 220, 0)
    w:SetFrameStrata("HIGH")
    w:SetToplevel(true)
    w:SetMovable(true)
    w:EnableMouse(true)
    w:RegisterForDrag("LeftButton")
    w:SetScript("OnDragStart", w.StartMoving)
    w:SetScript("OnDragStop", w.StopMovingOrSizing)
    w:SetClampedToScreen(true)
    tinsert(UISpecialFrames, "TRMLootTableWindow")
    w.portrait = w:CreateTexture(nil, "ARTWORK")
    w.portrait:SetSize(46, 46)
    w.portrait:SetPoint("TOPLEFT", 12, -10)
    w.title = Skin.Text(w, "GameFontNormalLarge")
    Skin.TitleFont(w.title, 19)
    w.title:SetTextColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3])
    w.title:SetPoint("TOPLEFT", w.portrait, "TOPRIGHT", 10, -4)
    w.title:SetPoint("RIGHT", -36, 0)
    w.title:SetWordWrap(false)
    w.sub = Skin.Text(w, "GameFontDisableSmall")
    w.sub:SetPoint("TOPLEFT", w.title, "BOTTOMLEFT", 0, -5)
    w.sub:SetPoint("RIGHT", -36, 0)
    local close = Skin.CloseButton(w, function() w:Hide() end)
    close:SetPoint("TOPRIGHT", -8, -8)
    w.list = Skin.List(w, 36, 10, function(parent)
        local r = Skin.ItemRow(parent, 36)
        r.noRightStar = false
        r:SetScript("OnEnter", function(self)
            if not self.itemID then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetHyperlink("item:" .. self.itemID)
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", GameTooltip_Hide)
        r:SetScript("OnClick", function(self)
            if self.itemID and IsModifiedClick("CHATLINK") and ChatEdit_InsertLink then
                local _, link = TRM.API.GetItemInfo(self.itemID)
                if link then ChatEdit_InsertLink(link) end
            end
        end)
        return r
    end, function(r, l)
        r.itemID = l.id
        local name, link, quality = TRM.API.GetItemInfo(l.id)
        r.bar:SetValue(0)
        r.icon:SetTexture(ItemIcon(l.id))
        r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        r.icon:SetDesaturated(false)
        local cr, cg, cb = 0.3, 0.3, 0.3
        if quality and TRM.API.GetItemQualityColor then
            cr, cg, cb = TRM.API.GetItemQualityColor(quality)
        end
        r.iconBorder:SetVertexColor(cr or 0.3, cg or 0.3, cb or 0.3, 1)
        r.left:SetText(name or l.name or ("item " .. l.id))
        r.left:SetTextColor(cr or 1, cg or 1, cb or 1)
        r.sub:SetText(l.slot or "")
        if l.chance then
            r.right:SetText((l.chance >= 1 and string.format("%.0f", l.chance) or string.format("%.2g", l.chance)) .. "%")
        else
            r.right:SetText("|cff9d9d9d?|r")
        end
        local extra = ""
        if not l.recipe and TRM.ItemUpgradeFor then
            local gain, item = TRM.ItemUpgradeFor(link or ("item:" .. l.id))
            if item and gain and gain > 0.05 and TRM:ItemTypeAllowed(item) then
                extra = string.format(L2("|cff3fe08a+%.0f score|r", "|cff3fe08a+%.0f de pontuação|r"), gain)
            end
        end
        r.right2:SetText(extra)
        r:SetStar(l.id)
    end)
    w.list:SetPoint("TOPLEFT", 10, -66)
    w.list:SetPoint("BOTTOMRIGHT", -10, 26)
    w.foot = Skin.Text(w, "GameFontDisableSmall")
    w.foot:SetPoint("BOTTOMLEFT", 12, 8)
    w.foot:SetPoint("RIGHT", -12, 0)
    w:Hide()
    BK.lootWin = w
    return w
end

function BK.ShowLootWindow(dungeon, boss)
    local D = TRM.Dungeon
    local w = LootWindow()
    local list = D:LootTable(dungeon, boss)
    w.title:SetText(boss.name)
    w.sub:SetText(string.format(L2("%s  -  level %s  -  %d drops", "%s  -  nível %s  -  %d drops"), dungeon.name, boss.level and tostring(boss.level) or "?", #list))
    w.portrait:SetShown(D:Portrait(w.portrait, dungeon, boss))
    local src = {}
    if _G.ForeverDungeonJournal_NS then src[#src + 1] = "DungeonJournal (Exehn)" end
    if D:ChanceTable(dungeon, boss) then src[#src + 1] = L2("drop chances: OneForAll (Smoergi)", "chances de drop: OneForAll (Smoergi)") end
    w.foot:SetText(#src > 0 and (L2("Source: ", "Fonte: ") .. table.concat(src, ", ")) or "")
    w.list.items = list
    w.list.offset = 0
    w.list:Refresh()
    w:Show()
    w:Raise()
end

local function BuildDungeons(page)
    -- farm target strip
    page.targetLine = Skin.Text(page, "GameFontHighlight")
    page.targetLine:SetPoint("TOPLEFT", 8, -6)
    page.targetLine:SetPoint("RIGHT", -270, 0)
    page.targetLine:SetWordWrap(false)
    page.clearBtn = Skin.Button(page, "Clear target", 110, 20, function() TRM.Dungeon:SetTarget(nil) end)
    page.clearBtn:SetPoint("TOPRIGHT", -8, -2)

    -- Easy upgrades has its own tab now
    page.easyBtn = Skin.Button(page, "Easy upgrades", 140, 20, function() TRM:OpenBook("upgrades") end,
        L2("Quest rewards (guaranteed) and boss drops near your level that beat what you wear",
            "Recompensas de missão (garantidas) e drops de chefes perto do seu nível que são melhores do que você usa"))
    page.easyBtn:SetPoint("RIGHT", page.clearBtn, "LEFT", -8, 0)

    -- dungeons, lowest level first
    page.dungeons = Skin.List(page, 40, 10, function(parent)
        local r = Skin.ItemRow(parent, 40)
        r.ring = Skin.RingIcon(r.fg, r.icon, 34, 21)
        r:SetScript("OnClick", function(self)
            BK.dgSelected = self.dungeon.key
            BK.bossSelected = nil
            -- open the first boss with written tips (else the first boss),
            -- so the tips the list promises are on screen at once
            local D = TRM.Dungeon
            for _, b in ipairs(self.dungeon.bosses or {}) do
                if D:BossTipCount(b.name) > 0 then BK.bossSelected = b.name break end
            end
            BK.bossSelected = BK.bossSelected or (self.dungeon.bosses[1] and self.dungeon.bosses[1].name)
            TRM:RefreshBook()
        end)
        return r
    end, function(r, d)
        r.dungeon = d
        local sel = d.key == BK.dgSelected
        if r.SetBackdropBorderColor then
            if sel then
                r:SetBackdropBorderColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3], 1)
            else
                r:SetBackdropBorderColor(Skin.ROW_EDGE[1], Skin.ROW_EDGE[2], Skin.ROW_EDGE[3], 1)
            end
        end
        r.bar:SetValue(0)
        r.icon:SetTexture(d.icon or "Interface\\Icons\\INV_Misc_Map_01")
        r.icon:SetDesaturated(false)
        r.iconBorder:SetVertexColor(0, 0, 0, 0)
        local lvl = UnitLevel("player")
        local inRange = lvl >= d.min - 2 and lvl <= d.max
        r.left:SetText((inRange and "|cffffffff" or "|cffc8c0b0") .. d.name .. "|r")
        -- short: levels and bosses; tips only when there are some
        local tips = TRM.Dungeon:TipCount(d)
        -- (1.9.6) trash, recipe and chest lists aren't bosses
        local nb = 0
        for _, b in ipairs(d.bosses or {}) do
            if not (b.trash or b.recipeTab or b.lootChest) then nb = nb + 1 end
        end
        r.sub:SetText(string.format(L2("Level %d-%d  |cff7e7c77|||r  %d bosses%s", "Nível %d-%d  |cff7e7c77|||r  %d chefes%s"), d.min, d.max, nb,
            (tips and tips > 0) and ("  |cff7e7c77|||r  " .. TRM.Dungeon.TipText(tips)) or ""))
        r.right:SetText("")
        r.right2:SetText("")
    end)
    page.dungeons:SetPoint("TOPLEFT", 4, -32)
    page.dungeons:SetPoint("BOTTOMLEFT", 4, 22)
    page.dungeons:SetWidth(250)
    -- (1.9.4) honest footer: the list is short without DungeonJournal
    page.djNote = Skin.Text(page, "GameFontDisableSmall")
    page.djNote:SetPoint("BOTTOMLEFT", 8, 4)
    page.djNote:SetWidth(246)
    page.djNote:SetWordWrap(false)

    -- bosses of the chosen dungeon
    page.bossTitle = Skin.Text(page, "GameFontNormal")
    page.bossTitle:SetPoint("TOPLEFT", 266, -34)
    page.bosses = Skin.List(page, 40, 10, function(parent)
        local r = Skin.ItemRow(parent, 40)
        r.ring = Skin.RingIcon(r.fg, r.icon, 34, 25)
        r:SetScript("OnClick", function(self)
            BK.bossSelected = self.boss.name
            TRM:RefreshBook()
        end)
        return r
    end, function(r, b, index)
        r.boss = b
        local D = TRM.Dungeon
        local grade, measured = D:Grade(BK.dgSelected, b, page.player)
        local sel = b.name == BK.bossSelected
        if r.SetBackdropBorderColor then
            if sel then
                r:SetBackdropBorderColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3], 1)
            else
                r:SetBackdropBorderColor(Skin.ROW_EDGE[1], Skin.ROW_EDGE[2], Skin.ROW_EDGE[3], 1)
            end
        end
        r.bar:SetValue(0)
        r.icon:SetDesaturated(false)
        r.iconBorder:SetVertexColor(0, 0, 0, 0)
        -- the boss's portrait (DungeonJournal); (1.8.3) a skull when none is known
        local dg = D:Find(BK.dgSelected)
        if not (dg and D:Portrait(r.icon, dg, b)) then
            r.icon:SetTexture("Interface\\Icons\\INV_Misc_Bone_HumanSkull_01")
            r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        end
        local isList = D:IsList(dg, b)
        r.icon:SetSize(25, 25)
        local t = TRM.char.farmTarget
        local isTarget = t and t.dungeon == BK.dgSelected and t.boss == b.name
        r.left:SetText(string.format("|cff9c8a66%d.|r  %s%s", index or 0,
            isTarget and "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_8:13|t " or "", b.name))
        if isList then
            -- trash / recipes / a chest: what it is, no solo grade
            r.sub:SetText(b.recipeTab and L2("Recipes of the whole dungeon", "Receitas da masmorra toda")
                or b.lootChest and L2("Loot chest", "Baú de loot")
                or L2("Drops from the trash mobs", "Drops dos mobs comuns"))
            r.right:SetText("")
            r.right2:SetText("")
            return
        end
        local tips = D:BossTipCount(b.name)
        local lvlText = b.level and tostring(b.level)
            or (dg and dg.min and dg.min > 0 and string.format(L2("? (dungeon %d-%d)", "? (masmorra %d-%d)"), dg.min, dg.max))
            or "?"
        r.sub:SetText(string.format(L2("Level %s%s", "Nível %s%s"), lvlText,
            tips > 0 and ("  |cff7e7c77|||r  " .. D.TipText(tips)) or ""))
        r.right:SetText("|cff" .. D.COLOR[grade] .. L2(D.LABEL[grade], D.LABEL_PT[grade]) .. "|r")
        -- real numbers beat the estimate: show the last try
        local log = TRM.char.dungeonLog and TRM.char.dungeonLog[D.BossKey(BK.dgSelected, b.name)]
        local last = log and log[1]
        if last then
            r.right2:SetText(string.format(L2("|cff%s%s|r |cffa09c92%s, %d Spi|r", "|cff%s%s|r |cffa09c92%s, %d de Espírito|r"), last.r == "solo" and "7fd99a" or "d06050",
                last.r == "solo" and L2("soloed", "solado") or L2("died", "morreu"), TRM.FormatTime(last.d or 0), last.spi or 0))
        else
            r.right2:SetText(L2("|cffa09d97estimate|r", "|cffa09d97estimativa|r"))
        end
    end)
    page.bosses:SetPoint("TOPLEFT", 262, -52)
    page.bosses:SetPoint("BOTTOMLEFT", 262, 22)
    page.bosses:SetWidth(290)

    -- the boss: grade, what's missing, mechanics, sourced tips, loot, attempts
    local det = Skin.Inset(page)
    det:SetPoint("TOPLEFT", 562, -32)
    det:SetPoint("BOTTOMRIGHT", -4, 4)
    page.detail = det
    det.portrait = det:CreateTexture(nil, "ARTWORK")
    det.portrait:SetPoint("TOPLEFT", 16, -14)
    -- the portrait in a big gold ring, a level badge on its lower left
    det.ring = Skin.RingIcon(det, det.portrait, 72, 50)
    det.badge = Skin.Badge(det, 24)
    det.badge:SetPoint("CENTER", det.ring, "BOTTOMLEFT", 10, 10)
    det.badge:SetFrameLevel(det:GetFrameLevel() + 5)
    det.title = Skin.Text(det, "GameFontNormalLarge")
    det.title:SetPoint("TOPLEFT", det.portrait, "TOPRIGHT", 22, -2)
    det.title:SetPoint("RIGHT", -10, 0)
    det.title:SetWordWrap(false)
    det.sub = Skin.Text(det, "GameFontDisableSmall")
    det.sub:SetPoint("TOPLEFT", det.title, "BOTTOMLEFT", 0, -4)
    det.sub:SetPoint("RIGHT", -10, 0)
    det.sub:SetWordWrap(false)
    det.grade = Skin.Text(det, "GameFontHighlight")
    det.grade:SetPoint("TOPLEFT", det.sub, "BOTTOMLEFT", 0, -6)
    det.grade:SetPoint("RIGHT", -10, 0)
    det.grade:SetWordWrap(false)
    det.targetBtn = Skin.Button(det, "Set as farm target", 126, 20, function()
        local t = TRM.char.farmTarget
        if t and t.dungeon == BK.dgSelected and t.boss == BK.bossSelected then
            TRM.Dungeon:SetTarget(nil)
        else
            TRM.Dungeon:SetTarget(BK.dgSelected, BK.bossSelected)
        end
    end, L2("Your farm target shows in the regen window with what's still missing,\nand each fight with it is logged here.",
        "O seu alvo de farm aparece na janela de regen com o que ainda falta,\ne cada luta com ele fica salva aqui."))
    -- the buttons sit under the header, so the boss's name gets the whole width
    det.targetBtn:SetPoint("TOPLEFT", det.portrait, "BOTTOMLEFT", -6, -16)
    det.targetBtn:SetPrimary(true)
    -- a gold rule closing the header, fading to the right
    det.rule = det:CreateTexture(nil, "ARTWORK")
    det.rule:SetTexture(Skin.FLAT)
    det.rule:SetHeight(1)
    det.rule:SetPoint("TOPLEFT", det.targetBtn, "BOTTOMLEFT", 0, -8)
    det.rule:SetPoint("RIGHT", det, "RIGHT", -12, 0)
    det.rule:SetVertexColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3], 0.55)
    det.lootBtn = Skin.Button(det, L2("Loot table", "Tabela de loot"), 126, 20, function()
        local D = TRM.Dungeon
        local boss, dungeon = D:Boss(BK.dgSelected, BK.bossSelected)
        if boss then BK.ShowLootWindow(dungeon, boss) end
    end, L2("Every drop of this boss with its icon and drop chance", "Todos os drops deste chefe, com ícone e chance de drop"))
    det.lootBtn:SetPoint("LEFT", det.targetBtn, "RIGHT", 6, 0)
    local scroll = CreateFrame("ScrollFrame", nil, det, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 6, -132)
    scroll:SetPoint("BOTTOMRIGHT", -28, 8)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(300, 10)
    scroll:SetScrollChild(content)
    scroll:SetScript("OnSizeChanged", function(self, w)
        content:SetWidth(w)
        if page:IsShown() then TRM:Safe("dungeon detail", RefreshDungeonDetail, page) end
    end)
    page.scroll = scroll
    page.flow = NewFlow(content)
    page.flow.onToggle = function() TRM:Safe("dungeon detail", RefreshDungeonDetail, page) end

    -- (1.5.8) the old footer note ran into the list's count; the grade line
    -- already says "(estimate)" and the loot section names its sources
    -- a slim scroll bar: no grey arrow buttons, a gold thumb
    local bar = scroll.ScrollBar or (scroll.GetName and scroll:GetName() and _G[scroll:GetName() .. "ScrollBar"])
    if bar then
        for _, k in ipairs({ "ScrollUpButton", "ScrollDownButton" }) do
            local b = bar[k] or (bar.GetName and bar:GetName() and _G[bar:GetName() .. k])
            if b then b:SetAlpha(0); b:EnableMouse(false); b:SetSize(1, 1) end
        end
        local thumb = bar.GetThumbTexture and bar:GetThumbTexture()
        if thumb then
            thumb:SetTexture(Skin.FLAT)
            thumb:SetVertexColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3], 0.55)
            thumb:SetWidth(4)
        end
        bar:SetWidth(6)
    end
end

local function RefreshDungeons(page)
    local D = TRM.Dungeon
    local list = D:List()
    if not BK.dgSelected and #list > 0 then
        local lvl = UnitLevel("player")
        BK.dgSelected = list[1].key
        for _, d in ipairs(list) do
            if lvl >= d.min - 2 and lvl <= d.max then BK.dgSelected = d.key break end
        end
    end
    page.player = D:Player()
    local cur = D:Find(BK.dgSelected)
    if cur and not BK.bossSelected then
        for _, b in ipairs(cur.bosses or {}) do
            if D:BossTipCount(b.name) > 0 then BK.bossSelected = b.name break end
        end
        BK.bossSelected = BK.bossSelected or (cur.bosses[1] and cur.bosses[1].name)
    end

    local name, text = D:TargetLine()
    if name then
        page.targetLine:SetText(L2("|cffffd100Farm target:|r ", "|cffffd100Alvo de farm:|r ") .. name .. "  -  " .. text)
        page.clearBtn:Show()
    else
        page.targetLine:SetText(L2("|cffffd100Farm target:|r |cff9c9c9cnone - pick a boss and press Set as farm target|r",
            "|cffffd100Alvo de farm:|r |cff9c9c9cnenhum - escolha um chefe e clique em Definir como alvo de farm|r"))
        page.clearBtn:Hide()
    end

    page.dungeons.items = list
    page.dungeons:Refresh()
    if _G.ForeverDungeonJournal_NS then
        page.djNote:SetText("")
    else
        page.djNote:SetText(string.format(L2("Only %d dungeons: turn on DungeonJournal to see them all",
            "Só %d masmorras: ative o DungeonJournal para ver todas"), #list))
    end
    local d = D:Find(BK.dgSelected)
    page.bossTitle:SetText(d and (d.name .. L2("  |cff9c9c9clvl ", "  |cff9c9c9cnível ") .. d.min .. "-" .. d.max .. "|r") or "")
    page.bosses.items = d and d.bosses or {}
    page.bosses:Refresh()
    RefreshDungeonDetail(page)
end

-- what the window and the other tabs call
BK.BuildDungeons = BuildDungeons
BK.RefreshDungeons = RefreshDungeons
BK.ShowLink = ShowLink
BK.NewFlow = NewFlow
