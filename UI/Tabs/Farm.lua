-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local Skin = TRM.Skin
local BK = TRM.BookUI

-------------------------------------------------------------------------------
-- Target farm: one page for the boss you farm over and over (for an item or
-- for gold). Left: the target and what is missing to solo it, the farmed item
-- and its odds, a session timer. Right: the boss loot and a queue of next
-- targets. Saved per character: TRM.char.farmSession, TRM.char.farmQueue.
-------------------------------------------------------------------------------
local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

-- (2.6.0) an icon in front of a section title (the cards had icons before the 2.5.0 layout)
local function SectionIcon(s, tex)
    if not (s and s.title and tex) then return end
    local p, rel, rp, x, y = s.title:GetPoint(1)
    local ic = s:CreateTexture(nil, "ARTWORK")
    ic:SetSize(16, 16)
    ic:SetPoint("LEFT", rel or s, rp or "TOPLEFT", x or Skin.PAD, y or 0)
    ic:SetTexture(tex)
    if type(tex) == "string" and tex:find("Icons", 1, true) then ic:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    s.title:ClearAllPoints()
    s.title:SetPoint("LEFT", ic, "RIGHT", 6, 0)
    s.titleIcon = ic
end

-- (2.5.0) Layout (docs/LAYOUT.md), on the smallest page 834 x 584:
--   header 28 + GAP 8: "Target farm", subtitle "Boss, Dungeon - grade",
--     actions [Pick a boss] [Clear]                       y 0 .. -36
--   Columns { 392, "*" } gap 12: left 392 | right 430     y -36 .. -584 (548)
--   left:  Section "Target" 164 (content 124: portrait block 58 + 8 + 2 lines x 16 + 4 = 102)
--          GAP 8, Section "Farmed item" 154 (content 114: icon block 36 + 8 + 3 x 16 = 92)
--          GAP 8, Section "Session" to the foot: 548 - 164 - 8 - 154 - 8 = 214
--            (content 174: watch block 34 + 8 + 4 lines x 16 = 106)
--          no target: one empty state over Target + Farmed item (164 + 8 + 154 = 326)
--   right: Section "Boss loot" 344 (content 304 -> rows 36: (304 + 4) / 40 = 7 rows)
--          GAP 8, Section "Farm queue" 196 at the foot (content 156 -> (156 + 4) / 40 = 4 rows)
--          a taller window gives the extra height to the boss loot
local LEFT_W = 392                 -- the cards column; the lists take the rest
local INNER = LEFT_W - 2 * Skin.PAD   -- 368: text width inside a section
local TOP = Skin.CONTENT_TOP          -- -36: under the page header
local TARGET_H, ITEM_H, QUEUE_H = 164, 154, 196
local ROW_H, LOOT_ROWS, QUEUE_ROWS = 36, 7, 4
local QUEUE_MAX = 10
local DIM = "|cffa09c92"
local GREEN, RED = "|cff7fd99a", "|cffdb867a"
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"
local MAP_ICON = "Interface\\Icons\\INV_Misc_Map_01"
local COIN_ICON = "Interface\\Icons\\INV_Misc_Coin_02"
local MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
-- (2.2.0) icons (the game's own): the empty target and the session watch
local SECTION_ICON = {
    target = "Interface\\Icons\\INV_Misc_Spyglass_02",
    session = "Interface\\Icons\\INV_Misc_PocketWatch_01",
}

-- A texture cut to a circle (the talent buttons' mask); false on a client
-- without mask textures (the ring still hides the corners).
local function Round(owner, tex)
    if not (owner.CreateMaskTexture and tex.AddMaskTexture) then return false end
    local m = owner:CreateMaskTexture()
    m:SetTexture(MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    m:SetAllPoints(tex)
    tex:AddMaskTexture(m)
    return true
end

-- An icon in a round gold ring (same look as the Dungeons tab).
local function RingedIcon(parent, size)
    local tex = parent:CreateTexture(nil, "ARTWORK")
    tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local round = Round(parent, tex)
    tex.ring = Skin.RingIcon(parent, tex, size, round and math.floor(size * 0.8) or math.floor(size * 0.64))
    return tex
end

-- The icon of an item: the client's own (even before the item is cached).
local function IconOf(id)
    local D = TRM.Dungeon
    return (D and D.ItemIcon and D.ItemIcon(id)) or (BK.ItemIconFor and BK.ItemIconFor(id)) or nil
end

-- One line of a section, fixed width (no two-sided anchors): a cut line is
-- read in full with the mouse over it. role: a Skin.RoleText role.
local function Line(parent, x, y, w, role)
    local t = Skin.RoleText(parent, role or "small")
    t:SetPoint("TOPLEFT", x, y)
    t:SetWidth(w)
    t:SetWordWrap(false)
    Skin.HoverText(t)
    return t
end

-- Enable / Disable from a flag (true or false, never nil).
local function Able(btn, on)
    if on then btn:Enable() else btn:Disable() end
end

-- Button tooltips read at hover time, so they follow the EN/PT switch.
local function Tip(btn, en, pt)
    btn:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L2(en, pt), 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
end

local function Ago(t)
    if not t then return "" end
    local s = time() - t
    if s < 90 then return L2("just now", "agora") end
    if s < 3600 then return string.format(L2("%d min ago", "há %d min"), math.floor(s / 60)) end
    if s < 86400 then return string.format(L2("%d h ago", "há %d h"), math.floor(s / 3600)) end
    return string.format(L2("%d d ago", "há %d dia(s)"), math.floor(s / 86400))
end

local function Pct(c)
    if c >= 10 then return string.format("%.0f%%", c) end
    if c >= 1 then return string.format("%.1f%%", c) end
    return string.format("%.2g%%", c)
end

-- Kills for a chance q of at least one drop at p per kill.
local function KillsFor(p, q)
    if p >= 1 then return 1 end
    return math.ceil(math.log(1 - q) / math.log(1 - p))
end

-- name, link, quality hex, icon, r, g, b (asks the game for an uncached item)
local function ItemInfo(id)
    local get = TRM.API and TRM.API.GetItemInfo
    local name, link, quality, tex
    if get then
        local _
        name, link, quality, _, _, _, _, _, _, tex = get(id)
    end
    if not name and BK.WaitItem then BK.WaitItem(id) end
    local hex, r, g, b = "ffffffff", 1, 1, 1
    if quality and TRM.API.GetItemQualityColor then
        local cr, cg, cb, h = TRM.API.GetItemQualityColor(quality)
        if cr then r, g, b = cr, cg, cb end
        hex = h or hex
    end
    local icon = tex or IconOf(id) or QUESTION
    return name, link, hex, icon, r, g, b
end

local function GradeText(grade, measured)
    local D = TRM.Dungeon
    return "|cff" .. D.COLOR[grade] .. L2(D.LABEL[grade], D.LABEL_PT[grade] or D.LABEL[grade]) .. "|r  " .. DIM
        .. (measured and L2("your tries", "suas tentativas") or L2("estimate", "estimativa")) .. "|r"
end

-------------------------------------------------------------------------------
-- Session: tries logged on one boss since Start. Counted two ways: a hook on
-- the dungeon log (it sees every try) and the log itself (it survives a
-- /reload but keeps only 20 tries); the higher count wins.
-------------------------------------------------------------------------------
local function OnTry(_, p)
    local s = TRM.char and TRM.char.farmSession
    if not (s and s.start and not s.stop and p and p.targetResult and p.target == s.boss) then return end
    if p.targetResult == "solo" then s.solo = (s.solo or 0) + 1 else s.died = (s.died or 0) + 1 end
end
if TRM.Dungeon and type(TRM.Dungeon.OnPullEnd) == "function" and hooksecurefunc then
    hooksecurefunc(TRM.Dungeon, "OnPullEnd", function(...) pcall(OnTry, ...) end)
end

local function SessionTries(s)
    local solo, died, dur, n = 0, 0, 0, 0
    local log = s.key and TRM.char.dungeonLog and TRM.char.dungeonLog[s.key]
    local stop = (s.stop or time()) + 5
    for _, a in ipairs(log or {}) do
        local t = a.t or 0
        if t >= s.start and t <= stop then
            if a.r == "solo" then
                solo, n, dur = solo + 1, n + 1, dur + (a.d or 0)
            else
                died = died + 1
            end
        end
    end
    return math.max(solo, s.solo or 0), math.max(died, s.died or 0), n > 0 and dur / n or nil
end

-------------------------------------------------------------------------------
-- Queue: { dungeon = key, boss = name, item = id or nil }, oldest first
-------------------------------------------------------------------------------
local function Queue()
    TRM.char.farmQueue = TRM.char.farmQueue or {}
    return TRM.char.farmQueue
end

local function Same(e, dkey, bname) return e.dungeon == dkey and e.boss == bname end

-- Target from a queue entry; the item after SetTarget (it clears an item
-- that another boss drops).
local function SetFrom(e)
    local D = TRM.Dungeon
    if not D:Boss(e.dungeon, e.boss) then return end
    D:SetTarget(e.dungeon, e.boss)
    TRM.char.farmItem = e.item
    if TRM.RefreshHUD then TRM:RefreshHUD() end
end

local function QueueAdd()
    local boss, dungeon = TRM.Dungeon:Target()
    if not boss then return end
    local q = Queue()
    for _, e in ipairs(q) do
        if Same(e, dungeon.key, boss.name) then
            e.item = TRM.char.farmItem or e.item
            return
        end
    end
    if #q >= QUEUE_MAX then
        TRM:Print(string.format(L2("the farm queue is full (%d).", "a fila de farm está cheia (%d)."), QUEUE_MAX))
        return
    end
    q[#q + 1] = { dungeon = dungeon.key, boss = boss.name, item = TRM.char.farmItem }
end

-- Next: the first queued boss that isn't the target; the target goes last.
local function QueueNext()
    local D = TRM.Dungeon
    local q = Queue()
    local boss, dungeon = D:Target()
    local idx
    for i, e in ipairs(q) do
        if not (boss and Same(e, dungeon.key, boss.name)) and D:Boss(e.dungeon, e.boss) then idx = i break end
    end
    if not idx then return end
    local e = table.remove(q, idx)
    if boss then
        local queued = false
        for _, x in ipairs(q) do
            if Same(x, dungeon.key, boss.name) then queued = true end
        end
        if not queued then q[#q + 1] = { dungeon = dungeon.key, boss = boss.name, item = TRM.char.farmItem } end
    end
    SetFrom(e)
end

-------------------------------------------------------------------------------
-- Heavy work, cached by RefreshFarm: grade and needs, the loot rows, the odds
-------------------------------------------------------------------------------
local function Slow(boss, dungeon)
    local D, s = TRM.Dungeon, {}
    if boss then
        s.isList = D.IsList and D:IsList(dungeon, boss) or false
        if not s.isList then
            local ok, g, measured = pcall(D.Grade, D, dungeon.key, boss)
            if ok then s.grade, s.measured = g, measured end
            local ok2, _, _, needs = pcall(D.Estimate, D, boss)
            if ok2 then s.needs = needs end
        end
        s.tips, s.videos = D:BossTipCount(boss.name)
    end
    -- queue rows with their grade
    local rows = {}
    for i, e in ipairs(Queue()) do
        local b, d = D:Boss(e.dungeon, e.boss)
        local r = { e = e, i = i, boss = b, dungeon = d }
        if b and not (D.IsList and D:IsList(d, b)) then
            local ok, g, measured = pcall(D.Grade, D, d.key, b)
            if ok then r.grade, r.measured = g, measured end
        end
        rows[#rows + 1] = r
    end
    s.queue = rows
    return s
end

local function BuildLoot(boss, dungeon)
    local D, out, missing = TRM.Dungeon, {}, false
    local ok, list = pcall(D.LootTable, D, dungeon, boss)
    if not ok or type(list) ~= "table" then return out, false end
    for _, l in ipairs(list) do
        local name, link, hex, icon, r, g, b = ItemInfo(l.id)
        if not name then missing = true end
        local e = { id = l.id, name = name or l.name or ("item " .. l.id), link = link, hex = hex, icon = icon,
            qr = r, qg = g, qb = b, slot = l.slot, chance = l.chance, seen = l.seen, kills = l.kills, recipe = l.recipe }
        if link and not l.recipe then
            local okS, st = pcall(TRM.LinkStats, TRM, link)
            if okS and type(st) == "table" then e.spi, e.hp5, e.sta, e.def = st.spi, st.hp5, st.sta, st.def end
            -- better than what you wear: the tooltip's own comparison
            if TRM.ItemUpgradeFor then
                local okG, gain, item = pcall(TRM.ItemUpgradeFor, link)
                if okG and type(gain) == "number" and gain > 0.05 and item
                    and (not TRM.ItemTypeAllowed or TRM:ItemTypeAllowed(item)) then e.gain = gain end
            end
        end
        out[#out + 1] = e
    end
    return out, missing
end

-- Drop chance of the farmed item. (2.2.0) Measured by TRC's own drop log
-- (TRM.DropLog: looted kills of the boss, times the item was seen), never
-- read from another add-on and never guessed. kills = 0: nothing logged yet.
local function FarmChance(fi, boss, dungeon, loot)
    local inTarget
    for _, e in ipairs(loot or {}) do
        if e.id == fi then inTarget = true break end
    end
    local b, d = boss, dungeon
    if not inTarget then
        b, d = nil, nil
        if TRM.Wish and TRM.Wish.DropFor then
            local ok, b2, d2 = pcall(TRM.Wish.DropFor, TRM.Wish, fi)
            if ok and b2 and d2 then b, d = b2, d2 end
        end
    end
    local res = { inTarget = inTarget, boss = b, dungeon = d, kills = 0, seen = 0 }
    local DL = TRM.DropLog
    if b and not b.trash and DL then
        local ok, pct, kills, seen = pcall(DL.ChanceByName, DL, b.name, fi)
        if ok and type(pct) == "number" then
            res.chance, res.kills, res.seen = pct, kills, seen
        end
    end
    return res
end

-------------------------------------------------------------------------------
-- Build
-------------------------------------------------------------------------------
local function Invalidate(page)
    page.slowAt, page.lootAt = nil, nil
end

local function Changed(page)
    Invalidate(page)
    TRM:RefreshFarmTab()
end

local function BuildFarm(page)
    local D = TRM.Dungeon

    -- (2.5.0) the page header: title, "Boss, Dungeon - grade" (Refresh), and
    -- on the right [Pick a boss] [Clear] (Clear only with a target)
    page.header = Skin.PageHeader(page, "Target farm", "Alvo de farm")
    page.hClear = Skin.Button(page, "Clear", 60, Skin.ROW, function() D:SetTarget(nil) Changed(page) end)
    Tip(page.hClear, "Clear the farm target", "Limpar o alvo de farm")
    page.header:AddAction(page.hClear)
    page.hPick = Skin.Button(page, "Pick a boss", 100, Skin.ROW, function() TRM:OpenBook("dungeons", true) end)
    Tip(page.hPick, "Pick a boss in Dungeons and press Set as farm target", "Escolha um chefe em Masmorras e clique em Definir como alvo de farm")
    page.header:AddAction(page.hPick)

    page.cols = Skin.Columns(page, { LEFT_W, "*", gap = 12 })

    -- 1. the target
    local tc = Skin.Section(page, "Target", "Alvo")
    SectionIcon(tc, "Interface\\Icons\\INV_Misc_Map_01")
    page.cols:Place(tc, 1, TOP)
    tc:SetHeight(TARGET_H)
    tc.read = Skin.Button(tc, "Read tips", 76, Skin.ROW_S, function()
        local boss, dungeon = D:Target()
        -- (2.3.1) opens the boss on its Details view (tips, videos), not the loot view "Boss page" shows
        if boss then
            BK.dgDetails = true
            TRM.db.dgView = "details"
            TRM:ShowBoss(dungeon.key, boss.name)
        end
    end)
    Tip(tc.read, "The tips and videos for this boss, on its page in Dungeons", "As dicas e vídeos deste chefe, na página dele em Masmorras")
    tc:AddAction(tc.read)
    tc.open = Skin.Button(tc, "Boss page", 120, Skin.ROW_S, function()      -- (2.3.1) wider for "Página do chefe"
        local boss, dungeon = D:Target()
        if boss then
            BK.dgDetails = false
            TRM.db.dgView = "loot"
            TRM:ShowBoss(dungeon.key, boss.name)
        end
    end)
    Tip(tc.open, "Open this boss in Dungeons: tips, all drops, your tries", "Abre este chefe em Masmorras: dicas, todos os drops, suas tentativas")
    tc:AddAction(tc.open)
    local c = tc.content
    -- (2.2.0) the boss's icon (its most notable drop) in a round gold ring
    tc.portrait = RingedIcon(c, 58)
    tc.portrait:SetPoint("CENTER", c, "TOPLEFT", 29, -29)
    local TX = 58 + Skin.PAD                -- text beside the portrait
    tc.name = Line(c, TX, -2, INNER - TX, "body")
    tc.name:SetTextColor(Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3])
    tc.sub = Line(c, TX, -2 - 18, INNER - TX, "meta")
    tc.dot = c:CreateTexture(nil, "ARTWORK")
    tc.dot:SetSize(12, 12)
    tc.dot:SetPoint("TOPLEFT", TX, -2 - 18 - 18)
    tc.grade = Line(c, TX + 18, -2 - 18 - 18, INNER - TX - 18)
    tc.miss = Line(c, 0, -58 - Skin.GAP, INNER)
    tc.tips = Line(c, 0, -58 - Skin.GAP - Skin.LINE_H - Skin.GAP_S, INNER)
    page.tc = tc

    -- 2. the farmed item and its odds
    local ic = Skin.Section(page, "Farmed item", "Item farmado")
    SectionIcon(ic, "Interface\\Icons\\INV_Misc_Bag_10")
    page.cols:Place(ic, 1, TOP - TARGET_H - Skin.GAP)
    ic:SetHeight(ITEM_H)
    ic.wish = Skin.Button(ic, "Wishlist", 100, Skin.ROW_S, function() TRM:OpenBook("wishlist", true) end)
    Tip(ic.wish, "Your wishlist: Farm on an item makes its boss the target", "Sua lista de desejos: Farmar num item torna o chefe dele o alvo")
    ic:AddAction(ic.wish)
    ic.clear = Skin.Button(ic, "Clear item", 90, Skin.ROW_S, function()
        TRM.char.farmItem = nil
        if TRM.RefreshHUD then TRM:RefreshHUD() end
        Changed(page)
    end)
    Tip(ic.clear, "Stop farming this item (the target stays)", "Parar de farmar este item (o alvo continua)")
    ic:AddAction(ic.clear)
    c = ic.content
    ic.btn = CreateFrame("Button", nil, c)
    ic.btn:SetSize(36, 36)
    ic.btn:SetPoint("TOPLEFT", 0, 0)
    -- (2.2.0) the edge takes the item's quality colour
    ic.btn.edge = Skin.Fill(ic.btn, 0, 0, 0, 1, "BACKGROUND")
    ic.btn.edge:SetPoint("TOPLEFT", -1, 1)
    ic.btn.edge:SetPoint("BOTTOMRIGHT", 1, -1)
    ic.btn.tex = ic.btn:CreateTexture(nil, "ARTWORK")
    ic.btn.tex:SetAllPoints()
    ic.btn.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    ic.btn:SetScript("OnEnter", function(self)
        local fi = TRM.char and TRM.char.farmItem
        if not fi then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetHyperlink("item:" .. fi)
        Skin.AddClickHint(GameTooltip, "Shift-click: link  -  Ctrl-click: try on", "Shift + clique: link  -  Ctrl + clique: provar")
        GameTooltip:Show()
    end)
    ic.btn:SetScript("OnLeave", GameTooltip_Hide)
    ic.btn:SetScript("OnClick", function()
        local fi = TRM.char and TRM.char.farmItem
        if not fi then return end
        local _, link = ItemInfo(fi)
        if not link then return end
        if IsModifiedClick("CHATLINK") and ChatEdit_InsertLink then
            ChatEdit_InsertLink(link)
        elseif IsModifiedClick("DRESSUP") and DressUpItemLink then      -- (2.5.0) Ctrl-click: try it on, as on the loot rows
            DressUpItemLink(link)
        end
    end)
    local IX = 36 + Skin.PAD                -- text beside the icon
    ic.name = Line(c, IX, -1, INNER - IX, "body")
    ic.from = Line(c, IX, -1 - 18, INNER - IX, "meta")
    ic.lines = {}
    for i = 1, 3 do ic.lines[i] = Line(c, 0, -36 - Skin.GAP - (i - 1) * Skin.LINE_H, INNER) end
    page.ic = ic

    -- no target: one empty state where the target and the item go
    local none = Skin.Section(page, nil)
    page.cols:Place(none, 1, TOP)
    none:SetHeight(TARGET_H + Skin.GAP + ITEM_H)
    none.state = Skin.EmptyState(none.content,
        "The boss you farm over and over, for an item or for gold. Pick a boss in Dungeons and press Set as farm target, or press Farm on an item in your wishlist.",
        "O chefe que você farma, por um item ou por ouro. Escolha um chefe em Masmorras e clique em Definir como alvo de farm, ou clique em Farmar num item da sua lista de desejos.", {
            { "Pick a boss", "Escolher um chefe", function() TRM:OpenBook("dungeons", true) end,
                "Pick a boss in Dungeons and press Set as farm target", "Escolha um chefe em Masmorras e clique em Definir como alvo de farm", primary = true },
            { "Wishlist", "Lista de desejos", function() TRM:OpenBook("wishlist", true) end,
                "Your wishlist: Farm on an item makes its boss the target", "Sua lista de desejos: Farmar num item torna o chefe dele o alvo" },
        })
    none.state:SetIcon(SECTION_ICON.target)
    none.state:SetTitle("No farm target yet", "Nenhum alvo de farm ainda")
    none:Hide()
    page.none = none

    -- 3. the session
    local sc = Skin.Section(page, "Session", "Sessão")
    SectionIcon(sc, "Interface\\Icons\\INV_Misc_PocketWatch_01")
    page.cols:Place(sc, 1, TOP - TARGET_H - Skin.GAP - ITEM_H - Skin.GAP, 0)
    sc.go = Skin.Button(sc, "Start session", 110, Skin.ROW_S, function()
        local s = TRM.char.farmSession
        if s and not s.stop then
            s.stop = time()
        else
            local boss, dungeon = D:Target()
            if not boss then return end
            local function Begin()
                TRM.char.farmSession = { start = time(), key = D.BossKey(dungeon.key, boss.name),
                    boss = boss.name, dungeon = dungeon.key, solo = 0, died = 0 }
                Changed(page)
            end
            -- (2.3.1) a new session replaces the last one: ask first when it has counts worth keeping
            local solo0, died0 = 0, 0
            if s and s.start then solo0, died0 = SessionTries(s) end
            if (solo0 or 0) + (died0 or 0) > 0 then
                TRM:Confirm(L2("Start a new session? The last session's count is replaced.", "Iniciar uma nova sessão? A contagem da última sessão será trocada."), Begin)
            else
                Begin()
            end
            return
        end
        Changed(page)
    end)
    Tip(sc.go, "Start: count the tries on your target from now (kept after /reload). Stop: freeze the count.",
        "Iniciar: conta as tentativas no seu alvo a partir de agora (fica salvo após /reload). Parar: congela a contagem.")
    sc:AddAction(sc.go)
    c = sc.content
    -- (2.2.0) a watch: bright while a session runs
    sc.icon = RingedIcon(c, 34)
    sc.icon:SetTexture(SECTION_ICON.session)
    sc.icon:SetPoint("CENTER", c, "TOPLEFT", 17, -17)
    local SX = 34 + Skin.GAP_L / 2 + Skin.GAP_S      -- 46: text beside the watch
    sc.lines = {}
    sc.lines[1] = Line(c, SX, 0, INNER - SX)
    sc.lines[2] = Line(c, SX, -Skin.LINE_H - 2, INNER - SX)
    for i = 3, 5 do sc.lines[i] = Line(c, 0, -34 - Skin.GAP - (i - 3) * Skin.LINE_H, INNER) end
    -- (QoL) money, XP per hour, items looted, free bag slots; the mouse over
    -- it shows the whole line and the session's loot feed
    local gl = Skin.RoleText(c, "small")
    gl:SetPoint("TOPLEFT", 0, -34 - Skin.GAP - 3 * Skin.LINE_H)
    gl:SetWidth(INNER)
    gl:SetWordWrap(false)
    local hover = CreateFrame("Frame", nil, c)
    hover:SetAllPoints(gl)
    hover:EnableMouse(true)
    hover:SetScript("OnEnter", function(self)
        local t = gl:GetText()
        if not t or t == "" then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(t, 1, 1, 1, 1, true)
        local s = TRM.char and TRM.char.farmSession
        local feed = (TRM.QoL and s and s.start) and TRM.QoL:LootFeed(s) or {}
        if #feed > 0 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(L2("Looted this session (newest first):", "Saqueado nesta sessão (mais novo primeiro):"), 1, 0.82, 0)
            for _, e in ipairs(feed) do
                GameTooltip:AddLine("   " .. e.link .. ((e.n or 1) > 1 and (" x" .. e.n) or ""), 1, 1, 1)
            end
        end
        GameTooltip:AddLine(L2("Money leaves out what you sell to or spend at a vendor.", "O dinheiro deixa de fora o que você vende ou gasta no vendedor."), 0.6, 0.6, 0.6, true)
        GameTooltip:Show()
    end)
    hover:SetScript("OnLeave", GameTooltip_Hide)
    sc.lines[6] = gl
    page.sc = sc

    -- 4. the boss loot (right column; it takes the height a taller window adds)
    local ls = Skin.Section(page, "Boss loot", "Loot do chefe")
    SectionIcon(ls, "Interface\\Icons\\INV_Box_01")
    page.cols:Place(ls, 2, TOP, QUEUE_H + Skin.GAP)
    page.lootSec = ls
    page.lootList = Skin.List(ls.content, ROW_H, LOOT_ROWS, function(parent)
        local r = Skin.ItemRow(parent, ROW_H)
        r:SetScript("OnEnter", function(self)
            local l = self.entry
            if not l then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetHyperlink("item:" .. l.id)
            if l.gain then
                GameTooltip:AddLine(string.format(L2("+%.0f score over what you wear", "+%.0f de pontuação sobre o que você usa"), l.gain), 0.5, 0.88, 0.6)
            end
            Skin.AddClickHint(GameTooltip, "Click: farm this item  -  Shift-click: link in chat  -  Ctrl-click: try on  -  Right-click: wishlist",
                "Clique: farmar este item  -  Shift + clique: link no chat  -  Ctrl + clique: provar  -  Botão direito: lista de desejos")
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", GameTooltip_Hide)
        r:SetScript("OnClick", function(self)
            local l = self.entry
            if not l then return end
            if IsModifiedClick("CHATLINK") then
                if l.link and ChatEdit_InsertLink then ChatEdit_InsertLink(l.link) end
                return
            elseif IsModifiedClick("DRESSUP") and DressUpItemLink then      -- (2.3.1) Ctrl-click: try it on
                if l.link then DressUpItemLink(l.link) end
                return
            end
            TRM.char.farmItem = l.id
            TRM:Print(L2("farming: ", "farmando: ") .. (l.link or l.name))
            if TRM.RefreshHUD then TRM:RefreshHUD() end
            Changed(page)
        end)
        return r
    end, function(r, l)
        r.entry = l
        local farmed = TRM.char.farmItem == l.id
        -- gold edge on the farmed item (the bar colour drives the row edge)
        if farmed then
            r.bar:SetStatusBarColor(1, 0.82, 0.2, 1)
            r.bar:SetValue(1)
        else
            r.bar:SetStatusBarColor(Skin.ACCENT[1], Skin.ACCENT[2], Skin.ACCENT[3], 0.15)
            r.bar:SetValue(0)
        end
        r.icon:SetTexture(l.icon)
        r.icon:SetDesaturated(false)
        r.iconBorder:SetVertexColor(l.qr or 0.3, l.qg or 0.3, l.qb or 0.3, 1)
        r.left:SetText("|c" .. l.hex .. l.name .. "|r" .. (farmed and ("  |cffd8c9a3" .. L2("(farming)", "(farmando)") .. "|r") or ""))
        local st = {}
        if (l.spi or 0) > 0 then st[#st + 1] = l.spi .. L2(" Spi", " Esp") end
        if (l.hp5 or 0) > 0 then st[#st + 1] = l.hp5 .. " HP5" end
        if (l.sta or 0) > 0 then st[#st + 1] = l.sta .. L2(" Sta", " Vig") end
        if (l.def or 0) > 0 then st[#st + 1] = l.def .. L2(" Def", " Def") end
        local slot = l.slot or (l.recipe and L2("Recipe", "Receita")) or ""
        r.sub:SetText(slot .. (#st > 0 and ((slot ~= "" and "  -  " or "") .. GREEN .. table.concat(st, "  ") .. "|r") or ""))
        -- (2.2.0) TRC's drop log: the chance and its sample ("15% 3/20")
        r.right:SetText(l.chance and (Pct(l.chance) .. string.format(" |cff9d9d9d%d/%d|r", l.seen or 0, l.kills or 0)) or "|cff9d9d9d?|r")
        r.right2:SetText(l.gain and string.format(L2("|cff3fe08a+%.0f score|r", "|cff3fe08a+%.0f pontos|r"), l.gain) or "")
        r:SetStar(l.id)
    end)
    page.lootList:SetAllPoints(ls.content)
    ls:TakeFooter(page.lootList)
    -- no target / no drops known: said in the list's place
    page.lootEmpty = Skin.EmptyState(page.lootList, "", "")
    page.lootEmpty:Hide()

    -- 5. the queue (right column, at the foot)
    local qs = Skin.Section(page, "Farm queue", "Fila de farm")
    SectionIcon(qs, "Interface\\Icons\\INV_Misc_Note_01")
    qs:SetPoint("TOPLEFT", ls, "BOTTOMLEFT", 0, -Skin.GAP)
    qs:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0)
    page.queueSec = qs
    page.qNext = Skin.Button(qs, "Next", 64, Skin.ROW_S, function() QueueNext() Changed(page) end)
    Tip(page.qNext, "Farm the first boss in the queue; the current target goes to the end",
        "Farmar o primeiro chefe da fila; o alvo atual vai para o fim")
    qs:AddAction(page.qNext)
    page.qAdd = Skin.Button(qs, "Add current", 116, Skin.ROW_S, function() QueueAdd() Changed(page) end)
    Tip(page.qAdd, "Put the current target (and its item) in the queue", "Coloca o alvo atual (e o item dele) na fila")
    qs:AddAction(page.qAdd)
    page.queue = Skin.List(qs.content, ROW_H, QUEUE_ROWS, function(parent)
        local r = Skin.ItemRow(parent, ROW_H)
        -- (2.2.0) the boss's icon, round in a gold ring (as in Dungeons)
        local round = Round(r.fg, r.icon)
        r.ring = Skin.RingIcon(r.fg, r.icon, 32, round and 25 or 20)
        r.del = Skin.Button(r.fg, "Remove", 66, Skin.ROW_S, function()
            local q = Queue()
            for i, e in ipairs(q) do
                if r.entry and e == r.entry.e then table.remove(q, i) break end
            end
            Changed(page)
        end)
        r.del:SetPoint("RIGHT", r, "RIGHT", -10, 0)
        r.set = Skin.Button(r.fg, "Set", 50, Skin.ROW_S, function()
            if r.entry then SetFrom(r.entry.e) end
            Changed(page)
        end)
        r.set:SetPoint("RIGHT", r.del, "LEFT", -6, 0)
        Tip(r.set, "Make it the farm target", "Torna este o alvo de farm")
        r.right:ClearAllPoints()
        r.right:SetPoint("TOPRIGHT", r.set, "TOPLEFT", -10, 3)
        r.right2:ClearAllPoints()
        r.right2:SetPoint("BOTTOMRIGHT", r.set, "BOTTOMLEFT", -10, -4)
        r:SetScript("OnEnter", function(self)
            local q = self.entry
            if not q then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if q.e.item then
                GameTooltip:SetHyperlink("item:" .. q.e.item)
            else
                GameTooltip:SetText(TRM.Dungeon.DisplayName(q.boss or { name = q.e.boss }), 1, 1, 1)
            end
            Skin.AddClickHint(GameTooltip, "Set: make it the farm target  -  Remove: take it out of the queue",
                "Usar: torna este o alvo de farm  -  Remover: tira da fila")
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", GameTooltip_Hide)
        return r
    end, function(r, q)
        r.entry = q
        local e, tb, td = q.e, D:Target()
        local current = tb and Same(e, td.key, tb.name)
        if current then
            r.bar:SetStatusBarColor(1, 0.82, 0.2, 1)
            r.bar:SetValue(1)
        else
            r.bar:SetStatusBarColor(Skin.ACCENT[1], Skin.ACCENT[2], Skin.ACCENT[3], 0.15)
            r.bar:SetValue(0)
        end
        local iname
        if e.item then
            local name, _, hex, ii = ItemInfo(e.item)
            iname = "|T" .. ii .. ":14:14:0:0:64:64:5:59:5:59|t |c" .. hex .. (name or ("item " .. e.item)) .. "|r"
        end
        local d = q.dungeon
        local icon, waitId
        if q.boss and D.BossIcon then icon, waitId = D:BossIcon(d, q.boss) end
        if waitId and BK.WaitItem then BK.WaitItem(waitId) end
        icon = icon or (d and D.Icon and D:Icon(d)) or MAP_ICON
        r.icon:SetTexture(icon)
        r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        r.icon:SetDesaturated(not q.boss)
        r.iconBorder:SetVertexColor(0, 0, 0, 0)
        r.left:SetText(D.DisplayName(q.boss or { name = e.boss }) .. (q.boss and "" or (DIM .. L2("  (not found)", "  (não encontrado)") .. "|r")))
        r.sub:SetText((d and d.name or tostring(e.dungeon)) .. (iname and ("  -  " .. iname) or ""))
        r.right:SetText(q.grade and ("|cff" .. D.COLOR[q.grade] .. L2(D.LABEL[q.grade], D.LABEL_PT[q.grade] or D.LABEL[q.grade]) .. "|r") or "")
        r.right2:SetText(current and L2("current", "atual") or "")
        r.set:SetText(L2("Set", "Usar"))
        r.del:SetText(L2("Remove", "Remover"))
        Able(r.set, q.boss ~= nil and not current)
        r:SetStar(nil)
    end)
    page.queue:SetAllPoints(qs.content)
    qs:TakeFooter(page.queue)
    page.qEmpty = Skin.EmptyState(page.queue, "Empty. Add current puts your target here.", "Vazia. Adicionar atual coloca seu alvo aqui.")
    page.qEmpty:Hide()

    page:SetScript("OnShow", function() TRM:RefreshFarmTab() end)
end

-------------------------------------------------------------------------------
-- Refresh (4 times a second while shown): text from the caches; the heavy
-- parts every 2 s (grade, queue) / 10 s (loot), or when the target, the item
-- or the language changes.
-------------------------------------------------------------------------------
local function RefreshTarget(page, boss, dungeon, s)
    local tc, D = page.tc, TRM.Dungeon
    tc.open:SetText(L2("Boss page", "Página do chefe"))
    tc.read:SetText(L2("Read tips", "Ler dicas"))
    page.hPick:SetText(L2("Pick a boss", "Escolher um chefe"))
    page.hClear:SetText(L2("Clear", "Limpar"))
    page.hClear:SetShown(boss ~= nil)
    -- (no target, but an item still picked: the section says how to get one)
    if not boss then
        tc.portrait:SetTexture(SECTION_ICON.target)
        tc.name:SetText(L2("No target yet", "Nenhum alvo ainda"))
        tc.sub:SetText(L2("The boss you farm over and over, for an item or for gold", "O chefe que você farma, por um item ou por ouro"))
        tc.dot:Hide()
        tc.grade:SetText("")
        tc.miss:SetText(L2("Press Pick a boss, choose one and press Set as farm target,", "Clique em Escolher um chefe e em Definir como alvo de farm,"))
        tc.tips:SetText(L2("or press Farm on an item in your wishlist.", "ou clique em Farmar num item da sua lista de desejos."))
        tc.open:Disable()
        tc.read:Disable()
        return
    end
    tc.open:Enable()
    tc.name:SetText(D.DisplayName(boss))      -- (2.3.1)
    tc.sub:SetText(string.format(L2("%s  -  level %s", "%s  -  nível %s"), dungeon.name or "?", boss.level and tostring(boss.level) or "?"))
    if s.isList then
        tc.dot:Hide()
        tc.grade:SetText(L2("A drop list, not a boss: no solo grade", "Lista de drops, não um chefe: sem nota de solo"))
        tc.miss:SetText("")
    elseif s.grade then
        tc.dot:SetTexture(D.DOT[s.grade])
        tc.dot:Show()
        tc.grade:SetText(GradeText(s.grade, s.measured))
        local parts, info = {}, {}
        for _, n in ipairs(s.needs or {}) do
            if n.info then info[#info + 1] = n.text else parts[#parts + 1] = (n.text:gsub(" %(.-%)$", "")) end
        end
        local extra = #info > 0 and ("  " .. DIM .. "(" .. table.concat(info, ", ") .. ")|r") or ""
        tc.miss:SetText((#parts > 0 and (L2("Missing: ", "Falta: ") .. "|cffe8a080" .. table.concat(parts, ", ") .. "|r")
            or (GREEN .. L2("Nothing missing on your numbers", "Não falta nada nos seus números") .. "|r")) .. extra)
    else
        tc.dot:Hide()
        tc.grade:SetText(DIM .. L2("No grade (boss level unknown)", "Sem nota (nível do chefe desconhecido)") .. "|r")
        tc.miss:SetText("")
    end
    local tips, videos = s.tips or 0, s.videos or 0
    tc.tips:SetText(L2("Tips: ", "Dicas: ") .. D.TipText(tips, videos))
    Able(tc.read, tips + videos > 0)
end

local function RefreshItem(page, boss)
    local ic, fi, f = page.ic, TRM.char.farmItem, page.farmOdds
    -- (2.6.0) real icon: the farmed item itself
    if ic.titleIcon then
        local tex = fi and select(10, TRM.API.GetItemInfo(fi))
        ic.titleIcon:SetTexture(tex or "Interface\\Icons\\INV_Misc_Bag_10")
    end
    ic.clear:SetText(L2("Clear item", "Limpar item"))
    ic.wish:SetText(L2("Wishlist", "Lista de desejos"))
    if not fi then
        -- farming for gold: a coin, not an empty square
        ic.btn.tex:SetTexture(COIN_ICON)
        ic.btn.edge:SetVertexColor(Skin.BEIGE_DIM[1], Skin.BEIGE_DIM[2], Skin.BEIGE_DIM[3], 1)
        ic.name:SetText(L2("No item picked", "Nenhum item escolhido"))
        ic.from:SetText(L2("Farming for gold? No item needed.", "Farmando ouro? Não precisa de item."))
        ic.lines[1]:SetText(boss and L2("Click an item in the boss loot (right) to farm it,", "Clique num item do loot do chefe (à direita) para farmá-lo,")
            or L2("Pick a target first: its loot shows on the right,", "Escolha um alvo primeiro: o loot dele aparece à direita,"))
        ic.lines[2]:SetText(L2("or press Farm on an item in your wishlist.", "ou clique em Farmar num item da sua lista de desejos."))
        ic.lines[3]:SetText(L2("You will see its drop chance and how many kills it takes.", "Você verá a chance de drop e quantas mortes são precisas."))
        ic.clear:Disable()
        return
    end
    ic.clear:Enable()
    local name, link, hex, icon, qr, qg, qb = ItemInfo(fi)
    ic.btn.tex:SetTexture(icon)
    if name then
        ic.btn.edge:SetVertexColor(qr, qg, qb, 1)
    else
        ic.btn.edge:SetVertexColor(0, 0, 0, 1)
    end
    ic.name:SetText(link or ("|c" .. hex .. (name or ("item " .. fi)) .. "|r"))
    f = f or {}
    if f.inTarget then
        ic.from:SetText(L2("Drops from your target", "Dropa do seu alvo"))
    elseif f.boss then
        ic.from:SetText(string.format(L2("|cffe8a080Not from your target:|r %s (%s)", "|cffe8a080Não é do seu alvo:|r %s (%s)"), TRM.Dungeon.DisplayName(f.boss), f.dungeon.name or "?"))
    else
        ic.from:SetText(L2("No known boss drops it", "Nenhum chefe conhecido dropa este item"))
    end
    local p = f.chance and f.chance / 100
    if not p or p <= 0 then
        -- (2.2.0) no number until the drop log has seen it drop
        ic.lines[1]:SetText(L2("Drop chance unknown", "Chance de drop desconhecida") .. "  " .. DIM .. "("
            .. ((f.kills or 0) > 0 and string.format(L2("not seen in %d looted kills yet", "não visto em %d mortes saqueadas ainda"), f.kills)
                or L2("no kills logged yet", "nenhuma morte registrada ainda")) .. ")|r")
        ic.lines[2]:SetText(DIM .. L2("Loot it: TRC counts kills and drops, then shows the chance.",
            "Saqueie: o TRC conta mortes e drops e mostra a chance.") .. "|r")
        ic.lines[3]:SetText("")
        return
    end
    local src = TRM.DropLog and TRM.DropLog.Text(f.kills, f.seen)
        or string.format(L2("measured: %d of %d kills", "medido: %d de %d mortes"), f.seen or 0, f.kills or 0)
    ic.lines[1]:SetText(L2("Drop chance: ", "Chance de drop: ") .. "|cffd8c9a3" .. Pct(f.chance) .. "|r  " .. DIM .. "(" .. src .. ")|r")
    local avg = 1 / p
    ic.lines[2]:SetText(string.format(L2("About %s kills per drop  -  50%%: %d  -  90%%: %d kills",
        "Em média %s mortes por drop  -  50%%: %d  -  90%%: %d mortes"),
        avg < 10 and string.format("%.1f", avg) or string.format("%.0f", avg), KillsFor(p, 0.5), KillsFor(p, 0.9)))
    local s = TRM.char.farmSession
    if s and boss and s.boss == boss.name and f.inTarget then
        local solo = SessionTries(s)
        ic.lines[3]:SetText(string.format(L2("This session: %d kill(s)  -  chance it dropped by now: %.0f%%",
            "Nesta sessão: %d morte(s)  -  chance de já ter caído: %.0f%%"), solo, (1 - (1 - p) ^ solo) * 100))
    else
        ic.lines[3]:SetText(DIM .. L2("Start a session to see your odds as you go.", "Inicie uma sessão para ver suas chances enquanto farma.") .. "|r")
    end
end

local function RefreshSession(page, boss, dungeon)
    local sc, s = page.sc, TRM.char.farmSession
    local running = s and s.start and not s.stop
    sc.go:SetText(running and L2("Stop session", "Parar sessão") or L2("Start session", "Iniciar sessão"))
    sc.icon:SetDesaturated(not running)
    sc.icon:SetAlpha(running and 1 or 0.75)
    sc.go:SetPrimary(not running and boss ~= nil)
    Able(sc.go, running or boss ~= nil)
    if s and s.start then
        local elapsed = (s.stop or time()) - s.start
        local solo, died, avgKill = SessionTries(s)
        sc.lines[1]:SetText(string.format(running and L2("Running: %s on %s", "Rodando: %s em %s") or L2("Last session: %s on %s", "Última sessão: %s em %s"),
            "|cffd8c9a3" .. TRM.FormatTime(elapsed) .. "|r", s.boss and TRM.Dungeon.DisplayName({ name = s.boss }) or "?"))
        sc.lines[2]:SetText(string.format(L2("This session: %s%d solo|r, %s%d died|r", "Nesta sessão: %s%d solo|r, %s%d morte(s)|r"), GREEN, solo, RED, died))
        if solo > 0 and elapsed >= 60 then
            sc.lines[3]:SetText(string.format(L2("Kills per hour: |cffd8c9a3%.1f|r%s", "Mortes por hora: |cffd8c9a3%.1f|r%s"), solo * 3600 / elapsed,
                avgKill and (L2("  -  average kill ", "  -  morte média em ") .. TRM.FormatTime(avgKill)) or ""))
        else
            sc.lines[3]:SetText(DIM .. L2("Kills per hour show after your first kill.", "As mortes por hora aparecem depois da primeira morte.") .. "|r")
        end
    else
        sc.lines[1]:SetText(boss and L2("No session: use Start session", "Sem sessão: use Iniciar sessão")
            or L2("Pick a target to start a session.", "Escolha um alvo para iniciar."))
        sc.lines[2]:SetText(DIM .. L2("Counts your solo kills and deaths, and kills per hour.", "Conta mortes do chefe, as suas e as por hora.") .. "|r")
        sc.lines[3]:SetText("")
    end
    -- all tries kept for the target (like Home)
    local log = boss and TRM.char.dungeonLog and TRM.char.dungeonLog[TRM.Dungeon.BossKey(dungeon.key, boss.name)]
    if log and #log > 0 then
        local solos, deaths = 0, 0
        for _, a in ipairs(log) do
            if a.r == "solo" then solos = solos + 1 else deaths = deaths + 1 end
        end
        local a = log[1]
        sc.lines[4]:SetText(string.format(L2("Tries kept (last 20): %s%d solo|r, %s%d died|r", "Tentativas salvas (últimas 20): %s%d solo|r, %s%d morte(s)|r"),
            GREEN, solos, RED, deaths))
        sc.lines[5]:SetText(string.format(L2("Last: %s in %s, %d Spirit, %s", "Última: %s em %s, %d de Espírito, %s"),
            a.r == "solo" and (GREEN .. "solo|r") or (RED .. L2("died", "morreu") .. "|r"), TRM.FormatTime(a.d or 0), a.spi or 0, Ago(a.t)))
    else
        sc.lines[4]:SetText(boss and L2("No tries yet: fight it solo and it is logged by itself.", "Nenhuma tentativa ainda: lute solo e fica salvo sozinho.") or "")
        sc.lines[5]:SetText("")
    end
    -- (QoL) money, XP per hour, items looted, free bag slots
    local Q = TRM.QoL
    local bags = Q and string.format(L2("Bags %d free", "Bolsas %d livres"), Q:FreeSlots()) or ""
    if Q and s and s.start then
        local money, xp, loot, elapsed = Q:SessionStats(s)
        local m = (money < 0 and "-" or "+") .. TRM.Money(math.abs(money))
        if elapsed >= 60 then
            m = m .. " (" .. (money < 0 and "-" or "") .. TRM.Money(math.abs(money) * 3600 / elapsed) .. "/h)"
        end
        local x = elapsed >= 60 and (TRM.FormatNumber(xp * 3600 / elapsed) .. " XP/h") or (TRM.FormatNumber(xp) .. " XP")
        sc.lines[6]:SetText(string.format(L2("Money %s - %s - Loot %d - %s", "Dinheiro %s - %s - Saque %d - %s"),
            m, x, loot, bags))
    else
        sc.lines[6]:SetText(bags)
    end
end

local function RefreshFarm(page)
    if not (page and page.tc and TRM.char and TRM.Dungeon) then return end
    local D = TRM.Dungeon
    local lang = (TRM.db and TRM.db.lang) or "en"
    local now = GetTime()
    local boss, dungeon = D:Target()
    local key = boss and D.BossKey(dungeon.key, boss.name) or ""
    local fi = TRM.char.farmItem
    local newKey = page.cKey ~= key
    local changed = newKey or page.cLang ~= lang or page.cItem ~= fi
    page.cKey, page.cLang, page.cItem = key, lang, fi

    if changed or not page.slowAt or now - page.slowAt > 2 then
        page.slowAt = now
        page.slow = Slow(boss, dungeon)
    end
    if changed or not page.lootAt or now - page.lootAt > (page.lootMissing and 2 or 10) then
        page.lootAt = now
        if boss then
            page.loot, page.lootMissing = BuildLoot(boss, dungeon)
        else
            page.loot, page.lootMissing = {}, false
        end
        page.farmOdds = fi and FarmChance(fi, boss, dungeon, page.loot) or nil
    end
    if newKey then page.lootList.offset = 0 end
    if newKey or not page.portraitSet then
        -- (2.2.0) the boss's icon (its most notable drop); a drop the client
        -- hasn't sent yet: asked for, and tried again on the next refresh
        page.portraitSet = true
        if boss then
            local ok, icon, waitId = false, nil, nil
            if D.BossIcon then ok, icon, waitId = pcall(D.BossIcon, D, dungeon, boss) end
            if waitId then
                page.portraitSet = false
                if BK.WaitItem then BK.WaitItem(waitId) end
            end
            page.tc.portrait:SetTexture((ok and icon) or (D.Icon and D:Icon(dungeon)) or MAP_ICON)
        end
    end

    local s = page.slow or {}
    -- (2.5.0) texts that follow the EN/PT switch: set when the language changes
    if page.titleLang ~= lang then
        page.titleLang = lang
        page.header:SetTitle("Target farm", "Alvo de farm")
        page.tc:SetTitle("Target", "Alvo")
        page.ic:SetTitle("Farmed item", "Item farmado")
        page.sc:SetTitle("Session", "Sessão")
        page.lootSec:SetTitle("Boss loot", "Loot do chefe")
        page.lootSec:SetNote(L2("Click: farm it  -  +score: beats what you wear", "Clique: farmar  -  +pontos: supera o seu"))
        page.queueSec:SetTitle("Farm queue", "Fila de farm")
        page.none.state:SetTitle("No farm target yet", "Nenhum alvo de farm ainda")
        page.none.state:Set("The boss you farm over and over, for an item or for gold. Pick a boss in Dungeons and press Set as farm target, or press Farm on an item in your wishlist.",
            "O chefe que você farma, por um item ou por ouro. Escolha um chefe em Masmorras e clique em Definir como alvo de farm, ou clique em Farmar num item da sua lista de desejos.")
        page.none.state.buttons[1]:SetText(L2("Pick a boss", "Escolher um chefe"))
        page.none.state.buttons[2]:SetText(L2("Wishlist", "Lista de desejos"))
        page.qEmpty:Set("Empty. Add current puts your target here.", "Vazia. Adicionar atual coloca seu alvo aqui.")
        page.lootEmptyKey = nil
    end
    page.qAdd:SetText(L2("Add current", "Adicionar atual"))
    page.qNext:SetText(L2("Next", "Próximo"))

    -- the header's subtitle: "Boss, Dungeon - grade" or "No target"
    if boss then
        local sub = D.DisplayName(boss) .. ", " .. (dungeon.name or "?")
        if s.grade then
            sub = sub .. "  -  |cff" .. D.COLOR[s.grade] .. L2(D.LABEL[s.grade], D.LABEL_PT[s.grade] or D.LABEL[s.grade]) .. "|r"
        end
        page.header:SetSubtitle(sub)
    else
        page.header:SetSubtitle(L2("No target", "Nenhum alvo"))
    end

    -- no target (and no item): one empty state in place of Target + Farmed item
    local none = not boss and not fi
    page.none:SetShown(none)
    page.tc:SetShown(not none)
    page.ic:SetShown(not none)

    RefreshTarget(page, boss, dungeon, s)
    RefreshItem(page, boss)
    RefreshSession(page, boss, dungeon)

    -- loot
    page.lootList.items = page.loot or {}
    page.lootList:Refresh()
    local lootKey = not boss and "none" or (#page.lootList.items == 0 and "nodrops") or nil
    if lootKey and lootKey ~= page.lootEmptyKey then
        if lootKey == "none" then
            page.lootEmpty:SetTitle(nil)
            page.lootEmpty:Set("Pick a target: its loot shows here. Click an item to farm it.", "Escolha um alvo: o loot dele aparece aqui. Clique num item para farmá-lo.")
        else
            page.lootEmpty:SetTitle("No drops known yet", "Nenhum drop conhecido ainda")
            page.lootEmpty:Set("Loot this boss: TRC's drop log adds what it sees.",
                "Saqueie este chefe: o registro de drops do TRC acrescenta o que vir.")
        end
    end
    page.lootEmptyKey = lootKey
    page.lootEmpty:SetShown(lootKey ~= nil)

    -- queue
    local q = s.queue or {}
    page.queue.items = q
    page.queue:Refresh()
    page.qEmpty:SetShown(#q == 0)
    local queued, other = false, false
    for _, r in ipairs(q) do
        if boss and Same(r.e, dungeon.key, boss.name) then queued = true elseif r.boss then other = true end
    end
    Able(page.qAdd, boss ~= nil and (queued or #q < QUEUE_MAX))
    Able(page.qNext, other)
end

function TRM:RefreshFarmTab()
    if BK.book and BK.book:IsShown() and BK.book.current == "farm" then
        self:Safe("farm tab", RefreshFarm, BK.pages.farm)
    end
end

-- what the window and the other tabs call
BK.BuildFarm = BuildFarm
BK.RefreshFarm = RefreshFarm
