-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local Skin = TRM.Skin
local BK = TRM.BookUI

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
        label:SetText("Ctrl+C to copy  -  Esc to close")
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
    local f = { fs = {}, cards = {}, links = {}, nfs = 0, ncard = 0, nlink = 0, y = 0 }
    function f:Reset()
        for _, x in ipairs(self.fs) do x:Hide() end
        for _, c in ipairs(self.cards) do c:Hide() end
        for _, b in ipairs(self.links) do b:Hide() end
        self.nfs, self.ncard, self.nlink, self.y = 0, 0, 0, -4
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
            fs:SetSpacing(2)
            self.fs[self.nfs] = fs
        end
        fs:SetFontObject(font or "GameFontHighlight")
        -- undo a cut from an earlier use beside a Link button
        fs:SetWordWrap(true)
        if fs.SetMaxLines then fs:SetMaxLines(0) end
        fs:ClearAllPoints()
        self.y = self.y - (gap or 3)
        fs:SetPoint("TOPLEFT", 4 + (indent or 0), self.y)
        fs:SetWidth(self:Width() - (indent or 0))
        fs:SetText(text)
        local c = color or { 0.92, 0.88, 0.78 }
        fs:SetTextColor(c[1], c[2], c[3])
        fs:Show()
        self.y = self.y - fs:GetStringHeight()
        return fs
    end
    function f:Header(text)
        self:Text(text, "GameFontNormalLarge", { 1, 0.8, 0.3 }, 16)
        self.y = self.y - 3
    end
    -- a small wine "Link" button on the line just written
    function f:LinkButton(fs, url)
        self.nlink = self.nlink + 1
        local b = self.links[self.nlink]
        if not b then
            b = Skin.Button(content, "Link", 40, 16, function(btn) ShowLink(btn.url, btn) end,
                "Show the link to copy it")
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
            c.body:SetJustifyH("LEFT")
            c.body:SetSpacing(2)
            c.body:SetPoint("TOPLEFT", 8, -7)
            c.meta = c:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
            c.meta:SetJustifyH("LEFT")
            c.meta:SetPoint("TOPLEFT", c.body, "BOTTOMLEFT", 0, -5)
            c.meta:SetTextColor(BRONZE[1], BRONZE[2], BRONZE[3])
            c.link = Skin.Button(c, "Link", 40, 16, function(btn) ShowLink(btn.url, btn) end, "Show the link to copy it")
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
        c.body:SetText(short ~= full and (short .. "  |cff998866(more)|r") or short)
        local s = entry.source
        c.meta:SetText("- " .. (s.author or "?") .. (time and ("  -  video " .. time) or ""))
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
        measured and " |cffaaaaaa(tested)|r" or " |cff888888(estimate)|r")
end

local TIP_KINDS = {
    { "tip", "How players beat it" },
    { "route", "Getting there" },
    { "consumes", "Consumables" },
    { "gear", "Gear" },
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
        flow:Text("Each boss gets a solo check from your own numbers. Set one as your farm target and the regen window shows what's still missing.", nil, nil, 8)
        flow:Finish()
        return
    end
    local key = D.BossKey(dungeon.key, boss.name)
    local p = D:Player()
    local grade, reasons, needs = D:Estimate(boss, p)
    local measured, solos, deaths = D:Measured(key)
    det.title:SetText(boss.name)
    det.sub:SetText(string.format("%s  -  level %s", dungeon.name, boss.level and tostring(boss.level) or "?"))
    det.grade:SetText(GradeText(measured or grade, measured ~= nil))
    local t = TRM.char.farmTarget
    local isTarget = t and t.dungeon == dungeon.key and t.boss == boss.name
    det.targetBtn:SetText(isTarget and "Clear farm target" or "Set as farm target")
    det.targetBtn:Show()

    -- what's missing: the first thing to read
    flow:Header("What you need")
    local parts = {}
    for _, n in ipairs(needs) do
        if not n.info then parts[#parts + 1] = n.text:gsub(" %(.-%)$", "") end
    end
    if #parts == 0 then
        flow:Text("Nothing missing on your numbers.", "GameFontHighlightLarge", { 0.4, 0.95, 0.5 }, 4)
    else
        flow:Text(table.concat(parts, "   |cff776655-|r   "), "GameFontHighlightLarge", { 1, 0.62, 0.52 }, 4)
    end
    for _, n in ipairs(needs) do
        if n.info then flow:Text(n.text .. "  |cff888888(for reference)|r", "GameFontHighlightSmall", { 0.75, 0.7, 0.6 }, 3) end
    end
    if measured then
        flow:Text(string.format("Your tries: |cff3fe08a%d solo|r, |cffff6a5a%d died|r (last 5). They outweigh the estimate.", solos, deaths),
            "GameFontHighlightSmall", nil, 6)
    end
    for _, r in ipairs(reasons) do
        flow:Text("- " .. r, "GameFontHighlightSmall", { 0.70, 0.65, 0.55 }, 2)
    end

    -- the boss itself
    local mech = D:MechanicsFor(boss.name)
    if #mech > 0 then
        flow:Header("The boss")
        for _, e in ipairs(mech) do flow:Text("- " .. e.text, nil, nil, 3) end
        local s = mech[1].source
        local line = flow:Text("Source: " .. s.author .. ", group guide", "GameFontNormalSmall", BRONZE, 5)
        flow:LinkButton(line, s.url)
        flow.y = flow.y - 4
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
        flow:Header("How players beat it")
        flow:Text("No player tip for this boss yet.", nil, { 0.6, 0.6, 0.6 }, 4)
    else
        local byKind = {}
        for _, e in ipairs(tips) do
            local k = e.kind or "tip"
            byKind[k] = byKind[k] or {}
            table.insert(byKind[k], e)
        end
        for _, kd in ipairs(TIP_KINDS) do
            local list = byKind[kd[1]]
            if list then
                flow:Header(kd[2])
                for _, e in ipairs(list) do flow:Card(e) end
            end
        end
    end

    -- loot worth having
    local loot = D:Loot(dungeon, boss)
    if #loot > 0 then
        flow:Header("Spirit / HP5 loot")
        for _, l in ipairs(loot) do
            local name, _, quality = TRM.API.GetItemInfo(l.id)
            local hex = "ffffffff"
            if quality and TRM.API.GetItemQualityColor then
                local _, _, _, h = TRM.API.GetItemQualityColor(quality)
                hex = h or hex
            end
            local stats = {}
            if l.spi > 0 then stats[#stats + 1] = l.spi .. " Spirit" end
            if l.hp5 > 0 then stats[#stats + 1] = l.hp5 .. " HP5" end
            flow:Text(string.format("|c%s%s|r  |cff3fe08a%s|r", hex, name or ("item " .. l.id), table.concat(stats, ", ")), nil, nil, 3)
        end
    end

    -- your tries
    local log = TRM.char.dungeonLog and TRM.char.dungeonLog[key]
    flow:Header("Your tries")
    if not log or #log == 0 then
        flow:Text("None yet. Fight it and it is logged here by itself with your real numbers: leaving the fight alive counts as a solo, dying as a loss.",
            nil, { 0.6, 0.6, 0.6 }, 4)
    else
        for i = 1, math.min(#log, 6) do
            local a = log[i]
            flow:Text(string.format("%s  -  |cff%s%s|r in %s  -  level %d, %d Spirit, %d HP5%s", date("%b %d %H:%M", a.t or 0),
                a.r == "solo" and "3fe08a" or "ff6a5a", a.r == "solo" and "solo" or "died", TRM.FormatTime(a.d or 0),
                a.lvl or 0, a.spi or 0, a.hp5 or 0, a.hps and string.format(", %.1f hp/s", a.hps) or ""), nil, nil, 3)
        end
    end

    -- videos with no written tips: one quiet line each
    if #watch > 0 then
        flow:Header("Watch")
        for _, e in ipairs(watch) do
            local line = flow:Text(e.source.title or e.source.author, "GameFontHighlightSmall", { 0.8, 0.75, 0.65 }, 4)
            flow:LinkButton(line, e.source.url)
            flow.y = flow.y - 3
        end
    end
    flow:Finish()
end

local function BuildDungeons(page)
    -- farm target strip
    page.targetLine = Skin.Text(page, "GameFontHighlight")
    page.targetLine:SetPoint("TOPLEFT", 8, -6)
    page.targetLine:SetPoint("RIGHT", -270, 0)
    page.targetLine:SetWordWrap(false)
    page.clearBtn = Skin.Button(page, "Clear target", 110, 20, function() TRM.Dungeon:SetTarget(nil) end)
    page.clearBtn:SetPoint("TOPRIGHT", -8, -2)

    -- easy upgrades: quest rewards (guaranteed) and boss drops near your level
    local easy = Skin.Panel(nil, page, 10, 10, 0.98)
    easy:SetFrameStrata("DIALOG")
    easy:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -28)
    easy:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0)
    easy:EnableMouse(true)
    easy:Hide()
    easy.title = Skin.Text(easy, "GameFontNormalLarge")
    easy.title:SetPoint("TOPLEFT", 14, -12)
    easy.title:SetTextColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3])
    easy.note = Skin.Text(easy, "GameFontDisableSmall")
    easy.note:SetPoint("TOPLEFT", easy.title, "BOTTOMLEFT", 0, -4)
    easy.note:SetPoint("RIGHT", -40, 0)
    easy.note:SetWordWrap(false)
    local close = Skin.CloseButton(easy, function() easy:Hide() end)
    close:SetPoint("TOPRIGHT", -8, -8)
    easy.list = Skin.List(easy, 40, 10, function(parent)
        local r = Skin.ItemRow(parent, 40)
        r.go = Skin.Button(r.fg, "Map", 64, 20, function(btn)
            if btn.quest then TRM.Quest:ShowOnMap(btn.quest)
            elseif btn.boss then TRM.Dungeon:SetTarget(btn.dungeon.key, btn.boss.name) end
        end)
        r.go:SetPoint("RIGHT", r, "RIGHT", -10, 0)
        r.right:ClearAllPoints()
        r.right:SetPoint("TOPRIGHT", r.go, "TOPLEFT", -10, 0)
        r.right2:ClearAllPoints()
        r.right2:SetPoint("BOTTOMRIGHT", r.go, "BOTTOMLEFT", -10, -2)
        r:SetScript("OnEnter", function(self)
            if not self.link then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetHyperlink(self.link)
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", GameTooltip_Hide)
        return r
    end, function(r, e)
        local header = e.header ~= nil
        r.icon:SetShown(not header)
        r.iconBorder:SetShown(not header)
        r.sub:SetShown(not header)
        r.right:SetShown(not header)
        r.right2:SetShown(not header)
        r.go:SetShown(not header)
        r.bar:SetShown(not header)
        if r.SetBackdropColor then
            r:SetBackdropColor(header and 0 or Skin.IRON_2[1], header and 0 or Skin.IRON_2[2], header and 0 or Skin.IRON_2[3], header and 0 or 0.97)
            r:SetBackdropBorderColor(Skin.ROW_EDGE[1], Skin.ROW_EDGE[2], Skin.ROW_EDGE[3], header and 0 or 1)
        end
        if header then
            r.link = nil
            r:SetStar(nil)
            r.left:SetText(Skin.HEX.accent .. e.header .. "|r  |cff77736a" .. e.sub .. "|r")
            return
        end
        local it = e.it
        r.link = it.link
        r:SetStar(it.id)
        r.bar:SetValue(0)
        r.icon:SetTexture(it.icon)
        local hex = "ffffffff"
        if it.quality and TRM.API.GetItemQualityColor then
            local cr, cg, cb, h = TRM.API.GetItemQualityColor(it.quality)
            if cr then r.iconBorder:SetVertexColor(cr, cg, cb, 1) end
            hex = h or hex
        end
        r.left:SetText(string.format("|c%s%s|r  |cff77736a%s|r", hex, it.name, e.slot))
        if e.quest then
            r.sub:SetText(Skin.HEX.accent .. TRM.Quest.Line(e.quest) .. "|r")
            r.go:SetText("Map")
            r.go.quest, r.go.boss, r.go.dungeon = e.quest, nil, nil
            r.go:SetShown(e.quest.starterId ~= nil)
        else
            r.sub:SetText(Skin.HEX.accent .. string.format("Drops from %s, %s (lvl %d-%d)", e.boss.name, e.dungeon.name, e.dungeon.min, e.dungeon.max) .. "|r")
            r.go:SetText("Farm")
            r.go.quest, r.go.boss, r.go.dungeon = nil, e.boss, e.dungeon
        end
        r.right:SetText(string.format("+%.0f", e.gain))
        r.right2:SetText(string.format("lvl %s%d  %d Spi", it.estimated and "~" or "", it.level, it.spi or 0))
    end)
    easy.list:SetPoint("TOPLEFT", 10, -50)
    easy.list:SetPoint("BOTTOMRIGHT", -10, 22)
    easy.empty = Skin.Text(easy, "GameFontHighlight", nil, "CENTER")
    easy.empty:SetPoint("CENTER", 0, 20)
    easy.empty:SetWidth(520)
    easy.empty:SetTextColor(Skin.BEIGE_DIM[1], Skin.BEIGE_DIM[2], Skin.BEIGE_DIM[3])
    page.easy = easy

    -- fills the list (again after an armor type switch)
    local function FillEasy()
        local quests, bosses = TRM:EasyUpgrades()
        local rows = {}
        if #quests > 0 then
            rows[#rows + 1] = { header = "Guaranteed: quest rewards", sub = #quests .. " for your level" }
            for i = 1, math.min(#quests, 15) do rows[#rows + 1] = quests[i] end
        end
        if #bosses > 0 then
            rows[#rows + 1] = { header = "Boss drops near your level", sub = #bosses .. " in the Dungeons tab" }
            for i = 1, math.min(#bosses, 15) do rows[#rows + 1] = bosses[i] end
        end
        easy.title:SetText("Easy upgrades")
        easy.note:SetText("Better than what you wear by your Regen weights, up to 2 levels above you. Quests from Questie's database"
            .. (TRM.Quest:Available() and "" or " (Questie not loaded: no quest list)") .. ". +N = score gained.")
        easy.list.items = rows
        easy.list.offset = 0
        easy.list:Refresh()
        easy.empty:SetText(#rows == 0 and "Nothing found right now: your gear already beats what the gear list knows near your level,\nor item data is still loading (open this again in a moment)." or "")
        easy.types:Update()
    end
    -- which armor types to list: Cloth / Leather / Mail / Plate, any mix
    easy.types = BK.ArmorToggles(easy, FillEasy)
    easy.types:SetPoint("TOPRIGHT", easy, "TOPRIGHT", -40, -10)
    easy.title:SetPoint("RIGHT", easy.types, "LEFT", -10, 0)
    easy.title:SetWordWrap(false)
    page.easyBtn = Skin.Button(page, "Easy upgrades", 140, 20, function()
        if easy:IsShown() then easy:Hide() return end
        FillEasy()
        easy:Show()
    end, "Quest rewards (guaranteed) and boss drops near your level that beat what you wear")
    page.easyBtn:SetPoint("RIGHT", page.clearBtn, "LEFT", -8, 0)
    -- the panel covers the dungeon lists: make that obvious, and easy to leave
    local back = Skin.Button(easy, "", 150, 20, function() easy:Hide() end, "Close Easy upgrades and see the dungeons again")
    back:SetPoint("TOPLEFT", easy.types, "BOTTOMLEFT", -50, -6)
    easy.back = back
    easy.types:ClearAllPoints()
    easy.types:SetPoint("TOPRIGHT", easy, "TOPRIGHT", -40, -10)
    back:ClearAllPoints()
    back:SetPoint("TOPRIGHT", easy.types, "BOTTOMRIGHT", 0, -6)
    -- room for it: the note stops before it, the list starts below it
    easy.note:SetPoint("RIGHT", back, "LEFT", -12, 0)
    easy.list:SetPoint("TOPLEFT", 10, -64)
    easy:HookScript("OnShow", function()
        page.easyBtn:SetSelected(true)
        back:SetText(TRM.db.lang == "pt" and "<  Voltar as dungeons" or "<  Back to dungeons")
    end)
    easy:HookScript("OnHide", function() page.easyBtn:SetSelected(false) end)
    -- leaving the Dungeons tab closes it, so the tab opens on the dungeons next time
    page:HookScript("OnHide", function() easy:Hide() end)

    -- dungeons, lowest level first
    page.dungeons = Skin.List(page, 34, 10, function(parent)
        local r = Skin.ItemRow(parent, 34)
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
        r.iconBorder:SetVertexColor(0.3, 0.3, 0.3, 1)
        local lvl = UnitLevel("player")
        local inRange = lvl >= d.min - 2 and lvl <= d.max
        r.left:SetText((inRange and "|cffffffff" or "|cffaaaaaa") .. d.name .. "|r")
        r.sub:SetText(string.format("lvl %d-%d  -  %d bosses  -  %s", d.min, d.max, #d.bosses,
            TRM.Dungeon.TipText(TRM.Dungeon:TipCount(d))))
        r.right:SetText("")
        r.right2:SetText("")
    end)
    page.dungeons:SetPoint("TOPLEFT", 4, -32)
    page.dungeons:SetPoint("BOTTOMLEFT", 4, 22)
    page.dungeons:SetWidth(250)

    -- bosses of the chosen dungeon
    page.bossTitle = Skin.Text(page, "GameFontNormal")
    page.bossTitle:SetPoint("TOPLEFT", 266, -34)
    page.bosses = Skin.List(page, 34, 10, function(parent)
        local r = Skin.ItemRow(parent, 34)
        r:SetScript("OnClick", function(self)
            BK.bossSelected = self.boss.name
            TRM:RefreshBook()
        end)
        return r
    end, function(r, b)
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
        r.icon:SetTexture(D.DOT[grade])
        r.icon:SetTexCoord(0, 1, 0, 1)
        r.icon:SetDesaturated(false)
        r.iconBorder:SetVertexColor(0, 0, 0, 0)
        local t = TRM.char.farmTarget
        local isTarget = t and t.dungeon == BK.dgSelected and t.boss == b.name
        r.left:SetText((isTarget and "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_8:13|t " or "") .. b.name)
        r.sub:SetText(string.format("lvl %s  -  %s", b.level and tostring(b.level) or "?", D.TipText(D:BossTipCount(b.name))))
        r.right:SetText("|cff" .. D.COLOR[grade] .. D.LABEL[grade] .. "|r")
        -- real numbers beat the estimate: show the last try
        local log = TRM.char.dungeonLog and TRM.char.dungeonLog[D.BossKey(BK.dgSelected, b.name)]
        local last = log and log[1]
        if last then
            r.right2:SetText(string.format("|cff%s%s|r |cff8a8578%s, %d Spi|r", last.r == "solo" and "7fd99a" or "d06050",
                last.r == "solo" and "soloed" or "died", TRM.FormatTime(last.d or 0), last.spi or 0))
        else
            r.right2:SetText("|cff77736aestimate|r")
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
    det.title = Skin.Text(det, "GameFontNormalLarge")
    det.title:SetPoint("TOPLEFT", 10, -10)
    det.title:SetPoint("RIGHT", -140, 0)
    det.title:SetWordWrap(false)
    det.sub = Skin.Text(det, "GameFontDisableSmall")
    det.sub:SetPoint("TOPLEFT", det.title, "BOTTOMLEFT", 0, -4)
    det.grade = Skin.Text(det, "GameFontHighlightLarge")
    det.grade:SetPoint("TOPLEFT", det.sub, "BOTTOMLEFT", 0, -6)
    det.grade:SetPoint("RIGHT", -10, 0)
    det.targetBtn = Skin.Button(det, "Set as farm target", 126, 20, function()
        local t = TRM.char.farmTarget
        if t and t.dungeon == BK.dgSelected and t.boss == BK.bossSelected then
            TRM.Dungeon:SetTarget(nil)
        else
            TRM.Dungeon:SetTarget(BK.dgSelected, BK.bossSelected)
        end
    end, "Your farm target shows in the regen window with what's still missing,\nand each fight with it is logged here.")
    det.targetBtn:SetPoint("TOPRIGHT", -10, -10)
    local scroll = CreateFrame("ScrollFrame", nil, det, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 6, -70)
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

    local note = Skin.Text(page, "GameFontDisableSmall")
    note:SetPoint("BOTTOMLEFT", 8, 6)
    note:SetPoint("RIGHT", det, "LEFT", -10, 0)
    note:SetText("Boss names and levels: DungeonJournal (Exehn). Grades are estimates until you fight a boss; then your real tries count.")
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
        page.targetLine:SetText("|cffffd100Farm target:|r " .. name .. "  -  " .. text)
        page.clearBtn:Show()
    else
        page.targetLine:SetText("|cffffd100Farm target:|r |cff888888none - pick a boss and press Set as farm target|r")
        page.clearBtn:Hide()
    end

    page.dungeons.items = list
    page.dungeons:Refresh()
    local d = D:Find(BK.dgSelected)
    page.bossTitle:SetText(d and (d.name .. "  |cff888888lvl " .. d.min .. "-" .. d.max .. "|r") or "")
    page.bosses.items = d and d.bosses or {}
    page.bosses:Refresh()
    RefreshDungeonDetail(page)
end

-- what the window and the other tabs call
BK.BuildDungeons = BuildDungeons
BK.RefreshDungeons = RefreshDungeons
BK.ShowLink = ShowLink
BK.NewFlow = NewFlow
