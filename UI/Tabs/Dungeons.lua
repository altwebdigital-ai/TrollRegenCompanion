-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local Skin = TRM.Skin
local BK = TRM.BookUI

local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

-------------------------------------------------------------------------------
-- Dungeons page, two columns. Left: an accordion of dungeons (search, "My
-- level"), one open at a time, its bosses indented under it. Right: the boss
-- card (grade, one "missing" line, loot with your Spirit/HP5 items first) and
-- a Details view (why this grade, mechanics, tips, recipes, sources).
-------------------------------------------------------------------------------
-- Details content: short readable blocks. Tips are cards (the tip first, the
-- author and video time underneath, a small Link button that opens a copy box
-- only when asked). Mechanics are short lines with one source at the end.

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

local BRONZE = { 0.78, 0.63, 0.38 }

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
                elseif IsModifiedClick("DRESSUP") and DressUpItemLink then      -- (2.3.1) Ctrl-click: try it on
                    local _, link = TRM.API.GetItemInfo(btn.itemID)
                    if link then DressUpItemLink(link) end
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

-------------------------------------------------------------------------------
-- (2.2.0) Two columns. Left: the dungeons, each opening in place to show its
-- bosses (one open at a time), a name filter and a "My level" switch. Right:
-- the chosen boss as one card - icon, name, grade, one line of what's
-- missing, its loot (your Spirit / HP5 picks first) - and Details for the
-- rest (why this grade, the boss, player tips, recipes, your tries, sources).
-------------------------------------------------------------------------------
local LEFT_W = 300              -- the dungeon column
local ROW_H = 36
local LOOT_H = 34
local INDENT = 18               -- boss rows sit under their dungeon
local MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local DIM = "|cffa09c92"

local function GradeText(grade, measured)
    local D = TRM.Dungeon
    return string.format("|cff%s%s|r%s", D.COLOR[grade], L2(D.LABEL[grade], D.LABEL_PT[grade] or D.LABEL[grade]),
        measured and L2(" |cffaaaaaa(tested)|r", " |cffaaaaaa(testado)|r") or L2(" |cff9c9c9c(estimate)|r", " |cff9c9c9c(estimativa)|r"))
end

local function HexRGB(hex)
    return tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255
end

-- A texture cut to a circle (the same mask the talent buttons use); false
-- on a client without mask textures (the ring still hides the corners).
local function Round(owner, tex)
    if not (owner.CreateMaskTexture and tex.AddMaskTexture) then return false end
    local m = owner:CreateMaskTexture()
    m:SetTexture(MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    m:SetAllPoints(tex)
    tex:AddMaskTexture(m)
    return true
end

local TIP_KINDS = {
    { "tip", "How players beat it", "Interface\\Icons\\INV_Misc_Book_11", "Como os jogadores vencem" },
    { "route", "Getting there", "Interface\\Icons\\INV_Misc_Map_01", "Como chegar" },
    { "consumes", "Consumables", "Interface\\Icons\\INV_Potion_01", "Consumíveis" },
    { "gear", "Gear", "Interface\\Icons\\INV_Chest_Plate06", "Equipamento" },
}

-- section icons in Details (the game's own icons)
local ICON = {
    why = "Interface\\Icons\\INV_Misc_Book_09",
    boss = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01",
    loot = "Interface\\Icons\\INV_Misc_Bag_10",
    tries = "Interface\\Icons\\INV_Misc_PocketWatch_01",
    watch = "Interface\\Icons\\INV_Misc_Spyglass_02",
    recipe = "Interface\\Icons\\INV_Scroll_03",
    source = "Interface\\Icons\\INV_Misc_Note_01",
    solo = "Interface\\Icons\\Spell_Nature_Rejuvenation",
}

-- An item's icon (works before the item is cached).
local function ItemIcon(id)
    local get = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
    return get and get(id) or "Interface\\Icons\\INV_Misc_QuestionMark"
end
function BK.ItemIconTag(id)
    return "|T" .. ItemIcon(id) .. ":16:16:0:0:64:64:5:59:5:59|t "
end

local function QualityHex(quality)
    if quality and TRM.API.GetItemQualityColor then
        local r, g, b, h = TRM.API.GetItemQualityColor(quality)
        return h or "ffffffff", r or 1, g or 1, b or 1
    end
    return "ffffffff", 1, 1, 1
end

-- the selected boss (or nil) and its dungeon
local function Selected()
    local D = TRM.Dungeon
    local d = BK.dgSelected and D:Find(BK.dgSelected)
    if not d then return nil, nil end
    local b = BK.bossSelected and D:Boss(d.key, BK.bossSelected)
    return b, d
end

-- the boss shown when a dungeon is picked: the first one with written tips,
-- else the first real boss, else the first entry
local function FirstBoss(d)
    local D = TRM.Dungeon
    for _, b in ipairs(d.bosses or {}) do
        if D:BossTipCount(b.name) > 0 then return b.name end
    end
    for _, b in ipairs(d.bosses or {}) do
        if not D:IsList(d, b) then return b.name end
    end
    return d.bosses and d.bosses[1] and d.bosses[1].name or nil
end

local function BossCount(d)
    local n = 0
    for _, b in ipairs(d.bosses or {}) do
        if not (b.trash or b.recipeTab or b.lootChest) then n = n + 1 end
    end
    return n
end

-------------------------------------------------------------------------------
-- Details: everything that isn't in the short card, in folding sections
-------------------------------------------------------------------------------
local function RefreshDetails(page)
    local D = TRM.Dungeon
    local flow = page.flow
    flow:Reset()
    local boss, dungeon = Selected()
    if not dungeon then flow:Finish() return end
    local isList = boss and D:IsList(dungeon, boss)

    if boss and not isList then
        local key = D.BossKey(dungeon.key, boss.name)
        local p = page.player or D:Player()
        local grade, reasons, needs = D:Estimate(boss, p)
        local measured, solos, deaths = D:Measured(key)
        -- why this grade: open the first time (it's what Details is for)
        if flow:Section("why", L2("Why this grade", "Por que esta nota"), ICON.why, #reasons) then
            flow:Text(GradeText(measured or grade, measured ~= nil), "GameFontHighlight", nil, 2)
            for _, r in ipairs(reasons) do flow:Text("- " .. r, "GameFontHighlightSmall", { 0.80, 0.75, 0.65 }, 4) end
            for _, n in ipairs(needs) do
                if n.info then flow:Text("- " .. n.text, "GameFontHighlightSmall", { 0.75, 0.7, 0.6 }, 4) end
            end
            if measured then
                flow:Text(string.format(L2("Your tries: |cff3fe08a%d solo|r, |cffff6e5f%d died|r (last 5). They outweigh the estimate.",
                    "Suas tentativas: |cff3fe08a%d solo|r, |cffff6e5f%d morte(s)|r (últimas 5). Elas valem mais que a estimativa."), solos, deaths),
                    "GameFontHighlightSmall", nil, 6)
            end
        end

        -- (1.9.2) Regen to solo it: you against players who soloed it, with
        -- the numbers their source states
        local list = D:SolosFor(boss.name, dungeon.key)
        if #list > 0 and flow:Section("solo", L2("Regen to solo it", "Regen para solar"), ICON.solo, #list) then
            local perSpi = p.model and p.model.hpsPerSpiritCombat
            flow:Text(string.format(L2("You now: |cff3fe08a%.1f hp/s|r in combat  (%d Spirit, %d HP5)", "Você agora: |cff3fe08a%.1f hp/s|r em combate  (%d de Espírito, %d de HP5)"),
                p.combatHPS or 0, p.spirit or 0, p.hp5 or 0), "GameFontHighlight", nil, 4)
            for _, s in ipairs(list) do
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
            flow:Text(L2("A reference, not a promise: level, gear, consumables and play count too.",
                "Uma referência, não uma promessa: nível, equipamento, consumíveis e jogo também contam."), "GameFontDisableSmall", { Skin.BEIGE_DIM[1] + 0.15, Skin.BEIGE_DIM[2] + 0.15, Skin.BEIGE_DIM[3] + 0.15 }, 6)      -- (2.3.1)
        end

        -- the boss itself (mechanics, with their source)
        local mech = D:MechanicsFor(boss.name)
        if #mech > 0 and flow:Section("boss", L2("The boss", "O chefe"), ICON.boss, #mech) then
            for _, e in ipairs(mech) do flow:Text("- " .. e.text, nil, nil, 4) end
            local s = mech[1].source
            local line = flow:Text(L2("Source: ", "Fonte: ") .. s.author .. L2(", group guide", ", guia de grupo"), "GameFontNormalSmall", BRONZE, 6)
            flow:LinkButton(line, s.url)
            flow.y = flow.y - 4
        end
    end

    -- what players say (the boss's tips and the dungeon's)
    local tips, watch = {}, {}
    for _, e in ipairs(boss and D:TipsFor(boss.name) or {}) do
        if D.IsVideo(e) then watch[#watch + 1] = e else tips[#tips + 1] = e end
    end
    for _, e in ipairs(D:DungeonTipsFor(dungeon.key)) do
        if D.IsVideo(e) then watch[#watch + 1] = e else tips[#tips + 1] = e end
    end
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

    -- (1.9.7) gear-set pieces dropped here (Krol'dok Battlegear): owned or
    -- not, bind on equip (buy it) or not (farm it), the AH price (Spirit Watch)
    local loot = boss and D:LootTable(dungeon, boss) or {}
    local KNOWN = TRM.Smart and TRM.Smart.KNOWN or {}
    local setHits = {}
    for _, l in ipairs(loot) do
        local name = TRM.API.GetItemInfo(l.id) or l.name
        for _, si in pairs(KNOWN) do
            for _, pn in ipairs(si.pieces or {}) do
                if name == pn then setHits[#setHits + 1] = { l = l, name = name, si = si } end
            end
        end
    end
    if #setHits > 0 and flow:Section("setpieces", string.format(L2("Tank set: %s", "Set de tanque: %s"), setHits[1].si.name), ICON.loot, #setHits) then
        local si = setHits[1].si
        local worn = (TRM.Smart.SetWorn and TRM.Smart:SetWorn(si.name)) or 0
        local pieces = TRM.SWSetPieces and TRM:SWSetPieces("kroldok")
        local byID = {}
        for _, pc in ipairs(pieces or {}) do byID[pc.id] = pc end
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
            local hex = QualityHex(quality)
            local bindText = boe and L2("  |cff9c9c9c·|r  |cffffd100BoE|r: buyable on the AH", "  |cff9c9c9c·|r  |cffffd100BoE|r: dá para comprar na AH")
                or (bind == 1 and L2("  |cff9c9c9c·|r  bind on pickup: farm it here", "  |cff9c9c9c·|r  vincula ao pegar: farme aqui")) or ""
            local fs = flow:Text(string.format("%s|c%s%s|r  %s%s", BK.ItemIconTag(id), hex, h.name,
                have and L2("|cff3fe08ayou have it|r", "|cff3fe08avocê tem|r") or L2("|cffffd100missing|r", "|cffffd100falta|r"), bindText), nil, nil, 4)
            flow:ItemHover(fs, id)
            if boe and not have and pc and pc.price then
                local line, r, g, b
                if pc.verdict and TRM.SWDealText then
                    line, r, g, b = TRM:SWDealText(pc)
                else
                    line = string.format(L2("On the AH now: %s", "Na AH agora: %s"), TRM.Money(pc.price))
                end
                local t = flow:Text("      " .. line, "GameFontHighlightSmall", nil, 2)
                if r then t:SetTextColor(r, g, b) end
            end
        end
    end

    -- recipes: each with what it makes, its profession and +score
    local recs = {}
    for _, l in ipairs(loot) do
        if l.recipe then recs[#recs + 1] = l end
    end
    if #recs > 0 and flow:Section("recipes", L2("Recipes", "Receitas"), ICON.recipe, #recs, true) then
        local C = TRM.Craft
        for _, l in ipairs(recs) do
            local name = TRM.API.GetItemInfo(l.id)
            if not name and BK.WaitItem then BK.WaitItem(l.id) end
            name = name or l.name or ("item " .. l.id)
            local r = C and C.ForRecipe and C:ForRecipe(l.id)
            local line
            if r and r.e and r.e.i then
                local made, _, mq = TRM.API.GetItemInfo(r.e.i)
                if not made and BK.WaitItem then BK.WaitItem(r.e.i) end
                line = string.format("%s|cffd8c9a3%s|r  ->  %s|c%s%s|r\n|cff9c9c9c%s%s %s|r", BK.ItemIconTag(l.id), name,
                    BK.ItemIconTag(r.e.i), (QualityHex(mq)), made or r.e.n or ("item " .. r.e.i),
                    C.ProfTag(r.prof), C.ProfName(r.prof), r.e.req and tostring(r.e.req) or "")
            else
                line = string.format("%s|cffd8c9a3%s|r", BK.ItemIconTag(l.id), name)
            end
            local fs = flow:Text(line, "GameFontHighlightSmall", { 0.85, 0.82, 0.76 }, 5)
            flow:ItemHover(fs, l.id)
        end
    end

    -- your tries
    if boss and not isList then
        local log = TRM.char.dungeonLog and TRM.char.dungeonLog[D.BossKey(dungeon.key, boss.name)]
        if flow:Section("tries", L2("Your tries", "Suas tentativas"), ICON.tries, log and #log or 0, not (log and #log > 0)) then
            if not log or #log == 0 then
                flow:Text(L2("None yet: fight it solo and it logs itself (alive = solo, dead = loss).",
                    "Nenhuma ainda: lute solo com ele e fica salvo sozinho (vivo = solo, morto = derrota)."), nil, { 0.70, 0.68, 0.62 }, 4)
            else
                for i = 1, math.min(#log, 6) do
                    local a = log[i]
                    flow:Text(string.format(L2("%s  -  |cff%s%s|r in %s  -  level %d, %d Spirit, %d HP5%s", "%s  -  |cff%s%s|r em %s  -  nível %d, %d de Espírito, %d HP5%s"),
                        date(L2("%b %d %H:%M", "%d/%m %H:%M"), a.t or 0),
                        a.r == "solo" and "3fe08a" or "ff6a5a", a.r == "solo" and "solo" or L2("died", "morreu"), TRM.FormatTime(a.d or 0),
                        a.lvl or 0, a.spi or 0, a.hp5 or 0, a.hps and string.format(", %.1f hp/s", a.hps) or ""), nil, nil, 3)
                end
            end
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

    -- where the numbers come from
    if flow:Section("sources", L2("Sources", "Fontes"), ICON.source, nil, true) then
        local lv = D:LevelText(dungeon)
        flow:Text((lv and (dungeon.levelFrom == "gameArea"
                and string.format(L2("Levels: the game's group finder, for all of %s.", "Níveis: o localizador de grupos do jogo, para todo o %s."), dungeon.area or "")
                or dungeon.levelFrom == "game"
                and L2("Levels: the game's group finder.", "Níveis: o localizador de grupos do jogo.")
                or L2("Levels: TRC's dungeon notes (DungeonJournal, wowcalc.net).", "Níveis: notas de masmorras do TRC (DungeonJournal, wowcalc.net)."))
            or L2("Levels: not known (no source has them yet).", "Níveis: desconhecidos (nenhuma fonte tem ainda).")), "GameFontHighlightSmall", nil, 3)
        if boss then flow:Text(D:LootSourceText(dungeon, boss), "GameFontHighlightSmall", nil, 3) end
        flow:Text(L2("Bosses of the classic dungeons: the NPCs that drop items there in TRC's item database (wowsims).",
            "Chefes das masmorras clássicas: os NPCs que dropam itens ali no banco de itens do TRC (wowsims)."), "GameFontDisableSmall", { Skin.BEIGE_DIM[1] + 0.15, Skin.BEIGE_DIM[2] + 0.15, Skin.BEIGE_DIM[3] + 0.15 }, 4)      -- (2.3.1)
    end
    flow:Finish()
end

-------------------------------------------------------------------------------
-- The card: header, one line of what's missing, the loot, two buttons
-------------------------------------------------------------------------------
-- loot rows: your Spirit / HP5 picks first (upgrades first), then the rest
-- of the drops by measured chance; recipes live in Details
local function LootRows(dungeon, boss)
    local D = TRM.Dungeon
    local rows, mine = {}, {}
    for _, l in ipairs(D:Loot(dungeon, boss)) do mine[l.id] = l end
    for _, l in ipairs(D:LootTable(dungeon, boss)) do
        if not l.recipe then
            local name, link, quality = TRM.API.GetItemInfo(l.id)
            if not name and BK.WaitItem then BK.WaitItem(l.id) end
            local e = { id = l.id, name = name or l.name, link = link, quality = quality, slot = l.slot,
                chance = l.chance, seen = l.seen, kills = l.kills }
            local m = mine[l.id]
            if m then
                local gain, item
                if TRM.ItemUpgradeFor then
                    local ok, g, it = pcall(TRM.ItemUpgradeFor, link or ("item:" .. l.id))
                    if ok then gain, item = g, it end
                end
                -- item data not loaded yet: shown rather than hide a possible upgrade
                if not item or TRM:ItemTypeAllowed(item) then
                    e.spi, e.hp5 = m.spi, m.hp5
                    e.gain = item and type(gain) == "number" and gain > 0.05 and gain or nil
                    e.mine = true
                end
            end
            rows[#rows + 1] = e
        end
    end
    table.sort(rows, function(a, b)
        if (a.mine and 1 or 0) ~= (b.mine and 1 or 0) then return a.mine == true end
        if a.mine then
            if (a.gain or 0) ~= (b.gain or 0) then return (a.gain or 0) > (b.gain or 0) end
            return (a.spi or 0) + (a.hp5 or 0) * 2 > (b.spi or 0) + (b.hp5 or 0) * 2
        end
        if (a.chance or -1) ~= (b.chance or -1) then return (a.chance or -1) > (b.chance or -1) end
        return a.id < b.id
    end)
    return rows
end

local function ChanceText(l)
    if not l.chance then return "" end
    local pct = l.chance >= 1 and string.format("%.0f", l.chance) or string.format("%.2g", l.chance)
    return pct .. "% |cff9d9d9d(" .. (l.seen or 0) .. "/" .. (l.kills or 0) .. ")|r"
end

local function RefreshCard(page)
    local D = TRM.Dungeon
    local card = page.card
    local boss, dungeon = Selected()
    card.needTip = nil
    card.detailsBtn:SetText(BK.dgDetails and L2("Back to loot", "Voltar ao loot") or L2("Details", "Detalhes"))
    card.lootTitle:SetText(L2("Loot", "Loot"))

    if not dungeon then
        card.portrait:SetTexture(D.MAP_ICON)
        card.title:SetText(L2("Pick a dungeon", "Escolha uma masmorra"))
        card.sub:SetText(L2("Open one on the left, then pick a boss.", "Abra uma à esquerda e escolha um chefe."))
        card.badge:Hide()
        card.miss:SetText("")
        card.loot.items = {}
        card.loot:Refresh()
        card.lootCount:SetText("")
        card.empty:SetText("")
        card.targetBtn:SetText(L2("Set as farm target", "Definir como alvo de farm"))      -- (2.3.1)
        card.targetBtn:Disable()
        card.detailsBtn:Disable()
        card.scroll:Hide()
        card.loot:Show()
        return
    end
    card.detailsBtn:Enable()
    local lv = D:LevelText(dungeon)
    if not boss then
        -- a dungeon with nothing picked (or no bosses in the data)
        card.portrait:SetTexture(D:Icon(dungeon))
        card.title:SetText(dungeon.name)
        local n = BossCount(dungeon)
        card.sub:SetText((lv and (L2("Lvl ", "Nív ") .. lv .. "  ·  ") or "")
            .. (n > 0 and string.format(L2("%d bosses", "%d chefes"), n) or L2("no bosses in TRC's data yet", "nenhum chefe nos dados do TRC ainda")))
        card.badge:Hide()
        card.miss:SetText(n > 0 and L2("Pick a boss on the left.", "Escolha um chefe à esquerda.") or "")
        card.miss:SetTextColor(Skin.BEIGE_DIM[1], Skin.BEIGE_DIM[2], Skin.BEIGE_DIM[3])
        card.loot.items = {}
        card.loot:Refresh()
        card.lootCount:SetText("")
        card.empty:SetText("")
        card.targetBtn:SetText(L2("Set as farm target", "Definir como alvo de farm"))      -- (2.3.1) text in both branches
        card.targetBtn:Disable()
    else
        local icon, waitId = D:BossIcon(dungeon, boss)
        if waitId and BK.WaitItem then BK.WaitItem(waitId) end
        card.portrait:SetTexture(icon)
        card.title:SetText(D.DisplayName(boss))      -- (2.3.1)
        local isList = D:IsList(dungeon, boss)
        local where = dungeon.name
        if isList then
            card.sub:SetText(where)
        elseif boss.level then
            card.sub:SetText(where .. "  ·  " .. L2("Lvl ", "Nív ") .. boss.level)
        else
            card.sub:SetText(where .. (lv and ("  ·  " .. L2("dungeon lvl ", "masmorra nív ") .. lv) or ""))
        end
        if isList then
            card.badge:Hide()
            card.miss:SetText(boss.lootChest and L2("A loot chest: no grade.", "Um baú de loot: sem nota.")
                or boss.recipeTab and L2("Recipes of the whole dungeon.", "Receitas da masmorra toda.")
                or L2("Trash and rare mobs: no grade.", "Mobs comuns e raros: sem nota."))
            card.miss:SetTextColor(Skin.BEIGE_DIM[1], Skin.BEIGE_DIM[2], Skin.BEIGE_DIM[3])
        else
            local p = page.player
            local grade, reasons, needs = D:Estimate(boss, p)
            local measured = D:Measured(D.BossKey(dungeon.key, boss.name))
            local g = measured or grade
            card.badge.dot:SetTexture(D.DOT[g])
            card.badge.text:SetText("|cff" .. D.COLOR[g] .. L2(D.LABEL[g], D.LABEL_PT[g] or D.LABEL[g]) .. "|r  "
                .. DIM .. (measured and L2("tested", "testado") or L2("estimate", "estimativa")) .. "|r")
            local r, gg, b = HexRGB(D.COLOR[g])
            card.badge:SetBackdropBorderColor(r, gg, b, 0.8)
            card.badge:SetWidth(card.badge.text:GetStringWidth() + 34)
            card.badge:Show()
            local parts = {}
            for _, n in ipairs(needs) do
                if not n.info then parts[#parts + 1] = (n.text:gsub(" %(.-%)$", "")) end
            end
            if #parts > 0 then
                card.miss:SetText(L2("Missing: ", "Falta: ") .. table.concat(parts, ", "))
                card.miss:SetTextColor(1, 0.62, 0.52)
            else
                card.miss:SetText(L2("Nothing missing", "Não falta nada"))
                card.miss:SetTextColor(0.4, 0.95, 0.5)
            end
            card.needTip = reasons
        end
        local t = TRM.char.farmTarget
        local isTarget = t and t.dungeon == dungeon.key and t.boss == boss.name
        card.targetBtn:SetText(isTarget and L2("Clear farm target", "Limpar alvo de farm") or L2("Set as farm target", "Definir como alvo de farm"))
        card.targetBtn:Enable()
        local rows = LootRows(dungeon, boss)
        card.loot.items = rows
        card.loot:Refresh()
        local mine = 0
        for _, l in ipairs(rows) do
            if l.mine then mine = mine + 1 end
        end
        card.lootCount:SetText(#rows > 0 and (DIM .. #rows .. (mine > 0 and string.format(L2("  ·  |cff7fd99a%d for you|r", "  ·  |cff7fd99a%d para você|r"), mine) or "") .. "|r") or "")
        card.empty:SetText(#rows == 0 and L2("No drops known yet. Loot it: TRC's drop log adds what it sees.",
            "Nenhum drop conhecido ainda. Saqueie-o: o registro de drops do TRC acrescenta o que vir.") or "")
        if BK.lootWin and BK.lootWin:IsShown() then BK.ShowLootWindow(dungeon, boss) end
    end
    card.scroll:SetShown(BK.dgDetails and true or false)
    card.loot:SetShown(not BK.dgDetails)
    card.lootTitle:SetShown(not BK.dgDetails)
    card.lootCount:SetShown(not BK.dgDetails)
    card.empty:SetShown(not BK.dgDetails)
    if BK.dgDetails then RefreshDetails(page) end
end

-------------------------------------------------------------------------------
-- The loot table window (kept for callers; the card's list replaced its button)
-------------------------------------------------------------------------------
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
    w.title = Skin.Text(w, "GameFontNormalLarge")
    Skin.TitleFont(w.title, 19)
    w.title:SetTextColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3])
    w.title:SetPoint("TOPLEFT", 14, -12)
    w.title:SetPoint("RIGHT", -36, 0)
    w.title:SetWordWrap(false)
    w.sub = Skin.Text(w, "GameFontDisableSmall")
    w.sub:SetPoint("TOPLEFT", w.title, "BOTTOMLEFT", 0, -5)
    w.sub:SetPoint("RIGHT", -36, 0)
    local close = Skin.CloseButton(w, function() w:Hide() end)
    close:SetPoint("TOPRIGHT", -8, -8)
    w.list = Skin.List(w, 36, 10, function(parent)
        local r = Skin.ItemRow(parent, 36)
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
            elseif self.itemID and IsModifiedClick("DRESSUP") and DressUpItemLink then      -- (2.3.1)
                local _, link = TRM.API.GetItemInfo(self.itemID)
                if link then DressUpItemLink(link) end
            end
        end)
        return r
    end, function(r, l)
        r.itemID = l.id
        local name, _, quality = TRM.API.GetItemInfo(l.id)
        r.bar:SetValue(0)
        r.icon:SetTexture(ItemIcon(l.id))
        local _, cr, cg, cb = QualityHex(quality)
        r.iconBorder:SetVertexColor(cr, cg, cb, 1)
        r.left:SetText(name or l.name or ("item " .. l.id))
        r.left:SetTextColor(cr, cg, cb)
        r.sub:SetText(l.slot or "")
        r.right:SetText(ChanceText(l))
        r.right2:SetText("")
        r:SetStar(l.id)
    end)
    w.list:SetPoint("TOPLEFT", 10, -56)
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
    w.title:SetText(TRM.Dungeon.DisplayName(boss))      -- (2.3.1)
    w.sub:SetText(string.format(L2("%s  -  %d drops", "%s  -  %d drops"), dungeon.name, #list))
    w.foot:SetText(D:LootSourceText(dungeon, boss))
    w.list.items = list
    w.list.offset = 0
    w.list:Refresh()
    w:Show()
    w:Raise()
end

-------------------------------------------------------------------------------
-- Build
-------------------------------------------------------------------------------
local function RowTooltip(self)
    local e = self.entry
    if not e then return end
    local D = TRM.Dungeon
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if e.kind == "dungeon" then
        local d = e.d
        GameTooltip:AddLine(d.name, Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3])
        local lv = D:LevelText(d)
        if lv then
            GameTooltip:AddLine(L2("Level ", "Nível ") .. lv .. "  " .. DIM .. (d.levelFrom == "gameArea"
                and string.format(L2("(group finder, all of %s)", "(localizador de grupos, todo o %s)"), d.area or "")
                or d.levelFrom == "game"
                and L2("(the game's group finder)", "(localizador de grupos do jogo)") or L2("(TRC's notes)", "(notas do TRC)")) .. "|r", 1, 1, 1)
        else
            GameTooltip:AddLine(L2("Level range not known", "Faixa de nível desconhecida"), 0.7, 0.7, 0.7)
        end
        GameTooltip:AddLine(string.format(L2("%d bosses", "%d chefes"), BossCount(d)), 1, 1, 1)
        local tips, videos = D:TipCount(d)
        if tips + videos > 0 then GameTooltip:AddLine(D.TipText(tips, videos), 1, 1, 1) end
        GameTooltip:AddLine(L2("Click: open / close", "Clique: abrir / fechar"), 0.6, 0.6, 0.6)
    else
        local b, d = e.b, e.d
        GameTooltip:AddLine(D.DisplayName(b), Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3])      -- (2.3.1)
        if D:IsList(d, b) then
            GameTooltip:AddLine(b.lootChest and L2("Loot chest", "Baú de loot") or L2("Drops from trash and rare mobs", "Drops de mobs comuns e raros"), 1, 1, 1)
        else
            local grade, measured = D:Grade(d.key, b, e.player)
            GameTooltip:AddLine(GradeText(grade, measured), 1, 1, 1)
            local tips, videos = D:BossTipCount(b.name)
            if tips + videos > 0 then GameTooltip:AddLine(D.TipText(tips, videos), 1, 1, 1) end
        end
    end
    GameTooltip:Show()
end

local function BuildDungeons(page)
    -- filter and "My level"
    page.search = Skin.SearchBox(page, LEFT_W - 98, L2("Find a dungeon or boss", "Buscar masmorra ou chefe"), function(t)
        page.query = t
        page.list.offset = 0
        if page:IsShown() then TRM:RefreshBook() end
    end)
    page.search:SetPoint("TOPLEFT", 4, -2)
    page.near = Skin.Button(page, L2("My level", "Meu nível"), 90, 22, function()
        TRM.db.dgNear = not TRM.db.dgNear
        page.list.offset = 0
        TRM:RefreshBook()
    end, L2("Show only dungeons near your level (3 levels either side).\nDungeons with no known level stay listed.",
        "Mostra só masmorras perto do seu nível (3 níveis para cada lado).\nMasmorras sem nível conhecido continuam na lista."))
    page.near:SetPoint("TOPRIGHT", page, "TOPLEFT", LEFT_W, -2)

    -- dungeons, each opening in place to show its bosses
    page.list = Skin.List(page, ROW_H, 12, function(parent)
        local r = Skin.ItemRow(parent, ROW_H)
        r.iconBorder:SetVertexColor(0, 0, 0, 0)
        r.round = Round(r.fg, r.icon)
        r.ring = Skin.RingIcon(r.fg, r.icon, 32, r.round and 25 or 20)
        r.guide = r:CreateTexture(nil, "BORDER")
        r.guide:SetTexture(Skin.FLAT)
        r.guide:SetWidth(2)
        r.guide:SetPoint("TOPLEFT", 9, 2)
        r.guide:SetPoint("BOTTOMLEFT", 9, -2)
        r.guide:SetVertexColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3], 0.35)
        r.dot = r.fg:CreateTexture(nil, "OVERLAY")
        r.dot:SetSize(12, 12)
        r.dot:SetPoint("RIGHT", r, "RIGHT", -12, 0)
        r.chev = Skin.Text(r.fg, "GameFontNormalLarge", nil, "RIGHT")
        r.chev:SetPoint("RIGHT", r, "RIGHT", -12, 0)
        r.left:SetPoint("RIGHT", r, "RIGHT", -30, 0)
        r.sub:SetPoint("RIGHT", r, "RIGHT", -30, 0)
        r:SetScript("OnEnter", RowTooltip)
        r:SetScript("OnLeave", GameTooltip_Hide)
        r:SetScript("OnClick", function(self)
            local e = self.entry
            if not e then return end
            if e.kind == "dungeon" then
                local key = e.d.key
                if BK.dgOpen == key then
                    BK.dgOpen = nil
                else
                    BK.dgOpen = key
                    if BK.dgSelected ~= key then
                        BK.dgSelected = key
                        BK.bossSelected = FirstBoss(e.d)
                    end
                end
                page.prevSel = BK.dgSelected
            else
                BK.dgSelected, BK.bossSelected = e.d.key, e.b.name
                page.prevSel = BK.dgSelected
            end
            TRM:RefreshBook()
        end)
        return r
    end, function(r, e)
        r.entry = e
        local D = TRM.Dungeon
        local isBoss = e.kind == "boss"
        local x = isBoss and INDENT or 0
        local textX = 7 + (ROW_H - 12) + 9 + x
        r.icon:SetPoint("LEFT", 7 + x, 0)
        r.left:SetPoint("TOPLEFT", r, "TOPLEFT", textX, -5)
        r.sub:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", textX, 6)
        r.guide:SetShown(isBoss)
        r.bar:SetValue(0)
        r.right:SetText("")
        r.right2:SetText("")
        r:SetStar(nil)
        r.icon:SetDesaturated(false)
        if r.SetBackdropColor then
            local c = Skin.IRON_2
            if isBoss then
                r:SetBackdropColor(c[1] * 0.6, c[2] * 0.6, c[3] * 0.6, 0.85)
            else
                r:SetBackdropColor(c[1], c[2], c[3], 0.97)
            end
        end
        local lvl = UnitLevel("player")
        if not isBoss then
            local d = e.d
            local open = e.open
            r.icon:SetTexture(D:Icon(d))
            r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            local inRange = not d.noLevel and lvl >= d.min - 2 and lvl <= D:Top(d)
            if open then
                r.left:SetText(d.name)
                r.left:SetTextColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3])
            else
                r.left:SetText(d.name)
                local c = inRange and Skin.TEXT or { 0.80, 0.76, 0.68 }
                r.left:SetTextColor(c[1], c[2], c[3])
            end
            local lv = D:LevelText(d)
            local parts = {}
            if lv then parts[#parts + 1] = L2("Lvl ", "Nív ") .. lv end
            local n = BossCount(d)
            parts[#parts + 1] = n > 0 and string.format(L2("%d bosses", "%d chefes"), n) or L2("no bosses known", "sem chefes conhecidos")
            r.sub:SetText(table.concat(parts, "  ·  "))
            r.chev:SetText(open and "-" or "+")
            r.chev:SetTextColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3])
            r.chev:Show()
            r.dot:Hide()
            if r.SetBackdropBorderColor then
                local c = open and Skin.GOLD or Skin.ROW_EDGE
                r:SetBackdropBorderColor(c[1], c[2], c[3], open and 0.8 or 1)
            end
            return
        end
        local b, d = e.b, e.d
        local icon, waitId = D:BossIcon(d, b)
        if waitId and BK.WaitItem then BK.WaitItem(waitId) end
        r.icon:SetTexture(icon)
        r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        local t = TRM.char.farmTarget
        local isTarget = t and t.dungeon == d.key and t.boss == b.name
        r.left:SetText((isTarget and "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_8:13|t " or "") .. D.DisplayName(b))      -- (2.3.1)
        local sel = d.key == BK.dgSelected and b.name == BK.bossSelected
        local c = sel and Skin.GOLD or Skin.TEXT
        r.left:SetTextColor(c[1], c[2], c[3])
        r.chev:Hide()
        if D:IsList(d, b) then
            r.sub:SetText(b.lootChest and L2("Loot chest", "Baú de loot") or L2("Trash and rares", "Mobs comuns e raros"))
            r.dot:Hide()
        else
            r.sub:SetText(b.level and (L2("Lvl ", "Nív ") .. b.level) or "")
            local grade = D:Grade(d.key, b, e.player)
            r.dot:SetTexture(D.DOT[grade])
            r.dot:Show()
        end
        if r.SetBackdropBorderColor then
            local ec = sel and Skin.GOLD or Skin.ROW_EDGE
            r:SetBackdropBorderColor(ec[1], ec[2], ec[3], 1)
        end
    end)
    page.list:SetPoint("TOPLEFT", 4, -32)
    page.list:SetPoint("BOTTOMLEFT", 4, 18)
    page.list:SetWidth(LEFT_W)
    page.listEmpty = Skin.Text(page, "GameFontHighlightSmall")
    page.listEmpty:SetPoint("TOPLEFT", page.list, "TOPLEFT", 8, -10)
    page.listEmpty:SetWidth(LEFT_W - 20)
    page.listEmpty:SetTextColor(Skin.BEIGE_DIM[1] + 0.15, Skin.BEIGE_DIM[2] + 0.15, Skin.BEIGE_DIM[3] + 0.12)

    -- the boss card
    local card = Skin.Inset(page)
    card:SetPoint("TOPLEFT", LEFT_W + 14, 0)
    card:SetPoint("BOTTOMRIGHT", -4, 4)
    page.card = card
    card.portrait = card:CreateTexture(nil, "ARTWORK")
    card.portrait:SetPoint("TOPLEFT", 24, -20)
    card.portrait:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local round = Round(card, card.portrait)
    card.ring = Skin.RingIcon(card, card.portrait, 72, round and 58 or 46)
    card.title = Skin.Text(card, "GameFontNormalLarge")
    Skin.TitleFont(card.title, 19)
    card.title:SetTextColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3])
    card.title:SetPoint("TOPLEFT", card.portrait, "TOPRIGHT", 20, 2)
    card.title:SetPoint("RIGHT", -14, 0)
    card.title:SetWordWrap(false)
    card.sub = Skin.Text(card, "GameFontHighlightSmall")
    card.sub:SetTextColor(Skin.BEIGE_DIM[1] + 0.12, Skin.BEIGE_DIM[2] + 0.12, Skin.BEIGE_DIM[3] + 0.1)
    card.sub:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", 0, -5)
    card.sub:SetPoint("RIGHT", -14, 0)
    card.sub:SetWordWrap(false)
    -- the grade as a small pill: a coloured dot, the word, "estimate" / "tested"
    local badge = CreateFrame("Frame", nil, card, Skin.TEMPLATE)
    badge:SetHeight(20)
    badge:SetPoint("TOPLEFT", card.sub, "BOTTOMLEFT", -2, -7)
    Skin.Rounded(badge, 10)
    badge:SetBackdropColor(0, 0, 0, 0.35)
    badge.dot = badge:CreateTexture(nil, "OVERLAY")
    badge.dot:SetSize(11, 11)
    badge.dot:SetPoint("LEFT", 8, 0)
    badge.text = Skin.Text(badge, "GameFontHighlightSmall")
    badge.text:SetPoint("LEFT", badge.dot, "RIGHT", 6, 0)
    card.badge = badge
    -- one line: what's missing (hover: why this grade)
    card.miss = Skin.Text(card, "GameFontHighlight")
    card.miss:SetPoint("TOPLEFT", card.portrait, "BOTTOMLEFT", -10, -18)
    card.miss:SetPoint("RIGHT", -14, 0)
    card.miss:SetWordWrap(false)
    local missHover = CreateFrame("Frame", nil, card)
    missHover:SetAllPoints(card.miss)
    missHover:EnableMouse(true)
    missHover:SetScript("OnEnter", function(self)
        local t = card.miss:GetText()
        if not t or t == "" then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(t, 1, 1, 1, true)
        for _, r in ipairs(card.needTip or {}) do GameTooltip:AddLine("- " .. r, 0.8, 0.75, 0.65, true) end
        GameTooltip:Show()
    end)
    missHover:SetScript("OnLeave", GameTooltip_Hide)
    card.rule = card:CreateTexture(nil, "ARTWORK")
    card.rule:SetTexture(Skin.FLAT)
    card.rule:SetHeight(1)
    card.rule:SetPoint("TOPLEFT", card.miss, "BOTTOMLEFT", 0, -10)
    card.rule:SetPoint("RIGHT", card, "RIGHT", -14, 0)
    card.rule:SetVertexColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3], 0.45)
    card.lootTitle = Skin.Text(card, "GameFontNormal")
    Skin.TitleFont(card.lootTitle, 15)
    card.lootTitle:SetTextColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3])
    card.lootTitle:SetPoint("TOPLEFT", card.rule, "BOTTOMLEFT", 2, -10)
    card.lootCount = Skin.Text(card, "GameFontHighlightSmall")
    card.lootCount:SetPoint("LEFT", card.lootTitle, "RIGHT", 10, -1)

    -- the loot: your Spirit / HP5 picks first, with a green line under them
    card.loot = Skin.List(card, LOOT_H, 8, function(parent)
        local r = Skin.ItemRow(parent, LOOT_H)
        r:SetScript("OnEnter", function(self)
            local l = self.entry
            if not l then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetHyperlink("item:" .. l.id)
            if l.gain then
                GameTooltip:AddLine(string.format(L2("+%.0f score over what you wear", "+%.0f de pontuação sobre o que você usa"), l.gain), 0.5, 0.88, 0.6)
            end
            if l.chance then
                GameTooltip:AddLine((TRM.DropLog and TRM.DropLog.Text(l.kills, l.seen)) or ChanceText(l), 0.85, 0.79, 0.64)
            end
            GameTooltip:AddLine(L2("Shift-click: link in chat  -  Ctrl-click: try on  -  Right-click: wishlist", "Shift + clique: link no chat  -  Ctrl + clique: provar  -  Botão direito: lista de desejos"), 0.7, 0.7, 0.7, true)
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", GameTooltip_Hide)
        r:SetScript("OnClick", function(self)
            local l = self.entry
            if l and IsModifiedClick("CHATLINK") and ChatEdit_InsertLink then
                local _, link = TRM.API.GetItemInfo(l.id)
                if link then ChatEdit_InsertLink(link) end
            elseif l and IsModifiedClick("DRESSUP") and DressUpItemLink then      -- (2.3.1) Ctrl-click: try it on
                local _, link = TRM.API.GetItemInfo(l.id)
                if link then DressUpItemLink(link) end
            end
        end)
        return r
    end, function(r, l)
        r.entry = l
        r.icon:SetTexture(ItemIcon(l.id))
        r.icon:SetDesaturated(false)
        local hex, cr, cg, cb = QualityHex(l.quality)
        r.iconBorder:SetVertexColor(cr, cg, cb, 1)
        r.left:SetText("|c" .. hex .. (l.name or ("item " .. l.id)) .. "|r")
        local st = {}
        if (l.spi or 0) > 0 then st[#st + 1] = l.spi .. L2(" Spirit", " Espírito") end
        if (l.hp5 or 0) > 0 then st[#st + 1] = l.hp5 .. " HP5" end
        local slot = l.slot or ""
        r.sub:SetText(slot .. (#st > 0 and ((slot ~= "" and "  ·  " or "") .. "|cff7fd99a" .. table.concat(st, ", ") .. "|r") or ""))
        r.right:SetText(ChanceText(l))
        r.right2:SetText(l.gain and string.format(L2("|cff3fe08a+%.0f|r", "|cff3fe08a+%.0f|r"), l.gain) or "")
        if l.mine then
            r.bar:SetStatusBarColor(Skin.ACCENT[1], Skin.ACCENT[2], Skin.ACCENT[3], 1)
            r.bar:SetValue(1)
        else
            r.bar:SetStatusBarColor(Skin.ACCENT[1], Skin.ACCENT[2], Skin.ACCENT[3], 0.15)
            r.bar:SetValue(0)
        end
        r:SetStar(l.id)
    end)
    card.loot:SetPoint("TOPLEFT", card.lootTitle, "BOTTOMLEFT", -2, -8)
    card.loot:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -12, 58)
    card.empty = Skin.Text(card, "GameFontHighlightSmall")
    card.empty:SetPoint("TOPLEFT", card.loot, "TOPLEFT", 6, -8)
    card.empty:SetPoint("RIGHT", card, "RIGHT", -20, 0)
    card.empty:SetTextColor(Skin.BEIGE_DIM[1] + 0.15, Skin.BEIGE_DIM[2] + 0.15, Skin.BEIGE_DIM[3] + 0.12)

    -- Details: the rest, in folding sections, in place of the loot
    local scroll = CreateFrame("ScrollFrame", nil, card, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", card.rule, "BOTTOMLEFT", -6, -6)
    scroll:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -28, 52)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(300, 10)
    scroll:SetScrollChild(content)
    scroll:SetScript("OnSizeChanged", function(_, w)
        content:SetWidth(w)
        if page:IsShown() and BK.dgDetails then TRM:Safe("dungeon details", RefreshDetails, page) end
    end)
    scroll:Hide()
    card.scroll = scroll
    page.flow = NewFlow(content)
    page.flow.onToggle = function() TRM:Safe("dungeon details", RefreshDetails, page) end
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

    -- two buttons at the foot
    card.targetBtn = Skin.Button(card, "Set as farm target", 200, 24, function()
        local t = TRM.char.farmTarget
        if t and t.dungeon == BK.dgSelected and t.boss == BK.bossSelected then
            TRM.Dungeon:SetTarget(nil)
        elseif BK.dgSelected and BK.bossSelected then
            TRM.Dungeon:SetTarget(BK.dgSelected, BK.bossSelected)
        end
    end, L2("Your farm target shows in the regen window and the Target farm tab,\nand each solo fight with it is logged.",
        "O seu alvo de farm aparece na janela de regen e na aba Alvo de farm,\ne cada luta solo com ele fica salva."))
    card.targetBtn:SetPoint("BOTTOMLEFT", 14, 16)
    card.targetBtn:SetPrimary(true)
    card.detailsBtn = Skin.Button(card, "Details", 128, 24, function()
        BK.dgDetails = not BK.dgDetails
        TRM:RefreshBook()
    end, L2("Why this grade, the boss, player tips, recipes, your tries and sources",
        "Por que esta nota, o chefe, dicas de jogadores, receitas, suas tentativas e fontes"))
    card.detailsBtn:SetPoint("LEFT", card.targetBtn, "RIGHT", 8, 0)
end

-------------------------------------------------------------------------------
-- Refresh
-------------------------------------------------------------------------------
local function Matches(text, q)
    return q == "" or (text or ""):lower():find(q, 1, true) ~= nil
end

local function RefreshDungeons(page)
    local D = TRM.Dungeon
    local list = D:List()
    local lvl = UnitLevel("player")
    page.player = D:Player()
    if not (BK.dgSelected and D:Find(BK.dgSelected)) and #list > 0 then
        BK.dgSelected = list[1].key
        for _, d in ipairs(list) do
            if not d.noLevel and lvl >= d.min - 2 and lvl <= D:Top(d) then BK.dgSelected = d.key break end
        end
        BK.bossSelected = nil
    end
    local cur = D:Find(BK.dgSelected)
    if cur and not (BK.bossSelected and D:Boss(cur.key, BK.bossSelected)) then
        BK.bossSelected = FirstBoss(cur)
    end
    -- picked from elsewhere (search, Target farm, first open): open it
    local jump = false
    if page.prevSel ~= BK.dgSelected then
        page.prevSel = BK.dgSelected
        BK.dgOpen = BK.dgSelected
        jump = true
    end

    -- texts that follow the EN/PT switch
    page.near:SetText(L2("My level", "Meu nível"))
    page.near:SetSelected(TRM.db.dgNear and true or false)
    if page.search.hint then page.search.hint:SetText(L2("Find a dungeon or boss", "Buscar masmorra ou chefe")) end

    local q = page.query or ""
    local near = TRM.db.dgNear
    local entries = {}
    for _, d in ipairs(list) do
        local show = true
        if near and not d.noLevel and (lvl < d.min - 3 or lvl > D:Top(d) + 3) and d.key ~= BK.dgSelected then show = false end
        local nameHit = Matches(d.name, q)
        local bossHits = {}
        if q ~= "" then
            for _, b in ipairs(d.bosses or {}) do
                if Matches(b.name, q) or Matches(D.DisplayName(b), q) then bossHits[#bossHits + 1] = b end
            end
            if not nameHit and #bossHits == 0 then show = false end
        end
        if show then
            local open = (q ~= "" and #bossHits > 0) or BK.dgOpen == d.key
            if jump and d.key == BK.dgSelected then page.list.offset = #entries end
            entries[#entries + 1] = { kind = "dungeon", d = d, open = open }
            if open then
                local bosses = (q ~= "" and not nameHit and #bossHits > 0) and bossHits or d.bosses or {}
                for _, b in ipairs(bosses) do
                    entries[#entries + 1] = { kind = "boss", d = d, b = b, player = page.player }
                end
            end
        end
    end
    page.list.items = entries
    page.list:Refresh()
    page.listEmpty:SetText(#entries == 0 and (q ~= "" and L2("Nothing matches.", "Nada encontrado.")
        or L2("No dungeon near your level: turn off My level.", "Nenhuma masmorra perto do seu nível: desligue Meu nível.")) or "")
    page.listEmpty:SetShown(#entries == 0)
    RefreshCard(page)
end

-- what the window and the other tabs call
BK.BuildDungeons = BuildDungeons
BK.RefreshDungeons = RefreshDungeons
BK.ShowLink = ShowLink
BK.NewFlow = NewFlow
