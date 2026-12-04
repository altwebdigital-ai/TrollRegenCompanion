-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local Skin = TRM.Skin

-- Shared by the window (this file) and the tabs (UI/Tabs/*.lua).
local BK = {}
TRM.BookUI = BK

-- (1.9.5) The Companion window: sidebar tabs in four groups (Regen, Gear, Dungeons & talents, Help), see TAB_DEFS.

local BW, BH = 1200, 700            -- default size; the window can be resized
local MIN_W, MIN_H = 1080, 680      -- Home stacks regen and Target farm on the left
local tabs = {}
local pages = {}

-- Random-suffix rolls that carry Spirit, for a gear-tab slot key or a BiS
-- panel key, at `level`. Returns the Spirit range text or nil.
local SUFFIX_KEY = { MainHand = "OneHand", OffHand = "Shield" }
local function SuffixRoll(key, level)
    if TRM.db.showSuffixHints == false then return nil end     -- Options -> Gear list
    local size = TRM.Guide.SuffixSize[SUFFIX_KEY[key] or key]
    if not size then return nil end
    for _, band in ipairs(TRM.Guide.SuffixRolls) do
        if level >= band[1] and level <= band[2] then
            local v = band[size]
            return (v and v ~= "-") and v or nil
        end
    end
end
local SUFFIX_NAMES = "|cff1eff00\"...of the Whale\"|r (Stamina + Spirit)  or  |cff1eff00\"...of the Boar\"|r (Strength + Spirit)"

local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

local function Header(parent, text, x, y)
    local fs = Skin.Text(parent, "GameFontNormal")
    fs:SetPoint("TOPLEFT", x, y)
    fs:SetText(text)
    return fs
end
BK.pages, BK.tabs = pages, tabs
BK.SuffixRoll, BK.SUFFIX_NAMES, BK.Header = SuffixRoll, SUFFIX_NAMES, Header

-- Armor types to show: Cloth / Leather / Mail / Plate, any mix. The same
-- switches as the Gear finder tab's "Types..." (one setting for the whole add-on).
-- onChange runs after a click so the list can redraw.
function BK.ArmorToggles(parent, onChange)
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetSize(4 * 72 + 50, 20)
    bar.label = Skin.Text(bar, "GameFontNormalSmall")
    bar.label:SetPoint("LEFT", 0, 0)
    bar.label:SetText("Show:")
    bar.label:SetWidth(44)        -- lines up with the Gear finder tab's Sort: / Filter: column
    bar.buttons = {}
    local defs = {}
    for _, d in ipairs(TRM.TYPE_DEFS.armor) do
        if d.key ~= "shield" then defs[#defs + 1] = d end
    end
    local prev
    for i, d in ipairs(defs) do
        local b = Skin.Button(bar, d.label, 68, 20, function(btn)
            TRM:SetTypeEnabled(d.key, not TRM:TypeEnabled(d))
            btn:SetSelected(TRM:TypeEnabled(d))
            if TRM.RefreshGearTab then TRM:RefreshGearTab() end
            if onChange then onChange() end
        end, L2("Click to show or hide " .. d.label:lower() .. " items (same switch as Gear finder > Types)",
            "Clique para mostrar ou esconder itens de " .. TRM.Translate(d.label):lower() .. " (a mesma chave de Achar equipamento > Tipos)"))
        if prev then b:SetPoint("LEFT", prev, "RIGHT", 4, 0) else b:SetPoint("LEFT", bar.label, "RIGHT", 8, 0) end
        b.def = d
        bar.buttons[i] = b
        prev = b
    end
    function bar:Update()
        for _, b in ipairs(self.buttons) do b:SetSelected(TRM:TypeEnabled(b.def)) end
    end
    -- a switch flipped in another tab shows here when this page opens
    bar:SetScript("OnShow", function(self) self:Update() end)
    bar:Update()
    return bar
end
local searchResults
local TAB_PT              -- (2.3.1) filled below; the search uses it for Portuguese tab names

-- Tip strip in the footer: one short, sourced tip for the open tab, a new one
-- every 20 s. Hover for the full tip, its author and link.
local tipIndex = {}
local function ShowTabTip(key)
    local strip = BK.book and BK.book.tipStrip
    if not strip then return end
    local tips = TRM.Dungeon and TRM.Dungeon:TipsForTab(key) or {}
    if #tips == 0 then
        strip:Hide()
        return
    end
    tipIndex[key] = ((tipIndex[key] or 0) % #tips) + 1
    local tip = tips[tipIndex[key]]
    strip.tip = tip
    strip.text:SetText(string.format(L2("|cffffcc4dTip|r  %s  |cffa99b82- %s|r", "|cffffcc4dDica|r  %s  |cffa99b82- %s|r"), tip.short, tip.source.author))
    strip:Show()
end

local function ShowTab(key)
    -- (1.8.0) the auction house is Spirit Watch's
    if key == "ah" then
        TRM:OpenSpiritWatch()
        return
    end
    if BK.picker and key ~= "bis" then BK.picker:Hide() end
    if searchResults then searchResults:Hide() end      -- (2.3.1) the results stayed over the new page
    for k, p in pairs(pages) do p:SetShown(k == key) end
    for k, t in pairs(tabs) do t:SetSelected(k == key) end
    BK.book.current = key
    TRM.char.visited = TRM.char.visited or {}
    TRM.char.visited[key] = true
    ShowTabTip(key)
    TRM:RefreshBook()
end

-- (1.6.0) the tabs grouped by what they do; d[4] is the group
local TAB_DEFS = {
    { "home", "Home", "Interface\\Icons\\Spell_Nature_Regenerate", "regen" },
    { "pulls", "Pulls", "Interface\\Icons\\INV_Misc_PocketWatch_01", "regen" },
    { "buffs", "Buffs & Food", "Interface\\Icons\\Spell_Nature_Regeneration", "regen" },
    { "gear", "Gear finder", "Interface\\Icons\\INV_Chest_Plate06", "gear" },     -- (2.1.0) was Spirit + Tank (Spirit Gear before 2.0.0)
    { "bis", "BiS Set", "Interface\\Icons\\INV_Misc_Book_09", "gear" },
    { "tiers", "Tier 0 / 0.5", "Interface\\Icons\\INV_Helmet_03", "gear" },        -- (2.3.0) warrior dungeon sets
    { "upgrades", "Easy upgrades", "Interface\\Icons\\INV_Misc_Bag_10", "gear" },
    { "wishlist", "Wishlist", "Interface\\Icons\\INV_Misc_Note_01", "gear" },
    { "calc", "Calculator", "Interface\\Icons\\INV_Misc_Gear_01", "gear" },
    { "dungeons", "Dungeons", "Interface\\Icons\\INV_Misc_Map_01", "play" },
    { "farm", "Target farm", "Interface\\Icons\\INV_Misc_Coin_02", "play" },        -- (2.1.0) its own tab
    { "talents", "Talents", "Interface\\Icons\\Ability_Warrior_DefensiveStance", "play" },
    { "commands", "Commands", "Interface\\Icons\\INV_Misc_Book_11", "help" },
    { "changelog", "Changelog", "Interface\\Icons\\INV_Scroll_03", "help" },
}
local TAB_GROUPS = {
    regen = { "Regen", "Regen" }, gear = { "Gear", "Equipamento" },
    play = { "Dungeons & talents", "Masmorras e talentos" }, help = { "Help", "Ajuda" },
}

-- Size and position are saved account-wide.
local function SaveBookLayout()
    local db = TRM.db
    db.bookW = math.floor(BK.book:GetWidth() + 0.5)
    db.bookH = math.floor(BK.book:GetHeight() + 0.5)
    local point, _, relPoint, x, y = BK.book:GetPoint()
    db.bookPoint = { point, relPoint, x, y }
end

-- The window, "Iron & Parchment": rounded iron frame with a faint WoW
-- Forever scene fading down from the top, the emblem and name in the header
-- with the search box, a quiet sidebar, the page on the right. Drag the right
-- edge, the bottom edge or the corner to resize.
local SIDEBAR_W = 196
local HEADER_H = 52

-------------------------------------------------------------------------------
-- Search: one box for the whole add-on (tabs, dungeons, bosses, tips, your
-- fights, Spirit items, buffs).
-------------------------------------------------------------------------------
local KIND_COLOR = "8a8578"
-- the result kinds as Portuguese shows them (already in capitals: Lua's upper() skips accents)
local KIND_PT = { Tab = "ABA", Dungeon = "MASMORRA", Boss = "CHEFE", Tip = "DICA", Fights = "LUTAS",
    Buff = "BUFF", Talent = "TALENTO", Item = "ITEM" }

local function AddResult(out, seen, r)
    local k = r.kind .. ":" .. r.label
    if seen[k] then return end
    seen[k] = true
    out[#out + 1] = r
end

local function Score(text, q)
    local s = text:lower():find(q, 1, true)
    if not s then return nil end
    return s == 1 and 0 or 1           -- starts with the query ranks first
end

function TRM:SearchAll(q)
    local out, seen = {}, {}
    if not q or #q < 2 then return out end

    for _, d in ipairs(TAB_DEFS) do
        local sc = Score(d[2], q) or Score(TRM.Translate(d[2]), q)
        if sc then
            -- (2.3.1) the tab's own name in Portuguese; keepOpen: an open tab no longer closes the window
            local label = (TRM.db and TRM.db.lang == "pt" and TAB_PT and TAB_PT[d[1]]) or d[2]
            AddResult(out, seen, { kind = "Tab", label = label, icon = d[3], score = sc - 1,
                go = function() TRM:OpenBook(d[1], true) end })
        end
    end

    local D = TRM.Dungeon
    if D then
        for _, d in ipairs(D:List()) do
            local sc = Score(d.name, q)
            if sc then
                AddResult(out, seen, { kind = "Dungeon", label = d.name, sub = D:LevelText(d) and (L2("lvl ", "nível ") .. D:LevelText(d)) or nil,
                    icon = d.icon or "Interface\\Icons\\INV_Misc_Map_01", score = sc,
                    go = function() TRM:ShowBoss(d.key, nil) end })
            end
            for _, b in ipairs(d.bosses or {}) do
                local shown = (D.DisplayName and D.DisplayName(b)) or b.name
                local bs = Score(shown, q) or Score(b.name, q)
                if bs then
                    AddResult(out, seen, { kind = "Boss", label = shown, sub = d.name, score = bs,
                        icon = "Interface\\Icons\\Ability_Warrior_BattleShout",
                        go = function() TRM:ShowBoss(d.key, b.name) end })
                end
                for _, t in ipairs(D:TipsFor(b.name)) do
                    -- (1.9.5) in Portuguese the tip shows in PT, but an English word still finds it
                    local body = t.text
                    if not t.text:lower():find(q, 1, true) and t.en and t.en:lower():find(q, 1, true) then body = t.en end
                    if not D.IsVideo(t) and body:lower():find(q, 1, true) then
                        local i = body:lower():find(q, 1, true)
                        local snip = body:sub(math.max(1, i - 18), i + #q + 26)
                        AddResult(out, seen, { kind = "Tip", label = ((D.DisplayName and D.DisplayName(b)) or b.name) .. ": ..." .. snip .. "...", score = 3,
                            icon = "Interface\\Icons\\INV_Misc_Note_01", go = function() TRM:ShowBoss(d.key, b.name) end })
                        break
                    end
                end
            end
        end
    end

    -- your fights, one line per enemy
    local counts = {}
    for _, p in ipairs(TRM.char.pulls or {}) do
        local n = p.name or "?"
        if n:lower():find(q, 1, true) then counts[n] = (counts[n] or 0) + 1 end
    end
    for n, c in pairs(counts) do
        AddResult(out, seen, { kind = "Fights", label = n, sub = c .. (c > 1 and L2(" fights", " lutas") or L2(" fight", " luta")), score = 2,
            icon = "Interface\\Icons\\INV_Misc_PocketWatch_01", go = function() TRM:ShowPullsFor(n) end })
    end

    -- buffs and food
    for _, cat in ipairs(TRM.Guide and TRM.Guide.BuffCategories or {}) do
        local label = cat.label or cat.key or ""
        if label:lower():find(q, 1, true) then
            AddResult(out, seen, { kind = "Buff", label = label, icon = cat.icon, score = 2,
                go = function() TRM:OpenBook("buffs", true) end })
        end
    end

    -- talents (from your own trees)
    local okT, talents = pcall(TRM.ReadTalents, TRM)
    if okT and talents then
        for name, t in pairs(talents) do
            local sc = Score(name, q)
            if sc then
                AddResult(out, seen, { kind = "Talent", label = name, sub = t.rank .. "/" .. t.max, icon = t.icon, score = sc + 1,
                    go = function() TRM:OpenBook("talents", true) end })
            end
        end
    end

    -- Spirit items the gear database knows (names the client has cached)
    -- (2.3.1) every match first, then the best 25 (the cap used to cut a random 25)
    local found = {}
    for id in pairs(TRM.db.items or {}) do
        local name = TRM.API.GetItemInfo(id)
        if name and name:lower():find(q, 1, true) then found[#found + 1] = { id = id, name = name, sc = Score(name, q) } end
    end
    table.sort(found, function(a, b)
        if a.sc ~= b.sc then return a.sc < b.sc end
        return a.name < b.name
    end)
    for i = 1, math.min(#found, 25) do
        local id = found[i].id
        local name, link, quality, _, _, _, _, _, _, icon = TRM.API.GetItemInfo(id)
        if name then
            local hex = "ffffffff"
            if quality and TRM.API.GetItemQualityColor then
                local _, _, _, h = TRM.API.GetItemQualityColor(quality)
                hex = h or hex
            end
            AddResult(out, seen, { kind = "Item", label = "|c" .. hex .. name .. "|r", plain = name, link = link, id = id,
                icon = icon, score = Score(name, q) + 2,
                sub = (TRM.Wish and TRM.Wish:Has(id)) and L2("on wishlist", "na lista de desejos") or L2("click: wishlist", "clique: lista de desejos"),
                go = function() if TRM.Wish then TRM.Wish:Toggle(id) end end })
        end
    end

    table.sort(out, function(a, b)
        if a.score ~= b.score then return a.score < b.score end
        return (a.plain or a.label) < (b.plain or b.label)
    end)
    return out
end

local function SearchRow(parent)
    local r = CreateFrame("Button", nil, parent)
    r:SetHeight(24)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(18, 18)
    r.icon:SetPoint("LEFT", 6, 0)
    r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    r.kind = Skin.Text(r, "GameFontDisableSmall", nil, "RIGHT")
    r.kind:SetPoint("RIGHT", -8, 0)
    r.kind:SetWidth(110)
    r.label = Skin.Text(r, "GameFontHighlightSmall")
    r.label:SetPoint("LEFT", r.icon, "RIGHT", 8, 0)
    r.label:SetPoint("RIGHT", r.kind, "LEFT", -6, 0)
    r.label:SetWordWrap(false)
    r.hl = r:CreateTexture(nil, "HIGHLIGHT")
    r.hl:SetTexture(Skin.FLAT)
    r.hl:SetVertexColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], 0.08)
    r.hl:SetAllPoints()
    r:SetScript("OnClick", function(self)
        if self.result and self.result.go then self.result.go() end
        if self.result and self.result.kind ~= "Item" then
            searchResults:Hide()
            BK.book.search:ClearFocus()
        else
            TRM:UpdateSearch(BK.book.search.query)
        end
    end)
    r:SetScript("OnEnter", function(self)
        if self.result and self.result.link then
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:SetHyperlink(self.result.link)
            GameTooltip:Show()
        end
    end)
    r:SetScript("OnLeave", GameTooltip_Hide)
    return r
end

local MAX_RESULTS = 14
local function CreateSearchResults()
    local f = Skin.Panel("TrollRegenCompanionSearch", BK.book, 380, 60, 0.98)
    f:SetFrameStrata("DIALOG")
    f:SetPoint("TOPRIGHT", BK.book.search, "BOTTOMRIGHT", 0, -4)
    f.rows = {}
    for i = 1, MAX_RESULTS do
        local r = SearchRow(f)
        r:SetPoint("TOPLEFT", 6, -8 - (i - 1) * 25)
        r:SetPoint("RIGHT", f, "RIGHT", -6, 0)
        f.rows[i] = r
    end
    f.empty = Skin.Text(f, "GameFontHighlightSmall", nil, "CENTER")
    f.empty:SetPoint("TOPLEFT", 10, -14)
    f.empty:SetPoint("RIGHT", -10, 0)
    f.empty:SetTextColor(Skin.BEIGE_DIM[1], Skin.BEIGE_DIM[2], Skin.BEIGE_DIM[3])
    f.more = Skin.Text(f, "GameFontDisableSmall", nil, "RIGHT")
    f.more:SetPoint("BOTTOMRIGHT", -12, 8)
    f:Hide()
    return f
end

function TRM:UpdateSearch(q)
    if not BK.book then return end
    searchResults = searchResults or CreateSearchResults()
    if not q or #q < 2 then
        searchResults:Hide()
        return
    end
    local res = self:SearchAll(q)
    local shown = math.min(#res, MAX_RESULTS)
    for i, r in ipairs(searchResults.rows) do
        local e = res[i]
        if i <= shown then
            r.result = e
            r.icon:SetTexture(e.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
            r.label:SetText(e.label .. (e.sub and ("  |cff" .. KIND_COLOR .. e.sub .. "|r") or ""))
            r.kind:SetText(L2(string.upper(e.kind), KIND_PT[e.kind] or string.upper(e.kind)))
            r:Show()
        else
            r:Hide()
        end
    end
    if shown == 0 then
        searchResults.empty:SetText(L2("Nothing found for \"" .. q .. "\".\nTry a boss, dungeon, enemy, item or buff name.",
            "Nada encontrado para \"" .. q .. "\".\nTente o nome de um chefe, masmorra, inimigo, item ou buff."))
        searchResults.empty:Show()
        searchResults:SetHeight(52)
    else
        searchResults.empty:Hide()
        searchResults:SetHeight(16 + shown * 25 + (#res > shown and 16 or 0))
    end
    searchResults.more:SetText(#res > shown and string.format(L2("%d more - type more letters", "mais %d - digite mais letras"), #res - shown) or "")
    searchResults:Show()
end

-- /trc search <text>
function TRM:OpenSearch(text)
    if not (BK.book and BK.book:IsShown()) then self:OpenBook("home") end
    if BK.book and BK.book:IsShown() then
        BK.book.search:SetText(text or "")
        BK.book.search:SetFocus()
    end
end

-- Open the Dungeons tab on a dungeon (and a boss).
function TRM:ShowBoss(dungeonKey, bossName)
    BK.dgSelected, BK.bossSelected = dungeonKey, bossName
    if not bossName then
        local d = TRM.Dungeon:Find(dungeonKey)
        if d then
            for _, b in ipairs(d.bosses or {}) do
                if TRM.Dungeon:BossTipCount(b.name) > 0 then BK.bossSelected = b.name break end
            end
            BK.bossSelected = BK.bossSelected or (d.bosses[1] and d.bosses[1].name)
        end
    end
    if BK.book and BK.book:IsShown() and BK.book.current == "dungeons" then
        TRM:RefreshBook()
    else
        TRM:OpenBook("dungeons")
    end
end

local function CreateBook()
    local db = TRM.db
    local maxW, maxH = UIParent:GetWidth() - 40, UIParent:GetHeight() - 60
    local w = math.min(math.max(MIN_W, db.bookW or BW), maxW)
    local h = math.min(math.max(MIN_H, db.bookH or BH), maxH)
    BK.book = Skin.Panel("TrollRegenCompanionBook", UIParent, w, h, 0.97)
    TRM.bookPages = pages
    local p = db.bookPoint
    if p and p[1] then
        BK.book:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    else
        BK.book:SetPoint("CENTER")
    end
    BK.book:SetFrameStrata("HIGH")
    -- other addons' windows share HIGH: clicking the Companion brings it on top
    BK.book:SetToplevel(true)
    BK.book:SetClampedToScreen(true)
    BK.book:SetMovable(true)
    BK.book:SetResizable(true)
    if BK.book.SetResizeBounds then
        BK.book:SetResizeBounds(MIN_W, MIN_H, 4000, 4000)
    elseif BK.book.SetMinResize then
        BK.book:SetMinResize(MIN_W, MIN_H)
    end
    BK.book:EnableMouse(true)
    BK.book:RegisterForDrag("LeftButton")
    BK.book:SetScript("OnDragStart", BK.book.StartMoving)
    BK.book:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SaveBookLayout()
    end)
    BK.book:Hide()
    BK.book:SetScript("OnHide", function()
        if BK.picker then BK.picker:Hide() end
        if searchResults then searchResults:Hide() end
    end)
    tinsert(UISpecialFrames, "TrollRegenCompanionBook")

    -- header: WoW Forever scene, emblem, name, search, close
    Skin.Art(BK.book, 200, 0.17)
    local emblem = BK.book:CreateTexture(nil, "ARTWORK")
    emblem:SetTexture(Skin.LOGO)
    emblem:SetSize(38, 38)
    emblem:SetPoint("TOPLEFT", 14, -7)
    local title = BK.book:CreateFontString(nil, "OVERLAY")
    Skin.TitleFont(title, 21)
    title:SetTextColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3])
    title:SetShadowOffset(1, -1)
    title:SetShadowColor(0, 0, 0, 1)
    title:SetPoint("TOPLEFT", emblem, "TOPRIGHT", 10, -3)
    title:SetText("Troll Regen Companion")
    local tag = Skin.Text(BK.book, "GameFontDisableSmall")
    BK.book.tag = tag
    tag:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 1, -2)
    tag:SetText("Spirit  /  regen  /  solo")
    tag:SetTextColor(Skin.BEIGE_DIM[1], Skin.BEIGE_DIM[2], Skin.BEIGE_DIM[3])

    local close = Skin.CloseButton(BK.book, function() BK.book:Hide() end)
    close:SetSize(22, 22)
    close:SetPoint("TOPRIGHT", -10, -14)
    BK.book.search = Skin.SearchBox(BK.book, 280, "Search everything: boss, enemy, item, buff...", function(t, box)
        box.query = t
        TRM:UpdateSearch(t)
    end, function(box)
        -- Enter opens the first result
        if searchResults and searchResults:IsShown() then
            local r = searchResults.rows[1]
            if r:IsShown() and r.result then r:Click() end
        end
    end)
    BK.book.search:SetPoint("RIGHT", close, "LEFT", -12, 0)

    -- text size: scales the whole window, so text grows with its layout and
    -- never runs into its neighbours
    local function SizeButton(label, delta, tip)
        local b = CreateFrame("Button", nil, BK.book, Skin.TEMPLATE)
        b:SetSize(26, 22)
        if b.SetBackdrop then
            Skin.Rounded(b, 6)
            b:SetBackdropColor(Skin.FIELD[1], Skin.FIELD[2], Skin.FIELD[3], 0.95)
            b:SetBackdropBorderColor(Skin.FIELD_EDGE[1], Skin.FIELD_EDGE[2], Skin.FIELD_EDGE[3], 1)
        end
        b.t = b:CreateFontString(nil, "OVERLAY")
        b.t:SetFont("Fonts\\FRIZQT__.TTF", delta > 0 and 13 or 10, "")
        b.t:SetPoint("CENTER", 0, 0)
        b.t:SetText(label)
        b.t:SetTextColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3])
        b:SetScript("OnClick", function() TRM:SetBookScale((TRM.db.bookScale or 1) + delta) end)
        b:SetScript("OnEnter", function(self)
            if self.SetBackdropBorderColor then self:SetBackdropBorderColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], 1) end
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:SetText(tip, 1, 1, 1)
            GameTooltip:AddLine(string.format(L2("Now %d%%", "Agora %d%%"), math.floor((TRM.db.bookScale or 1) * 100 + 0.5)), 0.7, 0.7, 0.7)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function(self)
            if self.SetBackdropBorderColor then self:SetBackdropBorderColor(Skin.FIELD_EDGE[1], Skin.FIELD_EDGE[2], Skin.FIELD_EDGE[3], 1) end
            GameTooltip_Hide()
        end)
        return b
    end
    local bigger = SizeButton("A+", 0.1, L2("Bigger text", "Texto maior"))
    bigger:SetPoint("RIGHT", BK.book.search, "LEFT", -10, 0)
    local smaller = SizeButton("A-", -0.1, L2("Smaller text", "Texto menor"))
    smaller:SetPoint("RIGHT", bigger, "LEFT", -4, 0)
    BK.book.search:HookScript("OnEditFocusGained", function(self)
        if (self.query or "") ~= "" then TRM:UpdateSearch(self.query) end
    end)
    -- (2.3.1) clicking elsewhere closes the results (a short wait lets a click on a result land first)
    BK.book.search:HookScript("OnEditFocusLost", function()
        if not (C_Timer and C_Timer.After) then return end
        C_Timer.After(0.25, function()
            if searchResults and searchResults:IsShown() and not searchResults:IsMouseOver() then
                searchResults:Hide()
            end
        end)
    end)

    local rule = Skin.Hairline(BK.book, Skin.LINE, 1)
    rule:SetPoint("TOPLEFT", 5, -HEADER_H)
    rule:SetPoint("TOPRIGHT", -5, -HEADER_H)
    local accent = Skin.Hairline(BK.book, Skin.BEIGE, 0.75, "OVERLAY")
    accent:SetPoint("TOPLEFT", 5, -HEADER_H)
    accent:SetWidth(SIDEBAR_W + 8)

    -- sidebar: a quiet column, a hairline on its right
    local side = CreateFrame("Frame", nil, BK.book)
    side:SetPoint("TOPLEFT", 14, -HEADER_H - 12)
    side:SetPoint("BOTTOMLEFT", 14, 32)
    side:SetWidth(SIDEBAR_W)
    local sideRule = Skin.Fill(BK.book, Skin.LINE[1], Skin.LINE[2], Skin.LINE[3], 1, "ARTWORK")
    sideRule:SetWidth(1)
    sideRule:SetPoint("TOPLEFT", side, "TOPRIGHT", 6, 0)
    sideRule:SetPoint("BOTTOMLEFT", side, "BOTTOMRIGHT", 6, 0)
    if Skin.Bevel() then
        -- Gold & Wine: the scenery shows faintly at the foot of the sidebar,
        -- fading out toward the tabs
        local foot = side:CreateTexture(nil, "BACKGROUND", nil, 2)
        foot:SetTexture(Skin.BACKDROP_ART)
        foot:SetPoint("BOTTOMLEFT", 0, 0)
        foot:SetPoint("BOTTOMRIGHT", 0, 0)
        foot:SetHeight(170)
        foot:SetTexCoord(0.05, 0.45, 0.25, 1)
        foot:SetVertexColor(Skin.ART_TINT[1], Skin.ART_TINT[2], Skin.ART_TINT[3], 1)
        Skin.Gradient(foot, { 1, 0.9, 0.75, 0 }, { 1, 0.9, 0.75, 0.22 })
    end
    -- tabs in groups: a small gold label over each group, a little air between
    local y, group = 0, nil
    local pt = TRM.db and TRM.db.lang == "pt"
    local TAB_H, TAB_STEP = 30, 33          -- (2.3.0) a little tighter: 14 tabs fit the smallest window
    for _, d in ipairs(TAB_DEFS) do
        if d[4] ~= group then
            group = d[4]
            if y ~= 0 then y = y - 6 end
            local g = Skin.Text(side, "GameFontNormalSmall")
            g:SetPoint("TOPLEFT", 6, y - 2)
            g:SetText(((TAB_GROUPS[group] or {})[pt and 2 or 1] or ""):upper())
            g:SetTextColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3], 0.85)
            y = y - 16
        end
        local t = Skin.Tab(side, d[2], d[3], SIDEBAR_W - 4, function() ShowTab(d[1]) end)
        t:SetHeight(TAB_H)
        t:SetPoint("TOPLEFT", 0, y)
        y = y - TAB_STEP
        tabs[d[1]] = t
        local page = CreateFrame("Frame", nil, BK.book)
        page:SetPoint("TOPLEFT", SIDEBAR_W + 32, -HEADER_H - 12)
        page:SetPoint("BOTTOMRIGHT", -18, 32)
        pages[d[1]] = page
    end

    -- Settings at the end of the Help group: opens the add-on's options
    -- (Appearance, fonts, alerts...)
    do
        local t = Skin.Tab(side, pt and "Configurações" or "Settings", "Interface\\Icons\\Trade_Engineering", SIDEBAR_W - 4, function()
            local cur = BK.book.current       -- (1.9.5) the Companion comes back on this tab when the options close
            BK.book:Hide()            -- the options panel opens underneath otherwise
            if TRM.OpenOptions then TRM:OpenOptions(nil, cur) end
        end)
        t:SetHeight(TAB_H)
        t:SetPoint("TOPLEFT", 0, y)
        BK.settingsTab = t
    end

    -- footer: credit, tip strip, resize grip
    local ver = Skin.Text(BK.book, "GameFontDisableSmall")
    ver:SetPoint("BOTTOMLEFT", Skin.Bevel() and 40 or 16, 10)
    ver:SetText("v" .. (TRM.version or "") .. L2("  /  made by ", "  /  feito por ") .. Skin.HEX.accent .. "Azr|r  " .. L2("(inspired by KallTorak)", "(inspirado em KallTorak)"))
    local grip = CreateFrame("Button", nil, BK.book)
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", -6, 6)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    local strip = CreateFrame("Button", nil, BK.book)
    strip:SetHeight(14)
    strip:SetPoint("LEFT", ver, "RIGHT", 24, 0)
    strip:SetPoint("RIGHT", grip, "LEFT", -10, 0)
    strip.text = Skin.Text(strip, "GameFontHighlightSmall")
    strip.text:SetPoint("LEFT", 0, 0)
    strip.text:SetPoint("RIGHT", 0, 0)
    strip.text:SetWordWrap(false)
    strip.text:SetTextColor(Skin.TEXT[1], Skin.TEXT[2], Skin.TEXT[3])
    strip:SetScript("OnEnter", function(self)
        local t = self.tip
        if not t then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(L2("Tip", "Dica"), Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3])
        GameTooltip:AddLine(t.text, 1, 1, 1, true)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(t.source.author .. (t.source.title and (", " .. t.source.title) or ""), 0.78, 0.70, 0.52, true)
        GameTooltip:AddLine(t.source.url, 0.6, 0.6, 0.6, true)
        GameTooltip:AddLine(L2("Click for the next tip", "Clique para a próxima dica"), 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    strip:SetScript("OnLeave", GameTooltip_Hide)
    strip:SetScript("OnClick", function(self)
        ShowTabTip(BK.book.current)
        if self:IsMouseOver() then self:GetScript("OnEnter")(self) end
    end)
    BK.book.tipStrip = strip
    if C_Timer and C_Timer.NewTicker then
        -- tied to this window: a rebuilt Companion cancels it (RebuildBook)
        local book = BK.book
        book.tipTicker = C_Timer.NewTicker(20, function()
            if BK.book == book and book:IsShown() and not strip:IsMouseOver() then ShowTabTip(book.current) end
        end)
    end

    -- Resize by hand from the right edge, the bottom edge or the corner. The
    -- top-left corner is pinned first, then the size follows the cursor,
    -- never past the screen.
    local function Resizer(frame, growW, growH)
        frame:EnableMouse(true)
        frame:SetScript("OnMouseDown", function(self)
            local left, top = BK.book:GetLeft(), BK.book:GetTop()
            if not left or not top then return end
            BK.book:ClearAllPoints()
            BK.book:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
            local scale = BK.book:GetEffectiveScale()
            local cx, cy = GetCursorPosition()
            local w0, h0 = BK.book:GetWidth(), BK.book:GetHeight()
            self:SetScript("OnUpdate", function()
                local x, y = GetCursorPosition()
                local nw, nh = w0, h0
                if growW then
                    nw = math.max(MIN_W, math.min(UIParent:GetWidth() - BK.book:GetLeft() - 4, w0 + (x - cx) / scale))
                end
                if growH then
                    nh = math.max(MIN_H, math.min(BK.book:GetTop() - 4, h0 + (cy - y) / scale))
                end
                BK.book:SetSize(nw, nh)
            end)
        end)
        frame:SetScript("OnMouseUp", function(self)
            self:SetScript("OnUpdate", nil)
            SaveBookLayout()
            TRM:RefreshBook()
        end)
        frame:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)
        frame:SetScript("OnEnter", function(self) if self.hl then self.hl:Show() end end)
        frame:SetScript("OnLeave", function(self) if self.hl then self.hl:Hide() end end)
    end
    Resizer(grip, true, true)
    local right = CreateFrame("Frame", nil, BK.book)
    right:SetPoint("TOPRIGHT", 0, -HEADER_H)
    right:SetPoint("BOTTOMRIGHT", 0, 22)
    right:SetWidth(7)
    right.hl = Skin.Fill(right, Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], 0.25, "OVERLAY")
    right.hl:SetAllPoints()
    right.hl:Hide()
    Resizer(right, true, false)
    local bottom = CreateFrame("Frame", nil, BK.book)
    bottom:SetPoint("BOTTOMLEFT", 22, 0)
    bottom:SetPoint("BOTTOMRIGHT", -22, 0)
    bottom:SetHeight(6)
    bottom.hl = Skin.Fill(bottom, Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], 0.25, "OVERLAY")
    bottom.hl:SetAllPoints()
    bottom.hl:Hide()
    Resizer(bottom, false, true)

    BK.BuildPulls(pages.pulls)
    BK.BuildBuffs(pages.buffs)
    BK.BuildGear(pages.gear)
    BK.BuildBis(pages.bis)
    BK.BuildDungeons(pages.dungeons)
    BK.BuildUpgrades(pages.upgrades)
    BK.BuildTalents(pages.talents)
    BK.BuildHome(pages.home)
    BK.BuildWishlist(pages.wishlist)
    BK.BuildCalculator(pages.calc)
    BK.BuildCommands(pages.commands)
    -- (2.3.0) a new file: only if it loaded (needs a full game restart)
    if BK.BuildTiers then TRM:Safe("tiers tab", BK.BuildTiers, pages.tiers) end
    BK.BuildChangelog(pages.changelog)
    -- (2.1.0) last, and only if its file loaded: a new file needs a full game
    -- restart (a /reload doesn't read it), and a missing tab must not stop
    -- Home and the others from being built
    if BK.BuildFarm then
        TRM:Safe("farm tab", BK.BuildFarm, pages.farm)
    else
        local msg = Skin.Text(pages.farm, "GameFontHighlight")
        msg:SetPoint("TOPLEFT", 10, -10)
        msg:SetPoint("RIGHT", -10, 0)
        msg:SetText(L2("Target farm is a new file: close the game and open it again (a /reload doesn't load new files).",
            "Alvo de farm é um arquivo novo: feche o jogo e abra de novo (um /reload não carrega arquivos novos)."))
    end
end

-- Text size of the Companion (80% to 150%), saved account-wide.
function TRM:SetBookScale(v)
    v = math.max(0.8, math.min(1.5, math.floor(v * 10 + 0.5) / 10))
    -- (2.3.1) never bigger than the screen holds (the resize corner went off screen)
    if BK.book and UIParent then
        local fit = math.min((UIParent:GetWidth() or 0) / math.max(1, BK.book:GetWidth() or 1),
            (UIParent:GetHeight() or 0) / math.max(1, BK.book:GetHeight() or 1))
        if fit > 0 and v > fit then v = math.max(0.8, math.floor(fit * 10) / 10) end
    end
    self.db.bookScale = v
    if BK.book then
        BK.book:SetScale(v)
        if BK.book:IsShown() then self:RefreshBook() end
    end
    self:Print(string.format(L2("Companion text size %d%%.", "tamanho do texto do Companion: %d%%."), v * 100))
end

-- keepOpen: show the tab even when it is already open (no toggle)
function TRM:OpenBook(tab, keepOpen)
    -- (1.8.0) the auction house is Spirit Watch's
    if tab == "ah" then
        TRM:OpenSpiritWatch()
        return
    end
    if not BK.book then
        CreateBook()
        BK.book:SetScale(TRM.db.bookScale or 1)
    end
    if not keepOpen and BK.book:IsShown() and BK.book.current == tab then
        BK.book:Hide()
        return
    end
    BK.book:Show()
    BK.book:Raise()
    ShowTab(tab or BK.book.current or "home")
    -- (1.9.1) once per version: what's new, over the window
    if BK.ShowWhatsNew then TRM:Safe("what's new", BK.ShowWhatsNew) end
end

function TRM:RefreshBook()
    if not BK.book or not BK.book:IsShown() then
        return
    end
    self:Safe("log window", TRM.RefreshBookUnsafe, self)
end

-- Tab names and the header follow the EN/PT switch.
TAB_PT = {
    home = "Início", pulls = "Lutas", buffs = "Buffs e comida", gear = "Achar equipamento", bis = "Melhor conjunto", tiers = "Tier 0 / 0.5",
    dungeons = "Masmorras", farm = "Alvo de farm", upgrades = "Melhorias fáceis", talents = "Talentos", wishlist = "Lista de desejos", calc = "Calculadora",
    commands = "Comandos", changelog = "Novidades",
}
local function ApplyLanguage()
    local pt = TRM.db.lang == "pt"
    for _, d in ipairs(TAB_DEFS) do
        local t = tabs[d[1]]
        if t then t.label:SetText(pt and TAB_PT[d[1]] or d[2]) end
    end
    local b = BK.book
    if b.tag then b.tag:SetText(pt and "Espírito  /  regen  /  solo" or "Spirit  /  regen  /  solo") end
    if b.search and b.search.hint then
        b.search.hint:SetText(pt and "Buscar tudo: chefe, inimigo, item, buff..." or "Search everything: boss, enemy, item, buff...")
    end
end

function TRM:RefreshBookUnsafe()
    ApplyLanguage()
    if BK.book.current == "pulls" then
        BK.RefreshPulls(pages.pulls)
    elseif BK.book.current == "buffs" then
        BK.RefreshBuffs(pages.buffs)
    elseif BK.book.current == "gear" then
        self:RefreshGearTabUnsafe()
    elseif BK.book.current == "bis" then
        BK.RefreshBis(pages.bis)
    elseif BK.book.current == "dungeons" then
        BK.RefreshDungeons(pages.dungeons)
    elseif BK.book.current == "tiers" then
        if BK.RefreshTiers then BK.RefreshTiers(pages.tiers) end
    elseif BK.book.current == "farm" then
        if BK.RefreshFarm then BK.RefreshFarm(pages.farm) end
    elseif BK.book.current == "upgrades" then
        BK.RefreshUpgrades(pages.upgrades)
    elseif BK.book.current == "talents" then
        BK.RefreshTalents(pages.talents)
    elseif BK.book.current == "home" then
        BK.RefreshHome(pages.home)
    elseif BK.book.current == "calc" then
        BK.RefreshCalculator(pages.calc)
    elseif BK.book.current == "commands" then
        BK.RefreshCommands(pages.commands)
    elseif BK.book.current == "changelog" then
        BK.RefreshChangelog(pages.changelog)
    elseif BK.book.current == "wishlist" then
        BK.RefreshWishlist(pages.wishlist)
    end
end

function TRM:RefreshBuffsTab()
    if BK.book and BK.book:IsShown() and BK.book.current == "buffs" then
        self:Safe("buffs tab", BK.RefreshBuffs, pages.buffs)
    end
end

TRM.loadedFiles = TRM.loadedFiles or {}
TRM.loadedFiles["UI/Book.lua"] = true

-- Talent points spent or reset: the Talents tab follows at once.
local talentEvents = CreateFrame("Frame")
talentEvents:RegisterEvent("CHARACTER_POINTS_CHANGED")
pcall(talentEvents.RegisterEvent, talentEvents, "PLAYER_TALENT_UPDATE")
talentEvents:SetScript("OnEvent", function()
    if BK.book and BK.book:IsShown() and BK.book.current == "talents" then TRM:RefreshBook() end
end)

-- Rebuild the Companion in the current theme's colours (a theme switch, no
-- /reload): the same tab opens again where it was.
function TRM:RebuildBook()
    local wasShown, tab = BK.book and BK.book:IsShown(), BK.book and BK.book.current
    if BK.book then
        BK.book:Hide()
        if BK.book.tipTicker then BK.book.tipTicker:Cancel() end
    end
    -- the Home page's regen body goes with the old window
    if TRM.homeBody then
        TRM:DropRegenBody(TRM.homeBody)
        TRM.homeBody = nil
    end
    if BK.picker then BK.picker:Hide() end
    if searchResults then searchResults:Hide() end
    if BK.linkPopup then BK.linkPopup:Hide() end
    BK.book, BK.picker, searchResults, BK.linkPopup = nil, nil, nil, nil
    wipe(tabs)
    wipe(pages)
    if wasShown then self:OpenBook(tab or "home") end
end

-- Switch the colour theme at once: colours, then both windows rebuilt.
function TRM:SetTheme(key)
    if not (Skin.THEMES and Skin.THEMES[key]) then return end
    if InCombatLockdown and InCombatLockdown() then
        self:Print(L2("change the theme out of combat.", "troque o tema fora de combate."))
        return
    end
    self.db.theme = key
    Skin.ApplyTheme(key)
    self:RebuildHUD()
    self:RebuildBook()
    local t = Skin.THEMES[key]
    self:Print(L2("theme: ", "tema: ") .. ((self.db.lang == "pt") and t.pt or t.name) .. ".")
end
