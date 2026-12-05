-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

-- Master minimap button (TRM.MMB). One round button on the minimap; left-click opens a grid
-- that holds the other add-ons' minimap buttons. Own concept, own code.
-- Settings: TRM.db.mmb. Buttons are only taken over / released out of combat.

local MMB = {}
TRM.MMB = MMB

local DEFAULTS = {
    enabled = true,
    perRow = 5,
    dir = "DL",            -- DL down-left, DR down-right, UL up-left, UR up-right
    scale = 1,
    autoClose = true,
    includeTWC = true,
    free = false,          -- false: on the minimap edge; true: anywhere on the screen
    angle = 245,
    fx = 0, fy = 0,        -- free position (UIParent coordinates, from the bottom left)
}
local DIRS = { "DL", "DR", "UL", "UR" }
local PAD, CELL = 8, 36
local ICON = "Interface\\AddOns\\TrollRegenCompanion\\Art\\MinimapIcon"
local TWC_NAME = "TrollRegenCompanionMinimapButton"

local master, grid, emptyText
local states = {}          -- name -> { frame, taken, parent, points, scale, strata, level, drag, hooked, guard, cell }
local pending = false      -- something waits for the end of combat
local suspended = false    -- /trc mmb release: nothing is taken until /trc mmb rescan or reload
local listRefreshers = {}

-------------------------------------------------------------------------------
-- Settings
-------------------------------------------------------------------------------
local function Cfg()
    if not TRM.db then return nil end
    local c = TRM.db.mmb
    if type(c) ~= "table" then c = {}; TRM.db.mmb = c end
    return c
end

local function FillDefaults()
    local c = Cfg()
    if not c then return end
    for k, v in pairs(DEFAULTS) do
        if c[k] == nil then c[k] = v end
    end
    if type(c.blacklist) ~= "table" then c.blacklist = {} end
end

function MMB.Get(key)
    local c = Cfg()
    local v = c and c[key]
    if v == nil then return DEFAULTS[key] end
    return v
end

local function Num(v, lo, hi, def)
    v = tonumber(v)
    if not v then return def end
    if v < lo then v = lo elseif v > hi then v = hi end
    return v
end

local Layout, Place, UpdateMaster

function MMB.Set(key, v)
    local c = Cfg()
    if not c or DEFAULTS[key] == nil then return end
    if key == "perRow" then
        v = math.floor(Num(v, 1, 12, 5) + 0.5)
    elseif key == "scale" then
        v = math.floor(Num(v, 0.5, 1.6, 1) * 10 + 0.5) / 10
    elseif key == "dir" then
        local ok = false
        for _, d in ipairs(DIRS) do
            if d == v then ok = true end
        end
        if not ok then v = "DL" end
    elseif type(DEFAULTS[key]) == "boolean" then
        v = v and true or false
    end
    c[key] = v
    if key == "enabled" then
        if v then
            suspended = false
            MMB.Rescan()
        else
            MMB.Release(true)
        end
    elseif key == "includeTWC" then
        if v then MMB.Rescan() else MMB.ReleaseOne(TWC_NAME) end
    elseif key == "free" then
        if v and master then
            -- start the free position where the button is now
            local x, y = master:GetCenter()
            local s = UIParent:GetEffectiveScale()
            local ms = master:GetEffectiveScale()
            if x and y then c.fx, c.fy = x * ms / s, y * ms / s end
        end
    end
    if master then Place() end
    if key == "perRow" or key == "scale" or key == "dir" then
        for _, st in pairs(states) do
            if st.taken and st.frame and not InCombatLockdown() then
                pcall(st.frame.SetScale, st.frame, MMB.Get("scale"))
            end
        end
        Layout()
    end
    UpdateMaster()
end

function MMB.Blacklisted(name)
    local c = Cfg()
    return c and c.blacklist and c.blacklist[name] and true or false
end

function MMB.SetBlacklisted(name, on)
    local c = Cfg()
    if not c or not name then return end
    c.blacklist[name] = on and true or nil
    if on then MMB.ReleaseOne(name) else MMB.Rescan() end
    for _, fn in ipairs(listRefreshers) do fn() end
end

-------------------------------------------------------------------------------
-- Which frames count as add-on minimap buttons
-------------------------------------------------------------------------------
local BLIZZARD = {
    MiniMapTracking = true, MiniMapTrackingButton = true, MinimapZoomIn = true, MinimapZoomOut = true,
    GameTimeFrame = true, TimeManagerClockButton = true, MiniMapMailFrame = true, MiniMapMailIcon = true,
    MiniMapBattlefieldFrame = true, MiniMapWorldMapButton = true, MiniMapVoiceChatFrame = true,
    MiniMapLFGFrame = true, MiniMapLFGFrameIcon = true, MiniMapInstanceDifficulty = true, MiniMapPing = true,
    MinimapBackdrop = true, MinimapCluster = true, MinimapZoneTextButton = true, MinimapToggleButton = true,
    MinimapBorder = true, MinimapBorderTop = true, MinimapNorthTag = true, MinimapCompassTexture = true,
    MiniMapRecordingButton = true, MinimapPing = true, MinimapPOIFrame = true,
    QueueStatusMinimapButton = true, QueueStatusButton = true, GarrisonLandingPageMinimapButton = true,
    ExpansionLandingPageMinimapButton = true, AddonCompartmentFrame = true, MiniMapChallengeMode = true,
    MiniMapMailBorder = true, MinimapShapeTexture = true, GuildInstanceDifficulty = true,
    MiniMapLFGEye = true, LFGMinimapFrame = true, LFDSearchStatus = true, MiniMapTrackingFrame = true,
}
local PIN_PREFIX = { "HandyNotes", "TomTom", "HereBeDragons", "Questie", "GatherMate", "Pin", "pin" }
local LOOKS_LIKE = { "minimap", "libdbicon", "minibutton", "mmbutton", "mapbutton", "mapicon", "launcher" }

-- (2.6.1) another minimap-button collector holds the buttons (it locks their
-- position and parent), so this one finds nothing it can move: say which
local OTHER_COLLECTORS = { "MinimapButtonButton", "MinimapButtonFrame", "MBB", "SexyMap", "Bazooka" }
local function OtherCollector()
    local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    if not loaded then return nil end
    for _, n in ipairs(OTHER_COLLECTORS) do
        local ok, on = pcall(loaded, n)
        if ok and on then return n end
    end
    return nil
end
MMB.OtherCollector = OtherCollector

local function IsPin(name)
    for _, p in ipairs(PIN_PREFIX) do
        if name:sub(1, #p) == p then return true end
    end
    return false
end

-- returns the frame's name when it may be collected, else nil
local function Eligible(f, fromLib)
    if type(f) ~= "table" or not f.GetName then return nil end
    local okN, name = pcall(f.GetName, f)
    if not okN or type(name) ~= "string" or name == "" then return nil end
    if f == master or f == grid then return nil end
    if name == TWC_NAME then
        if not MMB.Get("includeTWC") then return nil end
    else
        if BLIZZARD[name] or IsPin(name) then return nil end
        local okS, secure = pcall(issecurevariable, name)
        if okS and secure then return nil end      -- a global that Blizzard code created
    end
    if MMB.Blacklisted(name) then return nil end
    local okP, prot = pcall(f.IsProtected, f)
    if okP and prot then return nil end
    if f.IsForbidden then
        local okF, forb = pcall(f.IsForbidden, f)
        if okF and forb then return nil end
    end
    local okT, objType = pcall(f.GetObjectType, f)
    if not okT or (objType ~= "Button" and objType ~= "Frame" and objType ~= "CheckButton") then return nil end
    local okW, w = pcall(f.GetWidth, f)
    local okH, h = pcall(f.GetHeight, f)
    if not (okW and okH and w and h) or w < 12 or h < 12 or w > 70 or h > 70 then return nil end
    if name == TWC_NAME or fromLib then return name end
    local low = name:lower()
    for _, key in ipairs(LOOKS_LIKE) do
        if low:find(key, 1, true) then return name end
    end
    return nil
end

local function Candidates()
    local found = {}
    local function Add(f, fromLib)
        local name = Eligible(f, fromLib)
        if name and not found[name] then found[name] = f end
    end
    local lib = _G.LibStub and _G.LibStub("LibDBIcon-1.0", true)
    if lib and lib.GetButtonList then
        local okL, list = pcall(lib.GetButtonList, lib)
        if okL and type(list) == "table" then
            for _, n in ipairs(list) do
                local okB, b = pcall(lib.GetMinimapButton, lib, n)
                if okB and b then Add(b, true) end
            end
        end
    end
    for _, parent in ipairs({ Minimap, _G.MinimapBackdrop }) do
        if parent and parent.GetChildren then
            local okC, kids = pcall(function() return { parent:GetChildren() } end)
            if okC and kids then
                for _, k in ipairs(kids) do Add(k, false) end
            end
        end
    end
    local twc = _G[TWC_NAME]
    if twc then Add(twc, false) end
    -- already collected ones live in the grid now: keep them
    for name, st in pairs(states) do
        if st.taken and st.frame and not found[name] and Eligible(st.frame, true) then found[name] = st.frame end
    end
    return found
end

-------------------------------------------------------------------------------
-- Taking over and releasing
-------------------------------------------------------------------------------
local function Reapply(st)
    if not (st.taken and st.cell and st.frame) or st.guard then return end
    if InCombatLockdown() then pending = true; return end
    st.guard = true
    pcall(function()
        st.frame:ClearAllPoints()
        st.frame:SetPoint("CENTER", grid, st.cell[1], st.cell[2], st.cell[3])
    end)
    st.guard = false
end

local function HookButton(st)
    if st.hooked then return end
    st.hooked = true
    -- only watch: when the owner moves or re-parents a collected button, put it back
    pcall(hooksecurefunc, st.frame, "SetPoint", function()
        if st.taken and not st.guard then Reapply(st) end
    end)
    pcall(hooksecurefunc, st.frame, "SetParent", function(self, p)
        if not st.taken or st.guard then return end
        if p ~= grid then
            if InCombatLockdown() then pending = true; return end
            st.guard = true
            pcall(self.SetParent, self, grid)
            st.guard = false
            Reapply(st)
        end
    end)
end

local EnsureGrid

local function Take(name, f)
    if InCombatLockdown() or not EnsureGrid() then return end
    local st = states[name]
    if not st then st = {}; states[name] = st end
    st.frame = f
    if st.taken then return end
    local ok = pcall(function()
        st.parent = f:GetParent()
        st.points = {}
        for i = 1, f:GetNumPoints() do
            local p, rel, rp, x, y = f:GetPoint(i)
            st.points[i] = { p, rel, rp, x, y }
        end
        st.scale, st.strata, st.level = f:GetScale(), f:GetFrameStrata(), f:GetFrameLevel()
        st.hasDrag = f.HasScript and f:HasScript("OnDragStart")
        st.drag = st.hasDrag and f:GetScript("OnDragStart") or nil
    end)
    if not ok then return end
    st.taken = true
    st.cell = nil
    HookButton(st)
    st.guard = true
    pcall(function()
        f:SetParent(grid)
        f:SetFrameStrata("DIALOG")
        f:SetFrameLevel(grid:GetFrameLevel() + 5)
        f:SetScale(MMB.Get("scale"))
        if st.hasDrag then f:SetScript("OnDragStart", nil) end    -- no moving it while it sits in the grid
    end)
    st.guard = false
end

local function Release(name)
    local st = states[name]
    if not (st and st.taken and st.frame) then return end
    if InCombatLockdown() then pending = true; st.wantRelease = true; return end
    st.taken = false
    st.wantRelease = nil
    st.cell = nil
    local f = st.frame
    st.guard = true
    pcall(function()
        if st.parent then f:SetParent(st.parent) end
        f:ClearAllPoints()
        for _, pt in ipairs(st.points or {}) do
            f:SetPoint(pt[1], pt[2], pt[3], pt[4], pt[5])
        end
        if st.scale then f:SetScale(st.scale) end
        if st.strata then f:SetFrameStrata(st.strata) end
        if st.level then f:SetFrameLevel(st.level) end
        if st.hasDrag then f:SetScript("OnDragStart", st.drag) end
    end)
    st.guard = false
end

function MMB.ReleaseOne(name)
    Release(name)
    Layout()
    UpdateMaster()
end

local function Count()
    local n = 0
    for _, st in pairs(states) do
        if st.taken then n = n + 1 end
    end
    return n
end

-- puts every button back. quiet: no chat line and no pause. Otherwise nothing is
-- taken again until /trc mmb rescan (or a reload).
function MMB.Release(quiet)
    local n = Count()
    for name, st in pairs(states) do
        if st.taken then Release(name) end
    end
    if not quiet then suspended = true end
    if grid then grid:Hide() end
    UpdateMaster()
    if not quiet and TRM.Print then
        if InCombatLockdown() then
            TRM:Print(L2("In combat: the buttons go back when it ends.", "Em combate: os botões voltam quando acabar."))
        else
            TRM:Print(L2(n .. " minimap button(s) put back. /trc mmb rescan collects them again.",
                n .. " botão(ões) do minimapa devolvido(s). /trc mmb rescan coleta de novo."))
        end
    end
end

-------------------------------------------------------------------------------
-- The grid
-------------------------------------------------------------------------------
local function Ordered()
    local list = {}
    for name, st in pairs(states) do
        if st.taken and st.frame and st.frame:IsShown() then list[#list + 1] = name end
    end
    table.sort(list, function(a, b) return a:lower() < b:lower() end)
    return list
end

Layout = function()
    if not grid then return end
    if InCombatLockdown() then pending = true; return end
    local list = Ordered()
    local n = #list
    local s = MMB.Get("scale")
    local per = MMB.Get("perRow")
    local dir = MMB.Get("dir")
    local cell = CELL * s
    local cols = math.max(1, math.min(per, n))
    local rows = math.max(1, math.ceil(n / per))
    local w = cols * cell + PAD * 2
    local h = rows * cell + PAD * 2
    if n == 0 then
        local other = OtherCollector()
        emptyText:SetText(other and string.format(L2("%s is holding the minimap buttons.\nDisable it, then /reload.", "%s está segurando os botões do minimapa.\nDesligue-o e dê /reload."), other)
            or L2("No add-on buttons found", "Nenhum botão de addon encontrado"))
        w, h = math.max(220, emptyText:GetStringWidth() + 32), 64
    end
    grid:SetSize(w, h)
    local down = dir:sub(1, 1) == "D"
    local right = dir:sub(2, 2) == "R"
    local corner = (down and "TOP" or "BOTTOM") .. (right and "LEFT" or "RIGHT")
    local mcorner = (down and "BOTTOM" or "TOP") .. (right and "LEFT" or "RIGHT")
    grid:ClearAllPoints()
    grid:SetPoint(corner, master, mcorner, 0, down and -4 or 4)
    emptyText:SetShown(n == 0)
    for i, name in ipairs(list) do
        local st = states[name]
        local c, r = (i - 1) % per, math.floor((i - 1) / per)
        local dx = (PAD + (c + 0.5) * cell) / s
        local dy = (PAD + (r + 0.5) * cell) / s
        st.cell = { corner, right and dx or -dx, down and -dy or dy }
        Reapply(st)
    end
end

EnsureGrid = function()
    if grid then return true end
    if not (TRM.Skin and TRM.Skin.Panel) or not master then return false end
    grid = TRM.Skin.Panel("TRMMinimapButtonsGrid", UIParent, 190, 40, 0.97)
    grid:SetFrameStrata("DIALOG")
    grid:SetClampedToScreen(true)
    grid:EnableMouse(true)
    grid:Hide()
    -- (2.6.1) on its own top layer, so the panel's art never covers it
    local top = CreateFrame("Frame", nil, grid)
    top:SetAllPoints()
    top:SetFrameLevel(grid:GetFrameLevel() + 10)
    emptyText = top:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    emptyText:SetJustifyH("CENTER")
    emptyText:SetPoint("CENTER")
    emptyText:SetText(L2("No add-on buttons found", "Nenhum botão de addon encontrado"))
    grid:SetScript("OnShow", function(self) self.idle = 0 end)
    grid:SetScript("OnUpdate", function(self, el)
        if MouseIsOver(self) or (master and MouseIsOver(master)) then
            self.idle = 0
        elseif MMB.Get("autoClose") then
            self.idle = (self.idle or 0) + el
            if self.idle > 0.4 then self:Hide() end
        elseif IsMouseButtonDown("LeftButton") or IsMouseButtonDown("RightButton") then
            self:Hide()
        end
    end)
    tinsert(UISpecialFrames, "TRMMinimapButtonsGrid")
    return true
end

function MMB.Toggle()
    if not MMB.Get("enabled") then
        TRM:Print(L2("The minimap button collector is off (Options > Minimap buttons).", "O coletor de botões do minimapa está desligado (Opções > Botões do minimapa)."))
        return
    end
    if not EnsureGrid() then return end
    if grid:IsShown() then
        grid:Hide()
    else
        MMB.Rescan()
        Layout()
        grid:Show()
    end
end

-------------------------------------------------------------------------------
-- The master button
-------------------------------------------------------------------------------
local function Radius()
    local w = Minimap and Minimap:GetWidth() or 140
    return w / 2 + 10
end

Place = function()
    if not master then return end
    master:ClearAllPoints()
    if MMB.Get("free") then
        master:SetPoint("CENTER", UIParent, "BOTTOMLEFT", MMB.Get("fx"), MMB.Get("fy"))
    else
        local a = math.rad(MMB.Get("angle"))
        local r = Radius()
        master:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
    end
end

local function DragUpdate()
    local c = Cfg()
    if not c then return end
    local px, py = GetCursorPosition()
    if c.free then
        local s = UIParent:GetEffectiveScale()
        c.fx, c.fy = px / s, py / s
    else
        local mx, my = Minimap:GetCenter()
        local s = Minimap:GetEffectiveScale()
        c.angle = math.deg(math.atan2(py / s - my, px / s - mx)) % 360
    end
    Place()
end

local function Tooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("Troll Warrior Companion")
    GameTooltip:AddDoubleLine(L2("Minimap buttons", "Botões do minimapa"), tostring(Count()), 1, 0.82, 0, 1, 1, 1)
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L2("|cffffd100Left-click:|r show or hide the collected buttons", "|cffffd100Clique esquerdo:|r mostra ou esconde os botões coletados"), 1, 1, 1)
    GameTooltip:AddLine(L2("|cffffd100Right-click:|r open the Minimap buttons options", "|cffffd100Clique direito:|r abre as opções dos Botões do minimapa"), 1, 1, 1)
    GameTooltip:AddLine(L2("|cffffd100Drag:|r move this button", "|cffffd100Arrastar:|r move este botão"), 1, 1, 1)
    GameTooltip:Show()
end

local function OpenSettings()
    if TRM.OpenOptions then
        if not pcall(TRM.OpenOptions, TRM, "mmbuttons") then pcall(TRM.OpenOptions, TRM) end
    end
end

local function BuildMaster()
    if master or not Minimap then return end
    master = CreateFrame("Button", "TRMMinimapCollectorButton", UIParent)
    master:SetSize(31, 31)
    master:SetFrameStrata("MEDIUM")
    master:SetFrameLevel(9)
    master:SetClampedToScreen(true)
    master:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local bg = master:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetSize(20, 20)
    bg:SetPoint("TOPLEFT", 7, -5)
    local icon = master:CreateTexture(nil, "ARTWORK")
    icon:SetTexture("Interface\\Icons\\INV_Misc_Bag_10")
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon:SetSize(20, 20)
    icon:SetPoint("TOPLEFT", 6, -5)
    local badge = master:CreateTexture(nil, "OVERLAY")
    badge:SetTexture(ICON)
    badge:SetSize(12, 12)
    badge:SetPoint("BOTTOMRIGHT", -4, 5)
    local border = master:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")
    master:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    master:RegisterForDrag("LeftButton")
    master:SetScript("OnClick", function(_, mouse)
        if mouse == "RightButton" then OpenSettings() else MMB.Toggle() end
    end)
    master:SetScript("OnDragStart", function(self)
        if grid then grid:Hide() end
        self:SetScript("OnUpdate", DragUpdate)
    end)
    master:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    master:SetScript("OnEnter", Tooltip)
    master:SetScript("OnLeave", GameTooltip_Hide)
    Place()
end

UpdateMaster = function()
    if master then master:SetShown(MMB.Get("enabled") and true or false) end
    if grid and not MMB.Get("enabled") then grid:Hide() end
end

-------------------------------------------------------------------------------
-- Collecting
-------------------------------------------------------------------------------
function MMB.Rescan()
    if not TRM.db then return end
    FillDefaults()
    if not master then BuildMaster() end
    UpdateMaster()
    if not MMB.Get("enabled") or suspended then return end
    if InCombatLockdown() then pending = true; return end
    if not EnsureGrid() then return end
    -- (2.6.1) say once per session when another collector owns the buttons
    local other = OtherCollector()
    if other and not MMB.warnedOther and TRM.Print then
        MMB.warnedOther = true
        TRM:Print(string.format(L2("%s is also collecting minimap buttons, so this collector can't take them. Disable %s (or this one in Options > Minimap buttons).",
            "%s também está juntando os botões do minimapa, então este coletor não consegue pegá-los. Desligue o %s (ou este em Opções > Botões do minimapa)."), other, other))
    end
    local found = Candidates()
    for name, f in pairs(found) do
        local st = states[name]
        if not st then
            states[name] = { frame = f }
            st = states[name]
        else
            st.frame = f
        end
        if st.taken or f:IsShown() then Take(name, f) end
    end
    -- buttons that are no longer eligible (blacklisted, setting off) go back
    for name, st in pairs(states) do
        if st.taken and not found[name] then Release(name) end
    end
    Layout()
    UpdateMaster()
    for _, fn in ipairs(listRefreshers) do fn() end
end

local function UserRescan()
    suspended = false
    MMB.Rescan()
end

local function Known()
    local names, seen = {}, {}
    for name in pairs(states) do names[#names + 1] = name; seen[name] = true end
    local c = Cfg()
    if c and c.blacklist then
        for name in pairs(c.blacklist) do
            if not seen[name] then names[#names + 1] = name end
        end
    end
    table.sort(names, function(a, b) return a:lower() < b:lower() end)
    return names
end

-------------------------------------------------------------------------------
-- Events and the slash command
-------------------------------------------------------------------------------
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")

local libHooked = false
local cbOwner = {}
local function HookLib()
    if libHooked then return end
    local lib = _G.LibStub and _G.LibStub("LibDBIcon-1.0", true)
    if lib and lib.RegisterCallback then
        local ok = pcall(lib.RegisterCallback, cbOwner, "LibDBIcon_IconCreated", function()
            C_Timer.After(0.2, function() MMB.Rescan() end)
        end)
        libHooked = ok
    end
end

local wrapped = false
local function WrapSlash()
    if wrapped then return end
    local old = SlashCmdList["TROLLREGENCOMPANION"]
    if type(old) ~= "function" then return end
    wrapped = true
    SlashCmdList["TROLLREGENCOMPANION"] = function(msg)
        local m = strtrim(string.lower(msg or ""))
        local cmd, rest = m:match("^(%S*)%s*(.-)$")
        if cmd ~= "mmb" then return old(msg) end
        if not TRM.db then return end
        FillDefaults()
        if rest == "release" then
            MMB.Release()
        elseif rest == "rescan" then
            UserRescan()
            TRM:Print(L2(Count() .. " minimap button(s) collected.", Count() .. " botão(ões) do minimapa coletado(s)."))
        elseif rest == "list" then
            local names = {}
            for name, st in pairs(states) do
                if st.taken then names[#names + 1] = name end
            end
            table.sort(names)
            TRM:Print(#names > 0 and table.concat(names, ", ") or L2("no buttons collected.", "nenhum botão coletado."))
        else
            if not master then MMB.Rescan() end
            MMB.Toggle()
        end
    end
end

ev:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        FillDefaults()
        WrapSlash()
        HookLib()
        if not master then BuildMaster() end
        UpdateMaster()
        C_Timer.After(0, function() MMB.Rescan() end)
        C_Timer.After(1.5, function() HookLib(); MMB.Rescan() end)
    elseif event == "PLAYER_ENTERING_WORLD" then
        C_Timer.After(2, function() HookLib(); MMB.Rescan() end)
    elseif event == "PLAYER_REGEN_ENABLED" then
        if pending then
            pending = false
            for name, st in pairs(states) do
                if st.wantRelease then Release(name) end
            end
            MMB.Rescan()
        end
    end
end)
WrapSlash()      -- Core.lua is loaded already; PLAYER_LOGIN tries again if not

-------------------------------------------------------------------------------
-- Options rows: MMB.BuildOptions(parent, y) -> new y, list frame
-- y is the TOPLEFT offset of the first row (0 or negative); a row is 24 px tall.
-------------------------------------------------------------------------------
local function DirName(d)
    if d == "DR" then return L2("Down-right", "Baixo-direita") end
    if d == "UL" then return L2("Up-left", "Cima-esquerda") end
    if d == "UR" then return L2("Up-right", "Cima-direita") end
    return L2("Down-left", "Baixo-esquerda")
end

function MMB.BuildOptions(parent, y)
    y = y or 0
    local Skin = TRM.Skin
    local refreshers = {}
    local function Label(text, x, w)
        local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        fs:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y - 4)
        if w then fs:SetWidth(w) end
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(false)
        fs:SetText(text)
        return fs
    end
    local function Check(text, tip, get, set)
        local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
        cb:SetSize(24, 24)
        cb:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, y)
        Label(text, 28)
        cb:SetScript("OnClick", function(self) set(self:GetChecked() and true or false) end)
        cb:SetScript("OnEnter", function(self)
            if tip then
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(text, 1, 0.82, 0)
                GameTooltip:AddLine(tip, 1, 1, 1, true)
                GameTooltip:Show()
            end
        end)
        cb:SetScript("OnLeave", GameTooltip_Hide)
        refreshers[#refreshers + 1] = function() cb:SetChecked(get() and true or false) end
        y = y - 24
    end
    local function Stepper(text, key, step, fmt)
        Label(text, 28, 220)
        local val = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        val:SetPoint("TOPLEFT", parent, "TOPLEFT", 296, y - 4)
        val:SetWidth(44)
        local function Show() val:SetText(string.format(fmt, MMB.Get(key))) end
        local minus = Skin.Button(parent, "-", 22, 22, function() MMB.Set(key, MMB.Get(key) - step); Show() end)
        minus:SetPoint("TOPLEFT", parent, "TOPLEFT", 266, y - 1)
        local plus = Skin.Button(parent, "+", 22, 22, function() MMB.Set(key, MMB.Get(key) + step); Show() end)
        plus:SetPoint("TOPLEFT", parent, "TOPLEFT", 346, y - 1)
        refreshers[#refreshers + 1] = Show
        y = y - 24
    end

    Check(L2("Collect minimap buttons into one button", "Juntar os botões do minimapa em um só"),
        L2("A master button on the minimap; left-click opens a grid with the other add-ons' minimap buttons.",
            "Um botão mestre no minimapa; o clique esquerdo abre uma grade com os botões dos outros addons."),
        function() return MMB.Get("enabled") end, function(v) MMB.Set("enabled", v) end)
    Check(L2("Include the Troll Warrior Companion button", "Incluir o botão do Troll Warrior Companion"), nil,
        function() return MMB.Get("includeTWC") end, function(v) MMB.Set("includeTWC", v) end)
    Check(L2("Close the grid when the mouse leaves it", "Fechar a grade quando o mouse sai"),
        L2("Off: it closes when you click outside it.", "Desligado: fecha quando você clica fora."),
        function() return MMB.Get("autoClose") end, function(v) MMB.Set("autoClose", v) end)
    Check(L2("Place the master button anywhere (not only on the minimap edge)", "Posicionar o botão mestre em qualquer lugar (não só na borda do minimapa)"), nil,
        function() return MMB.Get("free") end, function(v) MMB.Set("free", v) end)
    Stepper(L2("Buttons per row", "Botões por linha"), "perRow", 1, "%d")
    Stepper(L2("Button scale", "Escala dos botões"), "scale", 0.1, "%.1f")

    Label(L2("Grid grows", "A grade cresce para"), 28, 220)
    local dirBtn = Skin.Button(parent, "", 120, 22, function()
        local cur = 1
        for i, d in ipairs(DIRS) do
            if d == MMB.Get("dir") then cur = i end
        end
        MMB.Set("dir", DIRS[cur % #DIRS + 1])
        for _, fn in ipairs(refreshers) do fn() end
    end)
    dirBtn:SetPoint("TOPLEFT", parent, "TOPLEFT", 266, y - 1)
    refreshers[#refreshers + 1] = function() dirBtn:SetText(DirName(MMB.Get("dir"))) end
    y = y - 28

    local rescan = Skin.Button(parent, L2("Rescan", "Reescanear"), 90, 22, function() UserRescan() end)
    rescan:SetPoint("TOPLEFT", parent, "TOPLEFT", 28, y - 1)
    local release = Skin.Button(parent, L2("Put all back", "Devolver todos"), 110, 22, function() MMB.Release() end)
    release:SetPoint("LEFT", rescan, "RIGHT", 8, 0)
    y = y - 32

    local head = Label(L2("Collected buttons (untick to leave one on the minimap)", "Botões coletados (desmarque para deixar um no minimapa)"), 0)
    head:SetFontObject("GameFontNormal")
    y = y - 26

    local list = CreateFrame("Frame", nil, parent)
    list:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, y)
    list:SetSize(420, 24)
    local rows = {}
    local MAXROWS = 24
    local function RefreshList()
        local names = Known()
        for i = 1, math.min(#names, MAXROWS) do
            local row = rows[i]
            if not row then
                row = CreateFrame("CheckButton", nil, list, "UICheckButtonTemplate")
                row:SetSize(22, 22)
                row:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -(i - 1) * 22)
                row.fs = list:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                row.fs:SetPoint("LEFT", row, "RIGHT", 4, 0)
                row:SetScript("OnClick", function(self)
                    MMB.SetBlacklisted(self.name, not self:GetChecked())
                end)
                rows[i] = row
            end
            row.name = names[i]
            row.fs:SetText((names[i]:gsub("^LibDBIcon10_", "")))
            row:SetChecked(not MMB.Blacklisted(names[i]))
            row:Show()
            row.fs:Show()
        end
        for i = math.min(#names, MAXROWS) + 1, #rows do
            rows[i]:Hide()
            rows[i].fs:Hide()
        end
        if #names == 0 then
            if not list.none then
                list.none = list:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
                list.none:SetPoint("TOPLEFT", 4, -4)
                list.none:SetText(L2("None yet - they appear after the add-ons load.", "Nenhum ainda - aparecem depois que os addons carregam."))
            end
            list.none:Show()
        elseif list.none then
            list.none:Hide()
        end
        list:SetHeight(math.max(24, math.min(#names, MAXROWS) * 22))
    end
    listRefreshers[#listRefreshers + 1] = RefreshList
    local function RefreshAll()
        for _, fn in ipairs(refreshers) do fn() end
        RefreshList()
    end
    parent:HookScript("OnShow", RefreshAll)
    RefreshAll()
    y = y - 10 * 22
    return y, list
end

TRM.loadedFiles = TRM.loadedFiles or {}
TRM.loadedFiles["MinimapButtons.lua"] = true
