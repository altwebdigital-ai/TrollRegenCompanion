-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

-------------------------------------------------------------------------------
-- Two things on the game's character window (C):
--  1. the Spirit stat's hover tooltip gets our regen lines at the end;
--  2. a Troll Warrior Companion tab joins the column of round tabs outside
--     the window's right edge, with a Spirit Watch tab under it when that
--     add-on is loaded.
-- Nothing here hooks the character window or a game function (that is what
-- brings the "add-on blocked" popup): only the stat frames' own OnEnter is
-- post-hooked, and the tabs are found and placed by polling every 2 s while
-- the window is open, never in combat.
-------------------------------------------------------------------------------

local SOFT_RED = { 1, 0.4, 0.35 }
local MINT = { 0.25, 0.88, 0.54 }

-------------------------------------------------------------------------------
-- 1. Spirit tooltip
-------------------------------------------------------------------------------
local statHooked = {}           -- stat frame -> true once hooked (this session)

-- The label text of a stat frame, or nil. Plain strings only.
local function StatLabel(frame)
    local fs = frame.Label
    if not fs then
        local name = frame.GetName and frame:GetName()
        fs = name and _G[name .. "Label"]
    end
    if not (fs and fs.GetText) then return nil end
    local ok, text = pcall(fs.GetText, fs)
    if ok and type(text) == "string" then return text end
    return nil
end

local function Mentions(text, word)
    local ok, at = pcall(string.find, text, word, 1, true)
    return ok and at ~= nil
end

local function N(v)
    if type(v) ~= "number" then return 0 end
    return v
end

-- Our lines under the game's own Spirit tooltip.
local function AddRegenLines(tip)
    if not TRM.ready then return end
    local m = TRM:Current()
    if type(m) ~= "table" then return end
    local spirit, base, buffs = TRM:GetSpirit()
    spirit, base, buffs = N(spirit), N(base), N(buffs)
    local gear = spirit - base - buffs
    if gear < 0 then gear = 0 end
    local _, maxHP = TRM.Health()
    maxHP = N(maxHP)
    local rest, fight = N(m.oocHPS), N(m.combatHPS)
    local perSec = L2("%.1f hp/s, %.0f per 5 s, %.0f per min", "%.1f hp/s, %.0f a cada 5 s, %.0f por min")

    tip:AddLine(" ")
    tip:AddLine((TRM.color or "|cff3fe08a") .. "Troll Warrior Companion|r")
    tip:AddDoubleLine(L2("Spirit", "Espírito"),
        string.format("%d  |cff9c9c9c" .. L2("(%d base + %d gear + %d buffs)", "(%d base + %d equipamento + %d buffs)") .. "|r",
            math.floor(spirit + 0.5), math.floor(base + 0.5), math.floor(gear + 0.5), math.floor(buffs + 0.5)),
        1, 1, 1, 1, 1, 1)
    tip:AddDoubleLine(L2("Resting", "Descansando"), string.format(perSec, rest, rest * 5, rest * 60),
        MINT[1], MINT[2], MINT[3], 1, 1, 1)
    tip:AddDoubleLine(L2("In a fight", "Em luta"), string.format(perSec, fight, fight * 5, fight * 60),
        SOFT_RED[1], SOFT_RED[2], SOFT_RED[3], 1, 1, 1)
    tip:AddDoubleLine(L2("Each regen tick (about 2 s)", "Cada tick de regen (cerca de 2 s)"),
        string.format(L2("%.1f resting, %.1f in a fight", "%.1f descansando, %.1f em luta"), N(m.oocTick), N(m.combatTick)),
        0.8, 0.8, 0.8, 1, 1, 1)

    local hp5 = N(m.hp5PerSec) * 5
    if hp5 > 0 then
        tip:AddDoubleLine(L2("HP5 (also heals in a fight)", "HP5 (também cura em luta)"),
            string.format("%d", math.floor(hp5 + 0.5)), 0.8, 0.8, 0.8, 1, 1, 1)
    end
    if maxHP > 0 then
        tip:AddDoubleLine(L2("Fight regen a minute, % of max health", "Regen em luta por minuto, % da vida máxima"),
            string.format("%.1f%%", N(m.combatPerMin) / maxHP * 100), 0.8, 0.8, 0.8, 1, 1, 1)
        if rest > 0 then
            tip:AddDoubleLine(L2("Resting from empty to full", "Descansando do zero até cheio"),
                TRM.FormatTime(maxHP / rest), 0.8, 0.8, 0.8, 1, 1, 1)
        end
        -- the guide's goal, with your HP5 counted as on every other screen
        local formula = TRM.Guide and TRM.Guide.Formula
        local share = formula and formula.targetPctPerMin or 0.25
        local goal = TRM:SpiritForCombatPct(maxHP, share, hp5)
        if type(goal) == "number" then
            local label = string.format(L2("Goal: %d%% of max health a minute", "Meta: %d%% da vida máxima por minuto"),
                math.floor(share * 100 + 0.5))
            local short = goal - spirit
            if short > 0 then
                tip:AddDoubleLine(label, string.format(L2("%.0f Spirit, %.0f to go", "%.0f de Espírito, faltam %.0f"), goal, short),
                    0.8, 0.8, 0.8, 1, 0.8, 0.3)
            else
                tip:AddDoubleLine(label, string.format(L2("%.0f Spirit, done", "%.0f de Espírito, atingida"), goal),
                    0.8, 0.8, 0.8, 0.3, 1, 0.3)
            end
        end
    end
    tip:AddDoubleLine(L2("Every 10 more Spirit", "A cada 10 de Espírito a mais"),
        string.format(L2("+%.2f hp/s in a fight, +%.2f resting", "+%.2f hp/s em luta, +%.2f descansando"),
            10 * N(m.hpsPerSpiritCombat), 10 * N(m.hpsPerSpiritOOC)),
        0.6, 0.6, 0.6, 0.6, 0.6, 0.6)
    tip:Show()      -- re-show so the tooltip grows to fit
end

-- After the game's own OnEnter: still the Spirit stat (frames get reused for
-- other stats) and our tooltip? Then add the lines.
local function OnStatHover(frame)
    local word = _G.SPELL_STAT5_NAME
    local text = StatLabel(frame)
    if text and type(word) == "string" and not Mentions(text, word) then return end
    if GameTooltip:IsOwned(frame) then
        TRM:Safe("Spirit tooltip", AddRegenLines, GameTooltip)
    end
end

local function HookStat(frame)
    if statHooked[frame] or not frame.HookScript then return end
    statHooked[frame] = true
    frame:HookScript("OnEnter", OnStatHover)
end

-- Stat frame names used by the clients this add-on runs on; stat 5 is Spirit.
local STAT_FRAME_SETS = { "CharacterStatFrame", "PlayerStatFrameLeft", "CharacterAttributesFrameStat" }

local function FindSpiritFrames()
    local five = _G.CharacterStatFrame5
    if five then HookStat(five) end
    local word = _G.SPELL_STAT5_NAME
    if type(word) ~= "string" then return end
    for _, prefix in ipairs(STAT_FRAME_SETS) do
        for i = 1, 6 do
            local f = _G[prefix .. i]
            if f and not statHooked[f] then
                local text = StatLabel(f)
                if text and Mentions(text, word) then HookStat(f) end
            end
        end
    end
end

-------------------------------------------------------------------------------
-- 2. Side tabs
-------------------------------------------------------------------------------
local companionTab, watchTab
local lastWideSearch = 0        -- GetTime() of the last walk over every frame

-- Frame edges, or nil when unknown (hidden, unanchored or forbidden frames).
local function ReadEdges(f)
    return f:GetLeft(), f:GetRight(), f:GetTop(), f:GetBottom()
end
local function EdgesOf(f)
    local ok, l, r, t, b = pcall(ReadEdges, f)
    if ok and type(l) == "number" and type(r) == "number" and type(t) == "number" and type(b) == "number" then
        return l, r, t, b
    end
end

local function IsOurs(f)
    return f == companionTab or f == watchTab
end

-- true when any of f's anchors is one of our tabs (a frame riding on our tab
-- must not become the stack we dock under)
local function RidesOnOurs(f)
    local ok, count = pcall(f.GetNumPoints, f)
    if not ok or type(count) ~= "number" then return false end
    for i = 1, count do
        local okP, _, rel = pcall(f.GetPoint, f, i)
        if okP and rel and IsOurs(rel) then return true end
    end
    return false
end

-- Is f shaped and placed like one of the round tabs beside window edges W?
-- Returns a record { frame, left, top, bottom, height } or nil.
local function AsSideTab(f, W)
    if IsOurs(f) then return nil end
    local okV, visible = pcall(f.IsVisible, f)
    if not (okV and visible) then return nil end
    local l, r, t, b = EdgesOf(f)
    if not l then return nil end
    local w, h = r - l, t - b
    if l < W.mid or l > W.right + 340 then return nil end
    if w < 24 or w > 70 or h < 24 or h > 70 then return nil end
    local ratio = w / h
    if ratio < 0.6 or ratio > 1.6 then return nil end
    if t > W.top + 4 or b < W.bottom - 40 then return nil end
    if RidesOnOurs(f) then return nil end
    return { frame = f, left = l, top = t, bottom = b, height = h }
end

local function ChildList(f) return { f:GetChildren() } end

local function WalkChildren(f, W, out, depth)
    if depth > 3 then return end
    local ok, kids = pcall(ChildList, f)
    if not ok then return end
    for _, kid in ipairs(kids) do
        local rec = AsSideTab(kid, W)
        if rec then out[#out + 1] = rec end
        WalkChildren(kid, W, out, depth + 1)
    end
end

local function WalkEverything(W, out)
    local f = EnumerateFrames()
    while f do
        local rec = AsSideTab(f, W)
        if rec then out[#out + 1] = rec end
        f = EnumerateFrames(f)
    end
end

local function ByLeft(a, b) return a.left < b.left end
local function ByTop(a, b) return a.top > b.top end

-- From the candidates: bunch those whose left edges are within 3 px, keep
-- bunches of 2+ that start at or right of (window right - 12), and return the
-- leftmost one, sorted top to bottom (or nil).
local function PickColumn(found, W)
    table.sort(found, ByLeft)
    local i = 1
    while i <= #found do
        local bunch, x0 = { found[i] }, found[i].left
        local j = i + 1
        while j <= #found and found[j].left - x0 <= 3 do
            bunch[#bunch + 1] = found[j]
            j = j + 1
        end
        if #bunch >= 2 and x0 >= W.right - 12 then
            table.sort(bunch, ByTop)
            return bunch
        end
        i = j
    end
    return nil
end

-- Down the column from its top tab while each next tab follows closely; the
-- last tab reached is the one to dock under (a tab after a big gap is not
-- part of the stack).
local function StackFoot(column)
    local foot = column[1]
    for k = 2, #column do
        local nextTab = column[k]
        if foot.bottom - nextTab.top <= foot.height + 6 then
            foot = nextTab
        else
            break
        end
    end
    return foot
end

-- Search for the side column. Returns the frame to dock under (or nil), and
-- for the diagnostics the candidates, the column and the window's edges.
local function SearchColumn(win)
    local l, r, t, b = EdgesOf(win)
    if not l then return nil end
    local W = { left = l, right = r, top = t, bottom = b, mid = (l + r) / 2 }
    local found = {}
    WalkChildren(win, W, found, 1)
    local column = PickColumn(found, W)
    if not column and EnumerateFrames and GetTime() - lastWideSearch > 10 then
        lastWideSearch = GetTime()
        found = {}
        WalkEverything(W, found)
        column = PickColumn(found, W)
    end
    local foot = column and StackFoot(column)
    return foot and foot.frame, found, column, W
end

-- Hang tab under `under` (2 px gap), in its parent, strata and one level up.
-- Re-anchors only when the frame to hang under changed.
local function HangUnder(tab, under)
    if tab.hungUnder ~= under then
        local parent = under:GetParent()
        if parent and tab:GetParent() ~= parent then tab:SetParent(parent) end
        tab:SetFrameStrata(under:GetFrameStrata())
        tab:SetFrameLevel(under:GetFrameLevel() + 1)
        tab:ClearAllPoints()
        tab:SetPoint("TOPLEFT", under, "BOTTOMLEFT", 0, -2)
        tab.hungUnder = under
    end
    tab:Show()
end

local function RateLines(tip)
    if not TRM.ready then return end
    local ok, now = pcall(TRM.Current, TRM)
    if not (ok and type(now) == "table") then return end
    tip:AddLine(" ")
    tip:AddDoubleLine(L2("Fight regen", "Regen em luta"), string.format("%.1f hp/s", N(now.combatHPS)),
        SOFT_RED[1], SOFT_RED[2], SOFT_RED[3], 1, 1, 1)
    tip:AddDoubleLine(L2("Rest regen", "Regen em descanso"), string.format("%.1f hp/s", N(now.oocHPS)),
        MINT[1], MINT[2], MINT[3], 1, 1, 1)
end

-- After the template's own OnEnter: own the tooltip if it did not, then our lines.
local function TabHover(tab)
    local tip = GameTooltip
    if not tip:IsOwned(tab) then
        tip:SetOwner(tab, "ANCHOR_RIGHT")
        tip:AddLine(tab.tooltipText or "", 1, 0.82, 0)
    end
    if tab == companionTab then
        tip:AddLine(L2("Click: open the Companion", "Clique: abrir o Companion"), 0.8, 0.8, 0.8)
        RateLines(tip)
    else
        tip:AddLine(L2("Click: open Spirit Watch (auction house)", "Clique: abrir o Spirit Watch (casa de leilões)"), 0.8, 0.8, 0.8)
    end
    tip:Show()
end

local function TabAction(tab)
    if tab.SetChecked then tab:SetChecked(false) end     -- never stays "selected"
    if tab == companionTab then
        TRM:OpenBook(nil, true)
    else
        local sw = _G.SpiritWatch
        if sw and sw.UI and sw.UI.Toggle then
            TRM:Safe("Spirit Watch tab", sw.UI.Toggle, sw.UI)
        end
    end
end

local function OnTabMouseUp(tab, mouse, upInside)
    if mouse == "LeftButton" and upInside then TabAction(tab) end
end

-- One side tab from the game's template; nil when this client lacks it.
local function NewSideTab(win, name, icon, title)
    local ok, tab = pcall(CreateFrame, "Button", name, win, "LargeSideTabButtonTemplate")
    if not (ok and tab) then return nil end
    if tab.SetFillToInterior then pcall(tab.SetFillToInterior, tab, true) end
    if tab.Icon then tab.Icon:SetTexture(icon) end
    tab.tooltipText = title
    tab:EnableMouse(true)
    if tab.SetChecked then tab:SetChecked(false) end
    if tab.SetCustomOnMouseUpHandler then
        tab:SetCustomOnMouseUpHandler(OnTabMouseUp)
    else
        tab:SetScript("OnClick", TabAction)
    end
    tab:HookScript("OnEnter", TabHover)
    tab:HookScript("OnLeave", function() GameTooltip:Hide() end)
    tab:Hide()
    return tab
end

local function SpiritWatchReady()
    local sw = _G.SpiritWatch
    return sw and sw.UI and sw.UI.Toggle and true or false
end

-- Make, place or hide the tabs. Self-less on purpose (Options calls it through
-- TRM:Safe without a self). Nothing at all in combat.
function TRM.PlaceCharacterTab()
    local win = _G.CharacterFrame
    if not win or InCombatLockdown() then return end
    if TRM.db and TRM.db.charTab == false then
        if companionTab then companionTab:Hide() end
        if watchTab then watchTab:Hide() end
        return
    end
    if not companionTab then
        companionTab = NewSideTab(win, "TrollRegenCompanionCharTab",
            "Interface\\AddOns\\TrollRegenCompanion\\Art\\Logo", "Troll Warrior Companion")
        if not companionTab then return end
    end
    if not watchTab and SpiritWatchReady() then
        watchTab = NewSideTab(win, "TrollRegenCompanionSpiritWatchTab",
            "Interface\\AddOns\\SpiritWatch\\Art\\Icon", "Spirit Watch")
    end

    local under = SearchColumn(win)
    if under then
        HangUnder(companionTab, under)
    else
        local held = companionTab.hungUnder
        if not (held and held:IsVisible()) then companionTab:Hide() end
    end
    if watchTab then
        if companionTab:IsShown() then HangUnder(watchTab, companionTab) else watchTab:Hide() end
    end
end

-------------------------------------------------------------------------------
-- Start-up and /trm tabcheck
-------------------------------------------------------------------------------
local poller

local function Poll()
    local win = _G.CharacterFrame
    if win and win:IsShown() then
        FindSpiritFrames()
        TRM:Safe("character tab", TRM.PlaceCharacterTab)
    end
end

function TRM:InitCharacterPanel()
    FindSpiritFrames()
    if not poller and C_Timer and C_Timer.NewTicker then
        poller = C_Timer.NewTicker(2, Poll)
    end
end

local function NameOf(f)
    local ok, n = pcall(f.GetName, f)
    return (ok and n) or "?"
end

local function TabReport(tab)
    local l, _, t = EdgesOf(tab)
    local under = tab.hungUnder
    print(string.format("  %s: visible %s, %dx%d, alpha %.2f, %s/%d, x %d top %d, parent %s, under %s (%s/%d)",
        NameOf(tab), tostring(tab:IsVisible()), tab:GetWidth() or 0, tab:GetHeight() or 0,
        tab:GetEffectiveAlpha() or 0, tab:GetFrameStrata() or "?", tab:GetFrameLevel() or 0,
        l or -1, t or -1, tab:GetParent() and NameOf(tab:GetParent()) or "-",
        under and NameOf(under) or "-", under and under:GetFrameStrata() or "-", under and under:GetFrameLevel() or 0))
    print("  icon: " .. tostring(tab.Icon and tab.Icon:GetTexture() or "-"))
end

-- Developer diagnostics for the side tab (English only).
function TRM:CharTabCheck()
    local win = _G.CharacterFrame
    if not (win and win:IsShown()) then
        self:Print(L2("open the character window (C) first", "abra a janela do personagem (C) primeiro"))
        return
    end
    lastWideSearch = 0
    local _, found, column, W = SearchColumn(win)
    found = found or {}
    local colText = column and string.format("%d tabs at x %d", #column, column[1].left) or "none"
    self:Print(string.format("tabcheck: window %d-%d, %d candidates, column: %s",
        W and W.left or 0, W and W.right or 0, #found, colText))
    for _, rec in ipairs(column or found) do
        print(string.format("  %s  x %d  top %d", NameOf(rec.frame), rec.left, rec.top))
    end
    local state = not companionTab and "not made" or (companionTab:IsShown() and "shown" or "hidden")
    self:Print(string.format("tab: %s, option %s", state, tostring(TRM.db and TRM.db.charTab)))
    if companionTab then TabReport(companionTab) end
    if watchTab then TabReport(watchTab) end
end
