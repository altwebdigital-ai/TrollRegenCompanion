-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local ADDON_NAME, TRM = ...
_G.TrollRegenCompanion = TRM
local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

TRM.version = "2.6.1"
TRM.color = "|cff3fe08a"
TRM.MAX_PULLS = 100     -- pull history keeps only the most recent 100

-------------------------------------------------------------------------------
-- API compatibility. Forever's Interface 16001 client uses the modern
-- namespaced APIs (C_Item, C_UnitAuras, C_TooltipInfo); the old globals can be
-- nil. Never write to the globals: use these locals so nothing Blizzard reads
-- gets tainted.
-------------------------------------------------------------------------------
local Item = C_Item or {}
TRM.API = {
    GetItemInfo = GetItemInfo or Item.GetItemInfo,
    GetItemStats = GetItemStats or Item.GetItemStats,
    GetItemQualityColor = GetItemQualityColor or Item.GetItemQualityColor,
}

-- Buff by index: name, icon, duration, expirationTime, spellId, auraInstanceID
-- Buffs can't be read by addons during combat on this client: callers use
-- TRM.CanReadAuras() and keep their last out-of-combat result instead.
function TRM.CanReadAuras()
    return not (InCombatLockdown and InCombatLockdown()) and not UnitAffectingCombat("player")
end

function TRM.GetBuff(index)
    if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
        local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, "player", index, "HELPFUL")
        if not ok then
            return nil
        end
        if not a then
            return nil
        end
        return a.name, a.icon, a.duration, a.expirationTime, a.spellId, a.auraInstanceID
    end
    if UnitBuff then
        local name, icon, _, _, duration, expires, _, _, _, spellId = UnitBuff("player", index)
        return name, icon, duration, expires, spellId, nil
    end
    return nil
end

-- Player health as plain numbers, or nil when the client hands back values an
-- addon can't do math on (protected "secret" values on newer clients).
local function Usable(v)
    return TRM.IsNumber(v)
end

function TRM.IsNumber(v)
    if type(v) ~= "number" then
        return false
    end
    if issecretvalue and issecretvalue(v) then
        return false
    end
    return pcall(function() return v + 0 < math.huge end) and true or false
end

function TRM.Health()
    local hp, maxHP = UnitHealth("player"), UnitHealthMax("player")
    if Usable(hp) and Usable(maxHP) then
        return hp, maxHP
    end
    return nil, nil
end

-- Internal test, placeholder and NPC-only items the client still knows about.
local FAKE_PATTERNS = {
    "%f[%a]test%f[%A]", "%f[%a]test%d", "%f[%a]qa%f[%A]", "deprecated", "%f[%a]dep%f[%A]", "placeholder", "%[ph%]", "%(ph%)",
    "unused", "dummy", "^monster %-", "^npc ", "%(old%)", "%f[%a]old%f[%A]", "^zz", "^%[", "debug",
    "^dev ", "do not use", "%(dnd%)", "%f[%a]dnd%f[%A]", "template", "^%a+ %d+$", "^%d+ ",
}
function TRM.IsFakeItem(name)
    if type(name) ~= "string" or name == "" then
        return true
    end
    local lower = name:lower()
    for _, pat in ipairs(FAKE_PATTERNS) do
        if lower:find(pat) then
            return true
        end
    end
    return false
end

-- Items the guide calls out as not for warriors.
local EXCLUDED = { "^lei of .*lil", "^hyper deluxe sniper rifle" }
function TRM.IsExcludedItem(name)
    local lower = type(name) == "string" and name:lower() or ""
    for _, pat in ipairs(EXCLUDED) do
        if lower:find(pat) then
            return true
        end
    end
    return false
end

-- False when the item's tooltip has a "Classes:" line that doesn't list Warrior.
local classesPattern
-- Cached per item once its tooltip has loaded: the gear index rebuilds often
-- during the scan, and each rebuild would otherwise parse every item tooltip.
local warriorCache = {}
TRM.memCaches = TRM.memCaches or {}
TRM.memCaches["Warrior class check"] = { function() return warriorCache end, function() wipe(warriorCache) end }
function TRM.WarriorAllowed(id)
    if not (C_TooltipInfo and C_TooltipInfo.GetItemByID) then
        return true
    end
    local cached = warriorCache[id]
    if cached ~= nil then
        return cached
    end
    if not classesPattern then
        local fmt = ITEM_CLASSES_ALLOWED or "Classes: %s"
        classesPattern = "^" .. fmt:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%s", "(.+)") .. "$"
    end
    local ok, data = pcall(C_TooltipInfo.GetItemByID, id)
    if not ok or not data or not data.lines or #data.lines == 0 then
        return true     -- not loaded yet: answer for now, don't cache
    end
    local warrior = (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE.WARRIOR) or "Warrior"
    local result = true
    for _, line in ipairs(data.lines) do
        local t = line.leftText
        local list = t and t:match(classesPattern)
        if list then
            result = list:find(warrior, 1, true) ~= nil
            break
        end
    end
    warriorCache[id] = result
    return result
end

-- Report the first error from any refresh to chat instead of failing silently.
local reported = {}
function TRM:Safe(label, fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok and not reported[label] then
        reported[label] = true
        self:Print("|cffff6d6derror in " .. label .. ":|r " .. tostring(err))
    end
    return ok
end

-------------------------------------------------------------------------------
-- Defaults
-------------------------------------------------------------------------------
local DEFAULTS = {
    locked = false,
    scale = 1,
    alpha = 0.85,
    hudShown = true,
    lightMode = true,       -- panels refresh once a second out of combat (4/s in combat)
    showBuffStrip = true,
    showOptional = false,
    minPullSeconds = 3,
    -- Formula knobs (guide values). Change with /trm set <key> <value>.
    trollBonus = 1.2,
    combatFraction = 0.2,
    -- Gear list
    estimateQuestLevel = true,
    showSuffixHints = true,
    -- Auction house
    ahUseOther = true,
    ahScanner = "self",
    ahButton = true,
    ahAhead = false,
    ahMaxPrice = 0,
    ahDealPct = 40,
    ahSort = "value",
    -- Display
    tipUpgrade = true,
    tipPrice = true,
    chatAlert = true,
}

local HP5_BUFFS = { [3219] = 2, [3222] = 6, [3223] = 12, [24361] = 20 }

function TRM:Print(...)
    print(TRM.color .. "Troll Warrior Companion|r:", ...)
end

local function CopyDefaults(dst, src)
    for k, v in pairs(src) do
        if dst[k] == nil then
            dst[k] = v
        end
    end
end

function TRM.FormatTime(seconds)
    seconds = math.max(0, math.floor((seconds or 0) + 0.5))
    if seconds >= 3600 then
        return string.format("%d:%02d:%02d", math.floor(seconds / 3600), math.floor(seconds / 60) % 60, seconds % 60)
    end
    return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end

function TRM.FormatNumber(n)
    n = n or 0
    if n >= 100000 then
        return string.format("%.0fk", n / 1000)
    elseif n >= 10000 then
        return string.format("%.1fk", n / 1000)
    end
    return string.format("%d", math.floor(n + 0.5))
end

-------------------------------------------------------------------------------
-- Regen model (warrior). All rates are health per second.
-------------------------------------------------------------------------------
TRM.isWarrior = false
TRM.isTroll = false

local spiritCache = { 0, 0, 0, 0 }
function TRM:GetSpirit()
    local ok, base, stat, posBuff, negBuff = pcall(UnitStat, "player", 5)
    if ok and TRM.IsNumber(stat) and TRM.IsNumber(base) and TRM.IsNumber(posBuff or 0) then
        spiritCache[1], spiritCache[2], spiritCache[3], spiritCache[4] = stat, base, posBuff or 0, negBuff or 0
    end
    return spiritCache[1], spiritCache[2], spiritCache[3], spiritCache[4]
end

-- HP5 from equipped gear (item stat lines) and known regen buffs.
function TRM:GetHP5()
    -- Gear HP5. Many items carry it only as an "Equip: Restores X health per
    -- 5 sec." line, which the stat table doesn't list: LinkStats reads both.
    -- Re-read every 10 s as well, since item tooltips can arrive after login.
    local gear = self.gearHP5Cache
    local GetItemStats = TRM.API.GetItemStats
    if (not gear or GetTime() - (self.gearHP5At or 0) > 10) and (self.LinkStats or GetItemStats) then
        gear = 0
        for slot = 1, 18 do
            local link = GetInventoryItemLink("player", slot)
            if link then
                if self.LinkStats then
                    gear = gear + (self:LinkStats(link).hp5 or 0)
                else
                    local stats = GetItemStats(link)
                    if stats then
                        gear = gear + (stats.ITEM_MOD_HEALTH_REGEN_SHORT or stats.ITEM_MOD_HEALTH_REGENERATION_SHORT
                            or stats.ITEM_MOD_HEALTH_REGEN or 0)
                    end
                end
            end
        end
        self.gearHP5Cache = gear
        self.gearHP5At = GetTime()
    end
    gear = gear or 0
    local buff = self.buffHP5Cache or 0
    -- Re-read the auras only after they changed (MarkBuffsDirty), not on every refresh.
    if TRM.CanReadAuras() and (self.buffHP5Dirty or self.buffHP5Cache == nil) then
        self.buffHP5Dirty = false
        buff = 0
        for i = 1, 40 do
            local name, _, _, _, spellId = TRM.GetBuff(i)
            if not name then
                break
            end
            if spellId and HP5_BUFFS[spellId] then
                buff = buff + HP5_BUFFS[spellId]
            end
        end
        self.buffHP5Cache = buff
    end
    return gear + buff, gear, buff
end

-- Returns a table describing current regen for a given Spirit value.
-- raw: the formula alone, without your measured calibration (Smart.lua
-- compares real resting ticks against it).
function TRM:Model(spirit, hp5, raw)
    local F = TRM.Guide.Formula
    local db = self.db or DEFAULTS
    spirit = spirit or self:GetSpirit()
    hp5 = hp5 or 0
    local bonus = self.isTroll and db.trollBonus or 1
    local fraction = self.isTroll and db.combatFraction or 0

    -- the formula is measured at 60; your own resting ticks correct it at your level
    local factor = (not raw and self.RegenFactor) and self:RegenFactor() or 1
    local baseTick = TRM.SpiritTick(spirit) * factor
    local oocTick = baseTick * bonus
    local combatTick = oocTick * fraction
    local hp5PerSec = hp5 / 5

    local m = {
        spirit = spirit,
        hp5 = hp5,
        baseTick = baseTick,
        oocTick = oocTick,
        combatTick = combatTick,
        oocSpiritHPS = oocTick / F.tickSeconds,
        combatSpiritHPS = combatTick / F.tickSeconds,
        hp5PerSec = hp5PerSec,
    }
    m.oocHPS = m.oocSpiritHPS + hp5PerSec
    m.combatHPS = m.combatSpiritHPS + hp5PerSec
    m.oocPerMin = m.oocHPS * 60
    m.combatPerMin = m.combatHPS * 60
    -- Each extra point of Spirit is worth firstCoef up to 50 Spirit, spiritCoef past it.
    local coef = ((spirit or 0) < F.firstSpirit and F.firstCoef or F.spiritCoef) * factor
    m.calibration = factor
    m.hpsPerSpiritCombat = coef * bonus * fraction / F.tickSeconds
    m.hpsPerSpiritOOC = coef * bonus / F.tickSeconds
    return m
end

-- True while Bloodrage is shutting off Spirit regen.
function TRM:BloodrageActive(t)
    t = t or GetTime()
    return self.bloodrageFrom and t >= self.bloodrageFrom and t < (self.bloodrageUntil or 0)
end

function TRM:Current()
    local spirit = self:GetSpirit()
    local hp5 = self:GetHP5()
    local m = self:Model(spirit, hp5)
    if self:BloodrageActive() then
        -- Spirit regen is off; only HP5 keeps ticking
        m.bloodrage = true
        m.oocSpiritHPS, m.combatSpiritHPS = 0, 0
        m.oocHPS, m.combatHPS = m.hp5PerSec, m.hp5PerSec
        m.oocPerMin, m.combatPerMin = m.oocHPS * 60, m.combatHPS * 60
    end
    return m
end

-- Spirit needed so that combat regen restores `pct` of max HP per minute.
-- HP5 counts toward the goal (KallTorak's guide: every 20 HP5 cuts about 44
-- Spirit). nil when Spirit can't regen in combat (not a Troll).
function TRM:SpiritForCombatPct(maxHP, pct, hp5)
    local F = TRM.Guide.Formula
    local db = self.db or DEFAULTS
    local mult = (self.isTroll and db.trollBonus or 0) * db.combatFraction
    if mult <= 0 or not maxHP or maxHP <= 0 then
        return nil
    end
    local perTick = (maxHP * pct) / (60 / F.tickSeconds) - (hp5 or 0) / 5 * F.tickSeconds
    if perTick <= 0 then
        return 0
    end
    local base = perTick / mult
    if base <= F.firstSpirit * F.firstCoef then
        return math.max(0, base / F.firstCoef)
    end
    return math.max(0, (base - F.flatPerTick) / F.spiritCoef)
end

-- /trm spirit: what % of Spirit becomes health per 2-second regen tick.
-- Uses the game's own number when the client exposes it, else the formula.
function TRM:SpiritRateReport()
    local F = TRM.Guide.Formula
    local spirit = self:GetSpirit()
    if not spirit or spirit <= 0 then
        self:Print(L2("no Spirit value available right now.", "nenhum valor de Espírito disponível agora."))
        return
    end
    local bonus = self.isTroll and self.db.trollBonus or 1
    local fraction = self.isTroll and self.db.combatFraction or 0
    local expected = TRM.SpiritTick(spirit) / spirit * bonus * 100

    local game
    if GetHealthRegenFromSpirit then
        local ok, v = pcall(GetHealthRegenFromSpirit)
        if ok and TRM.IsNumber(v) and v > 0 then
            game = v
        end
    end

    local pct, perTick, source
    if game then
        -- The client may report per second or per tick: use whichever reading
        -- lands closest to the expected warrior rate.
        local asTick = game / spirit * 100
        local asSec = game * F.tickSeconds / spirit * 100
        if math.abs(asSec - expected) < math.abs(asTick - expected) then
            pct, perTick = asSec, game * F.tickSeconds
        else
            pct, perTick = asTick, game
        end
        source = "game"
    else
        pct = expected
        perTick = TRM.SpiritTick(spirit) * bonus
        source = "formula"
    end

    self:Print(string.format(L2("Spirit to health regen: |cff3fe08a%.0f%%|r%s", "Espírito em regeneração de vida: |cff3fe08a%.0f%%|r%s"), pct,
        source == "formula" and L2(" |cff9c9c9c(calculated; the game doesn't share its value)|r", " |cff9c9c9c(calculado; o jogo não informa o valor)|r") or ""))
    print(string.format(L2("  %d Spirit  ->  %.1f health per tick (every %.2fs) out of combat", "  %d de Espírito  ->  %.1f de vida por tick (a cada %.2f s) fora de combate"), spirit, perTick, F.tickSeconds))
    print(string.format(L2("  In combat: |cffff6e5f%.0f%%|r of Spirit  (%.1f per tick)", "  Em combate: |cffff6e5f%.0f%%|r do Espírito  (%.1f por tick)"), pct * fraction, perTick * fraction))
    local verdict
    if pct >= expected - 2 then
        verdict = L2("|cff3fe08aYes|r", "|cff3fe08aSim|r")
    elseif pct >= expected / bonus - 2 then
        verdict = L2("|cffffd100Warrior rate yes, Troll bonus not showing|r", "|cffffd100Taxa de guerreiro sim, bônus Troll não aparece|r")
    else
        verdict = L2("|cffff6e62No|r", "|cffff6e62Não|r")
    end
    print(string.format(L2("  Expected: %.0f%% (warrior %.0f%%%s)  ->  %s", "  Esperado: %.0f%% (guerreiro %.0f%%%s)  ->  %s"), expected, expected / bonus,
        self.isTroll and string.format(" x %.2f Troll", bonus) or "", verdict))
end

-------------------------------------------------------------------------------
-- Pull tracking (Details-style segments)
-------------------------------------------------------------------------------
TRM.pull = nil          -- active pull

local function NewPull()
    local m = TRM:Current()
    -- Buffs active as the pull starts (they can't be read during combat).
    local buffs, active = {}, 0
    for _, cat in ipairs(TRM.Guide.BuffCategories) do
        local st = TRM.buffState and TRM.buffState[cat.key]
        if st and st.have and not cat.passive then
            active = active + 1
            buffs[#buffs + 1] = cat.label
        end
    end
    return {
        start = GetTime(),
        date = time(),
        zone = GetRealZoneText and GetRealZoneText() or "",
        level = UnitLevel("player"),
        spirit = m.spirit,
        hp5 = m.hp5,
        combatHPS = m.combatHPS,
        buffs = buffs,
        buffCount = active,
        potential = 0,
        effective = 0,      -- regen healed: in-combat rate per 2-second tick
        enemies = {},
        enemyCount = 0,
    }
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

function TRM:StartPull()
    self.pull = NewPull()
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
    if self.OnPullStart then
        self:OnPullStart()
    end
end

function TRM:EndPull()
    local p = self.pull
    if not p then
        return
    end
    self:SampleRegen(GetTime())
    self.pull = nil

    p.duration = GetTime() - p.start
    p.died = UnitIsDeadOrGhost("player") and true or false
    p.avgHPS = p.duration > 0 and (p.potential / p.duration) or 0
    p.tickCount = p.ticks or 0
    p.ticks = nil
    p.lastTick = nil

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

    -- Name the pull after the enemy targeted longest; keep the others too.
    local bestName, bestAmt = nil, -1
    local names = {}
    for name, amt in pairs(p.enemies) do
        names[#names + 1] = name
        if amt > bestAmt then
            bestName, bestAmt = name, amt
        end
    end
    table.sort(names, function(a, b) return p.enemies[a] > p.enemies[b] end)
    p.enemyNames = names
    p.name = bestName or ((p.zone and p.zone ~= "") and (L2("Pull in ", "Luta em ") .. p.zone)) or L2("Unknown", "Desconhecido")   -- (1.9.5) PT
    p.enemies = nil
    p.start = nil

    self.lastPull = p
    if p.duration >= (self.db.minPullSeconds or 0) then
        local list = self.char.pulls
        table.insert(list, 1, p)
        while #list > TRM.MAX_PULLS do
            table.remove(list)
        end
        self.char.pullCounter = (self.char.pullCounter or 0) + 1
        p.id = self.char.pullCounter
        local s = self.session
        s.pulls = s.pulls + 1
        s.time = s.time + p.duration
        s.effective = s.effective + p.effective
        s.potential = s.potential + p.potential
    end
    self:Safe("damage taken", self.ReadPullDamage, self, p, 0)
    if self.OnPullEnd then
        self:OnPullEnd(p)
    end
end

-- Integrate model regen over time while in combat.
function TRM:SampleRegen(now)
    local p = self.pull
    local dt = now - (self.lastSample or now)
    self.lastSample = now
    if not p or dt <= 0 then
        return
    end
    -- Health regen lands in ticks every 2 seconds. Each completed tick adds
    -- one tick of in-combat regen at the current rate (it only moves when
    -- Spirit or HP5 changes, e.g. a buff falls off).
    local tickLen = TRM.Guide.Formula.tickSeconds
    local due = math.floor((now - p.start) / tickLen)
    local m
    -- Regen can't heal past full health (KallTorak, Questioner video 4:31):
    -- "effective" only counts what was missing, when the game shows health.
    local hp, maxHP = TRM.Health()
    local room = (hp and maxHP) and math.max(0, maxHP - hp) or nil
    while (p.ticks or 0) < due do
        m = m or self:Model(self:GetSpirit(), self:GetHP5())
        local amount = m.combatHPS * tickLen
        -- Bloodrage: no Spirit regen for ticks that land while it is up
        if self:BloodrageActive(p.start + ((p.ticks or 0) + 1) * tickLen) then
            amount = m.hp5PerSec * tickLen
            p.bloodrageLost = (p.bloodrageLost or 0) + m.combatSpiritHPS * tickLen
        end
        p.ticks = (p.ticks or 0) + 1
        p.potential = p.potential + amount
        local healed = amount
        if room then
            healed = math.min(amount, room)
            room = room - healed
        end
        p.effective = p.effective + healed
        p.lastTick = amount
    end
    if m then
        self.lastModel = m
    end
    self:TrackTarget(p)
end

-- Bloodrage turns off Spirit regen for 10 seconds. Its buff can't be read in
-- combat on this client, so watch for the cast instead.
local BLOODRAGE_IDS = { [2687] = true }
function TRM:OnSpellCast(unit, _, spellID)
    if unit ~= "player" or not spellID then return end
    if issecretvalue and issecretvalue(spellID) then return end
    local isBloodrage = BLOODRAGE_IDS[spellID]
    if not isBloodrage then
        local name
        if C_Spell and C_Spell.GetSpellName then
            local ok, v = pcall(C_Spell.GetSpellName, spellID)
            name = ok and v
        elseif GetSpellInfo then
            local ok, v = pcall(GetSpellInfo, spellID)
            name = ok and v
        end
        isBloodrage = type(name) == "string" and not (issecretvalue and issecretvalue(name)) and name == "Bloodrage"
    end
    if not isBloodrage then return end
    local now = GetTime()
    self.bloodrageFrom = now
    self.bloodrageUntil = now + TRM.Guide.Formula.bloodrageSeconds
    if self.pull then
        self.pull.bloodrages = (self.pull.bloodrages or 0) + 1
    end
end

-------------------------------------------------------------------------------
-- Pull naming. This client doesn't give addons combat log events (and hides
-- damage and health numbers), so the pull is named after the enemy you
-- targeted longest.
-------------------------------------------------------------------------------
local function SafeString(v)
    if type(v) ~= "string" then
        return nil
    end
    if issecretvalue and issecretvalue(v) then
        return nil
    end
    return v
end

function TRM:TrackTarget(p)
    local ok, attackable = pcall(UnitCanAttack, "player", "target")
    if not ok or not attackable then
        return
    end
    local okName, name = pcall(UnitName, "target")
    name = okName and SafeString(name)
    if not name then
        return
    end
    local now = GetTime()
    local last = p.lastTargetTime or now
    p.lastTargetTime = now
    if not p.enemies[name] then
        p.enemyCount = p.enemyCount + 1
        p.enemies[name] = 0
    end
    p.enemies[name] = p.enemies[name] + (now - last) + 0.01
end


-------------------------------------------------------------------------------
-- Events
-------------------------------------------------------------------------------
local ev = CreateFrame("Frame")
TRM.eventFrame = ev
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")

local throttle = 0
ev:SetScript("OnUpdate", function(_, elapsed)
    if not TRM.ready then
        return
    end
    throttle = throttle + elapsed
    -- light mode (Home -> Optimize) slows the panels to once a second out of combat
    local interval = TRM.RefreshInterval and TRM:RefreshInterval() or 0.25
    if throttle < interval then
        return
    end
    throttle = 0
    local now = GetTime()
    if TRM.pull then
        TRM:Safe("regen sample", TRM.SampleRegen, TRM, now)
    end
    if TRM.RefreshHUD then
        TRM:Safe("window refresh", TRM.RefreshHUD, TRM)
    end
end)

ev:SetScript("OnEvent", function(_, event, arg1, ...)
    if event == "ADDON_LOADED" and arg1 == ADDON_NAME then
        TrollRegenCompanionDB = TrollRegenCompanionDB or {}
        TrollRegenCompanionCharDB = TrollRegenCompanionCharDB or {}
        TRM.db = TrollRegenCompanionDB
        TRM.char = TrollRegenCompanionCharDB
        CopyDefaults(TRM.db, DEFAULTS)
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
        TRM.char.pulls = TRM.char.pulls or {}
        TRM.db.maxPulls = nil
        while #TRM.char.pulls > TRM.MAX_PULLS do
            table.remove(TRM.char.pulls)      -- oldest are at the end
        end
        TRM.session = { pulls = 0, time = 0, effective = 0, potential = 0, started = time() }
    elseif event == "PLAYER_LOGIN" then
        local _, class = UnitClass("player")
        local raceName, raceFile, raceID = UnitRace("player")
        TRM.isWarrior = class == "WARRIOR"
        TRM.isTroll = raceFile == "Troll" or raceID == 8 or raceName == "Troll"
        TRM.raceFile = raceFile
        TRM.playerGUID = UnitGUID("player")
        if not TRM.isWarrior then
            TRM:Print(L2("This addon is built for Warriors. It stays idle on this character.", "Este addon é feito para Guerreiros. Ele fica parado neste personagem."))
            return
        end
        if not TRM.isTroll then
            TRM:Print(string.format(L2("Not detected as a Troll (race: %s): in-combat regen from Spirit is 0 (HP5 still counts).", "Não foi detectado como Troll (raça: %s): a regeneração do Espírito em combate é 0 (o HP5 ainda conta)."), tostring(raceFile)))
        end
        ev:RegisterEvent("PLAYER_REGEN_DISABLED")
        ev:RegisterEvent("PLAYER_REGEN_ENABLED")
        ev:RegisterEvent("PLAYER_TARGET_CHANGED")
        -- Player auras only. A plain RegisterEvent fires for every unit nearby
        -- (raid, party, nameplates); the handler below filters for "player" anyway.
        if not pcall(ev.RegisterUnitEvent, ev, "UNIT_AURA", "player") then
            ev:RegisterEvent("UNIT_AURA")
        end
        ev:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
        ev:RegisterEvent("PLAYER_LEVEL_UP")
        ev:RegisterEvent("GET_ITEM_INFO_RECEIVED")
        ev:RegisterEvent("PLAYER_LOGOUT")
        if not pcall(ev.RegisterUnitEvent, ev, "UNIT_SPELLCAST_SUCCEEDED", "player") then
            pcall(ev.RegisterEvent, ev, "UNIT_SPELLCAST_SUCCEEDED")
        end
        -- (2.2.0) getting hit: hits and avoids on you, health out of combat
        TRM.unitCombatOK = pcall(ev.RegisterUnitEvent, ev, "UNIT_COMBAT", "player") or pcall(ev.RegisterEvent, ev, "UNIT_COMBAT")
        if not pcall(ev.RegisterUnitEvent, ev, "UNIT_HEALTH", "player") then
            pcall(ev.RegisterEvent, ev, "UNIT_HEALTH")
        end
        if not pcall(ev.RegisterUnitEvent, ev, "UNIT_MAXHEALTH", "player") then
            pcall(ev.RegisterEvent, ev, "UNIT_MAXHEALTH")
        end
        TRM:NoteHealth()
        TRM.ready = true
        if TRM.InitHUD then TRM:Safe("window setup", TRM.InitHUD, TRM) end
        if TRM.InitCharacterPanel then TRM:Safe("character panel", TRM.InitCharacterPanel, TRM) end
        if TRM.Scanner then TRM:Safe("item scan", TRM.Scanner.Start, TRM.Scanner) end
        if TRM.InitMinimap then TRM:Safe("minimap button", TRM.InitMinimap, TRM) end
        if TRM.InitTooltip then TRM:Safe("item tooltips", TRM.InitTooltip, TRM) end
        if TRM.InitOptions then TRM:Safe("options", TRM.InitOptions, TRM) end
        TRM:Safe("damage meter", TRM.SeedMeter, TRM)
        if TRM.InitDungeons then TRM:Safe("dungeons", TRM.InitDungeons, TRM) end
        if TRM.InitWishlist then TRM:Safe("wishlist", TRM.InitWishlist, TRM) end
        -- a file with a Lua error never finishes loading: say which, once
        local missing = TRM:MissingFiles()
        if #missing > 0 then
            TRM:Print(L2("|cffff6d6ddidn't load:|r ", "|cffff6d6dnão carregou:|r ") .. table.concat(missing, ", ") ..
                L2(". Type /console scriptErrors 1 then /reload to see the error, and send it over.", ". Digite /console scriptErrors 1 e depois /reload para ver o erro, e mande para nós."))
        end
        if UnitAffectingCombat("player") then
            TRM:Safe("pull start", TRM.StartPull, TRM)
        end
    elseif event == "PLAYER_REGEN_DISABLED" then
        TRM:Safe("pull start", TRM.StartPull, TRM)
    elseif event == "PLAYER_REGEN_ENABLED" then
        TRM:Safe("pull end", TRM.EndPull, TRM)
        if TRM.MarkBuffsDirty then TRM:MarkBuffsDirty() end
    elseif event == "PLAYER_TARGET_CHANGED" then
        if TRM.pull then
            TRM.pull.lastTargetTime = GetTime()
            TRM:Safe("target", TRM.TrackTarget, TRM, TRM.pull)
        end
    elseif event == "UNIT_AURA" then
        if arg1 == "player" and TRM.MarkBuffsDirty then
            TRM:MarkBuffsDirty()
        end
    elseif event == "PLAYER_EQUIPMENT_CHANGED" or event == "PLAYER_LEVEL_UP" then
        TRM.gearHP5Cache = nil
        if TRM.MarkGearDirty then TRM:MarkGearDirty() end
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        TRM:Safe("bloodrage", TRM.OnSpellCast, TRM, arg1, ...)
    elseif event == "UNIT_COMBAT" then
        if arg1 == "player" then TRM:Safe("getting hit", TRM.OnUnitCombat, TRM, arg1, ...) end
    elseif event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" then
        if arg1 == "player" and not TRM.pull then TRM:Safe("health", TRM.NoteHealth, TRM) end
    elseif event == "GET_ITEM_INFO_RECEIVED" then
        if TRM.OnItemInfo then TRM:OnItemInfo() end
        if TRM.OnBookItemInfo then TRM:OnBookItemInfo(arg1, ...) end
    elseif event == "PLAYER_LOGOUT" then
        if TRM.pull then
            TRM:Safe("pull end", TRM.EndPull, TRM)
        end
    end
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
local function Help()
    TRM:Print(L2("commands:", "comandos:"))
    print(L2("  /trc - open the Companion (Home: regen panel, Optimize, search)", "  /trc - abre o Companion (Início: painel de regeneração, Otimizar, busca)"))
    print(L2("  /trm - show or hide the floating regen window  (/trc hud does the same)", "  /trm - mostra ou esconde a janela flutuante de regeneração  (/trc hud faz o mesmo)"))
    print(L2("  /trc optimize - trim saved data and free memory", "  /trc optimize - limpa dados salvos e libera memória"))
    print(L2("  /trc search <text> - search the whole add-on", "  /trc search <texto> - busca no addon inteiro"))
    print(L2("  /trc wish [item] - shift-click an item after it: add it to the wishlist", "  /trc wish [item] - Shift+clique em um item depois: adiciona à lista de desejos"))
    print(L2("  /trc talents - recommended leveling talents (Fury or Protection)", "  /trc talents - talentos recomendados para subir de nível (Fúria ou Proteção)"))
    print(L2("  /trm pulls | buffs | gear | ah | dungeons - open the log window on that tab", "  /trm pulls | buffs | gear | ah | dungeons - abre o Companion nessa aba"))
    print(L2("  /trm options - settings (also in Options -> AddOns)", "  /trm options - opções (também em Opções -> AddOns)"))
    print(L2("  /trm fold - preview the in-combat fold of the regen window", "  /trm fold - mostra como a janela de regeneração recolhe em combate"))
    print(L2("  /trm status - which parts of the addon loaded (for bug reports)", "  /trm status - quais partes do addon carregaram (para relatar erros)"))
    print(L2("  /trm ahscan - open Spirit Watch and hunt Spirit upgrades on the auction house (AH open)", "  /trm ahscan - abre o Spirit Watch e caça melhorias de Espírito na casa de leilões (com o leilão aberto)"))
    print(L2("  /trm lock | unlock - lock the window in place", "  /trm lock | unlock - trava a janela no lugar"))
    print(L2("  /trm scale <0.5-2> - window scale", "  /trm scale <0.5-2> - escala da janela"))
    print(L2("  /trm reset - clear this session's totals", "  /trm reset - zera os totais desta sessão"))
    print(L2("  /trm rescan - rebuild the Spirit gear database from game data", "  /trm rescan - refaz o banco de equipamento de Espírito com os dados do jogo"))
    print(L2("  /trm minimap - show or hide the minimap button", "  /trm minimap - mostra ou esconde o botão do minimapa"))
    print(L2("  /trm regen [max HP] - print regen as a % of max health", "  /trm regen [vida máxima] - mostra a regeneração como % da vida máxima"))
    print(L2("  /trm spirit - % of your Spirit that turns into health regen", "  /trm spirit - % do seu Espírito que vira regeneração de vida"))
    print(L2("  /trm bis - best-in-slot set: a character panel you can swap items on", "  /trm bis - melhor conjunto: um painel de personagem onde você pode trocar itens"))
    print(L2("  /trm scan - show gear scan progress", "  /trm scan - mostra o progresso da varredura de equipamento"))
    print(L2("  /trm export - save the full Spirit item list to the saved variables file", "  /trm export - salva a lista completa de itens de Espírito no arquivo de dados salvos"))
    print(L2("  /trm why <itemID or link> - explain why an item is or isn't in the gear list", "  /trm why <itemID ou link> - explica por que um item está ou não na lista de equipamento"))
    print(L2("  /trm weight [stat value] - show or change gear score weights (spi hp5 sta str agi hit crit def dps)", "  /trm weight [atributo valor] - mostra ou muda os pesos da pontuação (spi hp5 sta str agi hit crit def dps)"))
    print(L2("  /trm wipe - delete every saved pull for this character", "  /trm wipe - apaga todas as lutas salvas deste personagem"))
    print(L2("  /trm set trollBonus <n> | set combatFraction <n> - formula tuning", "  /trm set trollBonus <n> | set combatFraction <n> - ajuste da fórmula"))
    print(L2("  /trm optional - show or hide optional buff categories", "  /trm optional - mostra ou esconde as categorias opcionais de buffs"))
end

SLASH_TROLLREGENCOMPANION1 = "/trm"
SLASH_TROLLREGENCOMPANION2 = "/regencompanion"
SlashCmdList["TROLLREGENCOMPANION"] = function(msg)
    msg = strtrim(string.lower(msg or ""))
    local cmd, rest = msg:match("^(%S*)%s*(.-)$")
    if not TRM.ready then
        TRM:Print(L2("Idle on non-Warrior characters.", "Parado em personagens que não são Guerreiros."))
        return
    end
    if cmd == "" or cmd == "toggle" or cmd == "hud" or cmd == "window" then
        TRM:ToggleHUD()
    elseif cmd == "calc" or cmd == "calculator" then
        TRM:OpenCalculator()
    elseif cmd == "wishtest" then
        -- preview the wishlist alert with an item from your wishlist (or your Hearthstone)
        local id = next(TRM.Wish:List()) or 6948
        TRM.Wish:Alert(id, "loot")
    elseif cmd == "talentcheck" then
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
    elseif cmd == "companion" or cmd == "open" then
        TRM:OpenBook()
    elseif cmd == "tabcheck" then
        if TRM.CharTabCheck then TRM:CharTabCheck() end
    elseif cmd == "mem" or cmd == "memory" or cmd == "memoria" then
        -- (2.6.0) where the add-on's memory is (Optimize.lua)
        if TRM.MemReport then TRM:MemReport() end
    elseif cmd == "optimize" or cmd == "otimizar" then
        TRM:Optimize()
    elseif cmd == "marks" or cmd == "mark" or cmd == "marcas" then
        -- (2.2.0) the marker bar: mobs, ground, pings (keys: Blizzard's Key Bindings page)
        if TRM.Markers then
            if msg:find("dclick") or msg:find("double") then TRM.Markers:DoubleClick()
            elseif msg:find("ring") or msg:find("anel") then TRM.Markers:Wheel()
            elseif msg:find("reset") then TRM.Markers:Reset() else TRM.Markers:Toggle() end
        else
            TRM:Print(L2("Markers.lua isn't loaded: close the game and open it again.", "Markers.lua não carregou: feche o jogo e abra de novo."))
        end
    elseif cmd == "questxp" or cmd == "xp" then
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
    elseif cmd == "light" then
        TRM:SetLightMode(not TRM.db.lightMode)
    elseif cmd == "search" or cmd == "find" or cmd == "buscar" then
        TRM:OpenSearch(rest)
    elseif cmd == "lock" then
        TRM:SetLocked(true)
    elseif cmd == "unlock" then
        TRM:SetLocked(false)
    elseif (cmd == "wish" or cmd == "wishlist") and msg:match("item:(%d+)") then
        -- /trc wish [shift-click an item]: add it to (or take it off) the wishlist
        local id = tonumber(msg:match("item:(%d+)"))
        TRM.Wish:Toggle(id)
        TRM:Print((TRM.Wish:Has(id) and L2("added to your wishlist: ", "adicionado à sua lista de desejos: ") or L2("removed from your wishlist: ", "removido da sua lista de desejos: ")) .. (select(2, TRM.API.GetItemInfo(id)) or ("item " .. id)))
    elseif cmd == "pulls" or cmd == "log" or cmd == "buffs" or cmd == "gear" or cmd == "bis" or cmd == "ah"
        or cmd == "dungeons" or cmd == "dungeon" or cmd == "target" or cmd == "home" or cmd == "wishlist" or cmd == "wish" or cmd == "talents" or cmd == "talent" or cmd == "commands" or cmd == "help" or cmd == "changelog" or cmd == "upgrades" or cmd == "farm" then
        local tab = cmd
        if cmd == "log" then tab = "pulls" elseif cmd == "dungeon" then tab = "dungeons" elseif cmd == "target" then tab = "farm" elseif cmd == "wish" then tab = "wishlist" elseif cmd == "talent" then tab = "talents" elseif cmd == "help" then tab = "commands" end
        TRM:OpenBook(tab)
    elseif cmd == "guide" or cmd == "guia" then
        -- (2.6.0) the "How it works" window (UI/Guide.lua)
        if TRM.ShowGuide then TRM:ShowGuide(rest ~= "" and rest or nil) end
    elseif cmd == "status" or cmd == "debug" then
        local missing = TRM:MissingFiles()
        TRM:Print(L2("version ", "versão ") .. TRM.version .. " - " .. (#missing == 0 and L2("|cff3fe08aevery file loaded|r", "|cff3fe08atodos os arquivos carregaram|r")
            or (L2("|cffff6d6ddidn't load:|r ", "|cffff6d6dnão carregou:|r ") .. table.concat(missing, ", "))))
        print("  auction house: " .. (_G.SpiritWatch and ("Spirit Watch " .. tostring(_G.SpiritWatch.version)) or "Spirit Watch not loaded"))
    elseif cmd == "fold" then
        TRM:SetHUDFolded(not TRM.hudCollapsed)
        TRM:Print(TRM.hudCollapsed and L2("window folded (as in combat). /trm fold again to unfold.", "janela recolhida (como em combate). /trm fold de novo para abrir.") or L2("window unfolded.", "janela aberta."))
    elseif cmd == "options" or cmd == "config" or cmd == "opt" then
        TRM:OpenOptions(rest ~= "" and rest or nil)
    elseif cmd == "ahscan" then
        -- (1.8.0) the auction house is Spirit Watch's
        if TRM:OpenSpiritWatch() and _G.SpiritWatch.Scan then _G.SpiritWatch.Scan:Start(rest == "force") end
    elseif cmd == "scale" then
        local n = tonumber(rest)
        if n and n >= 0.5 and n <= 2 then
            TRM.db.scale = n
            TRM:ApplyLayout()
        else
            TRM:Print(L2("scale must be between 0.5 and 2", "a escala precisa estar entre 0.5 e 2"))
        end
    elseif cmd == "why" or cmd == "check" then
        local id = tonumber(rest) or tonumber((msg or ""):match("item:(%d+)"))
        if id then
            TRM.Scanner:Explain(id)
        else
            TRM:Print(L2("usage: /trm why <itemID>  or  /trm why [shift-click an item]", "uso: /trm why <itemID>  ou  /trm why [Shift+clique em um item]"))
        end
    elseif cmd == "assume" then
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
    elseif cmd == "specweight" or cmd == "specweights" then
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
    elseif cmd == "weight" or cmd == "weights" then
        local key, val = rest:match("^(%S+)%s+(%S+)$")
        val = tonumber(val)
        key = ({ hitpct = "hitPct", critpct = "critPct" })[key] or key
        if key and val and TRM.DEFAULT_WEIGHTS[key] then
            TRM.db.weights = TRM.db.weights or {}
            val = math.max(0, math.min(10, val))   -- (1.9.4) 0..10, like Options
            TRM.db.weights[key] = val
            TRM:InvalidateScores()
            TRM:Print(string.format(L2("%s weight = %.2f", "peso de %s = %.2f"), key, val))
            if TRM.RefreshGearTab then TRM:RefreshGearTab() end
        elseif rest == "reset" then
            TRM.db.weights = {}
            TRM:InvalidateScores()
            TRM:Print(L2("gear score weights reset.", "pesos da pontuação de equipamento restaurados."))
        else
            local w = TRM:Weights()
            TRM:Print(string.format(L2("weights: ", "pesos: ") .. "spi %.2f, hp5 %.2f, sta %.2f, str %.2f, agi %.2f, hit %.2f, crit %.2f, def %.2f, hit%% %.1f, crit%% %.1f, dps %.1f  (/trm weight <stat> <value>, /trm weight reset)",
                w.spi, w.hp5, w.sta, w.str, w.agi, w.hit, w.crit, w.def, w.hitPct, w.critPct, w.dps))
        end
    elseif cmd == "export" then
        if not TRM.ExportItems then
            TRM:Print(L2("export isn't loaded yet: restart the game fully (not /reload) after updating the addon.", "a exportação ainda não carregou: feche e abra o jogo (não basta /reload) depois de atualizar o addon."))
        else
            local _, _, done = TRM.Scanner:Progress()
            if not done then
                TRM:Print(L2("the gear scan is still running (see the Gear tab). Exporting what's found so far.", "a varredura de equipamento ainda está rodando (veja a aba Equipamento). Exportando o que foi achado até agora."))
            end
            TRM:ExportItems()
        end
    elseif cmd == "spirit" or cmd == "rate" then
        TRM:SpiritRateReport()
    elseif cmd == "regen" or cmd == "pct" then
        local m = TRM:Current()
        local _, maxHP = TRM.Health()
        maxHP = tonumber(rest) or maxHP
        TRM:Print(string.format(L2("level %d, Spirit %d, HP5 %d", "nível %d, Espírito %d, HP5 %d"), UnitLevel("player"), m.spirit, m.hp5))
        if maxHP and maxHP > 0 then
            print(string.format(L2("  Resting:   %.1f hp/s  =  %.0f per min  =  |cff3fe08a%.1f%%|r of max HP per minute", "  Descansando: %.1f hp/s  =  %.0f por min  =  |cff3fe08a%.1f%%|r da vida máxima por minuto"),
                m.oocHPS, m.oocPerMin, m.oocPerMin / maxHP * 100))
            print(string.format(L2("  In combat: %.1f hp/s  =  %.0f per min  =  |cffff6e5f%.1f%%|r of max HP per minute", "  Em combate: %.1f hp/s  =  %.0f por min  =  |cffff6e5f%.1f%%|r da vida máxima por minuto"),
                m.combatHPS, m.combatPerMin, m.combatPerMin / maxHP * 100))
            local need = TRM:SpiritForCombatPct(maxHP, TRM.Guide.Formula.targetPctPerMin, m.hp5)
            if need then
                print(string.format(L2("  Guide goal 25%%/min in combat: %.0f Spirit (%s)", "  Meta do guia 25%%/min em combate: %.0f de Espírito (%s)"), need,
                    need > m.spirit and string.format(L2("%.0f more", "faltam %.0f"), need - m.spirit) or L2("reached", "alcançada")))
            end
        else
            print(string.format(L2("  Resting: %.1f hp/s (%.0f/min)   In combat: %.1f hp/s (%.0f/min)", "  Descansando: %.1f hp/s (%.0f/min)   Em combate: %.1f hp/s (%.0f/min)"),
                m.oocHPS, m.oocPerMin, m.combatHPS, m.combatPerMin))
            print(L2("  The game hides max health from addons. Add it yourself for the %: /trm regen 3745", "  O jogo esconde a vida máxima dos addons. Informe você mesmo para ver a %: /trm regen 3745"))
        end
    elseif cmd == "minimap" then
        TRM:ToggleMinimapButton()
    elseif cmd == "scan" then   -- (1.9.5) "status" is handled above; the duplicate here was never reached
        if TRM.Scanner then
            local pct, found, done = TRM.Scanner:Progress()
            if done then
                TRM:Print(string.format(L2("gear scan finished: %d warrior items found.", "varredura de equipamento concluída: %d itens de guerreiro encontrados."), found))
            else
                TRM:Print(string.format(L2("gear scan %d%% done, %d items found so far (pauses in combat).", "varredura de equipamento %d%% feita, %d itens encontrados até agora (pausa em combate)."), pct, found))
            end
        end
    elseif cmd == "rescan" then
        TRM.Scanner:Start(true)
        TRM:Print(L2("rebuilding the Spirit gear database in the background (pauses in combat).", "refazendo o banco de equipamento de Espírito em segundo plano (pausa em combate)."))
    elseif cmd == "reset" then
        TRM.session = { pulls = 0, time = 0, effective = 0, potential = 0, started = time() }
        TRM:Print(L2("session totals reset.", "totais da sessão zerados."))
    elseif cmd == "wipe" then
        -- (1.8.6) asks first: there is no way back
        TRM:Confirm(string.format(L2("Delete all %d saved pulls? This can't be undone.", "Apagar todas as %d lutas salvas? Não tem volta."), #TRM.char.pulls), function()
            wipe(TRM.char.pulls)
            TRM.char.pullCounter = 0
            TRM:Print(L2("all saved pulls deleted.", "todas as lutas salvas foram apagadas."))
            if TRM.RefreshBook then TRM:RefreshBook() end
        end)
    elseif cmd == "lang" or cmd == "language" or cmd == "idioma" then
        TRM:SetLanguage(rest ~= "" and rest or nil)
    elseif cmd == "news" or cmd == "novidades" then
        -- (1.9.1) the What's new card again
        TRM.db.newsSeen = nil
        TRM:OpenBook("home", true)
    elseif cmd == "optional" then
        TRM.db.showOptional = not TRM.db.showOptional
        TRM:Print(TRM.db.showOptional and L2("optional buff categories shown.", "categorias opcionais de buffs visíveis.") or L2("optional buff categories hidden.", "categorias opcionais de buffs escondidas."))
        if TRM.MarkBuffsDirty then TRM:MarkBuffsDirty() end
    elseif cmd == "set" then
        local key, val = rest:match("^(%S+)%s+(%S+)$")
        val = tonumber(val)
        local map = { trollbonus = "trollBonus", combatfraction = "combatFraction" }
        if key and map[key] and val then
            -- (1.9.4) same limits as Options: troll bonus 0..5, in-combat fraction 0..1
            val = map[key] == "trollBonus" and math.max(0, math.min(5, val)) or math.max(0, math.min(1, val))
            TRM.db[map[key]] = val
            TRM:Print(map[key] .. " = " .. val)
        else
            TRM:Print(string.format("trollBonus = %.2f, combatFraction = %.2f", TRM.db.trollBonus, TRM.db.combatFraction))
        end
    else
        Help()
    end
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
            TRM:Print(L2("Idle on non-Warrior characters.", "Parado em personagens que não são Guerreiros."))
            return
        end
        TRM:OpenBook()
    else
        SlashCmdList["TROLLREGENCOMPANION"](msg)
    end
end
