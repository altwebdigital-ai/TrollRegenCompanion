-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local Skin = TRM.Skin
local BK = TRM.BookUI

-------------------------------------------------------------------------------
-- Commands: every slash command, grouped; click one to put it in the chat box.
-- Changelog: what changed in each version, grouped by module.
-------------------------------------------------------------------------------
local function HelpPT() return TRM.db and TRM.db.lang == "pt" end
local function L2(en, pt) return HelpPT() and pt or en end

-- "|cffrrggbb" for a theme colour (read each time: themes switch live)
local function Hex(c)
    return string.format("|cff%02x%02x%02x", math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5))
end
local GOOD = "|cff6fdc8c"       -- the canon "on / have" green (docs/LAYOUT.md colour roles)

-- (2.5.0) Layout, smallest page 834 x 584 (docs/LAYOUT.md):
--   Commands:  page header 28 (+ 8) -> list from y -36 to 16 above the foot
--              (its "1-17 of 60" count line sits in those 16): 584 - 36 - 16 = 532
--              -> rows 26 + 4: (532 + 4) / 30 = 17 rows. Row: command 340 | 12 | text (the rest, ~455).
--   Changelog: page header 28 (+ 8) -> scroll from y -36 to the foot (548), 26 px
--              on the right for the scroll bar.
local CMD_W = 340

local function BuildCommands(page)
    page.header = Skin.PageHeader(page, "Commands", "Comandos", function()
        return L2("/trc and /trm take the same commands. Click one to put it in the chat box.",
            "/trc e /trm aceitam os mesmos comandos. Clique em um comando para colocá-lo no chat.")
    end)
    page.list = Skin.List(page, 26, 17, function(parent)
        local r = CreateFrame("Button", nil, parent)
        r:SetHeight(26)
        r.bg = Skin.Fill(r, Skin.IRON_2[1], Skin.IRON_2[2], Skin.IRON_2[3], 0.9)
        r.bg:SetAllPoints()
        r.cmd = Skin.RoleText(r, "body")
        r.cmd:SetPoint("LEFT", Skin.PAD, 0)
        r.cmd:SetWidth(CMD_W)
        r.cmd:SetWordWrap(false)
        r.desc = Skin.RoleText(r, "small")
        r.desc:SetPoint("LEFT", r.cmd, "RIGHT", Skin.PAD, 0)
        r.desc:SetPoint("RIGHT", -Skin.PAD, 0)
        r.desc:SetWordWrap(false)
        r.hl = r:CreateTexture(nil, "HIGHLIGHT")
        r.hl:SetTexture(Skin.FLAT)
        r.hl:SetVertexColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], 0.07)
        r.hl:SetAllPoints()
        -- click: the command goes into the chat box, ready to finish and send
        r:SetScript("OnClick", function(self)
            if not self.c or self.isAddon then return end       -- an add-on row: nothing to type
            local text = self.c:match("^(/%S+%s?%S*)") or self.c
            text = text:gsub("%s*[<%[|].*$", "")
            if ChatFrame_OpenChat then ChatFrame_OpenChat(text .. " ") end
        end)
        -- (1.9.5) the full description on hover (long ones are cut in the row)
        r:SetScript("OnEnter", function(self)
            if not (self.c and self.d and self.d ~= "") then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(self.c, 1, 1, 1)
            GameTooltip:AddLine(self.d, 0.85, 0.85, 0.85, true)
            if not self.isAddon then
                Skin.AddClickHint(GameTooltip, "Click: put it in the chat box", "Clique: colocar no chat")
            end
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", function() GameTooltip:Hide() end)
        return r
    end, function(r, e)
        if e.group then
            -- a group heading: gold, no row fill
            r.c = nil
            r.d = nil
            r.isAddon = nil
            r.bg:SetAlpha(0)
            r.cmd:SetText(Hex(Skin.GOLD) .. (HelpPT() and e.groupPt or e.group) .. "|r")
            r.desc:SetText("")
            return
        end
        r.isAddon = e.addon
        if e.addon then
            -- (2.1.0) an add-on that works with this one: name, on or not, what it adds
            -- (2.5.0) the state is a word too, not the colour alone
            local on = e.on
            r.c = e[2] .. (on and L2("  (on)", "  (ligado)") or L2("  (not installed or off)", "  (não instalado ou desligado)"))
            r.d = HelpPT() and e[4] or e[3]
            r.bg:SetAlpha(1)
            r.cmd:SetText((on and GOOD or Hex(Skin.BEIGE_DIM)) .. e[2] .. "|r  " .. Hex(Skin.BEIGE_DIM)
                .. (on and L2("on", "ligado") or L2("off", "desligado")) .. "|r")
            r.desc:SetText(r.d)
            return
        end
        r.c = e[1]
        r.d = HelpPT() and e[3] or e[2]
        r.bg:SetAlpha(1)
        r.cmd:SetText(Skin.HEX.bright .. e[1] .. "|r")
        r.desc:SetText(HelpPT() and e[3] or e[2])
    end)
    page.list:SetPoint("TOPLEFT", page, "TOPLEFT", 0, page.header.bottom)
    page.list:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 16)     -- 16: room for the list's count line
end

local function RefreshCommands(page)
    page.header:SetTitle("Commands", "Comandos")
    page.header:Refresh()
    -- (2.1.0) the commands, then the add-ons that work together with this one
    -- (green: on now). Built once per language; on / off is read each time.
    local items = {}
    for _, e in ipairs(TRM.Commands or {}) do items[#items + 1] = e end
    if TRM.WorksWith then
        local C = _G.C_AddOns
        local isLoaded = (C and C.IsAddOnLoaded) or _G.IsAddOnLoaded
        items[#items + 1] = { group = "Companion add-on", groupPt = "Addon companheiro" }
        for _, a in ipairs(TRM.WorksWith) do
            local ok, on = false, false
            if isLoaded then ok, on = pcall(isLoaded, a[1]) end
            items[#items + 1] = { addon = true, on = ok and on and true or false, a[1], a[2], a[3], a[4] }
        end
    end
    page.list.items = items
    page.list:Refresh()
end

-------------------------------------------------------------------------------
-- (2.6.0) Changelog: release notes, one block per minor version, grouped by
-- module (TRM.Changelog in Data/Help.lua). Layout, top to bottom, in the scroll:
--   band 26 (light gold fill + gold rule): "v2.5" (section) and, dim,
--        "2.5.0 - 2.5.6  -  2026-12-05  -  Azr" (meta); text inside at PAD_S
--   GAP 8, the headline (body)
--   per module: GAP 8, icon 16 + GAP 8 + its name (section), then the bullets
--        (body, a gold "-" hanging at x 24, text at 36), GAP_S 4 apart
--   GAP_L 16 before the next release; PAD 12 under the last one.
-- An old entry (items / itemsPt, no sections) shows its bullets under the band.
-------------------------------------------------------------------------------
local MODULE_ICON = {
    regen = "Interface\\Icons\\Spell_Nature_Regenerate",
    gear = "Interface\\Icons\\INV_Chest_Plate06",
    dungeons = "Interface\\Icons\\INV_Misc_Map_01",
    talents = "Interface\\Icons\\Ability_Warrior_DefensiveStance",
    qol = "Interface\\Icons\\INV_Misc_Bag_10",
    interface = "Interface\\Icons\\INV_Misc_Note_01",
    data = "Interface\\Icons\\INV_Misc_Book_09",
}
local ICON_FALLBACK = "Interface\\Icons\\INV_Misc_QuestionMark"
local BAND_H = 26
local ICON_S = 16
local INDENT = ICON_S + Skin.GAP        -- 24: bullets line up with the module name
local DASH_W = 12                       -- the hanging "-" before a bullet's text

-- the text of an entry or section in the chosen language (the other one when missing)
local function Pick(pt, en, ptText)
    if pt then return ptText or en end
    return en or ptText
end

-- A font string of one role from a pool. Changelog text is already in the
-- chosen language, so the word translator Skin.Text puts on SetText is
-- skipped (removing the field brings back the widget's own SetText).
local function NewNotes(content)
    local N = { pools = {}, used = {}, bands = {}, icons = {}, nband = 0, nicon = 0 }
    function N:Reset()
        for _, pool in pairs(self.pools) do
            for _, fs in ipairs(pool) do fs:Hide() end
        end
        for _, b in ipairs(self.bands) do b:Hide() end
        for _, t in ipairs(self.icons) do t:Hide() end
        self.used, self.nband, self.nicon = {}, 0, 0
    end
    function N:Width()
        return math.max(200, (content:GetWidth() or 600) - 4)
    end
    -- a wrapped text block at (x, y), w wide; returns the font string
    function N:Text(role, text, x, y, w)
        local pool = self.pools[role]
        if not pool then
            pool = {}
            self.pools[role] = pool
        end
        local i = (self.used[role] or 0) + 1
        self.used[role] = i
        local fs = pool[i]
        if not fs then
            fs = Skin.RoleText(content, role)
            fs.SetText = nil
            if fs.SetJustifyV then fs:SetJustifyV("TOP") end
            pool[i] = fs
        end
        local c = Skin[(Skin.ROLES[role] or Skin.ROLES.body)[2]]       -- themes switch live
        fs:SetTextColor(c[1], c[2], c[3])
        fs:ClearAllPoints()
        fs:SetPoint("TOPLEFT", x, y)
        fs:SetWidth(w)
        fs:SetWordWrap(true)
        fs:SetText(text)
        fs:Show()
        return fs
    end
    -- the release band: version, then the dim range, date and author
    function N:Band(y, w, version, meta)
        self.nband = self.nband + 1
        local b = self.bands[self.nband]
        if not b then
            b = CreateFrame("Frame", nil, content)
            b:SetHeight(BAND_H)
            b.bg = b:CreateTexture(nil, "BACKGROUND")
            b.bg:SetTexture(Skin.FLAT)
            b.bg:SetAllPoints()
            b.line = b:CreateTexture(nil, "ARTWORK")
            b.line:SetTexture(Skin.FLAT)
            b.line:SetHeight(1)
            b.line:SetPoint("BOTTOMLEFT", 0, 0)
            b.line:SetPoint("BOTTOMRIGHT", 0, 0)
            b.ver = Skin.RoleText(b, "section")
            b.ver.SetText = nil
            b.ver:SetPoint("LEFT", Skin.PAD_S, 0)
            b.ver:SetWordWrap(false)
            b.meta = Skin.RoleText(b, "meta")
            b.meta.SetText = nil
            b.meta:SetPoint("LEFT", b.ver, "RIGHT", Skin.GAP, 0)
            b.meta:SetPoint("RIGHT", b, "RIGHT", -Skin.PAD_S, 0)
            b.meta:SetWordWrap(false)
            self.bands[self.nband] = b
        end
        b.bg:SetVertexColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3], 0.06)
        b.line:SetVertexColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3], 0.45)
        b.ver:SetTextColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3])
        b.meta:SetTextColor(Skin.BEIGE_DIM[1], Skin.BEIGE_DIM[2], Skin.BEIGE_DIM[3])
        b.ver:SetText(version)
        b.ver:SetWidth(math.ceil(Skin.TextWidth(b.ver)) + 2)
        b.meta:SetText(meta)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", content, "TOPLEFT", 0, y)
        b:SetWidth(w)
        b:Show()
    end
    -- a module's icon at (x, y)
    function N:Icon(tex, x, y)
        self.nicon = self.nicon + 1
        local t = self.icons[self.nicon]
        if not t then
            t = content:CreateTexture(nil, "ARTWORK")
            t:SetSize(ICON_S, ICON_S)
            t:SetTexCoord(0.08, 0.92, 0.08, 0.92)          -- trims the icon's own border
            self.icons[self.nicon] = t
        end
        t:SetTexture(tex or ICON_FALLBACK)
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", content, "TOPLEFT", x, y)
        t:Show()
        return t
    end
    -- bullets from x: a gold "-" hanging, the text beside it; returns the new y
    function N:Bullets(list, x, y, w)
        local gold = Hex(Skin.GOLD)
        for _, text in ipairs(list or {}) do
            y = y - Skin.GAP_S
            self:Text("body", gold .. "-|r", x, y, DASH_W)
            local fs = self:Text("body", text, x + DASH_W, y, w - x - DASH_W)
            y = y - math.max(Skin.LINE_H, fs:GetStringHeight())
        end
        return y
    end
    return N
end

local RefreshChangelog

local function BuildChangelog(page)
    page.header = Skin.PageHeader(page, "Changelog", "Novidades", function()
        return string.format(L2("v%s - the version you have", "v%s - a versão que você tem"), tostring(TRM.version or "?"))
    end)
    local scroll = CreateFrame("ScrollFrame", nil, page, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", page, "TOPLEFT", 0, page.header.bottom)
    scroll:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -26, 0)       -- 26: the template's scroll bar sits outside on the right
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(600, 10)
    scroll:SetScrollChild(content)
    -- a new width re-wraps the notes (only when shown and the width really changed)
    scroll:SetScript("OnSizeChanged", function(_, w)
        content:SetWidth(w)
        local rounded = math.floor(w + 0.5)
        if page.notesW and page.notesW ~= rounded and page:IsVisible() then RefreshChangelog(page) end
    end)
    page.notes = NewNotes(content)
    page.content = content
end

RefreshChangelog = function(page)
    page.header:SetTitle("Changelog", "Novidades")
    page.header:Refresh()
    local N = page.notes
    N:Reset()
    local pt = HelpPT()
    local w = N:Width()
    page.notesW = math.floor((page.content:GetWidth() or 0) + 0.5)
    local y = 0
    for i, v in ipairs(TRM.Changelog or {}) do
        if i > 1 then y = y - Skin.GAP_L end
        local meta = {}
        if v.range and v.range ~= v.version then meta[#meta + 1] = v.range end
        if v.date then meta[#meta + 1] = v.date end
        if v.by then meta[#meta + 1] = v.by end
        N:Band(y, w, "v" .. tostring(v.version), table.concat(meta, "  -  "))
        y = y - BAND_H
        local title = Pick(pt, v.title, v.titlePt)
        if title then
            y = y - Skin.GAP
            local fs = N:Text("body", title, 0, y, w)
            y = y - math.max(Skin.LINE_H, fs:GetStringHeight())
        end
        if v.sections then
            for _, s in ipairs(v.sections) do
                y = y - Skin.GAP
                N:Icon(MODULE_ICON[s.key], 0, y)
                local name = N:Text("section", Pick(pt, s.name, s.namePt) or tostring(s.key), INDENT, y - 1, w - INDENT)
                y = y - math.max(ICON_S, name:GetStringHeight())
                y = N:Bullets(Pick(pt, s.items, s.itemsPt), INDENT, y, w)
            end
        else
            -- an entry from before the release notes: its plain list
            y = N:Bullets(Pick(pt, v.items, v.itemsPt), 0, y - Skin.GAP_S, w)
        end
    end
    page.content:SetHeight(math.max(1, -y + Skin.PAD))
end

-------------------------------------------------------------------------------
-- (1.9.1) What's new: the first time the Companion opens on a new version, a
-- card over it says what changed for you in that version (its own lines, in
-- your language) and how many versions you skipped. "See all" opens the
-- Changelog tab, "Got it" closes it until the next version.
-- (2.6.0) The notes cover a minor version ("2.6" for 2.6.0, 2.6.1...): the card
-- shows that entry's headline, then the first bullet of each module with the
-- module's icon in front (5 at most).
-------------------------------------------------------------------------------
-- "2.5.6" -> { 2, 5, 6 }; two versions compared part by part (a missing part is 0)
local function VerParts(s)
    local t = {}
    for n in tostring(s or ""):gmatch("%d+") do t[#t + 1] = tonumber(n) end
    return t
end
local function VerCmp(a, b)
    local x, y = VerParts(a), VerParts(b)
    for i = 1, math.max(#x, #y) do
        local p, q = x[i] or 0, y[i] or 0
        if p ~= q then return p < q and -1 or 1 end
    end
    return 0
end

-- the index of the changelog entry that covers a version: the same version,
-- its minor ("2.6" for "2.6.1") or a patch range ("2.5.0 - 2.5.6") holding it
local function EntryIndex(ver)
    if not (ver and TRM.Changelog) then return nil end
    ver = tostring(ver)
    local minor = ver:match("^(%d+%.%d+)")
    for i, v in ipairs(TRM.Changelog) do
        if v.version == ver or (minor and v.version == minor) then return i end
        local lo, hi = tostring(v.range or ""):match("^%s*([%d%.]+)%s*%-%s*([%d%.]+)")
        if lo and VerCmp(ver, lo) >= 0 and VerCmp(ver, hi) <= 0 then return i end
    end
    return nil
end

-- the card's lines for an entry: the headline, then the bullets
local function NewsLines(v, pt)
    local lines = {}
    if v.sections then
        for _, s in ipairs(v.sections) do
            local list = Pick(pt, s.items, s.itemsPt)
            if list and list[1] then
                lines[#lines + 1] = "|T" .. (MODULE_ICON[s.key] or ICON_FALLBACK) .. ":14:14:0:0:64:64:5:59:5:59|t  " .. list[1]
                if #lines >= 5 then break end
            end
        end
    else
        for _, text in ipairs(Pick(pt, v.items, v.itemsPt) or {}) do
            lines[#lines + 1] = Hex(Skin.GOLD) .. "-|r  " .. text
        end
    end
    return Pick(pt, v.title, v.titlePt), lines
end

local card
local function NewsCard()
    -- a rebuilt Companion (theme or language switch) gets a new card
    if card and card:GetParent() == BK.book then return card end
    if card then card:Hide() end
    card = Skin.Panel(nil, BK.book, 560, 200, 0.98)
    card:SetFrameStrata("DIALOG")
    card:SetPoint("CENTER", BK.book, "CENTER", 0, 20)
    card:EnableMouse(true)
    card.icon = card:CreateTexture(nil, "ARTWORK")
    card.icon:SetTexture(Skin.LOGO)
    card.icon:SetSize(40, 40)
    card.icon:SetPoint("TOPLEFT", 18, -16)
    card.title = Skin.Text(card, "GameFontNormal")
    Skin.TitleFont(card.title, 16)        -- (2.5.0) pop-up titles are TitleFont 16 (docs/LAYOUT.md)
    card.title:SetTextColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3])
    card.title:SetPoint("TOPLEFT", card.icon, "TOPRIGHT", 12, -2)
    card.sub = Skin.Text(card, "GameFontDisableSmall")
    card.sub:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", 0, -4)
    -- (2.6.0) the headline; like the lines, already in your language (no word translator)
    card.head = Skin.RoleText(card, "body")
    card.head.SetText = nil
    card.head:SetWidth(512)
    card.lines = {}
    card.ok = Skin.Button(card, "", 110, 24, function()
        TRM.db.newsSeen = TRM.version
        card:Hide()
    end)
    card.ok:SetPoint("BOTTOMRIGHT", -18, 16)
    card.ok:SetPrimary(true)
    card.all = Skin.Button(card, "", 110, 24, function()
        TRM.db.newsSeen = TRM.version
        card:Hide()
        TRM:OpenBook("changelog", true)
    end)
    card.all:SetPoint("RIGHT", card.ok, "LEFT", -8, 0)
    return card
end

function BK.ShowWhatsNew()
    if not (BK.book and TRM.Changelog and TRM.Changelog[1]) then return end
    local seen = TRM.db.newsSeen
    if seen == TRM.version then return end
    local idx = EntryIndex(TRM.version)
    if not idx then return end      -- no entry for this version: nothing to say
    local v = TRM.Changelog[idx]
    local pt = HelpPT()
    local c = NewsCard()
    c.title:SetText(string.format(pt and "Novidades da %s" or "What's new in %s", v.version))
    -- versions between your last look and now (a version seen that isn't listed: say nothing)
    local skipped = 0
    local sidx = seen and EntryIndex(seen)
    if sidx and sidx > idx + 1 then skipped = sidx - idx - 1 end
    c.sub:SetText(skipped > 0 and string.format(pt and "+%d versões desde a sua última olhada - veja todas em Novidades" or "+%d more versions since your last look - all in the Changelog", skipped)
        or (pt and "O que mudou para você nesta versão" or "What changed for you in this version"))
    c.ok:SetText(pt and "Entendi" or "Got it")
    c.all:SetText(pt and "Ver tudo" or "See all")
    local title, items = NewsLines(v, pt)
    local y = -70
    if title then
        c.head:ClearAllPoints()
        c.head:SetPoint("TOPLEFT", 24, y)
        c.head:SetTextColor(Skin.TEXT[1], Skin.TEXT[2], Skin.TEXT[3])
        c.head:SetText(Skin.HEX.bright .. title .. "|r")
        c.head:Show()
        y = y - math.max(16, c.head:GetStringHeight()) - 12
    else
        c.head:Hide()
    end
    for i, text in ipairs(items) do
        local fs = c.lines[i]
        if not fs then
            fs = Skin.Text(c, "GameFontHighlight")
            fs.SetText = nil
            fs:SetJustifyH("LEFT")
            fs:SetSpacing(2)
            c.lines[i] = fs
        end
        fs:ClearAllPoints()
        fs:SetPoint("TOPLEFT", 24, y)
        fs:SetWidth(512)
        fs:SetText(text)
        fs:Show()
        y = y - math.max(16, fs:GetStringHeight()) - 8
    end
    for i = #items + 1, #c.lines do c.lines[i]:Hide() end
    c:SetHeight(-y + 50)
    c:Show()
    c:Raise()
end

-- what the window and the other tabs call
BK.BuildCommands = BuildCommands
BK.RefreshCommands = RefreshCommands
BK.BuildChangelog = BuildChangelog
BK.RefreshChangelog = RefreshChangelog
