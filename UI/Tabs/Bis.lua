-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local Skin = TRM.Skin
local BK = TRM.BookUI
local SuffixRoll, SUFFIX_NAMES, pages = BK.SuffixRoll, BK.SUFFIX_NAMES, BK.pages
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
local TANK_MODES = { goldfarm = { spi = 2, def = 2 }, raid = { spi = 0.25, def = 1 } }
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
    if g.bisPreset == "guide" then g.bisPreset = "raid" end   -- (2.4.3) the 2.4.2 "MMONerds guide" button is gone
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
            -- plate from 40 on for the regen sets; (2.5.7) the tank sets keep mail
            -- (tank staples such as Savage Gladiator Chain are mail)
            and not (level >= 40 and it.armorType == "Mail" and not TANK_MODES[g.bisMode])
            and not (level >= TRM.LEATHER_MAX_LEVEL and it.armorType == "Leather" and g.capLeather)
            and self:ItemTypeAllowed(it)
            and not (it.name or ""):find(otherFaction)
            and not (TRM.TankBis and TRM.TankBis.WrongFaction and TRM.TankBis:WrongFaction(it.id)) then
            it.bisValue = BisValue(it, g.bisMode, m)
            out[#out + 1] = it
        end
    end
    table.sort(out, function(a, b) return a.bisValue > b.bisValue end)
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
-- (2.5.7) The pre-BiS list without the name of the site or of anyone (user
-- rule): one short tag in the rank's colour after an item's name.
-------------------------------------------------------------------------------
local function GuideTagText(id)
    local TB = TRM.TankBis
    local e = TB and TB.GuideEntry and TB:GuideEntry(id)
    if not e then return nil end
    local name = e[2] == 1 and L2("Pre-BiS", "Pré-BiS") or TB:RankName(e[2])
    return "|c" .. (TB.RANK_HEX[e[2]] or "ffffffff") .. name .. "|r"
end

-------------------------------------------------------------------------------
-- (2.5.7) Set bonuses over the PLANNED set (not what you wear). Each refresh
-- counts the pieces of every item set in the built set (TRM.Smart:SetInfo
-- reads the set's name, size and bonuses from the item's tooltip; Krol'dok
-- also from Smart.KNOWN), then adds the flat bonuses active at that count
-- (armor, Defense, Stamina, Spirit, HP5, Strength, Agility) to the totals.
-- Proc bonuses are listed, not counted, except Krol'dok's heal on block when
-- your own fights measured it (Smart:MeasuredProc). Nothing else is guessed.
-------------------------------------------------------------------------------
local FLAT_KEYS = { "armor", "def", "sta", "spi", "hp5", "str", "agi" }

-- the set an item belongs to, or nil. Only for items the game has sent: Smart
-- remembers "no set" for an item asked too early.
local function SetInfoOf(it)
    local S = TRM.Smart
    if not (S and it and it.id) then return nil end
    local name, link = TRM.API.GetItemInfo(it.link or it.id)
    if not name then return nil end
    local ok, si = pcall(S.SetInfo, S, it.link or link)
    if ok and si and si.name then return si end
    for _, k in pairs(S.KNOWN or {}) do
        for _, pn in ipairs(k.pieces or {}) do
            if pn == name then return k end
        end
    end
    return nil
end

-- a bonus's flat stats, or nil (a proc, or a bonus the totals don't hold)
local function FlatOf(b)
    if not b or b.proc then return nil end
    local l = (b.text or ""):lower()
    local f = { armor = b.armor, def = b.def, sta = b.sta, spi = b.spi, hp5 = b.hp5,
        str = tonumber(l:match("%+(%d+) strength") or l:match("strength by (%d+)")),
        agi = tonumber(l:match("%+(%d+) agility") or l:match("agility by (%d+)")) }
    for _, k in ipairs(FLAT_KEYS) do
        if f[k] then return f end
    end
    return nil
end

-- "Battlegear of Heroism" -> "Heroism", "Krol'dok Battlegear" -> "Krol'dok"
local function ShortSet(name)
    local n = (name or ""):gsub("^Battlegear of ", ""):gsub("^Armor of ", ""):gsub(" Battlegear$", ""):gsub(" Armor$", "")
    return n ~= "" and n or (name or "")
end

-- { by = { [name] = p }, list = { p... }, flat = { armor, def, ... }, procHPS, curProcHPS }
-- p = { name, total, n, keys = { [paperKey] = true }, active = { bonus... }, next = bonus, healHPS }
local function PlanSets(set)
    local by, list = {}, {}
    for key, it in pairs(set or {}) do
        local si = SetInfoOf(it)
        if si then
            local p = by[si.name]
            if not p then
                p = { name = si.name, si = si, total = si.total or 0, n = 0, keys = {} }
                by[si.name] = p
                list[#list + 1] = p
            end
            p.n = p.n + 1
            p.keys[key] = true
        end
    end
    local flat = {}
    for _, k in ipairs(FLAT_KEYS) do flat[k] = 0 end
    local plan = { by = by, list = list, flat = flat, procHPS = 0, curProcHPS = 0 }
    local S = TRM.Smart
    for _, p in ipairs(list) do
        p.active = {}
        for _, b in ipairs(p.si.bonuses or {}) do
            if (b.n or 99) <= p.n then
                p.active[#p.active + 1] = b
                local f = FlatOf(b)
                if f then
                    for _, k in ipairs(FLAT_KEYS) do flat[k] = flat[k] + (f[k] or 0) end
                end
                -- Krol'dok's heal on block: only what your own fights measured
                if b.healAvg and b.onBlock and b.healLo and S and S.MeasuredProc then
                    local ok, m = pcall(S.MeasuredProc, S, b.healLo, b.healHi)
                    if ok and m and m.effHps then
                        p.healHPS = m.effHps
                        plan.procHPS = plan.procHPS + m.effHps
                        -- the same heal counts for "now" when you already wear enough pieces
                        local okW, worn = pcall(S.SetWorn, S, p.name)
                        if okW and (worn or 0) >= b.n then plan.curProcHPS = plan.curProcHPS + m.effHps end
                    end
                end
            elseif not p.next then
                p.next = b
            end
        end
    end
    table.sort(list, function(a, b)
        if a.n ~= b.n then return a.n > b.n end
        return a.name < b.name
    end)
    return plan
end

-- "+15 HP5, +100 armor" for the counted part of a bonus
local function FlatText(f)
    local names = { armor = L2("armor", "armadura"), def = L2("Defense", "Defesa"), sta = L2("Stamina", "Vigor"),
        spi = L2("Spirit", "Espírito"), hp5 = "HP5", str = L2("Strength", "Força"), agi = L2("Agility", "Agilidade") }
    local parts = {}
    for _, k in ipairs(FLAT_KEYS) do
        if (f[k] or 0) ~= 0 then parts[#parts + 1] = string.format("%+d %s", f[k], names[k]) end
    end
    return table.concat(parts, ", ")
end

-- the bonuses of the plan that the totals hold, as tooltip lines (GameTooltip)
local function AddCountedLines(plan)
    if not plan then return end
    local any = false
    for _, p in ipairs(plan.list) do
        for _, b in ipairs(p.active or {}) do
            local f = FlatOf(b)
            if f or (p.healHPS and b.healAvg) then
                if not any then
                    GameTooltip:AddLine(" ")
                    GameTooltip:AddLine(L2("Includes this plan's set bonuses:", "Inclui os bônus de conjunto deste plano:"), 1, 0.82, 0)
                    any = true
                end
                local what = f and FlatText(f) or string.format(L2("heal on block %.2f hp/s (measured in your fights)", "cura ao bloquear %.2f hp/s (medida nas suas lutas)"), p.healHPS)
                GameTooltip:AddLine(string.format("  %s (%d): %s", ShortSet(p.name), b.n, what), 0.85, 0.85, 0.85, true)
            end
        end
    end
end

-- "In this plan: Battlegear of Heroism 5 of 8 (active: (2) (3) (4) (5))" for a slot of the plan
local function AddPlanSetLine(plan, key)
    if not (plan and key) then return end
    for _, p in ipairs(plan.list) do
        if p.keys[key] then
            local act = {}
            for _, b in ipairs(p.active or {}) do act[#act + 1] = "(" .. b.n .. ")" end
            local tail = #act > 0 and string.format(L2("  (active: %s)", "  (ativos: %s)"), table.concat(act, " "))
                or (p.next and string.format(L2("  (first bonus at %d)", "  (primeiro bônus com %d)"), p.next.n) or "")
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(string.format(L2("In this plan: %s %d of %d%s", "Neste plano: %s %d de %d%s"), p.name, p.n, p.total, tail),
                0.86, 0.79, 0.63, true)
            GameTooltip:AddLine(L2("(The Troll Warrior Companion lines above compare with what you wear now.)",
                "(As linhas do Troll Warrior Companion acima comparam com o que você usa agora.)"), 0.6, 0.6, 0.6, true)
            return
        end
    end
end

-------------------------------------------------------------------------------
-- Slot picker: click a slot on the BiS panel to try other items in it
-------------------------------------------------------------------------------
local PICK_ROWS = 12
-- (2.5.0) picker window: title band 28, column header 16 + 2, rows 12 x 19,
-- 8 above the Auto button (20), 10 under it -> 28 + 18 + 228 + 8 + 20 + 10 = 312
-- (2.5.7) 420 wide (was 360): sort headers over real columns. The list is
-- 420 - 2 x 8 = 404, a row 399 (Skin.List keeps 5 px): Columns { 24 level,
-- "*" item, 112 Spi HP5, 84 vs pick } gap 6, inset 6 -> the item column is
-- 399 - 12 - 24 - 112 - 84 - 18 = 149. Headers 16 high at y -28 .. -44, the
-- list at -46 (where the one-line column label was).
local PICK_HEAD, PICK_LIST_TOP = 28, -46
local PICK_W = 420
local PICK_ROW_W = PICK_W - 2 * Skin.GAP - 5
local pickCols = Skin.Columns(nil, { 24, "*", 112, 84, gap = 6, inset = 6 })
pickCols:Layout(PICK_ROW_W)
-- the sorts of the picker's headers and their first direction (nil key = the set's own ranking)
local PICK_SORTS = { level = true, name = false, spi = true, hps = true }

-- hp/s of an item against the slot's pick: in combat, out of combat
local function PickDelta(p, it)
    local cur, m = p.current, p.model
    local dSpi = (it.spi or 0) - (cur and cur.spi or 0)
    local dHp5 = (it.hp5 or 0) - (cur and cur.hp5 or 0)
    return dSpi * m.hpsPerSpiritCombat * p.spiritMult + dHp5 / 5, dSpi * m.hpsPerSpiritOOC * p.spiritMult + dHp5 / 5
end

-- the candidates in the chosen header's order (ties keep the set's ranking)
local function SortPicker(p, list)
    local key, desc = Skin.GetSort("bisPick", nil, nil)
    if key == nil or PICK_SORTS[key] == nil then return nil end
    for i, it in ipairs(list) do
        it.pickRank = i
        if key == "level" then
            it.pickVal = it.level or 0
        elseif key == "name" then
            it.pickVal = (it.name or ""):lower()
        elseif key == "spi" then
            it.pickVal = (it.spi or 0) * 1000 + (it.hp5 or 0)        -- Spirit, then HP5
        else
            it.pickVal = (PickDelta(p, it))
        end
    end
    table.sort(list, function(a, b)
        if a.pickVal ~= b.pickVal then
            if desc then return a.pickVal > b.pickVal end
            return a.pickVal < b.pickVal
        end
        return a.pickRank < b.pickRank
    end)
    return key, desc
end

-- (2.5.0) Shift-click: link it in the chat; Ctrl-click: try it on. True when
-- the click was one of those (the row's own click is skipped).
local function ItemModifiedClick(it)
    if not (it and it.id) then return false end
    if IsModifiedClick("CHATLINK") and ChatEdit_InsertLink then
        local link = it.link or select(2, TRM.API.GetItemInfo(it.id))
        if link then
            ChatEdit_InsertLink(link)
            return true
        end
    end
    if IsModifiedClick("DRESSUP") and DressUpItemLink then
        DressUpItemLink(it.link or ("item:" .. it.id))
        return true
    end
    return false
end

local function CreatePicker()
    local p = Skin.Panel("TrollRegenCompanionBisPicker", UIParent, PICK_W, -PICK_LIST_TOP + PICK_ROWS * 22 - 4 + Skin.GAP + Skin.ROW_S + 10, 0.97)
    BK.picker = p
    p:SetFrameStrata("DIALOG")
    p:SetClampedToScreen(true)
    p:EnableMouse(true)
    p:Hide()
    tinsert(UISpecialFrames, "TrollRegenCompanionBisPicker")
    local close = Skin.CloseButton(p, function() p:Hide() end)
    close:SetPoint("TOPRIGHT", -4, -4)
    -- a pop-up's title: TitleFont 16 (docs/LAYOUT.md, type scale)
    p.title = Skin.Text(p, "GameFontNormal")
    Skin.TitleFont(p.title, 16)
    p.title:SetTextColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3])
    p.title:SetPoint("LEFT", p, "TOPLEFT", Skin.PAD, -PICK_HEAD / 2)
    p.title:SetPoint("RIGHT", close, "LEFT", -Skin.GAP, 0)
    p.title:SetWordWrap(false)
    -- (1.9.4) column header: level / item / Spi HP5 / hp/s vs your pick
    -- (2.5.7) sort headers over the row's columns; right-click: the set's ranking
    local function OnSort(key, desc)
        Skin.SaveSort("bisPick", key, desc)
        p.list.offset = 0
        if p.Fill then p:Fill() end
    end
    local function Head(en, pt, key, i, justify, tipEN, tipPT)
        local h = Skin.SortHeader(p, en, pt, key, OnSort, { justify = justify, desc = PICK_SORTS[key],
            kind = PICK_SORTS[key] and "number" or "text", tipEN = tipEN, tipPT = tipPT })
        h:SetPoint("TOPLEFT", p, "TOPLEFT", Skin.GAP + pickCols:X(i), -PICK_HEAD)
        h:SetWidth(pickCols:W(i))
        return h
    end
    p.heads = {
        Head("Lvl", "Nív", "level", 1, "CENTER", "The level you can wear it at.", "O nível em que dá para usar."),
        Head("Item", "Item", "name", 2, "LEFT", "The item and where it comes from. Default order (right-click): best for this set first.",
            "O item e de onde vem. Ordem padrão (botão direito): o melhor para este conjunto primeiro."),
        Head("Spi  HP5", "Esp  HP5", "spi", 3, "RIGHT", "Spirit, then HP5 (the tank sets also show Stamina and Defense).",
            "Espírito, depois HP5 (os conjuntos de tanque também mostram Vigor e Defesa)."),
        Head("vs pick", "vs escolha", "hps", 4, "RIGHT", "hp/s against the item now in this slot: in combat / out of combat.",
            "hp/s contra o item agora neste espaço: em combate / fora de combate."),
    }
    p.list = Skin.List(p, 18, PICK_ROWS, function(parent)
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
            -- (2.5.7) its set, counted over the plan with this item in the slot
            local plan = pages.bis and pages.bis.plan
            local si = SetInfoOf(self.item)
            local cur = p.current
            local curSi = cur and cur.id ~= self.item.id and SetInfoOf(cur)
            if si then
                local q = plan and plan.by[si.name]
                local now = q and q.n or 0
                local after = now + 1 - ((curSi and curSi.name == si.name) and 1 or 0)
                if cur and cur.id == self.item.id then after = now end
                local gained = {}
                for _, b in ipairs(si.bonuses or {}) do
                    if b.n > now and b.n <= after then gained[#gained + 1] = "(" .. b.n .. ") " .. (b.text or "") end
                end
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine(string.format(L2("In this plan with it: %s %d -> %d of %d", "Neste plano com ele: %s %d -> %d de %d"),
                    si.name, now, after, si.total or 0), 0.86, 0.79, 0.63, true)
                if #gained > 0 then
                    GameTooltip:AddLine(L2("  switches on: ", "  ativa: ") .. table.concat(gained, "  "), 0.85, 0.85, 0.85, true)
                end
            end
            if curSi and not (si and si.name == curSi.name) then
                local q = plan and plan.by[curSi.name]
                if q then
                    GameTooltip:AddLine(string.format(L2("In this plan: %s %d -> %d of %d (it replaces one of its pieces)",
                        "Neste plano: %s %d -> %d de %d (ele substitui uma peça)"), curSi.name, q.n, q.n - 1, q.total), 0.86, 0.79, 0.63, true)
                end
            end
            if si or curSi then
                GameTooltip:AddLine(L2("(The Troll Warrior Companion lines above compare with what you wear now.)",
                    "(As linhas do Troll Warrior Companion acima comparam com o que você usa agora.)"), 0.6, 0.6, 0.6, true)
            end
            GameTooltip:AddLine(" ")
            Skin.AddClickHint(GameTooltip, "Click: use this item  -  Shift-click: link  -  Ctrl-click: try on",
                "Clique: usar este item  -  Shift + clique: link  -  Ctrl + clique: provar")
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", GameTooltip_Hide)
        r:SetScript("OnClick", function(self)
            if not self.item then return end
            if ItemModifiedClick(self.item) then return end
            TRM:SetBisPick(p.key, self.item.id)
            p:Hide()
        end)
        -- (2.5.7) the columns under the sort headers: level, item, Spi HP5, vs pick
        -- (offsets from the row's right edge: the row is PICK_ROW_W wide)
        r.lvl = Skin.Text(r.bar, "GameFontHighlightSmall", nil, "CENTER")
        r.lvl:SetPoint("LEFT", r, "LEFT", pickCols:X(1), 0)
        r.lvl:SetWidth(pickCols:W(1))
        r.lvl:SetWordWrap(false)
        r.stats = Skin.Text(r.bar, "GameFontHighlightSmall", nil, "RIGHT")
        r.stats:SetPoint("RIGHT", r, "RIGHT", -pickCols:R(3), 0)
        r.stats:SetWidth(pickCols:W(3))
        r.stats:SetWordWrap(false)
        r.right:ClearAllPoints()
        r.right:SetPoint("RIGHT", r, "RIGHT", -pickCols:R(4), 0)
        r.right:SetWidth(pickCols:W(4))
        r.right:SetWordWrap(false)
        r.left:ClearAllPoints()
        r.left:SetPoint("LEFT", r, "LEFT", pickCols:X(2), 0)
        r.left:SetPoint("RIGHT", r, "RIGHT", -pickCols:R(2), 0)
        return r
    end, function(r, it)
        r.item = it
        local cur = p.current
        local dc, dr = PickDelta(p, it)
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
        local tag = GuideTagText(it.id)
        r.lvl:SetText(string.format("|cff9c9c9c%s%d|r", it.estimated and "~" or "", it.level or 0))
        r.left:SetText(string.format("%s%s|c%s%s|r%s%s", mark, icon, hex, it.name, tag and (" " .. tag) or "", src))
        local st = {}
        -- (1.9.4) readable units instead of "12s 5h"
        if it.spi > 0 then st[#st + 1] = it.spi .. L2(" Spi", " Esp") end
        if it.hp5 > 0 then st[#st + 1] = it.hp5 .. " HP5" end
        if TANK_MODES[TRM:BisSettings().bisMode] then      -- (2.1.0)
            if (it.sta or 0) > 0 then st[#st + 1] = "|cffd0c8b0" .. it.sta .. L2(" Sta", " Vig") .. "|r" end
            if (it.def or 0) > 0 then st[#st + 1] = "|cffd0c8b0" .. it.def .. L2(" Def", " Def") .. "|r" end
        end
        r.stats:SetText("|cff3fe08a" .. table.concat(st, "  ") .. "|r")
        r.right:SetText(fmt(dc) .. " / " .. fmt(dr))
        r.bar:SetValue((it.bisValue or 0) / (p.maxValue or 1))
        r.bar:SetStatusBarColor(Skin.ACCENT[1], Skin.ACCENT[2], Skin.ACCENT[3], (cur and cur.id == it.id) and 0.7 or 0.35)
    end)
    p.list:SetPoint("TOPLEFT", Skin.GAP, PICK_LIST_TOP)
    p.list:SetPoint("RIGHT", p, "RIGHT", -Skin.GAP, 0)
    p.list:SetHeight(PICK_ROWS * 22 - 4)      -- Skin.List rows sit rowH + 4 = 22 apart
    p.auto = Skin.Button(p, L2("Auto (best)", "Automático (melhor)"), 100, Skin.ROW_S, function()
        TRM:SetBisPick(p.key, nil)
        p:Hide()
    end, L2("Go back to the automatic best item for this slot", "Voltar ao melhor item automático para este espaço"))
    Skin.FitButton(p.auto, 100)
    p.auto:SetPoint("BOTTOMLEFT", Skin.GAP, 10)
end

-- (2.5.7) fill the open picker: candidates, the header's order, the headers' state
local function FillPicker(p)
    local list = TRM:BisCandidates(p.key)
    p.model = TRM:Model(100, 0)
    p.spiritMult = 1
    local maxV = 0
    for _, it in ipairs(list) do
        if (it.bisValue or 0) > maxV then maxV = it.bisValue end
    end
    p.maxValue = maxV > 0 and maxV or 1
    local key, desc = SortPicker(p, list)
    Skin.SetSortState(p.heads, key, desc)
    for _, h in ipairs(p.heads) do h:Layout() end
    p.list.items = list
    p.list:Refresh()
end

local function OpenPicker(button)
    if not BK.picker then CreatePicker() end
    if BK.picker:IsShown() and BK.picker.key == button.key then
        BK.picker:Hide()
        return
    end
    local p = BK.picker
    p.key = button.key
    p.current = button.item
    p.Fill = FillPicker
    p.title:SetText(TRM.Translate(button.label or button.key) .. L2(": pick an item", ": escolha um item"))
    p.list.offset = 0
    FillPicker(p)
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

-- (2.5.0) what a click does, the same words on the paper doll, the list and the foot line
local function ClickHintText(current)
    if current then
        return L2("Your own gear: pick a set to swap items  -  Shift-click: link  -  Ctrl-click: try on",
            "O seu próprio equipamento: escolha um conjunto para trocar itens  -  Shift + clique: link  -  Ctrl + clique: provar")
    end
    return L2("Click a slot or line: try other items  -  Shift-click: link  -  Ctrl-click: try on  -  Right-click: back to automatic",
        "Clique num espaço ou linha: experimentar outros itens  -  Shift + clique: link  -  Ctrl + clique: provar  -  Botão direito: voltar ao automático")
end

-- The tooltip of a paper doll slot. owner: what the tooltip hangs from (the
-- slot itself, or a line of the list); b: the slot.
local function PaperTooltip(owner, b)
    b = b or owner
    local it = b.item
    local current = TRM:BisSettings().bisPreset == "current"
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    if not it then
        GameTooltip:AddLine(TRM.Translate(b.label or ""), 1, 1, 1)
        GameTooltip:AddLine(TRM:BisSettings().bisLevel60 and L2("Nothing found for this slot at level 60 yet.", "Nada encontrado para este espaço no nível 60 ainda.")
            or L2("Nothing found for this slot at your level yet.", "Nada encontrado para este espaço no seu nível ainda."), 0.7, 0.7, 0.7, true)
        AddSuffixLine(b.key)
        if not current then
            GameTooltip:AddLine(" ")
            Skin.AddClickHint(GameTooltip, "Click: see the options", "Clique: ver as opções")
        end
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
    end
    -- (2.5.7) its item set counted over this plan (the lines above are vs what you wear)
    AddPlanSetLine(pages.bis and pages.bis.plan, b.key)
    AddSuffixLine(b.key)
    -- (1.9.4) with Current gear a plain click does nothing: the hint says why
    GameTooltip:AddLine(" ")
    Skin.AddClickHint(GameTooltip, ClickHintText(current), ClickHintText(current))
    GameTooltip:Show()
end

local function TierProgressTooltip(self)
    local Tiers = TRM.Tiers
    if not Tiers then return end
    local pt = TRM.db and TRM.db.lang == "pt"
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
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
    GameTooltip:AddLine(" ")
    Skin.AddClickHint(GameTooltip, "Click: open Gear finder > Tier 0 / 0.5 (the whole sets and the quest chain)",
        "Clique: abrir Achar equipamento > Tier 0 / 0.5 (os conjuntos inteiros e a corrente de missões)")
    GameTooltip:Show()
end

-------------------------------------------------------------------------------
-- (2.5.0) Page layout on the shared system (docs/LAYOUT.md). Arithmetic on
-- the smallest page, 834 x 584:
--   header 28 + GAP 8                                  y 0 .. -36   [Tier: ...] [Reset swaps]
--   Columns { 380, "*" } gap 12: paper doll 380 | right column 442 (grows), both -36 .. 0 (548)
--   paper doll: untitled Section 548, content 356 x 524: left slots 6 x 42 = 252,
--     right slots 8 x 38 - 4 = 300, weapons row 34 at the foot (490 .. 524): no overlap
--   right column, y from its top (page y -36):
--     presets   C { "*", "*", "*" } gap 8 -> 3 x 142 + 16 = 442; 2 rows x 22, 4 apart   0 .. -48
--     weapons (columns 1-2, 292) + Level 60 (column 3)   22                           -52 .. -74
--     totals    3 lines x 17 + 1, 2 regen lines x 18 (C { 148, "*" })                   -82 .. -170
--     (2.5.7) "Set bonuses: Heroism 5/8 - Krol'dok 2/5" 16                               -170 .. -186
--     rank note (meta) 16                                                                -186 .. -202
--     Section "The set, slot by slot"   -210 .. 22 above the foot = 316; content 316 - 28 - 12 = 276
--       -> (276 + 4) / 40 = 7 rows of 36 (it had 16 px to spare: still 7 rows)
--     hint line 14 at the foot, 8 under the section                                   -534 .. -548
-------------------------------------------------------------------------------
local ROW_STEP = Skin.ROW + Skin.GAP_S                      -- 26
local SWITCH_Y = -2 * ROW_STEP                              -- -52: the third control row
local TOT_TOP = SWITCH_Y - Skin.ROW - Skin.GAP              -- -82
local STAT_H, REGEN_H = 17, 18                              -- body text (13 px) with its line spacing
local REGEN_TOP = TOT_TOP - 3 * STAT_H - 1                  -- -134
local SETS_TOP = REGEN_TOP - 2 * REGEN_H                    -- -170: (2.5.7) the set bonus line
local NOTE_TOP = SETS_TOP - Skin.LINE_H                     -- -186
local LIST_TOP = NOTE_TOP - Skin.LINE_H - Skin.GAP          -- -210
local HINT_H = 14
local LIST_BOTTOM = HINT_H + Skin.GAP                       -- 22
local DOLL_W, ICON = 380, 34

local function PresetName(key)
    for _, d in ipairs(BIS_PRESETS) do
        if d[1] == key then return TRM.Translate(d[2]) end
    end
    return key or ""
end

local function BuildBis(page)
    page.paper = {}

    -- header: title, the set and level as subtitle; Reset swaps at the right
    -- end (it asks first), the tier progress beside it
    local h = Skin.PageHeader(page, "BiS Set", "Melhor conjunto")
    page.header = h
    page.resetBtn = Skin.Button(page, L2("Reset swaps", "Desfazer trocas"), 60, Skin.ROW, function()
        -- (1.9.4) can't be undone: ask first
        TRM:Confirm(L2("Undo every item you swapped in by hand?", "Desfazer todos os itens que você trocou à mão?"), function()
            TRM:BisSettings().bisPicks = {}
            TRM:RefreshBisTab()
        end)
    end, L2("Undo every item you swapped in by hand", "Desfaz todos os itens que você trocou à mão"))
    h:AddAction(page.resetBtn)
    -- (2.4.0) Tier 0 / 0.5: owned pieces per set; hover = the sets and stages, click = Gear finder
    page.tierBtn = Skin.Button(page, "", 60, Skin.ROW, function()
        GameTooltip_Hide()
        if BK.ShowGearTiers then BK.ShowGearTiers() end
    end)
    page.tierBtn:HookScript("OnEnter", TierProgressTooltip)
    page.tierBtn:Hide()
    h:AddAction(page.tierBtn)

    local cols = Skin.Columns(page, { DOLL_W, "*", gap = 12 })

    -- the paper doll: slots down both sides, weapons at the foot, the character in the middle
    local doll = Skin.Section(page, nil)
    cols:Place(doll, 1, h.bottom, 0)
    page.inset = doll
    local box = doll.content
    local function MakeSlot(key, label)
        local b = Skin.Icon(doll, ICON)
        b.key, b.label = key, label
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        b:SetScript("OnEnter", function(self) PaperTooltip(self) end)
        b:SetScript("OnLeave", GameTooltip_Hide)
        b:SetScript("OnClick", function(self, mouse)
            -- (2.4.0) shift-click links it, ctrl-click tries it on, as in the list
            if ItemModifiedClick(self.item) then return end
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
        -- (an icon badge, the one text smaller than the type scale: 11 px would cover the icon)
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
    for i, key in ipairs(PAPER_LEFT) do
        local slot = SlotByKey(key)
        MakeSlot(key, slot.label):SetPoint("TOPLEFT", box, "TOPLEFT", 0, -(i - 1) * (ICON + Skin.GAP))
    end
    for i, key in ipairs(PAPER_RIGHT) do
        local slot = SlotByKey(key)
        MakeSlot(key, slot.label):SetPoint("TOPRIGHT", box, "TOPRIGHT", 0, -(i - 1) * (ICON + Skin.GAP_S))
    end
    local bottom = { { "MainHand", "Main Hand" }, { "OffHand", "Off Hand" }, { "Ranged", "Ranged" } }
    for i, d in ipairs(bottom) do
        MakeSlot(d[1], d[2]):SetPoint("BOTTOM", box, "BOTTOM", (i - 2) * (ICON + 10), 0)
    end

    -- the character wearing the set, between the two slot columns and above the weapons
    local ok, model = pcall(CreateFrame, "DressUpModel", nil, doll)
    if ok and model then
        model:SetPoint("TOPLEFT", box, "TOPLEFT", ICON + 6, 2)
        model:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -(ICON + 6), ICON + 6)
        page.model = model
        -- shown again (tab switch, window reopened): dress it fresh on the next refresh
        model:SetScript("OnShow", function() page.dressSig = nil end)
    end

    -- right column
    local right = CreateFrame("Frame", nil, page)
    cols:Place(right, 2, h.bottom, 0)
    page.right = right
    local grid = Skin.Columns(right, { "*", "*", "*", gap = Skin.GAP, width = 442 })

    -- the six sets: two rows of three, each a third of the column (PT names are
    -- longer: the tip names the set too)
    page.modeBtns = {}
    for i, d in ipairs(BIS_PRESETS) do
        local b = Skin.Button(right, d[2], 100, Skin.ROW, function()
            TRM:BisSettings().bisPreset = d[1]
            TRM:RefreshBisTab()
        end, "|cffffd100" .. TRM.Translate(d[2]) .. "|r\n" .. L2(d[3], d[4]))
        grid:Place(b, (i - 1) % 3 + 1, -math.floor((i - 1) / 3) * ROW_STEP)
        b.key = d[1]
        page.modeBtns[i] = b
    end
    -- weapons (one switch, two sides) under the first two columns, Level 60 under the third
    local seg = Skin.Segmented(right, {
        { "1h", "1H + Shield", L2("One-hander and a shield", "Arma de uma mão e escudo") },
        { "2h", "Two-Hand", L2("A two-handed weapon", "Uma arma de duas mãos") },
    }, 100, function(key)
        TRM:BisSettings().bisWeapon = key
        TRM:RefreshBisTab()
    end)
    page.weaponSeg = seg
    local function LayoutSeg(self)
        local w = math.floor(((self:GetWidth() or 0) - 2) / 2)
        if w < 10 then return end
        for i, b in ipairs(self.buttons) do
            b:SetSize(w, Skin.ROW)
            b:ClearAllPoints()
            b:SetPoint("LEFT", self, "LEFT", (i - 1) * (w + 2), 0)
        end
    end
    seg:SetHeight(Skin.ROW)
    seg:SetScript("OnSizeChanged", LayoutSeg)
    grid:Place(seg, 1, SWITCH_Y, nil, 2)
    LayoutSeg(seg)
    -- (2.3.2) no "Include raids": raid loot is never listed (drops not revealed on WoW Forever)
    page.lvlBtn = Skin.Button(right, "Level 60", 100, Skin.ROW, function()
        local g = TRM:BisSettings()
        g.bisLevel60 = not g.bisLevel60 or nil
        -- "Current gear" is what you wear: a level 60 plan needs a built set
        if g.bisLevel60 and g.bisPreset == "current" then g.bisPreset = "combat" end
        TRM:RefreshBisTab()
    end, L2("Plan the level 60 set: items up to level 60 instead of your level. Off: items up to your level",
        "Planejar o conjunto do nível 60: itens até o nível 60 em vez do seu nível. Desligado: itens até o seu nível"))
    grid:Place(page.lvlBtn, 3, SWITCH_Y)

    -- totals: up to three lines, never wrapped; the full text on mouse-over
    page.statLines = {}
    for i = 1, 3 do
        local fs = Skin.RoleText(right, "body")
        fs:SetPoint("TOPLEFT", right, "TOPLEFT", 0, TOT_TOP - (i - 1) * STAT_H)
        fs:SetPoint("TOPRIGHT", right, "TOPRIGHT", 0, TOT_TOP - (i - 1) * STAT_H)
        fs:SetWordWrap(false)
        -- (2.5.7) the hover says which set bonuses of the plan the line holds
        local hov = Skin.HoverText(fs)
        hov:SetScript("OnEnter", function(self)
            local t = fs:GetText()
            if not t or t == "" then return end
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(t, 1, 1, 1, 1, true)
            AddCountedLines(page.plan)
            GameTooltip:Show()
        end)
        page.statLines[i] = fs
    end
    -- (2.3.1) the regen lines: a label column and a value column, so the numbers line up
    local rc = Skin.Columns(right, { 148, "*", gap = Skin.GAP, width = 442 })
    page.regenLbl, page.regenVal = {}, {}
    for i = 1, 2 do
        local y = REGEN_TOP - (i - 1) * REGEN_H
        local lbl = Skin.RoleText(right, "body")
        lbl:SetWordWrap(false)
        rc:Place(lbl, 1, y)
        local val = Skin.RoleText(right, "body")
        val:SetWordWrap(false)
        rc:Place(val, 2, y)
        local hov = Skin.HoverText(val)
        hov:SetScript("OnEnter", function(self)
            local t = val:GetText()
            if not t or t == "" then return end
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(t, 1, 1, 1, 1, true)
            GameTooltip:AddLine(L2("With this set, your current buffs and base Spirit.", "Com este conjunto, seus buffs e Espírito base atuais."), 0.8, 0.8, 0.8, true)
            AddCountedLines(page.plan)
            GameTooltip:Show()
        end)
        page.regenLbl[i], page.regenVal[i] = lbl, val
    end
    -- (2.5.7) the item sets of this plan, one line; the hover lists the bonuses
    page.setLine = Skin.RoleText(right, "body")
    page.setLine:SetPoint("TOPLEFT", right, "TOPLEFT", 0, SETS_TOP)
    page.setLine:SetPoint("TOPRIGHT", right, "TOPRIGHT", 0, SETS_TOP)
    page.setLine:SetWordWrap(false)
    local setHover = Skin.HoverText(page.setLine)
    setHover:SetScript("OnEnter", function(self)
        local plan = page.plan
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L2("Set bonuses in this plan", "Bônus de conjunto neste plano"), 1, 0.82, 0)
        if not plan or #plan.list == 0 then
            GameTooltip:AddLine(L2("No piece of an item set in this plan.", "Nenhuma peça de conjunto neste plano."), 0.8, 0.8, 0.8, true)
        end
        for _, q in ipairs(plan and plan.list or {}) do
            GameTooltip:AddLine(" ")
            GameTooltip:AddDoubleLine(q.name, string.format("%d / %d", q.n, q.total), 1, 0.82, 0, 1, 1, 1)
            for _, b in ipairs(q.active or {}) do
                local f = FlatOf(b)
                local how
                if f then
                    how = L2("  - counted", "  - contado")
                elseif b.healAvg and q.healHPS then
                    how = string.format(L2("  - counted: %.2f hp/s, measured in your fights", "  - contado: %.2f hp/s, medido nas suas lutas"), q.healHPS)
                elseif b.proc then
                    how = L2("  - listed, not counted (chance not published)", "  - listado, não contado (chance não publicada)")
                else
                    how = L2("  - not in the totals", "  - fora dos totais")
                end
                GameTooltip:AddLine(string.format("(%d) %s|cffa09c92%s|r", b.n, b.text or "", how), 1, 1, 1, true)
            end
            if q.next then
                GameTooltip:AddLine(string.format(L2("next: (%d) %s", "próximo: (%d) %s"), q.next.n, q.next.text or ""), 0.6, 0.6, 0.6, true)
            end
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L2("Counted over the planned set, not what you wear. Flat bonuses (armor, Defense, Stamina, Spirit, HP5) are in the totals and regen above; procs are listed only, except Krol'dok's heal on block once your own fights measured it.",
            "Contado sobre o conjunto planejado, não o que você usa. Bônus fixos (armadura, Defesa, Vigor, Espírito, HP5) estão nos totais e na regen acima; procs só aparecem listados, exceto a cura ao bloquear de Krol'dok quando suas lutas já a mediram."),
            0.6, 0.6, 0.6, true)
        GameTooltip:Show()
    end)
    -- how this set ranks its items (one quiet line)
    page.rankNote = Skin.RoleText(right, "meta")
    page.rankNote:SetPoint("TOPLEFT", right, "TOPLEFT", 0, NOTE_TOP)
    page.rankNote:SetPoint("TOPRIGHT", right, "TOPRIGHT", 0, NOTE_TOP)
    page.rankNote:SetWordWrap(false)
    Skin.HoverText(page.rankNote)

    -- the set as a list: slot, item, where it drops, Spirit / HP5
    local sec = Skin.Section(right, "The set, slot by slot", "O conjunto, espaço por espaço")
    sec:SetPoint("TOPLEFT", right, "TOPLEFT", 0, LIST_TOP)
    sec:SetPoint("BOTTOMRIGHT", right, "BOTTOMRIGHT", 0, LIST_BOTTOM)
    page.setSec = sec
    -- the band's note (swaps, empty slots) is short; its hover says it in full
    sec.noteHover:SetScript("OnEnter", function(self)
        local lines = page.noteLines
        if not lines or #lines == 0 then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        for i, l in ipairs(lines) do
            if i == 1 then GameTooltip:SetText(l, 1, 1, 1, 1, true) else GameTooltip:AddLine(l, 0.85, 0.85, 0.85, true) end
        end
        GameTooltip:Show()
    end)
    page.setList = Skin.List(sec.content, 36, 7, function(parent)
        local r = Skin.ItemRow(parent, 36)
        r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        r.noRightStar = true      -- right-click here undoes a swap; the star button still stars
        r:SetScript("OnEnter", function(self)
            local b = self.entry and page.paper[self.entry.key]
            if b then PaperTooltip(self, b) end
        end)
        r:SetScript("OnLeave", GameTooltip_Hide)
        r:SetScript("OnClick", function(self, mouse)
            local e = self.entry
            if not e then return end
            -- (2.3.1) shift-click links it, ctrl-click tries it on
            if ItemModifiedClick(e.it) then return end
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
            local cr, cg, cb, hx = TRM.API.GetItemQualityColor(it.quality or 1)
            if cr then qr, qg, qb = cr, cg, cb end
            hex = hx or hex
        end
        r.bar:SetValue(0)
        r.icon:SetTexture(it.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        r.icon:SetDesaturated(false)
        r.iconBorder:SetVertexColor(qr, qg, qb, 1)
        -- (2.4.0) a Tier 0 / 0.5 piece carries its tag after the name
        local tier = TRM.Tiers and TRM.Tiers:TagText(it.id)
        -- (2.5.7) one short pre-BiS tag in the rank's colour (no site or person named)
        local tag = GuideTagText(it.id)
        r.left:SetText(string.format("|c%s%s|r%s%s%s", hex, it.name or "?", tier and ("  " .. tier) or "",
            tag and ("  " .. tag) or "", e.mine and "  |TInterface\\Buttons\\UI-CheckBox-Check:12|t" or ""))
        local parts = { "|cffffd100" .. TRM.Translate(e.label) .. "|r" }
        if it.level then parts[#parts + 1] = string.format(L2("lvl %s%d", "nível %s%d"), it.estimated and "~" or "", it.level) end
        if it.source then
            parts[#parts + 1] = "|cffc8a060" .. it.source .. "|r"
        elseif tier then
            parts[#parts + 1] = "|cffc8a060" .. (TRM.Tiers:SourceShort(it.id) or "") .. "|r"
        end
        -- (2.5.7) no list / guide / player names here (user rule): slot - level - where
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
    page.setList:SetAllPoints(sec.content)
    sec:TakeFooter(page.setList)
    -- nothing to list: say why and offer the level 60 plan
    page.setEmpty = Skin.EmptyState(sec.content, nil, nil, {
        { "Plan the level 60 set", "Planejar o conjunto do nível 60", function()
            local g = TRM:BisSettings()
            g.bisLevel60 = true
            if g.bisPreset == "current" then g.bisPreset = "combat" end
            TRM:RefreshBisTab()
        end, "Items up to level 60 instead of your level", "Itens até o nível 60 em vez do seu nível" },
    })
    page.setEmpty:Hide()

    -- what a click does, once for the doll and the list
    page.hint = Skin.HintLine(right, "", "")
    page.hint:SetPoint("BOTTOMLEFT", right, "BOTTOMLEFT", 0, 0)
    page.hint:SetPoint("BOTTOMRIGHT", right, "BOTTOMRIGHT", 0, 0)
    page.hint:SetHeight(HINT_H)

    page:SetScript("OnShow", function() TRM:RefreshBisTab() end)
    return h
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
    local current = g.bisPreset == "current"
    for _, b in ipairs(page.modeBtns) do b:SetSelected(b.key == g.bisPreset) end
    page.weaponSeg:Select(g.bisWeapon)
    local plan60 = g.bisLevel60 and not current
    page.lvlBtn:SetSelected(plan60 and true or false)
    page.header:SetTitle("BiS Set", "Melhor conjunto")

    local set, spi, hp5, mine, hit = TRM:BuildBisSet()
    -- (2.5.7) set bonuses over the planned set, worked out again on every refresh
    local plan = PlanSets(set)
    page.plan = plan
    local fb = plan.flat
    spi, hp5 = spi + fb.spi, hp5 + fb.hp5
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
            page.dressSet = not current and set or nil   -- Current gear: dressed as you are
            if not page.dressHooked then
                page.dressHooked = true
                -- the player model loads in the background: dress it once it is ready
                pcall(model.SetScript, model, "OnModelLoaded", function() DressModel(page) end)
            end
            pcall(model.SetUnit, model, "player")
            DressModel(page)
        end
    end

    -- header: the set and the level it is built for (the level 60 plan says so here)
    local level = UnitLevel("player") or 1
    local sub
    if current then
        sub = string.format(L2("%s  -  level %d", "%s  -  nível %d"), PresetName(g.bisPreset), level)
    elseif plan60 then
        sub = string.format(L2("%s  -  level %d plan (you are %d)", "%s  -  plano do nível %d (você está no %d)"),
            PresetName(g.bisPreset), TRM.BIS_PLAN_LEVEL, level)
    else
        sub = string.format(L2("%s  -  up to level %d", "%s  -  até o nível %d"), PresetName(g.bisPreset), level)
    end
    page.header:SetSubtitle(sub)
    -- Reset swaps: only when there is a swap to undo (it can't be undone itself)
    page.resetBtn:SetText(L2("Reset swaps", "Desfazer trocas"))
    page.resetBtn:SetEnabled(not current and g.bisPicks ~= nil and next(g.bisPicks) ~= nil)

    -- regen with this set, keeping your current buffs and base Spirit
    local cur = TRM:Current()
    local _, gearSpi = TRM:EquippedSpirit()
    local _, gearHP5, buffHP5 = TRM:GetHP5()
    -- (2.5.7) your total Spirit holds the bonuses of the sets you wear: take them
    -- out of the base, the plan adds its own
    local wornPlan = current and plan or PlanSets((TRM:CurrentGearSet()))
    local nonGear = math.max(0, (cur.spirit or 0) - (gearSpi or 0) - wornPlan.flat.spi)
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
    -- (2.3.1) line by line, each short enough for one row; the regen part has its own columns
    local lines = {}
    lines[#lines + 1] = string.format((current and L2("Your gear gives", "O seu equipamento dá") or L2("Set gives", "O conjunto dá")) ..
        L2(" |cffffffff%d Spirit|r, |cffffffff%d HP5|r, ", " |cffffffff%d Espírito|r, |cffffffff%d HP5|r, ") .. "%s", spi, hp5, hitText)
    lines[#lines + 1] = string.format(L2("Total with your buffs: |cffffffff%d Spirit|r, |cffffffff%d HP5|r",
        "Total com seus buffs: |cffffffff%d Espírito|r, |cffffffff%d HP5|r"), nonGear + spi, (buffHP5 or 0) + hp5)
    if TANK_MODES[g.bisMode] then
        local sta, def, armor, bv = 0, 0, 0, 0
        for _, it in pairs(set) do
            sta, def, armor, bv = sta + (it.sta or 0), def + (it.def or 0), armor + (it.armor or 0), bv + (it.blockValue or 0)
        end
        sta, def, armor = sta + fb.sta, def + fb.def, armor + fb.armor      -- (2.5.7) the plan's set bonuses
        lines[#lines + 1] = string.format(L2("Tank: |cffffffff%d Stamina|r, |cffffffff%d Defense|r, |cffffffff%d armor|r, |cffffffff%d block value|r",
            "Tanque: |cffffffff%d Vigor|r, |cffffffff%d Defesa|r, |cffffffff%d armadura|r, |cffffffff%d bloqueio|r"), sta, def, armor, bv)
    end
    for i, fs in ipairs(page.statLines) do fs:SetText(lines[i] or "") end
    -- (2.5.7) "Set bonuses: Heroism 5/8  -  Krol'dok 2/5" (green count = a bonus is on)
    local sp = {}
    for _, q in ipairs(plan.list) do
        sp[#sp + 1] = ShortSet(q.name) .. " " .. ((#q.active > 0) and "|cff6fdc8c" or "|cffa09c92") .. q.n .. "/" .. q.total .. "|r"
    end
    page.setLine:SetText(L2("|cffffd100Set bonuses:|r ", "|cffffd100Bônus de conjunto:|r ")
        .. (#sp > 0 and table.concat(sp, "  -  ") or ("|cffa09c92" .. L2("none in this plan", "nenhum neste plano") .. "|r")))
    -- (2.4.0) no head line: the labels say it ("vs now" in the values)
    page.regenLbl[1]:SetText(L2("Regen in combat:", "Regen em combate:"))
    page.regenLbl[2]:SetText(L2("Regen out of combat:", "Regen fora de combate:"))
    local vsNow = L2("|cffffffff%.1f HP/s|r  (%s vs now)", "|cffffffff%.1f HP/s|r  (%s vs agora)")
    -- (2.5.7) Krol'dok's heal on block only when measured (in "now" too when you wear enough pieces)
    local planCombat, nowCombat = m.combatHPS + plan.procHPS, cur.combatHPS + plan.curProcHPS
    page.regenVal[1]:SetText(string.format(vsNow, planCombat, diff(planCombat, nowCombat)))
    page.regenVal[2]:SetText(string.format(vsNow, m.oocHPS, diff(m.oocHPS, cur.oocHPS)))
    -- (1.9.4) one fixed line: two different rulers
    page.rankNote:SetText(g.bisMode == "goldfarm" and L2("Gold farm: Tank weights, Spirit / HP5 / Defense x2.",
            "Farm de ouro: pesos de tanque, Espírito / HP5 / Defesa x2.")
        or g.bisMode == "raid" and L2("Raid / Dungeon: Tank weights, Spirit / HP5 x0.25.",
            "Raide / Masmorra: pesos de tanque, Espírito / HP5 x0,25.")
        or L2("Ordered by regen (hp/s). Gear finder uses the score.",
            "Ordenado por regen (hp/s). Achar equipamento usa a pontuação."))

    local swapped, missing = 0, 0
    for key in pairs(page.paper) do
        if mine[key] then swapped = swapped + 1 end
        if not set[key] and not (key == "OffHand" and g.bisWeapon == "2h") then missing = missing + 1 end
    end
    local loading = TANK_MODES[g.bisMode] and ((TRM.tankBisPending or 0) + (TRM.tierBisPending or 0)) or 0
    -- the list band: a short count; the hover reads the notes in full
    local note = string.format(L2("Swaps: %d   Empty: %d", "Trocas: %d   Vazios: %d"), swapped, missing)
    if loading > 0 then note = note .. string.format(L2("   Loading %d...", "   Carregando %d..."), loading) end
    page.setSec:SetTitle("The set, slot by slot", "O conjunto, espaço por espaço")
    page.setSec:SetNote(note)
    page.noteLines = {
        string.format(L2("Your swaps: %d   Empty slots: %d", "Trocas: %d   Espaços vazios: %d"), swapped, missing),
        L2("Regen and totals use your current buffs and base Spirit.", "A regen e os totais usam seus buffs e Espírito base atuais."),
    }
    if loading > 0 then
        page.noteLines[#page.noteLines + 1] = string.format(L2("Loading %d tank items from the game...", "Carregando %d itens de tanque do jogo..."), loading)
    end

    -- (2.4.0) Tier 0 / 0.5: owned pieces per set, in the header
    if TRM.Tiers then
        page.tierBtn:SetText(L2("Tier: ", "Tier: ") .. TRM.Tiers:ProgressText())
        page.tierBtn:Show()
    else
        page.tierBtn:Hide()
    end

    local text = ClickHintText(current)
    page.hint:SetText(text)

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
    -- empty: wearing nothing, still loading, or nothing fits these settings
    local e = page.setEmpty
    if #rows == 0 then
        if current then
            e:SetTitle("You wear nothing in these slots", "Você não usa nada nesses espaços")
            e:Set("Put your gear on, or pick a set above to see the best items for each slot.",
                "Vista o seu equipamento, ou escolha um conjunto acima para ver os melhores itens de cada espaço.")
        elseif loading > 0 then
            e:SetTitle("Loading items from the game...", "Carregando itens do jogo...")
            e:Set("The list fills in by itself in a moment.", "A lista se preenche sozinha em instantes.")
        else
            e:SetTitle("No items for this set yet", "Nenhum item para este conjunto ainda")
            e:Set("Nothing in TRC's item lists fits your level and these settings. Try another set, or plan the level 60 set.",
                "Nada nas listas de itens do TRC serve no seu nível com estes ajustes. Tente outro conjunto, ou planeje o conjunto do nível 60.")
        end
        e.buttons[1]:SetShown(not current and not plan60 and loading == 0)
        e:Show()
    else
        e:Hide()
    end
end

function TRM:RefreshBisTab()
    if BK.book and BK.book:IsShown() and BK.book.current == "bis" then
        self:Safe("bis tab", RefreshBis, pages.bis)
    end
end

-- what the window and the other tabs call
BK.BuildBis = BuildBis
BK.RefreshBis = RefreshBis
