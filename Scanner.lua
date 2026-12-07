-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

-------------------------------------------------------------------------------
-- Gear scanner (2.7 rewrite).
--
-- Walks the item ids the client can describe and saves, account-wide, every
-- warrior armor or weapon piece with Spirit or HP5 of its own (TRM.db.items:
-- id -> 20-number record, layout below). Runs a little each frame out of
-- combat, keeps its place across reloads, starts over when the game build or
-- the qualifying rules change, re-walks the WoW Forever range once a day, and
-- also picks up items you see (bags, gear, loot, rolls, chat, tooltips).
--
-- Record positions (never move them: Spirit Watch saves records too; records
-- from before rules 12 stop at 15, a missing position reads as 0):
--   1 Spirit  2 Stamina  3 Strength  4 Agility  5 Armor  6 HP5  7 hit rating
--   8 crit rating  9 defense  10 hit %  11 crit %  12 item level
--   13 required level  14 bind type  15 weapon DPS  16 attack power
--   17 dodge %  18 parry %  19 block %  20 block value
-------------------------------------------------------------------------------
local Scanner = {}
TRM.Scanner = Scanner
Scanner.finished = false

TRM.memCaches = TRM.memCaches or {}

local RULES = 12                -- raise when what qualifies or the record changes
local DAY = 86400
local TIMEOUT = 8               -- seconds a server request may take
local MAX_WAITING = 12          -- requests out at once
local WALK_STEP, JOB_STEP = 60, 20
local REDRAW_EVERY = 2
local PROBE_SPAN = 25
local FOREVER_FLOOR = 200000

-- Id ranges in walk order: newest Forever items first, the rest of the
-- Forever range, then the classic items.
local SPANS = { { 270000, 290000 }, { 200000, 269999 }, { 1, 24500 } }
local LAST_POS, FOREVER_POS = 0, 0
for i, r in ipairs(SPANS) do
    LAST_POS = LAST_POS + (r[2] - r[1] + 1)
    if i == 2 then FOREVER_POS = LAST_POS end
end

local function IdAtPosition(pos)
    for _, r in ipairs(SPANS) do
        local width = r[2] - r[1] + 1
        if pos <= width then return r[1] + pos - 1 end
        pos = pos - width
    end
    return nil
end

local function IsSecret(v)
    return issecretvalue ~= nil and issecretvalue(v) and true or false
end

local function Say(text)
    if TRM.Print then TRM:Print(text) end
end

local InstantInfo = GetItemInfoInstant or (C_Item and C_Item.GetItemInfoInstant)

-- known, equip location, class, subclass from the client's local data
local function Peek(ref)
    if not InstantInfo then return false end
    local ok, itemID, _, _, loc, _, classID, subclassID = pcall(InstantInfo, ref)
    if not ok or not itemID then return false end
    return true, loc, classID, subclassID
end

local function AskServer(id)
    if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
end

local function SavedItems()
    local db = TRM.db
    if not db then return nil end
    if type(db.items) ~= "table" then db.items = {} end
    return db.items
end

local function ScanState()
    local db = TRM.db
    if not db then return nil end
    if type(db.scan) ~= "table" then db.scan = {} end
    return db.scan
end

local function GearChanged()
    TRM.gearIndex = nil
    if TRM.RefreshGearTab then TRM:RefreshGearTab() end
end

-------------------------------------------------------------------------------
-- Which items qualify
-------------------------------------------------------------------------------
local WARRIOR_LOCS = {}
for _, loc in ipairs({ "HEAD", "NECK", "SHOULDER", "CLOAK", "CHEST", "ROBE", "WRIST", "HAND", "WAIST", "LEGS",
    "FEET", "FINGER", "TRINKET", "WEAPON", "WEAPONMAINHAND", "2HWEAPON", "WEAPONOFFHAND", "SHIELD", "RANGED",
    "RANGEDRIGHT", "THROWN" }) do
    WARRIOR_LOCS["INVTYPE_" .. loc] = true
end

-- Gear slot and item class a warrior can use (any armor type: the type
-- switches of the Gear finder decide later what is shown).
function Scanner.WarriorSlotOK(equipLoc, classID, subclassID)
    if not WARRIOR_LOCS[equipLoc] then return false end
    if classID == 2 then return subclassID ~= 19 end                  -- no wands
    if classID == 4 then return subclassID == nil or subclassID < 7 end  -- no relic-type items
    return false
end

local function CasterKey(stats)
    for key in pairs(stats) do
        if type(key) == "string" and (key:find("SPELL", 1, true) or key:find("HEALING", 1, true)
            or key:find("MANA_REGEN", 1, true)) then
            return true
        end
    end
    return false
end

local function TooltipById(id)
    if not (C_TooltipInfo and C_TooltipInfo.GetItemByID) then return nil end
    local ok, data = pcall(C_TooltipInfo.GetItemByID, id)
    return ok and data or nil
end

-- id (and optionally a full link whose random suffix counts) -> record,
-- nil (does not qualify) or nil, "notready" (data not in yet).
local function Judge(id, link)
    local api = TRM.API and TRM.API.GetItemInfo
    if not api then return nil, "notready" end
    local res = { pcall(api, link or id) }
    if not res[1] then return nil, "notready" end
    local name, itemLink, iLevel, reqLevel, loc = res[2], res[3], res[5], res[6], res[10]
    local classID, subclassID, bind = res[13], res[14], res[15]
    local E = TRM.ItemEngine
    if not itemLink or (E and E.Unnamed(name)) then return nil, "notready" end
    if not Scanner.WarriorSlotOK(loc, classID, subclassID) then return nil end
    if (TRM.IsFakeItem and TRM.IsFakeItem(name)) or (TRM.IsExcludedItem and TRM.IsExcludedItem(name)) then return nil end
    local stats = E and E.StatsOf(link or itemLink)
    if not stats or CasterKey(stats) then return nil end
    local s = E.StatBlock(stats)
    local tip = E.EquipTotals(TooltipById(id))       -- base item's lines, also for a suffix link
    local hp5 = math.max(s.hp5, tip.hp5)              -- one bonus, two descriptions: never add them
    if s.spi <= 0 and hp5 <= 0 then return nil end
    if s.int > s.str + s.agi + s.sta or tip.caster or s.rangedAp > 0 then return nil end
    -- last: it may read the tooltip again (Core keeps the answer)
    if TRM.WarriorAllowed and not TRM.WarriorAllowed(id) then return nil end
    return {
        s.spi, s.sta, s.str, s.agi, s.armor, hp5, s.hit, s.crit, s.def + tip.def, tip.hitPct, tip.critPct,
        tonumber(iLevel) or 0, tonumber(reqLevel) or 0, tonumber(bind) or 0, s.dps,
        s.ap > 0 and s.ap or tip.ap, tip.dodgePct, tip.parryPct, tip.blockPct,
        s.blockValue > 0 and s.blockValue or tip.blockValue,
    }
end

function Scanner.EvaluateLink(link)
    if type(link) ~= "string" or IsSecret(link) then return nil end
    local id = tonumber(link:match("item:(%d+)"))
    if not id then return nil end
    return Judge(id, link)
end

-------------------------------------------------------------------------------
-- Work state
-------------------------------------------------------------------------------
local jobs, jobHead = {}, 1      -- first in, first out
local inQueue = {}               -- id -> true while queued
local recheckJob = {}            -- id -> true: a failed answer removes the saved item
local waiting, waitCount = {}, 0 -- id -> { at = GetTime(), recheck = bool }
local listChanged = false
local walkEndedNow = false       -- the walk finished during this run
local toldReady = false
local started = false            -- Start ran this session
local running = false
local clock = 0

local function Enqueue(id, recheck)
    if inQueue[id] or waiting[id] then return end
    inQueue[id] = true
    if recheck then recheckJob[id] = true end
    jobs[#jobs + 1] = id
end

local function QueueEmpty()
    return jobHead > #jobs
end

local function TakeJob()
    if QueueEmpty() then return nil end
    local id = jobs[jobHead]
    jobs[jobHead] = nil
    jobHead = jobHead + 1
    if QueueEmpty() then
        jobs, jobHead = {}, 1
    end
    inQueue[id] = nil
    local recheck = recheckJob[id]
    recheckJob[id] = nil
    return id, recheck
end

local function StopWaiting(id)
    if waiting[id] then
        waiting[id] = nil
        waitCount = waitCount - 1
    end
end

local function WaitFor(id, recheck)
    if not waiting[id] then waitCount = waitCount + 1 end
    waiting[id] = { at = GetTime(), recheck = recheck }
    AskServer(id)
end

-- store, drop or leave the saved item
local function Settle(id, record, recheck)
    StopWaiting(id)
    local items = SavedItems()
    if not items then return end
    if record then
        if items[id] == nil then listChanged = true end
        items[id] = record
    elseif recheck and items[id] ~= nil then
        items[id] = nil
        listChanged = true
    end
end

local function Process(id, recheck)
    local record, why = Judge(id)
    if why == "notready" then
        WaitFor(id, recheck)
    else
        Settle(id, record, recheck)
    end
end

-- New Forever items of one dungeon get neighbouring ids, and the server can
-- describe items the client does not list yet: ask around every saved
-- Forever item, and for every Forever id of TRC's item database.
local function QueueProbes()
    local items = SavedItems()
    if not items then return end
    local tried = {}
    local function Try(id)
        if id < 1 or tried[id] or items[id] then return end
        tried[id] = true
        if not Peek(id) then Enqueue(id, false) end
    end
    for id in pairs(items) do
        if type(id) == "number" and id >= FOREVER_FLOOR then
            for step = -PROBE_SPAN, PROBE_SPAN do Try(id + step) end
        end
    end
    local db = TRM.ItemDB and TRM.ItemDB.items
    if type(db) == "table" then
        for id in pairs(db) do
            if type(id) == "number" and id >= FOREVER_FLOOR then Try(id) end
        end
    end
end

-------------------------------------------------------------------------------
-- The per-frame driver
-------------------------------------------------------------------------------
local driver = CreateFrame("Frame")
driver:Hide()

local function Run()
    running = true
    driver:Show()
end

local function Pause()
    running = false
    driver:Hide()
end

local function CountSaved()
    local n = 0
    for _ in pairs(SavedItems() or {}) do n = n + 1 end
    return n
end

local function Complete()
    Pause()
    local scan = ScanState()
    if walkEndedNow and scan then
        scan.foreverChecked = time()
        scan.recheck = nil
        walkEndedNow = false
        if not toldReady then
            toldReady = true
            Say(string.format(L2("Gear list built: %d warrior items with Spirit or HP5.",
                "Lista de equipamentos montada: %d itens de guerreiro com Espírito ou HP5."), CountSaved()))
        end
    end
    Scanner.finished = true
    listChanged = false
    GearChanged()
end

local function Walk(scan)
    local stopAt = scan.recheck and FOREVER_POS or LAST_POS
    local done = 0
    while done < WALK_STEP and waitCount < MAX_WAITING do
        local pos = tonumber(scan.pos) or 1
        if pos > stopAt then
            scan.done = true
            walkEndedNow = true
            listChanged = true
            QueueProbes()
            return
        end
        scan.pos = pos + 1
        done = done + 1
        local id = IdAtPosition(pos)
        if id and not waiting[id] and not inQueue[id] then
            local known, loc, classID, subclassID = Peek(id)
            if known and Scanner.WarriorSlotOK(loc, classID, subclassID) then Process(id, false) end
        end
    end
end

local function Tick(elapsed)
    if not running then return end
    local now = GetTime()
    -- 1. requests that took too long: one last look, never a removal
    for id, w in pairs(waiting) do
        if now - w.at > TIMEOUT then
            local record, why = Judge(id)
            if why == "notready" then StopWaiting(id) else Settle(id, record, w.recheck) end
        end
    end
    -- 2. queued jobs
    local n = 0
    while n < JOB_STEP and waitCount < MAX_WAITING and not QueueEmpty() do
        local id, recheck = TakeJob()
        Process(id, recheck)
        n = n + 1
    end
    -- 3. the id walk (only once Start has checked the saved state)
    local scan = ScanState()
    if started and scan and not scan.done then Walk(scan) end
    -- 4. redraw now and then when the list moved
    clock = clock + (elapsed or 0)
    if clock > REDRAW_EVERY then
        clock = 0
        if listChanged then
            listChanged = false
            GearChanged()
        end
    end
    -- 5. all done?
    if (not started or (scan and scan.done)) and waitCount == 0 and QueueEmpty() then Complete() end
end

driver:SetScript("OnUpdate", function(_, elapsed)
    local ok, err = pcall(Tick, elapsed)
    if not ok then
        Pause()
        if TRM.Safe then TRM:Safe("gear scan", error, err, 0) end
    end
end)

-------------------------------------------------------------------------------
-- Events: item data arriving, combat pauses
-------------------------------------------------------------------------------
local loadEvent = (C_Item and C_Item.RequestLoadItemDataByID) and "ITEM_DATA_LOAD_RESULT" or "GET_ITEM_INFO_RECEIVED"
local listener = CreateFrame("Frame")
local listening = false

local function OnItemData(id, success)
    if type(id) ~= "number" or IsSecret(id) or not waiting[id] then return end
    local recheck = waiting[id].recheck
    if success == false then
        Settle(id, nil, recheck)          -- the server says no such item
        return
    end
    local record, why = Judge(id)
    if why ~= "notready" then Settle(id, record, recheck) end
end

listener:SetScript("OnEvent", function(_, event, a, b)
    if event == "PLAYER_REGEN_DISABLED" then
        Pause()
    elseif event == "PLAYER_REGEN_ENABLED" then
        if not Scanner.finished then Run() end
    else
        pcall(OnItemData, a, b)
    end
end)

local function Listen()
    if listening then return end
    listening = true
    for _, ev in ipairs({ loadEvent, "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED" }) do
        pcall(listener.RegisterEvent, listener, ev)
    end
end

local function InCombat()
    return UnitAffectingCombat and UnitAffectingCombat("player") and true or false
end

-------------------------------------------------------------------------------
-- Public calls
-------------------------------------------------------------------------------
function Scanner:Start(force)
    if not InstantInfo then
        Say(L2("Item scanning isn't available on this client; the gear lists will only show the built-in picks.",
            "Este cliente não permite varrer itens; as listas de equipamento só vão mostrar as escolhas embutidas."))
        return
    end
    local items, scan = SavedItems(), ScanState()
    if not (items and scan) then return end
    started = true
    local _, build = GetBuildInfo()
    build = tostring(build or "")
    if force or scan.build ~= build or scan.rules ~= RULES then
        local rulesMoved = scan.rules ~= RULES
        scan.build, scan.rules = build, RULES
        scan.pos, scan.done, scan.recheck = 1, false, nil
        if force then
            wipe(items)
            listChanged = true
        elseif rulesMoved then
            -- keep the list on screen while each item is checked again
            for id in pairs(items) do Enqueue(id, true) end
        end
    end
    if scan.done and time() - (tonumber(scan.foreverChecked) or 0) > DAY then
        scan.done, scan.pos, scan.recheck = false, 1, true   -- only the Forever range again
    end
    if scan.done and QueueEmpty() and waitCount == 0 then
        Scanner.finished = true
        return
    end
    Scanner.finished = false
    Listen()
    if not InCombat() then Run() end
end

function Scanner:Progress()
    local scan = (TRM.db and type(TRM.db.scan) == "table") and TRM.db.scan or {}
    local found = CountSaved()
    if scan.done then return 100, found, true end
    local pct = math.floor(((tonumber(scan.pos) or 1) - 1) / LAST_POS * 100)
    if pct < 0 then pct = 0 elseif pct > 100 then pct = 100 end
    return pct, found, false
end

-- /trc why <id or link>: one chat line saying why an item is (not) listed
function Scanner:Explain(id)
    id = tonumber(id)
    if not id then return end
    local known, loc, classID, subclassID = Peek(id)
    if not known then
        Say(string.format(L2("Item %d is unknown to this client: it may not be released yet, or the ID is wrong.",
            "O item %d é desconhecido neste cliente: talvez ainda não tenha sido lançado, ou o ID está errado."), id))
        return
    end
    if not Scanner.WarriorSlotOK(loc, classID, subclassID) then
        Say(string.format(L2("Item %d can't be listed: its slot or type isn't warrior gear (%s, class %s/%s).",
            "O item %d não entra na lista: o espaço ou tipo não é de guerreiro (%s, classe %s/%s)."),
            id, tostring(loc), tostring(classID), tostring(subclassID)))
        return
    end
    local api = TRM.API and TRM.API.GetItemInfo
    local name, link
    if api then
        local ok, n, l = pcall(api, id)
        if ok then name, link = n, l end
    end
    local E = TRM.ItemEngine
    local loading = L2("Item %d is being fetched from the server; try the command again in a moment.",
        "O item %d está sendo buscado no servidor; tente o comando de novo em instantes.")
    if not link or (E and E.Unnamed(name)) then
        AskServer(id)
        Say(string.format(loading, id))
        return
    end
    if TRM.IsFakeItem and TRM.IsFakeItem(name) then
        Say(name .. L2(": skipped, it looks like a test or placeholder item.", ": ignorado, parece item de teste ou provisório."))
        return
    end
    if TRM.IsExcludedItem and TRM.IsExcludedItem(name) then
        Say(name .. L2(": skipped, this item is known not to suit warriors.", ": ignorado, este item é conhecido por não servir para guerreiros."))
        return
    end
    if TRM.WarriorAllowed and not TRM.WarriorAllowed(id) then
        Say(name .. L2(": skipped, its class list doesn't include Warrior.", ": ignorado, a lista de classes dele não inclui Guerreiro."))
        return
    end
    local record, why = Judge(id)
    if why == "notready" then
        AskServer(id)
        Say(string.format(loading, id))
        return
    end
    if not record then
        Say(name .. L2(": not listed: it has no Spirit or HP5 of its own, or it carries caster stats (spell power, healing, mana regen, or more Intellect than its other main stats).",
            ": fora da lista: não tem Espírito nem HP5 próprios, ou traz atributos de conjurador (poder mágico, cura, regeneração de mana, ou mais Intelecto que os outros atributos principais)."))
        return
    end
    local items = SavedItems()
    local had = items and items[id] ~= nil
    if items then items[id] = record end
    GearChanged()
    local note
    if had then
        note = L2("It was already there.", "Já estava lá.")
    else
        local pct, _, done = Scanner:Progress()
        note = done and L2("Added just now.", "Adicionado agora.")
            or string.format(L2("Added just now (scan at %d%%).", "Adicionado agora (varredura em %d%%)."), pct)
    end
    Say(string.format(L2("%s is listed (%d Spirit, %d HP5). %s", "%s está na lista (%d de Espírito, %d de HP5). %s"),
        link, math.floor(record[1] + 0.5), math.floor(record[6] + 0.5), note))
end

-------------------------------------------------------------------------------
-- Learning from what you see
-------------------------------------------------------------------------------
local seenIds = {}
TRM.memCaches["Items seen (scanner)"] = { function() return seenIds end, function() wipe(seenIds) end }

local function Learn(id)
    if not TRM.ready then return end
    if type(id) ~= "number" or IsSecret(id) then return end
    if id <= 0 or id % 1 ~= 0 or id > 400000 or seenIds[id] then return end
    local items = SavedItems()
    if not items or items[id] then return end
    seenIds[id] = true
    Enqueue(id, false)
    Scanner.finished = false
    Listen()
    if not InCombat() then Run() end
end

-- chat from other players: at most 3 links a message, 30 a minute
local chatWindowAt, chatInWindow = 0, 0

local function LearnText(text, capped)
    if type(text) ~= "string" or IsSecret(text) then return end
    if #text > 1024 then text = text:sub(1, 1024) end
    local inMessage = 0
    for digits in text:gmatch("item:(%d+)") do
        if capped then
            local now = GetTime()
            if now - chatWindowAt > 60 then chatWindowAt, chatInWindow = now, 0 end
            if inMessage >= 3 or chatInWindow >= 30 then return end
            inMessage, chatInWindow = inMessage + 1, chatInWindow + 1
        end
        Learn(tonumber(digits))
    end
end

local function SweepWornAndBags()
    for inv = 1, 18 do Learn(GetInventoryItemID("player", inv)) end
    local C = C_Container
    if not (C and C.GetContainerNumSlots and C.GetContainerItemID) then return end
    for bag = 0, 4 do
        for slot = 1, (C.GetContainerNumSlots(bag) or 0) do Learn(C.GetContainerItemID(bag, slot)) end
    end
end

local sweepPending = false
local function ScheduleSweep()
    if sweepPending then return end
    sweepPending = true
    local function Go()
        sweepPending = false
        pcall(SweepWornAndBags)
    end
    if C_Timer and C_Timer.After then C_Timer.After(2, Go) else Go() end
end

local function LootWindow()
    for i = 1, (GetNumLootItems() or 0) do LearnText(GetLootSlotLink(i), false) end
end

local OTHERS_CHAT = {
    "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID",
    "CHAT_MSG_RAID_LEADER", "CHAT_MSG_GUILD", "CHAT_MSG_WHISPER", "CHAT_MSG_CHANNEL", "CHAT_MSG_INSTANCE_CHAT",
}
local handlers = {
    PLAYER_ENTERING_WORLD = ScheduleSweep,
    BAG_UPDATE_DELAYED = ScheduleSweep,
    PLAYER_EQUIPMENT_CHANGED = ScheduleSweep,
    LOOT_OPENED = LootWindow,
    LOOT_READY = LootWindow,
    START_LOOT_ROLL = function(rollID) LearnText(GetLootRollItemLink(rollID), false) end,
    CHAT_MSG_LOOT = function(text) LearnText(text, false) end,
}
for _, ev in ipairs(OTHERS_CHAT) do handlers[ev] = function(text) LearnText(text, true) end end

local watcher = CreateFrame("Frame")
for ev in pairs(handlers) do pcall(watcher.RegisterEvent, watcher, ev) end
watcher:SetScript("OnEvent", function(_, event, ...)
    local fn = handlers[event]
    if fn and TRM.ready then pcall(fn, ...) end
end)

-- every item tooltip you look at
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType
    and Enum.TooltipDataType.Item then
    pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Item, function(_, data)
        pcall(function()
            local id = type(data) == "table" and data.id or nil
            if type(id) == "number" and not IsSecret(id) then Learn(id) end
        end)
    end)
end

TRM.loadedFiles = TRM.loadedFiles or {}
TRM.loadedFiles["Scanner.lua"] = true
