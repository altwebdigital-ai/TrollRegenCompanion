-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

-------------------------------------------------------------------------------
-- (2.6.0) Quality of life, part two: TRC's own code for the small helpers
-- players usually get from a separate "plus" add-on. It reads no other add-on.
--   automation  loot / roll / sell confirmations, skip cinematics (Shift
--               watches), "DELETE" typed for you (you still click Accept),
--               (2.6.0) guild-funds repair is not offered: no guild bank on this client
--   social      block duels, block invites from strangers, accept invites from
--               friends and guild, accept resurrection and summons
--   loot        an on-screen feed of what you looted, with its vendor value
--   chat        no fade, no side buttons, arrow keys in the edit box, no duel spam
--   interface   zone text, alerts / toasts, boss banner hidden; volume slider
--   system      camera max zoom (CVar, restored when turned off)
-- Settings: TRM.db.qol2 (the "Quality of life" window, /trc qol).
-- Every game call is guarded (pcall, the function exists); nothing protected
-- is touched in combat. Idle on characters that are not warriors (as QoL.lua).
-------------------------------------------------------------------------------

local QoL2 = {}
TRM.QoL2 = QoL2

local DEFAULTS = {
    lootConfirm = true, skipCinematics = true, fastDelete = true, guildRepair = false,
    blockDuels = false, blockInvites = false, acceptFriendInvites = false,
    acceptRes = false, acceptSummon = false,
    lootFeed = false,
    chatNoFade = false, chatNoButtons = false, chatArrows = false, chatNoDuelSpam = false,
    hideZoneText = false, hideAlerts = false, hideBossBanner = false, volumeSlider = false,
    maxZoom = false,
}
QoL2.DEFAULTS = DEFAULTS

local FEED_ROWS = 6          -- loot feed: lines shown (newest at the top)
local FEED_HOLD = 8          -- seconds a line stays at full strength
local FEED_FADE = 2          -- then it fades out over this many seconds
local FEED_MERGE = 5         -- the same item again within this many seconds adds to its line
local ZOOM_TRY = { 4, 3.4, 2.6 }    -- camera factors tried, highest first (the client caps it)

-------------------------------------------------------------------------------
-- Small helpers
-------------------------------------------------------------------------------
function QoL2.Get(key)
    local q = TRM.db and TRM.db.qol2
    local v = q and q[key]
    if v == nil then return DEFAULTS[key] end
    return v
end

local function Fill()
    if not TRM.db then return end
    if type(TRM.db.qol2) ~= "table" then TRM.db.qol2 = {} end
    for k, v in pairs(DEFAULTS) do
        if TRM.db.qol2[k] == nil then TRM.db.qol2[k] = v end
    end
end

local function Num(v)
    if TRM.IsNumber and TRM.IsNumber(v) then return v end
    return nil
end

-- a plain string (a "secret" one can't be read, compared or printed)
local function Str(v)
    if type(v) ~= "string" or (issecretvalue and issecretvalue(v)) or v == "" then return nil end
    return v
end

local function InCombat()
    return InCombatLockdown and InCombatLockdown() and true or false
end

local function Shift()
    return IsShiftKeyDown and IsShiftKeyDown() and true or false
end

local function Later(sec, fn)
    if C_Timer and C_Timer.After then C_Timer.After(sec, fn) else fn() end
end

local function Call(fn, ...)
    if type(fn) ~= "function" then return false end
    return pcall(fn, ...)
end

local function HidePopup(which)
    if StaticPopup_Hide then pcall(StaticPopup_Hide, which) end
end

-- hide now and once more on the next frame: the game may show its popup
-- after our handler ran (both listen to the same event)
local function HidePopupSoon(...)
    local list = { ... }
    for _, w in ipairs(list) do HidePopup(w) end
    Later(0, function() for _, w in ipairs(list) do HidePopup(w) end end)
end

local function Money(copper)
    if TRM.Money then return TRM.Money(copper) end
    return tostring(math.floor(copper or 0)) .. "c"
end

local function CVarGet(name)
    if C_CVar and C_CVar.GetCVar then
        local ok, v = pcall(C_CVar.GetCVar, name)
        if ok then return v end
    end
    if GetCVar then
        local ok, v = pcall(GetCVar, name)
        if ok then return v end
    end
    return nil
end

local function CVarSet(name, value)
    if C_CVar and C_CVar.SetCVar then
        local ok = pcall(C_CVar.SetCVar, name, tostring(value))
        if ok then return true end
    end
    if SetCVar then return (pcall(SetCVar, name, tostring(value))) end
    return false
end

-- "Name-Realm" -> "Name"
local function BaseName(name)
    name = Str(name)
    if not name then return nil end
    if Ambiguate then
        local ok, n = pcall(Ambiguate, name, "none")
        if ok and Str(n) then name = n end
    end
    return (name:match("^([^%-]+)")) or name
end

-------------------------------------------------------------------------------
-- 1. Loot warnings: bind on pickup loot and rolls, and the "tradable item:
-- sell anyway?" question at a vendor are answered for you
-------------------------------------------------------------------------------
local function OnLootBind(slot)
    if not QoL2.Get("lootConfirm") or not Num(slot) or not ConfirmLootSlot then return end
    if Call(ConfirmLootSlot, slot) then HidePopupSoon("LOOT_BIND") end
end

local function OnLootRoll(rollID, rollType)
    if not QoL2.Get("lootConfirm") or not Num(rollID) or not ConfirmLootRoll then return end
    if Call(ConfirmLootRoll, rollID, rollType) then HidePopupSoon("CONFIRM_LOOT_ROLL") end
end

local function OnTradeTimer()
    if not QoL2.Get("lootConfirm") or not SellCursorItem or InCombat() then return end
    if Call(SellCursorItem) then HidePopupSoon("CONFIRM_MERCHANT_TRADE_TIMER_REMOVAL") end
end

-------------------------------------------------------------------------------
-- 2. Cinematics and movies skipped (hold Shift when they start to watch)
-------------------------------------------------------------------------------
local function OnCinematic(canCancel)
    if not QoL2.Get("skipCinematics") or Shift() or canCancel == false then return end
    Later(0.1, function()
        if CinematicFrame_CancelCinematic then
            if Call(CinematicFrame_CancelCinematic) then return end
        end
        Call(StopCinematic)
    end)
end

local function OnMovie()
    if not QoL2.Get("skipCinematics") or Shift() then return end
    Later(0.1, function()
        local mf = MovieFrame
        if mf and mf.StopMovie and Call(mf.StopMovie, mf) then return end
        Call(GameMovieFinished)
    end)
end

-------------------------------------------------------------------------------
-- 3. Duels refused
-------------------------------------------------------------------------------
local function OnDuel(challenger)
    if not QoL2.Get("blockDuels") or not CancelDuel then return end
    if not Call(CancelDuel) then return end
    HidePopupSoon("DUEL_REQUESTED")
    local who = BaseName(challenger)
    if who then
        TRM:Print(string.format(L2("refused a duel from %s.", "recusou um duelo de %s."), who))
    else
        TRM:Print(L2("refused a duel.", "recusou um duelo."))
    end
end

-------------------------------------------------------------------------------
-- 4, 5. Party invites: friends and guild members count as friends
-------------------------------------------------------------------------------
local function IsFriend(name, guid)
    guid = Str(guid)
    local FL = C_FriendList
    if guid and FL and FL.IsFriend then
        local ok, yes = pcall(FL.IsFriend, guid)
        if ok and yes == true then return true end
    end
    if guid and IsGuildMember then
        local ok, yes = pcall(IsGuildMember, guid)
        if ok and yes == true then return true end
    end
    local BN = C_BattleNet
    if guid and BN and BN.GetGameAccountInfoByGUID then
        local ok, info = pcall(BN.GetGameAccountInfoByGUID, guid)
        if ok and type(info) == "table" then return true end
    end
    local who = BaseName(name)
    if not who then return false end
    if FL and FL.GetNumFriends and FL.GetFriendInfoByIndex then
        local ok, n = pcall(FL.GetNumFriends)
        for i = 1, (ok and Num(n)) or 0 do
            local okI, info = pcall(FL.GetFriendInfoByIndex, i)
            if okI and type(info) == "table" and BaseName(info.name) == who then return true end
        end
    end
    if IsInGuild and IsInGuild() and GetNumGuildMembers and GetGuildRosterInfo then
        local ok, n = pcall(GetNumGuildMembers)
        for i = 1, (ok and Num(n)) or 0 do
            local okI, gname = pcall(GetGuildRosterInfo, i)
            if okI and BaseName(gname) == who then return true end
        end
    end
    return false
end

local function OnPartyInvite(name, guid)
    local friend = IsFriend(name, guid)
    local who = BaseName(name)
    if friend then
        if not QoL2.Get("acceptFriendInvites") or not AcceptGroup then return end
        if not Call(AcceptGroup) then return end
        -- the game's invite popup declines on hide unless it was accepted
        local function Close()
            if StaticPopup_FindVisible then
                local ok, dialog = pcall(StaticPopup_FindVisible, "PARTY_INVITE")
                if ok and type(dialog) == "table" then dialog.inviteAccepted = 1 end
            end
            HidePopup("PARTY_INVITE")
        end
        Close()
        Later(0, Close)
        TRM:Print(who and string.format(L2("joined the group of %s (friend or guild).", "entrou no grupo de %s (amigo ou guilda)."), who)
            or L2("joined a friend's group.", "entrou no grupo de um amigo."))
    elseif QoL2.Get("blockInvites") and DeclineGroup then
        if not Call(DeclineGroup) then return end
        HidePopupSoon("PARTY_INVITE")
        TRM:Print(who and string.format(L2("declined a group invite from %s (not a friend or guild member).",
            "recusou um convite de grupo de %s (não é amigo nem da guilda)."), who)
            or L2("declined a group invite from a stranger.", "recusou um convite de grupo de um desconhecido."))
    end
end

-------------------------------------------------------------------------------
-- 6. Resurrection and summons accepted
-------------------------------------------------------------------------------
-- a resurrection cast during a fight (the caster or the boss fight still on)
local function CombatRes(who)
    if IsEncounterInProgress then
        local ok, yes = pcall(IsEncounterInProgress)
        if ok and yes == true then return true end
    end
    if who and UnitAffectingCombat then
        local ok, yes = pcall(UnitAffectingCombat, who)
        if ok and yes == true then return true end
    end
    return false
end

local function AcceptRes(who)
    if not AcceptResurrect then return end
    if Call(AcceptResurrect) then
        HidePopupSoon("RESURRECT", "RESURRECT_NO_SICKNESS", "RESURRECT_NO_TIMER")
        TRM:Print(who and string.format(L2("accepted the resurrection from %s.", "aceitou a ressurreição de %s."), who)
            or L2("accepted a resurrection.", "aceitou uma ressurreição."))
    end
end

local function OnResurrect(inviter)
    if not QoL2.Get("acceptRes") then return end
    local who = BaseName(inviter)
    if CombatRes(who) then
        TRM:Print(L2("resurrection during a fight: left for you to accept.", "ressurreição durante uma luta: fica para você aceitar."))
        return
    end
    -- a recovery delay keeps the game's Accept button off: wait it out
    local delay = 0
    if GetCorpseRecoveryDelay then
        local ok, d = pcall(GetCorpseRecoveryDelay)
        delay = (ok and Num(d)) or 0
    end
    if delay > 0 then
        Later(delay + 0.5, function() TRM:Safe("accept resurrection", AcceptRes, who) end)
    else
        AcceptRes(who)
    end
end

local summonPending = false

local function SummonInfo()
    local S = C_SummonInfo
    local who, area, left
    if S then
        if S.GetSummonConfirmSummoner then local ok, v = pcall(S.GetSummonConfirmSummoner) who = ok and v or nil end
        if S.GetSummonConfirmAreaName then local ok, v = pcall(S.GetSummonConfirmAreaName) area = ok and v or nil end
        if S.GetSummonConfirmTimeLeft then local ok, v = pcall(S.GetSummonConfirmTimeLeft) left = ok and v or nil end
    else
        if GetSummonConfirmSummoner then local ok, v = pcall(GetSummonConfirmSummoner) who = ok and v or nil end
        if GetSummonConfirmAreaName then local ok, v = pcall(GetSummonConfirmAreaName) area = ok and v or nil end
        if GetSummonConfirmTimeLeft then local ok, v = pcall(GetSummonConfirmTimeLeft) left = ok and v or nil end
    end
    return BaseName(who), Str(area), Num(left)
end

local function AcceptSummon()
    summonPending = false
    if not QoL2.Get("acceptSummon") then return end
    local who, area, left = SummonInfo()
    if left and left <= 0 then return end              -- it ran out
    if UnitAffectingCombat and UnitAffectingCombat("player") then
        summonPending = true                           -- after the fight
        return
    end
    local S = C_SummonInfo
    local ok = (S and S.ConfirmSummon and Call(S.ConfirmSummon)) or Call(ConfirmSummon)
    if not ok then return end
    HidePopupSoon("CONFIRM_SUMMON", "CONFIRM_SUMMON_STARTING_AREA", "CONFIRM_SUMMON_SCENARIO")
    if who and area then
        TRM:Print(string.format(L2("accepted the summon from %s to %s.", "aceitou a invocação de %s para %s."), who, area))
    else
        TRM:Print(L2("accepted a summon.", "aceitou uma invocação."))
    end
end

local function OnSummon()
    if not QoL2.Get("acceptSummon") then return end
    -- a moment for the game's own popup and the summon's details
    Later(1, function() TRM:Safe("accept summon", AcceptSummon) end)
end

-------------------------------------------------------------------------------
-- 7. Camera max zoom (CVar cameraDistanceMaxZoomFactor), restored when off
-------------------------------------------------------------------------------
local zoomWanted = false        -- a change waiting for the end of combat

local function ApplyZoom()
    zoomWanted = false
    if InCombat() then
        zoomWanted = true
        return
    end
    local q = TRM.db and TRM.db.qol2
    if not q then return end
    local name = "cameraDistanceMaxZoomFactor"
    if QoL2.Get("maxZoom") then
        if q.camPrev == nil then q.camPrev = CVarGet(name) or false end
        for _, v in ipairs(ZOOM_TRY) do
            CVarSet(name, v)
            local now = tonumber(CVarGet(name) or "")
            if now and now >= v - 0.01 then break end
        end
    elseif q.camPrev ~= nil then
        if q.camPrev then CVarSet(name, q.camPrev) end
        q.camPrev = nil
    end
end

-------------------------------------------------------------------------------
-- 8. Zone text, alerts / toasts and the boss banner hidden (a hook on show,
-- set once; each frame is skipped when this client has none)
-------------------------------------------------------------------------------
local hooked = {}

local function HideOnShow(frame, key)
    if type(frame) ~= "table" or not frame.HookScript or hooked[frame] then return end
    hooked[frame] = true
    frame:HookScript("OnShow", function(self)
        if QoL2.started and QoL2.Get(key) then self:Hide() end
    end)
end

local function ApplyHiders()
    if QoL2.Get("hideZoneText") then
        HideOnShow(ZoneTextFrame, "hideZoneText")
        HideOnShow(SubZoneTextFrame, "hideZoneText")
        for _, f in ipairs({ ZoneTextFrame, SubZoneTextFrame }) do
            if type(f) == "table" and f.IsShown and f:IsShown() then f:Hide() end
        end
    end
    if false then      -- (2.6.0) no boss banner on this client: option removed
        HideOnShow(BossBanner, "hideBossBanner")
        if type(BossBanner) == "table" and BossBanner.IsShown and BossBanner:IsShown() then BossBanner:Hide() end
    end
    if QoL2.Get("hideAlerts") and not hooked.alerts and type(AlertFrame) == "table"
        and type(AlertFrame.AddAlertFrame) == "function" and hooksecurefunc then
        hooked.alerts = true
        hooksecurefunc(AlertFrame, "AddAlertFrame", function(_, frame)
            if QoL2.started and QoL2.Get("hideAlerts") and type(frame) == "table" and frame.Hide then
                pcall(frame.Hide, frame)
            end
        end)
    end
end

-------------------------------------------------------------------------------
-- 9. Fast delete: the "type DELETE" box of a good item is filled in. You
-- still click Accept; nothing is ever deleted here.
-------------------------------------------------------------------------------
local DELETE_POPUPS = { DELETE_GOOD_ITEM = true, DELETE_GOOD_QUEST_ITEM = true }

local function FillDelete(which)
    if not (QoL2.started and QoL2.Get("fastDelete") and DELETE_POPUPS[which] and StaticPopup_FindVisible) then return end
    local ok, dialog = pcall(StaticPopup_FindVisible, which)
    if not ok or type(dialog) ~= "table" then return end
    local box = dialog.editBox or dialog.EditBox
    if not box and dialog.GetEditBox then
        local okB, b = pcall(dialog.GetEditBox, dialog)
        box = okB and b or nil
    end
    if not box and dialog.GetName then
        local n = dialog:GetName()
        box = n and _G[n .. "EditBox"]
    end
    if type(box) == "table" and box.SetText then
        box:SetText(Str(DELETE_ITEM_CONFIRM_STRING) or "DELETE")
    end
end

-------------------------------------------------------------------------------
-- 10. Repair with guild funds first. QoL.lua's auto repair stays the one that
-- repairs; it asks here first (one repair, never two).
--   QoL2.WantGuildRepair(cost)  true when the setting is on and the guild can pay
--   QoL2.TryGuildRepair(cost)   repairs with guild funds and says so; true when done
-------------------------------------------------------------------------------
function QoL2.WantGuildRepair(cost)
    if not (QoL2.started and QoL2.Get("guildRepair")) or InCombat() then return false end
    if not (CanGuildBankRepair and RepairAllItems) then return false end
    local ok, can = pcall(CanGuildBankRepair)
    if not ok or not can then return false end
    cost = Num(cost)
    if cost and GetGuildBankWithdrawMoney then
        local okW, w = pcall(GetGuildBankWithdrawMoney)
        w = okW and Num(w)
        if w and w >= 0 and w < cost then return false end      -- -1 = no daily limit
    end
    if cost and GetGuildBankMoney then
        local okM, m = pcall(GetGuildBankMoney)
        m = okM and Num(m)
        if m and m < cost then return false end
    end
    return true
end

function QoL2.TryGuildRepair(cost)
    if not QoL2.WantGuildRepair(cost) then return false end
    if not Call(RepairAllItems, true) then return false end
    if Num(cost) then
        TRM:Print(string.format(L2("repaired everything with guild funds (%s).", "reparou tudo com o dinheiro da guilda (%s)."), Money(cost)))
    else
        TRM:Print(L2("repaired everything with guild funds.", "reparou tudo com o dinheiro da guilda."))
    end
    return true
end

-------------------------------------------------------------------------------
-- 11. Loot feed: what you just looted, with its vendor value, fading away
-------------------------------------------------------------------------------
local feed = {}             -- newest first: { link, n, t }
local feedSlots = {}        -- [slot] = { link, n } of the open loot window
local feedFrame
local feedMove = false      -- the Quality of life window is open: show it to drag
local SLOT_ITEM = (Enum and Enum.LootSlotType and Enum.LootSlotType.Item) or 1

local function FeedSnapshot()
    wipe(feedSlots)
    if not QoL2.Get("lootFeed") then return end
    local n = Num(GetNumLootItems and GetNumLootItems()) or 0
    for i = 1, n do
        local item = true
        if GetLootSlotType then
            local ok, t = pcall(GetLootSlotType, i)
            if ok and Num(t) then item = (t == SLOT_ITEM) end
        end
        if item then
            local okL, link = pcall(GetLootSlotLink, i)
            local ok, _, _, qty = pcall(GetLootSlotInfo, i)
            link = okL and Str(link)
            if link then feedSlots[i] = { link = link, n = (ok and Num(qty)) or 1 } end
        end
    end
end

local function FeedValue(e)
    local price = TRM.QoL and TRM.QoL.SellPrice and TRM.QoL.SellPrice(e.link)
    if price and price > 0 then return price * (e.n or 1) end
    return nil
end

local RefreshFeed

local function FeedCleared(slot)
    local e = Num(slot) and feedSlots[slot]
    if not e then return end
    feedSlots[slot] = nil
    local now = GetTime()
    local top = feed[1]
    if top and top.link == e.link and now - top.t < FEED_MERGE then
        top.n = top.n + e.n
        top.t = now
    else
        table.insert(feed, 1, { link = e.link, n = e.n, t = now })
        while #feed > FEED_ROWS do table.remove(feed) end
    end
    if RefreshFeed then RefreshFeed() end
end

local function ItemIcon(link)
    local get = TRM.API and TRM.API.GetItemInfo
    if not get then return nil end
    local ok, _, _, _, _, _, _, _, _, _, icon = pcall(get, link)
    return ok and icon or nil
end

local function SaveFeedPos(f)
    local q = TRM.db and TRM.db.qol2
    if not q then return end
    local point, _, rel, x, y = f:GetPoint(1)
    if point then q.feedPos = { point = point, rel = rel, x = math.floor((x or 0) + 0.5), y = math.floor((y or 0) + 0.5) } end
end

local function BuildFeed()
    local Skin = TRM.Skin
    if feedFrame or not Skin then return feedFrame end
    local f = CreateFrame("Frame", "TrollRegenCompanionLootFeed", UIParent, Skin.TEMPLATE)
    f:SetSize(250, 16 + FEED_ROWS * 20)
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) if feedMove then self:StartMoving() end end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SaveFeedPos(self)
    end)
    local pos = TRM.db and TRM.db.qol2 and TRM.db.qol2.feedPos
    if type(pos) == "table" and pos.point then
        f:SetPoint(pos.point, UIParent, pos.rel or pos.point, pos.x or 0, pos.y or 0)
    else
        f:SetPoint("RIGHT", UIParent, "RIGHT", -260, -60)
    end
    -- the box only shows while you can move it (the Quality of life window is open)
    Skin.Rounded(f, 6)
    f.title = Skin.RoleText(f, "label")
    f.title:SetPoint("TOPLEFT", 8, -4)
    f.rows = {}
    for i = 1, FEED_ROWS do
        local r = CreateFrame("Frame", nil, f)
        r:SetHeight(18)
        r:SetPoint("TOPLEFT", 6, -16 - (i - 1) * 20)
        r:SetPoint("TOPRIGHT", -6, -16 - (i - 1) * 20)
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(16, 16)
        r.icon:SetPoint("LEFT", 0, 0)
        r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        r.value = Skin.RoleText(r, "small", "RIGHT")
        r.value:SetPoint("RIGHT", 0, 0)
        r.text = Skin.RoleText(r, "small")
        r.text:SetPoint("LEFT", r.icon, "RIGHT", 4, 0)
        r.text:SetPoint("RIGHT", r.value, "LEFT", -6, 0)
        r.text:SetWordWrap(false)
        r:Hide()
        f.rows[i] = r
    end
    local acc = 0
    f:SetScript("OnUpdate", function(self, elapsed)
        acc = acc + elapsed
        if acc < 0.1 then return end
        acc = 0
        if RefreshFeed then RefreshFeed() end
    end)
    f:Hide()
    feedFrame = f
    return f
end

RefreshFeed = function()
    if not (QoL2.started and QoL2.Get("lootFeed")) then
        if feedFrame then feedFrame:Hide() end
        return
    end
    local f = BuildFeed()
    if not f then return end
    local now = GetTime()
    -- drop lines that have faded out
    for i = #feed, 1, -1 do
        if not feedMove and now - feed[i].t > FEED_HOLD + FEED_FADE then table.remove(feed, i) end
    end
    if #feed == 0 and not feedMove then
        f:Hide()
        return
    end
    local Skin = TRM.Skin
    if feedMove then
        f:SetBackdropColor(Skin.IRON[1], Skin.IRON[2], Skin.IRON[3], 0.85)
        f:SetBackdropBorderColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], 0.9)
        f.title:SetText(L2("Loot feed - drag to move", "Saque recente - arraste para mover"))
        f.title:Show()
    else
        f:SetBackdropColor(0, 0, 0, 0)
        f:SetBackdropBorderColor(0, 0, 0, 0)
        f.title:Hide()
    end
    f:EnableMouse(feedMove)
    for i, r in ipairs(f.rows) do
        local e = feed[i]
        if e then
            r.icon:SetTexture(ItemIcon(e.link) or "Interface\\Icons\\INV_Misc_QuestionMark")
            r.text:SetText(e.n > 1 and (e.link .. " x" .. e.n) or e.link)
            local v = FeedValue(e)
            r.value:SetText(v and Money(v) or "")
            local age = now - e.t
            local a = 1
            if not feedMove and age > FEED_HOLD then a = math.max(0, 1 - (age - FEED_HOLD) / FEED_FADE) end
            r:SetAlpha(a)
            r:Show()
        elseif feedMove and i == 1 then
            r.icon:SetTexture("Interface\\Icons\\INV_Misc_Bag_10")
            r.text:SetText(L2("Items you loot show here.", "Os itens que você saquear aparecem aqui."))
            r.value:SetText("")
            r:SetAlpha(1)
            r:Show()
        else
            r:Hide()
        end
    end
    f:Show()
end

-- The Quality of life window shows the feed so it can be dragged.
function QoL2.SetFeedMoveMode(on)
    feedMove = on and true or false
    if feedFrame and not feedMove then feedFrame:StopMovingOrSizing() end
    TRM:Safe("loot feed", RefreshFeed)
end

-------------------------------------------------------------------------------
-- 12. Chat: fade, side buttons, arrow keys, duel spam
-------------------------------------------------------------------------------
local CHAT_BUTTONS = { "ChatFrameMenuButton", "ChatFrameChannelButton", "QuickJoinToastButton",
    "ChatFrameToggleVoiceDeafenButton", "ChatFrameToggleVoiceMuteButton" }
local arrowPrev = {}        -- [edit box] = its alt-arrow mode before we changed it
local hiddenByUs = {}       -- [button or button frame] = true while we keep it hidden
local fadeTouched = false   -- chat fading turned off by us (turned back on only then)

local function ChatWindows()
    return Num(NUM_CHAT_WINDOWS) or 10
end

local function ScrollChat(self, delta)
    if delta > 0 then
        if Shift() and self.ScrollToTop then self:ScrollToTop() elseif self.ScrollUp then self:ScrollUp() end
    else
        if Shift() and self.ScrollToBottom then self:ScrollToBottom() elseif self.ScrollDown then self:ScrollDown() end
    end
end

local function ApplyChat()
    local noFade, noButtons, arrows = QoL2.Get("chatNoFade"), QoL2.Get("chatNoButtons"), QoL2.Get("chatArrows")
    for i = 1, ChatWindows() do
        local cf = _G["ChatFrame" .. i]
        if type(cf) == "table" then
            if cf.SetFading and (noFade or fadeTouched) then pcall(cf.SetFading, cf, not noFade) end
            if noButtons then
                -- the wheel keeps scrolling with the arrows gone
                if cf.EnableMouseWheel then pcall(cf.EnableMouseWheel, cf, true) end
                if cf.GetScript and not cf:GetScript("OnMouseWheel") then cf:SetScript("OnMouseWheel", ScrollChat) end
            end
        end
        local bf = _G["ChatFrame" .. i .. "ButtonFrame"]
        if type(bf) == "table" then
            HideOnShow(bf, "chatNoButtons")
            if noButtons then
                bf:Hide()
                hiddenByUs[bf] = true
            elseif hiddenByUs[bf] then
                hiddenByUs[bf] = nil
                if type(cf) == "table" and cf.IsShown and cf:IsShown() then bf:Show() end
            end
        end
        local eb = _G["ChatFrame" .. i .. "EditBox"]
        if type(eb) == "table" and eb.SetAltArrowKeyMode then
            if arrows then
                if arrowPrev[eb] == nil then
                    local prev = true
                    if eb.GetAltArrowKeyMode then
                        local ok, v = pcall(eb.GetAltArrowKeyMode, eb)
                        if ok and type(v) == "boolean" then prev = v end
                    end
                    arrowPrev[eb] = prev
                end
                pcall(eb.SetAltArrowKeyMode, eb, false)
            elseif arrowPrev[eb] ~= nil then
                pcall(eb.SetAltArrowKeyMode, eb, arrowPrev[eb])
                arrowPrev[eb] = nil
            end
        end
    end
    for _, name in ipairs(CHAT_BUTTONS) do
        local b = _G[name]
        if type(b) == "table" and b.Hide then
            HideOnShow(b, "chatNoButtons")
            if noButtons then
                b:Hide()
                hiddenByUs[b] = true
            elseif hiddenByUs[b] then
                hiddenByUs[b] = nil
                b:Show()
            end
        end
    end
    fadeTouched = noFade and true or false
end

-- "%1$s has defeated %2$s in a duel" -> a pattern
local duelPatterns
local function DuelPatterns()
    if duelPatterns then return duelPatterns end
    duelPatterns = {}
    local MARK = string.char(1)
    for _, fmt in pairs({ Str(DUEL_WINNER_KNOCKOUT) or false, Str(DUEL_WINNER_RETREAT) or false }) do
        if fmt then
            local p = fmt:gsub("%%%d%$s", MARK):gsub("%%s", MARK)
            p = p:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0"):gsub(MARK, ".+")
            duelPatterns[#duelPatterns + 1] = "^" .. p .. "$"
        end
    end
    return duelPatterns
end

-- other players' duel results only; yours stay
local function DuelFilter(_, _, msg)
    if not (QoL2.started and QoL2.Get("chatNoDuelSpam")) then return false end
    msg = Str(msg)
    if not msg then return false end
    local me = Str(UnitName and UnitName("player"))
    if me and msg:find(me, 1, true) then return false end
    for _, p in ipairs(DuelPatterns()) do
        if msg:match(p) then return true end
    end
    return false
end

local filterAdded = false
local function AddDuelFilter()
    if filterAdded then return end
    local add = ChatFrame_AddMessageEventFilter
    if not add and type(ChatFrameUtil) == "table" then add = ChatFrameUtil.AddMessageEventFilter end
    if type(add) ~= "function" then return end
    if pcall(add, "CHAT_MSG_SYSTEM", DuelFilter) then filterAdded = true end
end

-------------------------------------------------------------------------------
-- 13. Master volume slider under the minimap (CVar Sound_MasterVolume)
-------------------------------------------------------------------------------
local volume

local function VolumeNow()
    local v = tonumber(CVarGet("Sound_MasterVolume") or "")
    return v and math.floor(v * 100 + 0.5) or 100
end

local function BuildVolume()
    local Skin = TRM.Skin
    if volume or not Skin then return volume end
    local parent = Minimap or UIParent
    local s = CreateFrame("Slider", nil, parent, Skin.TEMPLATE)
    s:SetSize(110, 12)
    if Minimap then
        s:SetPoint("TOP", Minimap, "BOTTOM", 0, -34)      -- under the coordinates (-16, 14 high)
    else
        s:SetPoint("TOP", UIParent, "TOP", 0, -220)
    end
    Skin.Rounded(s, 4)
    s:SetBackdropColor(Skin.FIELD[1], Skin.FIELD[2], Skin.FIELD[3], 0.9)
    s:SetBackdropBorderColor(Skin.FIELD_EDGE[1], Skin.FIELD_EDGE[2], Skin.FIELD_EDGE[3], 1)
    s:SetOrientation("HORIZONTAL")
    s:SetMinMaxValues(0, 100)
    s:SetValueStep(5)
    if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
    s:SetThumbTexture("Interface\\Buttons\\UI-SliderBar-Button-Horizontal")
    local thumb = s.GetThumbTexture and s:GetThumbTexture()
    if thumb then thumb:SetSize(18, 18) end
    s.label = Skin.RoleText(s, "hint", "RIGHT")
    s.label:SetPoint("RIGHT", s, "LEFT", -4, 0)
    s:EnableMouseWheel(true)
    s:SetScript("OnMouseWheel", function(self, delta)
        self:SetValue(math.max(0, math.min(100, (self:GetValue() or 0) + delta * 5)))
    end)
    s:SetScript("OnValueChanged", function(self, v)
        v = math.floor((v or 0) + 0.5)
        self.label:SetText(v .. "%")
        if self.syncing then return end
        CVarSet("Sound_MasterVolume", v / 100)
    end)
    s:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(string.format(L2("Master volume: %d%%", "Volume geral: %d%%"), math.floor(self:GetValue() + 0.5)), 1, 1, 1)
        if Skin.AddClickHint then
            Skin.AddClickHint(GameTooltip, "Drag or mouse wheel: change", "Arraste ou roda do mouse: mudar")
        end
        GameTooltip:Show()
    end)
    s:SetScript("OnLeave", GameTooltip_Hide)
    function s:Sync()
        self.syncing = true
        self:SetValue(VolumeNow())
        self.label:SetText(VolumeNow() .. "%")
        self.syncing = nil
    end
    s:Hide()
    volume = s
    return s
end

local function ApplyVolume()
    if QoL2.started and QoL2.Get("volumeSlider") then
        local s = BuildVolume()
        if s then
            s:Sync()
            s:Show()
        end
    elseif volume then
        volume:Hide()
    end
end

-------------------------------------------------------------------------------
-- Settings changes (the Quality of life window)
-------------------------------------------------------------------------------
local function ApplyAll()
    TRM:Safe("camera zoom", ApplyZoom)
    TRM:Safe("hide frames", ApplyHiders)
    TRM:Safe("chat", ApplyChat)
    TRM:Safe("volume", ApplyVolume)
    TRM:Safe("loot feed", RefreshFeed)
end

function QoL2.Set(key, v)
    Fill()
    if not (TRM.db and TRM.db.qol2) then return end
    TRM.db.qol2[key] = v
    if not QoL2.started then return end
    if key == "maxZoom" then
        TRM:Safe("camera zoom", ApplyZoom)
    elseif key == "hideZoneText" or key == "hideAlerts" or key == "hideBossBanner" then
        TRM:Safe("hide frames", ApplyHiders)
    elseif key == "chatNoFade" or key == "chatNoButtons" or key == "chatArrows" then
        TRM:Safe("chat", ApplyChat)
    elseif key == "volumeSlider" then
        TRM:Safe("volume", ApplyVolume)
    elseif key == "lootFeed" then
        if not v then wipe(feed) end
        TRM:Safe("loot feed", RefreshFeed)
    end
end

-- what this client offers, for the window (a feature it lacks is greyed)
function QoL2.Supported(key)
    if key == "lootConfirm" then return (ConfirmLootSlot or ConfirmLootRoll or SellCursorItem) ~= nil end
    if key == "skipCinematics" then return (CinematicFrame_CancelCinematic or StopCinematic or MovieFrame) ~= nil end
    if key == "blockDuels" then return CancelDuel ~= nil end
    if key == "blockInvites" then return DeclineGroup ~= nil end
    if key == "acceptFriendInvites" then return AcceptGroup ~= nil end
    if key == "acceptRes" then return AcceptResurrect ~= nil end
    if key == "acceptSummon" then return (C_SummonInfo and C_SummonInfo.ConfirmSummon or ConfirmSummon) ~= nil end
    if key == "hideZoneText" then return (ZoneTextFrame or SubZoneTextFrame) ~= nil end
    if key == "hideAlerts" then return type(AlertFrame) == "table" and type(AlertFrame.AddAlertFrame) == "function" end
    if key == "hideBossBanner" then return BossBanner ~= nil end
    if key == "fastDelete" then return StaticPopup_FindVisible ~= nil end
    if key == "guildRepair" then return CanGuildBankRepair ~= nil end
    if key == "chatNoDuelSpam" then
        return (ChatFrame_AddMessageEventFilter or (type(ChatFrameUtil) == "table" and ChatFrameUtil.AddMessageEventFilter)) ~= nil
            and Str(DUEL_WINNER_KNOCKOUT) ~= nil and Str(DUEL_WINNER_RETREAT) ~= nil
    end
    return true
end

-------------------------------------------------------------------------------
-- Events
-------------------------------------------------------------------------------
local ev = CreateFrame("Frame")
QoL2.frame = ev

local EVENTS = {
    "LOOT_BIND_CONFIRM", "CONFIRM_LOOT_ROLL", "CONFIRM_DISENCHANT_ROLL", "MERCHANT_CONFIRM_TRADE_TIMER_REMOVAL",
    "CINEMATIC_START", "PLAY_MOVIE", "DUEL_REQUESTED", "PARTY_INVITE_REQUEST",
    "RESURRECT_REQUEST", "CONFIRM_SUMMON", "PLAYER_REGEN_ENABLED",
    "LOOT_READY", "LOOT_OPENED", "LOOT_SLOT_CLEARED", "LOOT_CLOSED", "CVAR_UPDATE",
}

local function Start()
    if QoL2.started then return end
    local _, class = UnitClass("player")
    if class ~= "WARRIOR" then return end      -- the addon stays idle off warriors
    QoL2.started = true
    Fill()
    for _, e in ipairs(EVENTS) do pcall(ev.RegisterEvent, ev, e) end
    if hooksecurefunc and StaticPopup_Show then
        hooksecurefunc("StaticPopup_Show", function(which)
            TRM:Safe("fast delete", FillDelete, which)
        end)
    end
    if QoL2.Supported("chatNoDuelSpam") then TRM:Safe("chat filter", AddDuelFilter) end
    ApplyAll()
    -- chat windows and the minimap finish setting up after login
    Later(2, function() TRM:Safe("chat", ApplyChat) end)
end

ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function(_, event, a1, a2, a3, a4, a5, a6, a7)
    if event == "PLAYER_LOGIN" then
        TRM:Safe("quality of life 2", Start)
    elseif event == "LOOT_BIND_CONFIRM" then
        TRM:Safe("loot warnings", OnLootBind, a1)
    elseif event == "CONFIRM_LOOT_ROLL" or event == "CONFIRM_DISENCHANT_ROLL" then
        TRM:Safe("loot warnings", OnLootRoll, a1, a2)
    elseif event == "MERCHANT_CONFIRM_TRADE_TIMER_REMOVAL" then
        TRM:Safe("loot warnings", OnTradeTimer)
    elseif event == "CINEMATIC_START" then
        TRM:Safe("skip cinematics", OnCinematic, a1)
    elseif event == "PLAY_MOVIE" then
        TRM:Safe("skip cinematics", OnMovie)
    elseif event == "DUEL_REQUESTED" then
        TRM:Safe("block duels", OnDuel, a1)
    elseif event == "PARTY_INVITE_REQUEST" then
        TRM:Safe("party invites", OnPartyInvite, a1, a7)
    elseif event == "RESURRECT_REQUEST" then
        TRM:Safe("accept resurrection", OnResurrect, a1)
    elseif event == "CONFIRM_SUMMON" then
        TRM:Safe("accept summon", OnSummon)
    elseif event == "PLAYER_REGEN_ENABLED" then
        if zoomWanted then TRM:Safe("camera zoom", ApplyZoom) end
        if summonPending then TRM:Safe("accept summon", AcceptSummon) end
    elseif event == "LOOT_READY" or event == "LOOT_OPENED" then
        TRM:Safe("loot feed", FeedSnapshot)
    elseif event == "LOOT_SLOT_CLEARED" then
        TRM:Safe("loot feed", FeedCleared, a1)
    elseif event == "LOOT_CLOSED" then
        wipe(feedSlots)
    elseif event == "CVAR_UPDATE" then
        local name = Str(a1) and a1:lower()
        if volume and volume:IsShown() and name and name:find("master", 1, true) and name:find("volume", 1, true) then volume:Sync() end
    end
end)

TRM.loadedFiles = TRM.loadedFiles or {}
TRM.loadedFiles["QoL2.lua"] = true
