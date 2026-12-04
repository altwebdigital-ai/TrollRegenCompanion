-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

-------------------------------------------------------------------------------
-- Quest XP on the XP bar.
-- An amber segment on the game's XP bar, right after the current XP: the XP
-- the quests already done (ready to turn in) will give. Optional dimmer
-- segment after it: the XP of every other quest in the log (off by default).
-- Hovering the XP bar adds the totals to the game's tooltip.
--
-- What this relies on (Blizzard's Forever UI source, 1.60.1, game type
-- "camelot", family "mainline"):
--   Blizzard_StatusTrackingBar  StatusTrackingBarManager.barContainers holds
--     MainStatusTrackingBarContainer and SecondaryStatusTrackingBarContainer.
--     Each container makes one bar of every kind in container.bars[index];
--     the XP bar is bars[StatusTrackingBarInfo.BarsEnum.Experience]
--     (ExpStatusBarTemplate, key isExpBar = true). Its fill is bar.StatusBar
--     (BORDER layer, frame strata LOW); the bar text sits on bar.OverlayFrame
--     (strata MEDIUM), so a child frame of bar.StatusBar draws above the fill
--     and below the text. Edit Mode resizes bar.StatusBar (SetSize).
--   Quest log: C_QuestLog.GetNumQuestLogEntries / GetInfo(index) (isHeader,
--     isHidden, isTask, isBounty, questID), C_QuestLog.IsComplete(questID),
--     C_QuestLog.IsFailed(questID), and GetQuestLogRewardXP(questID) ->
--     totalXP, baseXP (QuestUtils.lua reads it by questID: no selection).
-- Nothing here moves or resizes a Blizzard frame. We only add our own child
-- frame and textures, and HookScript (never SetScript) Blizzard's scripts.
-- No keys are written on Blizzard frames: our bits live in a local table.
-------------------------------------------------------------------------------

local QuestXP = {}
TRM.QuestXP = QuestXP

local BAR_TEX = "Interface\\TargetingFrame\\UI-StatusBar"
local FLAT = "Interface\\Buttons\\WHITE8X8"
local THROTTLE = 0.5

-- amber/gold: not the purple normal XP, not the blue rested XP
local DONE_R, DONE_G, DONE_B, DONE_A = 1.00, 0.72, 0.12, 0.62
local REST_R, REST_G, REST_B, REST_A = 0.95, 0.80, 0.45, 0.24
local EDGE_R, EDGE_G, EDGE_B, EDGE_A = 1.00, 0.90, 0.45, 0.95

local overlays = {}      -- [statusBar] = { frame, done, other, edge }
local hooked = {}        -- [frame] = true, hooks set once per frame
local requested = {}     -- [questID] = true, data load asked once a session
local pending = false
local last = { done = 0, count = 0, other = 0, otherCount = 0, list = {} }
local LIST_MAX = 15       -- quests listed one by one in the tooltip

-------------------------------------------------------------------------------
-- settings
-------------------------------------------------------------------------------

local function Settings()
    if not TRM.db then return nil end
    local q = TRM.db.questXP
    if type(q) ~= "table" then
        q = {}
        TRM.db.questXP = q
    end
    if q.on == nil then q.on = true end
    if q.all == nil then q.all = false end
    return q
end

local function IsOn()
    local q = Settings()
    return q and q.on and true or false
end

local function ShowAll()
    local q = Settings()
    return q and q.all and true or false
end

-------------------------------------------------------------------------------
-- small helpers
-------------------------------------------------------------------------------

local function Num(v)
    if v == nil or (issecretvalue and issecretvalue(v)) then return nil end
    return tonumber(v)
end

local function Fmt(n)
    n = math.floor((n or 0) + 0.5)
    if BreakUpLargeNumbers then return BreakUpLargeNumbers(n) end
    return tostring(n)
end

local function MaxLevel()
    if GameRulesUtil and GameRulesUtil.GetEffectiveMaxLevelForPlayer then
        local ok, lvl = pcall(GameRulesUtil.GetEffectiveMaxLevelForPlayer)
        lvl = ok and Num(lvl)
        if lvl and lvl > 0 then return lvl end
    end
    local lvl = GetMaxPlayerLevel and Num(GetMaxPlayerLevel())
    if lvl and lvl > 0 then return lvl end
    return Num(MAX_PLAYER_LEVEL) or 60
end

local function AtMaxLevel()
    local level = Num(UnitLevel("player")) or 0
    if level >= MaxLevel() then return true end
    if IsXPUserDisabled and IsXPUserDisabled() then return true end
    return false
end

-- current XP and XP needed for the level; nil when unknown
local function LevelXP()
    local cur = Num(UnitXP("player"))
    local need = Num(UnitXPMax("player"))
    if not cur or not need or need <= 0 then return nil end
    return cur, need
end

local function QuestRewardXP(questID)
    if not GetQuestLogRewardXP then return 0 end
    local ok, total, base = pcall(GetQuestLogRewardXP, questID)
    if not ok then return 0 end
    local xp = Num(total)
    if not xp or xp <= 0 then xp = Num(base) end
    return (xp and xp > 0) and xp or 0
end

-------------------------------------------------------------------------------
-- quest totals
-------------------------------------------------------------------------------

-- completeXP, count, otherXP, otherCount, and (2.3.0) the quests ready to turn
-- in, one by one: { title, level, xp }, most XP first
local function Scan()
    local done, count, other, otherCount = 0, 0, 0, 0
    local list = {}
    local QL = C_QuestLog
    if not (QL and QL.GetNumQuestLogEntries and QL.GetInfo and QL.IsComplete) then
        return done, count, other, otherCount, list
    end
    local n = Num(QL.GetNumQuestLogEntries()) or 0
    for i = 1, n do
        local info = QL.GetInfo(i)
        local questID = info and Num(info.questID)
        if questID and questID > 0 and not info.isHeader and not info.isHidden
            and not info.isTask and not info.isBounty then
            local failed = QL.IsFailed and QL.IsFailed(questID)
            if not failed then
                local xp = QuestRewardXP(questID)
                if xp <= 0 and not requested[questID] and QL.RequestLoadQuestByID then
                    -- reward data not cached yet: QUEST_DATA_LOAD_RESULT refreshes
                    requested[questID] = true
                    pcall(QL.RequestLoadQuestByID, questID)
                end
                if QL.IsComplete(questID) then
                    done = done + xp
                    count = count + 1
                    local title = info.title
                    if type(title) ~= "string" or (issecretvalue and issecretvalue(title)) or title == "" then
                        title = L2("Quest ", "Missão ") .. questID
                    end
                    list[#list + 1] = { title = title, level = Num(info.level), xp = xp }
                else
                    other = other + xp
                    otherCount = otherCount + 1
                end
            end
        end
    end
    table.sort(list, function(a, b)
        if a.xp ~= b.xp then return a.xp > b.xp end
        return a.title < b.title
    end)
    return done, count, other, otherCount, list
end

function QuestXP:Total()
    local done, count, other, otherCount, list = Scan()
    last.done, last.count, last.other, last.otherCount, last.list = done, count, other, otherCount, list
    return done, count, other
end

-------------------------------------------------------------------------------
-- finding the XP bar(s)
-------------------------------------------------------------------------------

-- every XP bar this client has: { host = frame for the mouse, bar = StatusBar }
local function FindBars()
    local out = {}
    local seen = {}
    local function add(host, bar)
        if host and bar and not seen[bar] and bar.CreateTexture and bar.GetWidth then
            seen[bar] = true
            out[#out + 1] = { host = host, bar = bar }
        end
    end
    -- Forever / modern: the status tracking bar containers
    local expIndex = StatusTrackingBarInfo and StatusTrackingBarInfo.BarsEnum
        and StatusTrackingBarInfo.BarsEnum.Experience
    local containers = {}
    if StatusTrackingBarManager and type(StatusTrackingBarManager.barContainers) == "table" then
        for _, c in ipairs(StatusTrackingBarManager.barContainers) do containers[#containers + 1] = c end
    end
    containers[#containers + 1] = MainStatusTrackingBarContainer
    containers[#containers + 1] = SecondaryStatusTrackingBarContainer
    for _, c in ipairs(containers) do
        if type(c) == "table" and type(c.bars) == "table" then
            local b = expIndex and c.bars[expIndex]
            if type(b) ~= "table" then
                for _, cand in pairs(c.bars) do
                    if type(cand) == "table" and cand.isExpBar then b = cand; break end
                end
            end
            if type(b) == "table" then add(b, b.StatusBar) end
        end
    end
    -- older clients: the classic MainMenuExpBar is itself the StatusBar
    if #out == 0 and MainMenuExpBar then
        add(MainMenuExpBar, MainMenuExpBar)
    end
    return out
end

-------------------------------------------------------------------------------
-- drawing
-------------------------------------------------------------------------------

local function HideOverlay(o)
    o.done:Hide(); o.other:Hide(); o.edge:Hide()
end

-- one segment: left edge x, width w (pixels), on a bar barW wide
local function PlaceSegment(tex, parent, x, w, barW)
    if w < 0.5 then tex:Hide(); return end
    tex:ClearAllPoints()
    tex:SetPoint("TOPLEFT", parent, "TOPLEFT", x, 0)
    tex:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", x, 0)
    tex:SetWidth(w)
    tex:SetTexCoord(x / barW, (x + w) / barW, 0, 1)
    tex:Show()
end

local function DrawOne(o, done, other)
    local bar = o.frame
    local barW = bar:GetWidth() or 0
    local cur, need = LevelXP()
    if barW <= 1 or not cur then HideOverlay(o); return end
    local startX = barW * math.min(cur / need, 1)
    local room = barW - startX
    local doneW = math.min(barW * done / need, room)
    PlaceSegment(o.done, bar, startX, doneW, barW)
    if doneW >= 1 then
        o.edge:ClearAllPoints()
        o.edge:SetPoint("TOPRIGHT", bar, "TOPLEFT", startX + doneW, 0)
        o.edge:SetPoint("BOTTOMRIGHT", bar, "BOTTOMLEFT", startX + doneW, 0)
        o.edge:SetWidth(math.min(2, doneW))
        o.edge:Show()
    else
        o.edge:Hide()
    end
    if ShowAll() and other > 0 then
        local x2 = startX + math.max(doneW, 0)
        local otherW = math.min(barW * other / need, barW - x2)
        PlaceSegment(o.other, bar, x2, otherW, barW)
    else
        o.other:Hide()
    end
end

local function MakeOverlay(bar)
    local f = CreateFrame("Frame", nil, bar)
    f:SetAllPoints(bar)
    f:SetFrameLevel((bar:GetFrameLevel() or 0) + 2)   -- above the fill and its gain flare
    if f.EnableMouse then f:EnableMouse(false) end     -- the bar keeps its tooltip
    local done = f:CreateTexture(nil, "ARTWORK", nil, 1)
    done:SetTexture(BAR_TEX)
    done:SetVertexColor(DONE_R, DONE_G, DONE_B, DONE_A)
    local other = f:CreateTexture(nil, "ARTWORK", nil, 0)
    other:SetTexture(BAR_TEX)
    other:SetVertexColor(REST_R, REST_G, REST_B, REST_A)
    local edge = f:CreateTexture(nil, "ARTWORK", nil, 2)
    edge:SetTexture(FLAT)
    edge:SetVertexColor(EDGE_R, EDGE_G, EDGE_B, EDGE_A)
    local o = { frame = f, done = done, other = other, edge = edge }
    HideOverlay(o)
    return o
end

-------------------------------------------------------------------------------
-- tooltip
-------------------------------------------------------------------------------

-- (QoL) rested XP, XP per hour (Farm session while it runs, else since
-- login) and the time to level at that rate
local function AddRateLines(tt, cur, need)
    local rested = GetXPExhaustion and Num(GetXPExhaustion())
    if rested and rested > 0 then
        tt:AddLine(string.format(L2("Rested: %s XP (%d%% of the level)", "Descansado: %s XP (%d%% do nível)"),
            Fmt(rested), math.floor(rested / need * 100 + 0.5)), 0.45, 0.65, 1)
    end
    local rate, from
    if TRM.QoL and TRM.QoL.XPRate then rate, from = TRM.QoL:XPRate() end
    if rate and rate > 0 then
        tt:AddLine(string.format(L2("XP per hour: %s (%s)", "XP por hora: %s (%s)"), Fmt(rate), from or ""), 0.8, 0.8, 0.8)
        tt:AddLine(string.format(L2("Level up in about %s at that rate", "Sobe de nível em cerca de %s nesse ritmo"),
            TRM.FormatTime((need - cur) / rate * 3600)), 0.8, 0.8, 0.8)
    else
        tt:AddLine(L2("XP per hour: shows after a minute of gaining XP", "XP por hora: aparece depois de um minuto ganhando XP"), 0.62, 0.62, 0.62)
    end
end

local function AddTooltipLines(owner)
    if AtMaxLevel() then return end
    local cur, need = LevelXP()
    if not cur then return end
    local tt = (GetAppropriateTooltip and GetAppropriateTooltip()) or GameTooltip
    if not tt then return end
    if not tt:IsShown() then
        tt:SetOwner(owner, "ANCHOR_TOP")
    else
        tt:AddLine(" ")
    end
    AddRateLines(tt, cur, need)
    if not IsOn() then
        tt:Show()
        return
    end
    tt:AddLine(" ")
    QuestXP:Total()      -- fresh numbers on hover (cheap: one pass over the log)
    local done, count, other, otherCount = last.done, last.count, last.other, last.otherCount
    local gold = "|cffffb81f"
    if count > 0 then
        tt:AddLine(string.format(L2("Quests ready to turn in: %d, %s+%s XP|r (%d%% of the level)",
            "Missões prontas para entregar: %d, %s+%s XP|r (%d%% do nível)"),
            count, gold, Fmt(done), math.floor(done / need * 100 + 0.5)), 1, 0.82, 0)
        -- (2.3.0) each quest and its XP, most XP first
        local list = last.list or {}
        for i = 1, math.min(#list, LIST_MAX) do
            local q = list[i]
            local name = (q.level and q.level > 0) and string.format("[%d] %s", q.level, q.title) or q.title
            tt:AddDoubleLine("   " .. name, q.xp > 0 and ("+" .. Fmt(q.xp) .. " XP") or L2("XP not loaded yet", "XP ainda não carregado"),
                0.9, 0.9, 0.9, 1, 0.72, 0.12)
        end
        if #list > LIST_MAX then
            tt:AddLine(string.format(L2("   +%d more", "   +%d outras"), #list - LIST_MAX), 0.6, 0.6, 0.6)
        end
        if cur + done >= need then
            local level = (Num(UnitLevel("player")) or 0) + 1
            local into = cur + done - need
            if level >= MaxLevel() then
                tt:AddLine(string.format(L2("Turning them in reaches level %d (max level)",
                    "Entregar elas leva ao nível %d (nível máximo)"), level), 0.25, 1, 0.45)
            elseif into > 0 then
                tt:AddLine(string.format(L2("Turning them in reaches level %d (+%s XP into it)",
                    "Entregar elas leva ao nível %d (+%s XP nele)"), level, Fmt(into)), 0.25, 1, 0.45)
            else
                tt:AddLine(string.format(L2("Turning them in reaches level %d",
                    "Entregar elas leva ao nível %d"), level), 0.25, 1, 0.45)
            end
        else
            tt:AddLine(string.format(L2("After turning them in: %s XP to level",
                "Depois de entregar: faltam %s XP para o nível"), Fmt(need - cur - done)), 0.8, 0.8, 0.8)
        end
    else
        tt:AddLine(L2("Quests ready to turn in: none", "Missões prontas para entregar: nenhuma"), 0.62, 0.62, 0.62)
    end
    if ShowAll() and otherCount > 0 then
        tt:AddLine(string.format(L2("Other quests in the log: %d, +%s XP (%d%% of the level)",
            "Outras missões no registro: %d, +%s XP (%d%% do nível)"),
            otherCount, Fmt(other), math.floor(other / need * 100 + 0.5)), 0.95, 0.85, 0.6)
    end
    tt:Show()
end

-------------------------------------------------------------------------------
-- refresh (throttled)
-------------------------------------------------------------------------------

local function HideAll()
    for _, o in pairs(overlays) do HideOverlay(o) end
end

local Schedule

local function HookBar(host, bar)
    if not hooked[host] and host.HookScript then
        hooked[host] = true
        host:HookScript("OnEnter", function(self) TRM:Safe("quest XP tooltip", AddTooltipLines, self) end)
        host:HookScript("OnShow", function() Schedule() end)
        -- the rested pip shows the same tooltip on its own OnEnter
        local tick = host.ExhaustionTick
        if type(tick) == "table" and tick.HookScript and not hooked[tick] then
            hooked[tick] = true
            tick:HookScript("OnEnter", function(self) TRM:Safe("quest XP tooltip", AddTooltipLines, self) end)
        end
    end
    if not hooked[bar] and bar.HookScript then
        hooked[bar] = true
        bar:HookScript("OnSizeChanged", function() Schedule() end)
    end
end

function QuestXP:Refresh()
    local bars = FindBars()
    for _, b in ipairs(bars) do
        if not overlays[b.bar] then
            overlays[b.bar] = MakeOverlay(b.bar)
        end
        HookBar(b.host, b.bar)
    end
    if not IsOn() or AtMaxLevel() then
        HideAll()
        return
    end
    local done, _, other = self:Total()
    for _, o in pairs(overlays) do
        DrawOne(o, done, other)
    end
end

local function RunRefresh()
    pending = false
    TRM:Safe("quest XP bar", QuestXP.Refresh, QuestXP)
end

Schedule = function()
    if pending then return end
    pending = true
    if C_Timer and C_Timer.After then
        C_Timer.After(THROTTLE, RunRefresh)
    else
        RunRefresh()
    end
end

function QuestXP:SetOn(on)
    local q = Settings()
    if not q then return end
    q.on = on and true or false
    if q.on then Schedule() else HideAll() end
end

function QuestXP:SetAll(all)
    local q = Settings()
    if not q then return end
    q.all = all and true or false
    Schedule()
end

-------------------------------------------------------------------------------
-- events
-------------------------------------------------------------------------------

local ev = CreateFrame("Frame")
local started = false

local function Start()
    if started then return end
    if TRM.isWarrior == false then return end   -- the addon stays idle off warriors
    started = true
    for _, e in ipairs({ "QUEST_LOG_UPDATE", "QUEST_TURNED_IN", "QUEST_COMPLETE", "QUEST_REMOVED",
        "QUEST_ACCEPTED", "QUEST_DATA_LOAD_RESULT", "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP",
        "UPDATE_EXHAUSTION", "PLAYER_ENTERING_WORLD", "DISABLE_XP_GAIN", "ENABLE_XP_GAIN" }) do
        pcall(ev.RegisterEvent, ev, e)
    end
    Schedule()
end

ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        -- after Core's PLAYER_LOGIN has set TRM.isWarrior
        if C_Timer and C_Timer.After then C_Timer.After(1, Start) else Start() end
        return
    end
    Schedule()
end)

TRM.loadedFiles = TRM.loadedFiles or {}
TRM.loadedFiles["QuestXP.lua"] = true
