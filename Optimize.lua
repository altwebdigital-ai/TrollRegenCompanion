-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local ADDON_NAME, TRM = ...
TRM.memMarks = TRM.memMarks or {}     -- (2.5.7) Lua memory while the files load (TRM:MemReport)
TRM.memMarks[#TRM.memMarks + 1] = { "logic files (ItemSource to CharacterPanel)", collectgarbage("count") }
local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

-- "Optimize add-on": one click trims what the add-on keeps around and frees
-- memory, then reports what it did. Nothing a player would miss is touched:
-- pulls, wishlist, boss tries, gear database and settings stay.
--
--   1. auction scan older than 7 days: cleared (its prices are stale anyway)
--   2. price history of items seen only once and not in the latest scan
--   3. long enemy lists inside old pulls: kept to the first 5 names
--   4. caches rebuilt on demand (AH price map, equipped gear)
--   5. a full garbage collection
--
-- Light mode (a switch next to the button): the regen panels refresh once a
-- second out of combat instead of four times; combat stays at 4/s.

local STALE_SCAN = 7 * 86400

local function MemoryKB()
    local update = (C_AddOns and C_AddOns.UpdateAddOnMemoryUsage) or UpdateAddOnMemoryUsage
    local get = (C_AddOns and C_AddOns.GetAddOnMemoryUsage) or GetAddOnMemoryUsage
    if not (update and get) then return nil end
    pcall(update)
    local ok, kb = pcall(get, ADDON_NAME)
    return ok and kb or nil
end
TRM.MemoryKB = MemoryKB

local function FormatKB(kb)
    if not kb then return "?" end
    if kb >= 1024 then return string.format("%.1f MB", kb / 1024) end
    return string.format("%d KB", kb)
end
TRM.FormatKB = FormatKB

-------------------------------------------------------------------------------
-- (2.5.7) Caches. Each file that keeps a cache rebuilt on demand registers it
-- in TRM.memCaches[name] = { get, clear } (get returns the table or nil).
-- ClearCaches empties them all, plus the gear lists; returns how many caches
-- held something and how many entries went.
-------------------------------------------------------------------------------
TRM.memCaches = TRM.memCaches or {}
TRM.memBuild = TRM.memBuild or {}       -- window -> KB its build took (HUD, Options)

local function CountKeys(t)
    local n = 0
    if type(t) == "table" then
        for _ in pairs(t) do n = n + 1 end
    end
    return n
end

function TRM.ClearCaches()
    local cleared, entries = 0, 0
    for name, c in pairs(TRM.memCaches) do
        local ok, t = pcall(c[1])
        local n = ok and CountKeys(t) or 0
        if n > 0 then
            if TRM:Safe("clear " .. name, c[2]) then
                cleared, entries = cleared + 1, entries + n
            end
        end
    end
    -- the gear lists: built again by the next page or tooltip that needs them
    if TRM.gearIndex then
        TRM.gearIndex = nil
        cleared = cleared + 1
    end
    TRM.weightsCache, TRM.tankWeightsCache = nil, nil
    if TRM.Craft then TRM.Craft.guide = nil end
    return cleared, entries
end

-------------------------------------------------------------------------------
-- (2.5.7) TRM:MemReport(): where the add-on's memory goes, in the chat.
--   1. measured: the add-on's total, and what loading the files took
--   2. measured: what each window took when it was built (HUD, Options, each
--      Companion tab the first time it opened), and how many frames and
--      textures / texts each holds
--   3. estimated: the biggest tables (data, saved variables, caches), by a
--      walk that counts 56 bytes a table, 16 an array slot, 40 a hash slot,
--      25 + length a string (each once), 64 a function. Window frames are
--      counted in 2, not here.
-------------------------------------------------------------------------------
local WALK_BUDGET = 300000          -- tables at most, all roots together

local function IsWidget(t)
    return type(rawget(t, 0)) == "userdata"
end

-- Estimated bytes of everything reachable from root that `seen` has not
-- counted yet. Widget tables are counted as one table each, not entered.
local function Walk(root, seen, state)
    local bytes, tables, widgets = 0, 0, 0
    if type(root) ~= "table" or seen[root] then return 0, 0, 0 end
    local stack, top = { root }, 1
    seen[root] = true
    local function Leaf(x)
        local tx = type(x)
        if tx == "string" then
            if not seen[x] then
                seen[x] = true
                bytes = bytes + 25 + #x
            end
        elseif tx == "function" then
            if not seen[x] then
                seen[x] = true
                bytes = bytes + 64
            end
        elseif tx == "table" and not seen[x] then
            seen[x] = true
            top = top + 1
            stack[top] = x
        end
    end
    while top > 0 do
        local t = stack[top]
        stack[top] = nil
        top = top - 1
        state.tables = state.tables + 1
        if state.tables > WALK_BUDGET then
            state.cut = true
            break
        end
        tables = tables + 1
        if IsWidget(t) then
            widgets = widgets + 1
            bytes = bytes + 56
        else
            local arr, hash = #t, 0
            for k, v in pairs(t) do
                if not (type(k) == "number" and k >= 1 and k <= arr and k % 1 == 0) then
                    hash = hash + 1
                    Leaf(k)
                end
                Leaf(v)
            end
            local slots = 0
            if hash > 0 then
                slots = 1
                while slots < hash do slots = slots * 2 end
            end
            bytes = bytes + 56 + arr * 16 + slots * 40
        end
    end
    return bytes, tables, widgets
end

-- frames and regions (textures, font strings) under a frame, itself included
local function CountTree(f, acc)
    acc.frames = acc.frames + 1
    acc.regions = acc.regions + select("#", f:GetRegions())
    local kids = { f:GetChildren() }
    for i = 1, #kids do CountTree(kids[i], acc) end
    return acc
end

local function Tree(f)
    if not (f and f.GetChildren) then return nil end
    local ok, acc = pcall(CountTree, f, { frames = 0, regions = 0 })
    return ok and acc or nil
end

local function KBText(bytes) return FormatKB(math.floor(bytes / 1024 + 0.5)) end

function TRM:MemReport()
    if InCombatLockdown and InCombatLockdown() then
        self:Print(L2("not in combat: try again when the fight ends.", "não dá durante o combate: tente de novo quando a luta acabar."))
        return
    end
    collectgarbage("collect")
    local say = function(s) self:Print(s) end
    local total = MemoryKB()
    say(string.format(L2("memory report. Add-on now: |cffffffff%s|r (Lua for all add-ons: %s).", "relatório de memória. Addon agora: |cffffffff%s|r (Lua de todos os addons: %s)."),
        FormatKB(total), FormatKB(math.floor(collectgarbage("count")))))

    -- 1. loading the files (Lua memory between marks; garbage of the load included)
    local marks = TRM.memMarks or {}
    if #marks > 1 then
        local parts = {}
        for i = 2, #marks do
            parts[#parts + 1] = string.format("%s %s", marks[i][1], FormatKB(math.floor(math.max(0, marks[i][2] - marks[i - 1][2]))))
        end
        say(L2("Loading the files: ", "Carregando os arquivos: ") .. table.concat(parts, ", "))
    end

    -- 2. windows: build cost (measured) and frames
    local function WindowLine(label, kb, f)
        local tr = Tree(f)
        local tail = tr and string.format(L2(", %d frames, %d textures/texts", ", %d frames, %d texturas/textos"), tr.frames, tr.regions) or ""
        return string.format("%s: %s%s", label, kb and FormatKB(math.floor(kb)) or "?", tail)
    end
    local B = TRM.memBuild
    say(WindowLine(L2("Floating window (HUD)", "Janela flutuante (HUD)"), B.hud, TRM.hud))
    if TRM.Options and TRM.Options.pages then
        local fr, rg = 0, 0
        for _, p in pairs(TRM.Options.pages) do
            local tr = Tree(p)
            if tr then fr, rg = fr + tr.frames, rg + tr.regions end
        end
        say(string.format(L2("Options pages: %s, %d frames, %d textures/texts", "Páginas de opções: %s, %d frames, %d texturas/textos"),
            B.options and FormatKB(math.floor(B.options)) or "?", fr, rg))
    end
    local BK = TRM.BookUI
    if BK and BK.book then
        local rows, notBuilt = {}, {}
        for key, page in pairs(BK.pages or {}) do
            if BK.built and BK.built[key] then
                local tr = Tree(page) or { frames = 0, regions = 0 }
                rows[#rows + 1] = { key = key, kb = (BK.buildKB and BK.buildKB[key]) or 0, fr = tr.frames, rg = tr.regions }
            else
                notBuilt[#notBuilt + 1] = key
            end
        end
        table.sort(rows, function(a, b) return a.kb > b.kb end)
        local parts = {}
        for _, r in ipairs(rows) do
            parts[#parts + 1] = string.format("%s %s (%d/%d)", r.key, FormatKB(math.floor(r.kb)), r.fr, r.rg)
        end
        local shell = Tree(BK.book)
        say(string.format(L2("Companion window: %d frames, %d textures/texts in all. Tabs built (KB, frames/textures): %s. Not built yet: %s.",
            "Janela do Companion: %d frames, %d texturas/textos ao todo. Abas montadas (KB, frames/texturas): %s. Ainda não montadas: %s."),
            shell and shell.frames or 0, shell and shell.regions or 0,
            #parts > 0 and table.concat(parts, ", ") or "-", #notBuilt > 0 and table.concat(notBuilt, ", ") or "-"))
    else
        say(L2("Companion window: not opened this session (0 KB).", "Janela do Companion: não aberta nesta sessão (0 KB)."))
    end

    -- 3. tables, estimated: caches first, then every table hanging off TRM
    local seen, state, out = {}, { tables = 0 }, {}
    seen[seen] = true
    for name, c in pairs(TRM.memCaches) do
        local ok, t = pcall(c[1])
        if ok and type(t) == "table" then
            local bytes, n = Walk(t, seen, state)
            out[#out + 1] = { name = L2("cache: ", "cache: ") .. name, bytes = bytes, tables = n, keys = CountKeys(t) }
        end
    end
    for k, v in pairs(TRM) do
        if type(v) == "table" and not IsWidget(v) and v ~= TRM.memCaches and v ~= TRM.memMarks then
            local bytes, n, w = Walk(v, seen, state)
            if bytes > 0 then
                out[#out + 1] = { name = "TRM." .. tostring(k), bytes = bytes, tables = n, keys = CountKeys(v), widgets = w }
            end
        end
    end
    table.sort(out, function(a, b) return a.bytes > b.bytes end)
    local sum = 0
    for _, e in ipairs(out) do sum = sum + e.bytes end
    say(string.format(L2("Tables (estimated, %s in all; window frames not included):", "Tabelas (estimativa, %s ao todo; frames das janelas fora):"), KBText(sum)))
    for i = 1, math.min(15, #out) do
        local e = out[i]
        say(string.format("  %s  %s  (%d %s, %d %s)", KBText(e.bytes), e.name, e.keys, L2("keys", "chaves"), e.tables, L2("tables", "tabelas")))
    end
    if state.cut then say(L2("(stopped early: too many tables to count)", "(parou antes: tabelas demais para contar)")) end
    seen = nil
    collectgarbage("collect")
end

function TRM:Optimize(quiet)
    if InCombatLockdown and InCombatLockdown() then
        return { blocked = true, lines = { L2("Not in combat: try again when the fight ends.", "Não dá durante o combate: tente de novo quando a luta acabar.") } }
    end
    local before = MemoryKB()
    local done = {}

    -- (1.8.0) auction scans and prices live in Spirit Watch now

    -- 3. long enemy lists in saved pulls
    local trimmed = 0
    for _, p in ipairs(self.char.pulls or {}) do
        local names = p.enemyNames
        if names and #names > 5 then
            for i = #names, 6, -1 do names[i] = nil end
            trimmed = trimmed + 1
        end
    end
    if trimmed > 0 then done[#done + 1] = string.format(L2("%d pulls: enemy lists kept to 5 names", "%d lutas: listas de inimigos reduzidas a 5 nomes"), trimmed) end

    -- 4. caches: (2.5.7) every one that is rebuilt on demand (TRM.memCaches,
    -- registered by the files that own them) plus the gear lists
    self.equippedCache = nil
    if self.Dungeon then self.Dungeon.index = nil end
    local cleared, entries = TRM.ClearCaches()
    if entries > 0 then
        done[#done + 1] = string.format(L2("%d caches emptied (%d entries, rebuilt when needed)", "%d caches esvaziados (%d entradas, refeitos quando precisar)"), cleared, entries)
    end

    -- 5. memory
    collectgarbage("collect")
    local after = MemoryKB()

    local lines = {}
    if before and after then
        lines[1] = string.format(L2("Memory: %s  ->  |cff7fd99a%s|r", "Memória: %s  ->  |cff7fd99a%s|r"), FormatKB(before), FormatKB(after))
    end
    if #done == 0 then
        lines[#lines + 1] = L2("Saved data was already lean: nothing to trim.", "Os dados salvos já estavam enxutos: nada para limpar.")
    else
        for _, d in ipairs(done) do lines[#lines + 1] = d end
    end
    self.char.lastOptimize = time()
    if quiet then return { lines = lines, before = before, after = after, count = #done } end
    self:Print(L2("optimized. ", "otimizado. ") .. (before and after and string.format(L2("Memory %s -> %s. ", "Memória %s -> %s. "), FormatKB(before), FormatKB(after)) or "")
        .. (#done > 0 and table.concat(done, "; ") .. "." or L2("Nothing to trim.", "Nada para limpar.")))
    return { lines = lines, before = before, after = after, count = #done }
end

-- Runs by itself, quietly, a few seconds after login when the last run is
-- more than a week old.
local auto = CreateFrame("Frame")
auto:RegisterEvent("PLAYER_LOGIN")
auto:SetScript("OnEvent", function()
    C_Timer.After(15, function()
        if not (TRM.ready and TRM.char) then return end
        local last = TRM.char.lastOptimize or 0
        if time() - last > 7 * 86400 and not (InCombatLockdown and InCombatLockdown()) then
            TRM:Safe("auto optimize", TRM.Optimize, TRM, true)
        end
    end)
end)

function TRM:SetLightMode(on)
    self.db.lightMode = on and true or false
    self:Print(on and L2("light mode on: the regen panel refreshes once a second out of combat.",
            "modo leve ligado: o painel de regen atualiza uma vez por segundo fora de combate.")
        or L2("light mode off: the regen panel refreshes four times a second.", "modo leve desligado: o painel de regen atualiza quatro vezes por segundo."))
end

-- How often the regen panels refresh (Core's update loop asks).
function TRM:RefreshInterval()
    if self.db and self.db.lightMode and not self.pull then return 1 end
    return 0.25
end

TRM.loadedFiles = TRM.loadedFiles or {}
TRM.loadedFiles["Optimize.lua"] = true
