-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local Skin = TRM.Skin
local BK = TRM.BookUI
local NewFlow = BK.NewFlow

-------------------------------------------------------------------------------
-- Commands: every slash command, grouped; click one to put it in the chat box.
-- Changelog: what changed in each version.
-------------------------------------------------------------------------------
local function HelpPT() return TRM.db and TRM.db.lang == "pt" end

local function BuildCommands(page)
    page.title = Skin.Text(page, "GameFontNormal")
    Skin.TitleFont(page.title, 17)
    page.title:SetTextColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3])
    page.title:SetPoint("TOPLEFT", 6, -4)
    page.hint = Skin.Text(page, "GameFontDisableSmall")
    page.hint:SetPoint("LEFT", page.title, "RIGHT", 14, -1)
    page.list = Skin.List(page, 26, 20, function(parent)
        local r = CreateFrame("Button", nil, parent)
        r:SetHeight(26)
        r.bg = Skin.Fill(r, Skin.IRON_2[1], Skin.IRON_2[2], Skin.IRON_2[3], 0.9)
        r.bg:SetAllPoints()
        r.cmd = r:CreateFontString(nil, "OVERLAY")
        r.cmd:SetFont("Fonts\\ARIALN.TTF", 13, "")
        r.cmd:SetPoint("LEFT", 10, 0)
        r.cmd:SetWidth(360)
        r.cmd:SetJustifyH("LEFT")
        r.cmd:SetWordWrap(false)
        r.desc = Skin.Text(r, "GameFontHighlightSmall")
        r.desc:SetPoint("LEFT", r.cmd, "RIGHT", 12, 0)
        r.desc:SetPoint("RIGHT", -10, 0)
        r.desc:SetWordWrap(false)
        r.desc:SetTextColor(Skin.TEXT[1], Skin.TEXT[2], Skin.TEXT[3])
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
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", function() GameTooltip:Hide() end)
        return r
    end, function(r, e)
        if e.group then
            r.c = nil
            r.d = nil
            r.bg:SetAlpha(0)
            r.cmd:SetText(Skin.HEX.accent .. (HelpPT() and e.groupPt or e.group) .. "|r")
            r.desc:SetText("")
            return
        end
        r.isAddon = e.addon
        if e.addon then
            -- (2.1.0) an add-on that works with this one: name, on or not, what it adds
            local on = e.on
            r.c = e[2] .. (on and (HelpPT() and "  (ligado)" or "  (on)") or (HelpPT() and "  (não instalado ou desligado)" or "  (not installed or off)"))
            r.d = HelpPT() and e[4] or e[3]
            r.bg:SetAlpha(1)
            r.cmd:SetText((on and "|cff7fd99a" or "|cff9c9c9c") .. e[2] .. "|r")
            r.desc:SetText(r.d)
            return
        end
        r.c = e[1]
        r.d = HelpPT() and e[3] or e[2]
        r.bg:SetAlpha(1)
        r.cmd:SetText(Skin.HEX.bright .. e[1] .. "|r")
        r.desc:SetText(HelpPT() and e[3] or e[2])
    end)
    page.list:SetPoint("TOPLEFT", 4, -32)
    page.list:SetPoint("BOTTOMRIGHT", -4, 20)
end

local function RefreshCommands(page)
    page.title:SetText(HelpPT() and "Comandos" or "Commands")
    page.hint:SetText(HelpPT() and "/trc e /trm aceitam os mesmos comandos. Clique em um comando para colocá-lo no chat."
        or "/trc and /trm take the same commands. Click one to put it in the chat box.")
    -- (2.1.0) the commands, then the add-ons that work together with this one
    -- (green: on now). Built once per language; on / off is read each time.
    local items = {}
    for _, e in ipairs(TRM.Commands or {}) do items[#items + 1] = e end
    if TRM.WorksWith then
        local C = _G.C_AddOns
        local isLoaded = (C and C.IsAddOnLoaded) or _G.IsAddOnLoaded
        items[#items + 1] = { group = "Works together with", groupPt = "Funciona junto com" }
        for _, a in ipairs(TRM.WorksWith) do
            local ok, on = false, false
            if isLoaded then ok, on = pcall(isLoaded, a[1]) end
            items[#items + 1] = { addon = true, on = ok and on and true or false, a[1], a[2], a[3], a[4] }
        end
    end
    page.list.items = items
    page.list:Refresh()
end

local function BuildChangelog(page)
    page.title = Skin.Text(page, "GameFontNormal")
    Skin.TitleFont(page.title, 17)
    page.title:SetTextColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3])
    page.title:SetPoint("TOPLEFT", 6, -4)
    local scroll = CreateFrame("ScrollFrame", nil, page, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 4, -34)
    scroll:SetPoint("BOTTOMRIGHT", -26, 20)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(600, 10)
    scroll:SetScrollChild(content)
    scroll:SetScript("OnSizeChanged", function(_, w) content:SetWidth(w) end)
    page.flow = NewFlow(content)
end

local function RefreshChangelog(page)
    page.title:SetText(HelpPT() and "Novidades" or "Changelog")
    local flow = page.flow
    flow:Reset()
    for _, v in ipairs(TRM.Changelog or {}) do
        flow:Header("v" .. v.version .. "  |cffa09d97" .. v.date .. (v.by and ("  -  " .. v.by) or "") .. "|r")
        -- (1.9.1) in Portuguese where the version has it
        for _, item in ipairs(HelpPT() and v.itemsPt or v.items) do
            flow:Text("-  " .. item, "GameFontHighlight", nil, 4, 6)
        end
    end
    flow:Finish()
end

-------------------------------------------------------------------------------
-- (1.9.1) What's new: the first time the Companion opens on a new version, a
-- card over it says what changed for you in that version (its own lines, in
-- your language) and how many versions you skipped. "See all" opens the
-- Changelog tab, "Got it" closes it until the next version.
-------------------------------------------------------------------------------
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
    Skin.TitleFont(card.title, 19)
    card.title:SetTextColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3])
    card.title:SetPoint("TOPLEFT", card.icon, "TOPRIGHT", 12, -2)
    card.sub = Skin.Text(card, "GameFontDisableSmall")
    card.sub:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", 0, -4)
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
    local v = TRM.Changelog[1]
    if v.version ~= TRM.version then return end     -- no entry for this version: nothing to say
    local pt = HelpPT()
    local c = NewsCard()
    c.title:SetText(string.format(pt and "Novidades da %s" or "What's new in %s", v.version))
    -- versions between your last look and now
    local skipped = 0
    if seen then
        for i = 2, #TRM.Changelog do
            if TRM.Changelog[i].version == seen then break end
            skipped = skipped + 1
        end
        if skipped >= #TRM.Changelog - 1 then skipped = 0 end    -- the version seen isn't listed: say nothing
    end
    c.sub:SetText(skipped > 0 and string.format(pt and "+%d versões desde a sua última olhada - veja todas em Novidades" or "+%d more versions since your last look - all in the Changelog", skipped)
        or (pt and "O que mudou para você nesta versão" or "What changed for you in this version"))
    c.ok:SetText(pt and "Entendi" or "Got it")
    c.all:SetText(pt and "Ver tudo" or "See all")
    local items = pt and v.itemsPt or v.items
    local y = -70
    for i, text in ipairs(items) do
        local fs = c.lines[i]
        if not fs then
            fs = Skin.Text(c, "GameFontHighlight")
            fs:SetPoint("LEFT", c, "LEFT", 24, 0)
            fs:SetWidth(512)
            fs:SetJustifyH("LEFT")
            fs:SetSpacing(2)
            c.lines[i] = fs
        end
        fs:ClearAllPoints()
        fs:SetPoint("TOPLEFT", 24, y)
        fs:SetWidth(512)
        fs:SetText("|cffd9b95a-|r  " .. text)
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
