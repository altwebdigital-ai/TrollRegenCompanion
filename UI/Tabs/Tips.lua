-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local Skin = TRM.Skin
local BK = TRM.BookUI

-------------------------------------------------------------------------------
-- Tips & analysis: what your own fights say about your gear, in sentences.
--   1. "Krol'dok set or more Spirit?" (BK.BuildKroldokCard, from Home.lua)
--   2. "What your stats are worth": 100 armor, 10 Defense and 10 Spirit in hp/s
--      (TRM.Smart:ExchangeRate), and what 100 armor is worth in Spirit.
-- Under the page header the sections sit on a scroll child, the same way Home
-- does it: when they are taller than the page the mouse wheel scrolls (shift:
-- a whole page) and a thin marker on the right edge shows where you are.
--
-- Arithmetic at the smallest page, 834 x 584: header 28 + GAP 8 -> scroll area
-- 834 x 548, width less GUTTER 6 = 828.
--   Krol'dok card   folded 28; open 28 + verdict + rows + foot + PAD (<= 184)
--   Stats section   band 28 + 3 rows x 22 + gap 6 + equivalence 18 + gap 8
--                   + foot 16 + PAD 12 = 152
--   Both: 184 + 8 + 152 = 344 <= 548: no scroll at the smallest page.
-------------------------------------------------------------------------------

local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

local GUTTER = 6                -- the scroll marker's lane
local ROW_H = 22                -- one stat row
local STATS_H = Skin.SECTION_HEAD + 3 * ROW_H + 6 + 18 + Skin.GAP + Skin.LINE_H + Skin.PAD     -- 152

-- an icon in front of a section title
local function SectionIcon(s, tex)
    if not (s and s.title and tex) then return end
    local _, rel, rp, x, y = s.title:GetPoint(1)
    local ic = s:CreateTexture(nil, "ARTWORK")
    ic:SetSize(16, 16)
    ic:SetPoint("LEFT", rel or s, rp or "TOPLEFT", x or Skin.PAD, y or 0)
    ic:SetTexture(tex)
    ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    s.title:ClearAllPoints()
    s.title:SetPoint("LEFT", ic, "RIGHT", 6, 0)
    s.titleIcon = ic
end

-------------------------------------------------------------------------------
-- Scroll area (the Home approach)
-------------------------------------------------------------------------------
local function BuildScroll(page, head)
    local scroll = CreateFrame("ScrollFrame", nil, page)
    scroll:SetPoint("TOPLEFT", page, "TOPLEFT", 0, head.bottom)
    scroll:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0)
    local body = CreateFrame("Frame", nil, scroll)
    body:SetSize(834, 548)
    scroll:SetScrollChild(body)
    page.scroll, page.body = scroll, body

    page.thumb = page:CreateTexture(nil, "OVERLAY")
    page.thumb:SetTexture("Interface\\Buttons\\WHITE8X8")
    page.thumb:SetWidth(2)
    page.thumb:Hide()
    function page.UpdateThumb()
        local range = scroll:GetVerticalScrollRange() or 0
        local h = scroll:GetHeight() or 0
        if range <= 0 or h <= 0 then
            page.thumb:Hide()
            return
        end
        local c = Skin.BEIGE
        page.thumb:SetVertexColor(c[1], c[2], c[3], 0.55)
        local th = math.max(16, h * h / (h + range))
        page.thumb:SetHeight(th)
        page.thumb:ClearAllPoints()
        page.thumb:SetPoint("TOPRIGHT", scroll, "TOPRIGHT", -1, -(h - th) * ((scroll:GetVerticalScroll() or 0) / range))
        page.thumb:Show()
    end
    function page.ScrollBy(delta)
        local range = scroll:GetVerticalScrollRange() or 0
        local step = IsShiftKeyDown() and math.max(40, (scroll:GetHeight() or 0) - 40) or 40
        local v = math.max(0, math.min(range, (scroll:GetVerticalScroll() or 0) - delta * step))
        scroll:SetVerticalScroll(v)
        page.UpdateThumb()
    end
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(_, delta) page.ScrollBy(delta) end)

    page.stack = {}
    function page.Stack()
        local w = body:GetWidth() or 0
        if w < 10 then w = 834 end
        local sig = { w, scroll:GetHeight() or 0 }
        for _, s in ipairs(page.stack) do sig[#sig + 1] = math.floor((s:GetHeight() or 0) + 0.5) end
        sig = table.concat(sig, ",")
        if sig ~= page.stackSig then
            page.stackSig = sig
            local y = 0
            for _, s in ipairs(page.stack) do
                s:ClearAllPoints()
                s:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -y)
                s:SetWidth(w - GUTTER)
                y = y + math.floor((s:GetHeight() or 0) + 0.5) + Skin.GAP
            end
            body:SetHeight(math.max(y - Skin.GAP, scroll:GetHeight() or 0, 1))
        end
        if scroll.UpdateScrollChildRect then scroll:UpdateScrollChildRect() end
        local range = scroll:GetVerticalScrollRange() or 0
        if (scroll:GetVerticalScroll() or 0) > range then scroll:SetVerticalScroll(range) end
        page.UpdateThumb()
    end
    scroll:SetScript("OnSizeChanged", function(_, w)
        if w and w > 10 then body:SetWidth(w) end
        page.Stack()
    end)
end

-------------------------------------------------------------------------------
-- "What your stats are worth"
-------------------------------------------------------------------------------
local STAT_ICONS = {
    "Interface\\Icons\\INV_Shield_06",              -- armor
    "Interface\\Icons\\Ability_Defend",              -- Defense
    "Interface\\Icons\\Spell_Holy_DivineSpirit",    -- Spirit
}

local function BuildStats(page, body)
    local sc = Skin.Section(body, "What your stats are worth", "Quanto valem seus atributos")
    SectionIcon(sc, "Interface\\Icons\\INV_Misc_Book_09")
    sc:SetHeight(STATS_H)
    local c = sc.content
    sc.rows = {}
    for i = 1, 3 do
        local ic = c:CreateTexture(nil, "ARTWORK")
        ic:SetSize(18, 18)
        ic:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -(i - 1) * ROW_H - 2)
        ic:SetTexture(STAT_ICONS[i])
        ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        local t = Skin.RoleText(c, "body")
        t:SetPoint("LEFT", ic, "RIGHT", Skin.GAP, 0)
        t:SetPoint("RIGHT", c, "RIGHT", 0, 0)
        t:SetHeight(ROW_H)
        t:SetWordWrap(false)
        Skin.HoverText(t)
        sc.rows[i] = t
    end
    -- the armor in Spirit equivalence
    sc.rate = Skin.RoleText(c, "section")
    sc.rate:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -(3 * ROW_H + 6))
    sc.rate:SetPoint("RIGHT", c, "RIGHT", 0, 0)
    sc.rate:SetWordWrap(false)
    Skin.HoverText(sc.rate)
    sc.foot = Skin.RoleText(c, "hint")
    sc.foot:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", 0, 0)
    sc.foot:SetPoint("RIGHT", c, "RIGHT", 0, 0)
    sc.foot:SetWordWrap(false)
    Skin.HoverText(sc.foot)
    return sc
end

local function RefreshStats(sc)
    if not sc then return end
    sc:SetTitle("What your stats are worth", "Quanto valem seus atributos")
    local S = TRM.Smart
    local ok, r = false, nil
    if S and S.ExchangeRate then ok, r = pcall(S.ExchangeRate, S) end
    if not (ok and r) then r = {} end
    local measured = r.phys and r.phys > 0
    local need = L2("fight a few pulls to measure it", "lute algumas vezes para medir")
    local rows = sc.rows
    if measured and r.arm100 then
        rows[1]:SetText(string.format(L2("100 armor  =  |cff7fd99a%+.2f hp/s|r less damage taken", "100 de armadura  =  |cff7fd99a%+.2f hp/s|r a menos de dano recebido"), r.arm100))
    else
        rows[1]:SetText(L2("100 armor  =  ", "100 de armadura  =  ") .. need)
    end
    if measured and r.def10 then
        rows[2]:SetText(string.format(L2("10 Defense  =  |cff7fd99a%+.2f hp/s|r less damage taken", "10 de Defesa  =  |cff7fd99a%+.2f hp/s|r a menos de dano recebido"), r.def10))
    else
        rows[2]:SetText(L2("10 Defense  =  ", "10 de Defesa  =  ") .. need)
    end
    if r.spi10 and r.spi10 > 0 then
        rows[3]:SetText(string.format(L2("10 Spirit  =  |cff7fd99a%+.2f hp/s|r of regen while you fight", "10 de Espírito  =  |cff7fd99a%+.2f hp/s|r de regen enquanto você luta"), r.spi10))
    else
        rows[3]:SetText(L2("10 Spirit  =  no regen in combat for you", "10 de Espírito  =  sem regen em combate para você"))
    end
    if r.armorInSpirit then
        sc.rate:SetText(string.format(L2("For you, 100 armor is worth about %.0f Spirit", "Para você, 100 de armadura valem uns %.0f de Espírito"), r.armorInSpirit))
    else
        sc.rate:SetText(L2("Armor in Spirit: ", "Armadura em Espírito: ") .. need)
    end
    if measured and r.fights then
        sc.foot:SetText(string.format(L2("From your last %d fights: %.1f physical damage/s taken (fight with a shield for the best numbers)",
            "Das suas últimas %d lutas: %.1f de dano físico/s recebido (lute de escudo para ter os melhores números)"), r.fights, r.phys))
    else
        sc.foot:SetText(L2("No fights measured yet: pull a few mobs and the numbers fill in.", "Nenhuma luta medida ainda: lute com alguns monstros e os números aparecem."))
    end
    sc:SetNote("")
end

-------------------------------------------------------------------------------
-- Build / Refresh
-------------------------------------------------------------------------------
function BK.BuildTips(page)
    local head = Skin.PageHeader(page, "Tips & analysis", "Dicas e análises", function() return page.subText or "" end)
    page.head = head
    BuildScroll(page, head)
    local body = page.body
    if BK.BuildKroldokCard then
        page.kroldok = BK.BuildKroldokCard(body)
        page.stack[#page.stack + 1] = page.kroldok
    end
    page.stats = BuildStats(page, body)
    page.stack[#page.stack + 1] = page.stats
    page.Stack()
end

function BK.RefreshTips(page)
    if not (page and page.stats) then return end
    if page.kroldok and BK.RefreshKroldokCard then BK.RefreshKroldokCard(page.kroldok) end
    RefreshStats(page.stats)
    local ok, r = false, nil
    if TRM.Smart and TRM.Smart.ExchangeRate then ok, r = pcall(TRM.Smart.ExchangeRate, TRM.Smart) end
    if ok and r and r.fights and r.phys and r.phys > 0 then
        page.subText = string.format(L2("From your last %d fights", "Das suas últimas %d lutas"), r.fights)
    else
        page.subText = L2("No fights measured yet", "Nenhuma luta medida ainda")
    end
    page.head:Refresh()
    page.Stack()
end
