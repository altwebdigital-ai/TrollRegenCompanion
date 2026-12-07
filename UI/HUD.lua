-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local Skin = TRM.Skin

-- The regen panel, "Iron & Parchment".
--
--   header    icon, name, EN/PT, options, close (right-click the window: show/hide parts)
--   card      parchment: in-fight regen big, resting regen beside it,
--             health bar with "full in", ready-to-solo line
--   [+] This fight / Spirit & today / Buffs / Shortcuts  (each folds)
--
-- The body (card, rows, buff icons, shortcuts) is built by TRM:BuildRegenBody
-- so the same panel lives in the floating window and on the Companion's Home
-- page. Parts picked in Options fold away by themselves in combat.

TRM.NAME = "Troll Warrior Companion"

local W = 300
local PAD = 10
local hud
local bodies = {}          -- every regen body on screen (window + Home page)

-------------------------------------------------------------------------------
-- Palette and fonts
-------------------------------------------------------------------------------
local TEXT_C = Skin.TEXT
local DIM = Skin.BEIGE_DIM
local BEIGE = Skin.BEIGE
local GOLD = Skin.GOLD
local INK = Skin.INK
local INK_DIM = { 0.32, 0.22, 0.11 }       -- (1.9.3) darker: readable on the parchment
local GREEN = { 0.45, 0.92, 0.56 }       -- regen on iron
local GREEN_DIM = { 0.32, 0.60, 0.40 }
local GREEN_INK = { 0.03, 0.30, 0.10 }   -- regen on parchment (1.9.3: darker)
local BLOOD = { 0.52, 0.06, 0.04 }       -- missing, on parchment (1.9.3: darker)
local AMBER = { 0.40, 0.24, 0.00 }       -- (1.9.3: darker)
local RED_LIT = { 0.95, 0.45, 0.38 }
local AMBER_LIT = Skin.AMBER

local FONT_TITLE = "Fonts\\MORPHEUS.TTF"
local FONT_BIG = "Fonts\\SKURRI.TTF"
local FONT_WORD = "Fonts\\FRIZQT__.TTF"
local FONT_NUM = "Fonts\\ARIALN.TTF"

-- onCard: ink on parchment, no shadow.
local function Font(parent, path, size, color, justify, flags, onCard)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    if not fs:SetFont(path, size, flags or "") then
        fs:SetFontObject("GameFontHighlightSmall")
    end
    fs:SetJustifyH(justify or "LEFT")
    local c = color or TEXT_C
    fs:SetTextColor(c[1], c[2], c[3])
    if onCard then
        fs:SetShadowOffset(0, 0)
    else
        fs:SetShadowOffset(1, -1)
        fs:SetShadowColor(0, 0, 0, 0.9)
    end
    return fs
end
TRM.UIFont = Font

local function Hex(c)
    return string.format("%02x%02x%02x", c[1] * 255, c[2] * 255, c[3] * 255)
end

-------------------------------------------------------------------------------
-- Words (simple English by default; Portuguese with the EN/PT button)
-------------------------------------------------------------------------------
local TEXT = {
    en = {
        fighting = "IN-COMBAT REGEN", fightingNow = "FIGHTING", calibrated = "calibrated", resting = "RESTING", bloodrage = "BLOODRAGE: NO SPIRIT REGEN",
        perMin = "%s a minute", fullIn = "%s to full",
        sec_pull = "This fight", sec_stats = "Spirit & today", sec_buffs = "Buffs", sec_footer = "Shortcuts",
        fightTime = "fight time", healed = "healed", lastFight = "last: %s", noFight = "no fight yet", now = "now",
        spirit = "Spirit", fromBuffs = "+%d from buffs", today = "Today", fights = "fights",
        active = "%s of %d on",
        soloNone = "No solo target - pick a boss in Dungeons",
        solo = "Solo %s:", ready = "READY", almost = "ALMOST", notyet = "NOT YET", measured = "tested",
        need = "need %s", nSpirit = "+%d Spirit", nHit = "+%.1f%% hit", nLevels = "+%d levels",
        fold = "Click to fold", unfold = "Click to unfold", rightClick = "Right-click: choose what shows",
        options = "Options", lang = "Language: English  |cff9c9c9c(click for Português)|r",
        locked = "Locked in place - click to unlock", unlocked = "Click to lock the window in place",
        o_pulls = "Fight history", o_buffs = "Spirit buffs & food", o_gear = "Gear finder (Spirit + Tank)",
        o_bis = "Best gear set", o_dungeons = "Dungeons: solo targets",
        o_home = "Open the Companion (/trc)", o_calc = "Worth swapping? Drag two items in (/trc calc)",
    },
    pt = {
        fighting = "REGEN EM COMBATE", fightingNow = "LUTANDO", calibrated = "calibrado", resting = "DESCANSANDO", bloodrage = "BLOODRAGE: SEM REGEN DE ESPÍRITO",
        perMin = "%s por minuto", fullIn = "%s para encher",
        sec_pull = "Luta atual", sec_stats = "Espírito e hoje", sec_buffs = "Buffs", sec_footer = "Atalhos",
        fightTime = "tempo de luta", healed = "curados", lastFight = "última: %s", noFight = "nenhuma luta ainda", now = "agora",
        spirit = "Espírito", fromBuffs = "+%d de buffs", today = "Hoje", fights = "lutas",
        active = "%s de %d ativos",
        soloNone = "Sem alvo de solo - escolha um chefe em Masmorras",
        solo = "Solar %s:", ready = "PRONTO", almost = "QUASE", notyet = "AINDA NÃO", measured = "testado",
        need = "falta %s", nSpirit = "+%d de Espírito", nHit = "+%.1f%% de acerto", nLevels = "+%d níveis",
        fold = "Clique para recolher", unfold = "Clique para abrir", rightClick = "Botão direito: escolher o que aparece",
        options = "Opções", lang = "Idioma: Português  |cff9c9c9c(clique para English)|r",
        locked = "Travada no lugar - clique para destravar", unlocked = "Clique para travar a janela no lugar",
        o_pulls = "Histórico de lutas", o_buffs = "Buffs e comida de Espírito", o_gear = "Achar equipamento (Espírito + Tanque)",
        o_bis = "Melhor conjunto", o_dungeons = "Masmorras: alvos de solo",
        o_home = "Abrir o Companion (/trc)", o_calc = "Vale a pena trocar? Arraste dois itens (/trc calc)",
    },
}

function TRM:L(key)
    local lang = (self.db and self.db.lang) or "en"
    return (TEXT[lang] and TEXT[lang][key]) or TEXT.en[key] or key
end

local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

local SECTIONS = {
    { key = "regen", label = "Regen numbers (fight / rest)" },
    { key = "health", label = "Health and time to full" },
    { key = "pull", label = "This fight", fold = true },
    { key = "stats", label = "Spirit & today", fold = true },
    { key = "buffs", label = "Buffs", fold = true },
    { key = "footer", label = "Shortcuts", fold = true },
}
-- One-click picks in the right-click menu: a button name and the parts it
-- keeps (space separated); every part not named is switched off.
local PRESETS = {
    { name = "Everything", keep = "regen health pull stats buffs footer" },
    { name = "Just the regen", keep = "regen" },
    { name = "Regen + health", keep = "regen health" },
    { name = "Regen + fight", keep = "regen health pull" },
}

local function PresetMap(preset)
    local map = {}
    for part in string.gmatch(preset.keep, "%S+") do
        map[part] = true
    end
    return map
end

TRM.HUD_SECTIONS = SECTIONS      -- Options lists the same parts for the in-combat fold

-------------------------------------------------------------------------------
-- Position (saved by the top-left corner, so folding keeps the top in place)
-------------------------------------------------------------------------------
local function SavePosition()
    local db = TRM.db
    local x, y = hud:GetLeft(), hud:GetTop()
    if x and y then
        db.point = "TOPLEFT"
        db.relativePoint = "BOTTOMLEFT"
        db.x, db.y = x, y
    end
end

-- The saved corner, or a spot a little above the middle on a fresh install.
local function SavedAnchor(db)
    if not db.point then
        return "CENTER", "CENTER", 0, 180
    end
    return db.point, db.relativePoint, db.x, db.y
end

function TRM:ApplyLayout()
    if not hud then return end
    local db = self.db
    if hud.SetBackdropColor then
        local iron = Skin.IRON
        local alpha = math.max(0.6, db.alpha or 0.94)
        hud:SetBackdropColor(iron[1], iron[2], iron[3], alpha)
    end
    hud:SetScale(db.scale or 1)
    local point, relPoint, x, y = SavedAnchor(db)
    hud:ClearAllPoints()
    hud:SetPoint(point, UIParent, relPoint, x, y)
    local key = hud.body and hud.body.lockBtn
    if key then key:SetActive(db.locked and true or false) end
end

local LOCK_WORDS = {
    [true] = { "Window pinned in place.", "Janela fixada no lugar." },
    [false] = { "Window can be dragged again.", "A janela pode ser arrastada de novo." },
}

function TRM:SetLocked(on)
    local pinned = on and true or false
    local words = LOCK_WORDS[pinned]
    self.db.locked = pinned
    self:ApplyLayout()
    self:Print(L2(words[1], words[2]))
end

function TRM:ToggleHUD()
    if not hud then return end
    self.db.hudShown = not hud:IsShown()
    hud:SetShown(self.db.hudShown)
end

-------------------------------------------------------------------------------
-- Building blocks
-------------------------------------------------------------------------------
local function Tip(frame, textFn)
    frame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(textFn(), 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", GameTooltip_Hide)
end

-- A 9px square with a drawn plus or minus (no Blizzard +/- art).
local function FoldBox(parent)
    local box = CreateFrame("Frame", nil, parent)
    box:SetSize(9, 9)
    box.edge = Skin.Fill(box, BEIGE[1], BEIGE[2], BEIGE[3], 0.45, "BORDER")
    box.edge:SetAllPoints()
    box.bg = Skin.Fill(box, Skin.IRON[1], Skin.IRON[2], Skin.IRON[3], 1, "ARTWORK")
    box.bg:SetPoint("TOPLEFT", 1, -1)
    box.bg:SetPoint("BOTTOMRIGHT", -1, 1)
    box.h = Skin.Fill(box, BEIGE[1], BEIGE[2], BEIGE[3], 0.95, "OVERLAY")
    box.h:SetSize(5, 1)
    box.h:SetPoint("CENTER")
    box.v = Skin.Fill(box, BEIGE[1], BEIGE[2], BEIGE[3], 0.95, "OVERLAY")
    box.v:SetSize(1, 5)
    box.v:SetPoint("CENTER")
    function box:SetOpen(open) self.v:SetShown(not open) end
    return box
end

-- Row header: fold box, name, and a one-line summary while folded.
local function SectionHeader(parent, key)
    local h = CreateFrame("Button", nil, parent)
    h:SetHeight(22)
    h.rule = Skin.Hairline(h, Skin.LINE, 1)
    h.rule:SetPoint("TOPLEFT", 0, 0)
    h.rule:SetPoint("TOPRIGHT", 0, 0)
    h.toggle = FoldBox(h)
    h.toggle:SetPoint("LEFT", 1, -1)
    h.label = Font(h, FONT_WORD, 11, GOLD)
    h.label:SetPoint("LEFT", h.toggle, "RIGHT", 7, 0)
    h.summary = Font(h, FONT_WORD, 11, TEXT_C, "RIGHT")
    h.summary:SetPoint("RIGHT", 0, -1)
    h.summary:SetPoint("LEFT", h.label, "RIGHT", 8, 0)
    h.summary:SetWordWrap(false)
    h.hl = h:CreateTexture(nil, "HIGHLIGHT")
    h.hl:SetTexture(Skin.FLAT)
    h.hl:SetVertexColor(BEIGE[1], BEIGE[2], BEIGE[3], 0.05)
    h.hl:SetPoint("TOPLEFT", -4, -1)
    h.hl:SetPoint("BOTTOMRIGHT", 4, 0)
    h:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    h:SetScript("OnClick", function(_, button)
        if button == "RightButton" then
            TRM:ShowSectionMenu()
        else
            TRM:ToggleSectionOpen(key)
        end
    end)
    h:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(TRM:SectionOpen(key) and TRM:L("fold") or TRM:L("unfold"), 1, 1, 1)
        GameTooltip:AddLine(TRM:L("rightClick"), 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    h:SetScript("OnLeave", GameTooltip_Hide)
    return h
end

-- A small flat text button (EN/PT).
local function Pill(parent, w, onClick)
    local b = CreateFrame("Button", nil, parent, Skin.TEMPLATE)
    b:SetSize(w, 15)
    Skin.Backdrop(b, Skin.IRON_2, 1, Skin.FIELD_EDGE)
    b.text = Font(b, FONT_WORD, 10, BEIGE, "CENTER")   -- (1.9.5) 8 -> 10
    b.text:SetPoint("CENTER", 0, 0)
    b:SetScript("OnClick", onClick)
    b.hl = b:CreateTexture(nil, "HIGHLIGHT")
    b.hl:SetTexture(Skin.FLAT)
    b.hl:SetVertexColor(BEIGE[1], BEIGE[2], BEIGE[3], 0.12)
    b.hl:SetAllPoints()
    return b
end

-------------------------------------------------------------------------------
-- The body: the same panel in the window and on the Home page
-------------------------------------------------------------------------------
-- (1.9.4) OpenBook(tab, true): a shortcut never closes a tab that is already open
local SHORTCUTS = {
    { "Interface\\Icons\\Spell_Nature_Regenerate", "o_home", function() TRM:OpenBook("home", true) end },
    { "Interface\\Icons\\INV_Misc_PocketWatch_01", "o_pulls", function() TRM:OpenBook("pulls", true) end },
    { "Interface\\Icons\\Spell_Nature_Regeneration", "o_buffs", function() TRM:OpenBook("buffs", true) end },
    { "Interface\\Icons\\INV_Chest_Plate06", "o_gear", function() TRM:OpenBook("gear", true) end },
    { "Interface\\Icons\\INV_Misc_Book_09", "o_bis", function() TRM:OpenBook("bis", true) end },
    { "Interface\\Icons\\INV_Misc_Map_01", "o_dungeons", function() TRM:OpenBook("dungeons", true) end },
}

-- opts.width: inner width (for buff icon fitting); opts.foldable: rows get
-- fold headers (the floating window); opts.shortcuts: build the shortcut row.
function TRM:BuildRegenBody(parent, opts)
    opts = opts or {}
    local v = { parent = parent, width = opts.width or (W - PAD * 2), foldable = opts.foldable }

    -- the parchment card behind regen, health and the solo line
    local card = Skin.Card(parent)
    v.card = card

    -- regen: the fight number leads
    local regen = CreateFrame("Frame", nil, card)
    regen:SetHeight(62)
    regen.fightLabel = Font(regen, FONT_WORD, 10, INK_DIM, nil, nil, true)
    regen.fightLabel:SetPoint("TOPLEFT", 0, 0)
    -- (1.9.3) kept inside the fight column (the divider sits at 56%)
    regen.fightLabel:SetWidth(math.floor((v.width or 280) * 0.56) - 6)
    regen.fightLabel:SetWordWrap(false)
    regen.fight = Font(regen, FONT_BIG, 36, INK, nil, nil, true)
    regen.fight:SetPoint("TOPLEFT", -1, -12)
    regen.fightUnit = Font(regen, FONT_WORD, 11, INK_DIM, nil, nil, true)
    regen.fightUnit:SetPoint("BOTTOMLEFT", regen.fight, "BOTTOMRIGHT", 3, 6)
    regen.fightUnit:SetText("HP/s")
    regen.fightSub = Font(regen, FONT_WORD, 10, INK_DIM, nil, nil, true)
    regen.fightSub:SetWidth(math.floor((v.width or 280) * 0.56) - 6)
    regen.fightSub:SetWordWrap(false)
    regen.fightSub:SetPoint("TOPLEFT", regen.fight, "BOTTOMLEFT", 1, -1)
    -- a hairline of ink between the two numbers
    regen.div = Skin.Fill(regen, INK[1], INK[2], INK[3], 0.22, "ARTWORK")
    regen.div:SetWidth(1)
    regen.div:SetPoint("TOPLEFT", regen, "TOPLEFT", math.floor(v.width * 0.56), -2)
    regen.div:SetPoint("BOTTOMLEFT", regen, "BOTTOMLEFT", math.floor(v.width * 0.56), 4)
    regen.restLabel = Font(regen, FONT_WORD, 10, INK_DIM, "RIGHT", nil, true)
    regen.restLabel:SetPoint("TOPRIGHT", 0, 0)
    regen.restUnit = Font(regen, FONT_WORD, 10, INK_DIM, "RIGHT", nil, true)
    regen.restUnit:SetPoint("TOPRIGHT", 0, -24)
    regen.restUnit:SetText("HP/s")
    regen.rest = Font(regen, FONT_NUM, 23, INK, "RIGHT", nil, true)
    regen.rest:SetPoint("BOTTOMRIGHT", regen.restUnit, "BOTTOMLEFT", -3, -2)
    regen.restSub = Font(regen, FONT_WORD, 10, INK_DIM, "RIGHT", nil, true)
    regen.restSub:SetPoint("TOPRIGHT", 0, -41)
    local fightHit = CreateFrame("Frame", nil, regen)
    fightHit:SetPoint("TOPLEFT")
    fightHit:SetPoint("BOTTOMLEFT")
    fightHit:SetWidth(v.width * 0.55)
    fightHit:EnableMouse(true)
    fightHit:SetScript("OnEnter", function(self) TRM:RegenTooltip(self, true) end)
    fightHit:SetScript("OnLeave", GameTooltip_Hide)
    local restHit = CreateFrame("Frame", nil, regen)
    restHit:SetPoint("TOPRIGHT")
    restHit:SetPoint("BOTTOMRIGHT")
    restHit:SetWidth(v.width * 0.42)
    restHit:EnableMouse(true)
    restHit:SetScript("OnEnter", function(self) TRM:RegenTooltip(self, false) end)
    restHit:SetScript("OnLeave", GameTooltip_Hide)
    v.regen = regen

    -- health: dark ink trough, green fill with a soft top light
    local hb = CreateFrame("StatusBar", nil, card)
    hb:SetHeight(15)
    hb:SetStatusBarTexture(Skin.FLAT)
    hb:SetStatusBarColor(0.22, 0.60, 0.32)
    hb.bg = Skin.Fill(hb, 0.13, 0.10, 0.07, 1)
    hb.bg:SetAllPoints()
    hb.bg:SetDrawLayer("BACKGROUND", 1)
    hb.edge = Skin.Fill(hb, INK[1], INK[2], INK[3], 1, "BACKGROUND")
    hb.edge:SetPoint("TOPLEFT", -1, 1)
    hb.edge:SetPoint("BOTTOMRIGHT", 1, -1)
    hb.shine = Skin.Fill(hb, 1, 1, 1, 1, "ARTWORK")
    hb.shine:SetPoint("TOPLEFT", hb:GetStatusBarTexture(), "TOPLEFT")
    hb.shine:SetPoint("BOTTOMRIGHT", hb:GetStatusBarTexture(), "RIGHT")
    Skin.Gradient(hb.shine, { 1, 1, 1, 0.18 }, { 1, 1, 1, 0.02 })
    hb.text = Font(hb, FONT_NUM, 12, { 1, 1, 1 }, "CENTER", "OUTLINE")
    hb.text:SetPoint("CENTER", 0, 0)
    v.healthBar = hb

    -- ready to solo? (the farm target from the Dungeons tab)
    local solo = CreateFrame("Button", nil, card)
    solo:SetHeight(18)
    solo.dot = solo:CreateTexture(nil, "ARTWORK")
    solo.dot:SetSize(12, 12)
    solo.dot:SetPoint("LEFT", 0, 0)
    solo.text = Font(solo, FONT_WORD, 11, INK, nil, nil, true)
    solo.text:SetPoint("LEFT", solo.dot, "RIGHT", 5, 0)
    solo.text:SetPoint("RIGHT", 0, 0)
    solo.text:SetWordWrap(false)
    solo.hl = solo:CreateTexture(nil, "HIGHLIGHT")
    solo.hl:SetTexture(Skin.FLAT)
    solo.hl:SetVertexColor(INK[1], INK[2], INK[3], 0.07)
    solo.hl:SetPoint("TOPLEFT", -4, 1)
    solo.hl:SetPoint("BOTTOMRIGHT", 4, -1)
    -- (1.9.4) the solo line and the shortcuts only open: they never close a tab that is already open
    solo:SetScript("OnClick", function() TRM:OpenBook("dungeons", true) end)
    v.solo = solo

    -- folding rows (window) or plain titled rows (Home page)
    v.heads = {}
    for _, s in ipairs(SECTIONS) do
        if s.fold and (s.key ~= "footer" or opts.shortcuts) then
            v.heads[s.key] = SectionHeader(parent, s.key)
            if not opts.foldable then
                v.heads[s.key].toggle:Hide()
                v.heads[s.key].label:SetPoint("LEFT", 0, 0)
                v.heads[s.key]:EnableMouse(false)
            end
        end
    end

    -- this fight: time left, healed right
    local live = CreateFrame("Frame", nil, parent)
    live:SetHeight(24)
    live.time = Font(live, FONT_NUM, 19, TEXT_C)
    live.time:SetPoint("LEFT", 16, 0)
    live.timeUnit = Font(live, FONT_WORD, 10, DIM)
    live.timeUnit:SetPoint("BOTTOMLEFT", live.time, "BOTTOMRIGHT", 4, 2)
    live.heal = Font(live, FONT_NUM, 19, GREEN, "RIGHT")
    live.heal:SetPoint("RIGHT", -48, 0)
    live.healUnit = Font(live, FONT_WORD, 10, DIM)
    live.healUnit:SetPoint("BOTTOMLEFT", live.heal, "BOTTOMRIGHT", 4, 2)
    v.live = live

    -- Spirit & today
    local stats = CreateFrame("Frame", nil, parent)
    stats:SetHeight(38)
    local function Line(y)
        local l = Font(stats, FONT_WORD, 11, TEXT_C)
        l:SetPoint("TOPLEFT", 16, y)
        local r = Font(stats, FONT_WORD, 11, TEXT_C, "RIGHT")
        r:SetPoint("TOPRIGHT", 0, y)
        return l, r
    end
    v.l2, v.r2 = Line(-1)
    v.l4, v.r4 = Line(-20)
    v.stats = stats

    -- buff icons
    v.strip = CreateFrame("Frame", nil, parent)
    v.strip:SetHeight(24)
    v.icons = {}

    -- shortcuts
    if opts.shortcuts then
        v.footer = CreateFrame("Frame", nil, parent)
        v.footer:SetHeight(28)
        for i, s in ipairs(SHORTCUTS) do
            local b = Skin.IconButton(v.footer, s[1], 22, function() return TRM:L(s[2]) end, s[3])
            b:SetPoint("LEFT", 16 + (i - 1) * 28, 0)
        end
        local lock = Skin.IconButton(v.footer, "Interface\\Icons\\INV_Misc_Key_03", 22, function()
            return TRM.db.locked and TRM:L("locked") or TRM:L("unlocked")
        end, function() TRM:SetLocked(not TRM.db.locked) end)
        lock:SetPoint("RIGHT", -1, 0)
        v.lockBtn = lock
    end

    bodies[#bodies + 1] = v
    self:ApplyBodyTexts(v)
    self:BuildStrip()
    return v
end

-- Stop refreshing a body whose window is thrown away (the Companion rebuilt).
function TRM:DropRegenBody(v)
    for i = #bodies, 1, -1 do
        if bodies[i] == v then table.remove(bodies, i) end
    end
end

-- Words that don't change every refresh (set again when the language changes).
function TRM:ApplyBodyTexts(v)
    v.regen.restLabel:SetText(self:L("resting"))
    v.live.timeUnit:SetText(self:L("fightTime"))
    v.live.healUnit:SetText(self:L("healed"))
    for key, h in pairs(v.heads) do
        h.label:SetText(self:L("sec_" .. key))
    end
end

function TRM:ApplyHUDTexts()
    if hud then hud.langBtn.text:SetText((self.db.lang == "pt") and "PT" or "EN") end
    for _, v in ipairs(bodies) do self:ApplyBodyTexts(v) end
end

-------------------------------------------------------------------------------
-- Window
-------------------------------------------------------------------------------
-- Window handlers: a left-drag moves it unless pinned (the drop is saved by
-- the top-left corner); a right-click opens the "what shows" menu.
local function DragBegin(win)
    if TRM.db.locked == true then return end
    win:StartMoving()
end

local function DragEnd(win)
    win:StopMovingOrSizing()
    SavePosition()
end

local function MouseRelease(_, button)
    if button ~= "RightButton" then return end
    TRM:ShowSectionMenu()
end

-- (2.5.7) TRM:MemReport: the KB one window's build took.
local function NoteBuildCost(key, since)
    local book = TRM.memBuild or {}
    TRM.memBuild = book
    book[key] = math.max(0, collectgarbage("count") - since)
end

-- Old saves kept the window by another corner: once it has a rect, keep it
-- by the top-left one instead and anchor it again.
local function ResaveByTopLeft()
    SavePosition()
    TRM:ApplyLayout()
end

function TRM:InitHUD()
    local memStart = collectgarbage("count")
    local frame = Skin.Panel("TrollRegenCompanionHUD", UIParent, W, 300)
    hud = frame
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", DragBegin)
    frame:SetScript("OnDragStop", DragEnd)
    frame:SetScript("OnMouseUp", MouseRelease)
    frame:SetClampedToScreen(true)
    frame:SetFrameStrata("MEDIUM")
    TRM.hud = frame

    -- header: faint WoW Forever scenery, the round emblem, the name in Morpheus
    Skin.Art(hud, 96, 0.14)
    local logo = hud:CreateTexture(nil, "ARTWORK")
    logo:SetSize(24, 24)
    logo:SetPoint("TOPLEFT", PAD - 3, -4)
    logo:SetTexture(Skin.LOGO)
    hud.title = Font(hud, FONT_TITLE, 15, BEIGE)
    hud.title:SetPoint("LEFT", logo, "RIGHT", 5, 0)
    hud.title:SetText("Troll Regen")

    local close = Skin.CloseButton(hud, function() TRM:ToggleHUD() end)
    close:SetSize(18, 18)
    close:SetPoint("TOPRIGHT", -5, -6)
    local opts = Skin.IconButton(hud, "Interface\\Icons\\INV_Misc_Gear_01", 16, function() return TRM:L("options") end,
        function() if TRM.OpenOptions then TRM:OpenOptions() end end)
    opts:SetPoint("RIGHT", close, "LEFT", -6, 0)
    local book = Skin.IconButton(hud, "Interface\\Icons\\INV_Misc_Book_09", 16, function() return TRM:L("o_home") end,
        function() TRM:OpenBook() end)
    book:SetPoint("RIGHT", opts, "LEFT", -6, 0)
    local calc = Skin.IconButton(hud, "Interface\\Icons\\INV_Misc_Coin_17", 16, function() return TRM:L("o_calc") end,
        function() TRM:ToggleCalculator() end)
    calc:SetPoint("RIGHT", book, "LEFT", -6, 0)
    calc:SetShown(TRM.db.calcWindow ~= false)
    hud.calcBtn = calc
    local lang = Pill(hud, 24, function()   -- (1.9.5) icons 16 px, pill 24 wide; fits (title ~125 px + buttons ~125 px of 300)
        -- (1.8.6) one way for every language switch (also /trm lang, Options)
        TRM:SetLanguage()
    end)
    lang:SetPoint("RIGHT", calc, "LEFT", -7, 0)
    Tip(lang, function() return TRM:L("lang") end)
    hud.langBtn = lang
    local titleRule = Skin.Hairline(hud, Skin.LINE, 1)
    titleRule:SetPoint("TOPLEFT", 4, -31)
    titleRule:SetPoint("TOPRIGHT", -4, -31)
    -- a short parchment accent where the rule starts
    local accent = Skin.Hairline(hud, BEIGE, 0.7, "OVERLAY")
    accent:SetWidth(36)
    accent:SetPoint("TOPLEFT", 4, -31)

    hud.body = self:BuildRegenBody(hud, { width = W - PAD * 2 - 8, foldable = true, shortcuts = true })

    local db = self.db
    local otherCorner = (db.point or "TOPLEFT") ~= "TOPLEFT"
    self:ApplyHUDTexts()
    self:ApplyLayout()
    self:LayoutHUD()
    hud:SetShown(db.hudShown)
    -- first fill: buffs read, icons laid out, numbers written
    self:ScanBuffs(); self:BuildStrip(); self:RefreshHUD()
    NoteBuildCost("hud", memStart)
    if otherCorner and C_Timer then C_Timer.After(0, ResaveByTopLeft) end
end

-------------------------------------------------------------------------------
-- Buff icons
-------------------------------------------------------------------------------
local STRIP_ICON = 20       -- icon size
local STRIP_STEP = 25       -- icon + gap
local STRIP_LEFT = 16       -- indent under the row header

local function OpenBuffsTab() TRM:OpenBook("buffs") end
local function StripIconTip(b) TRM:BuffTooltip(b.cat, b) end

-- The i-th icon of a body's strip, made on first use.
local function StripIcon(v, i)
    local ic = v.icons[i]
    if not ic then
        ic = Skin.Icon(v.strip, STRIP_ICON)
        ic:SetScript("OnClick", OpenBuffsTab)
        ic:SetScript("OnEnter", StripIconTip)
        ic:SetScript("OnLeave", GameTooltip_Hide)
        v.icons[i] = ic
    end
    return ic
end

-- Optional categories come last in the list, so cutting the tail to what
-- fits the width drops them first.
local function BuildBodyStrip(self, v)
    local cats = self:VisibleCategories()
    local room = math.max(0, math.floor((v.width - STRIP_LEFT) / STRIP_STEP))
    local count = math.min(#cats, room)
    for i = 1, math.max(count, #v.icons) do
        if i > count then
            v.icons[i]:Hide()
        else
            local ic = StripIcon(v, i)
            ic.cat = cats[i]
            ic:ClearAllPoints()
            ic:SetPoint("LEFT", STRIP_LEFT + (i - 1) * STRIP_STEP, 0)
            ic:Show()
        end
    end
    v.numIcons = count
end

function TRM:BuildStrip()
    if not self.VisibleCategories then return end
    for _, v in ipairs(bodies) do BuildBodyStrip(self, v) end
    self:RefreshStrip()
end

-- Paints one strip icon lit (green edge) or greyed; returns whether the buff is on.
local function PaintStripIcon(ic, entry)
    local on = (entry and entry.have) and true or false
    local lead = entry and entry.auras and entry.auras[1]
    ic.tex:SetTexture((lead and lead.icon) or ic.cat.icon)
    ic.tex:SetDesaturated(not on)
    if on then
        ic:SetAlpha(1)
        ic.border:SetVertexColor(GREEN[1], GREEN[2], GREEN[3], 0.9)
    else
        ic:SetAlpha(0.45)
        ic.border:SetVertexColor(0.25, 0.25, 0.26, 1)
    end
    return on
end

function TRM:RefreshStrip()
    local state = self.buffState or {}
    for _, v in ipairs(bodies) do
        local have, total = 0, 0
        for i = 1, v.numIcons or 0 do
            local ic = v.icons[i]
            local on = PaintStripIcon(ic, state[ic.cat.key])
            -- optional and passive buffs are shown but not counted in "x of y"
            local weight = (ic.cat.optional or ic.cat.passive) and 0 or 1
            total = total + weight
            have = have + (on and weight or 0)
        end
        v.buffHave, v.buffTotal = have, total
    end
    local main = hud and hud.body
    if main then
        hud.buffHave, hud.buffTotal = main.buffHave, main.buffTotal
        hud.stripCount = string.format("%d/%d", hud.buffHave or 0, hud.buffTotal or 0)
    end
end

-- The buff list changed (scan, the Optional toggle): the strips and the Buffs tab follow.
function TRM:OnBuffsChanged()
    local tabRefresh = self.RefreshBuffsTab
    self:BuildStrip()
    if tabRefresh then tabRefresh(self) end
end

-------------------------------------------------------------------------------
-- Refresh
-------------------------------------------------------------------------------
local GRADE_WORD = { solo = "ready", tight = "almost", ["not"] = "notyet" }
local GRADE_COLOR = { solo = GREEN_INK, tight = AMBER, ["not"] = BLOOD }      -- read on the card
local GRADE_DOT = {
    solo = "Interface\\COMMON\\Indicator-Green",
    tight = "Interface\\COMMON\\Indicator-Yellow",
    ["not"] = "Interface\\COMMON\\Indicator-Red",
}

-- "Solo Withermaw: ALMOST - need +40 Spirit, +1.5% hit"
local function SoloLine(self)
    local D = self.Dungeon
    local name = D and D:TargetLine()
    if not name then
        return nil
    end
    local grade, measured = D.lastGrade, D.lastMeasured
    local parts = {}
    for _, n in ipairs(D.lastNeeds or {}) do
        if not n.info and n.value then
            if n.what == "spirit" then
                parts[#parts + 1] = string.format(self:L("nSpirit"), math.ceil(n.value))
            elseif n.what == "hit" then
                parts[#parts + 1] = string.format(self:L("nHit"), n.value)
            elseif n.what == "levels" then
                parts[#parts + 1] = string.format(self:L("nLevels"), n.value)
            end
        end
    end
    local c = GRADE_COLOR[grade] or INK
    local text = string.format(self:L("solo"), name) .. " |cff" .. Hex(c) .. self:L(GRADE_WORD[grade] or "notyet") .. "|r"
    if measured then
        text = text .. " |cff" .. Hex(INK_DIM) .. "(" .. self:L("measured") .. ")|r"
    end
    if #parts > 0 then
        text = text .. "  |cff" .. Hex(BLOOD) .. "- " .. string.format(self:L("need"), table.concat(parts, ", ")) .. "|r"
    end
    return text, grade, name
end

-- Hands the raw player health to a status bar. Wrapped: an odd value from
-- the client must never stop the refresh. Returns (health, max) as read.
local function FeedHealthBar(bar)
    local top = UnitHealthMax("player")
    pcall(bar.SetMinMaxValues, bar, 0, top)
    local cur = UnitHealth("player")
    pcall(bar.SetValue, bar, cur)
    return cur, top
end

-- Fill one body with the current numbers. Returns what the headers summarize.
function TRM:UpdateRegenBody(v, m)
    m = m or self:Current()
    local inCombat = self.pull ~= nil
    local regen = v.regen

    -- (1.9.3) the in-combat number is a model: "~" until your own ticks calibrate it
    local calibrated = false
    if self.RegenFactor then
        local _, nCal = self:RegenFactor()
        calibrated = (nCal or 0) >= 15
    end
    regen.fight:SetText((calibrated and "" or "~") .. string.format("%.1f", m.combatHPS))
    regen.fightSub:SetText(string.format(self:L("perMin"), TRM.FormatNumber(m.combatPerMin))
        .. (calibrated and (" - " .. self:L("calibrated")) or ""))
    if m.bloodrage then
        regen.fight:SetTextColor(BLOOD[1], BLOOD[2], BLOOD[3])
        regen.fightLabel:SetText(self:L("bloodrage"))
        regen.fightLabel:SetTextColor(BLOOD[1], BLOOD[2], BLOOD[3])
    else
        regen.fight:SetTextColor(INK[1], INK[2], INK[3])
        -- (1.9.3) fixed label; the fight timer only in combat, in a neutral colour
        local label = self:L("fighting")
        if self.pull then
            label = label .. "  |cff" .. Hex(INK) .. TRM.FormatTime(GetTime() - self.pull.start) .. "|r"   -- just the timer: the word ran past the column
        end
        regen.fightLabel:SetText(label)
        regen.fightLabel:SetTextColor(INK_DIM[1], INK_DIM[2], INK_DIM[3])
    end
    regen.rest:SetText(string.format("%.1f", m.oocHPS))
    regen.restSub:SetText(string.format(self:L("perMin"), TRM.FormatNumber(m.oocPerMin)))
    local rc = inCombat and INK_DIM or INK
    regen.rest:SetTextColor(rc[1], rc[2], rc[3])

    -- Health: the bar takes whatever the client gives; the text and
    -- time-to-full only when the numbers are usable.
    local rawHP, rawMax = FeedHealthBar(v.healthBar)
    local hpNow, hpTop = TRM.Health()
    if hpNow and hpTop then
        -- "in a fight" here = a pull is being recorded
        local perSec = inCombat and m.combatHPS or m.oocHPS
        local gap = hpTop - hpNow
        local tail = ""
        if gap > 0 and (perSec or 0) > 0 then
            tail = "  -  " .. string.format(self:L("fullIn"), TRM.FormatTime(gap / perSec))
        end
        v.healthBar.text:SetText(string.format("%d / %d", hpNow, hpTop) .. tail)
    elseif not pcall(v.healthBar.text.SetFormattedText, v.healthBar.text, "%d / %d", rawHP, rawMax) then
        v.healthBar.text:SetText("")
    end

    local soloText, grade = SoloLine(self)
    if soloText then
        v.solo.dot:SetTexture(GRADE_DOT[grade])
        v.solo.dot:SetAlpha(1)
        v.solo.text:SetText(soloText)
    else
        v.solo.dot:SetTexture("Interface\\COMMON\\Indicator-Gray")
        v.solo.dot:SetAlpha(0.6)
        v.solo.text:SetText("|cff" .. Hex(INK_DIM) .. self:L("soloNone") .. "|r")
    end

    -- this fight (current, or the last one dimmed between fights)
    local live = v.live
    local p = self.pull or self.lastPull
    local dur, healed = 0, 0
    if p then
        dur = self.pull and (GetTime() - p.start) or p.duration or 0
        healed = p.effective or 0
    end
    live.time:SetText(TRM.FormatTime(dur))
    live.heal:SetText(TRM.FormatNumber(healed))
    if self.pull then
        live.time:SetTextColor(1, 1, 1)
        live.heal:SetTextColor(GREEN[1], GREEN[2], GREEN[3])
    else
        live.time:SetTextColor(DIM[1], DIM[2], DIM[3])
        live.heal:SetTextColor(GREEN_DIM[1], GREEN_DIM[2], GREEN_DIM[3])
    end

    local spirit, _, pos = self:GetSpirit()
    v.l2:SetText(string.format("%s |cffffffff%d|r  |cff%s%s|r", self:L("spirit"), spirit, Hex(DIM),
        string.format(self:L("fromBuffs"), pos)))
    v.r2:SetText(string.format("|cff%sHP5|r |cffffffff%d|r", Hex(DIM), m.hp5))
    local s = self.session
    v.l4:SetText(self:L("today"))
    v.r4:SetText(string.format("|cffffffff%d|r %s  |cff%s/|r  %s  |cff%s/|r  |cff%s%s|r %s", s.pulls, self:L("fights"),
        Hex(Skin.LINE), TRM.FormatTime(s.time), Hex(Skin.LINE), Hex(GREEN), TRM.FormatNumber(s.effective), self:L("healed")))

    -- row headers: a summary while folded, a hint while open
    local heads = v.heads
    local open = function(k) return not v.foldable or self:SectionOpen(k) end
    local fightName = self.pull and self:L("now") or (p and string.format(self:L("lastFight"), p.name or "") or self:L("noFight"))
    heads.pull.summary:SetText(open("pull") and ("|cff" .. Hex(DIM) .. fightName .. "|r")
        or string.format("%s  |cff%s/|r  |cff%s%s|r %s", TRM.FormatTime(dur), Hex(Skin.LINE), Hex(GREEN), TRM.FormatNumber(healed), self:L("healed")))
    heads.stats.summary:SetText(open("stats") and ""
        or string.format("%s %d  |cff%s/|r  HP5 %d", self:L("spirit"), spirit, Hex(Skin.LINE), m.hp5))
    local have, total = v.buffHave or 0, v.buffTotal or 0
    local bc = have >= total and GREEN or (have == 0 and RED_LIT or AMBER_LIT)
    heads.buffs.summary:SetText(string.format(self:L("active"), "|cff" .. Hex(bc) .. have .. "|r", total))
    if heads.footer then heads.footer.summary:SetText("") end
end

-- Called 4 times a second (every second in light mode, out of combat).
function TRM:RefreshHUD()
    local hudOn = hud and hud:IsShown()
    local homeOn = self.homeBody and self.homeBody.parent:IsVisible()
    if not hudOn and not homeOn then
        return
    end
    self:ScanBuffs()
    local m = self:Current()
    if hudOn then self:UpdateRegenBody(hud.body, m) end
    if homeOn then self:UpdateRegenBody(self.homeBody, m) end
end

-- Two-column rows of the regen tooltip, by role: left colour, then right colour.
local PAIR_SHADE = {
    head = { 1, 1, 1, 1, 1, 1 },
    step = { 0.8, 0.8, 0.8, 1, 1, 1 },
    sum = { 1, 1, 1, 0.3, 1, 0.5 },
    faint = { 0.6, 0.6, 0.6, 0.6, 0.6, 0.6 },
}

local function TipPair(tip, role, left, right)
    local c = PAIR_SHADE[role]
    tip:AddDoubleLine(left, right, c[1], c[2], c[3], c[4], c[5], c[6])
end

-- The model's steps, top to bottom: Spirit, base tick, the Troll and combat
-- multipliers, tick length and HP5.
local function RegenSteps(self, tip, m, combat)
    TipPair(tip, "head", L2("Spirit", "Espírito"), m.spirit)
    TipPair(tip, "step", L2("Base tick (9.48 + Spirit x0.758)", "Tick base (9,48 + Espírito x0,758)"), string.format("%.1f", m.baseTick))
    if m.bloodrage then
        tip:AddLine(L2("Bloodrage is up: Spirit regen is off, only HP5 is ticking", "Bloodrage ativo: a regen de Espírito para, só o HP5 continua"), 1, 0.4, 0.3, true)
    end
    local db = self.db
    if self.isTroll then
        TipPair(tip, "step", string.format(L2("Troll bonus x%.2f", "Bônus de Troll x%.2f"), db.trollBonus), string.format("%.1f", m.oocTick))
    end
    if combat then
        local share = self.isTroll and db.combatFraction or 0
        TipPair(tip, "step", string.format(L2("In combat x%.2f", "Em combate x%.2f"), share),
            string.format(L2("%.1f / tick", "%.1f por tick"), m.combatTick))
    end
    TipPair(tip, "step", L2("Tick every", "Tick a cada"), TRM.Guide.Formula.tickSeconds .. L2(" sec", " s"))
    TipPair(tip, "step", L2("HP5 (gear + Troll's Blood)", "HP5 (equipamento + Troll's Blood)"), string.format("%d  (%.1f/s)", m.hp5, m.hp5PerSec))
end

-- What the rate comes to over a second, five seconds and a minute.
local RATE_SPANS = {
    { 1, "%.2f", "Per second", "Por segundo" },
    { 5, "%.0f", "Per 5 seconds", "A cada 5 segundos" },
    { 60, "%.0f", "Per minute", "Por minuto" },
}

local function RegenTotals(tip, hps)
    for _, span in ipairs(RATE_SPANS) do
        TipPair(tip, "sum", L2(span[3], span[4]), string.format(span[2], hps * span[1]))
    end
    local _, maxHP = TRM.Health()
    if maxHP and maxHP > 0 then
        TipPair(tip, "sum", L2("% max HP per minute", "% da vida máxima por minuto"), string.format("%.1f%%", hps * 60 / maxHP * 100))
    end
end

-- Calibration progress, and the below-60 warning.
local function RegenCaveats(self, tip)
    local factor, ticks = 1, 0
    if self.RegenFactor then factor, ticks = self:RegenFactor() end
    local done = ticks and ticks >= 15
    if done then
        tip:AddLine(string.format(L2("Calibrated at your level from %d resting ticks: formula x%.2f.", "Calibrada no seu nível com %d ticks de descanso: fórmula x%.2f."), ticks, factor), 0.4, 0.9, 0.5, true)
    else
        tip:AddLine(string.format(L2("Calibrating: %d of 15 resting ticks measured at your level (rest below full health, no food).", "Calibrando: %d de 15 ticks de descanso medidos no seu nível (descanse sem a vida cheia, sem comida)."), ticks or 0), 0.6, 0.6, 0.6, true)
    end
    if UnitLevel("player") >= 60 then return end
    tip:AddLine(L2("The formula is measured at level 60. Below 60 Spirit heals less per point " ..
        "(public guide data: about 0.55 early, rising to 0.8 at 60), so this reads high for now.",
        "A fórmula foi medida no nível 60. Abaixo do 60 o Espírito cura menos por ponto " ..
        "(dados de guia público: cerca de 0,55 no começo, subindo até 0,8 no 60), então por enquanto este valor fica alto."), 1, 0.6, 0.3, true)
end

function TRM:RegenTooltip(owner, combat)
    local tip = GameTooltip
    tip:SetOwner(owner, "ANCHOR_BOTTOMRIGHT")
    local title = combat and L2("In-combat regen (estimated)", "Regen em combate (estimativa)")
        or L2("Out-of-combat regen (estimated)", "Regen fora de combate (estimativa)")
    tip:AddLine(title, BEIGE[1], BEIGE[2], BEIGE[3])
    local m = self:Current()
    RegenSteps(self, tip, m, combat)
    tip:AddLine(" ")
    RegenTotals(tip, combat and m.combatHPS or m.oocHPS)
    local perSpirit = combat and m.hpsPerSpiritCombat or m.hpsPerSpiritOOC
    TipPair(tip, "faint", L2("+10 Spirit adds", "+10 de Espírito somam"), string.format("%.2f hp/s", perSpirit * 10))
    tip:AddLine(L2("Regen isn't in the combat log, so this is modeled from your Spirit.", "A regen não aparece no registro de combate, então ela é calculada pelo seu Espírito."), 0.5, 0.5, 0.5, true)
    RegenCaveats(self, tip)
    tip:Show()
end

-- A fight ended: the Companion's open page picks up the new numbers.
function TRM:OnPullEnd()
    local refreshBook = self.RefreshBook
    if not refreshBook then return end
    refreshBook(self)
end

-------------------------------------------------------------------------------
-- What shows: your choice (right-click menu), each row's fold, and the
-- in-combat fold (Options)
-------------------------------------------------------------------------------
-- (1.9.5) in combat only regen + health stay by default
local COMBAT_FOLD_DEFAULT = { "buffs", "footer", "pull", "stats", "solo" }

-- True when a saved fold table is still exactly the pre-1.9.5 default
-- (buffs + footer): the player never chose it.
local function IsPre195Default(saved)
    local count = 0
    for part, on in pairs(saved) do
        if not on or (part ~= "buffs" and part ~= "footer") then return false end
        count = count + 1
    end
    return count == 2
end

-- The per-character fold table, made (or moved to the 1.9.5 default, once) on first use.
local function CombatFoldTable(char)
    local saved = char.combatCollapse
    if saved == nil then
        saved = {}
        for _, part in ipairs(COMBAT_FOLD_DEFAULT) do saved[part] = true end
        char.combatCollapse = saved
        char.combatCollapse195 = true
        return saved
    end
    if not char.combatCollapse195 then
        char.combatCollapse195 = true
        if IsPre195Default(saved) then
            saved.pull, saved.stats, saved.solo = true, true, true
        end
    end
    return saved
end

function TRM:CombatCollapse(key)
    return CombatFoldTable(self.char)[key] and true or false
end

function TRM:SetCombatCollapse(key, on)
    local fold = CombatFoldTable(self.char)
    fold[key] = on and true or nil       -- off removes the key: the saved table never holds false
    self:LayoutHUD(true)
end

-- ignoreCombat: the player's own choice, as the menu's check boxes show it.
function TRM:SectionShown(key, ignoreCombat)
    local foldedForFight = not ignoreCombat and self.hudCollapsed and self:CombatCollapse(key)
    if foldedForFight then return false end
    local sections = self.char.sections
    local choice = sections and sections[key]
    if choice == nil then return true end
    return choice and true or false
end

function TRM:SectionOpen(key)
    local f = self.char.folded
    return not (f and f[key])
end

function TRM:ToggleSectionOpen(key)
    self.char.folded = self.char.folded or {}
    self.char.folded[key] = self:SectionOpen(key) or nil
    self:LayoutHUD(true)
    self:RefreshHUD()
end

-- The player's pick for one part (menu check box); no animation.
function TRM:SetSection(key, on)
    local picked = self.char.sections or {}
    self.char.sections = picked
    picked[key] = on and true or false
    self:LayoutHUD()
end

-- A preset writes all six parts at once.
function TRM:ApplyPreset(map)
    local picked = {}
    for _, part in ipairs(SECTIONS) do
        picked[part.key] = (map and map[part.key]) and true or false
    end
    self.char.sections = picked
    self:LayoutHUD()
end

-- Runtime only (never saved): the window folds for a fight.
function TRM:SetHUDFolded(on)
    local want = on and true or false
    local now = self.hudCollapsed and true or false
    if want ~= now then
        self.hudCollapsed = want
        self:LayoutHUD(true)
    end
end

-- Follow the game's own combat flag, so folding works with no pull recorded
-- too: entering combat folds, leaving it unfolds.
local FOLD_ON = { PLAYER_REGEN_DISABLED = true, PLAYER_REGEN_ENABLED = false }
local combatWatch = CreateFrame("Frame")
for event in pairs(FOLD_ON) do combatWatch:RegisterEvent(event) end
combatWatch:SetScript("OnEvent", function(_, event)
    if hud then TRM:Safe("fold in combat", TRM.SetHUDFolded, TRM, FOLD_ON[event]) end
end)

local function Place(parent, frame, y, h, left, right)
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", parent, "TOPLEFT", left or PAD, y)
    frame:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -(right or PAD), y)
    if h then frame:SetHeight(h) end
    frame:Show()
end

-- Lays a body out top-down from y; returns the bottom y. foldable bodies
-- honour the section choices and folds, others show everything open.
function TRM:LayoutRegenBody(v, y, pad, foldable)
    local parent = v.parent
    pad = pad or PAD
    local shown = function(k) return not foldable or self:SectionShown(k) end
    local card = v.card
    local cardTop = y
    local cy = -9
    if shown("regen") then
        Place(card, v.regen, cy, 62, 11, 11)
        cy = cy - 68
    else
        v.regen:Hide()
    end
    if shown("health") then
        Place(card, v.healthBar, cy, 15, 12, 12)
        cy = cy - 22
    else
        v.healthBar:Hide()
    end
    if shown("regen") or shown("health") then
        -- (1.9.5) the solo line folds in combat too (it has no section of its own)
        if foldable and self.hudCollapsed and self:CombatCollapse("solo") then
            v.solo:Hide()
            cy = cy - 3
        else
            Place(card, v.solo, cy, 18, 11, 11)
            cy = cy - 25
        end
        Place(parent, card, cardTop, -cy, pad - 2, pad - 2)
        y = y + cy - 8
    else
        v.solo:Hide()
        card:Hide()
    end
    local content = { pull = { v.live, 24 }, stats = { v.stats, 38 }, buffs = { v.strip, 24 }, footer = { v.footer, 28 } }
    for _, s in ipairs(SECTIONS) do
        local head = v.heads[s.key]
        if s.fold and head then
            local c, h = content[s.key][1], content[s.key][2]
            if shown(s.key) then
                Place(parent, head, y, 22, pad, pad)
                y = y - 23
                local open = not foldable or self:SectionOpen(s.key)
                head.toggle:SetOpen(open)
                if open then
                    Place(parent, c, y, h, pad, pad)
                    y = y - h - 3
                else
                    c:Hide()
                end
            else
                head:Hide()
                c:Hide()
            end
        end
    end
    return y
end

-- Size the window to `goal`: at once, or eased (cubic ease-out, about a fifth
-- of a second) when `ease` is set. Any ease in flight stops first. The
-- top-left anchor keeps the top edge still; only the bottom moves.
local EASE_TIME = 0.18

local function SizeWindow(goal, ease)
    hud:SetScript("OnUpdate", nil)
    local start = ease and hud:IsShown() and hud:GetHeight() or goal
    if math.abs(start - goal) <= 1 then
        hud:SetHeight(goal)
        return
    end
    local spent = 0
    hud:SetScript("OnUpdate", function(win, dt)
        spent = spent + (dt or 0)
        local t = spent / EASE_TIME
        if t >= 1 then
            win:SetScript("OnUpdate", nil)
            win:SetHeight(goal)
            return
        end
        local left = 1 - t
        win:SetHeight(start + (goal - start) * (1 - left * left * left))
    end)
end

function TRM:LayoutHUD(animate)
    if not hud then return end
    local bottom = self:LayoutRegenBody(hud.body, -40, PAD, true)
    SizeWindow(8 - bottom, animate)
end

-------------------------------------------------------------------------------
-- Right-click menu: which parts show, presets
-------------------------------------------------------------------------------
local menu
local MENU_ROW = 22          -- one check box row
local MENU_BUTTON = 24       -- one preset button row

-- The check boxes show the player's own pick (not the in-combat fold).
local function SyncMenuChecks(frame)
    for _, box in ipairs(frame.checks) do
        box:SetChecked(TRM:SectionShown(box.key, true))
    end
end

local function OnPartChecked(box)
    TRM:SetSection(box.key, box:GetChecked() and true or false)
end

-- The menu hides itself a moment after the mouse leaves, unless it came back.
local function OnMenuLeave(frame)
    C_Timer.After(0.6, function()
        if frame:IsShown() and not frame:IsMouseOver() then frame:Hide() end
    end)
end

local function BuildSectionMenu()
    local frame = Skin.Panel("TrollRegenCompanionSectionMenu", UIParent, 214, 80 + #SECTIONS * MENU_ROW + #PRESETS * MENU_BUTTON)
    frame:EnableMouse(true)
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    local heading = Font(frame, FONT_WORD, 12, BEIGE)
    heading:SetText(L2("Show in the window", "Mostrar na janela"))
    heading:SetPoint("TOPLEFT", 12, -10)

    -- a check box per part, then (a little lower) the presets, then the way to Options
    local y = -26
    frame.checks = {}
    for i, part in ipairs(SECTIONS) do
        local box = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
        box.key = part.key
        box:SetScript("OnClick", OnPartChecked)
        box:SetSize(MENU_ROW, MENU_ROW)
        box:SetPoint("TOPLEFT", 10, y)
        local caption = Font(frame, FONT_WORD, 10, TEXT_C)
        caption:SetText(TRM.Translate(part.label))
        caption:SetPoint("LEFT", box, "RIGHT", 2, 0)
        frame.checks[i] = box
        y = y - MENU_ROW
    end
    y = y - 8
    for _, preset in ipairs(PRESETS) do
        local pick = Skin.Button(frame, preset.name, 190, 20, function()
            TRM:ApplyPreset(PresetMap(preset))
            SyncMenuChecks(frame)
        end)
        pick:SetPoint("TOPLEFT", 12, y)
        y = y - MENU_BUTTON
    end
    local more = Skin.Button(frame, "More options...", 190, 20, function()
        frame:Hide()
        if TRM.OpenOptions then TRM:OpenOptions() end
    end, L2("Fold in combat, scale, opacity and the rest", "Recolher em combate, escala, opacidade e o resto"))
    more:SetPoint("TOPLEFT", 12, y - 4)

    frame:SetScript("OnLeave", OnMenuLeave)
    tinsert(UISpecialFrames, "TrollRegenCompanionSectionMenu")     -- Escape closes it
    return frame
end

-- Opens with its top-left corner just up-left of the mouse pointer.
function TRM:ShowSectionMenu()
    menu = menu or BuildSectionMenu()
    SyncMenuChecks(menu)
    local scale = UIParent:GetEffectiveScale()
    local cx, cy = GetCursorPosition()
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", cx / scale - 10, cy / scale + 10)
    menu:Show()
end

-- Rebuild the floating window in the current theme's colours (a theme
-- switch, no /reload). The old frames are hidden and let go.
function TRM:RebuildHUD()
    if hud then
        hud:SetScript("OnUpdate", nil)
        hud:Hide()
    end
    if menu then menu:Hide() end
    menu = nil
    wipe(bodies)
    self.homeBody = nil
    self:InitHUD()
end
