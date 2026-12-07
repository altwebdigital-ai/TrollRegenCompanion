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

-- (2.2.0) Only TRC's own data: no other add-on's list is read any more.
-- (2.2.0) The list is Data/Dungeons.lua (hand-made: levels, tips, Forever
-- dungeons) merged with TRC's item database (DB.instances, generated from
-- wowsims by tools/gen_itemdb.py): every classic and WoW Forever dungeon
-- with the NPCs that drop items there. Hand-made entries win; generated ones fill the
-- gaps. Each one gets, once, a "Trash drops" list when the item database
-- knows drops from its trash mobs.
D.TRASH_NAME = "Trash drops"
-- (2.3.1) The name to show for a boss entry: the trash entry reads "Drop de trash" in PT.
-- Data and keys keep the English name (D.TRASH_NAME); only display uses this.
function D.DisplayName(b)
    if not b then return "" end
    if b.trash or b.name == D.TRASH_NAME then return L2("Trash drops", "Drop de trash") end
    return b.name
end
local all
local zonesOf = {}           -- dungeon key -> { [zoneId] = true }

-- names compared loosely: case, punctuation and a leading "The" don't matter
local function Norm(s)
    return (tostring(s or ""):lower():gsub("^the ", ""):gsub("[^%w]", ""))
end
D.Norm = Norm

-- the item database's zone ids for a dungeon (its zone, its name loosely)
local function Zones(d)
    local z = zonesOf[d.key]
    if z then return z end
    z = {}
    if d.zone then z[d.zone] = true end
    local IS = TRM.ItemSource
    if IS then
        for _, n in ipairs({ d.name, d.fdj }) do
            for _, id in ipairs(IS:ZoneIdsByName(n)) do z[id] = true end
        end
    end
    zonesOf[d.key] = z
    return z
end
D.Zones = Zones

local function Instances()
    local db = TRM.ItemDB
    return type(db) == "table" and type(db.instances) == "table" and db.instances or {}
end

local function NpcName(id)
    local IS = TRM.ItemSource
    local n = IS and IS.NpcName(id)
    -- db.json writes a few names with a stray space or escaped quotes
    return type(n) == "string" and strtrim((n:gsub("\\", ""))) or nil
end

-- the same boss under a short or a long name: "Lyn" = "Lyn the Ignored"
local function SameBoss(a, b)
    if a == b then return true end
    if #a < 3 or #b < 3 then return false end
    return a:sub(1, #b) == b or b:sub(1, #a) == a
end

local function Build()
    local list, byName = {}, {}
    for _, d in ipairs(Data().dungeons or {}) do
        d.bosses = d.bosses or {}
        list[#list + 1] = d
        byName[Norm(d.name)] = d
    end
    for _, inst in ipairs(Instances()) do
        local gen, raw = {}, inst.bosses or {}
        for i = 1, #raw - 1, 2 do
            local name = NpcName(raw[i])
            if name then gen[#gen + 1] = { npc = raw[i], item = raw[i + 1] ~= 0 and raw[i + 1] or nil, name = name } end
        end
        local d = byName[Norm(inst.name)]
        if d then
            -- hand-made: keep its bosses, learn each one's NPC (drops, icon)
            d.zone = d.zone or inst.zone
            for _, hb in ipairs(d.bosses) do
                if not hb.npc and not hb.trash then
                    local k = Norm(hb.name)
                    for _, g in ipairs(gen) do
                        if SameBoss(k, Norm(g.name)) then
                            hb.npc, hb.item = g.npc, g.item
                            break
                        end
                    end
                end
            end
        else
            -- a wing of a zone the data files as one dungeon (LBRS / UBRS, the
            -- Scarlet Monastery and Dire Maul wings): its own entry, key "z796_gy"
            d = { key = "z" .. inst.zone .. (inst.wing and ("_" .. inst.wing) or ""), name = inst.name,
                zone = inst.zone, area = inst.area, generated = true, bosses = {} }
            for _, g in ipairs(gen) do
                -- a chest the data files as an NPC ("Chest of The Seven", "Dark Coffer", "Tribute")
                local chest = g.name:find("^Chest ") or g.name:find(" Coffer$") or g.name == "Tribute"
                d.bosses[#d.bosses + 1] = { name = g.name, npc = g.npc, item = g.item, lootChest = chest and true or nil }
            end
            list[#list + 1] = d
            byName[Norm(d.name)] = d
        end
        d.trashNpcs = inst.trash
    end
    local IS = TRM.ItemSource
    for _, d in ipairs(list) do
        -- levels: only what the data says (else the game's group finder, see
        -- D:List); min/max stay numbers for older callers, 0 = not known
        if type(d.min) == "number" and type(d.max) == "number" and d.min > 0 then
            d.levelFrom = "data"
        else
            d.min, d.max, d.noLevel = 0, 0, true
        end
        local hasTrash = false
        for _, b in ipairs(d.bosses) do
            if b.trash then hasTrash = true end
        end
        if not hasTrash and IS then
            local any = d.trashNpcs and #d.trashNpcs > 0
            if not any then
                for zid in pairs(Zones(d)) do
                    if #IS:ItemsForZone(zid) > 0 then any = true break end
                end
            end
            if any then d.bosses[#d.bosses + 1] = { name = D.TRASH_NAME, trash = true } end
        end
        -- older callers (search, farm queue) read d.icon
        d.icon = d.icon or D:Icon(d)
    end
    return list
end

local function All()
    if not all then all = Build() end
    return all
end

-------------------------------------------------------------------------------
-- (2.2.0) Levels for dungeons the data has none for: the game's own group
-- finder (C_LFGList activities: minLevelSuggestion / maxLevelSuggestion),
-- matched by name. Nothing found: no range is shown (never a guess).
-------------------------------------------------------------------------------
local lfg = { tries = 0 }

local function ScanLFG()
    local C = _G.C_LFGList
    if not (C and C.GetAvailableCategories and C.GetAvailableActivities and C.GetActivityInfoTable) then return nil end
    local ok, cats = pcall(C.GetAvailableCategories)
    if not ok or type(cats) ~= "table" then return nil end
    local out = {}
    for _, cat in ipairs(cats) do
        local ok2, acts = pcall(C.GetAvailableActivities, cat)
        for _, id in ipairs(ok2 and type(acts) == "table" and acts or {}) do
            local ok3, info = pcall(C.GetActivityInfoTable, id)
            if ok3 and type(info) == "table" then
                local lo = tonumber(info.minLevelSuggestion) or 0
                if lo <= 0 then lo = tonumber(info.minLevel) or 0 end
                local hi = tonumber(info.maxLevelSuggestion) or 0
                if lo > 0 then
                    local names = {}
                    for _, n in ipairs({ info.fullName, info.shortName }) do
                        if type(n) == "string" and n ~= "" then names[#names + 1] = Norm(n) end
                    end
                    local gid = info.groupFinderActivityGroupID
                    if C.GetActivityGroupInfo and type(gid) == "number" and gid > 0 then
                        local okG, gname = pcall(C.GetActivityGroupInfo, gid)
                        if okG and type(gname) == "string" and gname ~= "" then names[#names + 1] = Norm(gname) end
                    end
                    out[#out + 1] = { names = names, lo = lo, hi = hi }
                end
            end
        end
    end
    return out
end

-- The activities that are this dungeon: an exact name first (its own name or
-- an alias from Data/Dungeons.lua), else a name containing it ("Dire Maul -
-- East" for "Dire Maul: East"). onlyName: just that name, exactly (a wing's
-- whole dungeon, when the finder lists no wings).
local function LFGRange(d, acts, onlyName)
    local wants = { Norm(onlyName or d.name) }
    local aliases = Data().lfgNames or {}
    if not onlyName then
        -- a wing shares its zone id: only its own key's aliases
        for _, a in ipairs(aliases[d.key] or (not d.area and aliases[d.zone or 0]) or {}) do wants[#wants + 1] = Norm(a) end
    end
    local function Range(test)
        local lo, hi, open
        for _, a in ipairs(acts) do
            local hit = false
            for _, n in ipairs(a.names) do
                for _, w in ipairs(wants) do
                    if test(n, w) then hit = true end
                end
            end
            if hit then
                lo = math.min(lo or a.lo, a.lo)
                if a.hi > 0 then hi = math.max(hi or a.hi, a.hi) else open = true end
            end
        end
        return lo, hi, open
    end
    local lo, hi, open = Range(function(n, w) return n == w end)
    if not lo and not onlyName then
        lo, hi, open = Range(function(n, w) return #w >= 6 and n:find(w, 1, true) ~= nil end)
    end
    return lo, hi, open
end

local function ApplyLFG()
    local need = false
    for _, d in ipairs(All()) do
        if d.noLevel then need = true break end
    end
    if not need or lfg.done or lfg.tries >= 8 then return end
    if lfg.at and GetTime() - lfg.at < 10 then return end
    lfg.at, lfg.tries = GetTime(), lfg.tries + 1
    local acts = ScanLFG()
    if not acts or #acts == 0 then return end
    lfg.done = true
    for _, d in ipairs(All()) do
        if d.noLevel then
            local lo, hi, open = LFGRange(d, acts)
            local from = "game"
            if not lo and d.area then
                -- a wing the finder doesn't list alone: the whole dungeon's range
                lo, hi, open = LFGRange(d, acts, d.area)
                from = "gameArea"
            end
            if lo then
                d.min, d.max = lo, hi or lo
                d.maxOpen = (not hi and open) or nil
                d.noLevel, d.levelFrom = nil, from
            end
        end
    end
end

-- "13-18", "55+" or nil when no level is known
function D:LevelText(d)
    if not d or d.noLevel then return nil end
    if d.maxOpen then return d.min .. "+" end
    if d.min == d.max then return tostring(d.min) end
    return d.min .. "-" .. d.max
end

-- (2.2.0) The highest level a dungeon is for: an open range ("55+") has
-- max = min, so it runs to the game's max player level.
function D:Top(d)
    if not d then return 0 end
    if not d.maxOpen then return d.max or 0 end
    local top
    if GetMaxPlayerLevel then
        local ok, lvl = pcall(GetMaxPlayerLevel)
        if ok and TRM.IsNumber(lvl) and lvl > 0 then top = lvl end
    end
    if not top and TRM.IsNumber(MAX_PLAYER_LEVEL) and MAX_PLAYER_LEVEL > 0 then top = MAX_PLAYER_LEVEL end
    return math.max(d.max or 0, top or 0)
end

-- (2.3.2) Raids are never included (the "Include raids" setting is gone).
local function RaidsOn()
    return false
end
D.RaidsOn = RaidsOn

-- Every dungeon: known levels first, lowest first, then by name.
-- (2.2.1) No raids here: their drops are not revealed on WoW Forever yet.
function D:List()
    ApplyLFG()
    local list = {}
    for _, d in ipairs(All()) do
        list[#list + 1] = d
    end
    table.sort(list, function(a, b)
        if (a.noLevel and 1 or 0) ~= (b.noLevel and 1 or 0) then return not a.noLevel end
        if a.min ~= b.min then return a.min < b.min end
        if a.max ~= b.max then return a.max < b.max end
        return a.name < b.name
    end)
    return list
end

-- (2.2.0) Icons: a hand-picked game icon per dungeon (Data/Dungeons.lua
-- DD.icons: an art choice, not data), else a map.
D.MAP_ICON = "Interface\\Icons\\INV_Misc_Map_01"
D.BAG_ICON = "Interface\\Icons\\INV_Misc_Bag_08"
D.SKULL_ICON = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01"
function D:Icon(d)
    if not d then return D.MAP_ICON end
    local icons = Data().icons or {}
    local name = icons[d.key] or (d.zone and icons[d.zone])
    return name and ("Interface\\Icons\\" .. name) or D.MAP_ICON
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

-- (2.2.0) Is this pull's zone (Norm'd) this dungeon? Its name, its whole
-- dungeon (a wing's area) or the old journal name, loosely, either way round.
local function InZone(d, zone)
    if zone == "" then return false end
    for _, n in ipairs({ d.name, d.area, d.fdj }) do
        local dn = Norm(n)
        if dn ~= "" and (zone:find(dn, 1, true) or dn:find(zone, 1, true)) then return true end
    end
    return false
end

-- A boss of this dungeon may count for this pull: in its own zone. With no
-- zone known, a hand-made boss counts; a generated dungeon's "bosses" (any
-- NPC with 2+ drops there: trash too, and outdoor mobs can share the name)
-- only inside an instance.
local function Counts(d, zone, inInstance)
    if zone ~= "" then return InZone(d, zone) end
    return not d.generated or inInstance
end

-- The boss fought in a pull, if any: the farm target first, then any known
-- boss among the enemies, only where it can be that boss (Counts).
function D:BossInPull(p)
    if not (p and p.enemyNames) then return nil end
    local idx = self:BossIndex()
    local tBoss, tDungeon = self:Target()
    local zone = Norm(p.zone)
    local inInstance = false
    if IsInInstance then
        local ok, inside = pcall(IsInInstance)
        inInstance = ok and inside == true
    end
    for _, n in ipairs(p.enemyNames) do
        local k = n:lower()
        if tBoss and k == tBoss.name:lower() and Counts(tDungeon, zone, inInstance) then return tBoss, tDungeon end
    end
    for _, n in ipairs(p.enemyNames) do
        local hits = idx[n:lower()]
        if hits then
            -- no fallback to another zone's boss
            for _, h in ipairs(hits) do
                if Counts(h.dungeon, zone, inInstance) then return h.boss, h.dungeon end
            end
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
-- (2.2.0) A boss's drops, from TRC's own item database: the items whose
-- dropping NPC has the boss's name (loosely) inside the dungeon's zone; a
-- "Trash drops" list is the zone's trash / several-mobs drops. Built once
-- per boss; items only the drop log saw are added by D:LootTable.
-------------------------------------------------------------------------------
local bossItems = {}
TRM.memCaches = TRM.memCaches or {}     -- (2.5.7) name -> { get, clear }: TRM:MemReport and Optimize now
TRM.memCaches["Dungeon boss loot"] = { function() return bossItems end, function() wipe(bossItems) end }
TRM.memCaches["Dungeon boss index"] = { function() return D.index end, function() D.index = nil end }

local function BossItemIds(dungeon, boss)
    local key = D.BossKey(dungeon.key, boss.name)
    local hit = bossItems[key]
    if hit then return hit end
    local IS = TRM.ItemSource
    local out, seen = {}, {}
    local function add(id)
        if type(id) == "number" and not seen[id] then
            seen[id] = true
            out[#out + 1] = id
        end
    end
    if IS then
        local zones = Zones(dungeon)
        -- the drops of these NPCs placed in this dungeon's zone
        local function npcDrops(npcs)
            for _, npc in ipairs(npcs) do
                for _, id in ipairs(IS:ItemsForNpc(npc)) do
                    for _, e in ipairs(IS:Get(id)) do
                        if e.kind == "drop" and e.npcId == npc and zones[e.zoneId] then add(id) break end
                    end
                end
            end
        end
        if boss.trash then
            for zid in pairs(zones) do
                for _, id in ipairs(IS:ItemsForZone(zid)) do add(id) end
            end
            -- (2.2.0) NPCs with a single drop there (trash, rares)
            npcDrops(dungeon.trashNpcs or {})
        else
            -- (2.2.0) the boss's own NPC when the data names it, else its name
            local npcs = boss.npc and { boss.npc } or IS:NpcIdsByName(boss.name)
            -- first the drops placed in this dungeon's zone...
            npcDrops(npcs)
            -- ...else the name alone (a zone named differently in the data)
            if #out == 0 then
                for _, npc in ipairs(npcs) do
                    for _, id in ipairs(IS:ItemsForNpc(npc)) do add(id) end
                end
            end
        end
    end
    bossItems[key] = out
    return out
end

-- (2.7.0) Item ids by lowercase boss name, built once from the item database
-- (ItemSource): the Wishlist asks every boss of every dungeon, so no full scan per boss.
local sourcesByBoss
TRM.memCaches["Dungeon sources by boss"] = { function() return sourcesByBoss end, function() sourcesByBoss = nil end }
local function SourceIdsFor(name)
    if not sourcesByBoss then
        sourcesByBoss = {}
    end
    local key = (name or ""):lower()
    if not sourcesByBoss[key] then
        local list, IS = {}, TRM.ItemSource
        if IS and IS:Available() then
            for _, npc in ipairs(IS:NpcIdsByName(name or "")) do
                for _, id in ipairs(IS:ItemsForNpc(npc)) do list[#list + 1] = id end
            end
        end
        sourcesByBoss[key] = list
    end
    return sourcesByBoss[key]
end

-- Loot worth having: Spirit / HP5 items this boss drops that the gear
-- database knows (our source list "Boss, Dungeon" and the item database).
function D:Loot(dungeon, boss)
    local found, seen = {}, {}
    local items = TRM.db.items or {}
    local function add(id)
        if seen[id] or not items[id] then return end
        seen[id] = true
        local s = items[id]
        found[#found + 1] = { id = id, spi = s[1] or 0, hp5 = s[6] or 0 }
    end
    for _, id in ipairs(SourceIdsFor(boss.name)) do add(id) end
    for _, id in ipairs(BossItemIds(dungeon, boss)) do add(id) end
    table.sort(found, function(a, b) return a.spi + a.hp5 * 2 > b.spi + b.hp5 * 2 end)
    return found
end

-- (2.2.0) Drop chances measured by TRC's own drop log (TRM.DropLog):
-- { [itemID] = percent }, looted kills; nil when no kill is logged yet.
function D:ChanceTable(dungeon, boss)
    local DL = TRM.DropLog
    if not (DL and boss and not boss.trash) then return nil end
    local kills, items = DL:ForName(boss.name)
    if kills == 0 then return nil end
    local t = {}
    for id, c in pairs(items) do t[id] = c / kills * 100 end
    return t, kills, items
end

-- (2.2.0) No other add-on's journal is read: kept for callers, always nil.
function D:JournalBoss()
    return nil
end

-- (1.8.3) Trash drops, the recipe tab, a loot chest: a list, not a boss to beat.
function D:IsList(_, boss)
    if not boss then return false end
    return (boss.trash or boss.recipeTab or boss.lootChest) and true or false
end

-- (2.2.0) Portraits: TRC's own icons only. A list gets the game's bag icon;
-- a boss returns false and the caller keeps its own icon.
function D:Portrait(texture, _, boss)
    if not (texture and boss) then return false end
    local special = boss.recipeTab and "Interface\\Icons\\INV_Scroll_05"
        or boss.lootChest and "Interface\\Icons\\INV_Box_01"
        or boss.trash and "Interface\\Icons\\INV_Misc_Bag_08"
    if not special then return false end
    texture:SetTexture(special)
    texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    return true
end

-- (2.2.0) A boss's icon without a portrait: the icon of its most notable drop
-- (best quality in TRC's item database, else its first known drop); a list
-- gets a bag, scroll or box; nothing known, a skull. Returns the icon and,
-- when the client has not sent that item yet, its id (ask for it and redraw).
local bossIcons = {}
TRM.memCaches["Dungeon boss icons"] = { function() return bossIcons end, function() wipe(bossIcons) end }
local QUESTION_FILE = 134400        -- INV_Misc_QuestionMark: an item not loaded yet
local function ItemIcon(id)
    local get = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
    if not (get and type(id) == "number") then return nil end
    local ok, icon = pcall(get, id)
    if not ok or not icon or icon == QUESTION_FILE or icon == "Interface\\Icons\\INV_Misc_QuestionMark" then return nil end
    return icon
end
D.ItemIcon = ItemIcon

function D:BossIcon(dungeon, boss)
    if not boss then return D:Icon(dungeon) end
    if boss.recipeTab then return "Interface\\Icons\\INV_Scroll_05" end
    if boss.lootChest then return "Interface\\Icons\\INV_Box_01" end
    if boss.trash then return D.BAG_ICON end
    local key = dungeon and D.BossKey(dungeon.key, boss.name) or boss.name
    local hit = bossIcons[key]
    if hit then return hit end
    local want = boss.item
    if not want and dungeon then
        local best, bestQ
        for _, id in ipairs(BossItemIds(dungeon, boss)) do
            local _, _, q = TRM.API.GetItemInfo(id)
            if not best or (q and q > (bestQ or -1)) then best, bestQ = id, q end
        end
        want = best
    end
    local icon = ItemIcon(want)
    if icon then
        bossIcons[key] = icon
        return icon
    end
    return D.SKULL_ICON, want
end

-- The boss's whole loot table: TRC's item database, plus what the drop log
-- saw on its corpse; the chance is the drop log's own measure.
-- Returns { { id, name, slot, chance, seen, kills, recipe }, ... }, gear first by chance.
function D:LootTable(dungeon, boss)
    local list, seen = {}, {}
    local chances, kills, counts = self:ChanceTable(dungeon, boss)
    local info = GetItemInfoInstant or (C_Item and C_Item.GetItemInfoInstant)
    local function add(id)
        if type(id) ~= "number" or seen[id] then return end
        seen[id] = true
        local name = TRM.API.GetItemInfo(id)
        local slot, recipe
        if info then
            local ok, _, _, subType, equipLoc, _, classID = pcall(info, id)
            if ok then
                -- (2.2.0) class 9 = Recipe (Pattern, Plans, Formula, Schematic...)
                recipe = classID == 9
                slot = (equipLoc and equipLoc ~= "" and _G[equipLoc]) or subType
            end
        end
        if not recipe and type(name) == "string" then
            for _, w in ipairs({ "Recipe", "Pattern", "Plans", "Formula", "Schematic", "Manual", "Blueprint", "Design" }) do
                if name:find("^" .. w .. ":") then recipe = true break end
            end
        end
        list[#list + 1] = { id = id, name = name, slot = type(slot) == "string" and slot or nil,
            chance = chances and (chances[id] or 0) or nil, seen = counts and counts[id] or 0, kills = kills,
            recipe = recipe and true or false }
    end
    for _, id in ipairs(BossItemIds(dungeon, boss)) do add(id) end
    for _, id in ipairs(SourceIdsFor(boss.name)) do add(id) end
    -- drops the log saw that the database doesn't list
    for id in pairs(counts or {}) do add(id) end
    table.sort(list, function(a, b)
        if a.recipe ~= b.recipe then return not a.recipe end
        if (a.chance or -1) ~= (b.chance or -1) then return (a.chance or -1) > (b.chance or -1) end
        return a.id < b.id
    end)
    return list
end

-- "Drops: TRC's item database (wowsims). Chances: measured by you over 12 looted kills."
function D:LootSourceText(dungeon, boss)
    local _, kills = self:ChanceTable(dungeon, boss)
    local s = L2("Drops: TRC's item database (wowsims)", "Drops: banco de itens do TRC (wowsims)")
    if boss and boss.trash then return s end
    if kills then
        return s .. string.format(L2(". Chances: measured by you over %d looted kills.", ". Chances: medidas por você em %d mortes saqueadas."), kills)
    end
    return s .. L2(". Chances: no kills logged yet (loot the boss and TRC counts it).", ". Chances: nenhuma morte registrada ainda (saqueie o chefe e o TRC conta).")
end

-------------------------------------------------------------------------------
-- (2.2.0) Saves from 2.1.0 keyed the journal's dungeons "fdj:<Name>"; those
-- dungeons are now "z<zone>[_wing]" entries. Once per character: the farm
-- target, the farm queue, the farm session and the boss tries move to the new
-- keys, matched by D.Norm of the dungeon (or its whole dungeon, for a wing)
-- and of the boss; what has no match is dropped. Hand-made keys never changed.
-------------------------------------------------------------------------------
local MIGRATE_VERSION = 1

local function NewKey(oldKey, bossName)
    if type(oldKey) ~= "string" or oldKey:sub(1, 4) ~= "fdj:" then return oldKey, bossName end
    if type(bossName) ~= "string" then return nil end
    local dn, bn = Norm(oldKey:sub(5)), Norm(bossName)
    if dn == "" or bn == "" then return nil end
    for _, d in ipairs(All()) do
        if Norm(d.name) == dn or Norm(d.area) == dn or Norm(d.fdj) == dn then
            for _, b in ipairs(d.bosses or {}) do
                if not b.trash and SameBoss(bn, Norm(b.name)) then return d.key, b.name end
            end
        end
    end
    return nil
end

local function MigrateKeys()
    local c = TRM.char
    if type(c) ~= "table" or (c.dungeonKeysV or 0) >= MIGRATE_VERSION then return end
    -- without the item database the new keys aren't known: try next login
    if type(TRM.ItemDB) ~= "table" or not TRM.ItemSource then return end
    -- farm target
    local t = c.farmTarget
    if type(t) == "table" then
        local k, b = NewKey(t.dungeon, t.boss)
        if k then t.dungeon, t.boss = k, b else c.farmTarget, c.farmItem = nil, nil end
    end
    -- farm queue (no duplicates after the move)
    if type(c.farmQueue) == "table" then
        local q, seen = {}, {}
        for _, e in ipairs(c.farmQueue) do
            local k, b
            if type(e) == "table" then k, b = NewKey(e.dungeon, e.boss) end
            if k and b and not seen[D.BossKey(k, b)] then
                seen[D.BossKey(k, b)] = true
                e.dungeon, e.boss = k, b
                q[#q + 1] = e
            end
        end
        c.farmQueue = q
    end
    -- farm session
    local s = c.farmSession
    if type(s) == "table" and s.dungeon then
        local k, b = NewKey(s.dungeon, s.boss)
        if k and b then
            s.dungeon, s.boss, s.key = k, b, D.BossKey(k, b)
        else
            c.farmSession = nil
        end
    end
    -- boss tries: "fdj:<Name>/<Boss>" -> "<key>/<Boss>", newest first, 20 kept
    if type(c.dungeonLog) == "table" then
        local moved = {}
        for key in pairs(c.dungeonLog) do
            if type(key) == "string" and key:sub(1, 4) == "fdj:" then moved[#moved + 1] = key end
        end
        table.sort(moved)
        for _, key in ipairs(moved) do
            local log = c.dungeonLog[key]
            c.dungeonLog[key] = nil
            local slash = key:find("/", 5, true)
            local k, b
            if slash and type(log) == "table" then k, b = NewKey(key:sub(1, slash - 1), key:sub(slash + 1)) end
            if k and b then
                local nk = D.BossKey(k, b)
                local dest = c.dungeonLog[nk]
                if type(dest) ~= "table" then
                    c.dungeonLog[nk] = log
                else
                    for _, a in ipairs(log) do dest[#dest + 1] = a end
                    table.sort(dest, function(x, y) return (x.t or 0) > (y.t or 0) end)
                    while #dest > 20 do table.remove(dest) end
                end
            end
        end
    end
    c.dungeonKeysV = MIGRATE_VERSION
end

function TRM:InitDungeons()
    TRM:Safe("dungeon keys", MigrateKeys)
    -- (2.2.0) the drop log measures drop chances from your own loot
    if TRM.DropLog then TRM:Safe("drop log", TRM.DropLog.Init, TRM.DropLog) end
    if self.OnPullEnd and hooksecurefunc then
        hooksecurefunc(self, "OnPullEnd", function(_, p) TRM:Safe("dungeon attempt", D.OnPullEnd, D, p) end)
    end
end

TRM.loadedFiles = TRM.loadedFiles or {}
TRM.loadedFiles["Dungeons.lua"] = true
