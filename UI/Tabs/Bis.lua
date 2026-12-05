-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local Skin = TRM.Skin
local BK = TRM.BookUI
local SuffixRoll, SUFFIX_NAMES, Header, pages = BK.SuffixRoll, BK.SUFFIX_NAMES, BK.Header, BK.pages
local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

-------------------------------------------------------------------------------
-- BiS Set page: a character panel wearing the best item for each slot
-------------------------------------------------------------------------------
local PAPER_LEFT = { "Head", "Neck", "Shoulder", "Back", "Chest", "Wrist" }
local PAPER_RIGHT = { "Hands", "Waist", "Legs", "Feet", "Finger0", "Finger1", "Trinket0", "Trinket1" }
local SET_ORDER = {}
for _, k in ipairs(PAPER_LEFT) do SET_ORDER[#SET_ORDER + 1] = k end
for _, k in ipairs(PAPER_RIGHT) do SET_ORDER[#SET_ORDER + 1] = k end
for _, k in ipairs({ "MainHand", "OffHand", "Ranged" }) do SET_ORDER[#SET_ORDER + 1] = k end
local SET_LABELS = { MainHand = "Main Hand", OffHand = "Off Hand" }
local EMPTY_TEX = {
    Head = "Head", Neck = "Neck", Shoulder = "Shoulder", Back = "Chest", Chest = "Chest",
    Wrist = "Wrists", Hands = "Hands", Waist = "Waist", Legs = "Legs", Feet = "Feet",
    Finger0 = "Finger", Finger1 = "Finger", Trinket0 = "Trinket", Trinket1 = "Trinket",
    MainHand = "MainHand", OffHand = "SecondaryHand", Ranged = "Ranged",
}
-- The sets the tab offers. (2.1.0) Two warrior tank sets first (see
-- TankBis.lua), then the regen sets, which rank by in-combat regen.
local BIS_PRESETS = {
    { "goldfarm", "Gold farm", "Solo gold farm, room after room: Spirit, HP5 and Defense count double on top of your Tank weights",
        "Farm de ouro solo, sala após sala: Espírito, HP5 e Defesa contam em dobro sobre os seus pesos de tanque" },
    { "raid", "Raid / Dungeon", "Tanking a group: your Tank weights (Stamina, armor, Defense, avoidance, block); Spirit and HP5 count a quarter",
        "Tanquear em grupo: os seus pesos de tanque (Vigor, armadura, Defesa, esquiva, bloqueio); Espírito e HP5 contam um quarto" },
    -- (2.4.2) the MMONerds pre-raid list (TankBis.lua): its rank first, your Tank weights break ties
    { "guide", "MMONerds guide", "MMONerds' Protection Warrior pre-raid BiS: each slot takes the best-ranked item you can use (BiS, then Great, Good); your Tank weights break ties",
        "Pré-BiS de Guerreiro Proteção do MMONerds: cada espaço pega o item de melhor nota que você pode usar (BiS, depois Great, Good); os seus pesos de tanque desempatam" },
    { "current", "Current gear", "What you are wearing now, to compare against the sets",
        "O que você está usando agora, para comparar com os conjuntos" },
    { "combat", "Combat regen", "Best regen while fighting: HP5 counts at its in-combat worth",
        "Melhor regen lutando: o HP5 conta pelo que vale em combate" },
    { "noepic", "No epics", "Best combat regen using only rare and lower items",
        "Melhor regen em combate usando só itens raros ou de qualidade menor" },
    { "hit", "Hit cap", "Best combat regen that still reaches 6% hit (level 62 dungeon bosses)",
        "Melhor regen em combate que ainda chega a 6% de acerto (chefes de masmorra de nível 62)" },
}
-- (2.1.0) the tank sets: how much Spirit / HP5 and Defense count against your Tank weights
local TANK_MODES = { goldfarm = { spi = 2, def = 2 }, raid = { spi = 0.25, def = 1 }, guide = { spi = 0.25, def = 1 } }
local PAPER_INV = { Head = 1, Neck = 2, Shoulder = 3, Back = 15, Chest = 5, Wrist = 9, Hands = 10,
    Waist = 6, Legs = 7, Feet = 8, Finger0 = 11, Finger1 = 12, Trinket0 = 13, Trinket1 = 14,
    MainHand = 16, OffHand = 17, Ranged = 18 }

local function SlotByKey(key)
    for i, s in ipairs(TRM.Slots) do
        if s.key == key then return s, i end
    end
end

function TRM:BisSettings()
    local g = self:GearSettings()
    g.bisWeapon = g.bisWeapon or "1h"
    g.bisPreset = g.bisPreset or "combat"
    g.bisMode = TANK_MODES[g.bisPreset] and g.bisPreset or "combat"
    g.bisNoEpic = g.bisPreset == "noepic" or nil
    g.bisHitCap = g.bisPreset == "hit" and 6 or nil
    return g
end

-- The level the set is built for: yours, or 60 with the "Level 60" switch on
-- (plan the endgame set before you get there).
TRM.BIS_PLAN_LEVEL = 60
function TRM:BisLevel()
    local level = UnitLevel("player") or 1
    if self:BisSettings().bisLevel60 then
        return math.max(level, TRM.BIS_PLAN_LEVEL)
    end
    return level
end

-- How much one item is worth in the chosen mode.
local function BisValue(it, mode, m)
    if mode == "score" then
        return TRM:ItemScore(it)
    end
    local tm = TANK_MODES[mode]
    if tm then
        local tw = TRM:TankWeights()
        if not tw then return TRM:ItemScore(it) end
        local s = (it.dps or 0) * (TRM:Weights().dps or 0)
        for k, w in pairs(tw) do
            if k ~= "dps" then
                local mult = (k == "spi" or k == "hp5") and tm.spi or (k == "def" and tm.def) or 1
                s = s + (it[k] or 0) * w * mult
            end
        end
        return s
    end
    local perSpirit = mode == "combat" and m.hpsPerSpiritCombat or m.hpsPerSpiritOOC
    local hp5Worth = perSpirit > 0 and (0.2 / perSpirit) or 2
    -- small tie-break on the overall score so equal-regen items pick the stronger one
    return it.spi + it.hp5 * hp5Worth + TRM:ItemScore(it) * 0.001
end

-- Which item list a panel slot draws from.
local function PoolFor(key, g)
    if key == "Finger0" or key == "Finger1" then return "Finger", key end
    if key == "Trinket0" or key == "Trinket1" then return "Trinket", key end
    if key == "MainHand" then
        if g.bisWeapon == "2h" then return "TwoHand", "TwoHand" end
        return "OneHand", "OneHand"
    end
    if key == "OffHand" then return "Shield", "Shield" end
    return key, key
end

-- Items for one panel slot, best first, at or below your level.
function TRM:BisCandidates(key)
    local g = self:BisSettings()
    if key == "OffHand" and g.bisWeapon == "2h" then return {} end
    local index = self:BuildGearIndex()
    local level = self:BisLevel()
    local m = self:Model(100, 0)
    local otherFaction = UnitFactionGroup("player") == "Horde" and "Stormpike" or "Frostwolf"
    local out = {}
    local pool = PoolFor(key, g)
    local src = index[pool] or {}
    -- (2.1.0) the tank sets add the listed tank items (wowsims, KallTorak...),
    -- which the Spirit list doesn't hold
    -- (2.4.0) and the slot's Tier 0 / 0.5 pieces (TierSets.lua), tagged in the lists
    if TANK_MODES[g.bisMode] and (TRM.TankBis or TRM.Tiers) then
        local seen, all = {}, {}
        local function add(list)
            for _, it in ipairs(list) do
                if not seen[it.id] then
                    seen[it.id] = true
                    all[#all + 1] = it
                end
            end
        end
        add(src)
        if TRM.TankBis then
            local extra, pending = TRM.TankBis:ForPool(pool)
            self.tankBisPending = pending
            add(extra)
        end
        if TRM.Tiers then
            local extra, pending = TRM.Tiers:ItemsForPool(pool)
            self.tierBisPending = (self.tierBisPending or 0) + (pending or 0)   -- summed over the slots (reset in BuildBisSet)
            add(extra)
        end
        src = all
    end
    for _, it in ipairs(src) do
        if not g.hidden[it.id] and it.level <= level
            and not (g.bisNoEpic and (it.quality or 0) >= 4)
            and not self:RaidHidden(it)
            and not (level >= 40 and it.armorType == "Mail")   -- plate from 40 on
            and not (level >= TRM.LEATHER_MAX_LEVEL and it.armorType == "Leather" and g.capLeather)
            and self:ItemTypeAllowed(it)
            and not (it.name or ""):find(otherFaction)
            and not (TRM.TankBis and TRM.TankBis.WrongFaction and TRM.TankBis:WrongFaction(it.id)) then
            it.bisValue = BisValue(it, g.bisMode, m)
            out[#out + 1] = it
        end
    end
    if g.bisMode == "guide" and TRM.TankBis and TRM.TankBis.GuideKey then
        -- (2.4.2) the guide's rank first (not on the guide: after it), then the value
        local TB = TRM.TankBis
        for _, it in ipairs(out) do it.guideKey = TB:GuideKey(it.id) or 99 end
        table.sort(out, function(a, b)
            if a.guideKey ~= b.guideKey then return a.guideKey < b.guideKey end
            return a.bisValue > b.bisValue
        end)
    else
        table.sort(out, function(a, b) return a.bisValue > b.bisValue end)
    end
    return out
end

-- Picks the set. Returns { [paperKey] = item } plus totals. Your own swaps
-- (g.bisPicks) win over the automatic choice.
-- What the player has on now, in the same shape as a built set.
function TRM:CurrentGearSet()
    local set, spi, hp5, hit = {}, 0, 0, 0
    local GetInfo = TRM.API.GetItemInfo
    for key, inv in pairs(PAPER_INV) do
        local link = GetInventoryItemLink("player", inv)
        if link then
            local it = self:LinkStats(link)
            local name, _, quality = GetInfo(link)
            local id = tonumber(link:match("item:(%d+)"))
            it.id, it.link, it.name, it.quality = id, link, name or "?", quality
            it.icon = GetInventoryItemTexture("player", inv)
            local known = id and self.gearIndexById and self.gearIndexById[id]
            it.source = (known and known.source) or (id and TRM.SourceFor and TRM.SourceFor(id))
            it.current = true
            set[key] = it
            spi, hp5, hit = spi + (it.spi or 0), hp5 + (it.hp5 or 0), hit + (it.hitPct or 0)
        end
    end
    return set, spi, hp5, {}, hit
end

function TRM:BuildBisSet()
    self.tierBisPending = 0
    local g = self:BisSettings()
    if g.bisPreset == "current" then return self:CurrentGearSet() end
    g.bisPicks = g.bisPicks or {}
    local level = self:BisLevel()
    local function pick(key, skipId)
        local list = self:BisCandidates(key)
        local want = g.bisPicks[key .. (key == "MainHand" and g.bisWeapon or "")]
        if want then
            for _, it in ipairs(list) do
                if it.id == want then return it, true end
            end
        end
        if g.bisMode == "score" then
            local _, gearKey = PoolFor(key, g)
            local slot = SlotByKey(gearKey)
            local best = slot and self:BestForSlot(slot, level)
            if best and best.id ~= skipId then return best end
        end
        for _, it in ipairs(list) do
            if it.id ~= skipId then return it end
        end
    end
    local set, mine = {}, {}
    local function put(key, skipId)
        local it, own = pick(key, skipId)
        set[key], mine[key] = it, own
        return it
    end
    for _, key in ipairs({ "Head", "Neck", "Shoulder", "Back", "Chest", "Wrist", "Hands", "Waist", "Legs", "Feet", "Ranged" }) do
        put(key)
    end
    local r1 = put("Finger0")
    put("Finger1", r1 and r1.id)
    local t1 = put("Trinket0")
    put("Trinket1", t1 and t1.id)
    put("MainHand")
    if g.bisWeapon ~= "2h" then put("OffHand") end
    if g.bisHitCap then self:ApplyHitCap(set, mine, g) end
    local spi, hp5, hit = 0, 0, 0
    for _, it in pairs(set) do
        spi, hp5, hit = spi + (it.spi or 0), hp5 + (it.hp5 or 0), hit + (it.hitPct or 0)
    end
    return set, spi, hp5, mine, hit
end

-- Hit cap: swap in hit pieces where they cost the least regen until the set
-- reaches g.bisHitCap percent. Small search over slots, in tenths of a percent.
function TRM:ApplyHitCap(set, mine, g)
    local m = self:Model(100, 0)
    local function val(it)
        it.bisValue = it.bisValue or BisValue(it, g.bisMode, m)
        return it.bisValue
    end
    local groups = {}
    local function single(key)
        if not set[key] and #self:BisCandidates(key) == 0 then return end
        if mine[key] then
            groups[#groups + 1] = { keys = { key }, opts = { { set[key] } } }
            return
        end
        local opts, seen = {}, {}
        local function add(it)
            if it and not seen[it.id] then
                seen[it.id] = true
                opts[#opts + 1] = { it }
            end
        end
        add(set[key])
        for _, it in ipairs(self:BisCandidates(key)) do
            if (it.hitPct or 0) > 0 then add(it) end
        end
        groups[#groups + 1] = { keys = { key }, opts = opts }
    end
    local function pair(k1, k2)
        if mine[k1] or mine[k2] then        -- your swaps stay put
            single(k1); single(k2)
            return
        end
        local list, cand, seen = self:BisCandidates(k1), {}, {}
        for i, it in ipairs(list) do
            if (i <= 4 or (it.hitPct or 0) > 0) and not seen[it.id] then
                seen[it.id] = true
                cand[#cand + 1] = it
            end
        end
        local opts = {}
        for i = 1, #cand do
            for j = i + 1, #cand do opts[#opts + 1] = { cand[i], cand[j] } end
        end
        if #opts == 0 and cand[1] then opts[1] = { cand[1] } end
        if #opts > 0 then groups[#groups + 1] = { keys = { k1, k2 }, opts = opts } end
    end
    for _, key in ipairs({ "Head", "Neck", "Shoulder", "Back", "Chest", "Wrist", "Hands", "Waist", "Legs", "Feet", "Ranged", "MainHand" }) do
        single(key)
    end
    if g.bisWeapon ~= "2h" then single("OffHand") end
    pair("Finger0", "Finger1")
    pair("Trinket0", "Trinket1")

    -- best value for each hit total
    local dp = { [0] = { v = 0, picks = {} } }
    for gi, grp in ipairs(groups) do
        local nd = {}
        for h, st in pairs(dp) do
            for oi, opt in ipairs(grp.opts) do
                local hh, vv = h, st.v
                for _, it in ipairs(opt) do
                    hh = hh + math.floor((it.hitPct or 0) * 10 + 0.5)
                    vv = vv + val(it)
                end
                if hh > 200 then hh = 200 end
                if not nd[hh] or nd[hh].v < vv then
                    local picks = {}
                    for k, v in pairs(st.picks) do picks[k] = v end
                    picks[gi] = oi
                    nd[hh] = { v = vv, picks = picks }
                end
            end
        end
        dp = nd
    end
    local cap = g.bisHitCap * 10
    local best, bestH, topH
    for h, st in pairs(dp) do
        if h >= cap and (not best or st.v > best.v) then best, bestH = st, h end
        if not topH or h > topH then topH = h end
    end
    best = best or dp[topH]          -- cap out of reach: take the most hit there is
    if not best then return end
    for gi, grp in ipairs(groups) do
        local opt = grp.opts[best.picks[gi] or 1]
        for i, key in ipairs(grp.keys) do
            set[key] = opt[i]
        end
    end
end

function TRM:SetBisPick(key, id)
    local g = self:BisSettings()
    g.bisPicks = g.bisPicks or {}
    g.bisPicks[key .. (key == "MainHand" and g.bisWeapon or "")] = id
    self:RefreshBisTab()
end

-------------------------------------------------------------------------------
-- Slot picker: click a slot on the BiS panel to try other items in it
-------------------------------------------------------------------------------
local PICK_ROWS = 12

local function CreatePicker()
    BK.picker = Skin.Panel("TrollRegenCompanionBisPicker", UIParent, 360, PICK_ROWS * 19 + 64, 0.97)
    BK.picker:SetFrameStrata("DIALOG")
    BK.picker:SetClampedToScreen(true)
    BK.picker:EnableMouse(true)
    BK.picker:Hide()
    tinsert(UISpecialFrames, "TrollRegenCompanionBisPicker")
    BK.picker.title = Skin.Text(BK.picker, "GameFontNormal")
    BK.picker.title:SetPoint("TOPLEFT", 10, -8)
    local close = Skin.CloseButton(BK.picker, function() BK.picker:Hide() end)
    close:SetPoint("TOPRIGHT", -2, -2)
    BK.picker.hint = Skin.Text(BK.picker, "GameFontDisableSmall")
    BK.picker.hint:SetPoint("TOPLEFT", 10, -24)
    -- (1.9.4) column header: level / item / Spirit HP5 / hp/s vs your pick
    BK.picker.hint:SetText(L2("Level / Item / Spi HP5 / hp/s vs pick: combat / out", "Nível / Item / Esp HP5 / hp/s vs escolha: combate / fora"))
    BK.picker.list = Skin.List(BK.picker, 18, PICK_ROWS, function(parent)
        local r = Skin.BarRow(parent, 18)
        r:SetScript("OnEnter", function(self)
            if not self.item then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if self.item.static then
                GameTooltip:AddLine(self.item.name, 0, 0.44, 0.87)
            else
                GameTooltip:SetHyperlink("item:" .. self.item.id)
            end
            if self.item.source then
                GameTooltip:AddDoubleLine(L2("Source", "Fonte"), TRM.Translate(self.item.source), 1, 0.82, 0, 1, 1, 1)
            end
            if TRM.Tiers then TRM.Tiers:AddTooltip(self.item.id) end     -- (2.4.0)
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", GameTooltip_Hide)
        r:SetScript("OnClick", function(self)
            if self.item then
                TRM:SetBisPick(BK.picker.key, self.item.id)
                BK.picker:Hide()
            end
        end)
        return r
    end, function(r, it)
        r.item = it
        local cur = BK.picker.current
        local m = BK.picker.model
        local dSpi = it.spi - (cur and cur.spi or 0)
        local dHp5 = it.hp5 - (cur and cur.hp5 or 0)
        local dc = dSpi * m.hpsPerSpiritCombat * BK.picker.spiritMult + dHp5 / 5
        local dr = dSpi * m.hpsPerSpiritOOC * BK.picker.spiritMult + dHp5 / 5
        local function fmt(v)
            if math.abs(v) < 0.05 then return "|cff9c9c9c0.0|r" end
            return string.format(v > 0 and "|cff3fe08a+%.1f|r" or "|cffff6d6d%.1f|r", v)
        end
        local hex = "ffffffff"
        if TRM.API.GetItemQualityColor then
            local _, _, _, h = TRM.API.GetItemQualityColor(it.quality or 1)
            hex = h or hex
        end
        local icon = it.icon and ("|T" .. it.icon .. ":14:14:0:0:64:64:5:59:5:59|t ") or ""
        local mark = (cur and cur.id == it.id) and "|TInterface\\RaidFrame\\ReadyCheck-Ready:13|t " or ""
        -- (1.8.9) a reputation source keeps its faction ("Darkspear Raiders, Honored")
        local isRep = TRM.Rep and TRM.Rep:ForItem(it.id)
        local src = it.source and (" |cffc8a060" .. (not isRep and it.source:match(",%s*(.+)$") or it.source) .. "|r") or ""
        -- (2.4.0) a Tier 0 / 0.5 piece: its tag, and its stage when it has no source
        local tier = TRM.Tiers and TRM.Tiers:TagText(it.id)
        if tier then
            if src == "" then src = " |cffc8a060" .. (TRM.Tiers:SourceShort(it.id) or "") .. "|r" end
            src = " " .. tier .. src
        end
        r.left:SetText(string.format("%s|cff9c9c9c%d|r %s|c%s%s|r%s", mark, it.level, icon, hex, it.name, src))
        local st = {}
        -- (1.9.4) readable units instead of "12s 5h"
        if it.spi > 0 then st[#st + 1] = it.spi .. L2(" Spi", " Esp") end
        if it.hp5 > 0 then st[#st + 1] = it.hp5 .. " HP5" end
        if TANK_MODES[TRM:BisSettings().bisMode] then      -- (2.1.0)
            if (it.sta or 0) > 0 then st[#st + 1] = "|cffd0c8b0" .. it.sta .. L2(" Sta", " Vig") .. "|r" end
            if (it.def or 0) > 0 then st[#st + 1] = "|cffd0c8b0" .. it.def .. L2(" Def", " Def") .. "|r" end
        end
        r.right:SetText(string.format("|cff3fe08a%s|r  %s / %s", table.concat(st, "  "), fmt(dc), fmt(dr)))
        r.bar:SetValue((it.bisValue or 0) / (BK.picker.maxValue or 1))
        r.bar:SetStatusBarColor(Skin.ACCENT[1], Skin.ACCENT[2], Skin.ACCENT[3], (cur and cur.id == it.id) and 0.7 or 0.35)
    end)
    BK.picker.list:SetPoint("TOPLEFT", 8, -40)
    BK.picker.list:SetPoint("RIGHT", BK.picker, "RIGHT", -8, 0)
    BK.picker.list:SetHeight(PICK_ROWS * 19)
    BK.picker.auto = Skin.Button(BK.picker, "Auto (best)", 100, 18, function()
        TRM:SetBisPick(BK.picker.key, nil)
        BK.picker:Hide()
    end, L2("Go back to the automatic best item for this slot", "Voltar ao melhor item automático para este espaço"))
    BK.picker.auto:SetPoint("BOTTOMLEFT", 8, 8)
end

local function OpenPicker(button)
    if not BK.picker then CreatePicker() end
    if BK.picker:IsShown() and BK.picker.key == button.key then
        BK.picker:Hide()
        return
    end
    local list = TRM:BisCandidates(button.key)
    BK.picker.key = button.key
    BK.picker.current = button.item
    BK.picker.model = TRM:Model(100, 0)
    BK.picker.spiritMult = 1
    BK.picker.maxValue = list[1] and list[1].bisValue or 1
    BK.picker.title:SetText(TRM.Translate(button.label or button.key) .. L2(": pick an item", ": escolha um item"))
    BK.picker.list.items = list
    BK.picker.list.offset = 0
    BK.picker.list:Refresh()
    BK.picker:ClearAllPoints()
    BK.picker:SetPoint("TOPLEFT", button, "TOPRIGHT", 6, 0)
    BK.picker:Show()
end

-- "Spirit suffixes" line on the BiS slot tooltips.
local function AddSuffixLine(key)
    local g = TRM:BisSettings()
    local k = (key == "MainHand" and g.bisWeapon == "2h") and "TwoHand" or key
    local roll = SuffixRoll(k, TRM:BisLevel())
    if roll then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L2("|cffffd100Spirit suffixes:|r ", "|cffffd100Sufixos de Espírito:|r ") .. TRM.Translate(SUFFIX_NAMES), 1, 1, 1, true)
        GameTooltip:AddLine("|cff3fe08a" .. roll .. L2(" Spirit|r on this slot at ", " de Espírito|r neste espaço no ")
            .. (g.bisLevel60 and (L2("level ", "nível ") .. TRM.BIS_PLAN_LEVEL) or L2("your level", "seu nível")), 1, 1, 1)
    end
end

local function PaperTooltip(self)
    local it = self.item
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if not it then
        GameTooltip:AddLine(TRM.Translate(self.label or ""), 1, 1, 1)
        GameTooltip:AddLine(TRM:BisSettings().bisLevel60 and L2("Nothing found for this slot at level 60 yet.", "Nada encontrado para este espaço no nível 60 ainda.")
            or L2("Nothing found for this slot at your level yet.", "Nada encontrado para este espaço no seu nível ainda."), 0.7, 0.7, 0.7, true)
        GameTooltip:AddLine(L2("|cffffd100Click:|r see the options", "|cffffd100Clique:|r ver as opções"), 1, 1, 1)
        AddSuffixLine(self.key)
        GameTooltip:Show()
        return
    end
    if it.static then
        GameTooltip:AddLine(it.name, 0, 0.44, 0.87)
        if it.spi > 0 then GameTooltip:AddLine("+" .. it.spi .. L2(" Spirit", " de Espírito"), 1, 1, 1) end
        if it.hp5 > 0 then GameTooltip:AddLine(string.format(L2("Equip: Restores %s health per 5 sec.", "Equipado: Restaura %s de vida a cada 5 segundos."), it.hp5), 0.12, 1, 0) end
    else
        GameTooltip:SetHyperlink("item:" .. it.id)
    end
    GameTooltip:AddLine(" ")
    if it.source then GameTooltip:AddDoubleLine(L2("Source", "Fonte"), TRM.Translate(it.source), 1, 0.82, 0, 1, 1, 1) end
    -- (2.4.0) a Tier 0 / 0.5 piece: its set and where it comes from
    if TRM.Tiers and TRM.Tiers:Piece(it.id) then
        TRM.Tiers:AddTooltip(it.id)
        GameTooltip:AddLine(" ")
    end
    if not it.current then
        GameTooltip:AddLine(L2("|cffffd100Click:|r try other items in this slot", "|cffffd100Clique:|r experimentar outros itens neste espaço"), 1, 1, 1)
        GameTooltip:AddLine(L2("|cffffd100Right-click:|r back to the automatic pick", "|cffffd100Clique direito:|r voltar à escolha automática"), 1, 1, 1)
    else
        -- (1.9.4) a click here does nothing: say why
        GameTooltip:AddLine(L2("Pick a set to swap items", "Escolha um conjunto para trocar itens"), 0.7, 0.7, 0.7)
    end
    AddSuffixLine(self.key)
    GameTooltip:Show()
end

-- (2.4.0) Right column layout, on a 4 / 8 px rhythm; fits the smallest page (834 x 584):
--   title + tier set progress / set presets (2 rows) / weapons + Level 60 /
--   totals and regen / the set, slot by slot / notes / Reset swaps
local COL_X = 400                 -- the right column (the character panel is 380 wide)
local PRESET_W, PRESET_GAP = 138, 6
local LIST_TOP, LIST_BOTTOM = -268, 92      -- (2.4.2) 24 lower: a third preset row

local function TierProgressTooltip(self)
    local Tiers = TRM.Tiers
    if not Tiers then return end
    local pt = TRM.db and TRM.db.lang == "pt"
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
    GameTooltip:AddLine(L2("Tier 0 / 0.5 - warrior dungeon sets", "Tier 0 / 0.5 - conjuntos de masmorra do guerreiro"), 1, 0.82, 0)
    for r, set in ipairs(Tiers.SETS) do
        local n, total = Tiers:Owned(r)
        local full = n == total
        GameTooltip:AddDoubleLine((pt and set.label[2] or set.label[1]) .. " - " .. (pt and set.sub[2] or set.sub[1]),
            n .. " / " .. total, 1, 1, 1, full and 0.3 or 1, 1, full and 0.45 or 1)
    end
    GameTooltip:AddLine(" ")
    for i, st in ipairs(Tiers.STAGES) do
        local done = Tiers:StageDone(i)
        GameTooltip:AddDoubleLine(string.format(L2("Stage %d: %s", "Etapa %d: %s"), i, st.name),
            done and L2("done", "feita") or "", 0.8, 0.8, 0.8, 0.3, 1, 0.45)
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L2("A tier piece in this set carries its tag (T0, T0.5 Tank, T0.5 Dmg). Gold farm and Raid / Dungeon also try every tier piece.",
        "Uma peça tier neste conjunto leva a sua marca (T0, T0.5 Tanque, T0.5 Dano). Farm de ouro e Raide / Masmorra também testam todas as peças tier."), 0.7, 0.7, 0.7, true)
    GameTooltip:AddLine(L2("Click: open Gear finder > Tier 0 / 0.5 (the whole sets and the quest chain)",
        "Clique: abrir Achar equipamento > Tier 0 / 0.5 (os conjuntos inteiros e a corrente de missões)"), 0.5, 0.88, 0.6, true)
    GameTooltip:Show()
end

local function BuildBis(page)
    local ICON = 34
    local function MakeSlot(key, label)
        local b = Skin.Icon(page, ICON)
        b.key, b.label = key, label
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        b:SetScript("OnEnter", PaperTooltip)
        b:SetScript("OnLeave", GameTooltip_Hide)
        b:SetScript("OnClick", function(self, mouse)
            local it = self.item
            if it and IsModifiedClick("CHATLINK") and it.link and ChatEdit_InsertLink then
                ChatEdit_InsertLink(it.link)
                return
            end
            -- (2.4.0) ctrl-click tries the item on, as in the list
            if it and IsModifiedClick("DRESSUP") and DressUpItemLink then
                DressUpItemLink(it.link or ("item:" .. it.id))
                return
            end
            if TRM:BisSettings().bisPreset == "current" then return end   -- your own gear
            if mouse == "RightButton" then
                TRM:SetBisPick(self.key, nil)    -- back to automatic
                return
            end
            OpenPicker(self)
        end)
        b.mine = b:CreateTexture(nil, "OVERLAY")
        b.mine:SetSize(12, 12)
        b.mine:SetPoint("TOPRIGHT", 4, 4)
        b.mine:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
        b.mine:Hide()
        -- (2.4.0) a Tier 0 / 0.5 piece: a small tag over the icon's foot
        b.tierBand = b:CreateTexture(nil, "OVERLAY", nil, -2)
        b.tierBand:SetTexture(Skin.FLAT)
        b.tierBand:SetVertexColor(0, 0, 0, 0.72)
        b.tierBand:SetPoint("BOTTOMLEFT", 0, 0)
        b.tierBand:SetPoint("BOTTOMRIGHT", 0, 0)
        b.tierBand:SetHeight(11)
        b.tierBand:Hide()
        b.tierText = Skin.Text(b, "GameFontHighlightSmall", 8, "CENTER")
        b.tierText:SetPoint("BOTTOM", 0, 1)
        b.tierText:SetDrawLayer("OVERLAY", 7)
        b.tierText:Hide()
        page.paper[key] = b
        return b
    end
    page.paper = {}
    local inset = Skin.Inset(page)
    inset:SetWidth(380)
    inset:SetPoint("TOPLEFT", 4, -4)
    inset:SetPoint("BOTTOMLEFT", 4, 4)
    page.inset = inset
    for i, key in ipairs(PAPER_LEFT) do
        local slot = SlotByKey(key)
        MakeSlot(key, slot.label):SetPoint("TOPLEFT", inset, "TOPLEFT", 8, -8 - (i - 1) * (ICON + 8))
    end
    for i, key in ipairs(PAPER_RIGHT) do
        local slot = SlotByKey(key)
        MakeSlot(key, slot.label):SetPoint("TOPRIGHT", inset, "TOPRIGHT", -8, -8 - (i - 1) * (ICON + 4))
    end
    local bottom = { { "MainHand", "Main Hand" }, { "OffHand", "Off Hand" }, { "Ranged", "Ranged" } }
    for i, d in ipairs(bottom) do
        MakeSlot(d[1], d[2]):SetPoint("BOTTOM", inset, "BOTTOM", (i - 2) * (ICON + 10), 8)
    end

    -- the character wearing the set
    local ok, model = pcall(CreateFrame, "DressUpModel", nil, inset)
    if ok and model then
        model:SetPoint("TOPLEFT", inset, "TOPLEFT", ICON + 14, -6)
        model:SetPoint("BOTTOMRIGHT", inset, "BOTTOMRIGHT", -(ICON + 14), ICON + 14)
        page.model = model
        -- shown again (tab switch, window reopened): dress it fresh on the next refresh
        model:SetScript("OnShow", function() page.dressSig = nil end)
    end

    -- right side: the title, with the tier set progress on its right
    local x = COL_X
    local title = Header(page, "Best-in-slot set", x, -6)
    page.tierLine = CreateFrame("Button", nil, page)
    page.tierLine:SetHeight(16)
    page.tierLine:SetPoint("LEFT", title, "RIGHT", 12, 0)
    page.tierLine:SetPoint("RIGHT", page, "RIGHT", -8, 0)
    page.tierLine.text = Skin.Text(page.tierLine, "GameFontHighlightSmall", nil, "RIGHT")
    page.tierLine.text:SetAllPoints()
    page.tierLine.text:SetWordWrap(false)
    page.tierLine:SetScript("OnEnter", TierProgressTooltip)
    page.tierLine:SetScript("OnLeave", GameTooltip_Hide)
    page.tierLine:SetScript("OnClick", function()
        GameTooltip_Hide()
        if BK.ShowGearTiers then BK.ShowGearTiers() end
    end)
    page.tierLine:Hide()

    -- the sets: two rows of three, as wide as the column (PT names are longer)
    page.modeBtns = {}
    for i, d in ipairs(BIS_PRESETS) do
        local b = Skin.Button(page, d[2], PRESET_W, 20, function()
            TRM:BisSettings().bisPreset = d[1]
            TRM:RefreshBisTab()
        end, L2(d[3], d[4]))
        b:SetPoint("TOPLEFT", x + ((i - 1) % 3) * (PRESET_W + PRESET_GAP), -28 - math.floor((i - 1) / 3) * 24)
        b.key = d[1]
        page.modeBtns[i] = b
    end
    -- weapons (one switch, two sides) under the first two columns, Level 60 under the third
    page.weaponSeg = Skin.Segmented(page, {
        { "1h", "1H + Shield", L2("One-hander and a shield", "Arma de uma mão e escudo") },
        { "2h", "Two-Hand", L2("A two-handed weapon", "Uma arma de duas mãos") },
    }, PRESET_W + 2, function(key)
        TRM:BisSettings().bisWeapon = key
        TRM:RefreshBisTab()
    end)
    page.weaponSeg:SetPoint("TOPLEFT", x, -104)
    -- (2.3.2) no "Include raids": raid loot is never listed (drops not revealed on WoW Forever)

    page.lvlBtn = Skin.Button(page, "Level 60", PRESET_W, 20, function()
        local g = TRM:BisSettings()
        g.bisLevel60 = not g.bisLevel60 or nil
        -- "Current gear" is what you wear: a level 60 plan needs a built set
        if g.bisLevel60 and g.bisPreset == "current" then g.bisPreset = "combat" end
        TRM:RefreshBisTab()
    end, L2("Plan the level 60 set: items up to level 60 instead of your level. Off: items up to your level",
        "Planejar o conjunto do nível 60: itens até o nível 60 em vez do seu nível. Desligado: itens até o seu nível"))
    page.lvlBtn:SetPoint("TOPLEFT", x + 2 * (PRESET_W + PRESET_GAP), -104)

    local rule = Skin.Hairline(page, Skin.LINE, 0.9, "BORDER")
    rule:SetPoint("TOPLEFT", x, -132)
    rule:SetPoint("TOPRIGHT", -8, -132)
    rule:SetHeight(1)

    -- totals: four lines at most, never wrapped; the full text on mouse-over
    page.stats = Skin.Text(page, "GameFontHighlight")
    page.stats:SetPoint("TOPLEFT", x, -140)
    page.stats:SetPoint("RIGHT", -10, 0)
    page.stats:SetJustifyV("TOP")
    page.stats:SetSpacing(3)
    page.stats:SetHeight(66)
    page.stats:SetWordWrap(false)
    Skin.HoverText(page.stats)
    -- (2.3.1) the regen lines: a label column and a value column, so the numbers line up
    page.regenLbl, page.regenVal = {}, {}
    for i = 1, 2 do
        local y = -212 - (i - 1) * 18
        local lbl = Skin.Text(page, "GameFontHighlight")
        lbl:SetPoint("TOPLEFT", x, y)
        lbl:SetWidth(148)
        lbl:SetWordWrap(false)
        local val = Skin.Text(page, "GameFontHighlight")
        val:SetPoint("TOPLEFT", x + 152, y)
        val:SetPoint("RIGHT", -10, 0)
        val:SetWordWrap(false)
        Skin.HoverText(val)
        page.regenLbl[i], page.regenVal[i] = lbl, val
    end

    -- bottom: Reset swaps and what a click does, notes over it
    page.resetBtn = Skin.Button(page, "Reset swaps", 100, 20, function()
        -- (1.9.4) can't be undone: ask first
        TRM:Confirm(L2("Undo every item you swapped in by hand?", "Desfazer todos os itens que você trocou à mão?"), function()
            TRM:BisSettings().bisPicks = {}
            TRM:RefreshBisTab()
        end)
    end, L2("Undo every item you swapped in by hand", "Desfaz todos os itens que você trocou à mão"))
    local fs = page.resetBtn.text
    local textW = fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or fs:GetStringWidth() or 0
    page.resetBtn:SetWidth(math.max(100, math.ceil(textW) + 18))
    page.resetBtn:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", x, 4)
    local tip = Skin.Text(page, "GameFontDisableSmall")
    tip:SetPoint("LEFT", page.resetBtn, "RIGHT", 8, 0)
    tip:SetPoint("RIGHT", page, "RIGHT", -10, 0)
    tip:SetWordWrap(false)
    tip:SetText(L2("Click a slot or line: swap  |  Right-click: undo  |  Ctrl: try on",
        "Clique: trocar  |  Clique direito: desfazer  |  Ctrl: provar"))
    Skin.HoverText(tip)

    page.picks = Skin.Text(page, "GameFontHighlightSmall")
    page.picks:SetPoint("BOTTOMLEFT", page.resetBtn, "TOPLEFT", 0, 8)
    page.picks:SetPoint("RIGHT", -10, 0)
    page.picks:SetJustifyV("BOTTOM")
    page.picks:SetSpacing(3)
    page.picks:SetWordWrap(false)      -- (2.3.1) one line per note, so it never grows into the list; mouse-over has the full text
    Skin.HoverText(page.picks)

    -- the set as a list: slot, item, where it drops, Spirit / HP5
    local listTitle = Skin.Text(page, "GameFontNormal")
    listTitle:SetPoint("TOPLEFT", x, LIST_TOP + 18)
    listTitle:SetText("The set, slot by slot")
    page.setList = Skin.List(page, 36, 6, function(parent)
        local r = Skin.ItemRow(parent, 36)
        r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        r.noRightStar = true      -- right-click here undoes a swap; the star button still stars
        r:SetScript("OnEnter", function(self)
            local b = self.entry and page.paper[self.entry.key]
            if b then PaperTooltip(b) end
        end)
        r:SetScript("OnLeave", GameTooltip_Hide)
        r:SetScript("OnClick", function(self, mouse)
            local e = self.entry
            if not e then return end
            if IsModifiedClick("CHATLINK") and e.it.link and ChatEdit_InsertLink then
                ChatEdit_InsertLink(e.it.link)
                return
            end
            -- (2.3.1) ctrl-click tries the item on
            if IsModifiedClick("DRESSUP") and DressUpItemLink then
                DressUpItemLink(e.it.link or ("item:" .. e.it.id))
                return
            end
            if TRM:BisSettings().bisPreset == "current" then return end
            if mouse == "RightButton" then
                TRM:SetBisPick(e.key, nil)
            else
                OpenPicker(page.paper[e.key])
            end
        end)
        return r
    end, function(r, e)
        r.entry = e
        local it = e.it
        r:SetStar(it.id)
        local qr, qg, qb, hex = 1, 1, 1, "ffffffff"
        if TRM.API.GetItemQualityColor then
            local cr, cg, cb, h = TRM.API.GetItemQualityColor(it.quality or 1)
            if cr then qr, qg, qb = cr, cg, cb end
            hex = h or hex
        end
        r.bar:SetValue(0)
        r.icon:SetTexture(it.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        r.icon:SetDesaturated(false)
        r.iconBorder:SetVertexColor(qr, qg, qb, 1)
        -- (2.4.0) a Tier 0 / 0.5 piece carries its tag after the name
        local tier = TRM.Tiers and TRM.Tiers:TagText(it.id)
        r.left:SetText(string.format("|c%s%s|r%s%s", hex, it.name or "?", tier and ("  " .. tier) or "",
            e.mine and "  |TInterface\\Buttons\\UI-CheckBox-Check:12|t" or ""))
        local parts = { "|cffffd100" .. TRM.Translate(e.label) .. "|r" }
        if it.level then parts[#parts + 1] = string.format(L2("lvl %s%d", "nível %s%d"), it.estimated and "~" or "", it.level) end
        if it.source then
            parts[#parts + 1] = "|cffc8a060" .. it.source .. "|r"
        elseif tier then
            parts[#parts + 1] = "|cffc8a060" .. (TRM.Tiers:SourceShort(it.id) or "") .. "|r"
        end
        local listed = TRM.TankBis and TRM.TankBis:LabelFor(it.id)      -- (2.1.0) wowsims, KallTorak...
        if listed then parts[#parts + 1] = "|cff8fb8ff" .. listed .. "|r" end
        r.sub:SetText(table.concat(parts, "  -  "))
        local st = {}
        if (it.spi or 0) > 0 then st[#st + 1] = it.spi .. L2(" spi", " de Espírito") end
        if (it.hp5 or 0) > 0 then st[#st + 1] = it.hp5 .. " hp5" end
        if (it.hitPct or 0) > 0 then st[#st + 1] = it.hitPct .. L2("% hit", "% de acerto") end
        if TANK_MODES[TRM:BisSettings().bisMode] then      -- (2.1.0)
            if (it.sta or 0) > 0 then st[#st + 1] = "|cffd0c8b0" .. it.sta .. L2(" sta", " vig") .. "|r" end
            if (it.def or 0) > 0 then st[#st + 1] = "|cffd0c8b0" .. it.def .. " def|r" end
        end
        r.right:SetText("|cff3fe08a" .. (#st > 0 and table.concat(st, "  ") or "-") .. "|r")
        r.right2:SetText("")
    end)
    page.setList:SetPoint("TOPLEFT", x, LIST_TOP)
    page.setList:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -8, LIST_BOTTOM)
    page:SetScript("OnShow", function() TRM:RefreshBisTab() end)
    return title
end

-- Puts the set on the model: armor first, then main hand and off hand in their
-- own slots (so a shield never ends up in the main hand).
local function DressModel(page)
    local model, set = page.model, page.dressSet
    if not (model and set) then return end
    pcall(function()
        model:Undress()
        for _, key in ipairs(SET_ORDER) do
            local it = set[key]
            if it and key ~= "Ranged" and key ~= "MainHand" and key ~= "OffHand" then
                model:TryOn(it.link or ("item:" .. it.id))
            end
        end
        if set.MainHand then model:TryOn(set.MainHand.link or ("item:" .. set.MainHand.id), "MAINHANDSLOT") end
        if set.OffHand then model:TryOn(set.OffHand.link or ("item:" .. set.OffHand.id), "SECONDARYHANDSLOT") end
    end)
end

local function RefreshBis(page)
    local g = TRM:BisSettings()
    for _, b in ipairs(page.modeBtns) do b:SetSelected(b.key == g.bisPreset) end
    page.weaponSeg:Select(g.bisWeapon)
    local plan60 = g.bisLevel60 and g.bisPreset ~= "current"
    page.lvlBtn:SetSelected(plan60 and true or false)

    local set, spi, hp5, mine, hit = TRM:BuildBisSet()
    local qColor = TRM.API.GetItemQualityColor
    for key, b in pairs(page.paper) do
        local it = set[key]
        b.item = it
        b.mine:SetShown(mine[key] and true or false)
        b:SetAlpha((key == "OffHand" and g.bisWeapon == "2h") and 0.35 or 1)
        -- (2.4.0) a Tier 0 / 0.5 piece: its tag on the icon
        local piece = it and TRM.Tiers and TRM.Tiers:Piece(it.id)
        b.tierBand:SetShown(piece and true or false)
        b.tierText:SetShown(piece and true or false)
        if piece then
            b.tierText:SetText("|c" .. piece.set.color .. (piece.set.key == "t0" and "T0" or "T0.5") .. "|r")
        end
        if it then
            b.tex:SetTexture(it.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
            b.tex:SetDesaturated(false)
            local r, gg, bb = 0.3, 0.3, 0.3
            if qColor then r, gg, bb = qColor(it.quality or 1) end
            b.border:SetColorTexture(r, gg, bb, 1)
        else
            b.tex:SetTexture("Interface\\PaperDoll\\UI-PaperDoll-Slot-" .. (EMPTY_TEX[key] or "Chest"))
            b.border:SetColorTexture(0, 0, 0, 1)
        end
    end

    -- dress the model, only when the set changed: the tab refreshes often, and
    -- reloading the model each time left it half drawn (black or missing parts)
    local model = page.model
    if model then
        local links = { g.bisPreset or "" }
        for _, key in ipairs(SET_ORDER) do
            local it = set[key]
            if it and key ~= "Ranged" then links[#links + 1] = key .. "=" .. (it.link or it.id) end
        end
        local sig = table.concat(links, ";")
        if sig ~= page.dressSig then
            page.dressSig = sig
            page.dressSet = g.bisPreset ~= "current" and set or nil   -- Current gear: dressed as you are
            if not page.dressHooked then
                page.dressHooked = true
                -- the player model loads in the background: dress it once it is ready
                pcall(model.SetScript, model, "OnModelLoaded", function() DressModel(page) end)
            end
            pcall(model.SetUnit, model, "player")
            DressModel(page)
        end
    end

    -- regen with this set, keeping your current buffs and base Spirit
    local cur = TRM:Current()
    local _, gearSpi = TRM:EquippedSpirit()
    local _, gearHP5, buffHP5 = TRM:GetHP5()
    local nonGear = math.max(0, (cur.spirit or 0) - (gearSpi or 0))
    -- level 60 plan: the formula is measured at 60, so leave out the
    -- calibration from your resting ticks at your current level
    local m = TRM:Model(nonGear + spi, (buffHP5 or 0) + hp5, plan60)
    local function diff(a, b)
        local d = a - b
        return string.format(d >= 0 and "|cff3fe08a+%.1f|r" or "|cffff6d6d%.1f|r", d)
    end
    local hitText
    if g.bisHitCap then
        local okCap = hit + 0.001 >= g.bisHitCap
        hitText = string.format(L2("%s%.1f%% hit|r (target %d%%%s)", "%s%.1f%% acerto|r (meta %d%%%s)"), okCap and "|cff3fe08a" or "|cffff6d6d",
            hit, g.bisHitCap, okCap and "" or L2(", out of reach", ", fora do alcance"))
    else
        hitText = string.format(L2("|cffffffff%.1f%% hit|r", "|cffffffff%.1f%% acerto|r"), hit)
    end
    -- (2.1.0) the tank sets: what the set gives a tank
    -- (2.3.1) built line by line, each short enough for one row; the regen part has its own columns
    local lines = {}
    if plan60 then
        lines[#lines + 1] = string.format(L2("|cffffd100Level %d plan|r (you are level %d)",
            "|cffffd100Plano do nível %d|r (você está no nível %d)"), TRM.BIS_PLAN_LEVEL, UnitLevel("player") or 1)
    end
    lines[#lines + 1] = string.format((g.bisPreset == "current" and L2("Your gear gives", "O seu equipamento dá") or L2("Set gives", "O conjunto dá")) ..
        L2(" |cffffffff%d Spirit|r, |cffffffff%d HP5|r, ", " |cffffffff%d Espírito|r, |cffffffff%d HP5|r, ") .. "%s", spi, hp5, hitText)
    lines[#lines + 1] = string.format(L2("Total with your buffs: |cffffffff%d Spirit|r, |cffffffff%d HP5|r",
        "Total com seus buffs: |cffffffff%d Espírito|r, |cffffffff%d HP5|r"), nonGear + spi, (buffHP5 or 0) + hp5)
    if TANK_MODES[g.bisMode] then
        local sta, def, armor, bv = 0, 0, 0, 0
        for _, it in pairs(set) do
            sta, def, armor, bv = sta + (it.sta or 0), def + (it.def or 0), armor + (it.armor or 0), bv + (it.blockValue or 0)
        end
        lines[#lines + 1] = string.format(L2("Tank: |cffffffff%d Stamina|r, |cffffffff%d Defense|r, |cffffffff%d armor|r, |cffffffff%d block value|r",
            "Tanque: |cffffffff%d Vigor|r, |cffffffff%d Defesa|r, |cffffffff%d armadura|r, |cffffffff%d bloqueio|r"), sta, def, armor, bv)
    end
    page.stats:SetText(table.concat(lines, "\n"))
    -- (2.4.0) no head line: the labels say it ("vs now" in the values)
    page.regenLbl[1]:SetText(L2("Regen in combat:", "Regen em combate:"))
    page.regenLbl[2]:SetText(L2("Regen out of combat:", "Regen fora de combate:"))
    local vsNow = L2("|cffffffff%.1f HP/s|r  (%s vs now)", "|cffffffff%.1f HP/s|r  (%s vs agora)")
    page.regenVal[1]:SetText(string.format(vsNow, m.combatHPS, diff(m.combatHPS, cur.combatHPS)))
    page.regenVal[2]:SetText(string.format(vsNow, m.oocHPS, diff(m.oocHPS, cur.oocHPS)))

    local swapped, missing = 0, 0
    for key in pairs(page.paper) do
        if mine[key] then swapped = swapped + 1 end
        if not set[key] and not (key == "OffHand" and g.bisWeapon == "2h") then missing = missing + 1 end
    end
    -- (2.4.0) "Click a slot (or a line)..." moved to the line by Reset swaps
    local notes = {
        -- (1.9.4) one fixed line: two different rulers
        -- (2.1.0) one line each: a second line ran into the list above
        g.bisMode == "goldfarm" and L2("|cffb4ab98Gold farm: Tank weights, Spirit / HP5 / Defense x2.|r",
            "|cffb4ab98Farm de ouro: pesos de tanque, Espírito / HP5 / Defesa x2.|r")
        or g.bisMode == "guide" and L2("|cffb4ab98MMONerds guide: its rank per slot (BiS > Great > Good), Tank weights break ties.|r",
            "|cffb4ab98Guia MMONerds: a nota dele por espaço (BiS > Great > Good), pesos de tanque desempatam.|r")
        or g.bisMode == "raid" and L2("|cffb4ab98Raid / Dungeon: Tank weights, Spirit / HP5 x0.25.|r",
            "|cffb4ab98Raide / Masmorra: pesos de tanque, Espírito / HP5 x0,25.|r")
        or L2("|cffb4ab98Ordered by regen (hp/s). Gear finder uses the score.|r",
            "|cffb4ab98Ordenado por regen (hp/s). Achar equipamento usa a pontuação.|r"),
        string.format(L2("|cffb4ab98Your swaps: %d   Empty slots: %d   -   uses your current buffs and base Spirit.|r",
            "|cffb4ab98Trocas: %d   Espaços vazios: %d   -   usa seus buffs e Espírito base atuais.|r"), swapped, missing),
    }
    local loading = (TRM.tankBisPending or 0) + (TRM.tierBisPending or 0)
    if TANK_MODES[g.bisMode] and loading > 0 then
        notes[#notes + 1] = string.format(L2("|cffb4ab98Loading %d tank items from the game...|r", "|cffb4ab98Carregando %d itens de tanque do jogo...|r"), loading)
    end
    page.picks:SetText(table.concat(notes, "\n"))

    -- (2.4.0) Tier 0 / 0.5: owned pieces per set, one quiet line by the title
    if TRM.Tiers then
        page.tierLine.text:SetText(L2("|cffb4ab98Tier:|r  ", "|cffb4ab98Tier:|r  ") .. TRM.Tiers:ProgressText())
        page.tierLine:Show()
    else
        page.tierLine:Hide()
    end

    local rows = {}
    for _, key in ipairs(SET_ORDER) do
        local it = set[key]
        if it then
            local slot = SlotByKey(key)
            rows[#rows + 1] = { key = key, it = it, mine = mine[key],
                label = (slot and slot.label) or SET_LABELS[key] or key }
        end
    end
    page.setList.items = rows
    page.setList:Refresh()
end

function TRM:RefreshBisTab()
    if BK.book and BK.book:IsShown() and BK.book.current == "bis" then
        self:Safe("bis tab", RefreshBis, pages.bis)
    end
end

-------------------------------------------------------------------------------
-- Window
-------------------------------------------------------------------------------

-- what the window and the other tabs call
BK.BuildBis = BuildBis
BK.RefreshBis = RefreshBis
