-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local Skin = TRM.Skin
local BK = TRM.BookUI
local SuffixRoll, SUFFIX_NAMES, pages = BK.SuffixRoll, BK.SUFFIX_NAMES, BK.pages
local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

-------------------------------------------------------------------------------
-- BiS Set page: a character panel wearing the best item for each slot
-------------------------------------------------------------------------------
-- The doll: six slots down the left edge, eight down the right, three weapons
-- along the foot. SET_ORDER walks them in that order (list rows, dressing).
local PAPER_LEFT = { "Head", "Neck", "Shoulder", "Back", "Chest", "Wrist" }
local PAPER_RIGHT = { "Hands", "Waist", "Legs", "Feet", "Finger0", "Finger1", "Trinket0", "Trinket1" }
local PAPER_FOOT = { "MainHand", "OffHand", "Ranged" }
local SET_ORDER = {}
for _, side in ipairs({ PAPER_LEFT, PAPER_RIGHT, PAPER_FOOT }) do
    for _, key in ipairs(side) do SET_ORDER[#SET_ORDER + 1] = key end
end
-- the weapon keys TRM.Slots does not carry (the game's own slot names)
local SET_LABELS = { MainHand = "Main Hand", OffHand = "Off Hand", Ranged = "Ranged" }

-- Game facts per doll key: the character inventory slot, and the name of the
-- paper doll's empty-slot picture (the back slot borrows the chest one, as the
-- game's own character frame does).
local DOLL_FACTS = {
    Head = { inv = 1, art = "Head" }, Neck = { inv = 2, art = "Neck" },
    Shoulder = { inv = 3, art = "Shoulder" }, Back = { inv = 15, art = "Chest" },
    Chest = { inv = 5, art = "Chest" }, Wrist = { inv = 9, art = "Wrists" },
    Hands = { inv = 10, art = "Hands" }, Waist = { inv = 6, art = "Waist" },
    Legs = { inv = 7, art = "Legs" }, Feet = { inv = 8, art = "Feet" },
    Finger0 = { inv = 11, art = "Finger" }, Finger1 = { inv = 12, art = "Finger" },
    Trinket0 = { inv = 13, art = "Trinket" }, Trinket1 = { inv = 14, art = "Trinket" },
    MainHand = { inv = 16, art = "MainHand" }, OffHand = { inv = 17, art = "SecondaryHand" },
    Ranged = { inv = 18, art = "Ranged" },
}
local function EmptySlotArt(key)
    local f = DOLL_FACTS[key]
    return "Interface\\PaperDoll\\UI-PaperDoll-Slot-" .. (f and f.art or "Chest")
end
local QUESTION_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"

-- r, g, b and "aarrggbb" of an item quality; nothing when the game can't say
local function QualityOf(quality)
    local api = TRM.API and TRM.API.GetItemQualityColor
    if not api then return nil end
    local ok, r, g, b, hex = pcall(api, quality or 1)
    if not ok then return nil end
    return r, g, b, hex
end

-- an hp/s change with one decimal: green up, red down; greyZero shows a
-- change under 0.05 either way as a grey 0.0
local SIGNED_PATTERN = { [true] = "|cff3fe08a+%.1f|r", [false] = "|cffff6d6d%.1f|r" }
local function SignedTenth(v, greyZero)
    if greyZero and v > -0.05 and v < 0.05 then return "|cff9c9c9c0.0|r" end
    return SIGNED_PATTERN[v >= 0]:format(v)
end

-- Opens the tooltip on owner for an item: the game's own tooltip once it has
-- sent the item, else drawStatic(it) writes what TRC knows of it.
local function ItemTipHead(owner, it, drawStatic)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    if not it.static then
        GameTooltip:SetHyperlink("item:" .. it.id)
        return
    end
    drawStatic(it)
end

-- the gear module's slot entry for a doll key (nil for MainHand / OffHand)
local function SlotByKey(key)
    for _, s in ipairs(TRM.Slots or {}) do
        if s.key == key then return s end
    end
    return nil
end

-- The six sets, in button order: { saved key, EN label, EN tip, PT tip }.
-- The labels go through TRM.Translate (Data/Locale.lua holds the PT names).
local BIS_PRESETS = {
    { "goldfarm", "Gold farm", "Solo gold farm, room after room: Spirit, HP5 and Defense count double on top of your Tank weights",
        "Farm de ouro solo, sala após sala: Espírito, HP5 e Defesa contam em dobro sobre os seus pesos de tanque" },
    { "raid", "Raid / Dungeon", "Tanking a group: your Tank weights (Stamina, armor, Defense, avoidance, block); Spirit and HP5 count a quarter. Gear finder's Tank score leaves them out",
        "Tanquear em grupo: os seus pesos de tanque (Vigor, armadura, Defesa, esquiva, bloqueio); Espírito e HP5 contam um quarto. A pontuação Tanque do Achar equipamento os deixa de fora" },
    { "current", "What I wear", "Your equipped items, as the baseline to compare the other sets with",
        "Os seus itens equipados, como base para comparar os outros conjuntos" },
    { "combat", "In-combat regen", "The most health regained while fighting; HP5 is weighed by what it gives in combat",
        "A maior recuperação de vida lutando; o HP5 pesa pelo que rende em combate" },
    { "noepic", "Rares and below", "The most in-combat regen without any epic item",
        "A maior regen em combate sem nenhum item épico" },
    { "hit", "6% hit", "The most in-combat regen that keeps 6% hit, what level 62 dungeon bosses require",
        "A maior regen em combate mantendo 6% de acerto, o que os chefes de masmorra de nível 62 exigem" },
}
local KNOWN_PRESET = {}
for _, d in ipairs(BIS_PRESETS) do KNOWN_PRESET[d[1]] = true end
-- (2.1.0) the tank sets: how much Spirit / HP5 and Defense count against your Tank weights
local TANK_MODES = { goldfarm = { spi = 2, def = 2 }, raid = { spi = 0.25, def = 1 } }
local HIT_GOAL = 6          -- percent: what level 62 dungeon bosses ask of a level 60

-- The BiS keys live in the character's gear table (shared with Gear finder);
-- tidy them on every read so the saved values stay valid.
function TRM:BisSettings()
    local g = self:GearSettings()
    if g.bisWeapon ~= "2h" then g.bisWeapon = "1h" end
    if g.bisPreset == "guide" then g.bisPreset = "raid" end   -- (2.4.3) the 2.4.2 guide button is gone
    if not KNOWN_PRESET[g.bisPreset] then g.bisPreset = "combat" end
    -- derived on every call (older code read them; kept so saved tables stay alike)
    g.bisMode = TANK_MODES[g.bisPreset] and g.bisPreset or "combat"
    g.bisNoEpic = (g.bisPreset == "noepic") or nil
    g.bisHitCap = (g.bisPreset == "hit") and HIT_GOAL or nil
    return g
end

-- The level the set is built for: yours, or 60 with the "Level 60" switch on
-- (plan the endgame set before you get there).
TRM.BIS_PLAN_LEVEL = 60
function TRM:BisLevel()
    local mine = UnitLevel("player") or 1
    if self:BisSettings().bisLevel60 and mine < TRM.BIS_PLAN_LEVEL then
        return TRM.BIS_PLAN_LEVEL
    end
    return mine
end

-- Which item list a doll key reads, and under which key a hand pick is saved
-- (the main hand keeps one pick per weapon setting).
local POOL_OF = { Finger0 = "Finger", Finger1 = "Finger", Trinket0 = "Trinket", Trinket1 = "Trinket", OffHand = "Shield" }
local function PoolOf(key, g)
    if key == "MainHand" then return g.bisWeapon == "2h" and "TwoHand" or "OneHand" end
    return POOL_OF[key] or key
end
local function PickKey(key, g)
    if key == "MainHand" then return "MainHand" .. g.bisWeapon end
    return key
end

-------------------------------------------------------------------------------
-- Ranking. One "ruler" per build holds what every item is measured with, so
-- the model and the weights are read once, not once per item.
-------------------------------------------------------------------------------
local function MakeRuler(g)
    local ruler = { g = g, mode = g.bisMode, level = TRM:BisLevel(), hidden = g.hidden or {} }
    local faction = UnitFactionGroup("player")
    -- the other side's Alterac Valley gear (plain text match on the name)
    ruler.foe = (faction == "Horde" and "Stormpike") or (faction == "Alliance" and "Frostwolf") or nil
    if TANK_MODES[ruler.mode] then
        ruler.tank = TANK_MODES[ruler.mode]
        ruler.tankW = TRM:TankWeights()
        ruler.dpsW = (TRM:Weights().dps or 0)
    else
        -- One HP5 heals 0.2 hp/s; one Spirit heals what the model says in combat
        -- (WoWSims Forever measurements, ~0.09 hp/s for a Troll, so HP5 ~2.2 Spirit).
        -- No Spirit regen in combat (not a Troll): fall back to 2.
        local model = TRM:Model(100, 0)
        local perSpirit = model and model.hpsPerSpiritCombat or 0
        ruler.hp5InSpirit = (perSpirit > 0) and (0.2 / perSpirit) or 2
    end
    return ruler
end

-- how much an item is worth to this ruler
local function Measure(ruler, it)
    if ruler.tank then
        if not ruler.tankW then return TRM:ItemScore(it) end
        local total = (it.dps or 0) * ruler.dpsW
        for stat, weight in pairs(ruler.tankW) do
            if stat ~= "dps" then
                local factor = 1
                if stat == "spi" or stat == "hp5" then
                    factor = ruler.tank.spi
                elseif stat == "def" then
                    factor = ruler.tank.def
                end
                total = total + (it[stat] or 0) * weight * factor
            end
        end
        return total
    end
    -- regen: Spirit, HP5 in Spirit, and a hair of the overall score to settle ties
    return (it.spi or 0) + (it.hp5 or 0) * ruler.hp5InSpirit + 0.001 * TRM:ItemScore(it)
end

-- may this item go in the set at all?
local function Admits(ruler, it)
    local g, lvl = ruler.g, ruler.level
    if ruler.hidden[it.id] or (it.level or 0) > lvl then return false end
    if g.bisNoEpic and (it.quality or 0) >= 4 then return false end
    if TRM:RaidHidden(it) then return false end              -- raid drops are not revealed on Forever
    -- plate from 40 for the regen sets; (2.5.7) the tank sets keep mail
    if it.armorType == "Mail" and lvl >= 40 and not ruler.tank then return false end
    if it.armorType == "Leather" and g.capLeather and lvl >= (TRM.LEATHER_MAX_LEVEL or 40) then return false end
    if not TRM:ItemTypeAllowed(it) then return false end
    if ruler.foe and (it.name or ""):find(ruler.foe, 1, true) then return false end
    local TB = TRM.TankBis
    if TB and TB.WrongFaction and TB:WrongFaction(it.id) then return false end
    return true
end

-- every item that may fill `key`, best first (each carries its bisValue)
local function Gather(ruler, key)
    local g = ruler.g
    if key == "OffHand" and g.bisWeapon == "2h" then return {} end
    local pool = PoolOf(key, g)
    local index = TRM:BuildGearIndex()
    local feeds = { (index and index[pool]) or false }
    -- (2.1.0) the tank sets also try the listed tank items, (2.4.0) and the
    -- slot's Tier 0 / 0.5 pieces; both report how many still load
    if ruler.tank then
        if TRM.TankBis and TRM.TankBis.ForPool then
            local more, waiting = TRM.TankBis:ForPool(pool)
            TRM.tankBisPending = waiting or 0
            feeds[#feeds + 1] = more or false
        end
        if TRM.Tiers and TRM.Tiers.ItemsForPool then
            local more, waiting = TRM.Tiers:ItemsForPool(pool)
            TRM.tierBisPending = (TRM.tierBisPending or 0) + (waiting or 0)
            feeds[#feeds + 1] = more or false
        end
    end
    local out, seen = {}, {}
    for _, feed in ipairs(feeds) do
        if type(feed) == "table" then
            for _, it in ipairs(feed) do
                if it.id and not seen[it.id] then
                    seen[it.id] = true          -- the gear index copy wins
                    if Admits(ruler, it) then
                        it.bisValue = Measure(ruler, it)
                        out[#out + 1] = it
                    end
                end
            end
        end
    end
    table.sort(out, function(a, b)
        if a.bisValue ~= b.bisValue then return a.bisValue > b.bisValue end
        return a.id < b.id
    end)
    return out
end

function TRM:BisCandidates(key)
    return Gather(MakeRuler(self:BisSettings()), key)
end

-- Spirit, HP5 and hit % over a set
local function SetTotals(set)
    local spi, hp5, hit = 0, 0, 0
    for _, it in pairs(set) do
        spi = spi + (it.spi or 0)
        hp5 = hp5 + (it.hp5 or 0)
        hit = hit + (it.hitPct or 0)
    end
    return spi, hp5, hit
end

-- item ID -> gear index entry, rebuilt only when the index is rebuilt
local idMap, idMapOf
local function IndexEntry(id)
    local index = TRM:BuildGearIndex()
    if idMapOf ~= index then
        idMap, idMapOf = {}, index
        for _, list in pairs(index or {}) do
            for _, it in ipairs(list) do
                if it.id and not idMap[it.id] then idMap[it.id] = it end
            end
        end
    end
    return idMap[id]
end

-- What the player wears, in the same shape as a built set.
function TRM:CurrentGearSet()
    local set = {}
    for _, key in ipairs(SET_ORDER) do
        local inv = DOLL_FACTS[key].inv
        local link = GetInventoryItemLink("player", inv)
        local id = type(link) == "string" and tonumber(link:match("item:(%d+)"))
        if id then
            local worn = {}
            for stat, v in pairs(self:LinkStats(link) or {}) do worn[stat] = v end   -- the cache is shared: copy
            local ok, name, _, quality = pcall(TRM.API.GetItemInfo, link)
            if not ok then name, quality = nil, nil end
            local known = IndexEntry(id)
            worn.id, worn.link, worn.name, worn.quality = id, link, name or "?", quality
            worn.icon = GetInventoryItemTexture("player", inv)
            worn.source = (known and known.source) or TRM.SourceFor(id)
            worn.current = true
            set[key] = worn
        end
    end
    local spi, hp5, hit = SetTotals(set)
    return set, spi, hp5, {}, hit
end

-------------------------------------------------------------------------------
-- Hit search (the "6% hit" set): reach the goal giving up the least value; if
-- it can't be reached, take the most hit there is. A walk over hit totals in
-- tenths of a percent (capped at 20%), keeping the best value per total.
-------------------------------------------------------------------------------
local HIT_CEIL = 200
local SOLO_KEYS = { "Head", "Neck", "Shoulder", "Back", "Chest", "Wrist", "Hands", "Waist", "Legs", "Feet", "Ranged", "MainHand", "OffHand" }
local DUO_KEYS = { { "Finger0", "Finger1" }, { "Trinket0", "Trinket1" } }
local PAIR_TOP = 4          -- a pair search tries the 4 best of the slot plus every hit item

local function Tenths(it)
    return it and math.floor((it.hitPct or 0) * 10 + 0.5) or 0
end

local function Option(ruler, a, keyA, b, keyB)
    local opt = { hit = Tenths(a) + Tenths(b), value = 0, keyA = keyA, a = a, keyB = keyB, b = b }
    for _, it in ipairs({ a, b }) do
        if it then
            if not it.bisValue then it.bisValue = Measure(ruler, it) end
            opt.value = opt.value + it.bisValue
        end
    end
    return opt
end

-- the options of one slot searched alone; `banned` = an ID the other slot of
-- its pair holds by hand (a unique ring or trinket can't be worn twice)
local function SoloOptions(ruler, set, mine, lists, key, banned)
    local now = set[key]
    if mine[key] then
        return now and { Option(ruler, now, key) } or nil
    end
    local opts, seen = {}, {}
    if now and now.id ~= banned then
        seen[now.id] = true
        opts[1] = Option(ruler, now, key)
    end
    for _, it in ipairs(lists[key] or {}) do
        if (it.hitPct or 0) > 0 and not seen[it.id] and it.id ~= banned then
            seen[it.id] = true
            opts[#opts + 1] = Option(ruler, it, key)
        end
    end
    return #opts > 0 and opts or nil
end

-- the options of a ring or trinket pair searched together: every two different items
local function DuoOptions(ruler, lists, k0, k1)
    local pickFrom, seen = {}, {}
    for rank, it in ipairs(lists[k0] or {}) do
        if not seen[it.id] and (rank <= PAIR_TOP or (it.hitPct or 0) > 0) then
            seen[it.id] = true
            pickFrom[#pickFrom + 1] = it
        end
    end
    local opts = {}
    for i = 1, #pickFrom - 1 do
        for j = i + 1, #pickFrom do
            opts[#opts + 1] = Option(ruler, pickFrom[i], k0, pickFrom[j], k1)
        end
    end
    if #opts == 0 and pickFrom[1] then opts[1] = Option(ruler, pickFrom[1], k0, nil, k1) end
    return #opts > 0 and opts or nil
end

local function HitSearch(ruler, set, mine, lists)
    local g = ruler.g
    local groups = {}
    local function Add(opts) if opts then groups[#groups + 1] = opts end end
    for _, key in ipairs(SOLO_KEYS) do
        if key ~= "OffHand" or g.bisWeapon ~= "2h" then
            Add(SoloOptions(ruler, set, mine, lists, key))
        end
    end
    for _, duo in ipairs(DUO_KEYS) do
        local k0, k1 = duo[1], duo[2]
        if mine[k0] or mine[k1] then
            -- a hand pick fixes one side: the other side may not reuse its item
            local held0 = mine[k0] and set[k0] and set[k0].id
            local held1 = mine[k1] and set[k1] and set[k1].id
            Add(SoloOptions(ruler, set, mine, lists, k0, held1))
            Add(SoloOptions(ruler, set, mine, lists, k1, held0))
        else
            Add(DuoOptions(ruler, lists, k0, k1))
        end
    end

    -- best value per hit total, and how each total was reached
    local reach = { [0] = 0 }
    local steps = {}
    for gi, opts in ipairs(groups) do
        local nextReach, step = {}, {}
        for total = 0, HIT_CEIL do
            local base = reach[total]
            if base then
                for oi, opt in ipairs(opts) do
                    local t = math.min(HIT_CEIL, total + opt.hit)
                    local v = base + opt.value
                    if nextReach[t] == nil or v > nextReach[t] then
                        nextReach[t], step[t] = v, { total, oi }
                    end
                end
            end
        end
        reach, steps[gi] = nextReach, step
    end

    -- the best value at or over the goal, else the highest total reached
    local goal = (g.bisHitCap or HIT_GOAL) * 10
    local finish, top
    for total = goal, HIT_CEIL do
        if reach[total] and (top == nil or reach[total] > top) then finish, top = total, reach[total] end
    end
    if not finish then
        for total = HIT_CEIL, 0, -1 do
            if reach[total] then finish = total break end
        end
    end
    if not finish then return end

    -- walk back and put the chosen items in
    for gi = #groups, 1, -1 do
        local s = steps[gi][finish]
        if not s then return end
        local opt = groups[gi][s[2]]
        set[opt.keyA] = opt.a
        if opt.keyB then set[opt.keyB] = opt.b end
        finish = s[1]
    end
end

function TRM:ApplyHitCap(set, mine, g, lists)
    local ruler = MakeRuler(g or self:BisSettings())
    if not lists then
        lists = {}
        for _, key in ipairs(SET_ORDER) do lists[key] = Gather(ruler, key) end
    end
    HitSearch(ruler, set, mine or {}, lists)
end

-- The set for the chosen preset. Returns set, Spirit, HP5, hand picks, hit %.
-- (Spirit Watch reads the first value: slot -> item table with .id.)
-- the saved hand picks (made on first use)
local function PicksOf(settings)
    local picks = settings.bisPicks
    if picks == nil then
        picks = {}
        settings.bisPicks = picks
    end
    return picks
end

function TRM:BuildBisSet()
    self.tierBisPending = 0
    local g = self:BisSettings()
    local wearing = g.bisPreset == "current"
    if wearing then return self:CurrentGearSet() end
    local picks = PicksOf(g)
    local ruler = MakeRuler(g)
    local set, mine, lists = {}, {}, {}

    -- the saved hand pick for a key, if it is still a candidate
    local function HandPick(key)
        local want = picks[PickKey(key, g)]
        if not want then return nil end
        for _, it in ipairs(lists[key]) do
            if it.id == want then return it end
        end
        return nil
    end
    local function FirstOther(key, avoid)
        for _, it in ipairs(lists[key]) do
            if it.id ~= avoid then return it end
        end
        return nil
    end

    for _, key in ipairs(SET_ORDER) do
        if key ~= "OffHand" or g.bisWeapon ~= "2h" then lists[key] = Gather(ruler, key) end
    end
    -- single slots: the hand pick, else the best
    for _, key in ipairs(SOLO_KEYS) do
        if lists[key] then
            local hand = HandPick(key)
            if hand then mine[key] = true end
            set[key] = hand or lists[key][1]
        end
    end
    -- rings and trinkets: hand picks first, then the free side skips the other
    -- side's item (the same unique item twice only when both are picked by hand)
    for _, duo in ipairs(DUO_KEYS) do
        local k0, k1 = duo[1], duo[2]
        local h0, h1 = HandPick(k0), HandPick(k1)
        if h0 then set[k0], mine[k0] = h0, true end
        if h1 then set[k1], mine[k1] = h1, true end
        if not h0 then set[k0] = FirstOther(k0, h1 and h1.id) end
        if not h1 then set[k1] = FirstOther(k1, set[k0] and set[k0].id) end
    end

    if g.bisHitCap then HitSearch(ruler, set, mine, lists) end
    local spi, hp5, hit = SetTotals(set)
    return set, spi, hp5, mine, hit
end

-- A hand pick for a doll slot (nil = back to automatic).
function TRM:SetBisPick(key, id)
    local settings = self:BisSettings()
    PicksOf(settings)[PickKey(key, settings)] = id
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

local PICKER_NAME = "TrollRegenCompanionBisPicker"

local function CreatePicker()
    local listH = PICK_ROWS * 22 - 4
    local p = Skin.Panel(PICKER_NAME, UIParent, PICK_W, listH - PICK_LIST_TOP + Skin.GAP + Skin.ROW_S + 10, 0.97)
    p:Hide()
    UISpecialFrames[#UISpecialFrames + 1] = PICKER_NAME      -- Escape closes it
    p:SetFrameStrata("DIALOG")
    p:EnableMouse(true)
    p:SetClampedToScreen(true)
    BK.picker = p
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
    -- the game has not sent this one yet: its name, in rare blue
    local function StaticPickName(it)
        GameTooltip:SetText(it.name or "?", 0, 0.44, 0.87)
    end
    -- hover on a candidate: the item, then what it does to the plan's item sets
    local function CandidateTip(row)
        local cand = row.item
        if cand == nil then return end
        ItemTipHead(row, cand, StaticPickName)
        if cand.source then
            GameTooltip:AddDoubleLine(L2("Where from", "Origem"), TRM.Translate(cand.source), 1, 0.82, 0, 1, 1, 1)
        end
        if TRM.Tiers then TRM.Tiers:AddTooltip(cand.id) end     -- (2.4.0)
        -- (2.5.7) its set, counted over the plan with this item in the slot
        local plan = pages.bis and pages.bis.plan
        local si = SetInfoOf(cand)
        local cur = p.current
        local curSi = cur and cur.id ~= cand.id and SetInfoOf(cur)
        if si then
            local q = plan and plan.by[si.name]
            local now = q and q.n or 0
            local after = now + 1 - ((curSi and curSi.name == si.name) and 1 or 0)
            if cur and cur.id == cand.id then after = now end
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
    end
    -- a plain click takes the candidate for the slot and closes the picker
    local function CandidateClick(row)
        local cand = row.item
        if not cand or ItemModifiedClick(cand) then return end
        TRM:SetBisPick(p.key, cand.id)
        p:Hide()
    end
    p.list = Skin.List(p, 18, PICK_ROWS, function(parent)
        local r = Skin.BarRow(parent, 18)
        r:SetScript("OnClick", CandidateClick)
        r:SetScript("OnEnter", CandidateTip)
        r:SetScript("OnLeave", GameTooltip_Hide)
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
        -- the name in its quality colour, the icon inline, a tick on the item now in the slot
        local _, _, _, code = QualityOf(it.quality)
        local hex = type(code) == "string" and code or "ffffffff"
        local icon = it.icon and ("|T" .. tostring(it.icon) .. ":14:14:0:0:64:64:5:59:5:59|t ") or ""
        local mark = (cur and cur.id == it.id) and "|TInterface\\RaidFrame\\ReadyCheck-Ready:12|t " or ""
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
        r.left:SetText(string.format("%s%s|c%s%s|r%s%s", mark, icon, hex, it.name or "?", tag and (" " .. tag) or "", src))
        local st = {}
        -- (1.9.4) readable units instead of "12s 5h"
        if it.spi > 0 then st[#st + 1] = it.spi .. L2(" Spi", " Esp") end
        if it.hp5 > 0 then st[#st + 1] = it.hp5 .. " HP5" end
        if TANK_MODES[TRM:BisSettings().bisMode] then      -- (2.1.0)
            if (it.sta or 0) > 0 then st[#st + 1] = "|cffd0c8b0" .. it.sta .. L2(" Sta", " Vig") .. "|r" end
            if (it.def or 0) > 0 then st[#st + 1] = "|cffd0c8b0" .. it.def .. L2(" Def", " Def") .. "|r" end
        end
        r.stats:SetText("|cff3fe08a" .. table.concat(st, "  ") .. "|r")
        r.right:SetText(SignedTenth(dc, true) .. " / " .. SignedTenth(dr, true))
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
    p.title:SetText(TRM.Translate(button.label or button.key) .. L2(": choose an item", ": escolha um item"))
    p.list.offset = 0
    FillPicker(p)
    BK.picker:ClearAllPoints()
    BK.picker:SetPoint("TOPLEFT", button, "TOPRIGHT", 6, 0)
    BK.picker:Show()
end

-- The green Spirit items (random suffixes) a slot rolls at the plan level, on the slot tooltips.
local function AddSuffixLine(key)
    local opts = TRM:BisSettings()
    -- a two-hander rolls on the main hand key as "TwoHand"
    local rollKey = key
    if opts.bisWeapon == "2h" and key == "MainHand" then rollKey = "TwoHand" end
    local roll = SuffixRoll(rollKey, TRM:BisLevel())
    if not roll then return end
    local atLevel = L2("your level", "seu nível")
    if opts.bisLevel60 then atLevel = L2("level ", "nível ") .. TRM.BIS_PLAN_LEVEL end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L2("|cffffd100Spirit suffixes:|r ", "|cffffd100Sufixos de Espírito:|r ") .. TRM.Translate(SUFFIX_NAMES), 1, 1, 1, true)
    GameTooltip:AddLine("|cff3fe08a" .. roll .. L2(" Spirit|r on this slot at ", " de Espírito|r neste espaço no ") .. atLevel, 1, 1, 1)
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
-- a doll item the game has not sent yet: its name in rare blue, Spirit, HP5
local function StaticDollLines(it)
    GameTooltip:AddLine(it.name, 0, 0.44, 0.87)
    if it.spi > 0 then GameTooltip:AddLine("+" .. it.spi .. L2(" Spirit", " de Espírito"), 1, 1, 1) end
    if it.hp5 > 0 then GameTooltip:AddLine(string.format(L2("Equip: Restores %s health per 5 sec.", "Equipado: Restaura %s de vida a cada 5 segundos."), it.hp5), 0.12, 1, 0) end
end

-- the lines of a slot with no item in the set
local function EmptySlotLines(b, current)
    GameTooltip:AddLine(TRM.Translate(b.label or ""), 1, 1, 1)
    local none = L2("No item known for this slot at your level so far.", "Nenhum item conhecido para este espaço no seu nível até agora.")
    if TRM:BisSettings().bisLevel60 then
        none = L2("No item known for this slot at level 60 so far.", "Nenhum item conhecido para este espaço no nível 60 até agora.")
    end
    GameTooltip:AddLine(none, 0.7, 0.7, 0.7, true)
    AddSuffixLine(b.key)
    if current then return end
    GameTooltip:AddLine(" ")
    Skin.AddClickHint(GameTooltip, "Click: see the options", "Clique: ver as opções")
end

-- the lines of a slot holding an item: the item, where from, its tier and
-- planned set, the suffix rolls, what a click does
local function FilledSlotLines(owner, b, it, current)
    ItemTipHead(owner, it, StaticDollLines)
    GameTooltip:AddLine(" ")
    if it.source then GameTooltip:AddDoubleLine(L2("Where from", "Origem"), TRM.Translate(it.source), 1, 0.82, 0, 1, 1, 1) end
    -- (2.4.0) a Tier 0 / 0.5 piece: its set and where it comes from
    local Tiers = TRM.Tiers
    if Tiers and Tiers:Piece(it.id) then Tiers:AddTooltip(it.id) end
    -- (2.5.7) its item set counted over this plan (the lines above are vs what you wear)
    AddPlanSetLine(pages.bis and pages.bis.plan, b.key)
    AddSuffixLine(b.key)
    -- (1.9.4) with Current gear a plain click does nothing: the hint says why
    local hint = ClickHintText(current)
    GameTooltip:AddLine(" ")
    Skin.AddClickHint(GameTooltip, hint, hint)
end

local function PaperTooltip(owner, b)
    local slot = b or owner
    local current = TRM:BisSettings().bisPreset == "current"
    if slot.item then
        FilledSlotLines(owner, slot, slot.item, current)
    else
        GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
        EmptySlotLines(slot, current)
    end
    GameTooltip:Show()
end

-- One click on a doll slot or on its line in the list. Shift / Ctrl link or
-- try the item on; with your own gear plain clicks rest; else right-click
-- goes back to automatic and left-click opens the picker (a second click on
-- the same slot closes it).
local function SlotAction(key, slotBtn, it, mouse)
    if ItemModifiedClick(it) then return end
    if TRM:BisSettings().bisPreset == "current" then return end
    local undo = mouse == "RightButton"
    if undo then
        TRM:SetBisPick(key, nil)
        return
    end
    OpenPicker(slotBtn)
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
    -- (2.4.0) the slots click as their list lines do (SlotAction)
    local function DollSlotClick(slotBtn, mouse) SlotAction(slotBtn.key, slotBtn, slotBtn.item, mouse) end
    local function DollSlotEnter(slotBtn) PaperTooltip(slotBtn) end
    local function MakeSlot(key, label)
        local b = Skin.Icon(doll, ICON)
        b.label = label
        b.key = key
        b:SetScript("OnClick", DollSlotClick)
        b:SetScript("OnEnter", DollSlotEnter)
        b:SetScript("OnLeave", GameTooltip_Hide)
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        -- the frame is a plain white square, tinted per item quality on refresh
        b.border:SetTexture(Skin.FLAT)
        b.border:SetVertexColor(0, 0, 0, 1)
        -- a small tick at the top-right corner: this slot holds your own pick
        b.pickMark = b:CreateTexture(nil, "OVERLAY")
        b.pickMark:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
        b.pickMark:SetSize(12, 12)
        b.pickMark:SetPoint("TOPRIGHT", b, "TOPRIGHT", 4, 4)
        b.pickMark:Hide()
        b.tex:SetTexture(EmptySlotArt(key))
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
        -- (2.3.1) the same click as the doll slot it stands for
        r:SetScript("OnClick", function(self, mouse)
            local e = self.entry
            if e then SlotAction(e.key, page.paper[e.key], e.it, mouse) end
        end)
        return r
    end, function(r, e)
        local it = e.it
        r.entry = e
        r.bar:SetValue(0)
        r:SetStar(it.id)
        local cr, cg, cb, hex = QualityOf(it.quality)
        if not cr then cr, cg, cb = 1, 1, 1 end
        r.iconBorder:SetVertexColor(cr, cg, cb, 1)
        r.icon:SetDesaturated(false)
        r.icon:SetTexture(it.icon or QUESTION_ICON)
        hex = hex or "ffffffff"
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
        if TANK_MODES[TRM:BisSettings().bisMode] then      -- (2.1.0) (2.8.0) the tank stats first
            if (it.sta or 0) > 0 then st[#st + 1] = "|cffd0c8b0" .. it.sta .. L2(" sta", " vig") .. "|r" end
            if (it.def or 0) > 0 then st[#st + 1] = "|cffd0c8b0" .. it.def .. " def|r" end
        end
        -- each part carries its own colour (a "|r" ends any colour, not just its own)
        if (it.spi or 0) > 0 then st[#st + 1] = "|cff3fe08a" .. it.spi .. L2(" spi", " de Espírito") .. "|r" end
        if (it.hp5 or 0) > 0 then st[#st + 1] = "|cff3fe08a" .. it.hp5 .. " hp5|r" end
        if (it.hitPct or 0) > 0 then st[#st + 1] = "|cff3fe08a" .. it.hitPct .. L2("% hit", "% de acerto") .. "|r" end
        r.right:SetText(#st > 0 and table.concat(st, "  ") or "|cff3fe08a-|r")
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

-- One doll slot: its item's icon in a frame of the item's quality colour (the
-- empty-slot picture in black when there is none), a tick when it is your own
-- pick, dimmed when unused, and a Tier 0 / 0.5 tag on the icon (2.4.0).
local function PaintDollSlot(b, key, it, picked, unused)
    b.item = it
    b:SetAlpha(unused and 0.35 or 1)
    b.pickMark:SetShown(picked)
    b.tex:SetDesaturated(false)
    if it == nil then
        b.border:SetVertexColor(0, 0, 0, 1)
        b.tex:SetTexture(EmptySlotArt(key))
    else
        local qr, qg, qb = QualityOf(it.quality)
        if qr then
            b.border:SetVertexColor(qr, qg, qb, 1)
        else
            b.border:SetVertexColor(0.3, 0.3, 0.3, 1)
        end
        b.tex:SetTexture(it.icon or QUESTION_ICON)
    end
    local Tiers = TRM.Tiers
    local piece = it and Tiers and Tiers:Piece(it.id)
    local tagged = piece and true or false
    if tagged then
        local short = piece.set.key == "t0" and "T0" or "T0.5"
        b.tierText:SetText("|c" .. piece.set.color .. short .. "|r")
    end
    b.tierText:SetShown(tagged)
    b.tierBand:SetShown(tagged)
end

-- the hit line: your hit %, against the target when the set aims at one
local function HitText(hit, cap)
    if not cap then
        return string.format(L2("|cffffffff%.1f%% hit|r", "|cffffffff%.1f%% acerto|r"), hit)
    end
    local reached = hit + 0.001 >= cap
    local colour, tail = "|cffff6d6d", L2(", out of reach", ", fora do alcance")
    if reached then colour, tail = "|cff3fe08a", "" end
    return string.format(L2("%s%.1f%% hit|r (target %d%%%s)", "%s%.1f%% acerto|r (meta %d%%%s)"), colour, hit, cap, tail)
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
    -- the doll (PaintDollSlot), counting your swaps and the empty slots on the
    -- way (an off hand under a two-hander is not empty, only unused)
    local twoHander = g.bisWeapon == "2h"
    local tally = { swapped = 0, missing = 0 }
    for key, b in pairs(page.paper) do
        local it = set[key]
        local picked = mine[key] and true or false
        local unused = twoHander and key == "OffHand"
        PaintDollSlot(b, key, it, picked, unused)
        if picked then tally.swapped = tally.swapped + 1 end
        if it == nil and not unused then tally.missing = tally.missing + 1 end
    end

    -- the character wearing the set: dressed again only when the set changes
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
    -- (2.5.7) your total Spirit holds the bonuses of the sets you wear: take them
    -- out of the base, the plan adds its own
    local cur = TRM:Current()
    local gearSpi = select(2, TRM:EquippedSpirit()) or 0
    local buffHP5 = select(3, TRM:GetHP5()) or 0
    local wornSet = current and set or TRM:CurrentGearSet()
    local wornPlan = current and plan or PlanSets(wornSet)
    local nonGear = math.max(0, (cur.spirit or 0) - gearSpi - wornPlan.flat.spi)
    -- level 60 plan: the formula is measured at 60, so leave out the
    -- calibration from your resting ticks at your current level
    local m = TRM:Model(nonGear + spi, buffHP5 + hp5, plan60)
    local hitText = HitText(hit, g.bisHitCap)
    -- (2.1.0) the tank sets: what the set gives a tank
    -- (2.3.1) line by line, each short enough for one row; the regen part has its own columns
    local lines = {}
    if TANK_MODES[g.bisMode] then
        -- (2.8.0) the tank sets lead with tank: totals, then avoidance and your
        -- Defense skill, then Spirit / HP5 in one line (each short; hover reads it all)
        local sta, def, armor, bv, dodge, parry, block = 0, 0, 0, 0, 0, 0, 0
        for _, it in pairs(set) do
            sta, def, armor, bv = sta + (it.sta or 0), def + (it.def or 0), armor + (it.armor or 0), bv + (it.blockValue or 0)
            dodge, parry, block = dodge + (it.dodgePct or 0), parry + (it.parryPct or 0), block + (it.blockPct or 0)
        end
        sta, def, armor = sta + fb.sta, def + fb.def, armor + fb.armor      -- (2.5.7) the plan's set bonuses
        lines[#lines + 1] = string.format(L2("Tank: |cffffffff%d Stamina|r, |cffffffff%d Defense|r, |cffffffff%d armor|r, |cffffffff%d block value|r",
            "Tanque: |cffffffff%d Vigor|r, |cffffffff%d Defesa|r, |cffffffff%d armadura|r, |cffffffff%d bloqueio|r"), sta, def, armor, bv)
        local avoid = string.format(L2("|cffffffff+%.1f%%|r dodge, |cffffffff+%.1f%%|r parry, |cffffffff+%.1f%%|r block",
            "|cffffffff+%.1f%%|r esquiva, |cffffffff+%.1f%%|r aparar, |cffffffff+%.1f%%|r bloqueio"), dodge, parry, block)
        -- your Defense skill now, and with the set: now - what you wear + what the set has
        local now = TRM.TankStatsNow and TRM:TankStatsNow().def
        if now then
            local wornDef = wornPlan.flat.def or 0
            for _, it in pairs(wornSet) do wornDef = wornDef + (it.def or 0) end
            local with = now - wornDef + def
            if current or with == now then
                avoid = avoid .. string.format(L2("  -  Defense |cffffffff%d|r", "  -  Defesa |cffffffff%d|r"), now)
            else
                avoid = avoid .. string.format(L2("  -  Defense %d -> |cffffffff%d|r", "  -  Defesa %d -> |cffffffff%d|r"), now, with)
            end
        end
        lines[#lines + 1] = avoid
        lines[#lines + 1] = string.format(L2("|cffffffff%d Spirit|r, |cffffffff%d HP5|r (|cffffffff%d|r / |cffffffff%d|r with buffs), ",
            "|cffffffff%d Espírito|r, |cffffffff%d HP5|r (|cffffffff%d|r / |cffffffff%d|r c/ buffs), ") .. "%s",
            spi, hp5, nonGear + spi, buffHP5 + hp5, hitText)
    else
        lines[#lines + 1] = string.format((current and L2("Your gear gives", "O seu equipamento dá") or L2("Set gives", "O conjunto dá")) ..
            L2(" |cffffffff%d Spirit|r, |cffffffff%d HP5|r, ", " |cffffffff%d Espírito|r, |cffffffff%d HP5|r, ") .. "%s", spi, hp5, hitText)
        lines[#lines + 1] = string.format(L2("Total with your buffs: |cffffffff%d Spirit|r, |cffffffff%d HP5|r",
            "Total com seus buffs: |cffffffff%d Espírito|r, |cffffffff%d HP5|r"), nonGear + spi, buffHP5 + hp5)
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
    page.regenVal[1]:SetText(string.format(vsNow, planCombat, SignedTenth(planCombat - nowCombat)))
    page.regenVal[2]:SetText(string.format(vsNow, m.oocHPS, SignedTenth(m.oocHPS - cur.oocHPS)))
    -- (1.9.4) one fixed line: two different rulers
    page.rankNote:SetText(g.bisMode == "goldfarm" and L2("Gold farm: Tank weights, Spirit / HP5 / Defense x2.",
            "Farm de ouro: pesos de tanque, Espírito / HP5 / Defesa x2.")
        or g.bisMode == "raid" and L2("Raid / Dungeon: Tank weights, Spirit / HP5 x0.25 (Gear finder's Tank score: x0).",
            "Raide / Masmorra: pesos de tanque, Espírito / HP5 x0,25 (pontuação Tanque do Achar equipamento: x0).")
        or L2("Ordered by regen (hp/s). Gear finder uses the score.",
            "Ordenado por regen (hp/s). Achar equipamento usa a pontuação."))

    local swapped, missing = tally.swapped, tally.missing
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

-- Repaint the BiS page, and only while the window has it open.
function TRM:RefreshBisTab()
    local win = BK.book
    if not (win and win:IsShown()) or win.current ~= "bis" or not pages.bis then return end
    self:Safe("BiS tab", RefreshBis, pages.bis)
end

-- what the window and the other tabs call
BK.BuildBis = BuildBis
BK.RefreshBis = RefreshBis
