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
        perMin = "%s a minute", fullIn = "full in %s",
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
        perMin = "%s por minuto", fullIn = "cheio em %s",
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
    { key = "regen", label = "Regen (in / out of combat)" },
    { key = "health", label = "Health bar" },
    { key = "pull", label = "This fight", fold = true },
    { key = "stats", label = "Spirit & today", fold = true },
    { key = "buffs", label = "Buffs", fold = true },
    { key = "footer", label = "Shortcuts", fold = true },
}
TRM.HUD_SECTIONS = SECTIONS
local PRESETS = {
    { "Everything", { regen = true, health = true, pull = true, stats = true, buffs = true, footer = true } },
    { "Regen only", { regen = true } },
    { "Regen + health", { regen = true, health = true } },
    { "Regen + fight", { regen = true, health = true, pull = true } },
}

-------------------------------------------------------------------------------
-- Position (saved by the top-left corner, so folding keeps the top in place)
-------------------------------------------------------------------------------
local function SavePosition()
    local left, top = hud:GetLeft(), hud:GetTop()
    if not left or not top then
        return
    end
    TRM.db.point, TRM.db.relativePoint, TRM.db.x, TRM.db.y = "TOPLEFT", "BOTTOMLEFT", left, top
end

function TRM:ApplyLayout()
    if not hud then
        return
    end
    hud:SetScale(self.db.scale or 1)
    if hud.SetBackdropColor then
        local c = Skin.IRON
        hud:SetBackdropColor(c[1], c[2], c[3], math.max(0.6, self.db.alpha or 0.94))
    end
    hud:ClearAllPoints()
    if self.db.point then
        hud:SetPoint(self.db.point, UIParent, self.db.relativePoint, self.db.x, self.db.y)
    else
        hud:SetPoint("CENTER", UIParent, "CENTER", 0, 180)
    end
    if hud.body and hud.body.lockBtn then
        hud.body.lockBtn:SetActive(self.db.locked and true or false)
    end
end

function TRM:SetLocked(on)
    self.db.locked = on and true or false
    self:ApplyLayout()
    self:Print(on and L2("window locked.", "janela travada.") or L2("window unlocked.", "janela destravada."))
end

function TRM:ToggleHUD()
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
function TRM:InitHUD()
    local memStart = collectgarbage("count")      -- (2.5.7) TRM:MemReport: what building the window took
    hud = Skin.Panel("TrollRegenCompanionHUD", UIParent, W, 300)
    TRM.hud = hud
    hud:SetFrameStrata("MEDIUM")
    hud:SetClampedToScreen(true)
    hud:SetMovable(true)
    hud:EnableMouse(true)
    hud:RegisterForDrag("LeftButton")
    hud:SetScript("OnDragStart", function(self)
        if not TRM.db.locked then self:StartMoving() end
    end)
    hud:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SavePosition()
    end)
    hud:SetScript("OnMouseUp", function(_, button)
        if button == "RightButton" then TRM:ShowSectionMenu() end
    end)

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

    self:ApplyHUDTexts()
    self:ApplyLayout()
    self:LayoutHUD()
    hud:SetShown(self.db.hudShown)
    self:ScanBuffs()
    self:BuildStrip()
    self:RefreshHUD()
    TRM.memBuild = TRM.memBuild or {}
    TRM.memBuild.hud = math.max(0, collectgarbage("count") - memStart)
    if self.db.point and self.db.point ~= "TOPLEFT" and C_Timer then
        C_Timer.After(0, function()
            SavePosition()
            TRM:ApplyLayout()
        end)
    end
end

-------------------------------------------------------------------------------
-- Buff icons
-------------------------------------------------------------------------------
local function BuildBodyStrip(self, v)
    for _, ic in ipairs(v.icons) do ic:Hide() end
    local cats = self:VisibleCategories()
    local size = 20
    local fit = math.floor((v.width - 16) / (size + 5))
    while #cats > fit do
        table.remove(cats)      -- optional slots are last; keep what fits
    end
    for i, cat in ipairs(cats) do
        local ic = v.icons[i]
        if not ic then
            ic = Skin.Icon(v.strip, size)
            ic:SetScript("OnLeave", GameTooltip_Hide)
            ic:SetScript("OnClick", function() TRM:OpenBook("buffs") end)
            v.icons[i] = ic
        end
        ic.cat = cat
        ic:ClearAllPoints()
        ic:SetPoint("LEFT", 16 + (i - 1) * (size + 5), 0)
        ic:SetScript("OnEnter", function(b) TRM:BuffTooltip(b.cat, b) end)
        ic:Show()
    end
    v.numIcons = #cats
end

function TRM:BuildStrip()
    if not self.VisibleCategories then return end
    for _, v in ipairs(bodies) do BuildBodyStrip(self, v) end
    self:RefreshStrip()
end

function TRM:RefreshStrip()
    local state = self.buffState or {}
    for _, v in ipairs(bodies) do
        local have, total = 0, 0
        for i = 1, v.numIcons or 0 do
            local ic = v.icons[i]
            local s = state[ic.cat.key]
            local on = s and s.have
            local icon = (s and s.auras[1] and s.auras[1].icon) or ic.cat.icon
            ic.tex:SetTexture(icon)
            ic.tex:SetDesaturated(not on)
            ic.tex:SetAlpha(on and 1 or 0.45)
            if on then
                ic.border:SetVertexColor(GREEN[1], GREEN[2], GREEN[3], 0.9)
            else
                ic.border:SetVertexColor(0.25, 0.25, 0.26, 1)
            end
            if not ic.cat.optional and not ic.cat.passive then
                total = total + 1
                if on then have = have + 1 end
            end
        end
        v.buffHave, v.buffTotal = have, total
    end
    if hud and hud.body then
        hud.buffHave, hud.buffTotal = hud.body.buffHave, hud.body.buffTotal
        hud.stripCount = string.format("%d/%d", hud.buffHave or 0, hud.buffTotal or 0)
    end
end

function TRM:OnBuffsChanged()
    self:BuildStrip()
    if self.RefreshBuffsTab then
        self:RefreshBuffsTab()
    end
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

    -- Health. Status bars accept any health value the client gives; text and
    -- time-to-full only when the numbers are usable.
    local rawHP, rawMax = UnitHealth("player"), UnitHealthMax("player")
    pcall(v.healthBar.SetMinMaxValues, v.healthBar, 0, rawMax)
    pcall(v.healthBar.SetValue, v.healthBar, rawHP)
    local hp, maxHP = TRM.Health()
    local rate = inCombat and m.combatHPS or m.oocHPS
    if hp then
        local missing = maxHP - hp
        local ttf = ""
        if missing > 0 and rate > 0 then
            ttf = "  -  " .. string.format(self:L("fullIn"), TRM.FormatTime(missing / rate))
        end
        v.healthBar.text:SetText(string.format("%d / %d%s", hp, maxHP, ttf))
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

function TRM:RegenTooltip(owner, combat)
    local m = self:Current()
    local F = TRM.Guide.Formula
    GameTooltip:SetOwner(owner, "ANCHOR_BOTTOMRIGHT")
    GameTooltip:AddLine(combat and L2("In-combat regen (estimated)", "Regen em combate (estimativa)") or L2("Out-of-combat regen (estimated)", "Regen fora de combate (estimativa)"), BEIGE[1], BEIGE[2], BEIGE[3])
    GameTooltip:AddDoubleLine(L2("Spirit", "Espírito"), m.spirit, 1, 1, 1, 1, 1, 1)
    GameTooltip:AddDoubleLine(L2("Base tick (9.48 + Spirit x0.758)", "Tick base (9,48 + Espírito x0,758)"), string.format("%.1f", m.baseTick), 0.8, 0.8, 0.8, 1, 1, 1)
    if m.bloodrage then
        GameTooltip:AddLine(L2("Bloodrage is up: Spirit regen is off, only HP5 is ticking", "Bloodrage ativo: a regen de Espírito para, só o HP5 continua"), 1, 0.4, 0.3, true)
    end
    if self.isTroll then
        GameTooltip:AddDoubleLine(string.format(L2("Troll bonus x%.2f", "Bônus de Troll x%.2f"), self.db.trollBonus), string.format("%.1f", m.oocTick), 0.8, 0.8, 0.8, 1, 1, 1)
    end
    if combat then
        GameTooltip:AddDoubleLine(string.format(L2("In combat x%.2f", "Em combate x%.2f"), self.isTroll and self.db.combatFraction or 0), string.format(L2("%.1f / tick", "%.1f por tick"), m.combatTick), 0.8, 0.8, 0.8, 1, 1, 1)
    end
    GameTooltip:AddDoubleLine(L2("Tick every", "Tick a cada"), F.tickSeconds .. L2(" sec", " s"), 0.8, 0.8, 0.8, 1, 1, 1)
    GameTooltip:AddDoubleLine(L2("HP5 (gear + Troll's Blood)", "HP5 (equipamento + Troll's Blood)"), string.format("%d  (%.1f/s)", m.hp5, m.hp5PerSec), 0.8, 0.8, 0.8, 1, 1, 1)
    GameTooltip:AddLine(" ")
    local hps = combat and m.combatHPS or m.oocHPS
    GameTooltip:AddDoubleLine(L2("Per second", "Por segundo"), string.format("%.2f", hps), 1, 1, 1, 0.3, 1, 0.5)
    GameTooltip:AddDoubleLine(L2("Per 5 seconds", "A cada 5 segundos"), string.format("%.0f", hps * 5), 1, 1, 1, 0.3, 1, 0.5)
    GameTooltip:AddDoubleLine(L2("Per minute", "Por minuto"), string.format("%.0f", hps * 60), 1, 1, 1, 0.3, 1, 0.5)
    local _, maxHP = TRM.Health()
    if maxHP and maxHP > 0 then
        GameTooltip:AddDoubleLine(L2("% max HP per minute", "% da vida máxima por minuto"), string.format("%.1f%%", hps * 60 / maxHP * 100), 1, 1, 1, 0.3, 1, 0.5)
    end
    local per = combat and m.hpsPerSpiritCombat or m.hpsPerSpiritOOC
    GameTooltip:AddDoubleLine(L2("+10 Spirit adds", "+10 de Espírito somam"), string.format("%.2f hp/s", per * 10), 0.6, 0.6, 0.6, 0.6, 0.6, 0.6)
    GameTooltip:AddLine(L2("Regen isn't in the combat log, so this is modeled from your Spirit.", "A regen não aparece no registro de combate, então ela é calculada pelo seu Espírito."), 0.5, 0.5, 0.5, true)
    local factor, ticks = TRM.RegenFactor and TRM:RegenFactor() or 1, 0
    if TRM.RegenFactor then factor, ticks = TRM:RegenFactor() end
    if ticks and ticks >= 15 then
        GameTooltip:AddLine(string.format(L2("Calibrated at your level from %d resting ticks: formula x%.2f.", "Calibrada no seu nível com %d ticks de descanso: fórmula x%.2f."), ticks, factor), 0.4, 0.9, 0.5, true)
    else
        GameTooltip:AddLine(string.format(L2("Calibrating: %d of 15 resting ticks measured at your level (rest below full health, no food).", "Calibrando: %d de 15 ticks de descanso medidos no seu nível (descanse sem a vida cheia, sem comida)."), ticks or 0), 0.6, 0.6, 0.6, true)
    end
    if UnitLevel("player") < 60 then
        GameTooltip:AddLine(L2("The formula is measured at level 60. Below 60 Spirit heals less per point " ..
            "(KallTorak: about 0.55 early, rising to 0.8 at 60), so this reads high for now.",
            "A fórmula foi medida no nível 60. Abaixo do 60 o Espírito cura menos por ponto " ..
            "(KallTorak: cerca de 0,55 no começo, subindo até 0,8 no 60), então por enquanto este valor fica alto."), 1, 0.6, 0.3, true)
    end
    GameTooltip:Show()
end

function TRM:OnPullEnd()
    if self.RefreshBook then
        self:RefreshBook()
    end
end

-------------------------------------------------------------------------------
-- What shows: your choice (right-click menu), each row's fold, and the
-- in-combat fold (Options)
-------------------------------------------------------------------------------
function TRM:CombatCollapse(key)
    local c = self.char.combatCollapse
    if c == nil then
        -- (1.9.5) in combat only regen + health show by default
        c = { buffs = true, footer = true, pull = true, stats = true, solo = true }
        self.char.combatCollapse = c
        self.char.combatCollapse195 = true
    elseif not self.char.combatCollapse195 then
        -- (1.9.5) one-time: a saved table that is still exactly the old default was never chosen, so it gets the new default
        self.char.combatCollapse195 = true
        local n, only = 0, true
        for k, val in pairs(c) do
            n = n + 1
            if not (val and (k == "buffs" or k == "footer")) then only = false end
        end
        if only and n == 2 then
            c.pull, c.stats, c.solo = true, true, true
        end
    end
    return c[key] and true or false
end

function TRM:SetCombatCollapse(key, on)
    self:CombatCollapse(key)
    self.char.combatCollapse[key] = on and true or nil
    self:LayoutHUD(true)
end

function TRM:SectionShown(key, ignoreCombat)
    self.char.sections = self.char.sections or {}
    if not ignoreCombat and self.hudCollapsed and self:CombatCollapse(key) then
        return false
    end
    local v = self.char.sections[key]
    if v == nil then return true end
    return v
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

function TRM:SetSection(key, on)
    self.char.sections = self.char.sections or {}
    self.char.sections[key] = on and true or false
    self:LayoutHUD()
end

function TRM:ApplyPreset(map)
    self.char.sections = {}
    for _, s in ipairs(SECTIONS) do
        self.char.sections[s.key] = map[s.key] and true or false
    end
    self:LayoutHUD()
end

function TRM:SetHUDFolded(on)
    on = on and true or false
    if self.hudCollapsed == on then return end
    self.hudCollapsed = on
    self:LayoutHUD(true)
end

local foldFrame = CreateFrame("Frame")
foldFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
foldFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
foldFrame:SetScript("OnEvent", function(_, event)
    if not hud then return end
    TRM:Safe("fold in combat", TRM.SetHUDFolded, TRM, event == "PLAYER_REGEN_DISABLED")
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

local function AnimateHeight(target)
    local from = hud:GetHeight()
    if not hud:IsShown() or math.abs(from - target) < 1 then
        hud:SetScript("OnUpdate", nil)
        hud:SetHeight(target)
        return
    end
    local t = 0
    hud:SetScript("OnUpdate", function(self, elapsed)
        t = t + elapsed
        local p = math.min(1, t / 0.18)
        p = 1 - (1 - p) ^ 3
        self:SetHeight(from + (target - from) * p)
        if p >= 1 then
            self:SetScript("OnUpdate", nil)
        end
    end)
end

function TRM:LayoutHUD(animate)
    if not hud then return end
    local y = self:LayoutRegenBody(hud.body, -40, PAD, true)
    local height = -y + 8
    if animate then
        AnimateHeight(height)
    else
        hud:SetScript("OnUpdate", nil)
        hud:SetHeight(height)
    end
end

-------------------------------------------------------------------------------
-- Right-click menu: which parts show, presets
-------------------------------------------------------------------------------
local menu
function TRM:ShowSectionMenu()
    if not menu then
        menu = Skin.Panel("TrollRegenCompanionSectionMenu", UIParent, 214, 80 + #SECTIONS * 22 + #PRESETS * 24)
        menu:SetFrameStrata("DIALOG")
        menu:SetClampedToScreen(true)
        menu:EnableMouse(true)
        local t = Font(menu, FONT_WORD, 12, BEIGE)
        t:SetPoint("TOPLEFT", 12, -10)
        t:SetText(L2("Show in the window", "Mostrar na janela"))
        menu.checks = {}
        for i, s in ipairs(SECTIONS) do
            local cb = CreateFrame("CheckButton", nil, menu, "UICheckButtonTemplate")
            cb:SetSize(22, 22)
            cb:SetPoint("TOPLEFT", 10, -26 - (i - 1) * 22)
            local label = Font(menu, FONT_WORD, 10, TEXT_C)
            label:SetPoint("LEFT", cb, "RIGHT", 2, 0)
            label:SetText(TRM.Translate(s.label))
            cb.key = s.key
            cb:SetScript("OnClick", function(self) TRM:SetSection(self.key, self:GetChecked() and true or false) end)
            menu.checks[i] = cb
        end
        local py = -34 - #SECTIONS * 22
        for i, p in ipairs(PRESETS) do
            local b = Skin.Button(menu, p[1], 190, 20, function()
                TRM:ApplyPreset(p[2])
                for _, cb in ipairs(menu.checks) do cb:SetChecked(TRM:SectionShown(cb.key, true)) end
            end)
            b:SetPoint("TOPLEFT", 12, py - (i - 1) * 24)
        end
        local o = Skin.Button(menu, "More options...", 190, 20, function()
            menu:Hide()
            if TRM.OpenOptions then TRM:OpenOptions() end
        end, L2("Fold in combat, scale, opacity and the rest", "Recolher em combate, escala, opacidade e o resto"))
        o:SetPoint("TOPLEFT", 12, py - #PRESETS * 24 - 4)
        tinsert(UISpecialFrames, "TrollRegenCompanionSectionMenu")
        menu:SetScript("OnLeave", function()
            C_Timer.After(0.6, function()
                if menu:IsShown() and not menu:IsMouseOver() then menu:Hide() end
            end)
        end)
    end
    for _, cb in ipairs(menu.checks) do cb:SetChecked(TRM:SectionShown(cb.key, true)) end
    local x, y = GetCursorPosition()
    local s = UIParent:GetEffectiveScale()
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / s - 10, y / s + 10)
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
