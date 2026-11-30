-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...

-- Dungeons tab logic: a solo estimate per boss from the player's own numbers,
-- a farm target, and a log of attempts that outranks the estimate.
--
-- The estimate only uses rules that have a source:
--   - in-combat regen against the guide's goal of 25% of max HP per minute
--     (KallTorak, Regen Troll Warrior guide; TRM.Guide.Formula.targetPctPerMin)
--   - the level gap to the boss
--   - hit against the hit cap for that boss (TRM.Dungeon.HitCapFor)
-- It is an estimate, never a promise; the tab says so wherever it shows one.

local D = {}
TRM.Dungeon = D

local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

D.SOLO, D.TIGHT, D.NOT = "solo", "tight", "not"
D.LABEL = { solo = "Soloable", tight = "Tight", ["not"] = "Not yet" }
D.LABEL_PT = { solo = "Dá para solar", tight = "Apertado", ["not"] = "Ainda não" }
D.COLOR = { solo = "3fe08a", tight = "ffd100", ["not"] = "ff6a5a" }
D.DOT = {
    solo = "Interface\\COMMON\\Indicator-Green",
    tight = "Interface\\COMMON\\Indicator-Yellow",
    ["not"] = "Interface\\COMMON\\Indicator-Red",
}

local function Data()
    return TRM.DungeonData or { dungeons = {}, sources = {}, tips = {}, mechanics = {}, general = {} }
end

-- Names compared loosely: case, punctuation and a leading "The" don't matter
-- ("Mekgineer Thermaplugg" = "mekgineer thermaplugg", "The Stockade" = "Stockade").
local function Norm(s)
    s = tostring(s or ""):lower():gsub("^the ", ""):gsub("[^%w]", "")
    return s
end

-- Our dungeons plus every other one DungeonJournal (Exehn) knows, read live
-- (nothing copied): its name, level range and bosses. Those bosses have no
-- level there, so they get no solo estimate until a level is known; their
-- loot table and drop chances work like ours. Built once.
local all
local function All()
    if all then return all end
    local fdj = _G.ForeverDungeonJournal_NS
    local own = Data().dungeons
    if not (fdj and type(fdj.DB) == "table") then return own end
    all = {}
    local have = {}
    -- (1.8.3) boss levels from DungeonJournal's own table ("34", or "52-53":
    -- the higher one, so the estimate never flatters you)
    local levels = type(fdj.BOSS_LEVELS) == "table" and fdj.BOSS_LEVELS or {}
    local function JLevel(dname, bname)
        local t = levels[dname]
        local s = type(t) == "table" and t[bname]
        if s == nil then return nil end
        local hi
        for n in tostring(s):gmatch("%d+") do
            n = tonumber(n)
            if n and (not hi or n > hi) then hi = n end
        end
        return hi
    end
    for _, d in ipairs(own) do
        all[#all + 1] = d
        have[d.fdj or d.name] = true
        for _, b in ipairs(d.bosses or {}) do
            if not b.level and type(b.name) == "string" then b.level = JLevel(d.fdj or d.name, b.name) end
        end
        -- each dungeon's own icon from DungeonJournal (1.5.7)
        local j = fdj.DB[d.fdj or d.name]
        if not d.icon and type(j) == "table" and type(j.icon) == "string" then d.icon = j.icon end
        -- (1.9.6) our dungeons get DungeonJournal's lists too: trash drops
        -- (Krol'dok's bind-on-equip set pieces...), the recipe tab, loot chests
        if type(j) == "table" and type(j.bosses) == "table" then
            local named = {}
            for _, b in ipairs(d.bosses or {}) do named[Norm(b.name)] = true end
            for _, b in ipairs(j.bosses) do
                if type(b.name) == "string" and (b.trash or b.recipeTab or b.lootChest) and not named[Norm(b.name)] then
                    d.bosses = d.bosses or {}
                    d.bosses[#d.bosses + 1] = { name = b.name, trash = b.trash and true or nil,
                        recipeTab = b.recipeTab and true or nil, lootChest = b.lootChest and true or nil }
                end
            end
        end
    end
    for name, j in pairs(fdj.DB) do
        if not have[name] and type(j) == "table" and type(j.bosses) == "table" then
            local lo, hi = tostring(j.level or ""):match("(%d+)%D+(%d+)")
            local bosses = {}
            for _, b in ipairs(j.bosses) do
                if type(b.name) == "string" then
                    -- trash, the recipe tab and loot chests are lists, not bosses
                    bosses[#bosses + 1] = { name = b.name, level = JLevel(name, b.name),
                        trash = b.trash and true or nil, recipeTab = b.recipeTab and true or nil,
                        lootChest = b.lootChest and true or nil }
                end
            end
            if #bosses > 0 then
                all[#all + 1] = { key = "fdj:" .. name, name = name, fdj = name, journal = true,
                    icon = type(j.icon) == "string" and j.icon or nil,
                    min = tonumber(lo) or 0, max = tonumber(hi) or tonumber(lo) or 0, bosses = bosses }
            end
        end
    end
    return all
end

-- Every dungeon, lowest level first.
function D:List()
    local list = {}
    for _, d in ipairs(All()) do list[#list + 1] = d end
    table.sort(list, function(a, b)
        if a.min ~= b.min then return a.min < b.min end
        return a.name < b.name
    end)
    return list
end

function D:Find(dungeonKey)
    for _, d in ipairs(All()) do
        if d.key == dungeonKey then return d end
    end
end

function D:Boss(dungeonKey, bossName)
    local d = self:Find(dungeonKey)
    if not d then return nil end
    for _, b in ipairs(d.bosses) do
        if b.name == bossName then return b, d end
    end
end

function D.BossKey(dungeonKey, bossName)
    return dungeonKey .. "/" .. bossName
end

function D:Source(id)
    return Data().sources[id]
end

-- Tips and mechanics with their source attached; nothing without one.
local function IsPt() return TRM.db and TRM.db.lang == "pt" end

-- (1.9.5) Text in the player's language: the Portuguese field when it exists.
local function Pick(en, pt)
    if pt and IsPt() then return pt end
    return en
end

local function Sourced(list)
    local out = {}
    for _, t in ipairs(list or {}) do
        local src = Data().sources[t.src]
        if src and src.url and t.text then
            out[#out + 1] = { text = Pick(t.text, t.textPt), en = t.text, source = src, kind = t.kind }
        end
    end
    return out
end

-- (1.9.2) Players who soloed this boss (or this dungeon), with the numbers
-- their own video or post states, the source attached; nothing without one.
function D:SolosFor(bossName, dungeonKey)
    local out = {}
    local function Add(list)
        for _, s in ipairs(list or {}) do
            local src = Data().sources[s.src]
            if src and src.url then
                local e = {}
                for k, v in pairs(s) do e[k] = v end
                e.source = src
                out[#out + 1] = e
            end
        end
    end
    Add((Data().solos or {})[bossName])
    Add((Data().dungeonSolos or {})[dungeonKey])
    return out
end

function D:TipsFor(bossName) return Sourced(Data().tips[bossName]) end
function D:MechanicsFor(bossName) return Sourced(Data().mechanics[bossName]) end
function D:GeneralTips() return Sourced(Data().general) end
function D:DungeonTipsFor(dungeonKey) return Sourced((Data().dungeonTips or {})[dungeonKey]) end

-- Short sourced tips for one tab of the log window (the tip strip).
function D:TipsForTab(tab)
    local out = {}
    for _, t in ipairs(Data().general or {}) do
        local src = Data().sources[t.src]
        if src and src.url and t.short then
            for _, k in ipairs(t.tabs or {}) do
                if k == tab then
                    out[#out + 1] = { short = Pick(t.short, t.shortPt), text = Pick(t.text, t.textPt), source = src }
                    break
                end
            end
        end
    end
    return out
end

-- A video with no written notes is a link, not a tip: counted apart.
local function IsVideo(e) return (e.en or e.text):find("no written notes", 1, true) ~= nil end
D.IsVideo = IsVideo

-- written tips, videos
local function Count(list)
    local tips, videos = 0, 0
    for _, e in ipairs(list) do
        if IsVideo(e) then videos = videos + 1 else tips = tips + 1 end
    end
    return tips, videos
end

function D:BossTipCount(bossName)
    return Count(self:TipsFor(bossName))
end

function D:TipCount(dungeon)
    local tips, videos = Count(self:DungeonTipsFor(dungeon.key))
    for _, b in ipairs(dungeon.bosses) do
        local t, v = Count(self:TipsFor(b.name))
        tips, videos = tips + t, videos + v
    end
    return tips, videos
end

-- "6 tips, 1 video" / "no tips yet"
function D.TipText(tips, videos)
    local parts = {}
    if tips > 0 then parts[#parts + 1] = tips .. L2(" tip", " dica") .. (tips > 1 and "s" or "") end
    if videos > 0 then parts[#parts + 1] = videos .. L2(" video", " vídeo") .. (videos > 1 and "s" or "") end
    if #parts == 0 then return L2("|cffa09d97no tips yet|r", "|cffa09d97sem dicas ainda|r") end
    return "|cff7fd99a" .. table.concat(parts, ", ") .. "|r"
end

-------------------------------------------------------------------------------
-- The player's numbers
-------------------------------------------------------------------------------
-- Hit cap for a boss `gap` levels above you. From the guide's hit advice
-- (TRM.DungeonData.hitCap, sourced); nil when no sourced number applies.
function D.HitCapFor(gap)
    local caps = Data().hitCap
    if not caps then return nil end
    local best
    for _, c in ipairs(caps) do
        if gap >= c.gap then best = c end
    end
    return best and best.pct, best and best.src
end

-- Hit from gear reads every equipped tooltip: keep it a few seconds (the HUD
-- asks four times a second). Gear changes clear it (MarkGearDirty).
function D:GearHit()
    if not self.hitAt or GetTime() - self.hitAt > 5 or not TRM.equippedCache then
        local _, _, _, _, hit = TRM:CurrentGearSet()
        self.hit = hit or 0
        self.hitAt = GetTime()
        TRM.equippedCache = TRM.equippedCache or TRM:EquippedSpirit()
    end
    return self.hit
end

function D:Player()
    local m = TRM:Current()
    local _, maxHP = TRM.Health()
    local hit = self:GearHit()
    local def
    if UnitDefense then
        local ok, base, mod = pcall(UnitDefense, "player")
        if ok and TRM.IsNumber(base) then def = base + (TRM.IsNumber(mod) and mod or 0) end
    end
    return {
        level = UnitLevel("player"),
        combatHPS = m.combatHPS,
        spirit = m.spirit,
        hp5 = m.hp5,
        maxHP = maxHP,
        hit = hit or 0,
        defense = def,
        model = m,
    }
end

-------------------------------------------------------------------------------
-- Estimate
-------------------------------------------------------------------------------
-- Returns grade, reasons (list of strings), needs (what's missing).
function D:Estimate(boss, p)
    p = p or self:Player()
    local reasons, needs = {}, {}
    local F = TRM.Guide.Formula
    local grade = D.SOLO
    local function worst(g)
        local rank = { solo = 1, tight = 2, ["not"] = 3 }
        if rank[g] > rank[grade] then grade = g end
    end

    local gap = boss.level and (boss.level - p.level) or nil
    if gap then
        if gap >= 3 then
            worst(D.NOT)
            reasons[#reasons + 1] = string.format(L2("Boss is %d levels above you.", "O chefe está %d níveis acima de você."), gap)
            needs[#needs + 1] = { what = "levels", value = gap - 2, text = string.format(L2("%d more levels", "mais %d níveis"), gap - 2) }
        elseif gap >= 1 then
            worst(D.TIGHT)
            reasons[#reasons + 1] = (gap > 1 and string.format(L2("Boss is %d levels above you.", "O chefe está %d níveis acima de você."), gap)
                or L2("Boss is 1 level above you.", "O chefe está 1 nível acima de você."))
        else
            reasons[#reasons + 1] = L2("Boss is at or below your level.", "O chefe está no seu nível ou abaixo.")
        end
    else
        reasons[#reasons + 1] = L2("Boss level unknown: graded on regen only.", "Nível do chefe desconhecido: nota só pela regen.")
    end

    -- in-combat regen vs the guide's 25% of max HP per minute
    if p.maxHP and p.maxHP > 0 then
        local pct = p.combatHPS * 60 / p.maxHP
        local goal = F.targetPctPerMin
        local ratio = pct / goal
        reasons[#reasons + 1] = string.format(L2("In-combat regen %.0f%% of max HP per minute (guide goal %.0f%%).",
            "Regen em combate de %.0f%% da vida máxima por minuto (meta do guia: %.0f%%)."),
            pct * 100, goal * 100)
        if ratio < 0.6 then
            worst(D.NOT)
        elseif ratio < 1 then
            worst(D.TIGHT)
        end
        if ratio < 1 then
            local need = TRM:SpiritForCombatPct(p.maxHP, goal, p.hp5)
            if need and need > p.spirit then
                needs[#needs + 1] = { what = "spirit", value = need - p.spirit,
                    text = string.format(L2("+%.0f Spirit (for %.0f%%/min)", "+%.0f de Espírito (para %.0f%%/min)"), need - p.spirit, goal * 100) }
            end
        end
    else
        worst(D.TIGHT)
        reasons[#reasons + 1] = L2("The game hides your max health: regen % can't be checked (use /trc regen <max HP>).",
            "O jogo esconde a sua vida máxima: não dá para conferir a regen em % (use /trc regen <vida máxima>).")
    end

    -- hit cap, only where the guide gives a number
    if gap then
        local cap = D.HitCapFor(gap)
        if cap then
            if p.hit + 0.001 < cap then
                if grade == D.SOLO then worst(D.TIGHT) end
                reasons[#reasons + 1] = string.format(L2("Hit %.1f%% under the %.0f%% cap for this boss.", "Acerto de %.1f%%, abaixo do limite de %.0f%% para este chefe."), p.hit, cap)
                needs[#needs + 1] = { what = "hit", value = cap - p.hit, text = string.format(L2("+%.1f%% hit", "+%.1f%% de acerto"), cap - p.hit) }
            else
                reasons[#reasons + 1] = string.format(L2("Hit %.1f%% reaches the %.0f%% cap.", "Acerto de %.1f%% chega ao limite de %.0f%%."), p.hit, cap)
            end
        end
    end

    -- defense against the boss's attack skill (level x 5), shown, not graded
    if boss.level and p.defense then
        local skill = boss.level * 5
        if p.defense < skill then
            needs[#needs + 1] = { what = "defense", text = string.format(L2("+%d defense (boss attack skill %d)", "+%d de defesa (perícia de ataque do chefe: %d)"), skill - p.defense, skill), info = true }
        end
    end
    return grade, reasons, needs
end

-------------------------------------------------------------------------------
-- Attempts (measured beats estimated)
-------------------------------------------------------------------------------
function D:Log(bossKey)
    TRM.char.dungeonLog = TRM.char.dungeonLog or {}
    TRM.char.dungeonLog[bossKey] = TRM.char.dungeonLog[bossKey] or {}
    return TRM.char.dungeonLog[bossKey]
end

-- Measured grade from your own attempts, or nil when there are none.
function D:Measured(bossKey)
    local log = TRM.char.dungeonLog and TRM.char.dungeonLog[bossKey]
    if not log or #log == 0 then return nil end
    local last, solos, deaths = log[1], 0, 0
    for i = 1, math.min(#log, 5) do
        if log[i].r == "solo" then solos = solos + 1 else deaths = deaths + 1 end
    end
    if last.r == "solo" and deaths == 0 then return D.SOLO, solos, deaths end
    if last.r == "died" and solos == 0 then return D.NOT, solos, deaths end
    return D.TIGHT, solos, deaths
end

-- The grade shown: measured when you have tried, else the estimate.
function D:Grade(dungeonKey, boss, p)
    local measured = self:Measured(D.BossKey(dungeonKey, boss.name))
    if measured then return measured, true end
    return (self:Estimate(boss, p)), false
end

-------------------------------------------------------------------------------
-- Farm target
-------------------------------------------------------------------------------
function D:Target()
    local t = TRM.char and TRM.char.farmTarget
    if not t then return nil end
    local boss, dungeon = self:Boss(t.dungeon, t.boss)
    if not boss then return nil end
    return boss, dungeon
end

function D:SetTarget(dungeonKey, bossName)
    if dungeonKey then
        TRM.char.farmTarget = { dungeon = dungeonKey, boss = bossName }
        TRM:Print(L2("farm target: ", "alvo de farm: ") .. bossName .. L2(". The regen window now shows what's missing for it.", ". A janela de regen agora mostra o que falta para ele."))
    else
        TRM.char.farmTarget = nil
        TRM:Print(L2("farm target cleared.", "alvo de farm removido."))
    end
    -- (1.8.6) "Farming <item>" only while the target is the boss that drops it
    local fi = TRM.char.farmItem
    if fi then
        local boss, dungeon
        if TRM.Wish and TRM.Wish.DropFor then boss, dungeon = TRM.Wish:DropFor(fi) end
        if not dungeonKey or not boss or dungeon.key ~= dungeonKey or boss.name ~= bossName then
            TRM.char.farmItem = nil
        end
    end
    if TRM.RefreshHUD then TRM:RefreshHUD() end
    if TRM.RefreshBook then TRM:RefreshBook() end
end

-- One line for the regen window: what's still missing for the target.
function D:TargetLine()
    local boss, dungeon = self:Target()
    if not boss then return nil end
    local measured = self:Measured(D.BossKey(dungeon.key, boss.name))
    local grade, _, needs = self:Estimate(boss)
    self.lastNeeds, self.lastGrade, self.lastMeasured = needs, measured or grade, measured ~= nil
    local parts = {}
    for _, n in ipairs(needs) do
        if not n.info then parts[#parts + 1] = n.text end
    end
    local g = measured or grade
    local text
    if #parts > 0 then
        text = L2("need ", "falta ") .. table.concat(parts, ", ")
    else
        text = "|cff" .. D.COLOR[g] .. L2(D.LABEL[g], D.LABEL_PT[g]) .. (measured and "" or L2(" (estimate)", " (estimativa)")) .. "|r"
    end
    return boss.name, text, g
end

-- Every known boss by lowercase name: { boss, dungeon } (built once).
function D:BossIndex()
    if self.index then return self.index end
    local idx = {}
    for _, d in ipairs(All()) do
        for _, b in ipairs(d.bosses or {}) do
            local k = b.name:lower()
            idx[k] = idx[k] or {}
            table.insert(idx[k], { boss = b, dungeon = d })
        end
    end
    self.index = idx
    return idx
end

-- The boss fought in a pull, if any: the farm target first, then any known
-- boss among the enemies (the one in this zone when two share a name).
function D:BossInPull(p)
    if not (p and p.enemyNames) then return nil end
    local idx = self:BossIndex()
    local tBoss, tDungeon = self:Target()
    local zone = (p.zone or ""):lower()
    for _, n in ipairs(p.enemyNames) do
        local k = n:lower()
        if tBoss and k == tBoss.name:lower() then return tBoss, tDungeon end
    end
    for _, n in ipairs(p.enemyNames) do
        local hits = idx[n:lower()]
        if hits then
            for _, h in ipairs(hits) do
                local dn = (h.dungeon.name or ""):lower()
                if zone ~= "" and (zone:find(dn, 1, true) or dn:find(zone, 1, true)) then return h.boss, h.dungeon end
            end
            return hits[1].boss, hits[1].dungeon
        end
    end
end

-- After each pull: any known boss you fought is logged with your real
-- numbers. Leaving combat alive counts as a solo; dying, as a loss. The
-- measured grade then replaces the estimate in the Dungeons tab.
function D:OnPullEnd(p)
    local boss, dungeon = self:BossInPull(p)
    if not boss then return end
    -- in a group the kill says nothing about soloing it: not logged
    local grouped = (IsInGroup and IsInGroup()) or (GetNumGroupMembers and (GetNumGroupMembers() or 0) > 1)
    if grouped then return end
    local result = p.died and "died" or "solo"
    local log = self:Log(D.BossKey(dungeon.key, boss.name))
    table.insert(log, 1, {
        t = p.date or time(), r = result, d = p.duration or 0,
        lvl = p.level, spi = p.spirit, hp5 = p.hp5,
        hps = p.combatHPS or p.avgHPS, healed = p.effective,
    })
    while #log > 20 do table.remove(log) end
    p.target = boss.name
    p.targetResult = result
    TRM:Print(string.format(L2("%s (%s): |cff%s%s|r in %s with %d Spirit - saved to Dungeons.",
        "%s (%s): |cff%s%s|r em %s com %d de Espírito - salvo em Masmorras."), boss.name, dungeon.name,
        result == "solo" and "3fe08a" or "ff6a5a", result == "solo" and "solo" or L2("died", "morreu"), TRM.FormatTime(p.duration or 0), p.spirit or 0))
    -- the window refreshed before this hook ran: show the new try now
    if TRM.RefreshBook then TRM:RefreshBook() end
    if TRM.RefreshHUD then TRM:RefreshHUD() end
end

-------------------------------------------------------------------------------
-- Loot worth having: Spirit / HP5 items this boss drops that the gear
-- database knows. Uses the item sources ("Boss, Dungeon") and, when the
-- DungeonJournal addon is loaded, its boss loot tables.
-------------------------------------------------------------------------------
function D:Loot(dungeon, boss)
    local found, seen = {}, {}
    local items = TRM.db.items or {}
    local function add(id)
        if seen[id] or not items[id] then return end
        seen[id] = true
        local s = items[id]
        found[#found + 1] = { id = id, spi = s[1] or 0, hp5 = s[6] or 0 }
    end
    local want = boss.name:lower()
    for id, src in pairs(TRM.Sources or {}) do
        local b = type(src) == "string" and src:match("^(.-),")
        if b and b:lower() == want then add(id) end
    end
    local fdj = _G.ForeverDungeonJournal_NS
    local db = fdj and fdj.DB and fdj.DB[dungeon.fdj or dungeon.name]
    if db and db.bosses then
        for _, b in ipairs(db.bosses) do
            if b.name and b.name:lower() == want then
                for _, l in ipairs(b.loot or {}) do
                    if type(l[1]) == "number" then add(l[1]) end
                end
            end
        end
    end
    table.sort(found, function(a, b) return a.spi + a.hp5 * 2 > b.spi + b.hp5 * 2 end)
    return found
end

-- OneForAll's drop chances for a boss: { [itemID] = percent } or nil. Indexed
-- once by loose names; a boss whose dungeon is named differently there is
-- still found by its own name.
local chanceIndex, chanceByBoss
function D:ChanceTable(dungeon, boss)
    local ofa = _G.OneForAll
    local t = ofa and ofa.DUNGEON_DROP_CHANCE
    if type(t) ~= "table" then return nil end
    if not chanceIndex then
        chanceIndex, chanceByBoss = {}, {}
        for dn, bosses in pairs(t) do
            if type(bosses) == "table" then
                local nd = Norm(dn)
                chanceIndex[nd] = chanceIndex[nd] or {}
                for bn, items in pairs(bosses) do
                    if type(items) == "table" then
                        local nb = Norm(bn)
                        chanceIndex[nd][nb] = items
                        chanceByBoss[nb] = chanceByBoss[nb] or items
                    end
                end
            end
        end
    end
    local nb = Norm(boss.name)
    for _, dn in ipairs({ dungeon.fdj, dungeon.name, dungeon.key }) do
        local d = dn and chanceIndex[Norm(dn)]
        if d and d[nb] then return d[nb] end
    end
    return chanceByBoss[nb]
end

-- DungeonJournal's record of a boss (npcID, displayID, loot), by name.
function D:JournalBoss(dungeon, boss)
    local fdj = _G.ForeverDungeonJournal_NS
    local db = fdj and fdj.DB and fdj.DB[dungeon.fdj or dungeon.name]
    local want = Norm(boss.name)
    for _, b in ipairs(db and db.bosses or {}) do
        if b.name and Norm(b.name) == want then return b end
        for _, a in ipairs(b.aliases or {}) do
            if Norm(a) == want then return b end
        end
    end
end

-- (1.8.3) Trash drops, the recipe tab, a loot chest: a list, not a boss to beat.
function D:IsList(dungeon, boss)
    if not boss then return false end
    if boss.trash or boss.recipeTab or boss.lootChest then return true end
    local b = dungeon and self:JournalBoss(dungeon, boss)
    return b and (b.trash or b.recipeTab or b.lootChest) and true or false
end

-- Put the boss's portrait on a texture: DungeonJournal's baked picture when it
-- has one, else the game draws it from the creature's look. False when no look
-- is known (the caller keeps its own icon).
function D:Portrait(texture, dungeon, boss)
    local fdj = _G.ForeverDungeonJournal_NS
    local b = fdj and self:JournalBoss(dungeon, boss)
    if not b then return false end
    -- (1.8.3) the lists that aren't a boss: DungeonJournal's own icons
    local special = b.recipeTab and "Interface\\Icons\\INV_Scroll_05"
        or b.lootChest and "Interface\\Icons\\INV_Box_01"
        or b.trash and "Interface\\AddOns\\ForeverDungeonJournal\\Media\\TrashDropsIcon"
    if special then
        texture:SetTexture(special)
        texture:SetTexCoord(0, 1, 0, 1)
        return true
    end
    local display = b.displayID
    if type(display) ~= "number" and fdj.STATIC_DISPLAY_IDS and b.npcID then
        display = fdj.STATIC_DISPLAY_IDS[b.npcID]
    end
    if type(display) ~= "number" then return false end
    texture:SetTexCoord(0, 1, 0, 1)
    if fdj.SetBakedPortrait then
        local ok, done = pcall(fdj.SetBakedPortrait, texture, display)
        if ok and done then return true end
    end
    if SetPortraitTextureFromCreatureDisplayID then
        local ok = pcall(SetPortraitTextureFromCreatureDisplayID, texture, display)
        if ok then return true end
    end
    return false
end

-- The boss's whole loot table, read live from the add-ons that keep one
-- (nothing copied): the drops from DungeonJournal (Exehn), the drop chances
-- from OneForAll (Smoergi). Either alone is enough.
-- Returns { { id, name, slot, chance, recipe }, ... }, gear first by chance.
function D:LootTable(dungeon, boss)
    local list, seen = {}, {}
    local chances = self:ChanceTable(dungeon, boss)
    local function Chance(id)
        local c = chances and chances[id]
        if type(c) == "number" then return c end
    end
    local function add(id, name, slot)
        if type(id) ~= "number" or seen[id] then return end
        seen[id] = true
        slot = type(slot) == "string" and slot or nil
        -- (1.8.3) "Recipe, ..." and also Blueprint / Plans / Pattern / Formula...
        local recipe = slot and (slot:find("^Recipe") or slot:find("^Blueprint")) ~= nil
        if not recipe and type(name) == "string" then
            for _, w in ipairs({ "Recipe", "Pattern", "Plans", "Formula", "Schematic", "Manual", "Blueprint", "Design" }) do
                if name:find("^" .. w .. ":") then recipe = true break end
            end
        end
        -- (1.8.1) drops only OneForAll knows have no slot text: ask its recipe list
        if not recipe and TRM.Craft and TRM.Craft:ForRecipe(id) then recipe = true end
        recipe = recipe and true or false
        list[#list + 1] = { id = id, name = name, slot = slot, chance = Chance(id), recipe = recipe }
    end
    local jb = self:JournalBoss(dungeon, boss)
    for _, l in ipairs(jb and jb.loot or {}) do add(l[1], l[2], l[3]) end
    -- drops OneForAll knows that DungeonJournal doesn't (or OneForAll alone)
    for id in pairs(chances or {}) do add(id) end
    table.sort(list, function(a, b)
        if a.recipe ~= b.recipe then return not a.recipe end
        if (a.chance or -1) ~= (b.chance or -1) then return (a.chance or -1) > (b.chance or -1) end
        return a.id < b.id
    end)
    return list
end

function TRM:InitDungeons()
    if self.OnPullEnd and hooksecurefunc then
        hooksecurefunc(self, "OnPullEnd", function(_, p) TRM:Safe("dungeon attempt", D.OnPullEnd, D, p) end)
    end
end

TRM.loadedFiles = TRM.loadedFiles or {}
TRM.loadedFiles["Dungeons.lua"] = true
