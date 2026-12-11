-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local ADDON_NAME, TRM = ...
_G.TrollRegenCompanion = TRM
local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

TRM.version = "2.8.0"
TRM.color = "|cff3fe08a"         -- mint green: the add-on name in chat
TRM.MAX_PULLS = 100              -- fights kept in the character's log

-- Shared registries. Several files touch them, so never replace one.
TRM.memCaches = TRM.memCaches or {}     -- display name -> { get table, empty it } (Optimize.lua)
TRM.memMarks = TRM.memMarks or {}       -- { label, KB } taken while files load (Data/Guide.lua starts it)
TRM.loadedFiles = TRM.loadedFiles or {} -- path -> true, written on each file's last line

-------------------------------------------------------------------------------
-- Game API bridges. Old clients have the plain globals, newer ones moved them
-- under C_Item. Nothing is written back into the game's own globals.
-------------------------------------------------------------------------------
local function ItemApi(fnName)
    local plain = _G[fnName]
    if type(plain) == "function" then return plain end
    local moved = _G.C_Item and _G.C_Item[fnName]
    if type(moved) == "function" then return moved end
    return nil
end

TRM.API = {
    GetItemInfo = ItemApi("GetItemInfo"),
    GetItemStats = ItemApi("GetItemStats"),
    GetItemQualityColor = ItemApi("GetItemQualityColor"),
}

-------------------------------------------------------------------------------
-- Guards for values the client may protect ("secret" values in combat).
-------------------------------------------------------------------------------
local function IsHidden(v)
    return issecretvalue ~= nil and issecretvalue(v) and true or false
end

local function TouchNumber(x)
    local y = x + 0
    return y == y or y ~= y
end

function TRM.IsNumber(v)
    if type(v) ~= "number" or IsHidden(v) then return false end
    return (pcall(TouchNumber, v))
end

-- Buffs can't be read while you fight on this client.
function TRM.CanReadAuras()
    if InCombatLockdown and InCombatLockdown() then return false end
    if UnitAffectingCombat and UnitAffectingCombat("player") then return false end
    return true
end

-- Helpful aura number `index` on you: name, icon, duration, expirationTime,
-- spellId, auraInstanceID (nil when there is none or it can't be read).
function TRM.GetBuff(index)
    local auraApi = C_UnitAuras
    if auraApi and auraApi.GetAuraDataByIndex then
        local ok, aura = pcall(auraApi.GetAuraDataByIndex, "player", index, "HELPFUL")
        if not ok or type(aura) ~= "table" then return nil end
        return aura.name, aura.icon, aura.duration, aura.expirationTime, aura.spellId, aura.auraInstanceID
    end
    if UnitBuff then
        local ok, name, icon, _, _, duration, expires, _, _, _, spellId = pcall(UnitBuff, "player", index)
        if not ok then return nil end
        return name, icon, duration, expires, spellId, nil
    end
    return nil
end

local function ReadUnitNumber(fn)
    if not fn then return nil end
    local ok, v = pcall(fn, "player")
    if ok and TRM.IsNumber(v) then return v end
    return nil
end

-- Current and max health, or nil, nil when the game hides them.
function TRM.Health()
    local now, top = ReadUnitNumber(UnitHealth), ReadUnitNumber(UnitHealthMax)
    if now and top then return now, top end
    return nil, nil
end

-------------------------------------------------------------------------------
-- Item-name filters for the gear scanner: test, placeholder and NPC items.
-------------------------------------------------------------------------------
local FAKE_WORDS = { test = true, qa = true, dep = true, old = true, dnd = true }
local FAKE_PIECES = { "deprecated", "placeholder", "[ph]", "(ph)", "unused", "dummy", "(old)", "debug",
    "do not use", "(dnd)", "template" }
local FAKE_STARTS = { "monster -", "npc ", "zz", "[", "dev " }

local function BeginsWith(text, head)
    return text:sub(1, #head) == head
end

function TRM.IsFakeItem(name)
    if type(name) ~= "string" or name == "" then return true end
    local low = name:lower()
    -- letter runs are the words: "test2" gives the word "test"
    for word in low:gmatch("%a+") do
        if FAKE_WORDS[word] then return true end
    end
    for _, piece in ipairs(FAKE_PIECES) do
        if low:find(piece, 1, true) then return true end
    end
    for _, head in ipairs(FAKE_STARTS) do
        if BeginsWith(low, head) then return true end
    end
    if low:match("^%a+ %d+$") or low:match("^%d+ ") then return true end
    return false
end

-- Two real items that are no use to a warrior (public guide data).
function TRM.IsExcludedItem(name)
    if type(name) ~= "string" then return false end
    local low = name:lower()
    if BeginsWith(low, "lei of") and low:find("lil", 7, true) then return true end
    return BeginsWith(low, "hyper deluxe sniper rifle")
end

-------------------------------------------------------------------------------
-- Class restriction from the item tooltip ("Classes: ..." line).
-------------------------------------------------------------------------------
local classVerdicts = {}
TRM.memCaches["Warrior class check"] = { function() return classVerdicts end, function() wipe(classVerdicts) end }

local classLineMatcher
local function ClassLineMatcher()
    if not classLineMatcher then
        local shown = ITEM_CLASSES_ALLOWED or "Classes: %s"
        local safe = shown:gsub("[%^%$%(%)%.%[%]%*%+%-%?%%]", "%%%0")
        classLineMatcher = "^" .. safe:gsub("%%%%s", "(.+)") .. "$"
    end
    return classLineMatcher
end

function TRM.WarriorAllowed(itemID)
    local tipApi = C_TooltipInfo
    if not (tipApi and tipApi.GetItemByID) then return true end
    local known = classVerdicts[itemID]
    if known ~= nil then return known end
    local ok, data = pcall(tipApi.GetItemByID, itemID)
    local lines = ok and type(data) == "table" and data.lines
    if type(lines) ~= "table" or #lines == 0 then return true end   -- not loaded yet: ask later
    local verdict = true
    local matcher = ClassLineMatcher()
    for _, line in ipairs(lines) do
        local text = type(line) == "table" and line.leftText
        if type(text) == "string" and not IsHidden(text) then
            local classes = text:match(matcher)
            if classes then
                local warrior = (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE.WARRIOR) or "Warrior"
                verdict = classes:find(warrior, 1, true) ~= nil
                break
            end
        end
    end
    classVerdicts[itemID] = verdict
    return verdict
end

-------------------------------------------------------------------------------
-- Chat and error isolation
-------------------------------------------------------------------------------
local CHAT_TAG = TRM.color .. "Troll Warrior Companion|r:"

function TRM:Print(...)
    print(CHAT_TAG, ...)
end

-- Runs fn(...) protected; one chat line per label and session on failure.
local failedOnce = {}
function TRM:Safe(label, fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then
        local tag = tostring(label)
        if not failedOnce[tag] then
            failedOnce[tag] = true
            TRM:Print("|cffff6d6d" .. tag .. L2(" failed:", " falhou:") .. "|r " .. tostring(err))
        end
    end
    return ok
end

-------------------------------------------------------------------------------
-- Account settings and their first values. A saved false or 0 is kept.
-------------------------------------------------------------------------------
local SETTING_DEFAULTS = {
    -- floating regen window
    hudShown = true, locked = false, scale = 1, alpha = 0.85,
    lightMode = true,          -- panels refresh once a second out of combat (4/s in combat)
    showBuffStrip = true,
    showOptional = false,      -- optional buff categories
    -- fights and the regen formula
    minPullSeconds = 3, trollBonus = 1.2, combatFraction = 0.2,
    -- gear lists and tooltips
    estimateQuestLevel = true, showSuffixHints = true,
    tipUpgrade = true, tipPrice = true, chatAlert = true,
    -- auction keys: Spirit Watch reads the first four once when it migrates
    ahUseOther = true, ahAhead = false, ahMaxPrice = 0, ahDealPct = 40,
    ahScanner = "self", ahButton = true, ahSort = "value",
}

local function FillMissing(saved, defaults)
    for key, value in pairs(defaults) do
        if saved[key] == nil then saved[key] = value end
    end
end

local function Settings()
    return TRM.db or SETTING_DEFAULTS
end

local function FreshSession()
    return { pulls = 0, time = 0, effective = 0, potential = 0, started = time() }
end

-------------------------------------------------------------------------------
-- Formatting
-------------------------------------------------------------------------------
-- 5 -> "0:05", 75.4 -> "1:15", 3725 -> "1:02:05"
function TRM.FormatTime(seconds)
    local total = math.floor((tonumber(seconds) or 0) + 0.5)
    if total < 0 then total = 0 end
    local hours = math.floor(total / 3600)
    local minutes = math.floor(total / 60) % 60
    local secs = total % 60
    if hours > 0 then
        return string.format("%d:%02d:%02d", hours, minutes, secs)
    end
    return string.format("%d:%02d", minutes, secs)
end

-- 123456 -> "123k", 12345 -> "12.3k", 9999.4 -> "9999"
function TRM.FormatNumber(n)
    n = tonumber(n) or 0
    if n >= 100000 then return string.format("%.0fk", n / 1000) end
    if n >= 10000 then return string.format("%.1fk", n / 1000) end
    return string.format("%d", math.floor(n + 0.5))
end

-------------------------------------------------------------------------------
-- Regen inputs: Spirit and HP5
-------------------------------------------------------------------------------
-- Last Spirit the client let us see (it can hide stats mid-fight).
local lastSpirit = { effective = 0, base = 0, bonus = 0, malus = 0 }

-- Keeps a fresh reading only when its numbers can be used.
local function KeepSpiritReading(base, effective, bonus, malus)
    local isNum = TRM.IsNumber
    bonus = bonus or 0
    if not (isNum(base) and isNum(effective) and isNum(bonus)) then return end
    lastSpirit.base, lastSpirit.effective = base, effective
    lastSpirit.bonus = bonus
    lastSpirit.malus = isNum(malus) and malus or 0
end

function TRM:GetSpirit()
    local ok, base, effective, bonus, malus = pcall(UnitStat, "player", 5)
    if ok then KeepSpiritReading(base, effective, bonus, malus) end
    local s = lastSpirit
    return s.effective, s.base, s.bonus, s.malus
end

-- HP5 of the four Troll's Blood elixir buffs (game data).
local ELIXIR_HP5 = { [3219] = 2, [3222] = 6, [3223] = 12, [24361] = 20 }

-- Gear HP5 is summed again at most every 10 s (item data may still be
-- arriving at login) or right after gear / level changes.
local gearHP5, gearHP5Time

local function ForgetGearHP5()
    gearHP5, gearHP5Time = nil, nil
end

local function SlotHP5(link)
    if TRM.LinkStats then
        local st = TRM:LinkStats(link)
        return st and st.hp5 or 0
    end
    local st = TRM.API.GetItemStats(link)
    if not st then return 0 end
    return st.ITEM_MOD_HEALTH_REGEN_SHORT or st.ITEM_MOD_HEALTH_REGENERATION_SHORT or st.ITEM_MOD_HEALTH_REGEN or 0
end

local function WornHP5()
    local total = 0
    for slot = 1, 18 do
        local link = GetInventoryItemLink("player", slot)
        if link then total = total + SlotHP5(link) end
    end
    return total
end

local function AuraHP5()
    local total = 0
    for i = 1, 40 do
        local name, _, _, _, spellId = TRM.GetBuff(i)
        if name == nil then break end
        if TRM.IsNumber(spellId) and ELIXIR_HP5[spellId] then total = total + ELIXIR_HP5[spellId] end
    end
    return total
end

-- total, gear, buff
function TRM:GetHP5()
    local now = GetTime()
    local canRead = TRM.LinkStats or TRM.API.GetItemStats
    if canRead and (gearHP5 == nil or now - (gearHP5Time or 0) > 10) then
        gearHP5, gearHP5Time = WornHP5(), now
    end
    if TRM.CanReadAuras() and (TRM.buffHP5Cache == nil or TRM.buffHP5Dirty) then
        TRM.buffHP5Cache = AuraHP5()
        TRM.buffHP5Dirty = false
    end
    local fromGear, fromBuffs = gearHP5 or 0, TRM.buffHP5Cache or 0
    return fromGear + fromBuffs, fromGear, fromBuffs
end

-------------------------------------------------------------------------------
-- The regen model (coefficients: Data/Guide.lua, credited to WoWSims Forever)
-------------------------------------------------------------------------------
-- Troll bonus and in-combat share from the settings; other races get 1 and 0.
local function RaceFactors()
    if not TRM.isTroll then return 1, 0 end
    local s = Settings()
    return s.trollBonus or 1.2, s.combatFraction or 0.2
end

-- Your measured resting ticks against the formula (Smart.lua), 1 when unknown.
local function Calibration(raw)
    if raw or not TRM.RegenFactor then return 1 end
    local k = TRM:RegenFactor()
    if TRM.IsNumber(k) and k > 0 then return k end
    return 1
end

-- One tick of Spirit health turned into: Spirit part per second, that plus
-- the HP5 flow, and the same total over a minute.
local function SpreadTick(healthPerTick, tickLength, flatPerSecond)
    local spiritPart = healthPerTick / tickLength
    local total = spiritPart + flatPerSecond
    return spiritPart, total, total * 60
end

-- Rates are health per second unless the name says tick or minute.
-- raw: skip the calibration (the plain formula).
function TRM:Model(spirit, hp5, raw)
    local F = TRM.Guide.Formula
    if spirit == nil then spirit = (TRM:GetSpirit()) end
    hp5 = hp5 or 0
    local k = Calibration(raw)
    local bonus, share = RaceFactors()
    local tick = F.tickSeconds

    local res = { spirit = spirit, hp5 = hp5, calibration = k, hp5PerSec = hp5 / 5 }
    -- per tick: the plain warrior part, the Troll resting bonus, the fight share
    res.baseTick = TRM.SpiritTick(spirit) * k
    res.oocTick = res.baseTick * bonus
    res.combatTick = res.oocTick * share
    res.oocSpiritHPS, res.oocHPS, res.oocPerMin = SpreadTick(res.oocTick, tick, res.hp5PerSec)
    res.combatSpiritHPS, res.combatHPS, res.combatPerMin = SpreadTick(res.combatTick, tick, res.hp5PerSec)

    -- the next Spirit point follows the steepness of the curve piece you stand on
    local onFirstPiece = (spirit or 0) < F.firstSpirit
    local perPoint = (onFirstPiece and F.firstCoef or F.spiritCoef) * k * bonus
    res.hpsPerSpiritOOC = perPoint / tick
    res.hpsPerSpiritCombat = perPoint * share / tick
    return res
end

-- Bloodrage: its buff can't be read in combat, so the cast is watched.
local BLOODRAGE_SPELL = 2687
local rageStart, rageEnd

function TRM:BloodrageActive(t)
    if not rageStart then return false end
    t = t or GetTime()
    return t >= rageStart and t < rageEnd
end

local function PlainSpellName(spellID)
    local lookup = (C_Spell and C_Spell.GetSpellName) or GetSpellInfo
    if not lookup then return nil end
    local ok, name = pcall(lookup, spellID)
    if ok and type(name) == "string" and not IsHidden(name) then return name end
    return nil
end

function TRM:OnSpellCast(unit, castGUID, spellID)
    if unit ~= "player" or spellID == nil or IsHidden(spellID) then return end
    if spellID ~= BLOODRAGE_SPELL and PlainSpellName(spellID) ~= "Bloodrage" then return end
    local now = GetTime()
    rageStart, rageEnd = now, now + TRM.Guide.Formula.bloodrageSeconds
    if self.pull then self.pull.bloodrages = (self.pull.bloodrages or 0) + 1 end
end

-- While Bloodrage runs Spirit heals nothing, so each rate falls back to the
-- HP5 flow times this factor (0 for the Spirit-only parts, 60 for a minute).
local UNDER_BLOODRAGE = {
    oocSpiritHPS = 0, combatSpiritHPS = 0,
    oocHPS = 1, combatHPS = 1,
    oocPerMin = 60, combatPerMin = 60,
}

-- Regen right now.
function TRM:Current()
    local m = TRM:Model((TRM:GetSpirit()), (TRM:GetHP5()))
    if not TRM:BloodrageActive() then return m end
    m.bloodrage = true
    local flow = m.hp5PerSec
    for field, factor in pairs(UNDER_BLOODRAGE) do m[field] = flow * factor end
    return m
end

-- Spirit needed so in-combat regen gives back `pct` of maxHP a minute, HP5
-- counted. Uses the same calibration as the model, so the goal and the shown
-- regen agree. nil when Spirit gives no regen in combat (not a Troll).
function TRM:SpiritForCombatPct(maxHP, pct, hp5)
    local F = TRM.Guide.Formula
    local bonus, share = RaceFactors()
    local inFight = (TRM.isTroll and bonus or 0) * share
    if inFight <= 0 or not TRM.IsNumber(maxHP) or maxHP <= 0 then return nil end
    local tick = F.tickSeconds
    local wanted = maxHP * (pct or 0) / (60 / tick) - (hp5 or 0) / 5 * tick
    if wanted <= 0 then return 0 end       -- HP5 alone gets there
    local warriorTick = wanted / (inFight * Calibration(false))
    local spirit
    if warriorTick <= F.firstSpirit * F.firstCoef then
        spirit = warriorTick / F.firstCoef
    else
        spirit = (warriorTick - F.flatPerTick) / F.spiritCoef
    end
    return math.max(0, spirit)
end

-- The client's own Spirit regen number, or nil when it gives none.
local function ClientSpiritRegen()
    local probe = GetHealthRegenFromSpirit
    if not probe then return nil end
    local ok, v = pcall(probe)
    if ok and TRM.IsNumber(v) and v > 0 then return v end
    return nil
end

-- The client number may be per tick or per second; the reading that lands
-- nearer the formula wins (per tick on a tie). Returns share %, health per tick.
local function ReadClientShare(given, spirit, tickLength, formulaPct)
    local candidates = {
        { amount = given * tickLength },
        { amount = given },
    }
    local pick
    for i = 1, #candidates do
        local c = candidates[i]
        c.pct = c.amount / spirit * 100
        c.gap = math.abs(c.pct - formulaPct)
        if not pick or c.gap <= pick.gap then pick = c end
    end
    return pick.pct, pick.amount
end

-- /trc spirit: how much of your Spirit comes back as health each tick.
function TRM:SpiritRateReport()
    local spirit = TRM:GetSpirit()
    if not (TRM.IsNumber(spirit) and spirit > 0) then
        return TRM:Print(L2("Spirit isn't readable yet; try again in a moment.", "O Espírito ainda não pode ser lido; tente de novo em instantes."))
    end
    local tick = TRM.Guide.Formula.tickSeconds
    local bonus, share = RaceFactors()
    local formulaTick = TRM.SpiritTick(spirit) * bonus
    local expected = formulaTick * 100 / spirit

    local fromGame = ClientSpiritRegen()
    local pct, perTick = expected, formulaTick
    if fromGame then pct, perTick = ReadClientShare(fromGame, spirit, tick, expected) end

    local verdict
    if pct >= expected - 2 then
        verdict = "|cff3fe08a" .. L2("yes", "sim") .. "|r"
    elseif pct >= expected / bonus - 2 then
        verdict = "|cffffd100" .. L2("warrior part yes, Troll bonus missing", "parte de guerreiro sim, falta o bônus Troll") .. "|r"
    else
        verdict = "|cffff6e62" .. L2("no", "não") .. "|r"
    end
    local trollPart = TRM.isTroll and string.format(L2(" times %.2f for Troll", " vezes %.2f por ser Troll"), bonus) or ""

    TRM:Print(string.format(L2("Spirit that comes back as health each tick: |cff3fe08a%.0f%%|r%s", "Espírito que volta como vida a cada tick: |cff3fe08a%.0f%%|r%s"), pct,
        fromGame and "" or L2(" |cff9c9c9c(estimated from the formula; the game gives no number)|r", " |cff9c9c9c(estimado pela fórmula; o jogo não dá o número)|r")))
    print(string.format(L2("  Out of combat: %.0f Spirit gives %.1f health every %.2f s", "  Fora de combate: %.0f de Espírito dão %.1f de vida a cada %.2f s"), spirit, perTick, tick))
    print(string.format(L2("  In combat: |cffff6e5f%.0f%%|r of Spirit, %.1f health per tick", "  Em combate: |cffff6e5f%.0f%%|r do Espírito, %.1f de vida por tick"), pct * share, perTick * share))
    print(string.format(L2("  Formula says %.0f%% (warrior base %.0f%%%s). Match: %s", "  A fórmula dá %.0f%% (base de guerreiro %.0f%%%s). Confere: %s"), expected, expected / bonus, trollPart, verdict))
end

-------------------------------------------------------------------------------
-- (2.2.0) Getting hit. What this client really gives an addon:
--   UNIT_COMBAT (unit, action, flagText, amount, schoolMask): the action
--     ("WOUND", "DODGE", "PARRY", "MISS", "BLOCK"...), the flag ("CRITICAL",
--     "CRUSHING", "BLOCK_REDUCED"...) and the school are plain; only the
--     amount is secret. So hits and avoids are counted, not summed.
--   UnitHealth: secret in combat, plain out of it -> health right before the
--     pull and right after it.
--   C_DamageMeter: the game's own damage meter, secret in combat, readable
--     after it -> damage taken for the whole fight (when the meter has it).
-------------------------------------------------------------------------------
local HIT_ZERO = { "n", "phys", "dodge", "parry", "miss", "block", "blockPart", "other", "crit", "crush" }
local function NewHits()
    local h = {}
    for _, k in ipairs(HIT_ZERO) do h[k] = 0 end
    return h
end

local function PlainString(v)
    if type(v) ~= "string" then return nil end
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end

-- Health readable out of combat, kept until the next pull starts.
function TRM:NoteHealth()
    if self.pull then return end
    local hp, maxHP = TRM.Health()
    if hp then
        self.hpPre, self.hpPreMax, self.hpPreAt = hp, maxHP, GetTime()
    end
end

-- One UNIT_COMBAT event on you. Hits that land a moment before combat starts
-- (the hit that starts it) are held for a second and folded into the pull.
function TRM:OnUnitCombat(unit, action, flag, _, school)
    if unit ~= "player" then return end
    action = PlainString(action)
    -- (2.5.6) heals landing on you in a fight are counted (the amount stays
    -- secret): with 4+ Krol'dok pieces they are mostly its heal on block
    if action == "HEAL" and self.pull then
        self.pull.healsSeen = (self.pull.healsSeen or 0) + 1
        return
    end
    if not action or action == "HEAL" or action == "ENERGIZE" then return end
    flag = PlainString(flag) or ""
    local h
    if self.pull then
        h = self.pull.hit
    else
        local now = GetTime()
        if not self.hitPre or now - (self.hitPreAt or 0) > 1.5 then
            self.hitPre = NewHits()
        end
        self.hitPreAt = now
        h = self.hitPre
    end
    if not h then return end
    if action == "WOUND" then
        -- a WOUND flagged BLOCK / ABSORB / RESIST did no damage (the game's
        -- own feedback text treats it that way)
        if flag == "BLOCK" then
            h.block = h.block + 1
        elseif flag == "ABSORB" or flag == "RESIST" then
            h.other = h.other + 1
        else
            h.n = h.n + 1
            if type(school) == "number" and not (issecretvalue and issecretvalue(school)) and school == 1 then
                h.phys = h.phys + 1
            end
            if flag == "BLOCK_REDUCED" then h.blockPart = h.blockPart + 1 end
            if flag == "CRITICAL" then h.crit = h.crit + 1 end
            if flag == "CRUSHING" then h.crush = h.crush + 1 end
        end
    elseif action == "DODGE" then
        h.dodge = h.dodge + 1
    elseif action == "PARRY" then
        h.parry = h.parry + 1
    elseif action == "MISS" then
        h.miss = h.miss + 1
    elseif action == "BLOCK" then
        h.block = h.block + 1
    elseif action == "RESIST" or action == "IMMUNE" or action == "EVADE" or action == "DEFLECT"
        or action == "REFLECT" or action == "ABSORB" then
        h.other = h.other + 1
    end
end

-- Damage you took in the fight that just ended, from the game's damage
-- meter. Only a session whose length matches the pull is used. Returns
-- amount (or nil) and whether trying again later may help.
local DM_TAKEN = (Enum and Enum.DamageMeterType and Enum.DamageMeterType.DamageTaken) or 7
local DM_CURRENT = (Enum and Enum.DamageMeterSessionType and Enum.DamageMeterSessionType.Current) or 1
local function PlayerTaken(session, duration, listedDuration)
    if type(session) ~= "table" then return nil, true end
    local d = session.durationSeconds
    if not TRM.IsNumber(d) then d = listedDuration end
    if not TRM.IsNumber(d) then return nil, true end
    if math.abs(d - duration) > math.max(2, duration * 0.2) then return nil, false end
    local sources = session.combatSources
    if type(sources) ~= "table" then return nil, true end
    for _, src in ipairs(sources) do
        if type(src) == "table" and src.isLocalPlayer == true then
            local amt = src.totalAmount
            if TRM.IsNumber(amt) and amt >= 0 then return amt, false end
            return nil, true      -- still secret
        end
    end
    return nil, false
end

-- (2.2.0) Meter sessions already read for a pull: an older session never
-- stands in for a newer pull of about the same length. Filled at login with
-- the sessions that already exist (SeedMeter), then with each one read.
local meterUsed = {}

local function MeterList(DM)
    if not (DM.GetAvailableCombatSessions and DM.GetCombatSessionFromID) then return nil end
    local ok, list = pcall(DM.GetAvailableCombatSessions)
    if ok and type(list) == "table" then return list end
end

local function SessionId(e)
    local id = type(e) == "table" and e.sessionID
    if TRM.IsNumber(id) then return id end
end

function TRM:SeedMeter()
    local DM = C_DamageMeter
    local list = DM and MeterList(DM)
    for _, e in ipairs(list or {}) do
        local id = SessionId(e)
        if id then meterUsed[id] = true end
    end
end

local function ReadMeter(p)
    local DM = C_DamageMeter
    if not (DM and DM.GetCombatSessionFromType) or not p.duration or p.duration <= 0 then return nil, false end
    if DM.IsDamageMeterAvailable then
        local ok, avail = pcall(DM.IsDamageMeterAvailable)
        if ok and avail == false then return nil, false end
    end
    local list = MeterList(DM)
    local retry = false
    local ok, s = pcall(DM.GetCombatSessionFromType, DM_CURRENT, DM_TAKEN)
    if ok then
        local okR, amt, again = pcall(PlayerTaken, s, p.duration)
        if okR and amt then
            -- the current session is the newest one: never read it again
            local id = list and SessionId(list[#list])
            if id then meterUsed[id] = true end
            return amt, false
        end
        retry = retry or (not okR) or again
    else
        retry = true
    end
    if list then
        -- only the newest session not read before; an older one could be
        -- another pull of the same length (unsure: no number, health is used)
        for i = #list, 1, -1 do
            local e = list[i]
            local id = SessionId(e)
            if id and not meterUsed[id] then
                local okS, ss = pcall(DM.GetCombatSessionFromID, id, DM_TAKEN)
                if okS then
                    local okR, amt, again = pcall(PlayerTaken, ss, p.duration, e.durationSeconds)
                    if okR and amt then
                        meterUsed[id] = true
                        return amt, false
                    end
                    retry = retry or (not okR) or again
                else
                    retry = true
                end
                break
            end
        end
    end
    return nil, retry
end

local METER_RETRY = { 0.5, 1.5, 3, 6 }
function TRM:ReadPullDamage(p, try)
    try = try or 0
    local changed, again = false, false
    if not p.dmgTaken then
        local amt
        amt, again = ReadMeter(p)
        if amt then
            p.dmgTaken = math.floor(amt + 0.5)
            changed = true
        end
    end
    -- the end-of-pull health, if the game still hid it when combat ended
    -- (only soon after: out-of-combat regen would hide part of the loss)
    local needHP = not p.hpEnd and not p.died and try < 2
    if needHP and try > 0 and not self.pull then
        local hp = TRM.Health()
        if hp then
            p.hpEnd, needHP, changed = hp, false, true
        end
    end
    if changed and try > 0 and self.RefreshBook then self:Safe("pull refresh", self.RefreshBook, self) end
    if (again or needHP) and METER_RETRY[try + 1] and C_Timer and C_Timer.After then
        C_Timer.After(METER_RETRY[try + 1], function()
            TRM:Safe("damage taken", TRM.ReadPullDamage, TRM, p, try + 1)
        end)
    end
end

-------------------------------------------------------------------------------
-- Fights. A record opens when combat starts, collects the regen the model
-- predicts tick by tick and the enemies you targeted, and is filed in the
-- character's log (newest first) when combat ends.
-------------------------------------------------------------------------------
-- English labels of the buff categories you had up (read out of combat).
local function ActiveBuffLabels()
    local labels = {}
    local state = TRM.buffState
    if type(state) ~= "table" then return labels end
    for _, cat in ipairs(TRM.Guide.BuffCategories or {}) do
        local entry = state[cat.key]
        if entry and entry.have and not cat.passive then labels[#labels + 1] = cat.label end
    end
    return labels
end

local function NewFightRecord()
    local m = TRM:Current()
    local buffs = ActiveBuffLabels()
    local zone = GetRealZoneText and GetRealZoneText() or ""
    return {
        start = GetTime(), date = time(),
        zone = PlainString(zone) or "", level = UnitLevel("player"),
        spirit = m.spirit, hp5 = m.hp5, combatHPS = m.combatHPS,
        buffs = buffs, buffCount = #buffs,
        potential = 0,      -- regen the model says came in
        effective = 0,      -- the part of it that fit into missing health
        enemies = {}, enemyCount = 0,
    }
end

-- Credits the time since the last credit to the enemy you target now.
function TRM:TrackTarget(record)
    if not record then return end
    local ok, hostile = pcall(UnitCanAttack, "player", "target")
    if not ok or IsHidden(hostile) or not hostile then return end
    local okN, who = pcall(UnitName, "target")
    who = okN and PlainString(who)
    if not who then return end
    local now = GetTime()
    local gap = record.lastTargetTime and (now - record.lastTargetTime) or 0
    record.lastTargetTime = now
    if record.enemies[who] == nil then
        record.enemies[who] = 0
        record.enemyCount = record.enemyCount + 1
    end
    record.enemies[who] = record.enemies[who] + gap + 0.01   -- a brief target still counts
end

function TRM:StartPull()
    self.pull = NewFightRecord()
    if self:BloodrageActive() then self.pull.bloodrages = 1 end   -- opened with Bloodrage
    -- (2.2.0) getting hit: hits counted from here, health at the start
    local now = GetTime()
    local h = NewHits()
    if self.hitPre and now - (self.hitPreAt or 0) <= 1.5 then
        h = self.hitPre               -- the hit that started the fight
    end
    self.hitPre = nil
    self.pull.hit = h
    -- the last health read out of combat (before the first hit), when it is
    -- newer than the last pull; else what the game shows now (if it does)
    if self.hpPre and (self.hpPreAt or 0) >= (self.lastPullEndAt or 0) then
        self.pull.hpStart, self.pull.maxHP = self.hpPre, self.hpPreMax
    else
        local hp, maxHP = TRM.Health()
        if hp then self.pull.hpStart, self.pull.maxHP = hp, maxHP end
    end
    self.hpPre = nil
    self.lastSample = GetTime()
    -- (2.5.6) Krol'dok pieces worn and whether this is a Stronghold (its heal doubles there)
    if self.Smart and self.Smart.SetWorn then
        local okW, n = pcall(self.Smart.SetWorn, self.Smart, "Krol'dok Battlegear")
        if okW and type(n) == "number" and n > 0 then self.pull.kdWorn = n end
    end
    local zoneName = (GetRealZoneText and GetRealZoneText() or "") .. " " .. (GetSubZoneText and GetSubZoneText() or "")
    if zoneName:find("Stronghold", 1, true) then self.pull.strong = true end
    self:TrackTarget(self.pull)
    if self.OnPullStart then self:OnPullStart() end
end

-- Adds every regen tick that came due since the fight began.
function TRM:SampleRegen(now)
    now = now or GetTime()
    local since = now - (self.lastSample or now)
    self.lastSample = now
    local p = self.pull
    if not p or since <= 0 then return end
    local tick = TRM.Guide.Formula.tickSeconds
    local due = math.floor((now - p.start) / tick)
    local done = p.ticks or 0
    if due > done then
        -- Regen can't heal past full health: "effective" only counts what
        -- was missing, when the game shows health.
        local hp, maxHP = TRM.Health()
        local room = (hp and maxHP) and math.max(0, maxHP - hp) or nil
        local m = self:Model(self:GetSpirit(), (self:GetHP5()))
        for n = done + 1, due do
            local amount
            if self:BloodrageActive(p.start + n * tick) then
                amount = m.hp5PerSec * tick
                p.bloodrageLost = (p.bloodrageLost or 0) + m.combatSpiritHPS * tick
            else
                amount = m.combatHPS * tick
            end
            p.ticks = n
            p.potential = p.potential + amount
            local healed = amount
            if room then
                healed = math.min(amount, room)
                room = room - healed
            end
            p.effective = p.effective + healed
            p.lastTick = amount
        end
        self.lastModel = m
    end
    self:TrackTarget(p)
end

-- Main enemy = the one targeted longest; the others follow, longest first.
local function NameFight(p)
    local seen = p.enemies or {}
    local names, best, bestTime = {}, nil, -1
    for who, secs in pairs(seen) do
        names[#names + 1] = who
        if secs > bestTime then best, bestTime = who, secs end
    end
    table.sort(names, function(a, b) return seen[a] > seen[b] end)
    p.enemyNames = names
    if best then
        p.name = best
    elseif p.zone and p.zone ~= "" then
        p.name = string.format(L2("Fight in %s", "Luta em %s"), p.zone)
    else
        p.name = L2("Unnamed fight", "Luta sem nome")
    end
end

-- Which fight number feeds which running session total.
local SESSION_ADDS = { time = "duration", effective = "effective", potential = "potential" }

local function FileFight(p)
    local char = TRM.char
    local serial = (char.pullCounter or 0) + 1
    char.pullCounter, p.id = serial, serial

    local totals = TRM.session
    totals.pulls = totals.pulls + 1
    for total, field in pairs(SESSION_ADDS) do
        totals[total] = totals[total] + p[field]
    end

    -- newest first; the oldest fall off the end of the log
    local log = char.pulls
    table.insert(log, 1, p)
    for i = #log, TRM.MAX_PULLS + 1, -1 do log[i] = nil end
end

function TRM:EndPull()
    local p = self.pull
    if not p then return end
    local now = GetTime()
    self:SampleRegen(now)
    self.pull = nil
    p.duration = now - p.start
    p.died = UnitIsDeadOrGhost("player") and true or false
    p.avgHPS = p.duration > 0 and p.potential / p.duration or 0
    p.tickCount = p.ticks or 0
    p.ticks, p.lastTick = nil, nil

    -- (2.2.0) getting hit: health right after, zero counts left out of the save
    self.lastPullEndAt = GetTime()
    if p.died then
        p.hpEnd = 0
    else
        local hp = TRM.Health()
        if hp then p.hpEnd = hp end
    end
    if p.hpEnd then
        self.hpPre, self.hpPreMax, self.hpPreAt = p.hpEnd, p.maxHP, self.lastPullEndAt
    end
    if p.hit and not self.unitCombatOK then
        p.hit = nil                   -- the event couldn't be registered: nothing was counted
    elseif p.hit then
        for k, v in pairs(p.hit) do
            if k ~= "n" and v == 0 then p.hit[k] = nil end
        end
    end

    NameFight(p)
    p.enemies, p.start, p.lastTargetTime = nil, nil, nil
    self.lastPull = p
    if p.duration >= (self.db and self.db.minPullSeconds or 0) then FileFight(p) end
    self:Safe("damage taken", self.ReadPullDamage, self, p)
    if self.OnPullEnd then self:OnPullEnd(p) end
end

-------------------------------------------------------------------------------
-- Events
-------------------------------------------------------------------------------
local ev = CreateFrame("Frame")
TRM.eventFrame = ev

-- per-frame loop: regen ticks while fighting, then the floating window
local sinceRefresh = 0
ev:SetScript("OnUpdate", function(_, elapsed)
    if not TRM.ready then return end
    sinceRefresh = sinceRefresh + elapsed
    -- light mode (Home -> Optimize) slows the panels to once a second out of combat
    local every = TRM.RefreshInterval and TRM:RefreshInterval() or 0.25
    if sinceRefresh < every then return end
    sinceRefresh = 0
    if TRM.pull then TRM:Safe("regen update", TRM.SampleRegen, TRM, GetTime()) end
    if TRM.RefreshHUD then TRM:Safe("floating window update", TRM.RefreshHUD, TRM) end
end)

-- Saved tables, defaults, language, theme, fight log trim, session totals.
local function PrepareSavedData()
    TrollRegenCompanionDB = TrollRegenCompanionDB or {}
    TrollRegenCompanionCharDB = TrollRegenCompanionCharDB or {}
    TRM.db = TrollRegenCompanionDB
    TRM.char = TrollRegenCompanionCharDB
    FillMissing(TRM.db, SETTING_DEFAULTS)
    -- first run: the language of the game client (EN/PT button changes it)
    if TRM.db.lang == nil then
        TRM.db.lang = (GetLocale and GetLocale() == "ptBR") and "pt" or "en"
    end
    -- colour theme (Options -> Appearance): before any window is built
    -- 1.5.1: the Gold & Wine look is the new default, switched on once
    -- (Appearance can go back to any other theme, and it stays)
    if not TRM.db.goldWine then
        TRM.db.goldWine = true
        TRM.db.theme = "ascension"
    end
    if TRM.Skin and TRM.Skin.ApplyTheme then TRM.Skin.ApplyTheme(TRM.db.theme or "ascension") end
    TRM.db.maxPulls = nil                  -- retired setting
    local log = TRM.char.pulls or {}
    TRM.char.pulls = log
    for i = #log, TRM.MAX_PULLS + 1, -1 do log[i] = nil end
    TRM.session = FreshSession()
end

-- Registers a unit event for the player only when the client allows it.
local function ListenToPlayer(event)
    if ev.RegisterUnitEvent and pcall(ev.RegisterUnitEvent, ev, event, "player") then return true end
    return (pcall(ev.RegisterEvent, ev, event))
end

local AFTER_LOGIN_EVENTS = { "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_TARGET_CHANGED",
    "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP", "GET_ITEM_INFO_RECEIVED", "PLAYER_LOGOUT" }

-- Class, race and GUID from the client; true when this is a warrior.
local function ReadCharacter()
    local raceName, raceFile, raceID = UnitRace("player")
    TRM.raceFile = raceFile
    TRM.isTroll = raceID == 8 or raceFile == "Troll" or raceName == "Troll"
    TRM.playerGUID = UnitGUID("player")
    local classToken = select(2, UnitClass("player"))
    TRM.isWarrior = (classToken == "WARRIOR")
    return TRM.isWarrior
end

-- Modules switched on once the character is known, in this order.
-- A plain step calls TRM:<run>() when TRM has it (always: even when not);
-- an `object` step calls TRM[object]:<run>() when that object exists.
local MODULE_STARTS = {
    { label = "floating window build", run = "InitHUD" },
    { label = "character panel tab", run = "InitCharacterPanel" },
    { label = "gear scan", object = "Scanner", run = "Start" },
    { label = "minimap icon", run = "InitMinimap" },
    { label = "tooltip lines", run = "InitTooltip" },
    { label = "options", run = "InitOptions" },
    { label = "damage meter", run = "SeedMeter", always = true },
    { label = "dungeons", run = "InitDungeons" },
    { label = "wishlist", run = "InitWishlist" },
}

local function StartModules()
    for i = 1, #MODULE_STARTS do
        local step = MODULE_STARTS[i]
        local owner, wanted = TRM, nil
        if step.object then
            owner = TRM[step.object]
            wanted = owner ~= nil
        else
            wanted = step.always or TRM[step.run] ~= nil
        end
        if wanted then TRM:Safe(step.label, owner[step.run], owner) end
    end
end

local function StartUp()
    if not ReadCharacter() then
        TRM:Print(L2("Warriors only: nothing runs on this character.", "Só para Guerreiros: nada roda neste personagem."))
        return
    end
    if not TRM.isTroll then
        TRM:Print(string.format(L2("Race read as %s, not Troll: Spirit gives no health regen in combat here (HP5 still does).",
            "Raça lida como %s, não Troll: o Espírito não dá regeneração de vida em combate aqui (o HP5 ainda dá)."), tostring(TRM.raceFile)))
    end
    for _, event in ipairs(AFTER_LOGIN_EVENTS) do pcall(ev.RegisterEvent, ev, event) end
    ListenToPlayer("UNIT_AURA")
    ListenToPlayer("UNIT_SPELLCAST_SUCCEEDED")
    -- (2.2.0) getting hit: hits and avoids on you, health out of combat
    TRM.unitCombatOK = ListenToPlayer("UNIT_COMBAT")
    ListenToPlayer("UNIT_HEALTH")
    ListenToPlayer("UNIT_MAXHEALTH")
    TRM:NoteHealth()
    TRM.ready = true
    StartModules()
    -- a file with a Lua error never finishes loading: say which, once
    local missing = TRM:MissingFiles()
    if #missing > 0 then
        TRM:Print(L2("|cffff6d6ddidn't load:|r ", "|cffff6d6dnão carregou:|r ") .. table.concat(missing, ", ") ..
            L2(". Type /console scriptErrors 1 then /reload to see the error, and send it over.", ". Digite /console scriptErrors 1 e depois /reload para ver o erro, e mande para nós."))
    end
    -- a /reload in the middle of a fight
    if UnitAffectingCombat("player") then TRM:Safe("fight start", TRM.StartPull, TRM) end
end

local function BuffsChanged()
    if TRM.MarkBuffsDirty then TRM:Safe("buffs changed", TRM.MarkBuffsDirty, TRM) end
end

local function GearChanged()
    ForgetGearHP5()
    if TRM.MarkGearDirty then TRM:Safe("gear changed", TRM.MarkGearDirty, TRM) end
end

local onEvent = {}
onEvent.ADDON_LOADED = function(name)
    if name == ADDON_NAME then PrepareSavedData() end
end
onEvent.PLAYER_LOGIN = StartUp
onEvent.PLAYER_REGEN_DISABLED = function()
    TRM:Safe("fight start", TRM.StartPull, TRM)
end
onEvent.PLAYER_REGEN_ENABLED = function()
    TRM:Safe("fight end", TRM.EndPull, TRM)
    BuffsChanged()
end
onEvent.PLAYER_TARGET_CHANGED = function()
    local p = TRM.pull
    if not p then return end
    p.lastTargetTime = GetTime()       -- the time before the switch goes to nobody
    TRM:Safe("target", TRM.TrackTarget, TRM, p)
end
onEvent.UNIT_AURA = function(unit)
    if unit == "player" then BuffsChanged() end
end
onEvent.PLAYER_EQUIPMENT_CHANGED = GearChanged
onEvent.PLAYER_LEVEL_UP = GearChanged
onEvent.UNIT_SPELLCAST_SUCCEEDED = function(unit, ...)
    TRM:Safe("bloodrage", TRM.OnSpellCast, TRM, unit, ...)
end
onEvent.UNIT_COMBAT = function(arg1, ...)
    if arg1 == "player" then TRM:Safe("getting hit", TRM.OnUnitCombat, TRM, arg1, ...) end
end
onEvent.UNIT_HEALTH = function(arg1)
    if arg1 == "player" and not TRM.pull then TRM:Safe("health", TRM.NoteHealth, TRM) end
end
onEvent.UNIT_MAXHEALTH = onEvent.UNIT_HEALTH
onEvent.GET_ITEM_INFO_RECEIVED = function(arg1, ...)
    if TRM.OnItemInfo then TRM:OnItemInfo() end
    if TRM.OnBookItemInfo then TRM:OnBookItemInfo(arg1, ...) end
end
onEvent.PLAYER_LOGOUT = function()
    if TRM.pull then TRM:Safe("fight end", TRM.EndPull, TRM) end
end

ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function(_, event, ...)
    local react = onEvent[event]
    if react then react(...) end
end)

-- Files that mark themselves loaded on their last line (TRM.loadedFiles).
local CHECKED_FILES = { "AH.lua", "Tooltip.lua", "Dungeons.lua", "Data/Dungeons.lua", "Wishlist.lua", "Craft.lua", "Optimize.lua", "Insights.lua", "UI/Book.lua", "Options.lua", "Markers.lua", "QuestXP.lua", "Data/ItemDB.lua", "ItemSource.lua", "DropLog.lua", "QoL.lua", "Data/TankItems.lua", "UI/Guide.lua", "QoL2.lua", "UI/QoL2Panel.lua", "TrinketMenu.lua", "MinimapButtons.lua" }
function TRM:MissingFiles()
    local out = {}
    for _, f in ipairs(CHECKED_FILES) do
        if not (TRM.loadedFiles and TRM.loadedFiles[f]) then out[#out + 1] = f end
    end
    return out
end

-------------------------------------------------------------------------------
-- Slash commands
-------------------------------------------------------------------------------
-- Chat help, EN and PT side by side (printed for an unknown word).
local HELP_LINES = {
    { "/trc - open the Companion (Home: regen panel, Optimize, search)", "/trc - abre o Companion (Início: painel de regeneração, Otimizar, busca)" },
    { "/trm or /trc hud - the small floating regen window, on or off", "/trm ou /trc hud - liga ou desliga a pequena janela flutuante de regen" },
    { "/trc optimize - trim saved data and free memory", "/trc optimize - limpa dados salvos e libera memória" },
    { "/trc search <text> - search the whole add-on", "/trc search <texto> - busca no addon inteiro" },
    { "/trc wish [item] - shift-click an item after it: add it to the wishlist", "/trc wish [item] - Shift+clique em um item depois: adiciona à lista de desejos" },
    { "/trc talents - recommended leveling talents (Fury or Protection)", "/trc talents - talentos recomendados para subir de nível (Fúria ou Proteção)" },
    { "/trc pulls | buffs | gear | ah | dungeons - open the Companion on that tab", "/trc pulls | buffs | gear | ah | dungeons - abre o Companion nessa aba" },
    { "/trc options - the settings pages (also under the game's Options -> AddOns)", "/trc options - as páginas de opções (também em Opções -> AddOns do jogo)" },
    { "/trc fold - see how the regen window shrinks in combat", "/trc fold - veja como a janela de regen encolhe em combate" },
    { "/trm status - which parts of the addon loaded (for bug reports)", "/trm status - quais partes do addon carregaram (para relatar erros)" },
    { "/trm ahscan - open Spirit Watch and hunt Spirit upgrades on the auction house (AH open)", "/trm ahscan - abre o Spirit Watch e caça melhorias de Espírito na casa de leilões (com o leilão aberto)" },
    { "/trc lock | unlock - pin the floating window or let it move", "/trc lock | unlock - prende a janela flutuante ou deixa mover" },
    { "/trc scale <0.5-2> - size of the floating window", "/trc scale <0.5-2> - tamanho da janela flutuante" },
    { "/trc reset - start this session's numbers from zero", "/trc reset - zera os números desta sessão" },
    { "/trc rescan - build the Spirit gear list again from the game's item data", "/trc rescan - monta de novo a lista de equipamento de Espírito com os dados de itens do jogo" },
    { "/trc minimap - minimap button on or off", "/trc minimap - liga ou desliga o botão do minimapa" },
    { "/trc regen [max health] - your regen per minute as a share of max health", "/trc regen [vida máxima] - sua regen por minuto como parte da vida máxima" },
    { "/trc spirit - how much of your Spirit comes back as health each tick", "/trc spirit - quanto do seu Espírito volta como vida a cada tick" },
    { "/trc bis - the best-in-slot set, on a character panel where you can swap pieces", "/trc bis - o melhor conjunto, num painel de personagem onde você pode trocar peças" },
    { "/trc scan - how far the gear scan has got", "/trc scan - até onde a varredura de equipamento chegou" },
    { "/trc export - write every Spirit item found into the saved-variables file", "/trc export - grava todos os itens de Espírito achados no arquivo de dados salvos" },
    { "/trc why <item ID or shift-click> - why an item is listed or left out", "/trc why <ID do item ou Shift+clique> - por que um item aparece ou fica de fora" },
    { "/trc weight [stat value] - see or change the regen score weights (spi hp5 sta str agi hit crit def dps)", "/trc weight [atributo valor] - vê ou muda os pesos da pontuação de regen (spi hp5 sta str agi hit crit def dps)" },
    { "/trc wipe - erase this character's whole fight log (asks first)", "/trc wipe - apaga todo o histórico de lutas deste personagem (pergunta antes)" },
    { "/trc set trollBonus <n> | set combatFraction <n> - adjust the regen formula", "/trc set trollBonus <n> | set combatFraction <n> - ajusta a fórmula de regen" },
    { "/trc optional - optional buff rows on or off", "/trc optional - liga ou desliga as linhas opcionais de buffs" },
}

local function ShowHelp()
    TRM:Print(L2("commands (/trc and /trm take the same words):", "comandos (/trc e /trm aceitam as mesmas palavras):"))
    for _, pair in ipairs(HELP_LINES) do
        print("  " .. L2(pair[1], pair[2]))
    end
end

local function NotReadyLine()
    TRM:Print(L2("Not available: this character is not a Warrior.", "Indisponível: este personagem não é Guerreiro."))
end

-- Words that open the Companion on a tab (a few have a second spelling).
local TAB_WORDS = {
    pulls = "pulls", log = "pulls", buffs = "buffs", gear = "gear", bis = "bis", ah = "ah",
    dungeons = "dungeons", dungeon = "dungeons", target = "farm", home = "home",
    wishlist = "wishlist", wish = "wishlist", talents = "talents", talent = "talents",
    commands = "commands", help = "commands", changelog = "changelog", upgrades = "upgrades", farm = "farm",
}

local WEIGHT_ALIAS = { hitpct = "hitPct", critpct = "critPct" }
local FORMULA_KEYS = { trollbonus = { "trollBonus", 5 }, combatfraction = { "combatFraction", 1 } }

local function Clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

-- A number typed with a dot or a decimal comma.
local function ReadNumber(text)
    return tonumber(((text or ""):gsub(",", ".")))
end

local commands = {}
local function Alias(fn, ...)
    for i = 1, select("#", ...) do commands[select(i, ...)] = fn end
end

Alias(function() TRM:ToggleHUD() end, "", "toggle", "hud", "window")
Alias(function() TRM:OpenCalculator() end, "calc", "calculator")
Alias(function()
    -- preview the wishlist alert with an item from your wishlist (or your Hearthstone)
    local id = next(TRM.Wish:List()) or 6948
    TRM.Wish:Alert(id, "loot")
end, "wishtest")
Alias(function()
    -- what the Talents tab could read from this client (for bug reports)
    local api = (C_ClassTalents and C_ClassTalents.GetActiveConfigID) and "traits" or "classic"
    local ok, talents, tabs, unspent = pcall(TRM.ReadTalents, TRM)
    if not ok then
        TRM:Print("talent check failed: " .. tostring(talents))
    else
        local n = 0
        for _ in pairs(talents or {}) do n = n + 1 end
        TRM:Print(string.format("talents read through the %s API: %d talents in %d trees, %s unspent.", api, n, #(tabs or {}), tostring(unspent)))
        for i, tb in ipairs(tabs or {}) do
            print(string.format("  %d. %s - %d talents, %d points", i, tb.name or "?", #tb.talents, tb.spent or 0))
        end
    end
end, "talentcheck")
Alias(function() TRM:OpenBook() end, "companion", "open")
Alias(function() if TRM.CharTabCheck then TRM:CharTabCheck() end end, "tabcheck")
-- (2.6.0) where the add-on's memory is (Optimize.lua)
Alias(function() if TRM.MemReport then TRM:MemReport() end end, "mem", "memory", "memoria")
Alias(function() TRM:Optimize() end, "optimize", "otimizar")
Alias(function(_, msg)
    -- (2.2.0) the marker bar: mobs, ground, pings (keys: Blizzard's Key Bindings page)
    if TRM.Markers then
        if msg:find("dclick") or msg:find("double") then TRM.Markers:DoubleClick()
        elseif msg:find("ring") or msg:find("anel") then TRM.Markers:Wheel()
        elseif msg:find("reset") then TRM.Markers:Reset() else TRM.Markers:Toggle() end
    else
        TRM:Print(L2("Markers.lua isn't loaded: close the game and open it again.", "Markers.lua não carregou: feche o jogo e abra de novo."))
    end
end, "marks", "mark", "marcas")
Alias(function(_, msg)
    -- (2.2.0) XP of quests ready to turn in, drawn on the XP bar
    local Q = TRM.QuestXP
    if not Q then
        TRM:Print(L2("QuestXP.lua isn't loaded: close the game and open it again.", "QuestXP.lua não carregou: feche o jogo e abra de novo."))
    else
        TRM.db.questXP = TRM.db.questXP or { on = true, all = false }
        local q = TRM.db.questXP
        if msg:find("all") or msg:find("todas") then
            Q:SetAll(not q.all)
            TRM:Print(q.all and L2("Quest XP: unfinished quests shown too (dimmer).", "XP de missões: as não concluídas também aparecem (mais fracas).")
                or L2("Quest XP: only quests ready to turn in.", "XP de missões: só as prontas para entregar."))
        else
            Q:SetOn(not q.on)
            TRM:Print(q.on and L2("Quest XP on the XP bar: on.", "XP de missões na barra de XP: ligado.")
                or L2("Quest XP on the XP bar: off.", "XP de missões na barra de XP: desligado."))
        end
    end
end, "questxp", "xp")
Alias(function() TRM:SetLightMode(not TRM.db.lightMode) end, "light")
Alias(function(rest) TRM:OpenSearch(rest) end, "search", "find", "buscar")
Alias(function() TRM:SetLocked(true) end, "lock")
Alias(function() TRM:SetLocked(false) end, "unlock")
Alias(function(_, msg, cmd)
    local linked = msg:match("item:(%d+)")
    if linked then
        -- /trc wish [shift-click an item]: add it to (or take it off) the wishlist
        local id = tonumber(linked)
        TRM.Wish:Toggle(id)
        TRM:Print((TRM.Wish:Has(id) and L2("added to your wishlist: ", "adicionado à sua lista de desejos: ") or L2("removed from your wishlist: ", "removido da sua lista de desejos: ")) .. (select(2, TRM.API.GetItemInfo(id)) or ("item " .. id)))
    else
        TRM:OpenBook(TAB_WORDS[cmd])
    end
end, "wish", "wishlist")
for word, tab in pairs(TAB_WORDS) do
    if not commands[word] then commands[word] = function() TRM:OpenBook(tab) end end
end
-- (2.6.0) the "How it works" window (UI/Guide.lua)
Alias(function(rest) if TRM.ShowGuide then TRM:ShowGuide(rest ~= "" and rest or nil) end end, "guide", "guia")
Alias(function()
    local missing = TRM:MissingFiles()
    TRM:Print(L2("version ", "versão ") .. TRM.version .. " - " .. (#missing == 0 and L2("|cff3fe08aevery file loaded|r", "|cff3fe08atodos os arquivos carregaram|r")
        or (L2("|cffff6d6ddidn't load:|r ", "|cffff6d6dnão carregou:|r ") .. table.concat(missing, ", "))))
    local SW = _G.SpiritWatch
    print("  " .. (SW and (L2("auction house: Spirit Watch ", "casa de leilões: Spirit Watch ") .. tostring(SW.version))
        or L2("auction house: Spirit Watch not loaded", "casa de leilões: Spirit Watch não carregado")))
end, "status", "debug")
Alias(function()
    TRM:SetHUDFolded(not TRM.hudCollapsed)
    TRM:Print(TRM.hudCollapsed and L2("Window folded the way it is in a fight. Type /trm fold to open it again.", "Janela recolhida como fica na luta. Digite /trm fold para abrir de novo.")
        or L2("Window open again.", "Janela aberta de novo."))
end, "fold")
Alias(function(rest) TRM:OpenOptions(rest ~= "" and rest or nil) end, "options", "config", "opt")
-- (1.8.0) the auction house is Spirit Watch's
Alias(function(rest)
    if TRM:OpenSpiritWatch() and _G.SpiritWatch.Scan then _G.SpiritWatch.Scan:Start(rest == "force") end
end, "ahscan")
-- Window scale, accepted only inside 0.5 .. 2.
Alias(function(rest)
    local wanted = ReadNumber(rest)
    local fits = wanted ~= nil and Clamp(wanted, 0.5, 2) == wanted
    if not fits then
        return TRM:Print(L2("Scale goes from 0.5 to 2 (example: /trc scale 1.2).", "A escala vai de 0.5 a 2 (exemplo: /trc scale 1.2)."))
    end
    TRM.db.scale = wanted
    TRM:ApplyLayout()
end, "scale")
Alias(function(rest, msg)
    local id = tonumber(rest) or tonumber(msg:match("item:(%d+)"))
    if id then
        TRM.Scanner:Explain(id)
    else
        TRM:Print(L2("Give an item: /trc why 12345, or type /trc why and shift-click the item.", "Informe um item: /trc why 12345, ou digite /trc why e dê Shift+clique no item."))
    end
end, "why", "check")
Alias(function(rest)
    -- /trm assume chance 15 | /trm assume uptime 30 : proc numbers the game doesn't publish
    local what, val = rest:match("^(%S+)%s+(%S+)$")
    val = tonumber(val)
    TRM.db.assume = TRM.db.assume or {}
    if (what == "chance" or what == "uptime") and val and val >= 0 and val <= 100 then
        TRM.db.assume[what] = val
        TRM:Print(string.format(L2("assumed %s: %d%%", "valor assumido de %s: %d%%"), what == "chance" and L2("proc chance", "chance do proc") or L2("armor proc uptime", "tempo ativo do proc de armadura"), val))
    else
        local A = TRM.Smart:Assumptions()
        TRM:Print(string.format(L2("proc chance %s, armor proc uptime %s (not set = not counted). Set: /trm assume chance 15  |  /trm assume uptime 30",
            "chance do proc %s, tempo ativo do proc de armadura %s (sem valor = não conta). Defina: /trm assume chance 15  |  /trm assume uptime 30"),
            A.procChance and (A.procChance * 100 .. "%") or L2("not set", "sem valor"), A.armorUptime and (A.armorUptime * 100 .. "%") or L2("not set", "sem valor")))
    end
end, "assume")
Alias(function(rest)
    -- /trm specweight prot str 1.2 | /trm specweight prot reset
    -- (1.9.8) Tank only: the Fury line is gone from the tooltips
    local spec, stat, val = rest:match("^(%S+)%s*(%S*)%s*(%S*)$")
    spec = ({ prot = "prot", protection = "prot", tank = "prot" })[spec or ""]
    local C = TRM.SpecCompare
    if spec and stat == "reset" then
        C:ResetWeights(spec)
        TRM:Print(string.format(L2("%s weights reset.", "pesos de %s restaurados."), spec))
    elseif spec and stat ~= "" and tonumber(val) then
        local key
        for _, s in ipairs(C.STATS) do if s[1]:lower() == stat:lower() then key = s[1] end end
        if key then
            C:SetWeight(spec, key, tonumber(val))
            TRM:Print(string.format(L2("%s %s weight = %.2f", "%s: peso de %s = %.2f"), spec, key, tonumber(val)))
        else
            TRM:Print(L2("unknown stat. Stats: ", "atributo desconhecido. Atributos: ") .. "str agi sta ap critPct hitPct dps armor def dodgePct parryPct blockPct blockValue hp5 spi")
        end
    elseif spec then
        local w, parts = C:Weights(spec), {}
        for _, s in ipairs(C.STATS) do
            if w[s[1]] ~= 0 then parts[#parts + 1] = string.format("%s %.2f", s[1], w[s[1]]) end
        end
        TRM:Print(string.format(L2("%s weights: ", "pesos de %s: "), spec) .. table.concat(parts, ", "))
    else
        TRM:Print(L2("usage: /trm specweight prot [stat value | reset]", "uso: /trm specweight prot [atributo valor | reset]"))
    end
end, "specweight", "specweights")
-- (2.8.0) /trm score regen | hybrid | tank: the gear score every list uses
Alias(function(rest)
    local want = ({ regen = "regen", hybrid = "hybrid", both = "hybrid", tank = "tank", tanque = "tank" })[(rest or ""):lower():match("^%s*(%S*)") or ""]
    if want then TRM:SetScoreMode(want) end
    TRM:Print(string.format(L2("gear score: %s (/trm score regen | hybrid | tank)", "pontuação do equipamento: %s (/trm score regen | hybrid | tank)"), TRM:ScoreModeLabel()))
end, "score")
-- /trc weight: change one regen weight, put them all back, or list them.
local RegenWeightCmd = {}

function RegenWeightCmd.Set(key, value)
    local saved = TRM.db.weights or {}
    TRM.db.weights = saved
    saved[key] = Clamp(value, 0, 10)          -- (1.9.4) 0..10, like Options
    TRM:InvalidateScores()
    TRM:Print(string.format(L2("Regen weight for %s set to %.2f.", "Peso de regen de %s agora é %.2f."), key, saved[key]))
    if TRM.RefreshGearTab then TRM:RefreshGearTab() end
end

function RegenWeightCmd.Reset()
    TRM.db.weights = {}
    TRM:Print(L2("Regen weights back to defaults.", "Pesos de regen voltaram ao padrão."))
    TRM:InvalidateScores()
end

function RegenWeightCmd.List()
    local w = TRM:Weights()
    TRM:Print(string.format(L2("Regen weights now: spi %.2f, hp5 %.2f, sta %.2f, str %.2f, agi %.2f, hit %.2f, crit %.2f, def %.2f, hit%% %.1f, crit%% %.1f, dps %.1f. Change one: /trc weight <stat> <value>. Defaults: /trc weight reset.",
        "Pesos de regen agora: spi %.2f, hp5 %.2f, sta %.2f, str %.2f, agi %.2f, hit %.2f, crit %.2f, def %.2f, hit%% %.1f, crit%% %.1f, dps %.1f. Mudar um: /trc weight <atributo> <valor>. Padrão: /trc weight reset."),
        w.spi, w.hp5, w.sta, w.str, w.agi, w.hit, w.crit, w.def, w.hitPct, w.critPct, w.dps))
end

Alias(function(rest)
    if rest == "reset" then return RegenWeightCmd.Reset() end
    local word, typed = rest:match("^(%S+)%s+(%S+)$")
    if not word then return RegenWeightCmd.List() end
    local key = WEIGHT_ALIAS[word] or word
    local value = ReadNumber(typed)
    local defaults = TRM.DEFAULT_WEIGHTS
    if value and defaults and defaults[key] ~= nil then
        RegenWeightCmd.Set(key, value)
    else
        RegenWeightCmd.List()
    end
end, "weight", "weights")
Alias(function()
    if not TRM.ExportItems then
        TRM:Print(L2("Export is missing: quit the game completely and start it again (a /reload is not enough after an update).",
            "A exportação não está carregada: saia do jogo e abra de novo (depois de atualizar, /reload não basta)."))
        return
    end
    local _, _, done = TRM.Scanner:Progress()
    if not done then
        TRM:Print(L2("Gear scan not finished yet (the Gear tab shows progress): exporting the items found so far.",
            "A varredura de equipamento ainda não terminou (a aba Equipamento mostra o progresso): exportando os itens achados até agora."))
    end
    TRM:ExportItems()
end, "export")
Alias(function() TRM:SpiritRateReport() end, "spirit", "rate")
Alias(function(rest)
    local m = TRM:Current()
    local maxHP = ReadNumber(rest)
    if not (maxHP and maxHP > 0) then maxHP = select(2, TRM.Health()) end
    TRM:Print(string.format(L2("Level %d | Spirit %d | HP5 %d", "Nível %d | Espírito %d | HP5 %d"),
        UnitLevel("player"), math.floor(m.spirit + 0.5), math.floor(m.hp5 + 0.5)))
    if maxHP and maxHP > 0 then
        print(string.format(L2("  Out of combat: %.1f health/s, %.0f a minute, |cff3fe08a%.1f%%|r of max health a minute",
            "  Fora de combate: %.1f de vida/s, %.0f por minuto, |cff3fe08a%.1f%%|r da vida máxima por minuto"), m.oocHPS, m.oocPerMin, m.oocPerMin / maxHP * 100))
        print(string.format(L2("  In combat: %.1f health/s, %.0f a minute, |cffff6e5f%.1f%%|r of max health a minute",
            "  Em combate: %.1f de vida/s, %.0f por minuto, |cffff6e5f%.1f%%|r da vida máxima por minuto"), m.combatHPS, m.combatPerMin, m.combatPerMin / maxHP * 100))
        local goal = TRM.Guide.Formula.targetPctPerMin
        local need = TRM:SpiritForCombatPct(maxHP, goal, m.hp5)
        if need then
            local status = need > m.spirit and string.format(L2("%.0f to go", "faltam %.0f"), need - m.spirit) or L2("reached", "alcançada")
            print(string.format(L2("  Guide target of %.0f%% a minute in combat needs %.0f Spirit: %s",
                "  A meta do guia de %.0f%% por minuto em combate pede %.0f de Espírito: %s"), goal * 100, need, status))
        end
    else
        print(string.format(L2("  Out of combat %.1f health/s (%.0f a minute), in combat %.1f health/s (%.0f a minute)",
            "  Fora de combate %.1f de vida/s (%.0f por minuto), em combate %.1f de vida/s (%.0f por minuto)"), m.oocHPS, m.oocPerMin, m.combatHPS, m.combatPerMin))
        print(L2("  Max health is hidden from add-ons right now. Type it in to get percentages, for example /trc regen 3745.",
            "  A vida máxima está escondida dos addons agora. Digite o valor para ver as porcentagens, por exemplo /trc regen 3745."))
    end
end, "regen", "pct")
Alias(function() TRM:ToggleMinimapButton() end, "minimap")
Alias(function()
    if not TRM.Scanner then return end
    local pct, found, done = TRM.Scanner:Progress()
    if done then
        TRM:Print(string.format(L2("Gear scan done: %d items a warrior can use.", "Varredura de equipamento pronta: %d itens que um guerreiro pode usar."), found))
    else
        TRM:Print(string.format(L2("Gear scan at %d%%, %d items so far. It waits while you are in combat.", "Varredura de equipamento em %d%%, %d itens até agora. Ela espera enquanto você está em combate."), pct, found))
    end
end, "scan")
Alias(function()
    TRM.Scanner:Start(true)
    TRM:Print(L2("The Spirit gear list is being rebuilt in the background. It waits while you are in combat.",
        "A lista de equipamento de Espírito está sendo refeita em segundo plano. Ela espera enquanto você está em combate."))
end, "rescan")
Alias(function()
    TRM.session = FreshSession()
    TRM:Print(L2("This session's numbers start again from zero.", "Os números desta sessão começam do zero de novo."))
end, "reset")
Alias(function()
    -- (1.8.6) asks first: there is no way back
    TRM:Confirm(string.format(L2("Delete all %d saved pulls? This can't be undone.", "Apagar todas as %d lutas salvas? Não tem volta."), #TRM.char.pulls), function()
        wipe(TRM.char.pulls)
        TRM.char.pullCounter = 0
        TRM:Print(L2("Every saved fight of this character is gone.", "Todas as lutas salvas deste personagem foram apagadas."))
        if TRM.RefreshBook then TRM:RefreshBook() end
    end)
end, "wipe")
Alias(function(rest) TRM:SetLanguage(rest ~= "" and rest or nil) end, "lang", "language", "idioma")
Alias(function()
    -- (1.9.1) the What's new card again
    TRM.db.newsSeen = nil
    TRM:OpenBook("home", true)
end, "news", "novidades")
Alias(function()
    TRM.db.showOptional = not TRM.db.showOptional
    TRM:Print(TRM.db.showOptional and L2("Optional buff rows: shown.", "Linhas opcionais de buffs: visíveis.") or L2("Optional buff rows: hidden.", "Linhas opcionais de buffs: escondidas."))
    if TRM.MarkBuffsDirty then TRM:MarkBuffsDirty() end
end, "optional")
Alias(function(rest)
    local word, typed = rest:match("^(%S+)%s+(%S+)$")
    local target = word and FORMULA_KEYS[word]
    local value = ReadNumber(typed)
    if target and value then
        -- (1.9.4) same limits as Options: troll bonus 0..5, in-combat fraction 0..1
        value = Clamp(value, 0, target[2])
        TRM.db[target[1]] = value
        TRM:Print(string.format(L2("%s is now %s.", "%s agora é %s."), target[1], tostring(value)))
    else
        TRM:Print(string.format(L2("Formula: trollBonus %.2f, combatFraction %.2f (change: /trc set trollBonus 1.2)",
            "Fórmula: trollBonus %.2f, combatFraction %.2f (mudar: /trc set trollBonus 1.2)"), TRM.db.trollBonus, TRM.db.combatFraction))
    end
end, "set")

-- The main handler (/trm, /regencompanion; /trc passes its words here).
-- MinimapButtons.lua wraps this entry, so it stays in the slash table.
-- Typed text -> first word, what follows it, and the whole lower-cased line.
local function SplitTyped(text)
    local line = strtrim(string.lower(text or ""))
    local verb, tail = line:match("^(%S*)%s*(.-)$")
    return verb, tail, line
end

SLASH_TROLLREGENCOMPANION1 = "/trm"
SLASH_TROLLREGENCOMPANION2 = "/regencompanion"
SlashCmdList["TROLLREGENCOMPANION"] = function(msg)
    if not TRM.ready then return NotReadyLine() end
    local verb, tail, line = SplitTyped(msg)
    local handler = commands[verb]
    if not handler then return ShowHelp() end
    handler(tail, line, verb)
end

-- (1.8.6) A yes / no question before something that can't be undone.
function TRM:Confirm(text, onYes)
    if not StaticPopupDialogs then return onYes() end
    StaticPopupDialogs.TROLLREGENCOMPANION_CONFIRM = StaticPopupDialogs.TROLLREGENCOMPANION_CONFIRM or {
        button1 = YES or "Yes", button2 = NO or "No",
        timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
    }
    local d = StaticPopupDialogs.TROLLREGENCOMPANION_CONFIRM
    d.text = (text:gsub("%%", "%%%%"))       -- the popup formats its text: keep a % as it is
    d.OnAccept = function() onYes() end
    StaticPopup_Show("TROLLREGENCOMPANION_CONFIRM")
end

-- (1.8.6) The language, from anywhere: the HUD pill, /trm lang [en|pt],
-- Options -> General. The HUD and the Companion switch at once; the Options
-- pages are built once by the game, so they follow after a /reload.
function TRM:SetLanguage(lang)
    lang = lang and lang:lower()
    if lang == "pt-br" or lang == "ptbr" or lang == "português" or lang == "portugues" then lang = "pt" end
    if lang == "english" then lang = "en" end
    if lang ~= "pt" and lang ~= "en" then lang = (self.db.lang == "pt") and "en" or "pt" end
    self.db.lang = lang
    if self.ApplyHUDTexts then self:ApplyHUDTexts() end
    if self.RefreshHUD then self:RefreshHUD() end
    if self.RebuildBook then self:RebuildBook() elseif self.RefreshBook then self:RefreshBook() end
    self:Print(lang == "pt" and "idioma: português. As páginas das Opções mudam depois de /reload."
        or "language: English. The Options pages follow after /reload.")
end

-- /trc opens the Companion on Home; /trc <command> works like /trm <command>.
SLASH_TROLLREGENCOMPANIONTRC1 = "/trc"
SlashCmdList["TROLLREGENCOMPANIONTRC"] = function(msg)
    if strtrim(msg or "") == "" then
        if not TRM.ready then
            NotReadyLine()
            return
        end
        TRM:OpenBook()
    else
        SlashCmdList["TROLLREGENCOMPANION"](msg)
    end
end
