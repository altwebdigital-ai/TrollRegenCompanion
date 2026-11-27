-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...

-- Options -> AddOns -> Troll Regen Companion. Pages: General, Gear list, Weapons
-- and armor, Stat weights, Auction house, Display. Each page reads its values
-- when shown, so the slash commands and the windows stay in step with it.

local Options = {}
TRM.Options = Options
local pages = {}
local ORDER = { "general", "appearance", "gearlist", "weapons", "weights", "specweights", "ah", "display" }
local category

local function Changed()
    TRM.gearIndex = nil
    if TRM.RefreshBook then TRM:RefreshBook() end
end

local function Fmt(v)
    v = tonumber(v) or 0
    if v == math.floor(v) then return tostring(v) end
    return string.format("%.2f", v)
end

local function ReloadPage(p)
    for _, c in ipairs(p.controls) do c:Load() end
end

local function NewPage(key, name, desc, isChild)
    local p = CreateFrame("Frame")
    p.name = name
    p.parent = isChild and "Troll Regen Companion" or nil
    p.controls = {}
    local logo = p:CreateTexture(nil, "ARTWORK")
    logo:SetSize(30, 30)
    logo:SetPoint("TOPLEFT", 14, -12)
    logo:SetTexture("Interface\\AddOns\\TrollRegenCompanion\\Art\\Logo")
    local title = p:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("LEFT", logo, "RIGHT", 8, 0)
    title:SetText(isChild and ("Troll Regen Companion  |cff888888>|r  " .. name) or name)
    local sub = p:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", logo, "BOTTOMLEFT", 2, -8)
    sub:SetPoint("RIGHT", p, "RIGHT", -16, 0)
    sub:SetJustifyH("LEFT")
    sub:SetText(desc .. "  |cff888888Hover a setting to see what it does.|r")
    p.y = -70
    p:SetScript("OnShow", ReloadPage)
    pages[key] = p
    return p
end

local function Header(p, text)
    p.y = p.y - 6
    local fs = p:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    fs:SetPoint("TOPLEFT", 16, p.y)
    fs:SetText(text)
    p.y = p.y - 20
    return fs
end

local function Note(p, text)
    local fs = p:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    fs:SetPoint("TOPLEFT", 22, p.y)
    fs:SetPoint("RIGHT", p, "RIGHT", -16, 0)
    fs:SetJustifyH("LEFT")
    fs:SetText(text)
    p.y = p.y - 16
    return fs
end

local function Tip(frame, tip)
    if not tip then return end
    frame:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(tip, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    frame:HookScript("OnLeave", GameTooltip_Hide)
end

-- Checkbox. Placed on its own line unless x and y are given.
local function Check(p, label, tip, get, set, x, y, enabled)
    local cb = CreateFrame("CheckButton", nil, p, "UICheckButtonTemplate")
    cb:SetSize(24, 24)
    cb:SetPoint("TOPLEFT", x or 16, y or p.y)
    local fs = cb:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    fs:SetPoint("LEFT", cb, "RIGHT", 4, 0)
    fs:SetText(label)
    cb.labelText = fs
    cb:SetScript("OnClick", function(self)
        set(self:GetChecked() and true or false)
        Changed()
        ReloadPage(p)
    end)
    Tip(cb, tip)
    function cb:Load()
        self:SetChecked(get() and true or false)
        local on = not enabled or enabled()
        self:SetEnabled(on)
        self.labelText:SetTextColor(on and 1 or 0.5, on and 1 or 0.5, on and 1 or 0.5)
    end
    p.controls[#p.controls + 1] = cb
    if not y then p.y = p.y - 26 end
    return cb
end

-- Number box with a label. Enter (or clicking away) saves it.
local function Number(p, label, tip, get, set, x, y, labelW)
    x = x or 20
    local top = y or p.y
    local fs = p:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    fs:SetPoint("TOPLEFT", x, top - 5)
    fs:SetText(label)
    local box = CreateFrame("EditBox", nil, p, "InputBoxTemplate")
    box:SetSize(62, 20)
    box:SetPoint("TOPLEFT", x + (labelW or 190), top - 1)
    box:SetAutoFocus(false)
    local function save(self)
        local v = tonumber(self:GetText())
        if v and v ~= tonumber(get()) then
            set(v)
            Changed()
        end
        self:SetText(Fmt(get()))
    end
    box:SetScript("OnEnterPressed", function(self)
        save(self)
        self:ClearFocus()
    end)
    box:SetScript("OnEditFocusLost", save)
    box:SetScript("OnEscapePressed", function(self)
        self:SetText(Fmt(get()))
        self:ClearFocus()
    end)
    Tip(box, tip)
    function box:Load()
        if not self:HasFocus() then self:SetText(Fmt(get())) end
    end
    p.controls[#p.controls + 1] = box
    if not y then p.y = p.y - 28 end
    return box
end

local function Button(p, label, w, onClick, tip, x, y)
    local b = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
    b:SetSize(w, 22)
    b:SetPoint("TOPLEFT", x or 16, y or p.y)
    b:SetText(label)
    b:SetScript("OnClick", function()
        onClick()
        Changed()
        ReloadPage(p)
    end)
    Tip(b, tip)
    if not y then p.y = p.y - 30 end
    return b
end

-- Lays checkboxes out in columns.
local function Grid(p, defs, cols, colW, make)
    local top = p.y
    for i, d in ipairs(defs) do
        local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
        make(d, 16 + col * colW, top - row * 26)
    end
    p.y = top - math.ceil(#defs / cols) * 26
end

local function Clamp(v, lo, hi)
    return math.max(lo, math.min(hi, v))
end

local function Gear()
    return TRM:GearSettings()
end

-------------------------------------------------------------------------------
-- Pages
-------------------------------------------------------------------------------
local function BuildGeneral()
    local p = NewPage("general", "Troll Regen Companion", "Your companion for Spirit-stacking Troll warriors on WoW Forever.")
    Button(p, "Open the Troll Regen Companion window", 240, function()
        if SettingsPanel and SettingsPanel:IsShown() then pcall(HideUIPanel, SettingsPanel) end
        TRM:OpenBook("gear")
    end)

    Header(p, "Regen window")
    Check(p, "Show the regen window", "The floating window with in-combat and out-of-combat regen. Also: /trm",
        function() return TRM.db.hudShown end,
        function(v)
            TRM.db.hudShown = v
            if TRM.hud then TRM.hud:SetShown(v) end
        end)
    Check(p, "Lock its position", "Stops the window from being dragged.",
        function() return TRM.db.locked end,
        function(v)
            TRM.db.locked = v
            TRM:ApplyLayout()
        end)
    Number(p, "Scale (0.5 - 2)", "Size of the regen window.",
        function() return TRM.db.scale or 1 end,
        function(v)
            TRM.db.scale = Clamp(v, 0.5, 2)
            TRM:ApplyLayout()
        end)
    Number(p, "Background opacity (0.2 - 1)", "How see-through the window background is.",
        function() return TRM.db.alpha or 0.85 end,
        function(v)
            TRM.db.alpha = Clamp(v, 0.2, 1)
            TRM:ApplyLayout()
        end)

    Header(p, "Fold away in combat")
    Note(p, "These parts of the regen window fold up (like an accordion) while you fight, and come back when combat ends.")
    Grid(p, TRM.HUD_SECTIONS or {}, 3, 210, function(s, x, y)
        Check(p, s.label, "Hidden while you're in combat; back when combat ends.",
            function() return TRM:CombatCollapse(s.key) end,
            function(v) TRM:SetCombatCollapse(s.key, v) end, x, y)
    end)

    Header(p, "Buffs, pulls and the regen formula")
    Check(p, "Show optional buff categories", "Extra buff slots in the Buffs tab and the buff icons. Also: /trm optional",
        function() return TRM.db.showOptional end,
        function(v)
            TRM.db.showOptional = v
            TRM:MarkBuffsDirty()
        end)
    Number(p, "Shortest pull saved (seconds)", "Fights shorter than this aren't saved in the pull log.",
        function() return TRM.db.minPullSeconds or 3 end,
        function(v) TRM.db.minPullSeconds = Clamp(v, 0, 120) end)
    Number(p, "Troll regen bonus", "Regeneration racial multiplier on Spirit regen (guide value 1.2).",
        function() return TRM.db.trollBonus end,
        function(v) TRM.db.trollBonus = Clamp(v, 0, 5) end)
    Number(p, "In-combat fraction", "Share of Spirit regen that keeps going in combat (guide value 0.2).",
        function() return TRM.db.combatFraction end,
        function(v) TRM.db.combatFraction = Clamp(v, 0, 1) end)
end

local function BuildGearList()
    local p = NewPage("gearlist", "Gear list", "How the Spirit Gear and BiS Set tabs choose items.", true)
    Check(p, "Estimate the level of quest rewards",
        "Rewards with no required level are listed about 6 levels under their item level (close to the quest's level), " ..
        "so a reward like Amberglow Talisman (item level 44) shows at ~38. Off: they list at their item level.",
        function() return TRM.db.estimateQuestLevel ~= false end,
        function(v) TRM.db.estimateQuestLevel = v end)
    Check(p, "Spirit suffix hints (Whale / Boar)",
        "Shows which random suffixes carry Spirit, and how much for each slot at your level, in the gear tab and the BiS slot tooltips.",
        function() return TRM.db.showSuffixHints ~= false end,
        function(v) TRM.db.showSuffixHints = v end)
    Check(p, "Include HP5 gear", "1 HP5 counts like 2 Spirit in the score.",
        function() return Gear().hp5 end, function(v) Gear().hp5 = v end)
    Check(p, "Hide items above my level", "The gear list only shows what you can wear now.",
        function() return Gear().hideAbove end, function(v) Gear().hideAbove = v end)
    Check(p, "Show raid loot", "Molten Core, Onyxia, Zul'Gurub, Blackwing Lair, AQ, Naxxramas and world bosses.",
        function() return Gear().raids end, function(v) Gear().raids = v or nil end)
    Check(p, "Show items I hid", "Items you right-clicked away in the gear list.",
        function() return Gear().showHidden end, function(v) Gear().showHidden = v end)
    p.y = p.y - 6
    Button(p, "Rescan the game's item data", 220, function()
        TRM.Scanner:Start(true)
        TRM:Print("rebuilding the Spirit gear database in the background (pauses in combat).")
    end, "Rebuilds the Spirit / HP5 gear database from scratch. Also: /trm rescan")
end

local function BuildWeapons()
    local p = NewPage("weapons", "Weapons and armor",
        "What the gear lists and the auction scan may suggest. Saved per character. Changes nothing in the game.", true)
    Header(p, "Weapons")
    Grid(p, TRM.TYPE_DEFS.weapons, 3, 210, function(d, x, y)
        Check(p, d.label, nil,
            function() return TRM:TypeEnabled(d) end,
            function(v) TRM:SetTypeEnabled(d.key, v) end, x, y)
    end)
    Header(p, "Armor")
    Grid(p, TRM.TYPE_DEFS.armor, 3, 210, function(d, x, y)
        Check(p, d.label, d.key == "cloth" and "Cloaks always count, whatever this says." or nil,
            function() return TRM:TypeEnabled(d) end,
            function(v) TRM:SetTypeEnabled(d.key, v) end, x, y)
    end)
    p.y = p.y - 4
    Check(p, "Leather only up to level " .. TRM.LEATHER_MAX_LEVEL, "Past that, mail and plate win.",
        function() return Gear().capLeather end, function(v) Gear().capLeather = v end)
    Check(p, "Mail only up to level " .. TRM.MAIL_MAX_LEVEL, "Warriors are in plate by then.",
        function() return Gear().capMail end, function(v) Gear().capMail = v end)
    p.y = p.y - 6
    Button(p, "Automatic", 120, function()
        local g = Gear()
        g.allow = {}
        g.capLeather, g.capMail = true, true
    end, "Back to the defaults: every warrior weapon, no cloth, leather until 40, mail until 50.")
end

local WEIGHT_ROWS = {
    { "spi", "Spirit" }, { "hp5", "HP5" }, { "sta", "Stamina" }, { "str", "Strength" },
    { "agi", "Agility" }, { "armor", "Armor" },
    { "hit", "Hit rating" }, { "crit", "Crit rating" }, { "def", "Defense" },
    { "hitPct", "% Hit" }, { "critPct", "% Crit" }, { "dps", "Weapon DPS" },
}

local function BuildWeights()
    local p = NewPage("weights", "Stat weights",
        "Gear score = each stat x its weight. 1 HP5 is worth about 2 Spirit of in-combat regen.", true)
    Note(p, "Type a value and press Enter. Also: /trm weight <stat> <value>")
    p.y = p.y - 6
    local top = p.y
    for i, row in ipairs(WEIGHT_ROWS) do
        local col, line = (i - 1) % 2, math.floor((i - 1) / 2)
        Number(p, row[2], nil,
            function() return TRM:Weights()[row[1]] end,
            function(v)
                TRM.db.weights = TRM.db.weights or {}
                TRM.db.weights[row[1]] = v
                TRM:InvalidateScores()
            end, 20 + col * 300, top - line * 28, 120)
    end
    p.y = top - math.ceil(#WEIGHT_ROWS / 2) * 28 - 8
    Button(p, "Reset values", 120, function()
        TRM.db.weights = {}
        TRM:InvalidateScores()
    end, "Back to the built-in weights. Also: /trm weight reset")
end

-- Fury and Protection weights: what the item tooltips' Fury / Protection
-- lines are based on. Regen uses the Stat weights page above.
local function BuildSpecWeights()
    local p = NewPage("specweights", "Fury & Prot weights",
        "Item tooltips compare items for Fury and Protection with these weights. Spirit and HP5 lead both: they follow your Regen weights (Stat weights page) unless you set them here.", true)
    Note(p, "Type a value and press Enter. 0 = the stat doesn't count. Also: /trm specweight fury str 1.2")
    p.y = p.y - 6
    local C = TRM.SpecCompare
    local top = p.y
    for col, key in ipairs({ "fury", "prot" }) do
        local x = 20 + (col - 1) * 300
        local h = p:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        h:SetPoint("TOPLEFT", x, top)
        h:SetText(key == "fury" and "Fury" or "Protection")
        for i, row in ipairs(C.STATS) do
            Number(p, row[2], nil,
                function() return C:Weights(key)[row[1]] end,
                function(v) C:SetWeight(key, row[1], v) end,
                x, top - 20 - (i - 1) * 26, 120)
        end
        Button(p, "Reset " .. (key == "fury" and "Fury" or "Protection"), 140, function() C:ResetWeights(key) end,
            "Back to the built-in weights for this way to play.", x, top - 26 - #C.STATS * 26)
    end
    p.y = top - 60 - #C.STATS * 26
end

local function BuildAH()
    local p = NewPage("ah", "Auction house", "Where the auction data comes from and what the Auction House tab lists.", true)
    Check(p, "Use scans made by other addons",
        "When Auctionator or another addon runs a full scan, read it too, so one scan feeds every addon.",
        function() return TRM.db.ahUseOther ~= false end,
        function(v) TRM.db.ahUseOther = v end)
    local label = p:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    label:SetPoint("TOPLEFT", 44, p.y - 5)
    label:SetText("Full scans are run by:")
    Check(p, "Auctionator", "Scan through Auctionator (only when it's installed). Falls back to a direct scan.",
        function() return TRM.db.ahScanner == "auctionator" end,
        function(v) TRM.db.ahScanner = v and "auctionator" or "self" end,
        220, p.y, function() return TRM.AH:AuctionatorInstalled() end)
    Check(p, "Troll Regen Companion", "Scan directly.",
        function() return TRM.db.ahScanner ~= "auctionator" end,
        function(v) TRM.db.ahScanner = v and "self" or "auctionator" end, 360, p.y)
    p.y = p.y - 30
    Check(p, "Spirit Scan button on the auction house window", "Opens this addon's Auction House tab.",
        function() return TRM.db.ahButton ~= false end,
        function(v)
            TRM.db.ahButton = v
            local b = _G.TrollRegenCompanionAHButton
            if b then b:SetShown(v) end
        end)
    Check(p, "Include items up to 5 levels above me", "Lists upgrades you can buy now and wear soon.",
        function() return TRM.db.ahAhead end,
        function(v) TRM.db.ahAhead = v end)
    Number(p, "Max price (gold, 0 = any)", "Leave out anything dearer than this.",
        function() return TRM.db.ahMaxPrice or 0 end,
        function(v) TRM.db.ahMaxPrice = math.max(0, math.floor(v)) end)
    Number(p, "Deal: % under its usual price", "An item this far under the median of its earlier scans is marked as a deal.",
        function() return TRM.db.ahDealPct or 40 end,
        function(v) TRM.db.ahDealPct = Clamp(math.floor(v), 5, 95) end)
    Note(p, "The usual price builds up from your scans: an item needs two earlier scans before it can be called a deal.")
end

local function BuildDisplay()
    local p = NewPage("display", "Display", "Where Troll Regen Companion shows its numbers.", true)
    Check(p, "Item tooltips: regen value and upgrade",
        "Spirit and HP5 as in-combat hp/s, and the gear score gained over what you wear in that slot.",
        function() return TRM.db.tipUpgrade ~= false end,
        function(v) TRM.db.tipUpgrade = v end)
    Check(p, "Item tooltips: lowest auction house price", "From your last auction scan, with how far under its usual price it is.",
        function() return TRM.db.tipPrice ~= false end,
        function(v) TRM.db.tipPrice = v end)
    Check(p, "Item tooltips: Regen / Fury / Protection vs what you wear",
        "How much the item gains or loses over your item in that slot, for each way to play, and a warning when the armor is lighter than you can wear.",
        function() return TRM.db.tipSpecs ~= false end,
        function(v) TRM.db.tipSpecs = v end)
    Check(p, "Item tooltips: worth it? (Spirit vs armor vs set bonuses, in hp/s)",
        "Every gain and loss in health per second: Spirit as regen, armor and Defense as the damage you no longer take (measured in your fights), set bonuses and procs included.",
        function() return TRM.db.tipSmart ~= false end,
        function(v) TRM.db.tipSmart = v end)
    Check(p, "Calculator window (Worth swapping?)", "The small window you drag two items into to see if you gain or lose health per second. Off: it doesn't open and its button leaves the regen window.",
        function() return TRM.db.calcWindow ~= false end,
        function(v)
            TRM.db.calcWindow = v
            if TRM.hud and TRM.hud.calcBtn then TRM.hud.calcBtn:SetShown(v) end
        end)
    Check(p, "Item tooltips: quest that rewards it", "Which quest gives the item, who starts it and where (map coordinates). Needs Questie.",
        function() return TRM.db.tipQuest ~= false end,
        function(v) TRM.db.tipQuest = v end)
    Check(p, "Wishlist alerts", "A message at the top of the screen when a wishlist item drops, is up for a roll, goes to someone in your group, is on the auction house after a scan, or reaches your bags.",
        function() return TRM.db.wishAlert ~= false end,
        function(v) TRM.db.wishAlert = v end)
    Check(p, "Wishlist alerts: sound", "Play a sound with the wishlist alert.",
        function() return TRM.db.wishSound ~= false end,
        function(v) TRM.db.wishSound = v end)
    Check(p, "Chat alert for new upgrades in your bags", "One line in chat when you loot or buy a Spirit / HP5 upgrade.",
        function() return TRM.db.chatAlert ~= false end,
        function(v) TRM.db.chatAlert = v end)
    Check(p, "Minimap icon", "Left-click: regen window. Right-click: the Companion. Also: /trm minimap",
        function() return not TRM.db.minimapHidden end,
        function(v) TRM:SetMinimapShown(v) end)
end

-------------------------------------------------------------------------------
-- Appearance: colour themes. Only colours change; every window keeps its
-- layout. A theme is applied as the add-on loads, so picking one reloads
-- the interface (a few seconds).
-------------------------------------------------------------------------------
local function ThemeCard(p, key, x, y, onPick)
    local Skin = TRM.Skin
    local t = Skin.THEMES[key]
    local pt = TRM.db and TRM.db.lang == "pt"
    local b = CreateFrame("Button", nil, p, Skin.TEMPLATE)
    b:SetSize(196, 128)
    b:SetPoint("TOPLEFT", x, y)
    if b.SetBackdrop then
        Skin.Rounded(b, 8)
        b:SetBackdropColor(t.IRON[1], t.IRON[2], t.IRON[3], 1)
        b:SetBackdropBorderColor(t.EDGE[1], t.EDGE[2], t.EDGE[3], 1)
    end
    -- a miniature of the window: sidebar strip, the selected tab, the card
    local side = b:CreateTexture(nil, "ARTWORK")
    side:SetTexture(Skin.FLAT)
    side:SetVertexColor(t.IRON_2[1], t.IRON_2[2], t.IRON_2[3], 1)
    side:SetPoint("TOPLEFT", 8, -8)
    side:SetSize(44, 64)
    local tab = b:CreateTexture(nil, "OVERLAY")
    tab:SetTexture(Skin.FLAT)
    tab:SetVertexColor(t.BEIGE_DEEP[1], t.BEIGE_DEEP[2], t.BEIGE_DEEP[3], 1)
    tab:SetPoint("TOPLEFT", side, "TOPLEFT", 3, -18)
    tab:SetSize(38, 10)
    local card = b:CreateTexture(nil, "ARTWORK")
    card:SetTexture(Skin.FLAT)
    card:SetVertexColor(t.BEIGE_DEEP[1], t.BEIGE_DEEP[2], t.BEIGE_DEEP[3], 1)
    card:SetPoint("TOPLEFT", side, "TOPRIGHT", 8, 0)
    card:SetPoint("RIGHT", b, "RIGHT", -8, 0)
    card:SetHeight(30)
    local num = b:CreateFontString(nil, "OVERLAY")
    num:SetFont("Fonts\\SKURRI.TTF", 18, "")
    num:SetPoint("LEFT", card, "LEFT", 6, 0)
    num:SetText("13.5")
    num:SetTextColor(t.INK[1], t.INK[2], t.INK[3])
    num:SetShadowOffset(0, 0)
    local line = b:CreateTexture(nil, "ARTWORK")
    line:SetTexture(Skin.FLAT)
    line:SetVertexColor(t.LINE[1], t.LINE[2], t.LINE[3], 1)
    line:SetPoint("TOPLEFT", card, "BOTTOMLEFT", 0, -10)
    line:SetPoint("RIGHT", card, "RIGHT", 0, 0)
    line:SetHeight(1)
    local acc = b:CreateTexture(nil, "OVERLAY")
    acc:SetTexture(Skin.FLAT)
    acc:SetVertexColor(t.BEIGE[1], t.BEIGE[2], t.BEIGE[3], 1)
    acc:SetPoint("TOPLEFT", line, "TOPLEFT", 0, 0)
    acc:SetSize(26, 1)
    local row = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row:SetPoint("TOPLEFT", line, "BOTTOMLEFT", 0, -5)
    row:SetText("Spirit 126")
    row:SetTextColor(t.TEXT[1], t.TEXT[2], t.TEXT[3])
    local name = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    name:SetPoint("BOTTOMLEFT", 10, 26)
    name:SetText(pt and t.pt or t.name)
    name:SetTextColor(t.GOLD[1], t.GOLD[2], t.GOLD[3])
    local desc = b:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    desc:SetPoint("BOTTOMLEFT", 10, 11)
    desc:SetPoint("RIGHT", b, "RIGHT", -8, 0)
    desc:SetJustifyH("LEFT")
    desc:SetWordWrap(false)
    desc:SetText(pt and t.descPt or t.desc)
    desc:SetTextColor(t.BEIGE_DIM[1], t.BEIGE_DIM[2], t.BEIGE_DIM[3])
    -- picked: a bright outline drawn around the card
    b.ring = CreateFrame("Frame", nil, b, Skin.TEMPLATE)
    b.ring:SetPoint("TOPLEFT", -3, 3)
    b.ring:SetPoint("BOTTOMRIGHT", 3, -3)
    if b.ring.SetBackdrop then
        b.ring:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14 })
        b.ring:SetBackdropBorderColor(t.BEIGE[1], t.BEIGE[2], t.BEIGE[3], 1)
    end
    b.ring:Hide()
    b.key = key
    b:SetScript("OnClick", function() onPick(key) end)
    b:SetScript("OnEnter", function(self) if not self.ring:IsShown() then self:SetAlpha(0.85) end end)
    b:SetScript("OnLeave", function(self) self:SetAlpha(1) end)
    return b
end

local function BuildAppearance()
    local pt = TRM.db and TRM.db.lang == "pt"
    local p = NewPage("appearance", pt and "Aparencia" or "Appearance",
        pt and "Cores do addon. So as cores mudam: o layout fica igual em todas as janelas."
        or "The add-on's colours. Only colours change: every window keeps its layout.", true)
    Header(p, pt and "Tema" or "Theme")
    local Skin = TRM.Skin
    local cards = {}
    local status
    -- a click applies the theme at once: both windows are rebuilt in the
    -- new colours, no /reload
    local function Paint()
        local current = Skin.theme or "iron"
        for _, c in ipairs(cards) do c.ring:SetShown(c.key == current) end
        local t = Skin.THEMES[current]
        status:SetText((pt and "Tema atual: " or "Current theme: ") .. (pt and t.pt or t.name)
            .. (pt and "   |cff888888(tambem na aba Inicio do Companion)|r" or "   |cff888888(also on the Companion's Home tab)|r"))
    end
    local function Pick(key)
        TRM:SetTheme(key)
        Paint()
    end
    for i, key in ipairs(Skin.THEME_ORDER) do
        local col, rowN = (i - 1) % 3, math.floor((i - 1) / 3)
        cards[i] = ThemeCard(p, key, 18 + col * 210, p.y - rowN * 142, Pick)
    end
    p.y = p.y - 2 * 142 - 8
    status = p:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    status:SetPoint("TOPLEFT", 18, p.y)
    status:SetPoint("RIGHT", p, "RIGHT", -16, 0)
    status:SetJustifyH("LEFT")
    p.controls[#p.controls + 1] = { Load = Paint }
    Paint()
    p.y = p.y - 26
    Header(p, pt and "Fonte" or "Font")
    Check(p, pt and "Usar a fonte do jogo" or "Use the game's font",
        pt and "Desligado: titulos em Cinzel e texto em Alegreya Sans, as fontes do addon. As fontes novas so carregam depois de fechar e abrir o jogo."
        or "Off: titles in Cinzel and text in Alegreya Sans, the add-on's own fonts. New fonts only load after a full game restart.",
        function() return TRM.db.gameFont end,
        function(v)
            TRM.db.gameFont = v or nil
            TRM:SetTheme(Skin.theme or "iron")
        end)
end

-------------------------------------------------------------------------------
-- Registration
-------------------------------------------------------------------------------
function TRM:InitOptions()
    if Options.ready then return end
    Options.ready = true
    BuildGeneral()
    BuildAppearance()
    BuildGearList()
    BuildWeapons()
    BuildWeights()
    BuildSpecWeights()
    BuildAH()
    BuildDisplay()
    Options.sub = {}
    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        category = Settings.RegisterCanvasLayoutCategory(pages.general, "Troll Regen Companion")
        if Settings.RegisterCanvasLayoutSubcategory then
            for _, key in ipairs(ORDER) do
                if key ~= "general" then
                    Options.sub[key] = Settings.RegisterCanvasLayoutSubcategory(category, pages[key], pages[key].name)
                end
            end
        end
        Settings.RegisterAddOnCategory(category)
    elseif InterfaceOptions_AddCategory then
        for _, key in ipairs(ORDER) do
            InterfaceOptions_AddCategory(pages[key])
        end
    end
end

local function CategoryID(c)
    if not c then return nil end
    if c.GetID then return c:GetID() end
    return c.ID
end

-- Opens the options, on one page when `key` is given ("weapons", "weights"...).
function TRM:OpenOptions(key)
    if not Options.ready then self:InitOptions() end
    if Settings and Settings.OpenToCategory and category then
        local id = CategoryID(key and Options.sub[key]) or CategoryID(category)
        if not pcall(Settings.OpenToCategory, id) then
            pcall(Settings.OpenToCategory, CategoryID(category))
        end
    elseif InterfaceOptionsFrame_OpenToCategory then
        local page = pages[key or "general"] or pages.general
        InterfaceOptionsFrame_OpenToCategory(page)
        InterfaceOptionsFrame_OpenToCategory(page)
    end
end

TRM.loadedFiles = TRM.loadedFiles or {}
TRM.loadedFiles["Options.lua"] = true
