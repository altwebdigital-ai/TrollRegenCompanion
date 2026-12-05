-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local Skin = TRM.Skin

-- Shared by the window (this file) and the tabs (UI/Tabs/*.lua).
local BK = {}
TRM.BookUI = BK

-- (1.9.5) The Companion window: sidebar tabs in four groups (Regen, Gear, Dungeons & talents, Help), see TAB_DEFS.
--
-- (2.5.0) Shell layout, docs/LAYOUT.md section 3. Arithmetic at the smallest
-- window (MIN_W 1080 x MIN_H 680), nothing tested in game:
--   header band HEADER_H 52; the page frame starts 12 under it and ends 32
--   over the foot: page = 680 - (52 + 12) - 32 = 584 high,
--   1080 - (SIDEBAR_W 196 + 32) - 18 = 834 wide. Every tab lays out in that.
--   sidebar (same 584): 4 group labels x 16 + 3 group gaps x 6 + 13 tabs x
--   TAB_STEP 33 = 511, so the last tab ends at 511 - 3 = 508; Settings is
--   pinned to the foot (584 - TAB_H 30 = 554) with a hairline 6 above it
--   (548): 40 px of air between the two at the smallest height.
--   header row, right to left: close 22, 12, search 280, 10, A+ 26, 4, A- 26
--   = 380 px; the title block on the left is ~330 px: 1080 - 24 leaves room.
--   search results: 420 wide; rows 24 high, 25 apart, from 8 below the top;
--   up to 14 rows + a 16 px key line: 8 + 14 x 25 + 24 = 382 high.
--   result row: 420 - 12 = 408 = icon 6 + 18, 8, label 278, 6, kind 84, 8.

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
local TAB_TIP             -- (2.5.0) filled below: one line per tab for the sidebar tooltip
local groupLabels = {}    -- (2.5.0) group key -> its sidebar label (the open tab's group reads brighter)
local tabGroup = {}       -- tab key -> group key

-- "|cffrrggbb" for a theme colour (themes switch live, so read it each time)
local function Hex(c)
    return string.format("|cff%02x%02x%02x", math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5))
end

-- Tip strip in the footer: one short, sourced tip for the open tab. (2.5.0) A
-- new one when a tab opens or on a click, no timer: the footer stays still.
-- Hover for the full tip, its author and link.
local tipIndex = {}
local function ShowTabTip(key)
    local strip = BK.book and BK.book.tipStrip
    if not strip then return end
    local tips = TRM.Dungeon and TRM.Dungeon:TipsForTab(key) or {}
    if #tips == 0 then
        strip.tip = nil
        strip:Hide()
        return
    end
    tipIndex[key] = ((tipIndex[key] or 0) % #tips) + 1
    local tip = tips[tipIndex[key]]
    strip.tip = tip
    strip.text:SetText(string.format("%s%s|r  %s  -  %s", Hex(Skin.GOLD), L2("Tip", "Dica"), tip.short or "", (tip.source and tip.source.author) or ""))
    strip:Show()
end

-- The tab key to open when no tab is asked for: the last one opened (saved
-- account-wide), Home when unset or gone (a tab removed in an update).
local function LastTab()
    local last = TRM.db and TRM.db.bookLastTab
    if type(last) == "string" and pages[last] then return last end
    return "home"
end

local function ShowTab(key)
    -- (1.8.0) the auction house is Spirit Watch's
    if key == "ah" then
        TRM:OpenSpiritWatch()
        return
    end
    if not pages[key] then key = "home" end            -- (2.5.0) an unknown key never blanks the page
    if BK.picker and key ~= "bis" then BK.picker:Hide() end
    if searchResults then searchResults:Hide() end      -- (2.3.1) the results stayed over the new page
    -- (2.5.7) a tab's page is built the first time it opens (memory: the
    -- tabs never opened cost nothing)
    BK.EnsureTab(key)
    for k, p in pairs(pages) do p:SetShown(k == key) end
    for k, t in pairs(tabs) do t:SetSelected(k == key) end
    -- (2.5.0) the open tab's group label at full strength, the others a step back (still >= 0.8: contrast floor)
    for g, fs in pairs(groupLabels) do fs:SetAlpha(g == tabGroup[key] and 1 or 0.8) end
    BK.book.current = key
    TRM.db.bookLastTab = key                            -- (2.5.0) TRM:OpenBook() with no tab opens here next time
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
    { "upgrades", "Easy upgrades", "Interface\\Icons\\INV_Misc_Bag_10", "gear" },
    { "wishlist", "Wishlist", "Interface\\Icons\\INV_Misc_Note_01", "gear" },
    { "calc", "Calculator", "Interface\\Icons\\INV_Misc_Gear_01", "gear" },
    { "dungeons", "Dungeons", "Interface\\Icons\\INV_Misc_Map_01", "play" },
    { "farm", "Target farm", "Interface\\Icons\\INV_Misc_Coin_02", "play" },        -- (2.1.0) its own tab
    { "talents", "Talents", "Interface\\Icons\\Ability_Warrior_DefensiveStance", "play" },
    { "tips", "Tips & analysis", "Interface\\Icons\\INV_Misc_Book_09", "help" },
    { "commands", "Commands", "Interface\\Icons\\INV_Misc_Book_11", "help" },
    { "changelog", "Changelog", "Interface\\Icons\\INV_Scroll_03", "help" },
}
local TAB_GROUPS = {
    regen = { "Regen", "Regen" }, gear = { "Gear", "Equipamento" },
    play = { "Dungeons & talents", "Masmorras e talentos" }, help = { "Help", "Ajuda" },
}
-- (2.5.0) tab key -> its builder in BK (the tab files set them), in build order
local BUILDS = {
    { "pulls", "BuildPulls" }, { "buffs", "BuildBuffs" }, { "gear", "BuildGear" }, { "bis", "BuildBis" },
    { "dungeons", "BuildDungeons" }, { "upgrades", "BuildUpgrades" }, { "talents", "BuildTalents" },
    { "home", "BuildHome" }, { "wishlist", "BuildWishlist" }, { "calc", "BuildCalculator" },
    { "tips", "BuildTips" }, { "commands", "BuildCommands" }, { "changelog", "BuildChangelog" }, { "farm", "BuildFarm" },
}
local BUILD_OF = {}
for _, b in ipairs(BUILDS) do BUILD_OF[b[1]] = b[2] end

-- (2.5.7) Lazy build: a tab's page is built the first time it is shown (or
-- the first time something asks for it), guarded as before: one tab that
-- fails (or whose file did not load: a new file needs a full game restart,
-- a /reload doesn't read it) must not stop the others. BK.buildKB[key] keeps
-- how much Lua memory the build took (with its garbage: an upper bound), for
-- TRM:MemReport. Returns true when the page is built and usable.
BK.built, BK.broken, BK.buildKB = {}, {}, {}
function BK.EnsureTab(key)
    if not (BK.book and key) then return false end
    if BK.built[key] then return not BK.broken[key] end
    local page = pages[key]
    if not page then return false end
    BK.built[key] = true
    local fn = BUILD_OF[key] and BK[BUILD_OF[key]]
    local before = collectgarbage("count")
    if not fn then
        BK.broken[key] = true
        local e = Skin.EmptyState(page, "This tab's file didn't load. Close the game and open it again (a /reload doesn't load new files); /trc status lists what is missing.",
            "O arquivo desta aba não carregou. Feche o jogo e abra de novo (um /reload não carrega arquivos novos); /trc status lista o que falta.")
        e:SetTitle("Not loaded", "Não carregou")
    elseif not TRM:Safe(key .. " tab", fn, page) then
        BK.broken[key] = true
        local e = Skin.EmptyState(page, "This tab hit an error while it was built (the error is in the chat). /reload tries again; /trc status lists the files that loaded.",
            "Esta aba deu um erro ao ser montada (o erro está no chat). /reload tenta de novo; /trc status lista os arquivos que carregaram.")
        e:SetTitle("This tab didn't open", "Esta aba não abriu")
        e:SetFrameLevel(page:GetFrameLevel() + 20)      -- over whatever the build left half made
    end
    BK.buildKB[key] = math.max(0, collectgarbage("count") - before)
    return not BK.broken[key]
end

-- true when the tab's page is built and its build did not fail
function BK.IsBuilt(key)
    return BK.built[key] and not BK.broken[key] or false
end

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
        local sc = Score(d[2], q) or Score(TRM.Translate(d[2]), q) or (TAB_PT and TAB_PT[d[1]] and Score(TAB_PT[d[1]], q))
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
                -- (2.5.0) says what Enter / a click does to it (it toggles the wishlist, it does not open a page)
                sub = (TRM.Wish and TRM.Wish:Has(id)) and L2("on wishlist - click: remove", "na lista de desejos - clique: tirar")
                    or L2("Enter / click: add to wishlist", "Enter / clique: pôr na lista de desejos"),
                go = function() if TRM.Wish then TRM.Wish:Toggle(id) end end })
        end
    end

    table.sort(out, function(a, b)
        if a.score ~= b.score then return a.score < b.score end
        return (a.plain or a.label) < (b.plain or b.label)
    end)
    return out
end

-- (2.5.0) One result row: icon, label (+ a dim sub-text), the kind on the
-- right in a fixed 84 px column ("MASMORRA" is the longest). The selected row
-- (what Enter opens) has a faint parchment fill and a gold edge.
local KIND_W = 84
local function PaintRow(r, on)
    if not r.SetBackdropColor then return end
    if on then
        r:SetBackdropColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], 0.10)
        r:SetBackdropBorderColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3], 0.9)
    else
        r:SetBackdropColor(0, 0, 0, 0)
        r:SetBackdropBorderColor(0, 0, 0, 0)
    end
end

local function SelectResult(i)
    local f = searchResults
    if not f then return end
    local shown = f.shown or 0
    if shown == 0 then
        f.sel = nil
        return
    end
    if i < 1 then i = shown elseif i > shown then i = 1 end       -- wraps around
    f.sel = i
    for k, r in ipairs(f.rows) do PaintRow(r, k == i) end
end

-- What a click (or Enter) does with a result, said once at the foot of its tooltip.
local function ResultTooltip(row)
    local e = row.result
    if not e then return end
    GameTooltip:SetOwner(row, "ANCHOR_LEFT")
    if e.link then
        GameTooltip:SetHyperlink(e.link)
        local on = TRM.Wish and e.id and TRM.Wish:Has(e.id)
        Skin.AddClickHint(GameTooltip, on and "Click / Enter: remove from the wishlist" or "Click / Enter: add to the wishlist",
            on and "Clique / Enter: tirar da lista de desejos" or "Clique / Enter: pôr na lista de desejos")
    else
        -- the label may be cut in the row: the tooltip reads it all
        GameTooltip:SetText(e.plain or e.label or "", 1, 1, 1, 1, true)
        if e.sub then GameTooltip:AddLine(e.sub, Skin.BEIGE_DIM[1], Skin.BEIGE_DIM[2], Skin.BEIGE_DIM[3], true) end
        Skin.AddClickHint(GameTooltip, "Click / Enter: open it", "Clique / Enter: abrir")
    end
    GameTooltip:Show()
end

local function SearchRow(parent, index)
    local r = CreateFrame("Button", nil, parent, Skin.TEMPLATE)
    r:SetHeight(24)
    r.index = index
    Skin.Rounded(r, 4)
    PaintRow(r, false)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(18, 18)
    r.icon:SetPoint("LEFT", 6, 0)
    r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    r.kind = Skin.RoleText(r, "hint", "RIGHT")
    r.kind:SetPoint("RIGHT", -8, 0)
    r.kind:SetWidth(KIND_W)
    r.kind:SetWordWrap(false)
    r.label = Skin.RoleText(r, "small")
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
            -- an item only toggles the wishlist: the results stay, the row says the new state
            TRM:UpdateSearch(BK.book.search.query, self.index)
            if self:IsMouseOver() then ResultTooltip(self) end
        end
    end)
    r:SetScript("OnEnter", function(self)
        SelectResult(self.index)         -- the mouse and the keys share one selection
        ResultTooltip(self)
    end)
    r:SetScript("OnLeave", GameTooltip_Hide)
    return r
end

local MAX_RESULTS = 14
local function CreateSearchResults()
    local f = Skin.Panel("TrollRegenCompanionSearch", BK.book, 420, 60, 0.98)
    f:SetFrameStrata("DIALOG")
    f:SetPoint("TOPRIGHT", BK.book.search, "BOTTOMRIGHT", 0, -4)
    f.rows = {}
    for i = 1, MAX_RESULTS do
        local r = SearchRow(f, i)
        r:SetPoint("TOPLEFT", 6, -8 - (i - 1) * 25)
        r:SetPoint("RIGHT", f, "RIGHT", -6, 0)
        f.rows[i] = r
    end
    f.empty = Skin.RoleText(f, "meta", "CENTER")
    f.empty:SetPoint("TOPLEFT", 10, -14)
    f.empty:SetPoint("RIGHT", -10, 0)
    -- foot: how the keys work (left) and how many more matched (right)
    f.more = Skin.RoleText(f, "hint", "RIGHT")
    f.more:SetPoint("BOTTOMRIGHT", -12, 8)
    f.more:SetWordWrap(false)
    f.keys = Skin.RoleText(f, "hint")
    f.keys:SetPoint("BOTTOMLEFT", 12, 8)
    f.keys:SetPoint("RIGHT", f.more, "LEFT", -8, 0)
    f.keys:SetWordWrap(false)
    f:Hide()
    return f
end

-- keep: the row to keep selected (an item row just toggled), else the first
function TRM:UpdateSearch(q, keep)
    if not BK.book then return end
    searchResults = searchResults or CreateSearchResults()
    local f = searchResults
    if not q or #q < 2 then
        f:Hide()
        return
    end
    local res = self:SearchAll(q)
    local shown = math.min(#res, MAX_RESULTS)
    f.shown = shown
    for i, r in ipairs(f.rows) do
        local e = res[i]
        if i <= shown then
            r.result = e
            r.icon:SetTexture(e.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
            r.label:SetText(e.label .. (e.sub and ("  " .. Hex(Skin.BEIGE_DIM) .. e.sub .. "|r") or ""))
            r.kind:SetText(L2(string.upper(e.kind), KIND_PT[e.kind] or string.upper(e.kind)))
            r:Show()
        else
            r.result = nil
            r:Hide()
        end
    end
    if shown == 0 then
        f.empty:SetText(L2("Nothing found for \"" .. q .. "\".\nTry a boss, dungeon, enemy, item or buff name.",
            "Nada encontrado para \"" .. q .. "\".\nTente o nome de um chefe, masmorra, inimigo, item ou buff."))
        f.empty:Show()
        f.keys:SetText("")
        f:SetHeight(52)
    else
        f.empty:Hide()
        -- the arrow keys are named only once this client has shown it sends them
        f.keys:SetText(f.arrows and L2("Enter: open  -  Up / Down: choose  -  Esc: clear", "Enter: abrir  -  Cima / Baixo: escolher  -  Esc: limpar")
            or L2("Enter: open the highlighted one  -  Esc: clear", "Enter: abrir o destacado  -  Esc: limpar"))
        f:SetHeight(8 + shown * 25 + 24)
    end
    f.more:SetText(#res > shown and string.format(L2("%d more - type more letters", "mais %d - digite mais letras"), #res - shown) or "")
    SelectResult((keep and keep <= shown) and keep or 1)
    f:Show()
end

-- Up / Down (and Tab / Shift-Tab) move the selection while the box has focus.
local function MoveSelection(delta)
    local f = searchResults
    if not (f and f:IsShown() and (f.shown or 0) > 0) then return end
    SelectResult((f.sel or 1) + delta)
end

-- Enter: open the selected result (the first one unless the keys or the mouse moved it).
local function OpenSelected()
    local f = searchResults
    if not (f and f:IsShown()) then return end
    local r = f.rows[f.sel or 1]
    if r and r:IsShown() and r.result then
        local isItem = r.result.kind == "Item"
        r:Click()
        -- an item only toggles the wishlist: keep the box focused so the results stay
        if isItem and C_Timer and C_Timer.After then
            C_Timer.After(0, function()
                if BK.book and BK.book:IsShown() and BK.book.search then BK.book.search:SetFocus() end
            end)
        end
    end
end

-- /trc search <text>
function TRM:OpenSearch(text)
    if not (BK.book and BK.book:IsShown()) then self:OpenBook() end     -- (2.5.0) on the last tab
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
    title:SetText("Troll Warrior Companion")
    local tag = Skin.Text(BK.book, "GameFontDisableSmall")
    BK.book.tag = tag
    tag:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 1, -2)
    tag:SetText("Spirit  /  regen  /  solo")
    tag:SetTextColor(Skin.BEIGE_DIM[1], Skin.BEIGE_DIM[2], Skin.BEIGE_DIM[3])

    local close = Skin.CloseButton(BK.book, function() BK.book:Hide() end)
    close:SetSize(22, 22)
    close:SetPoint("TOPRIGHT", -10, -14)
    -- (2.5.0) a placeholder that fits: 280 - 42 px of text insets = 238 px
    BK.book.search = Skin.SearchBox(BK.book, 280, L2("Search: boss, item, buff...", "Buscar: chefe, item, buff..."), function(t, box)
        box.query = t
        TRM:UpdateSearch(t)
    end, function()
        -- Enter opens the selected result (the first one unless moved)
        OpenSelected()
    end)
    BK.book.search:SetPoint("RIGHT", close, "LEFT", -12, 0)
    -- Up / Down move the selection. Not every client sends arrow keys to an
    -- edit box: if this one doesn't, nothing happens and the key line never names them.
    pcall(BK.book.search.HookScript, BK.book.search, "OnArrowPressed", function(_, key)
        if searchResults then
            if not searchResults.arrows then
                searchResults.arrows = true
                if searchResults:IsShown() and BK.book.search.query then TRM:UpdateSearch(BK.book.search.query, searchResults.sel) end
            end
        end
        if key == "UP" then MoveSelection(-1) elseif key == "DOWN" then MoveSelection(1) end
    end)
    -- Tab / Shift-Tab do the same (the box has no other use for them)
    BK.book.search:SetScript("OnTabPressed", function() MoveSelection(IsShiftKeyDown() and -1 or 1) end)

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
    -- (2.5.7) "?": the How it works guide (UI/Guide.lua), on the open tab's topic
    do
        local help = CreateFrame("Button", nil, BK.book, Skin.TEMPLATE)
        help:SetSize(26, 22)
        if help.SetBackdrop then
            Skin.Rounded(help, 6)
            help:SetBackdropColor(Skin.FIELD[1], Skin.FIELD[2], Skin.FIELD[3], 0.95)
            help:SetBackdropBorderColor(Skin.FIELD_EDGE[1], Skin.FIELD_EDGE[2], Skin.FIELD_EDGE[3], 1)
        end
        help.t = help:CreateFontString(nil, "OVERLAY")
        help.t:SetFont("Fonts\\FRIZQT__.TTF", 13, "")
        help.t:SetPoint("CENTER", 0, 0)
        help.t:SetText("?")
        help.t:SetTextColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3])
        help:SetScript("OnClick", function()
            if TRM.ToggleGuide then TRM:ToggleGuide(BK.book.current) end
        end)
        help:SetScript("OnEnter", function(self)
            if self.SetBackdropBorderColor then self:SetBackdropBorderColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], 1) end
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:SetText(L2("How it works", "Como funciona"), 1, 1, 1)
            GameTooltip:AddLine(L2("What each tab and feature does", "O que cada aba e função faz"), 0.7, 0.7, 0.7)
            GameTooltip:Show()
        end)
        help:SetScript("OnLeave", function(self)
            if self.SetBackdropBorderColor then self:SetBackdropBorderColor(Skin.FIELD_EDGE[1], Skin.FIELD_EDGE[2], Skin.FIELD_EDGE[3], 1) end
            GameTooltip_Hide()
        end)
        help:SetPoint("RIGHT", smaller, "LEFT", -10, 0)
        BK.book.helpBtn = help
    end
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
    -- (2.5.0) hovering a tab says in one line what it is for (TAB_TIP)
    local function TabTooltip(self)
        local d = TAB_TIP and TAB_TIP[self.tipKey]
        if not d then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.label:GetText() or "", Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3])
        GameTooltip:AddLine(L2(d[1], d[2]), 1, 1, 1, true)
        GameTooltip:Show()
    end
    local y, group = 0, nil
    local pt = TRM.db and TRM.db.lang == "pt"
    local TAB_H, TAB_STEP = 30, 33          -- (2.3.0) a little tighter: 14 tabs fit the smallest window
    wipe(groupLabels)
    for _, d in ipairs(TAB_DEFS) do
        if d[4] ~= group then
            group = d[4]
            if y ~= 0 then y = y - 6 end
            local g = Skin.RoleText(side, "label")
            g:SetPoint("TOPLEFT", 6, y - 2)
            g:SetText(((TAB_GROUPS[group] or {})[pt and 2 or 1] or ""):upper())
            g:SetAlpha(0.8)
            groupLabels[group] = g
            y = y - 16
        end
        tabGroup[d[1]] = d[4]
        local t = Skin.Tab(side, d[2], d[3], SIDEBAR_W - 4, function() ShowTab(d[1]) end)
        t:SetHeight(TAB_H)
        t:SetPoint("TOPLEFT", 0, y)
        t.tipKey = d[1]
        t:HookScript("OnEnter", TabTooltip)
        t:HookScript("OnLeave", GameTooltip_Hide)
        y = y - TAB_STEP
        tabs[d[1]] = t
        -- the page frame: 12 right of the sidebar rule, 12 under the header
        -- band, 18 from the right edge and 32 over the foot (the credit line)
        local page = CreateFrame("Frame", nil, BK.book)
        page:SetPoint("TOPLEFT", SIDEBAR_W + 32, -HEADER_H - 12)
        page:SetPoint("BOTTOMRIGHT", -18, 32)
        page:Hide()                 -- (2.5.7) built and shown by ShowTab (BK.EnsureTab)
        pages[d[1]] = page
    end

    -- Settings: opens the add-on's options (Appearance, fonts, alerts...).
    -- (2.5.0) It leaves the window, so it is not one of the pages: pinned to
    -- the sidebar's foot under a hairline, apart from the tabs.
    do
        local t = Skin.Tab(side, pt and "Configurações" or "Settings", "Interface\\Icons\\Trade_Engineering", SIDEBAR_W - 4, function()
            local cur = BK.book.current       -- (1.9.5) the Companion comes back on this tab when the options close
            BK.book:Hide()            -- the options panel opens underneath otherwise
            if TRM.OpenOptions then TRM:OpenOptions(nil, cur) end
        end)
        t:SetHeight(TAB_H)
        t:SetPoint("BOTTOMLEFT", side, "BOTTOMLEFT", 0, 0)
        t.tipKey = "settings"
        t:HookScript("OnEnter", TabTooltip)
        t:HookScript("OnLeave", GameTooltip_Hide)
        BK.settingsTab = t
        local sep = Skin.Hairline(side, Skin.LINE, 1)
        sep:SetPoint("BOTTOMLEFT", side, "BOTTOMLEFT", 6, TAB_H + 6)
        sep:SetPoint("BOTTOMRIGHT", side, "BOTTOMRIGHT", -10, TAB_H + 6)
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
    -- (2.5.0) dim (the hint role) so it reads as a footer; "Tip" in gold
    strip.text = Skin.RoleText(strip, "hint")
    strip.text:SetPoint("LEFT", 0, 0)
    strip.text:SetPoint("RIGHT", 0, 0)
    strip.text:SetWordWrap(false)
    strip:SetScript("OnEnter", function(self)
        local t = self.tip
        if not t then return end
        local src = t.source or {}
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(L2("Tip", "Dica"), Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3])
        GameTooltip:AddLine(t.text or t.short or "", 1, 1, 1, true)
        GameTooltip:AddLine(" ")
        if src.author then
            GameTooltip:AddLine(src.author .. (src.title and (", " .. src.title) or ""), Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], true)
        end
        if src.url then GameTooltip:AddLine(src.url, Skin.BEIGE_DIM[1], Skin.BEIGE_DIM[2], Skin.BEIGE_DIM[3], true) end
        Skin.AddClickHint(GameTooltip, "Click: next tip", "Clique: próxima dica")
        GameTooltip:Show()
    end)
    strip:SetScript("OnLeave", GameTooltip_Hide)
    strip:SetScript("OnClick", function(self)
        ShowTabTip(BK.book.current)
        if self:IsMouseOver() then self:GetScript("OnEnter")(self) end
    end)
    BK.book.tipStrip = strip
    -- (2.5.0) no 20 s ticker any more: the tip changes when a tab opens or on a click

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

    -- (2.5.7) the tabs are no longer all built here: BK.EnsureTab builds each
    -- one, guarded, the first time it is shown. A new window starts with none.
    -- (2.4.0) no Tier 0 / 0.5 tab: the sets live in Gear finder and BiS Set (TierSets.lua)
    BK.built, BK.broken, BK.buildKB = {}, {}, {}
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
-- (2.5.0) tab nil: the window comes back where it was (the last tab opened,
-- remembered across sessions in TRM.db.bookLastTab; Home when unset), and a
-- second call without keepOpen closes it.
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
    if not keepOpen and BK.book:IsShown() and (tab == nil or BK.book.current == tab) then
        BK.book:Hide()
        return
    end
    BK.book:Show()
    BK.book:Raise()
    ShowTab(tab or BK.book.current or LastTab())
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
    home = "Início", pulls = "Lutas", buffs = "Buffs e comida", gear = "Achar equipamento", bis = "Melhor conjunto",
    dungeons = "Masmorras", farm = "Alvo de farm", upgrades = "Melhorias fáceis", talents = "Talentos", wishlist = "Lista de desejos", calc = "Calculadora",
    tips = "Dicas e análises", commands = "Comandos", changelog = "Novidades",
}
-- (2.5.0) the sidebar tooltip: what each tab is for, one line
TAB_TIP = {
    home = { "Your regen live, your farm target and what your fights say.", "Sua regeneração ao vivo, seu alvo de farm e o que as suas lutas dizem." },
    pulls = { "Every fight you saved: regen, healing, damage taken, by enemy or zone.", "Cada luta salva: regeneração, cura, dano recebido, por inimigo ou zona." },
    buffs = { "The buffs and food you have on or are missing, and what they add.", "Os buffs e a comida que você tem ou que faltam, e o que eles somam." },
    gear = { "Spirit and tank gear for every slot, by level and where it comes from.", "Equipamento de Espírito e de tanque para cada espaço, por nível e origem." },
    bis = { "The best set for your level, slot by slot, with swaps you can try.", "O melhor conjunto para o seu nível, espaço por espaço, com trocas para testar." },
    upgrades = { "Upgrades within reach now: quests, vendors, crafting.", "Melhorias ao seu alcance agora: missões, vendedores, profissões." },
    wishlist = { "The items you starred and where they come from.", "Os itens que você marcou e de onde eles vêm." },
    calc = { "Worth swapping? Two items compared in health per second.", "Compensa trocar? Dois itens comparados em vida por segundo." },
    dungeons = { "Dungeons and bosses: loot, tips, and picking a farm target.", "Masmorras e chefes: saque, dicas e a escolha do alvo de farm." },
    farm = { "The boss you farm: its loot, your queue and the session.", "O chefe que você farma: o saque, a sua fila e a sessão." },
    talents = { "Talent builds from named sources and your next point.", "Builds de talentos de fontes citadas e o seu próximo ponto." },
    tips = { "What your own fights say about your gear: the Krol'dok set and what your stats are worth.", "O que as suas lutas dizem sobre o seu equipamento: o conjunto de Krol'dok e quanto valem seus atributos." },
    commands = { "Every slash command; click one to put it in the chat box.", "Todos os comandos; clique em um para colocá-lo no chat." },
    changelog = { "What changed in each version.", "O que mudou em cada versão." },
    settings = { "The add-on's options: language, look, alerts, quality of life.", "As opções do addon: idioma, aparência, avisos, qualidade de vida." },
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
        b.search.hint:SetText(pt and "Buscar: chefe, item, buff..." or "Search: boss, item, buff...")
    end
end

function TRM:RefreshBookUnsafe()
    ApplyLanguage()
    -- (2.5.0) a tab whose build failed shows its message: its Refresh would only fail again
    -- (2.5.7) and a tab not built yet is built first (BK.EnsureTab says false for both)
    if not BK.EnsureTab(BK.book.current) then return end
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
    elseif BK.book.current == "tips" then
        BK.RefreshTips(pages.tips)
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
    BK.built, BK.broken, BK.buildKB = {}, {}, {}      -- (2.5.7) the new window builds its tabs again, lazily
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
