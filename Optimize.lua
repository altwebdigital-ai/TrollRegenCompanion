-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local ADDON_NAME, TRM = ...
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

function TRM:Optimize(quiet)
    if InCombatLockdown and InCombatLockdown() then
        return { blocked = true, lines = { L2("Not in combat: try again when the fight ends.", "Não dá durante o combate: tente de novo quando a luta acabar.") } }
    end
    local before = MemoryKB()
    local done = {}

    -- 1. stale auction scan
    local ah = self.db.ah
    local current = {}
    if ah and ah.time and time() - ah.time > STALE_SCAN and ah.items and #ah.items > 0 then
        local days = math.floor((time() - ah.time) / 86400)
        done[#done + 1] = string.format(L2("Auction scan from %d days ago cleared (%d items, prices out of date)",
            "Varredura do leilão de %d dias atrás apagada (%d itens, preços desatualizados)"), days, #ah.items)
        ah.items = {}
        ah.time = nil
    elseif ah and ah.items then
        for _, e in ipairs(ah.items) do
            if e.k then current[e.k] = true end
        end
    end

    -- 2. one-off price history
    local hist = self.db.ahHistory
    if hist then
        local n = 0
        for k, h in pairs(hist) do
            if type(h) ~= "table" or (#h <= 1 and not current[k]) then
                hist[k] = nil
                n = n + 1
            end
        end
        if n > 0 then done[#done + 1] = string.format(L2("%d one-off auction prices removed", "%d preços de leilão vistos uma vez só removidos"), n) end
    end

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

    -- 4. caches
    if self.AH then
        self.AH.priceMap, self.AH.priceMapTime = nil, nil
    end
    self.equippedCache = nil
    if self.Dungeon then self.Dungeon.index = nil end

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
