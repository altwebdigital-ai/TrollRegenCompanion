-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

-- "Is it worth it?": every gain and loss in the same coin, health per second.
--
--   Spirit / HP5     regen, from the add-on's regen formula (your level, Troll)
--   Armor            damage you no longer take: your armor's reduction against
--                    mobs of your level, applied to the PHYSICAL damage you take,
--                    measured from your own fights (combat log)
--   Defense          about 0.04% each of miss, dodge, parry and block per point:
--                    ~0.12% less physical damage per point (rough)
--   Stamina          shown as a health buffer (10 HP a point), not as hp/s
--   Set bonuses      read from the item's tooltip; flat armor / Defense /
--                    Stamina / Spirit / HP5 bonuses are counted when the piece
--                    reaches the count; procs ("chance to...") are listed, not
--                    counted - their chance isn't known.
--
-- Damage taken is measured per pull: physical and magic, from the combat log.

local S = {}
TRM.Smart = S

-------------------------------------------------------------------------------
-- Damage taken, per pull
-------------------------------------------------------------------------------
local function Usable(v)
    if v == nil then return false end
    if issecretvalue and issecretvalue(v) then return false end
    return type(v) == "number"
end

local playerGUID
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
pcall(ev.RegisterEvent, ev, "COMBAT_LOG_EVENT_UNFILTERED")
ev:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        playerGUID = UnitGUID("player")
        return
    end
    local p = TRM.pull
    if not p or not CombatLogGetCurrentEventInfo then return end
    local ok, err = pcall(function()
        local _, sub, _, srcGUID, _, _, _, destGUID, _, _, _, a12, a13, a14, a15, a16, a17 = CombatLogGetCurrentEventInfo()
        if destGUID ~= playerGUID then return end
        -- heals you give yourself (item and set procs), by name: counted per
        -- pull so a proc's real value can be measured. Regen isn't logged.
        if (sub == "SPELL_HEAL" or sub == "SPELL_PERIODIC_HEAL") and srcGUID == playerGUID then
            if type(a13) == "string" and not (issecretvalue and issecretvalue(a13)) and Usable(a15) then
                p.heals = p.heals or {}
                local h = p.heals[a13] or { n = 0, amt = 0, eff = 0 }
                h.n = h.n + 1
                h.amt = h.amt + a15
                h.eff = h.eff + a15 - (Usable(a16) and a16 or 0)
                p.heals[a13] = h
            end
            return
        end
        local amount, school
        if sub == "SWING_DAMAGE" then
            amount, school = a12, 1
            -- a partial block (part of the hit stopped by the shield) is a block too
            if Usable(a16) and a16 > 0 then p.blocks = (p.blocks or 0) + 1 end
        elseif sub == "SPELL_DAMAGE" or sub == "SPELL_PERIODIC_DAMAGE" or sub == "RANGE_DAMAGE" then
            amount, school = a15, a17 or a14
        elseif sub == "SWING_MISSED" or sub == "SPELL_MISSED" then
            local missType = sub == "SWING_MISSED" and a12 or a15
            if missType == "BLOCK" then p.blocks = (p.blocks or 0) + 1 end
            return
        else
            return
        end
        if not Usable(amount) then return end
        if school == 1 then
            p.dmgPhys = (p.dmgPhys or 0) + amount
        else
            p.dmgMagic = (p.dmgMagic or 0) + amount
        end
        p.dmgMeasured = true
    end)
    if not ok and not S.warned then
        S.warned = true
        TRM:Print(L2("damage measuring is off on this client: ", "a medição de dano está desligada neste cliente: ") .. tostring(err))
    end
end)

-------------------------------------------------------------------------------
-- Regen calibration: your real resting ticks against the formula.
-- Out of combat, when your health rises by one regen tick (about 2 s after
-- the last rise) and nothing healed you, the tick is compared with what the
-- formula predicts for your Spirit and HP5. The average ratio, per level,
-- corrects the formula (it is measured at 60; below 60 Spirit heals less).
-- Ticks while eating, bandaging or after a heal are left out.
-------------------------------------------------------------------------------
local lastHealAt = 0
local cal = CreateFrame("Frame")
cal:RegisterEvent("UNIT_HEALTH")
cal:RegisterEvent("PLAYER_REGEN_DISABLED")
pcall(cal.RegisterEvent, cal, "COMBAT_LOG_EVENT_UNFILTERED")
local lastHP, lastAt
local function Eating()
    if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return false end
    for i = 1, 40 do
        local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
        if not ok or not a then break end
        local n = a.name
        if type(n) == "string" and not (issecretvalue and issecretvalue(n))
            and (n == "Food" or n == "Drink" or n == "Food & Drink" or n:find("Bandage") or n == "First Aid") then
            return true
        end
    end
    return false
end
cal:SetScript("OnEvent", function(_, event, unit)
    if event == "COMBAT_LOG_EVENT_UNFILTERED" then
        if not CombatLogGetCurrentEventInfo then return end
        local ok, _, sub, _, _, _, _, _, destGUID = pcall(CombatLogGetCurrentEventInfo)
        if ok and destGUID == playerGUID and (sub == "SPELL_HEAL" or sub == "SPELL_PERIODIC_HEAL") then
            lastHealAt = GetTime()
        end
        return
    end
    if event == "PLAYER_REGEN_DISABLED" then lastHP = nil return end
    if unit ~= "player" or not TRM.ready or TRM.pull or UnitAffectingCombat("player") then
        lastHP = nil
        return
    end
    local hp, maxHP = TRM.Health()
    if not hp then return end
    local now = GetTime()
    if lastHP and hp > lastHP and hp < maxHP and now - lastHealAt > 3 then
        local gap = now - lastAt
        local F = TRM.Guide.Formula
        if gap > F.tickSeconds * 0.75 and gap < F.tickSeconds * 1.3 and not Eating() then
            local m = TRM:Model(TRM:GetSpirit(), TRM:GetHP5(), true)
            local expected = m.oocTick + m.hp5PerSec * F.tickSeconds
            local ratio = expected > 0 and (hp - lastHP) / expected or nil
            -- far off = something else healed you (potion, food we missed): skip it
            if ratio and ratio > 0.3 and ratio < 1.6 then
                TRM.char.regenCal = TRM.char.regenCal or {}
                local lvl = UnitLevel("player")
                local c = TRM.char.regenCal[lvl] or { s = 0, n = 0 }
                if c.n >= 200 then c.s = c.s * 199 / 200 c.n = 199 end      -- rolling: the latest 200 ticks
                c.s, c.n = c.s + ratio, c.n + 1
                TRM.char.regenCal[lvl] = c
            end
        end
    end
    if not lastHP or hp ~= lastHP then lastHP, lastAt = hp, now end
end)

-- The correction for your level: measured ratio once there are 15 ticks, else 1.
function TRM:RegenFactor()
    local c = self.char and self.char.regenCal and self.char.regenCal[UnitLevel("player")]
    if not c or c.n < 15 then return 1, c and c.n or 0 end
    return math.max(0.3, math.min(1.5, c.s / c.n)), c.n
end

-- Your own heals over recent fights, by name: { [name] = { n, avg, hps, effHps } }
-- (hps = healing per second of combat, effHps = without overhealing).
function S:SelfHeals()
    local out, time = {}, 0
    for i, p in ipairs(TRM.char.pulls or {}) do
        if i > 40 then break end
        if p.dmgMeasured and (p.duration or 0) > 0 then
            time = time + p.duration
            for name, h in pairs(p.heals or {}) do
                local o = out[name] or { n = 0, amt = 0, eff = 0 }
                o.n, o.amt, o.eff = o.n + h.n, o.amt + h.amt, o.eff + h.eff
                out[name] = o
            end
        end
    end
    if time <= 0 then return {} end
    for _, o in pairs(out) do
        o.avg = o.amt / math.max(1, o.n)
        o.hps, o.effHps = o.amt / time, o.eff / time
    end
    return out
end

-- The measured value of a "heal for lo to hi" proc: the self-heal whose
-- average fits that range (or twice it, where it is doubled), seen 3+ times.
-- (2.5.6) Krol'dok's heal on block, from what this client gives: heals
-- counted on you (UNIT_COMBAT "HEAL", amount secret) in fights with 4+
-- pieces, each worth the tooltip's average 18 (14-22), x2 in a Stronghold.
-- Other heals in those fights (a potion, a healer) count too: an upper bound.
-- Returns { effHps, n, name, blocks, perBlock, fights, estimated = true } or nil.
function S:KrolHeal()
    local heals, amount, time, blocks, fights = 0, 0, 0, 0, 0
    for i, p in ipairs(TRM.char.pulls or {}) do
        if i > 40 then break end
        if (p.kdWorn or 0) >= 4 and (p.duration or 0) > 0 and p.healsSeen then
            heals = heals + p.healsSeen
            amount = amount + p.healsSeen * 18 * (p.strong and 2 or 1)
            time = time + p.duration
            local h = p.hit or {}
            blocks = blocks + (h.block or 0) + (h.blockPart or 0)
            fights = fights + 1
        end
    end
    if fights == 0 or time <= 0 then return nil end
    return { effHps = amount / time, n = heals, name = "Krol'dok", blocks = blocks, fights = fights,
        perBlock = blocks > 0 and heals / blocks or nil, estimated = true }
end

function S:MeasuredProc(lo, hi)
    local best
    for name, o in pairs(self:SelfHeals()) do
        if o.n >= 3 and o.avg >= lo * 0.9 and o.avg <= hi * 2 * 1.1 then
            if not best or o.n > best.n then best = o best.name = name end
        end
    end
    -- no combat log on this client: Krol'dok's heal (14-22) from the heals counted
    if not best and lo == 14 and hi == 22 then best = self:KrolHeal() end
    return best
end

-- Average damage taken per second over your recent measured fights.
-- Returns phys, magic, fights, blocksPerSec (nil when nothing is measured).
-- (2.4.1) This client keeps the combat log from add-ons, so p.dmgMeasured is
-- never set. A pull without it uses what Core.lua does record (Insights.lua
-- TRM:HitSummary): the game's damage meter, or the health lost plus the regen
-- of the fight; the physical part is the share of hits counted physical
-- (UNIT_COMBAT school); blocks are the full + partial blocks counted. A pull
-- without counted hits is skipped (no physical share to use).
local function FromCounts(p)
    if not (TRM.HitSummary and p.hit) then return nil end
    local s = TRM:HitSummary(p, true)
    local h = s and s.h
    if not (h and (h.n or 0) > 0) then return nil end
    local taken = s.dmg or (s.lost and s.lost > 0 and (s.potential or 0) + s.lost) or (s.covered and 0) or nil
    if not taken then return nil end
    local share = (h.phys or 0) / h.n
    return taken * share, taken * (1 - share), (h.block or 0) + (h.blockPart or 0)
end

function S:DamageTaken()
    local phys, magic, time, n, blocks = 0, 0, 0, 0, 0
    for i, p in ipairs(TRM.char.pulls or {}) do
        if i > 40 then break end
        if (p.duration or 0) > 0 then
            if p.dmgMeasured then
                phys, magic = phys + (p.dmgPhys or 0), magic + (p.dmgMagic or 0)
                blocks = blocks + (p.blocks or 0)
                time = time + p.duration
                n = n + 1
            else
                local ok, ph, mg, bl = pcall(FromCounts, p)
                if ok and ph then
                    phys, magic, blocks = phys + ph, magic + mg, blocks + bl
                    time = time + p.duration
                    n = n + 1
                end
            end
        end
    end
    if n == 0 or time <= 0 then return nil end
    return phys / time, magic / time, n, blocks / time
end

-------------------------------------------------------------------------------
-- Values in hp/s
-------------------------------------------------------------------------------
local function Armor()
    if not UnitArmor then return nil end
    local ok, base, effective = pcall(UnitArmor, "player")
    local v = ok and (effective or base)
    return Usable(v) and v or nil
end

-- Share of physical damage your armor removes against a mob of `level`.
local function Reduction(armor, level)
    local k = 400 + 85 * level
    return armor / (armor + k)
end

-- Physical damage per second saved by `extra` armor (negative = lost).
function S:ArmorHPS(extra, physDPS)
    local armor = Armor()
    if not (armor and physDPS and physDPS > 0) then return nil end
    local lvl = UnitLevel("player") + 1          -- the mobs you farm sit around your level
    local r0 = math.min(0.75, Reduction(armor, lvl))
    local r1 = math.min(0.75, Reduction(math.max(0, armor + extra), lvl))
    -- what you take now is after r0: the raw hit is taken / (1 - r0)
    return physDPS * (r1 - r0) / (1 - r0)
end

function S:SpiritHPS(spirit, hp5)
    local m = TRM:Current()
    return (spirit or 0) * (m.hpsPerSpiritCombat or 0) + (hp5 or 0) / 5
end

-------------------------------------------------------------------------------
-- Set bonuses, from the tooltip
-------------------------------------------------------------------------------
local function TooltipLines(link)
    if not (C_TooltipInfo and C_TooltipInfo.GetHyperlink) then return nil end
    local ok, data = pcall(C_TooltipInfo.GetHyperlink, link)
    if ok and data and data.lines then return data.lines end
end

-- { name, pieces = {names}, bonuses = { {n, text, armor, def, sta, spi, hp5, proc} } } or nil
local setCache = {}
TRM.memCaches = TRM.memCaches or {}     -- (2.5.7) name -> { get, clear }: TRM:MemReport and Optimize now
TRM.memCaches["Item sets (SetInfo)"] = { function() return setCache end, function() wipe(setCache) end }
function S:SetInfo(link)
    local id = tonumber(link and link:match("item:(%d+)"))
    if not id then return nil end
    if setCache[id] ~= nil then return setCache[id] or nil end
    local lines = TooltipLines(link)
    local info
    for i, line in ipairs(lines or {}) do
        local t = line.leftText or ""
        local name, have, total = t:match("^(.-) %((%d+)/(%d+)%)$")
        if name and not info then
            info = { name = name, total = tonumber(total), pieces = {}, bonuses = {} }
            for j = i + 1, i + tonumber(total) do
                local pn = lines[j] and lines[j].leftText
                if pn then info.pieces[#info.pieces + 1] = strtrim(pn) end
            end
        end
        local n, text = t:match("^%((%d+)%) Set: (.+)$")
        if n and info then
            local l = text:lower()
            local b = { n = tonumber(n), text = text }
            b.armor = tonumber(l:match("%+(%d+) armor") or l:match("armor by (%d+)"))
            b.def = tonumber(l:match("defense %+(%d+)") or l:match("defense by (%d+)"))
            b.spi = tonumber(l:match("%+(%d+) spirit"))
            b.sta = (not l:find("chance")) and tonumber(l:match("%+(%d+) stamina") or l:match("stamina by (%d+)")) or nil
            b.hp5 = tonumber(l:match("(%d+) health per 5") or l:match("(%d+) health every 5"))
            b.proc = l:find("chance") ~= nil
            if b.proc then
                -- "Chance on block to heal for 14 to 22. Healing is doubled in Strongholds and Cities."
                local lo, hi = l:match("heal for (%d+) to (%d+)")
                if lo then
                    b.healLo, b.healHi = tonumber(lo), tonumber(hi)
                    b.healAvg = (tonumber(lo) + tonumber(hi)) / 2
                    b.onBlock = l:find("block") ~= nil
                    b.doubledIn = l:find("doubled in") and l:match("doubled in ([^%.]+)") or nil
                end
                -- "chance to increase your Stamina by 1 for 30 sec, stacking up to 20 times"
                local per, stacks = l:match("stamina by (%d+).-up to (%d+) times")
                if per then b.staStack = tonumber(per) * tonumber(stacks) end
                -- "chance to increase your armor by 300 for 10 sec"
                local procArmor = l:match("armor by (%d+)")
                if procArmor then
                    b.armorProc = tonumber(procArmor)
                    b.armor = nil              -- not a flat bonus
                end
                b.sta = nil
            end
            table.insert(info.bonuses, b)
        end
    end
    setCache[id] = info or false
    return info
end

-- How many pieces of a set you wear now.
function S:SetWorn(setName)
    local n = 0
    for inv = 1, 19 do
        local l = GetInventoryItemLink("player", inv)
        if l then
            local si = self:SetInfo(l)
            if si and si.name == setName then n = n + 1 end
        end
    end
    return n
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
f:SetScript("OnEvent", function() S.verdicts = nil end)

-------------------------------------------------------------------------------
-- Verdict for an item against what you wear in its slot
-------------------------------------------------------------------------------
local SLOTS = {
    INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 },
    INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 },
    INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 }, INVTYPE_CLOAK = { 15 },
    INVTYPE_WEAPON = { 16, 17 }, INVTYPE_WEAPONMAINHAND = { 16 }, INVTYPE_2HWEAPON = { 16 },
    INVTYPE_SHIELD = { 17 }, INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_HOLDABLE = { 17 },
}

-- Returns a table:
--   { regen, armorHPS, defHPS, total, dSpi, dHp5, dArmor, dDef, dSta, wornName,
--     setName, setNow, setAfter, setGained = {bonus...}, procs = {text}, measured = fights }
function S:Verdict(link)
    local GetInstant = GetItemInfoInstant or (C_Item and C_Item.GetItemInfoInstant)
    if not (link and GetInstant) then return nil end
    local _, _, _, equipLoc = GetInstant(link)
    local slots = equipLoc and SLOTS[equipLoc]
    if not slots then return nil end
    local new = TRM:LinkStats(link)
    -- compare with the weaker piece where there are two slots
    local worn, wornLink, wornScore
    for _, inv in ipairs(slots) do
        local l = GetInventoryItemLink("player", inv)
        if l == link then return nil end
        local st = l and TRM:LinkStats(l)
        local sc = st and (S:SpiritHPS(st.spi, st.hp5)) or -1
        if wornScore == nil or sc < wornScore then worn, wornLink, wornScore = st, l, sc end
    end
    worn = worn or {}
    local v = {}
    v.dSpi = (new.spi or 0) - (worn.spi or 0)
    v.dHp5 = (new.hp5 or 0) - (worn.hp5 or 0)
    v.dArmor = (new.armor or 0) - (worn.armor or 0)
    v.dDef = (new.def or 0) - (worn.def or 0)
    v.dSta = (new.sta or 0) - (worn.sta or 0)
    v.wornName = wornLink and TRM.API.GetItemInfo(wornLink) or nil

    -- set bonuses: what this piece would switch on (and what the worn piece switches off)
    v.procs, v.procBonuses = {}, {}
    local si = self:SetInfo(link)
    if si then
        local now = self:SetWorn(si.name)
        local wornSet = wornLink and self:SetInfo(wornLink)
        local after = now + 1 - ((wornSet and wornSet.name == si.name) and 1 or 0)
        v.setName, v.setNow, v.setAfter, v.setTotal = si.name, now, after, si.total
        v.setGained = {}
        for _, b in ipairs(si.bonuses) do
            if b.n > now and b.n <= after then
                table.insert(v.setGained, b)
                v.dArmor = v.dArmor + (b.armor or 0)
                v.dDef = v.dDef + (b.def or 0)
                v.dSta = v.dSta + (b.sta or 0)
                v.dSpi = v.dSpi + (b.spi or 0)
                v.dHp5 = v.dHp5 + (b.hp5 or 0)
                if b.healAvg or b.staStack or b.armorProc then
                    table.insert(v.procBonuses, b)
                elseif b.proc then
                    table.insert(v.procs, string.format("(%d) %s", b.n, b.text))
                end
            end
        end
        v.nextBonus = nil
        for _, b in ipairs(si.bonuses) do
            if b.n > after then v.nextBonus = b break end
        end
    end
    -- a set piece you wear now, swapped for something else, loses its bonuses
    local wornSet = wornLink and self:SetInfo(wornLink)
    if wornSet and not (si and si.name == wornSet.name) then
        local now = self:SetWorn(wornSet.name)
        for _, b in ipairs(wornSet.bonuses) do
            if b.n == now then        -- the highest tier you have falls off
                v.dArmor = v.dArmor - (b.armor or 0)
                v.dDef = v.dDef - (b.def or 0)
                v.dSta = v.dSta - (b.sta or 0)
                v.lostSet = wornSet.name
            end
        end
    end

    local phys, _, fights, blocksPerSec = self:DamageTaken()
    v.measured, v.physDPS, v.blocksPerSec = fights, phys, blocksPerSec
    v.regen = self:SpiritHPS(v.dSpi, v.dHp5)
    v.armorHPS = self:ArmorHPS(v.dArmor, phys)
    v.defHPS = phys and phys * v.dDef * 0.0012 or nil

    -- procs: your measured blocks x an assumed chance (the game doesn't say it)
    local A = self:Assumptions()
    v.procHPS, v.procLines, v.staBuffer = 0, {}, 0
    local zone = (GetRealZoneText and GetRealZoneText() or ""):lower()
    for _, b in ipairs(v.procBonuses) do
        if b.healAvg then
            local double = b.doubledIn and (zone:find("stronghold") or zone:find("city") or zone:find("orgrimmar")
                or zone:find("undercity") or zone:find("thunder bluff"))
            local heal = b.healAvg * (double and 2 or 1)
            -- already wearing enough pieces: the proc's real healing, measured
            local m = b.healLo and (v.setNow or 0) >= b.n and self:MeasuredProc(b.healLo, b.healHi)
            if m then
                v.procHPS = v.procHPS + m.effHps
                table.insert(v.procLines, { string.format(L2("  heal on block (%d pieces): measured, %d procs in your fights", "  cura ao bloquear (%d peças): medida, %d procs nas suas lutas"), b.n, m.n), m.effHps })
            elseif b.onBlock and blocksPerSec and A.procChance then
                local h = blocksPerSec * A.procChance * heal
                v.procHPS = v.procHPS + h
                table.insert(v.procLines, { string.format(L2("  heal on block (%d pieces): %.2f blocks/s x %d%% x %d%s", "  cura ao bloquear (%d peças): %.2f bloqueios/s x %d%% x %d%s"), b.n, blocksPerSec,
                    A.procChance * 100, heal, double and L2(" (doubled here)", " (dobrada aqui)") or ""), h })
            elseif b.onBlock and blocksPerSec then
                table.insert(v.procLines, { string.format(L2("  heal on block (%d pieces): you block %.2f/s, heals %d; chance not published - not counted", "  cura ao bloquear (%d peças): você bloqueia %.2f/s, cura %d; chance não publicada - não conta"), b.n, blocksPerSec, heal) })
            else
                table.insert(v.procLines, { string.format(L2("  heal on block (%d pieces): needs your blocks - fight with a shield", "  cura ao bloquear (%d peças): precisa dos seus bloqueios - lute de escudo"), b.n) })
            end
        end
        if b.staStack then
            v.staBuffer = v.staBuffer + b.staStack * 10
            table.insert(v.procLines, { string.format(L2("  Stamina stacks (%d pieces): up to +%d HP in long fights", "  Vigor acumulado (%d peças): até +%d de vida em lutas longas"), b.n, b.staStack * 10) })
        end
        if b.armorProc then
            local h = A.armorUptime and self:ArmorHPS(b.armorProc * A.armorUptime, phys) or nil
            if h then v.procHPS = v.procHPS + h end
            table.insert(v.procLines, { A.armorUptime and string.format(L2("  armor proc (%d pieces): +%d armor x %d%% uptime", "  proc de armadura (%d peças): +%d de armadura x %d%% do tempo ativo"), b.n, b.armorProc, A.armorUptime * 100)
                or string.format(L2("  armor proc (%d pieces): +%d armor; uptime not published - not counted", "  proc de armadura (%d peças): +%d de armadura; tempo ativo não publicado - não conta"), b.n, b.armorProc), h })
        end
    end
    v.total = v.regen + (v.armorHPS or 0) + (v.defHPS or 0) + v.procHPS
    return v
end

-- Tooltip lines.
function S:AddLines(tooltip, link, Head)
    local ok, v = pcall(self.Verdict, self, link)
    if not ok or not v then return end
    if v.dSpi == 0 and v.dHp5 == 0 and v.dArmor == 0 and v.dDef == 0 then return end
    Head()
    local function hps(x) return string.format("%+.2f hp/s", x) end
    local col = v.total > 0.02 and "|cff4cff66" or (v.total < -0.02 and "|cffff6e62" or "|cffbbbbbb")
    local word = v.total > 0.02 and L2("worth it", "vale a pena") or (v.total < -0.02 and L2("keep yours", "fique com o seu") or L2("about even", "quase igual"))
    tooltip:AddDoubleLine(L2("Sustain vs ", "Resistência contra ") .. (v.wornName or L2("empty slot", "espaço vazio")), col .. word .. "  " .. hps(v.total) .. "|r", 1, 0.82, 0, 1, 1, 1)
    if v.dSpi ~= 0 or v.dHp5 ~= 0 then
        tooltip:AddDoubleLine(string.format(L2("  regen (%+d Spirit%s)", "  regeneração (%+d de Espírito%s)"), v.dSpi, v.dHp5 ~= 0 and string.format(", %+d HP5", v.dHp5) or ""),
            hps(v.regen), 0.8, 0.8, 0.8, 0.8, 0.8, 0.8)
    end
    if v.dArmor ~= 0 then
        if v.armorHPS then
            tooltip:AddDoubleLine(string.format(L2("  damage saved (%+d armor)", "  dano evitado (%+d de armadura)"), v.dArmor), hps(v.armorHPS), 0.8, 0.8, 0.8, 0.8, 0.8, 0.8)
        else
            tooltip:AddLine(string.format(L2("  %+d armor: not weighed yet (fight a few times so I can measure your damage taken)", "  %+d de armadura: ainda não pesada (lute algumas vezes para eu medir o dano que você leva)"), v.dArmor), 0.6, 0.6, 0.6, true)
        end
    end
    if v.dDef ~= 0 and v.defHPS then
        tooltip:AddDoubleLine(string.format(L2("  damage saved (%+d Defense)", "  dano evitado (%+d de Defesa)"), v.dDef), hps(v.defHPS), 0.8, 0.8, 0.8, 0.8, 0.8, 0.8)
    end
    if v.dSta ~= 0 then
        tooltip:AddDoubleLine(string.format(L2("  health buffer (%+d Stamina)", "  reserva de vida (%+d de Vigor)"), v.dSta), string.format(L2("%+d HP", "%+d de vida"), v.dSta * 10), 0.8, 0.8, 0.8, 0.8, 0.8, 0.8)
    end
    if v.setName then
        tooltip:AddLine(string.format(L2("  %s: %d -> %d of %d%s", "  %s: %d -> %d de %d%s"), v.setName, v.setNow, v.setAfter, v.setTotal,
            v.nextBonus and string.format(L2("  (next: (%d) %s)", "  (próximo: (%d) %s)"), v.nextBonus.n, v.nextBonus.text) or ""), 0.85, 0.75, 0.45, true)
    end
    for _, pl in ipairs(v.procLines or {}) do
        if pl[2] then
            tooltip:AddDoubleLine(pl[1], hps(pl[2]), 0.8, 0.8, 0.8, 0.8, 0.8, 0.8)
        else
            tooltip:AddLine(pl[1], 0.8, 0.8, 0.8, true)
        end
    end
    if #(v.procLines or {}) > 0 then
        local A = self:Assumptions()
        if A.procChance or A.armorUptime then
            tooltip:AddLine(string.format(L2("  your proc numbers: chance %s, armor uptime %s (/trm assume)", "  seus números de proc: chance %s, tempo ativo da armadura %s (/trm assume)"),
                A.procChance and (A.procChance * 100 .. "%") or "-", A.armorUptime and (A.armorUptime * 100 .. "%") or "-"), 0.5, 0.5, 0.5, true)
        end
    end
    for _, pr in ipairs(v.procs) do tooltip:AddLine(L2("  not counted (chance unknown): ", "  não conta (chance desconhecida): ") .. pr, 0.6, 0.6, 0.6, true) end
    if v.lostSet then tooltip:AddLine(string.format(L2("  you'd lose a %s bonus", "  você perderia um bônus de %s"), v.lostSet), 1, 0.5, 0.4) end
    if v.physDPS then
        tooltip:AddLine(string.format(L2("  from your last %d fights: %.1f physical damage/s taken", "  das suas últimas %d lutas: %.1f de dano físico/s recebido"), v.measured, v.physDPS), 0.5, 0.5, 0.5)
    end
end

-- Sets known ahead of time, so Home can explain them before the game has
-- loaded a piece. Copied from the in-game tooltip (Krol'dok Warplate Chest).
S.KNOWN = {
    ["Krol'dok Battlegear"] = {
        name = "Krol'dok Battlegear", total = 5,
        zone = "Krol'dok Stronghold",      -- (2.2.0) where its pieces drop (TRC's item database)
        pieces = { "Krol'dok Warplate Helmet", "Krol'dok Warplate Pauldrons", "Krol'dok Warplate Chest",
            "Krol'dok Warplate Legplates", "Krol'dok Warplate Gauntlets" },
        bonuses = {
            { n = 2, text = "+100 Armor.", armor = 100 },
            { n = 3, text = "Increased Defense +5.", def = 5 },
            { n = 4, text = "Chance on block to heal for 14 to 22. Healing is doubled in Strongholds and Cities.",
              proc = true, healAvg = 18, healLo = 14, healHi = 22, onBlock = true, doubledIn = "strongholds and cities" },
            { n = 5, text = "Taking damage has a high chance to increase your Stamina by 1 for 30 sec, stacking up to 20 times.",
              proc = true, staStack = 20 },
        },
    },
}

-- Proc numbers the game doesn't publish. Nothing is guessed: they count only
-- once you set them (/trm assume chance 15 | /trm assume uptime 30).
function S:Assumptions()
    local a = TRM.db.assume or {}
    return { procChance = a.chance and a.chance / 100 or nil, armorUptime = a.uptime and a.uptime / 100 or nil }
end

-------------------------------------------------------------------------------
-- A whole set against what you wear in its slots ("Krol'dok or more Spirit?")
-------------------------------------------------------------------------------
-- Item IDs of a set's pieces, by name: the add-on's item sources and
-- (2.2.0) the drops of the set's zone in TRC's item database (no other
-- add-on is asked).
local function PieceIDs(si)
    local ids, seen = {}, {}
    local want = {}
    for _, n in ipairs(si.pieces) do want[n:lower()] = true end
    local IS = TRM.ItemSource
    local zone = si.zone or (S.KNOWN[si.name or ""] and S.KNOWN[si.name].zone)
    if IS and zone then
        for _, zid in ipairs(IS:ZoneIdsByName(zone)) do
            for _, id in ipairs(IS:ItemsDroppedInZone(zid)) do
                local name = not seen[id] and TRM.API.GetItemInfo(id)
                if name and want[name:lower()] then
                    seen[id] = true
                    ids[#ids + 1] = id
                elseif not name and not seen[id] and C_Item and C_Item.RequestLoadItemDataByID then
                    C_Item.RequestLoadItemDataByID(id)   -- named next time
                end
            end
        end
    end
    for id in pairs(TRM.Sources or {}) do
        local name = TRM.API.GetItemInfo(id)
        if name and want[name:lower()] and not seen[id] then seen[id] = true ids[#ids + 1] = id end
    end
    return ids
end

-- Returns { name, pieces, found, dSpi, dArmor, dDef, dSta, regen, armorHPS, defHPS, procHPS, staBuffer,
--   total, spiritToMatch, phys, fights } or nil while item data loads.
function S:SetPlan(anyLink)
    local si = anyLink and self:SetInfo(anyLink)
    if not si then return nil end
    local plan = { name = si.name, pieces = si.total, found = 0, dSpi = 0, dHp5 = 0, dArmor = 0, dDef = 0, dSta = 0 }
    local GetInstant = GetItemInfoInstant or (C_Item and C_Item.GetItemInfoInstant)
    for _, id in ipairs(PieceIDs(si)) do
        local _, link = TRM.API.GetItemInfo(id)
        if not link and C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
        local loc = link and GetInstant and select(4, GetInstant(link))
        local slot = loc and SLOTS[loc] and SLOTS[loc][1]
        if link and slot then
            local new = TRM:LinkStats(link)
            local wl = GetInventoryItemLink("player", slot)
            local worn = wl and TRM:LinkStats(wl) or {}
            plan.dSpi = plan.dSpi + (new.spi or 0) - (worn.spi or 0)
            plan.dHp5 = plan.dHp5 + (new.hp5 or 0) - (worn.hp5 or 0)
            plan.dArmor = plan.dArmor + (new.armor or 0) - (worn.armor or 0)
            plan.dDef = plan.dDef + (new.def or 0) - (worn.def or 0)
            plan.dSta = plan.dSta + (new.sta or 0) - (worn.sta or 0)
            plan.found = plan.found + 1
        end
    end
    -- every bonus of the full set
    local A = self:Assumptions()
    local phys, _, fights, bps = self:DamageTaken()
    plan.phys, plan.fights, plan.procHPS, plan.staBuffer = phys, fights, 0, 0
    for _, b in ipairs(si.bonuses) do
        plan.dArmor = plan.dArmor + (b.armor or 0)
        plan.dDef = plan.dDef + (b.def or 0)
        plan.dSta = plan.dSta + (b.sta or 0)
        plan.dSpi = plan.dSpi + (b.spi or 0)
        plan.dHp5 = plan.dHp5 + (b.hp5 or 0)
        if b.healAvg and b.onBlock and bps and A.procChance then
            plan.procHPS = plan.procHPS + bps * A.procChance * b.healAvg
        elseif b.healAvg and b.onBlock and b.healLo then
            -- (2.5.6) what it healed you in your own 4-piece fights, when known
            local m = self:MeasuredProc(b.healLo, b.healHi)
            if m then plan.procHPS = plan.procHPS + m.effHps end
        end
        if b.staStack then plan.staBuffer = plan.staBuffer + b.staStack * 10 end
        if b.armorProc and A.armorUptime then plan.procHPS = plan.procHPS + (self:ArmorHPS(b.armorProc * A.armorUptime, phys) or 0) end
    end
    plan.regen = self:SpiritHPS(plan.dSpi, plan.dHp5)
    plan.armorHPS = self:ArmorHPS(plan.dArmor, phys)
    plan.defHPS = phys and phys * plan.dDef * 0.0012 or nil
    plan.total = plan.regen + (plan.armorHPS or 0) + (plan.defHPS or 0) + plan.procHPS
    -- how much more Spirit would give you the same as the set
    local perSpi = self:SpiritHPS(1, 0)
    local gain = (plan.armorHPS or 0) + (plan.defHPS or 0) + plan.procHPS
    plan.spiritToMatch = perSpi > 0 and gain / perSpi or nil
    return plan
end

-- The set a piece you've seen belongs to: from your bags, wishlist or gear (first found).
function S:KnownSetLink(setName)
    local function check(link)
        local si = link and self:SetInfo(link)
        return si and (not setName or si.name == setName) and link or nil
    end
    for inv = 1, 19 do
        local l = check(GetInventoryItemLink("player", inv))
        if l then return l end
    end
    for id in pairs((TRM.Wish and TRM.Wish:List()) or {}) do
        local _, l = TRM.API.GetItemInfo(id)
        l = check(l)
        if l then return l end
    end
    for id, src in pairs(TRM.Sources or {}) do
        if type(src) == "string" and src:find("Krol'dok") then
            local _, l = TRM.API.GetItemInfo(id)
            l = check(l)
            if l then return l end
        end
    end
end

-- For Home: a set explained in plain lines, whether or not its pieces are
-- loaded yet. { name, worn, total, armor, armorPct, def, heal = {avg, hps, doubled},
-- staHP, dSpi, regen, total, phys, verdict, measured, fromPieces }
function S:SetSummary(setName)
    setName = setName or "Krol'dok Battlegear"
    local link = self:KnownSetLink(setName)
    local si = (link and self:SetInfo(link)) or S.KNOWN[setName]
    if not si then return nil end
    local plan = link and self:SetPlan(link)
    local phys, _, fights, bps = self:DamageTaken()
    local A = self:Assumptions()
    local r = { name = si.name, total = si.total, worn = self:SetWorn(si.name), phys = phys, measured = fights,
        fromPieces = plan and plan.found > 0 and plan.found or 0 }
    local armor, def = 0, 0
    for _, b in ipairs(si.bonuses) do
        armor, def = armor + (b.armor or 0), def + (b.def or 0)
        if b.healAvg then
            r.heal = { avg = b.healAvg, n = b.n, hps = (bps and A.procChance) and bps * A.procChance * b.healAvg or nil, bps = bps }
            if r.worn >= b.n and b.healLo then
                local m = self:MeasuredProc(b.healLo, b.healHi)
                if m then r.heal.measured, r.heal.procs, r.heal.name, r.heal.est = m.effHps, m.n, m.name, m.estimated end
            end
        end
        if b.staStack then r.staHP, r.staN = b.staStack * 10, b.n end
    end
    if plan and plan.found > 0 then
        armor, def = plan.dArmor, plan.dDef
        r.dSpi, r.dHp5, r.regen = plan.dSpi, plan.dHp5, plan.regen
    end
    r.armor, r.def = armor, def
    -- how much of the physical damage the extra armor removes
    local cur
    if UnitArmor then
        local okA, base, effective = pcall(UnitArmor, "player")
        cur = okA and (effective or base) or nil
    end
    if Usable(cur) then
        local k = 400 + 85 * (UnitLevel("player") + 1)
        local r0, r1 = cur / (cur + k), (cur + armor) / (cur + armor + k)
        r.armorPct = (r1 - r0) / (1 - r0) * 100
    end
    if plan and plan.found > 0 and phys then
        r.net = plan.total
        r.verdict = plan.total > 0 and "set" or "spirit"
    end
    return r
end

-- For Home: what 100 armor, 10 Defense and 10 Spirit are each worth to you.
function S:ExchangeRate()
    local phys, magic, fights = self:DamageTaken()
    local spi10 = self:SpiritHPS(10, 0)
    local arm100 = self:ArmorHPS(100, phys)
    return {
        fights = fights, phys = phys, magic = magic,
        spi10 = spi10, arm100 = arm100, def10 = phys and phys * 10 * 0.0012 or nil,
        armorInSpirit = (arm100 and spi10 > 0) and (arm100 / spi10 * 10) or nil,
    }
end

TRM.loadedFiles = TRM.loadedFiles or {}
TRM.loadedFiles["Smart.lua"] = true
