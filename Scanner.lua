-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

-- Builds the Spirit / HP5 gear database from the game's own item data.
-- Walks item IDs in the background (paused in combat), asks the client for
-- each armor/weapon piece, reads its stats and keeps warrior-usable items
-- with Spirit. Results are saved account-wide and refreshed when the game
-- build changes.

local Scanner = {}
TRM.Scanner = Scanner

-- Classic item IDs plus the range Forever uses for its new items (they run
-- from about 220000 to 285000; the extra margin catches later additions).
-- Newest Forever items first, so every player sees them within the first
-- minute or two; then the rest of the Forever range; then classic items.
local RANGES = {
    { 270000, 290000 },
    { 200000, 269999 },
    { 1, 24500 },
}
local FOREVER_POSITIONS = (290000 - 270000 + 1) + (269999 - 200000 + 1)
local CHECKS_PER_FRAME = 60     -- cheap local lookups per frame
local MAX_IN_FLIGHT = 12        -- server item requests at once
local REQUEST_TIMEOUT = 8       -- seconds before giving up on an item
local RULES_VERSION = 12        -- bump when the filters change: forces a rescan
-- (12, 1.9.9) records also keep attack power, dodge, parry, block % and block value

local Item = C_Item or {}
local GetInfoInstant = GetItemInfoInstant or Item.GetItemInfoInstant
local RequestLoad = Item.RequestLoadItemDataByID

local SLOT_LOCS = {
    INVTYPE_HEAD = true, INVTYPE_NECK = true, INVTYPE_SHOULDER = true, INVTYPE_CLOAK = true,
    INVTYPE_CHEST = true, INVTYPE_ROBE = true, INVTYPE_WRIST = true, INVTYPE_HAND = true,
    INVTYPE_WAIST = true, INVTYPE_LEGS = true, INVTYPE_FEET = true, INVTYPE_FINGER = true,
    INVTYPE_TRINKET = true, INVTYPE_WEAPON = true, INVTYPE_WEAPONMAINHAND = true,
    INVTYPE_2HWEAPON = true, INVTYPE_WEAPONOFFHAND = true, INVTYPE_SHIELD = true,
    INVTYPE_RANGED = true, INVTYPE_RANGEDRIGHT = true, INVTYPE_THROWN = true,
}

-- Gear slots a warrior can fill: no wands, no relics. Every armor type is kept;
-- the player's type switches (Options -> Weapons and armor) decide what shows.
local function WarriorSlotOK(equipLoc, classID, subclassID)
    if not SLOT_LOCS[equipLoc] then
        return false
    end
    if classID == 2 then
        return subclassID ~= 19
    end
    if classID == 4 then
        if subclassID and subclassID >= 7 then
            return false
        end
        return true
    end
    return false
end

-- Reads the item's tooltip lines: flags caster effects and picks up
-- "Equip:" stats that aren't in the stat table (HP5, hit %, crit %, defense).
local function TooltipInfo(id)
    local info = { hp5 = 0, hitPct = 0, critPct = 0, def = 0, ap = 0, dodgePct = 0, parryPct = 0, blockPct = 0, blockValue = 0, spells = false }
    if not (C_TooltipInfo and C_TooltipInfo.GetItemByID) then
        return info
    end
    local ok, data = pcall(C_TooltipInfo.GetItemByID, id)
    if not ok or not data or not data.lines then
        return info
    end
    for _, line in ipairs(data.lines) do
        local t = line.leftText
        -- Only the item's own "Equip:" lines count. Set bonus lines like
        -- "(6) Set: Restores 15 health per 5 sec." belong to the set.
        local l = t and t:lower()
        if l and l:find("^equip:") then
            if l:find("spell") or l:find("healing done") or l:find("mana per") or l:find("mana every") then
                info.spells = true
            end
            -- hunter gear: ranged attack power does nothing for a warrior
            if l:find("ranged attack power") then
                info.spells = true
            end
            local hp = l:match("restores (%d+) health per 5") or l:match("restores (%d+) health every 5")
                or l:match("(%d+) health per 5 sec") or l:match("(%d+) health every 5 sec")
            if hp then info.hp5 = info.hp5 + tonumber(hp) end
            local hit = l:match("chance to hit by ([%d%.]+)%%")
            if hit then info.hitPct = info.hitPct + tonumber(hit) end
            local crit = l:match("critical strike by ([%d%.]+)%%")
            if crit then info.critPct = info.critPct + tonumber(crit) end
            local def = l:match("increased defense %+(%d+)") or l:match("defense by (%d+)")
            if def then info.def = info.def + tonumber(def) end
            -- (1.9.9) tank stats, for the Spirit + Tank score
            local ap = l:match("%+(%d+) attack power")
            if ap then info.ap = info.ap + tonumber(ap) end
            local dodge = l:match("dodge an attack by ([%d%.]+)%%")
            if dodge then info.dodgePct = info.dodgePct + tonumber(dodge) end
            local parry = l:match("parry an attack by ([%d%.]+)%%")
            if parry then info.parryPct = info.parryPct + tonumber(parry) end
            local block = l:match("block attacks with a shield by ([%d%.]+)%%")
            if block then info.blockPct = info.blockPct + tonumber(block) end
            local bv = l:match("block value of your shield by (%d+)")
            if bv then info.blockValue = info.blockValue + tonumber(bv) end
        end
    end
    return info
end

-- Reads one loaded item. Returns a record or nil. linkOverride: read the stats
-- from this link instead (an auction's link carries its random suffix).
local function Evaluate(id, linkOverride)
    local name, link, _, _, _, _, _, _, equipLoc, _, _, classID, subclassID = TRM.API.GetItemInfo(linkOverride or id)
    if not name or not link or name:find("^Item #?%d+$") then
        return nil, "notready"
    end
    if not WarriorSlotOK(equipLoc, classID, subclassID) then
        return nil
    end
    if TRM.IsFakeItem(name) or TRM.IsExcludedItem(name) then
        return nil
    end
    local GetItemStats = TRM.API.GetItemStats
    local stats = GetItemStats and GetItemStats(link)
    if not stats then
        return nil
    end
    for key in pairs(stats) do
        if key:find("SPELL") or key:find("HEALING") or key:find("MANA_REGEN") then
            return nil
        end
    end
    local tip = TooltipInfo(id)
    local spi = stats.ITEM_MOD_SPIRIT_SHORT or 0
    -- The stat table and the "Equip:" line describe the same HP5: use one.
    local hp5 = math.max(stats.ITEM_MOD_HEALTH_REGEN_SHORT or stats.ITEM_MOD_HEALTH_REGENERATION_SHORT or 0, tip.hp5)
    if spi <= 0 and hp5 <= 0 then
        return nil
    end
    local sta = stats.ITEM_MOD_STAMINA_SHORT or 0
    local str = stats.ITEM_MOD_STRENGTH_SHORT or 0
    local agi = stats.ITEM_MOD_AGILITY_SHORT or 0
    local int = stats.ITEM_MOD_INTELLECT_SHORT or 0
    if int > str + agi + sta or tip.spells or (stats.ITEM_MOD_RANGED_ATTACK_POWER_SHORT or 0) > 0 then
        return nil       -- caster piece
    end
    -- (2.5.7) the class check last: it reads the tooltip again and keeps its
    -- answer for the session (Core's cache), so only items that already
    -- qualify are asked, not every armor and weapon piece the scan walks
    if not TRM.WarriorAllowed(id) then
        return nil
    end
    local armor = stats.RESISTANCE0_NAME or 0
    local hit = (stats.ITEM_MOD_HIT_RATING_SHORT or stats.ITEM_MOD_HIT_SHORT or 0)
    local crit = (stats.ITEM_MOD_CRIT_RATING_SHORT or stats.ITEM_MOD_CRIT_SHORT or 0)
    local def = (stats.ITEM_MOD_DEFENSE_SKILL_RATING_SHORT or 0) + tip.def
    local _, _, _, ilvl, req, _, _, _, _, _, _, _, _, bind = TRM.API.GetItemInfo(linkOverride or id)
    local dps = stats.ITEM_MOD_DAMAGE_PER_SECOND_SHORT or 0
    -- (1.9.9) tank stats: the stat table first, else the "Equip:" line (one, not both)
    local ap = (stats.ITEM_MOD_ATTACK_POWER_SHORT or 0) + (stats.ITEM_MOD_MELEE_ATTACK_POWER_SHORT or 0)
    if ap == 0 then ap = tip.ap end
    local bv = stats.ITEM_MOD_BLOCK_VALUE_SHORT or 0
    if bv == 0 then bv = tip.blockValue end
    -- { spirit, stamina, strength, agility, armor, hp5, hit, crit, defense,
    --   hit %, crit %, item level, required level, bind type, weapon dps,
    --   attack power, dodge %, parry %, block %, block value }
    return { spi, sta, str, agi, armor, hp5, hit, crit, def, tip.hitPct, tip.critPct, ilvl or 0, req or 0, bind or 0, dps,
        ap, tip.dodgePct, tip.parryPct, tip.blockPct, bv }
end

-- For the auction scan and item tooltips.
Scanner.WarriorSlotOK = WarriorSlotOK
function Scanner.EvaluateLink(link)
    local id = type(link) == "string" and tonumber(link:match("item:(%d+)"))
    if not id then return nil end
    return Evaluate(id, link)
end

local inFlight = {}     -- id -> request time
local inFlightCount = 0
local addedSinceRefresh = 0

local function State()
    local db = TRM.db
    db.items = db.items or {}
    db.scan = db.scan or {}
    return db.scan, db.items
end

local function TotalIDs()
    local n = 0
    for _, r in ipairs(RANGES) do
        n = n + (r[2] - r[1] + 1)
    end
    return n
end

-- Position -> item ID across the ranges.
local function IDAt(pos)
    for _, r in ipairs(RANGES) do
        local size = r[2] - r[1] + 1
        if pos <= size then
            return r[1] + pos - 1
        end
        pos = pos - size
    end
    return nil
end

function Scanner:Progress()
    local scan, items = State()
    local found = 0
    for _ in pairs(items) do found = found + 1 end
    local total = TotalIDs()
    local pct = scan.done and 100 or math.floor(((scan.pos or 1) - 1) / total * 100)
    return pct, found, scan.done and true or false
end

-- replace: the item is being re-checked; drop it if it no longer qualifies.
local replaceFlag = {}
local function Finish(id, record, replace)
    replace = replace or replaceFlag[id]
    replaceFlag[id] = nil
    if inFlight[id] then
        inFlight[id] = nil
        inFlightCount = inFlightCount - 1
    end
    local _, items = State()
    if record then
        if not items[id] then addedSinceRefresh = addedSinceRefresh + 1 end
        items[id] = record
    elseif replace and items[id] then
        items[id] = nil
        addedSinceRefresh = addedSinceRefresh + 1
    end
end

-- Extra work outside the ID walk: re-checks of saved items, IDs probed
-- around new Forever items, and items learned from what the player sees.
-- queue[queueHead..#queue] is pending. Popping advances queueHead: table.remove(t, 1)
-- would shift the whole list on every pop.
local queue, queueHead, queued = {}, 1, {}
local function Enqueue(id, replace)
    if queued[id] or inFlight[id] then return end
    queued[id] = true
    queue[#queue + 1] = { id, replace }
end

local function ProcessQueue(now, budget)
    if queueHead > #queue then
        queue, queueHead = {}, 1
    end
    while budget > 0 and queueHead <= #queue and inFlightCount < MAX_IN_FLIGHT do
        local job = queue[queueHead]
        queueHead = queueHead + 1
        local id, replace = job[1], job[2]
        queued[id] = nil
        budget = budget - 1
        local record, why = Evaluate(id)
        if why == "notready" then
            inFlight[id] = now
            inFlightCount = inFlightCount + 1
            replaceFlag[id] = replace
            if RequestLoad then RequestLoad(id) end
        else
            Finish(id, record, replace)
        end
    end
end

-- New Forever items of one dungeon are numbered together. Hidden items the
-- game files don't describe yet can still be answered by the server, so ask
-- about the IDs around every Forever item we know.
local PROBE_SPAN = 25
local function QueueProbes()
    local _, items = State()
    local seen = {}
    for id in pairs(items) do
        if id >= 200000 then
            for d = -PROBE_SPAN, PROBE_SPAN do
                local pid = id + d
                if not seen[pid] and not items[pid] then
                    seen[pid] = true
                    if not GetInfoInstant(pid) then
                        Enqueue(pid, false)
                    end
                end
            end
        end
    end
    for id in pairs(TRM.KnownItems or {}) do
        if not items[id] then Enqueue(id, false) end
    end
end

local function OnLoaded(id, success)
    if not inFlight[id] then
        return
    end
    if success == false then
        Finish(id, nil)
        return
    end
    local record, why = Evaluate(id)
    if why == "notready" then
        return           -- wait for the timeout or a later event
    end
    Finish(id, record)
end

local frame = CreateFrame("Frame")
local refreshTimer = 0

frame:SetScript("OnEvent", function(_, event, id, success)
    if event == "ITEM_DATA_LOAD_RESULT" or event == "GET_ITEM_INFO_RECEIVED" then
        if type(id) == "number" then
            OnLoaded(id, success)
        end
    elseif event == "PLAYER_REGEN_ENABLED" then
        if not Scanner.finished then frame:Show() end
    elseif event == "PLAYER_REGEN_DISABLED" then
        frame:Hide()
    end
end)

frame:SetScript("OnUpdate", function(self, elapsed)
    local scan = State()
    local now = GetTime()

    -- drop stale requests
    for id, t in pairs(inFlight) do
        if now - t > REQUEST_TIMEOUT then
            local record, why = Evaluate(id)
            if why == "notready" then
                replaceFlag[id] = nil       -- no answer: keep whatever we had
                Finish(id, nil, false)
            else
                Finish(id, record)
            end
        end
    end

    ProcessQueue(now, 20)

    -- queue new work
    if not scan.done then
        local total = TotalIDs()
        local checks = 0
        while checks < CHECKS_PER_FRAME and inFlightCount < MAX_IN_FLIGHT do
            local pos = scan.pos or 1
            if pos > total or (scan.recheck and pos > FOREVER_POSITIONS) then
                scan.done = true
                QueueProbes()
                break
            end
            scan.pos = pos + 1
            checks = checks + 1
            local id = IDAt(pos)
            local _, _, _, equipLoc, _, classID, subclassID = GetInfoInstant(id)
            if equipLoc and WarriorSlotOK(equipLoc, classID, subclassID) then
                local record, why = Evaluate(id)
                if why == "notready" then
                    inFlight[id] = now
                    inFlightCount = inFlightCount + 1
                    if RequestLoad then
                        RequestLoad(id)
                    end
                else
                    Finish(id, record)
                end
            end
        end
    end

    -- let the gear tab redraw now and then
    refreshTimer = refreshTimer + elapsed
    if refreshTimer > 2 then
        refreshTimer = 0
        if addedSinceRefresh > 0 or scan.done then
            addedSinceRefresh = 0
            TRM.gearIndex = nil
            if TRM.RefreshGearTab then
                TRM:RefreshGearTab()
            end
        end
    end

    if scan.done and inFlightCount == 0 and queueHead > #queue then
        self:Hide()
        scan.foreverChecked = time()
        scan.recheck = nil
        local _, found = Scanner:Progress()
        if not Scanner.finished then        -- say it once per session
            TRM:Print(string.format(L2("Spirit & HP5 gear database ready: %d warrior items.",
                "Banco de equipamentos de Espírito e HP5 pronto: %d itens de guerreiro."), found))
        end
        Scanner.finished = true
        TRM.gearIndex = nil
        if TRM.RefreshGearTab then
            TRM:RefreshGearTab()
        end
    end
end)
frame:Hide()

function Scanner:Start(force)
    if not GetInfoInstant then
        TRM:Print(L2("this client can't scan items; the gear tab will only show guide picks.",
            "este cliente não consegue ler itens; a aba de equipamento só vai mostrar as escolhas do guia."))
        return
    end
    local scan, items = State()
    local build = select(2, GetBuildInfo())
    if force or scan.build ~= build or scan.rules ~= RULES_VERSION then
        local rulesChanged = scan.rules ~= RULES_VERSION
        scan.build = build
        scan.rules = RULES_VERSION
        scan.pos = 1
        scan.done = false
        scan.recheck = nil
        if force then
            wipe(items)             -- /trm rescan: start from nothing
        elseif rulesChanged then
            -- keep the list on screen and re-check each saved item instead
            for id in pairs(items) do Enqueue(id, true) end
        end
    end
    -- Forever reveals hidden items as players loot them (the game then sends
    -- their data to everyone). Once a day, re-check the Forever ID range in
    -- the background so newly revealed items show up without a full rescan.
    if scan.done and (time() - (scan.foreverChecked or 0)) > 86400 then
        scan.done = false
        scan.pos = 1
        scan.recheck = true
    end
    if scan.done and queueHead > #queue then
        Scanner.finished = true
        return
    end
    Scanner.finished = false
    if RequestLoad then
        frame:RegisterEvent("ITEM_DATA_LOAD_RESULT")
    else
        frame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    end
    frame:RegisterEvent("PLAYER_REGEN_ENABLED")
    frame:RegisterEvent("PLAYER_REGEN_DISABLED")
    if not UnitAffectingCombat("player") then
        frame:Show()
    end
end

-- /trm why <itemID or item link>: explains whether an item is in the gear
-- list, and adds it right away if it qualifies.
function Scanner:Explain(id)
    local say = function(msg) TRM:Print(msg) end
    local _, _, _, equipLoc, _, classID, subclassID = GetInfoInstant(id)
    if not equipLoc then
        say(string.format(L2("item %d: the game's item data doesn't know it (not in the client yet, or not a real item).",
            "item %d: os dados de itens do jogo não o conhecem (ainda não está no cliente, ou não é um item real)."), id))
        return
    end
    if not WarriorSlotOK(equipLoc, classID, subclassID) then
        say(string.format(L2("item %d: wrong slot or armor type for this list (%s, class %s/%s).",
            "item %d: espaço ou tipo de armadura errado para esta lista (%s, classe %s/%s)."), id, tostring(equipLoc), tostring(classID), tostring(subclassID)))
        return
    end
    local name = TRM.API.GetItemInfo(id)
    if not name or name:find("^Item #?%d+$") then
        if RequestLoad then RequestLoad(id) end
        say(string.format(L2("item %d: still loading from the server, run the command again in a second.",
            "item %d: ainda carregando do servidor, use o comando de novo daqui a um segundo."), id))
        return
    end
    if TRM.IsFakeItem(name) then say(name .. L2(": filtered as a test/placeholder item.", ": filtrado como item de teste ou provisório.")) return end
    if TRM.IsExcludedItem(name) then say(name .. L2(": on the not-for-warriors list.", ": está na lista de itens que não são para guerreiros.")) return end
    if not TRM.WarriorAllowed(id) then say(name .. L2(": class-restricted, Warrior isn't allowed.", ": restrito por classe, Guerreiro não pode usar.")) return end
    local record = Evaluate(id)
    if not record then
        say(name .. L2(": no Spirit or HP5 from the item itself, or it has caster stats (spell power, healing, mana regen or mostly Intellect).",
            ": sem Espírito ou HP5 no próprio item, ou tem atributos de conjurador (poder mágico, cura, regeneração de mana ou quase só Intelecto)."))
        return
    end
    local _, items = State()
    local had = items[id] ~= nil
    items[id] = record
    TRM.gearIndex = nil
    if TRM.RefreshGearTab then TRM:RefreshGearTab() end
    local pct, _, done = Scanner:Progress()
    say(string.format(L2("%s: qualifies (%d Spirit, %d HP5). %s", "%s: se qualifica (%d de Espírito, %d de HP5). %s"), name, record[1], record[6],
        had and L2("Already in the list.", "Já está na lista.") or (L2("It wasn't in the list yet", "Ainda não estava na lista")
        .. (done and L2("; added now.", "; adicionado agora.") or
        string.format(L2(" (scan at %d%%); added now.", " (varredura em %d%%); adicionado agora."), pct)))))
end


-------------------------------------------------------------------------------
-- Learning: any item the player sees (tooltips, loot, rolls, chat links, bags,
-- equipped gear) is checked and added if it qualifies. This is how hidden
-- Forever items get in as soon as anyone shows them to you.
-------------------------------------------------------------------------------
local learned = {}
TRM.memCaches = TRM.memCaches or {}     -- (2.5.7) name -> { get, clear }: TRM:MemReport and Optimize now
TRM.memCaches["Items seen (scanner)"] = { function() return learned end, function() wipe(learned) end }
local MAX_ITEM_ID = 400000      -- above every real item ID; anything higher is junk
function Scanner:Learn(id)
    -- the addon stays idle off Warriors (Core.lua): no scanning there either
    if not TRM.ready then return end
    id = tonumber(id)
    if not id or id <= 0 or id > MAX_ITEM_ID or id ~= math.floor(id) or learned[id] then return end
    learned[id] = true
    local _, items = State()
    if items[id] then return end
    Enqueue(id, false)
    if not UnitAffectingCombat("player") then
        if RequestLoad then frame:RegisterEvent("ITEM_DATA_LOAD_RESULT") else frame:RegisterEvent("GET_ITEM_INFO_RECEIVED") end
        frame:Show()
    end
end

-- Chat is open to anyone, so what it can make us look up is capped: a few
-- links per message and a small budget per minute. Someone spamming item links
-- can't flood the server requests or the queue (loot and bags aren't capped).
local CHAT_PER_MESSAGE, CHAT_PER_MINUTE = 3, 30
local chatBudget, chatWindow = CHAT_PER_MINUTE, 0
local function LearnLink(text, fromChat)
    if type(text) ~= "string" or (issecretvalue and issecretvalue(text)) then return end
    if #text > 1024 then text = text:sub(1, 1024) end
    if fromChat then
        local now = GetTime()
        if now - chatWindow > 60 then
            chatWindow, chatBudget = now, CHAT_PER_MINUTE
        end
    end
    local n = 0
    for id in text:gmatch("item:(%d+)") do
        if fromChat then
            n = n + 1
            if n > CHAT_PER_MESSAGE or chatBudget <= 0 then return end
            chatBudget = chatBudget - 1
        end
        Scanner:Learn(id)
    end
end

local learner = CreateFrame("Frame")
local bagTimer
local function ScanBagsAndGear()
    for slot = 1, 18 do
        Scanner:Learn(GetInventoryItemID("player", slot))
    end
    local C = C_Container
    if C and C.GetContainerNumSlots then
        for bag = 0, 4 do
            for slot = 1, (C.GetContainerNumSlots(bag) or 0) do
                Scanner:Learn(C.GetContainerItemID(bag, slot))
            end
        end
    end
end

learner:SetScript("OnEvent", function(_, event, a1, a2)
    if event == "PLAYER_ENTERING_WORLD" or event == "BAG_UPDATE_DELAYED" or event == "PLAYER_EQUIPMENT_CHANGED" then
        if bagTimer then return end
        bagTimer = true
        C_Timer.After(2, function() bagTimer = nil; pcall(ScanBagsAndGear) end)
    elseif event == "LOOT_OPENED" or event == "LOOT_READY" then
        for i = 1, (GetNumLootItems and GetNumLootItems() or 0) do
            pcall(function() LearnLink(GetLootSlotLink(i)) end)
        end
    elseif event == "START_LOOT_ROLL" then
        pcall(function() LearnLink(GetLootRollItemLink(a1)) end)
    elseif event == "CHAT_MSG_LOOT" then
        pcall(LearnLink, a1)            -- your own loot lines
    else
        pcall(LearnLink, a1, true)      -- other players' chat: capped
    end
end)
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED", "LOOT_OPENED",
    "LOOT_READY", "START_LOOT_ROLL", "CHAT_MSG_LOOT", "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_PARTY",
    "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_GUILD", "CHAT_MSG_WHISPER",
    "CHAT_MSG_CHANNEL", "CHAT_MSG_INSTANCE_CHAT" }) do
    pcall(learner.RegisterEvent, learner, e)
end

-- Hovering any item tooltip teaches it too.
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(_, data)
        local id = data and data.id
        if type(id) == "number" and not (issecretvalue and issecretvalue(id)) then
            Scanner:Learn(id)
        end
    end)
end
