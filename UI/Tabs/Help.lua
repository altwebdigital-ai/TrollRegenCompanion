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
    page.title:SetFont("Fonts\\MORPHEUS.TTF", 17, "")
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
            if not self.c then return end
            local text = self.c:match("^(/%S+%s?%S*)") or self.c
            text = text:gsub("%s*[<%[|].*$", "")
            if ChatFrame_OpenChat then ChatFrame_OpenChat(text .. " ") end
        end)
        return r
    end, function(r, e)
        if e.group then
            r.c = nil
            r.bg:SetAlpha(0)
            r.cmd:SetText(Skin.HEX.accent .. (HelpPT() and e.groupPt or e.group) .. "|r")
            r.desc:SetText("")
            return
        end
        r.c = e[1]
        r.bg:SetAlpha(1)
        r.cmd:SetText(Skin.HEX.bright .. e[1] .. "|r")
        r.desc:SetText(HelpPT() and e[3] or e[2])
    end)
    page.list:SetPoint("TOPLEFT", 4, -32)
    page.list:SetPoint("BOTTOMRIGHT", -4, 20)
end

local function RefreshCommands(page)
    page.title:SetText(HelpPT() and "Comandos" or "Commands")
    page.hint:SetText(HelpPT() and "/trc e /trm aceitam os mesmos comandos. Clique num comando para coloca-lo no chat."
        or "/trc and /trm take the same commands. Click one to put it in the chat box.")
    page.list.items = TRM.Commands or {}
    page.list:Refresh()
end

local function BuildChangelog(page)
    page.title = Skin.Text(page, "GameFontNormal")
    page.title:SetFont("Fonts\\MORPHEUS.TTF", 17, "")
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
    page.title:SetText("Changelog")
    local flow = page.flow
    flow:Reset()
    for _, v in ipairs(TRM.Changelog or {}) do
        flow:Header("v" .. v.version .. "  |cff77736a" .. v.date .. (v.by and ("  -  " .. v.by) or "") .. "|r")
        for _, item in ipairs(v.items) do
            flow:Text("-  " .. item, "GameFontHighlight", nil, 4, 6)
        end
    end
    flow:Finish()
end

-- what the window and the other tabs call
BK.BuildCommands = BuildCommands
BK.RefreshCommands = RefreshCommands
BK.BuildChangelog = BuildChangelog
BK.RefreshChangelog = RefreshChangelog
