-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

-------------------------------------------------------------------------------
-- Trinket menu: TRC's own two-slot trinket bar (concept only, no other
-- add-on is read or copied).
--   bar      two slots (13 top, 14 bottom): icon, cooldown swipe + time,
--            a small badge while a swap waits for the end of combat
--   menu     hover a slot (or Shift + hover, or right-click, per setting):
--            every trinket in your bags + the one in the other slot
--   equip    out of combat: bag item -> cursor -> the slot (the game swaps)
--   combat   a pick is queued and made when combat ends (alive, not casting);
--            right-click the slot cancels it
--   ready    a chat line (+ an optional sound) when a worn trinket is ready
--   rotate   (off by default) swap a used trinket for a ready one from your
--            own list, out of combat only
-- Settings: TRM.db.trinket. Slash: /trc trinket (see Trinkets.Slash).
--
-- Secure and taint rules (Blizzard's secure templates):
--   * Each slot is a named SecureActionButtonTemplate ("TrollRegenTrinketSlot1"
--     / "...2") running "/use 13" / "/use 14" on a left click or its key, so
--     using a trinket works in combat. Its attributes are written once, at
--     login, out of combat (or when combat ends if the UI loaded in combat).
--   * The bar holds protected children, so moving, scaling, re-laying and
--     showing / hiding it happen out of combat only (else after combat).
--     "Hidden" = alpha 0 and no mouse: the named buttons stay shown, so their
--     key bindings keep working (same rule as Markers.lua's key buttons).
--   * Icons, cooldowns, texts and the badge are plain regions: changed any time.
--   * The menu is a plain (insecure) frame at DIALOG strata, placed by screen
--     coordinates (never anchored to the secure buttons). Equipping from it is
--     insecure code: PickupContainerItem + PickupInventoryItem, out of combat
--     only. An add-on cannot change trinkets in combat: the pick is queued.
--   * Never auto-equips an item that is not bound yet (bind on equip): a
--     queued or rotated swap needs a soulbound item. A BoE picked by the
--     player's own click goes through the game's bind prompt; nothing here
--     confirms it.
--   * Cooldowns can be secret on this client: a secret start / duration shows
--     no timer and no ready alert.
-- Works on every class (a trinket menu is not a warrior tool); the rest of
-- the add-on stays idle off warriors.
-------------------------------------------------------------------------------

local Trinkets = {}
TRM.Trinkets = Trinkets

local SLOTS = { 13, 14 }
local OTHER = { [13] = 14, [14] = 13 }
local SLOT_NAME = { [13] = "TrollRegenTrinketSlot1", [14] = "TrollRegenTrinketSlot2" }

local FLAT = "Interface\\Buttons\\WHITE8X8"
local EMPTY_ICON = "Interface\\PaperDoll\\UI-PaperDoll-Slot-Trinket"
local UNKNOWN_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"

local BTN, BTN_GAP = 36, 4             -- bar slot size, gap between the two slots
local ICON, ICON_GAP = 32, 4           -- menu icon size and gap
local MOVER_H = 14                     -- the drag strip above an unlocked bar
local TICK = 0.2                       -- cooldown text / alerts / queue check
local ROTATE_EVERY = 1                 -- auto-rotation check (seconds)
local CLOSE_AFTER = 0.3                -- menu closes this long after the mouse leaves
local BACKOFF = 1.5                    -- wait after the game refused a swap
local BUSY = 0.6                       -- wait after a swap (items stay locked a moment)
local EQUIP_LOCK = 30                  -- a trinket just equipped cannot be used for 30 s

local HOVER_MODES = { "hover", "shift", "right" }
local CLICK_MODES = { "slot", "split" }
local SCALES = { 0.75, 0.9, 1, 1.1, 1.25, 1.5 }
local COLS_MIN, COLS_MAX = 2, 8

local DEFAULTS = {
    shown = true, locked = false, scale = 1, cols = 4,
    hover = "hover",          -- hover | shift (Shift + hover) | right (right-click the slot)
    click = "slot",           -- slot: a click equips into the slot that opened the menu; split: left 13, right 14
    alert = true, sound = false, horizontal = true,
    rotate = false,           -- auto-rotation (rotation = ordered list of item IDs, Alt-click in the menu)
    point = "CENTER", x = 0, y = -240,
}
Trinkets.DEFAULTS = DEFAULTS

local VALID_POINT = {
    TOPLEFT = true, TOP = true, TOPRIGHT = true, LEFT = true, CENTER = true, RIGHT = true,
    BOTTOMLEFT = true, BOTTOM = true, BOTTOMRIGHT = true,
}

-------------------------------------------------------------------------------
-- Settings
-------------------------------------------------------------------------------
local function DB()
    if not TRM.db then return nil end
    if type(TRM.db.trinket) ~= "table" then TRM.db.trinket = {} end
    return TRM.db.trinket
end

local function InList(list, v)
    for _, x in ipairs(list) do if x == v then return true end end
    return false
end

local function Fill()
    local d = DB()
    if not d then return end
    for k, v in pairs(DEFAULTS) do
        if d[k] == nil then d[k] = v end
    end
    if not InList(HOVER_MODES, d.hover) then d.hover = DEFAULTS.hover end
    if not InList(CLICK_MODES, d.click) then d.click = DEFAULTS.click end
    if type(d.scale) ~= "number" or d.scale < 0.5 or d.scale > 2 then d.scale = 1 end
    d.cols = math.floor(tonumber(d.cols) or DEFAULTS.cols)
    if d.cols < COLS_MIN or d.cols > COLS_MAX then d.cols = DEFAULTS.cols end
    if not VALID_POINT[d.point] or type(d.x) ~= "number" or type(d.y) ~= "number" then
        d.point, d.x, d.y = DEFAULTS.point, DEFAULTS.x, DEFAULTS.y
    end
    if type(d.rotation) ~= "table" then d.rotation = {} end
    for i = #d.rotation, 1, -1 do
        if type(d.rotation[i]) ~= "number" then table.remove(d.rotation, i) end
    end
end

function Trinkets.Get(key)
    local d = TRM.db and TRM.db.trinket
    local v = d and d[key]
    if v == nil then return DEFAULTS[key] end
    return v
end

local function Rotation()
    local d = DB()
    if not d then return {} end
    if type(d.rotation) ~= "table" then d.rotation = {} end
    return d.rotation
end

local function RotationIndex(id)
    for i, v in ipairs(Rotation()) do
        if v == id then return i end
    end
    return nil
end

-------------------------------------------------------------------------------
-- Small helpers
-------------------------------------------------------------------------------
local function Secret(v)
    return (issecretvalue and issecretvalue(v)) and true or false
end

local function Num(v)
    if type(v) ~= "number" or Secret(v) then return nil end
    return v
end

local function Str(v)
    if type(v) ~= "string" or Secret(v) then return nil end
    return v
end

local function Say(en, pt)
    if TRM.Print then TRM:Print(L2(en, pt)) end
end

local function Later(sec, fn)
    if C_Timer and C_Timer.After then C_Timer.After(sec, fn) else fn() end
end

local function Safe(label, fn, ...)
    if TRM.Safe then return TRM:Safe(label, fn, ...) end
    return pcall(fn, ...)
end

local function Colour(key, fallback)
    local Skin = TRM.Skin
    return (Skin and Skin[key]) or fallback
end

local function Gold()
    local Skin = TRM.Skin
    if Skin and Skin.Bevel and Skin.Bevel() and Skin.T and Skin.T.ORN then return Skin.T.ORN end
    return Colour("GOLD", { 0.93, 0.80, 0.52 })
end

local AMBER = { 0.95, 0.76, 0.36 }

-- in combat for the game's equip rules (UI lockdown or the player fighting)
local function InCombat()
    if InCombatLockdown and InCombatLockdown() then return true end
    return (UnitAffectingCombat and UnitAffectingCombat("player")) and true or false
end

local function Dead()
    return (UnitIsDeadOrGhost and UnitIsDeadOrGhost("player")) and true or false
end

-- casting or channelling (a secret answer counts as casting)
local function Casting()
    if UnitCastingInfo then
        local ok, name = pcall(UnitCastingInfo, "player")
        if ok and (Secret(name) or name ~= nil) then return true end
    end
    if UnitChannelInfo then
        local ok, name = pcall(UnitChannelInfo, "player")
        if ok and (Secret(name) or name ~= nil) then return true end
    end
    return false
end

local function CursorBusy()
    if CursorHasItem and CursorHasItem() then return true end
    return (SpellIsTargeting and SpellIsTargeting()) and true or false
end

local function SlotWord(slot)
    if slot == 13 then return L2("top trinket slot (13)", "espaço de berloque de cima (13)") end
    return L2("bottom trinket slot (14)", "espaço de berloque de baixo (14)")
end

local function ItemText(link, id)
    if link then return link end
    if id and TRM.API and TRM.API.GetItemInfo then
        local ok, name = pcall(TRM.API.GetItemInfo, id)
        if ok and Str(name) then return name end
    end
    return id and ("item " .. id) or L2("a trinket", "um berloque")
end

-- "1:24", "45", "3m", "2h": the time left on a cooldown
local function FormatLeft(left)
    if left >= 3600 then return math.ceil(left / 3600) .. "h" end
    if left >= 60 then return math.ceil(left / 60) .. "m" end
    return tostring(math.ceil(left))
end

-- The client's own /use word (Blizzard sets SLASH_USE1), English otherwise.
-- a role's font (Skin.RoleText) with an outline, readable over a cooldown swipe
local function OutlineText(parent, role)
    local fs
    if TRM.Skin and TRM.Skin.RoleText then
        fs = TRM.Skin.RoleText(parent, role)
    else
        fs = parent:CreateFontString(nil, "OVERLAY", role == "small" and "GameFontHighlightSmall" or "GameFontHighlight")
    end
    local font, size = fs:GetFont()
    if font then fs:SetFont(font, size or 12, "OUTLINE") end
    fs:SetShadowOffset(0, 0)
    return fs
end

local function UseCmd()
    local s = SLASH_USE1
    return (type(s) == "string" and s:sub(1, 1) == "/") and s or "/use"
end

-------------------------------------------------------------------------------
-- Bags and worn items (C_Container when the client has it, else the old globals)
-------------------------------------------------------------------------------
local CT = C_Container
local LAST_BAG = NUM_BAG_SLOTS or 4
local GetInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant

local function NumSlots(bag)
    local ok, n
    if CT and CT.GetContainerNumSlots then
        ok, n = pcall(CT.GetContainerNumSlots, bag)
    elseif GetContainerNumSlots then
        ok, n = pcall(GetContainerNumSlots, bag)
    end
    return (ok and Num(n)) or 0
end

-- { id, link, icon, locked, bound } of a bag slot, or nil when empty
local function BagInfo(bag, slot)
    if CT and CT.GetContainerItemInfo then
        local ok, info = pcall(CT.GetContainerItemInfo, bag, slot)
        if not ok or type(info) ~= "table" then return nil end
        return { id = Num(info.itemID), link = Str(info.hyperlink), icon = info.iconFileID,
            locked = info.isLocked and true or false, bound = info.isBound }
    end
    if GetContainerItemInfo then
        local ok, icon, _, locked, _, _, _, link, _, _, id, bound = pcall(GetContainerItemInfo, bag, slot)
        if not ok or not icon then return nil end
        return { id = Num(id), link = Str(link), icon = icon, locked = locked and true or false, bound = bound }
    end
    return nil
end

-- true = soulbound, false = not bound yet (binds when equipped), nil = unknown
local function BagBound(bag, slot, info)
    if info and type(info.bound) == "boolean" and not Secret(info.bound) then return info.bound end
    if C_TooltipInfo and C_TooltipInfo.GetBagItem and type(ITEM_SOULBOUND) == "string" then
        local ok, data = pcall(C_TooltipInfo.GetBagItem, bag, slot)
        if ok and type(data) == "table" and type(data.lines) == "table" then
            for _, line in ipairs(data.lines) do
                if Str(line.leftText) == ITEM_SOULBOUND then return true end
            end
            return false
        end
    end
    return nil
end

local function BagCooldown(bag, slot)
    if CT and CT.GetContainerItemCooldown then
        local ok, s, d, e = pcall(CT.GetContainerItemCooldown, bag, slot)
        if ok then return s, d, e end
    elseif GetContainerItemCooldown then
        local ok, s, d, e = pcall(GetContainerItemCooldown, bag, slot)
        if ok then return s, d, e end
    end
    return 0, 0, 0
end

local function InvCooldown(slot)
    if not GetInventoryItemCooldown then return 0, 0, 0 end
    local ok, s, d, e = pcall(GetInventoryItemCooldown, "player", slot)
    if ok then return s, d, e end
    return 0, 0, 0
end

local function PickupBag(bag, slot)
    if CT and CT.PickupContainerItem then
        CT.PickupContainerItem(bag, slot)
    elseif PickupContainerItem then
        PickupContainerItem(bag, slot)
    end
end

local function WornID(slot)
    return Num(GetInventoryItemID("player", slot))
end

local function InvLocked(slot)
    return (IsInventoryItemLocked and IsInventoryItemLocked(slot)) and true or false
end

-- is this item a trinket? (instant info needs no item cache)
local trinketCache = {}
local function IsTrinket(id)
    if not id then return false end
    local c = trinketCache[id]
    if c ~= nil then return c end
    local loc
    if GetInstant then
        local ok, _, _, _, equipLoc = pcall(GetInstant, id)
        if ok then loc = Str(equipLoc) end
    end
    if not loc and TRM.API and TRM.API.GetItemInfo then
        local ok, name, _, _, _, _, _, _, _, equipLoc = pcall(TRM.API.GetItemInfo, id)
        if ok and name then loc = Str(equipLoc) end
    end
    if not loc then return false end        -- not known yet: asked again next time
    c = loc == "INVTYPE_TRINKET"
    trinketCache[id] = c
    return c
end

-- Remaining cooldown: active, left, duration; secret = true when the game hid it.
-- A cooldown of 1.5 s or less is the global cooldown, not the trinket's own.
local function CooldownLeft(s, d, e)
    if Secret(s) or Secret(d) or Secret(e) then return false, 0, 0, true end
    s, d = Num(s), Num(d)
    if not (s and d) or s <= 0 or d <= 1.5 or e == 0 or e == false then return false, 0, d or 0 end
    local left = s + d - GetTime()
    if left <= 0 then return false, 0, d end
    return true, left, d
end

-- Where is item `id` now, for a swap into `target`?
--   { here = true } already there; { inv = slot } in the other slot; { bag, slot } in the bags
local function FindItem(id, target)
    if WornID(target) == id then return { here = true, id = id } end
    local other = OTHER[target]
    if WornID(other) == id then return { inv = other, id = id } end
    for bag = 0, LAST_BAG do
        for s = 1, NumSlots(bag) do
            local info = BagInfo(bag, s)
            if info and info.id == id then
                return { bag = bag, slot = s, id = id, link = info.link, icon = info.icon }
            end
        end
    end
    return nil
end

-------------------------------------------------------------------------------
-- Equipping (out of combat; insecure code may move items then)
-------------------------------------------------------------------------------
local backoffUntil, busyUntil = 0, 0
local bindPromptAt              -- when the game last asked to bind an item
local queue = {}                -- [slot] = { id, link, icon }: picked in combat

local function Backoff() backoffUntil = GetTime() + BACKOFF end

local REASONS = {
    busy = { "The game is still moving an item: try again in a moment.", "O jogo ainda está movendo um item: tente de novo em um instante." },
    locked = { "That item is locked right now (being moved): try again in a moment.", "Esse item está travado agora (sendo movido): tente de novo em um instante." },
    cursor = { "You are holding something on the cursor: drop it first.", "Você está segurando algo no cursor: solte primeiro." },
    dead = { "You can't change trinkets while dead.", "Você não pode trocar berloques morto." },
    moved = { "That trinket moved in your bags: open the menu again.", "Esse berloque mudou de lugar nas bolsas: abra o menu de novo." },
    refused = { "The game refused the swap.", "O jogo recusou a troca." },
    boe = { "That trinket binds when equipped: equip it yourself out of combat (the game asks first).",
        "Esse berloque se vincula ao equipar: equipe você mesmo fora de combate (o jogo pergunta antes)." },
    combat = { "You are in combat.", "Você está em combate." },
}

local function Reason(why)
    local r = REASONS[why] or REASONS.refused
    return L2(r[1], r[2])
end

-- Swap `src` (a bag item or the other trinket slot) into slot `target`.
-- auto = true for queued / rotated swaps: soulbound items only.
-- Returns ok, reason.
local function DoSwap(target, src, auto)
    local now = GetTime()
    if now < backoffUntil or now < busyUntil then return false, "busy" end
    if InCombat() then return false, "combat" end
    if Dead() then return false, "dead" end
    if CursorBusy() then return false, "cursor" end
    if InvLocked(target) then
        Backoff()
        return false, "locked"
    end
    local mayPrompt = false
    if src.inv then
        if InvLocked(src.inv) then
            Backoff()
            return false, "locked"
        end
        PickupInventoryItem(src.inv)
    else
        local info = BagInfo(src.bag, src.slot)
        if not info or info.id ~= src.id then return false, "moved" end
        if info.locked then
            Backoff()
            return false, "locked"
        end
        local bound = BagBound(src.bag, src.slot, info)
        if auto and bound ~= true then return false, "boe" end
        mayPrompt = bound ~= true
        PickupBag(src.bag, src.slot)
    end
    if not (CursorHasItem and CursorHasItem()) then
        ClearCursor()
        Backoff()
        return false, "refused"
    end
    PickupInventoryItem(target)
    busyUntil = GetTime() + BUSY
    if CursorHasItem and CursorHasItem() then
        if mayPrompt then
            -- an item that binds when equipped: the game may be asking the
            -- player (its own prompt). Look again in a moment; only an item
            -- left on the cursor with no prompt is put back.
            Later(0.3, function()
                if CursorHasItem() and not (bindPromptAt and GetTime() - bindPromptAt < 2) then ClearCursor() end
            end)
            return true, "prompt"
        end
        ClearCursor()
        Backoff()
        return false, "refused"
    end
    return true
end

-------------------------------------------------------------------------------
-- The bar
-------------------------------------------------------------------------------
local bar, skin, mover
local built, pendingBuild, pendingLayout
local slotBtn = {}             -- [13], [14]
local hoverSlot
local menu, menuOwner
local RefreshMenu, OpenMenu, CloseMenu          -- defined with the menu below

local function Pad()
    local Skin = TRM.Skin
    return (Skin and Skin.Bevel and Skin.Bevel()) and 10 or 4      -- the Gold & Wine frame is 7 px of wood
end

local function Place()
    if not bar or InCombatLockdown() then return end
    bar:SetScale(Trinkets.Get("scale"))
    bar:ClearAllPoints()
    bar:SetPoint(Trinkets.Get("point"), UIParent, Trinkets.Get("point"), Trinkets.Get("x"), Trinkets.Get("y"))
end

-- saved as TOPLEFT of UIParent, in the bar's own scale
local function SavePosition()
    local left, top = bar:GetLeft(), bar:GetTop()
    local d = DB()
    if not (left and top and d) then return end
    local k = UIParent:GetEffectiveScale() / bar:GetEffectiveScale()
    d.point = "TOPLEFT"
    d.x = left - (UIParent:GetLeft() or 0) * k
    d.y = top - (UIParent:GetTop() or 0) * k
    Place()
end

local function StartMoving()
    if bar and not Trinkets.Get("locked") and not InCombatLockdown() then
        bar.moving = true
        bar:StartMoving()
    end
end

local function StopMoving()
    if bar and bar.moving and not InCombatLockdown() then
        bar.moving = nil
        bar:StopMovingOrSizing()
        SavePosition()
    end
end

local function SetCooldown(cd, text, s, d, e)
    local active, left, _, secret = CooldownLeft(s, d, e)
    if active then
        local key = s .. ":" .. d
        if cd.key ~= key then
            cd:SetCooldown(s, d)
            cd.key = key
        end
        text:SetText(FormatLeft(left))
    else
        if cd.key or secret then
            if cd.Clear then cd:Clear() else cd:SetCooldown(0, 0) end
            cd.key = nil
        end
        text:SetText("")
    end
    return active
end

local function RefreshSlot(slot)
    local b = slotBtn[slot]
    if not b then return end
    local tex = GetInventoryItemTexture("player", slot)
    b.icon:SetTexture(tex or EMPTY_ICON)
    b.icon:SetAlpha(tex and 1 or 0.6)
    SetCooldown(b.cd, b.time, InvCooldown(slot))
    local q = queue[slot]
    local gold = Gold()
    if q then
        b.badge.icon:SetTexture(q.icon or UNKNOWN_ICON)
        b.badge:Show()
        b.edge:SetVertexColor(AMBER[1], AMBER[2], AMBER[3], 1)
    else
        b.badge:Hide()
        b.edge:SetVertexColor(gold[1], gold[2], gold[3], 0.85)
    end
end

local function RefreshSlots()
    for _, s in ipairs(SLOTS) do RefreshSlot(s) end
end

local function HoverHint()
    local mode = Trinkets.Get("hover")
    if mode == "shift" then return L2("Shift + hover: your trinkets", "Shift + passar o mouse: seus berloques") end
    if mode == "right" then return L2("Right-click: your trinkets", "Botão direito: seus berloques") end
    return L2("Hover: your trinkets", "Passar o mouse: seus berloques")
end

local function ShowSlotTip(self)
    local slot = self.slot
    if GameTooltip_SetDefaultAnchor then
        GameTooltip_SetDefaultAnchor(GameTooltip, self)
    else
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    end
    local has = GetInventoryItemTexture("player", slot) and GameTooltip:SetInventoryItem("player", slot)
    if not has then
        local gold = Colour("GOLD", { 0.93, 0.80, 0.52 })
        local w = SlotWord(slot)
        GameTooltip:SetText(w:sub(1, 1):upper() .. w:sub(2), gold[1], gold[2], gold[3])
        GameTooltip:AddLine(L2("Empty.", "Vazio."), 1, 1, 1)
    end
    local q = queue[slot]
    if q then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L2("After combat: ", "Depois do combate: ") .. ItemText(q.link, q.id), AMBER[1], AMBER[2], AMBER[3], true)
    end
    local _, _, _, secret = CooldownLeft(InvCooldown(slot))
    if secret then
        GameTooltip:AddLine(L2("The game hides this cooldown right now: no timer.", "O jogo esconde esta recarga agora: sem contador."), AMBER[1], AMBER[2], AMBER[3], true)
    end
    if not Trinkets.Get("locked") then
        GameTooltip:AddLine(L2("Unlocked: drag the strip above the bar to move it.", "Destravada: arraste a faixa acima da barra para mover."), 1, 1, 1, true)
    end
    local hint = L2("Click: use", "Clique: usar") .. "  -  " .. HoverHint()
    if q then
        hint = hint .. "  -  " .. L2("Right-click: cancel the queued swap", "Botão direito: cancelar a troca na fila")
    end
    if TRM.Skin and TRM.Skin.AddClickHint then
        TRM.Skin.AddClickHint(GameTooltip, hint, hint)
    else
        GameTooltip:AddLine(hint, 0.7, 0.7, 0.7, true)
    end
    GameTooltip:Show()
end

local function SlotEnter(self)
    hoverSlot = self.slot
    ShowSlotTip(self)
    local mode = Trinkets.Get("hover")
    if mode == "hover" or (mode == "shift" and IsShiftKeyDown()) then OpenMenu(self.slot) end
end

local function SlotLeave()
    hoverSlot = nil
    GameTooltip:Hide()
end

-- Right-click on a slot (insecure, after the secure click did nothing):
-- cancel a queued swap first; else, in right-click mode, open / close the menu.
local function SlotRightClick(slot)
    local q = queue[slot]
    if q then
        queue[slot] = nil
        TRM:Print(L2("Queued swap cancelled: ", "Troca na fila cancelada: ") .. ItemText(q.link, q.id)
            .. " (" .. SlotWord(slot) .. ").")
        RefreshSlot(slot)
        if RefreshMenu then RefreshMenu() end
        return
    end
    if Trinkets.Get("hover") == "right" then
        if menu and menu:IsShown() and menuOwner == slot then CloseMenu() else OpenMenu(slot) end
    end
end

local function MakeSlot(slot)
    local b = slotBtn[slot]
    if b then
        b:SetParent(bar)                 -- a build tried again reuses the named button
        return b
    end
    b = CreateFrame("Button", SLOT_NAME[slot], bar, "SecureActionButtonTemplate")
    b.slot = slot
    b:SetSize(BTN, BTN)
    -- press and release: SecureActionButton_OnClick acts once, as the
    -- player's "cast on key down" option says (keys and mouse alike)
    b:RegisterForClicks("AnyUp", "AnyDown")
    b:SetAttribute("*type1", "macro")
    b:SetAttribute("*macrotext1", UseCmd() .. " " .. slot)
    -- the look: plain regions (changed freely, also in combat)
    local fill = Colour("IRON_2", { 0.085, 0.086, 0.092 })
    b.edge = b:CreateTexture(nil, "BACKGROUND", nil, 0)
    b.edge:SetTexture(FLAT)
    b.edge:SetAllPoints()
    b.fill = b:CreateTexture(nil, "BACKGROUND", nil, 1)
    b.fill:SetTexture(FLAT)
    b.fill:SetPoint("TOPLEFT", 1, -1)
    b.fill:SetPoint("BOTTOMRIGHT", -1, 1)
    b.fill:SetVertexColor(fill[1], fill[2], fill[3], 1)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 2, -2)
    b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetTexture(FLAT)
    hl:SetPoint("TOPLEFT", 2, -2)
    hl:SetPoint("BOTTOMRIGHT", -2, 2)
    hl:SetVertexColor(1, 1, 1, 0.14)
    b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
    b.cd:SetPoint("TOPLEFT", 2, -2)
    b.cd:SetPoint("BOTTOMRIGHT", -2, 2)
    if b.cd.SetHideCountdownNumbers then b.cd:SetHideCountdownNumbers(true) end   -- our own text
    -- texts and the badge sit above the swipe
    local over = CreateFrame("Frame", nil, b)
    over:SetAllPoints()
    over:SetFrameLevel(b.cd:GetFrameLevel() + 2)
    b.time = OutlineText(over, "body")
    b.time:SetPoint("CENTER", 0, 0)
    b.time:SetTextColor(1, 0.96, 0.86)
    b.badge = CreateFrame("Frame", nil, over)
    b.badge:SetSize(16, 16)
    b.badge:SetPoint("TOPRIGHT", 3, 3)
    local be = b.badge:CreateTexture(nil, "BACKGROUND")
    be:SetTexture(FLAT)
    be:SetAllPoints()
    be:SetVertexColor(AMBER[1], AMBER[2], AMBER[3], 1)
    b.badge.icon = b.badge:CreateTexture(nil, "ARTWORK")
    b.badge.icon:SetPoint("TOPLEFT", 1, -1)
    b.badge.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    b.badge.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.badge:Hide()
    b:SetScript("OnMouseDown", function(self) self.icon:SetVertexColor(0.65, 0.65, 0.65) end)
    b:SetScript("OnMouseUp", function(self) self.icon:SetVertexColor(1, 1, 1) end)
    b:SetScript("OnEnter", SlotEnter)
    b:SetScript("OnLeave", SlotLeave)
    -- after the secure click: the right button is ours (the secure part has no type2)
    b:SetScript("PostClick", function(self, button, down)
        if down or button ~= "RightButton" then return end
        Safe("trinket slot", SlotRightClick, self.slot)
    end)
    slotBtn[slot] = b
    return b
end

-- the drag strip text and the lock / show state (out of combat)
local function ApplyState()
    if not bar or InCombatLockdown() then return end
    local shown = Trinkets.Get("shown")
    local locked = Trinkets.Get("locked")
    bar:SetAlpha(shown and 1 or 0)
    for _, s in ipairs(SLOTS) do
        if slotBtn[s] then slotBtn[s]:EnableMouse(shown and true or false) end
    end
    if skin then skin:EnableMouse(shown and not locked) end
    if mover then
        mover.text:SetText(L2("Drag", "Arrastar"))
        mover:SetShown(shown and not locked)
    end
    if not shown and CloseMenu then CloseMenu() end
end

local function Layout()
    if not bar then return end
    if InCombatLockdown() then
        pendingLayout = true
        return
    end
    pendingLayout = nil
    local pad = Pad()
    local s13, s14 = slotBtn[13], slotBtn[14]
    s13:ClearAllPoints()
    s13:SetPoint("TOPLEFT", bar, "TOPLEFT", pad, -pad)
    s14:ClearAllPoints()
    if Trinkets.Get("horizontal") then
        bar:SetSize(pad * 2 + BTN * 2 + BTN_GAP, pad * 2 + BTN)
        s14:SetPoint("LEFT", s13, "RIGHT", BTN_GAP, 0)
    else
        bar:SetSize(pad * 2 + BTN, pad * 2 + BTN * 2 + BTN_GAP)
        s14:SetPoint("TOP", s13, "BOTTOM", 0, -BTN_GAP)
    end
    Place()
    ApplyState()
end

local function Build()
    if bar or InCombatLockdown() then return end
    local Skin = TRM.Skin
    bar = CreateFrame("Frame", nil, UIParent)
    bar:SetFrameStrata("MEDIUM")
    bar:SetClampedToScreen(true)
    bar:SetMovable(true)
    bar:SetSize(84, 44)

    -- the look on an insecure child, which also takes the drag when unlocked
    if Skin and Skin.Panel then
        skin = Skin.Panel(nil, bar, 84, 44, 0.92)
        if skin.corners4 then
            for _, t in ipairs(skin.corners4) do t:SetSize(10, 10) end   -- a small bar: small brackets
        end
    else
        skin = CreateFrame("Frame", nil, bar)
        local bg = skin:CreateTexture(nil, "BACKGROUND")
        bg:SetTexture(FLAT)
        bg:SetAllPoints()
        bg:SetVertexColor(0.055, 0.056, 0.060, 0.92)
    end
    skin:ClearAllPoints()
    skin:SetAllPoints(bar)
    skin:SetFrameLevel(bar:GetFrameLevel())
    skin:RegisterForDrag("LeftButton")
    skin:SetScript("OnDragStart", StartMoving)
    skin:SetScript("OnDragStop", StopMoving)

    -- the drag strip, shown while the bar is unlocked
    mover = CreateFrame("Frame", nil, bar)
    mover:SetHeight(MOVER_H)
    mover:SetPoint("BOTTOMLEFT", bar, "TOPLEFT", 0, 2)
    mover:SetPoint("BOTTOMRIGHT", bar, "TOPRIGHT", 0, 2)
    local mb = mover:CreateTexture(nil, "BACKGROUND")
    mb:SetTexture(FLAT)
    mb:SetAllPoints()
    local iron = Colour("IRON_2", { 0.085, 0.086, 0.092 })
    mb:SetVertexColor(iron[1], iron[2], iron[3], 0.95)
    if Skin and Skin.RoleText then
        mover.text = Skin.RoleText(mover, "label", "CENTER")
    else
        mover.text = mover:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    end
    mover.text:SetPoint("LEFT", 2, 0)
    mover.text:SetPoint("RIGHT", -2, 0)
    mover.text:SetWordWrap(false)
    mover:EnableMouse(true)
    mover:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L2("Drag to move the trinket bar (out of combat). Lock it: /trc trinket lock or Options.",
            "Arraste para mover a barra de berloques (fora de combate). Para travar: /trc trinket lock ou Opções."), 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    mover:SetScript("OnLeave", GameTooltip_Hide)
    mover:RegisterForDrag("LeftButton")
    mover:SetScript("OnDragStart", StartMoving)
    mover:SetScript("OnDragStop", StopMoving)
    mover:Hide()

    for _, s in ipairs(SLOTS) do
        local b = MakeSlot(s)
        b:SetFrameLevel(bar:GetFrameLevel() + 3)
    end
    Layout()
    RefreshSlots()
    built = true
end

local function TryBuild()
    if bar then return end
    if InCombatLockdown() then
        pendingBuild = true
        return
    end
    pendingBuild = nil
    Safe("trinket bar", Build)
    if bar and not built then
        -- half built: drop it, the next try builds again (the named buttons are reused)
        bar:Hide()
        bar, skin, mover = nil, nil, nil
    end
end

-------------------------------------------------------------------------------
-- The menu (plain frame, DIALOG strata)
-------------------------------------------------------------------------------
local menuButtons = {}
local entries = {}

-- every trinket in the bags, plus the one in the other slot (first)
local function Scan(slot)
    wipe(entries)
    local other = OTHER[slot]
    local oid = WornID(other)
    if oid then
        entries[#entries + 1] = { inv = other, id = oid, link = Str(GetInventoryItemLink("player", other)),
            icon = GetInventoryItemTexture("player", other), equipped = true }
    end
    for bag = 0, LAST_BAG do
        for s = 1, NumSlots(bag) do
            local info = BagInfo(bag, s)
            if info and info.id and IsTrinket(info.id) then
                entries[#entries + 1] = { bag = bag, slot = s, id = info.id, link = info.link, icon = info.icon }
            end
        end
    end
    return entries
end

local function MenuTarget(button)
    if Trinkets.Get("click") == "split" then
        return (button == "RightButton") and 14 or 13
    end
    return menuOwner or 13
end

local function ShowEntryTip(self)
    local e = self.entry
    if not e then return end
    GameTooltip:SetOwner(self, "ANCHOR_NONE")
    local cx = menu:GetCenter()
    local right = cx and cx < (UIParent:GetWidth() * UIParent:GetEffectiveScale() / menu:GetEffectiveScale()) / 2
    if right then
        GameTooltip:SetPoint("TOPLEFT", menu, "TOPRIGHT", 4, 0)
    else
        GameTooltip:SetPoint("TOPRIGHT", menu, "TOPLEFT", -4, 0)
    end
    if e.inv then
        GameTooltip:SetInventoryItem("player", e.inv)
    else
        GameTooltip:SetBagItem(e.bag, e.slot)
    end
    if e.equipped then
        GameTooltip:AddLine(L2("Worn in the ", "Equipado no ") .. SlotWord(e.inv) .. ".", 1, 1, 1, true)
    end
    local idx = RotationIndex(e.id)
    if idx then
        local on = Trinkets.Get("rotate")
        GameTooltip:AddLine(string.format(L2("Auto-rotation list: #%d%s", "Lista de rodízio automático: #%d%s"), idx,
            on and "" or L2(" (auto-rotation is off)", " (rodízio automático desligado)")), AMBER[1], AMBER[2], AMBER[3], true)
    end
    if InCombat() then
        GameTooltip:AddLine(L2("In combat: the swap waits for the end of combat.", "Em combate: a troca espera o fim do combate."),
            AMBER[1], AMBER[2], AMBER[3], true)
    end
    local en, pt
    if Trinkets.Get("click") == "split" then
        en = "Click: top slot (13)  -  Shift-click: link  -  Right-click: bottom slot (14)  -  Alt-click: auto-rotation list"
        pt = "Clique: espaço de cima (13)  -  Shift + clique: link  -  Botão direito: espaço de baixo (14)  -  Alt + clique: lista de rodízio"
    elseif menuOwner == 14 then
        en = "Click: equip in the bottom slot (14)  -  Shift-click: link  -  Alt-click: auto-rotation list"
        pt = "Clique: equipar no espaço de baixo (14)  -  Shift + clique: link  -  Alt + clique: lista de rodízio"
    else
        en = "Click: equip in the top slot (13)  -  Shift-click: link  -  Alt-click: auto-rotation list"
        pt = "Clique: equipar no espaço de cima (13)  -  Shift + clique: link  -  Alt + clique: lista de rodízio"
    end
    if TRM.Skin and TRM.Skin.AddClickHint then
        TRM.Skin.AddClickHint(GameTooltip, en, pt)
    else
        GameTooltip:AddLine(L2(en, pt), 0.7, 0.7, 0.7, true)
    end
    GameTooltip:Show()
end

local function ToggleRotation(e)
    local list = Rotation()
    local idx = RotationIndex(e.id)
    if idx then
        table.remove(list, idx)
        TRM:Print(L2("Removed from the auto-rotation list: ", "Tirado da lista de rodízio automático: ") .. ItemText(e.link, e.id))
    else
        list[#list + 1] = e.id
        local line = string.format(L2("Added to the auto-rotation list (#%d): ", "Adicionado à lista de rodízio automático (#%d): "), #list)
            .. ItemText(e.link, e.id)
        if not Trinkets.Get("rotate") then
            line = line .. L2(" - auto-rotation is off (/trc trinket rotate).", " - o rodízio automático está desligado (/trc trinket rotate).")
        end
        TRM:Print(line)
    end
end

-- A pick from the menu: equip now, or queue it in combat.
local function Pick(target, e)
    if e.inv == target then return end              -- already there
    if InCombat() then
        if not e.inv then
            local info = BagInfo(e.bag, e.slot)
            if BagBound(e.bag, e.slot, info) ~= true then
                Say(REASONS.boe[1], REASONS.boe[2])
                return
            end
        end
        queue[target] = { id = e.id, link = e.link, icon = e.icon }
        TRM:Print(L2("Queued for after combat: ", "Na fila para depois do combate: ") .. ItemText(e.link, e.id)
            .. " -> " .. SlotWord(target) .. L2(". Right-click the slot to cancel.", ". Botão direito no espaço cancela."))
        RefreshSlot(target)
        RefreshMenu()
        return
    end
    queue[target] = nil
    local ok, why = DoSwap(target, e, false)
    if ok then
        CloseMenu()
    else
        TRM:Print(Reason(why))
    end
    RefreshSlot(target)
end

local function EntryClick(self, button)
    local e = self.entry
    if not e then return end
    if IsAltKeyDown and IsAltKeyDown() then
        ToggleRotation(e)
        RefreshMenu()
        return
    end
    if IsShiftKeyDown() and e.link and ChatEdit_InsertLink then
        ChatEdit_InsertLink(e.link)
        return
    end
    Pick(MenuTarget(button), e)
end

local function MenuButton(i)
    local b = menuButtons[i]
    if b then return b end
    b = CreateFrame("Button", nil, menu)
    b:SetSize(ICON, ICON)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.edge = b:CreateTexture(nil, "BACKGROUND")
    b.edge:SetTexture(FLAT)
    b.edge:SetAllPoints()
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 1, -1)
    b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetTexture(FLAT)
    hl:SetPoint("TOPLEFT", 1, -1)
    hl:SetPoint("BOTTOMRIGHT", -1, 1)
    hl:SetVertexColor(1, 1, 1, 0.16)
    b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
    b.cd:SetPoint("TOPLEFT", 1, -1)
    b.cd:SetPoint("BOTTOMRIGHT", -1, 1)
    if b.cd.SetHideCountdownNumbers then b.cd:SetHideCountdownNumbers(true) end
    local over = CreateFrame("Frame", nil, b)
    over:SetAllPoints()
    over:SetFrameLevel(b.cd:GetFrameLevel() + 2)
    b.time = OutlineText(over, "small")
    b.time:SetPoint("CENTER", 0, 0)
    b.time:SetTextColor(1, 0.96, 0.86)
    b.order = OutlineText(over, "small")
    b.order:SetPoint("TOPLEFT", 2, -1)
    local gold = Colour("GOLD", { 0.93, 0.80, 0.52 })
    b.order:SetTextColor(gold[1], gold[2], gold[3])
    b:SetScript("OnEnter", ShowEntryTip)
    b:SetScript("OnLeave", GameTooltip_Hide)
    b:SetScript("OnClick", function(self, button) Safe("trinket menu", EntryClick, self, button) end)
    menuButtons[i] = b
    return b
end

local function PaintEntry(b)
    local e = b.entry
    local gold = Gold()
    local dim = Colour("BTN_EDGE", { 0.27, 0.26, 0.24 })
    local queued = (queue[13] and queue[13].id == e.id) or (queue[14] and queue[14].id == e.id)
    if queued then
        b.edge:SetVertexColor(AMBER[1], AMBER[2], AMBER[3], 1)
    elseif e.equipped then
        b.edge:SetVertexColor(dim[1], dim[2], dim[3], 1)
    else
        b.edge:SetVertexColor(gold[1], gold[2], gold[3], 0.8)
    end
    b.icon:SetDesaturated(e.equipped and true or false)
    b.icon:SetAlpha(e.equipped and 0.75 or 1)
    local idx = RotationIndex(e.id)
    b.order:SetText(idx and tostring(idx) or "")
    if e.inv then
        SetCooldown(b.cd, b.time, InvCooldown(e.inv))
    else
        SetCooldown(b.cd, b.time, BagCooldown(e.bag, e.slot))
    end
end

-- menu coordinates: in the menu's own scale, from UIParent's bottom left
local function PlaceMenu(slot)
    local b = slotBtn[slot]
    menu:ClearAllPoints()
    local ms, bs = menu:GetEffectiveScale(), b and b:GetEffectiveScale()
    local left, right, top, bottom = b and b:GetLeft(), b and b:GetRight(), b and b:GetTop(), b and b:GetBottom()
    if not (left and right and top and bottom and ms and ms > 0) then
        menu:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
        return
    end
    local k = bs / ms
    left, right, top, bottom = left * k, right * k, top * k, bottom * k
    local u = UIParent:GetEffectiveScale() / ms
    local W, H = UIParent:GetWidth() * u, UIParent:GetHeight() * u
    if Trinkets.Get("horizontal") then
        if (top + bottom) / 2 < H / 2 then
            menu:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left, top + 4)       -- above the bar
        else
            menu:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, bottom - 4)       -- below it
        end
    else
        if (left + right) / 2 < W / 2 then
            menu:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", right + 4, top)          -- right of the bar
        else
            menu:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", left - 4, top)          -- left of it
        end
    end
end

local function LayoutMenu()
    local pad = Pad()
    local cols = Trinkets.Get("cols")
    local n = #entries
    menu.title:SetText(menuOwner == 14 and L2("Bottom trinket (14)", "Berloque de baixo (14)")
        or L2("Top trinket (13)", "Berloque de cima (13)"))
    local headH = 16
    local w, h
    if n == 0 then
        menu.empty:SetText(L2("No other trinket in your bags.", "Nenhum outro berloque nas bolsas."))
        menu.empty:Show()
        w = math.max(170, math.ceil(menu.empty:GetStringWidth() or 0) + pad * 2)
        h = pad * 2 + headH + 16
    else
        menu.empty:Hide()
        local c = math.min(cols, n)
        local rows = math.ceil(n / cols)
        w = math.max(pad * 2 + c * ICON + (c - 1) * ICON_GAP, 120)
        h = pad * 2 + headH + rows * ICON + (rows - 1) * ICON_GAP
    end
    menu:SetSize(w, h)
    for i, e in ipairs(entries) do
        local b = MenuButton(i)
        b.entry = e
        b.icon:SetTexture(e.icon or UNKNOWN_ICON)
        local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", menu, "TOPLEFT", pad + col * (ICON + ICON_GAP), -(pad + headH + row * (ICON + ICON_GAP)))
        PaintEntry(b)
        b:Show()
    end
    for i = n + 1, #menuButtons do
        menuButtons[i].entry = nil
        menuButtons[i]:Hide()
    end
end

RefreshMenu = function()
    if not (menu and menu:IsShown() and menuOwner) then return end
    Scan(menuOwner)
    LayoutMenu()
end

local function RefreshMenuCooldowns()
    if not (menu and menu:IsShown()) then return end
    for _, b in ipairs(menuButtons) do
        if b.entry and b:IsShown() then
            local e = b.entry
            if e.inv then
                SetCooldown(b.cd, b.time, InvCooldown(e.inv))
            else
                SetCooldown(b.cd, b.time, BagCooldown(e.bag, e.slot))
            end
        end
    end
end

local function BuildMenu()
    if menu then return end
    local Skin = TRM.Skin
    if Skin and Skin.Panel then
        menu = Skin.Panel(nil, UIParent, 160, 60, 0.96)
        if menu.corners4 then
            for _, t in ipairs(menu.corners4) do t:SetSize(12, 12) end
        end
    else
        menu = CreateFrame("Frame", nil, UIParent)
        local bg = menu:CreateTexture(nil, "BACKGROUND")
        bg:SetTexture(FLAT)
        bg:SetAllPoints()
        bg:SetVertexColor(0.055, 0.056, 0.060, 0.96)
    end
    menu:SetFrameStrata("DIALOG")
    menu:SetClampedToScreen(true)
    menu:EnableMouse(true)
    menu:Hide()
    local pad = Pad()
    if Skin and Skin.RoleText then
        menu.title = Skin.RoleText(menu, "label")
        menu.empty = Skin.RoleText(menu, "meta")
    else
        menu.title = menu:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        menu.empty = menu:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    end
    menu.title:SetPoint("TOPLEFT", pad, -pad + 1)
    menu.title:SetWordWrap(false)
    menu.empty:SetPoint("TOPLEFT", pad, -pad - 18)
    menu.idle = 0
    menu:SetScript("OnUpdate", function(self, elapsed)
        local owner = menuOwner and slotBtn[menuOwner]
        if self:IsMouseOver() or (owner and owner:IsMouseOver()) then
            self.idle = 0
        else
            self.idle = self.idle + elapsed
            if self.idle >= CLOSE_AFTER then CloseMenu() end
        end
    end)
    menu:SetScript("OnHide", function() menuOwner = nil end)
end

OpenMenu = function(slot)
    if not bar or not Trinkets.Get("shown") then return end
    BuildMenu()
    menuOwner = slot
    menu:SetScale(Trinkets.Get("scale"))
    Scan(slot)
    LayoutMenu()
    PlaceMenu(slot)
    menu.idle = 0
    menu:Show()
end

CloseMenu = function()
    if menu and menu:IsShown() then
        menu:Hide()
        GameTooltip:Hide()
    end
end

-------------------------------------------------------------------------------
-- Combat queue, ready alert, auto-rotation (all out of combat for swaps)
-------------------------------------------------------------------------------
local function ProcessQueue()
    if not next(queue) then return end
    if InCombat() or Dead() or Casting() or CursorBusy() then return end
    local now = GetTime()
    if now < backoffUntil or now < busyUntil then return end
    for _, slot in ipairs(SLOTS) do
        local q = queue[slot]
        if q then
            local src = FindItem(q.id, slot)
            if not src then
                queue[slot] = nil
                TRM:Print(L2("Queued swap dropped (no longer in your bags): ", "Troca na fila descartada (não está mais nas bolsas): ") .. ItemText(q.link, q.id))
                RefreshSlot(slot)
            elseif src.here then
                queue[slot] = nil
                RefreshSlot(slot)
            else
                local ok, why = DoSwap(slot, src, true)
                if ok then
                    queue[slot] = nil
                    TRM:Print(L2("Combat over: equipped ", "Fim do combate: equipado ") .. ItemText(q.link, q.id)
                        .. " (" .. SlotWord(slot) .. ").")
                elseif why == "boe" or why == "moved" then
                    queue[slot] = nil
                    TRM:Print(Reason(why))
                end
                RefreshSlot(slot)
                return      -- one swap at a time: the items stay locked a moment
            end
        end
    end
end

local cdState = { [13] = {}, [14] = {} }

local function Alert(slot, id)
    TRM:Print(L2("Trinket ready: ", "Berloque pronto: ") .. ItemText(Str(GetInventoryItemLink("player", slot)), id))
    if Trinkets.Get("sound") and PlaySound then
        local kit = SOUNDKIT and (SOUNDKIT.RAID_WARNING or SOUNDKIT.READY_CHECK)
        if kit then pcall(PlaySound, kit, "Master") end
    end
end

local function ReadyCheck(slot)
    local st = cdState[slot]
    local id = WornID(slot)
    local active, _, _, secret = CooldownLeft(InvCooldown(slot))
    if secret then
        st.id, st.active = id, nil          -- unknown: no alert from a hidden cooldown
        return
    end
    if Trinkets.Get("alert") and id and st.id == id and st.active and not active then
        Alert(slot, id)
    end
    st.id, st.active = id, active
end

-- the first trinket of the list that is in the bags, soulbound and ready
local function FirstReady()
    local w13, w14 = WornID(13), WornID(14)
    for _, id in ipairs(Rotation()) do
        if id ~= w13 and id ~= w14 then
            for bag = 0, LAST_BAG do
                for s = 1, NumSlots(bag) do
                    local info = BagInfo(bag, s)
                    if info and info.id == id and not info.locked and BagBound(bag, s, info) == true then
                        local active, _, _, secret = CooldownLeft(BagCooldown(bag, s))
                        if not active and not secret then
                            return { bag = bag, slot = s, id = id, link = info.link, icon = info.icon }
                        end
                    end
                end
            end
        end
    end
    return nil
end

-- A worn trinket from the list whose own cooldown has more than 30 s left
-- (a trinket just equipped is locked 30 s, so swapping sooner gains nothing)
-- makes room for the first ready one from the list. Only list trinkets
-- rotate: a trinket you did not list is never taken off.
local function Rotate()
    if not Trinkets.Get("rotate") or #Rotation() == 0 then return end
    if next(queue) or InCombat() or Dead() or Casting() or CursorBusy() then return end
    if menu and menu:IsShown() then return end         -- the player is choosing
    local now = GetTime()
    if now < backoffUntil or now < busyUntil then return end
    for _, slot in ipairs(SLOTS) do
        local id = WornID(slot)
        if id and RotationIndex(id) then
            local active, left, dur, secret = CooldownLeft(InvCooldown(slot))
            if active and not secret and left > EQUIP_LOCK and dur > EQUIP_LOCK then
                local cand = FirstReady()
                if cand then
                    local link = Str(GetInventoryItemLink("player", slot))
                    local ok = DoSwap(slot, cand, true)
                    if ok then
                        TRM:Print(string.format(L2("Auto-rotation: %s out (%s left), %s in.", "Rodízio automático: sai %s (faltam %s), entra %s."),
                            ItemText(link, id), FormatLeft(left), ItemText(cand.link, cand.id)))
                    end
                    RefreshSlot(slot)
                    return
                end
            end
        end
    end
end

-------------------------------------------------------------------------------
-- Settings changes (Options, slash)
-------------------------------------------------------------------------------
local function ApplyAll()
    if not bar then return end
    if InCombatLockdown() then
        pendingLayout = true
        return
    end
    Layout()
    RefreshSlots()
end

function Trinkets.Set(key, v)
    Fill()
    local d = DB()
    if not d or DEFAULTS[key] == nil then return end
    if key == "hover" and not InList(HOVER_MODES, v) then return end
    if key == "click" and not InList(CLICK_MODES, v) then return end
    if key == "scale" then
        v = tonumber(v)
        if not v then return end
        v = math.max(0.5, math.min(2, v))
    elseif key == "cols" then
        v = math.floor(tonumber(v) or 0)
        if v < COLS_MIN or v > COLS_MAX then return end
    elseif type(DEFAULTS[key]) == "boolean" then
        v = v and true or false
    end
    d[key] = v
    if key == "shown" or key == "locked" or key == "scale" or key == "horizontal" then
        if InCombatLockdown() and bar then
            pendingLayout = true
            Say("The trinket bar changes when combat ends.", "A barra de berloques muda quando o combate acabar.")
        end
        CloseMenu()
        ApplyAll()
    elseif key == "cols" or key == "click" or key == "hover" then
        CloseMenu()
    end
end

function Trinkets.IsShown()
    return bar and Trinkets.Get("shown") and true or false
end

function Trinkets.Toggle()
    if not bar then
        TryBuild()
        if not bar then
            if InCombatLockdown() then
                Say("The trinket bar is built when combat ends.", "A barra de berloques é montada quando o combate acabar.")
            else
                Say("The trinket bar could not be built (see the error above); /trc trinket tries again.",
                    "A barra de berloques não pôde ser montada (veja o erro acima); /trc trinket tenta de novo.")
            end
            return
        end
    end
    local on = not Trinkets.Get("shown")
    Trinkets.Set("shown", on)          -- in combat it says it waits for the end of combat
    if InCombatLockdown() then
        return
    elseif on then
        Say("Trinket bar: shown.", "Barra de berloques: visível.")
    else
        Say("Trinket bar: hidden (its keys still work).", "Barra de berloques: escondida (as teclas continuam funcionando).")
    end
end

-- out of combat: default place and size
function Trinkets.Reset()
    local d = DB()
    if not d then return end
    d.point, d.x, d.y, d.scale = DEFAULTS.point, DEFAULTS.x, DEFAULTS.y, DEFAULTS.scale
    ApplyAll()
end

-- cancel every queued swap
function Trinkets.Cancel()
    local n = 0
    for _, s in ipairs(SLOTS) do
        if queue[s] then
            queue[s] = nil
            n = n + 1
            RefreshSlot(s)
        end
    end
    if n > 0 then
        Say("Queued trinket swaps cancelled.", "Trocas de berloque na fila canceladas.")
    else
        Say("No trinket swap is queued.", "Nenhuma troca de berloque na fila.")
    end
end

local function Help()
    TRM:Print(table.concat({
        L2("trinket bar commands:", "comandos da barra de berloques:"),
        L2("  /trc trinket - show or hide the bar", "  /trc trinket - mostra ou esconde a barra"),
        L2("  /trc trinket lock | unlock - lock it in place / allow dragging", "  /trc trinket lock | unlock - trava no lugar / permite arrastar"),
        L2("  /trc trinket scale <0.5-2> | reset - size / default place and size", "  /trc trinket scale <0.5-2> | reset - tamanho / lugar e tamanho padrão"),
        L2("  /trc trinket vertical | horizontal - layout", "  /trc trinket vertical | horizontal - disposição"),
        L2("  /trc trinket cancel - cancel queued swaps", "  /trc trinket cancel - cancela as trocas na fila"),
        L2("  /trc trinket rotate - auto-rotation on / off (Alt-click trinkets in the menu to list them)",
            "  /trc trinket rotate - rodízio automático liga / desliga (Alt + clique nos berloques do menu para listá-los)"),
    }, "\n"))
end

function Trinkets.Slash(rest)
    rest = strtrim(string.lower(rest or ""))
    local cmd, arg = rest:match("^(%S*)%s*(.-)$")
    Fill()
    if cmd == "" or cmd == "toggle" then
        Trinkets.Toggle()
    elseif cmd == "lock" then
        Trinkets.Set("locked", true)
        Say("Trinket bar: locked.", "Barra de berloques: travada.")
    elseif cmd == "unlock" then
        Trinkets.Set("locked", false)
        Say("Trinket bar: unlocked - drag the strip above it.", "Barra de berloques: destravada - arraste a faixa acima dela.")
    elseif cmd == "scale" then
        local v = tonumber(arg)
        if v then
            Trinkets.Set("scale", v)
            Say("Trinket bar scale: " .. Trinkets.Get("scale"), "Escala da barra de berloques: " .. Trinkets.Get("scale"))
        else
            Help()
        end
    elseif cmd == "reset" then
        Trinkets.Reset()
        Say("Trinket bar: back to the default place and size.", "Barra de berloques: de volta ao lugar e tamanho padrão.")
    elseif cmd == "vertical" or cmd == "horizontal" then
        Trinkets.Set("horizontal", cmd == "horizontal")
    elseif cmd == "cancel" then
        Trinkets.Cancel()
    elseif cmd == "rotate" or cmd == "rotation" then
        Trinkets.Set("rotate", not Trinkets.Get("rotate"))
        if Trinkets.Get("rotate") then
            Say("Trinket auto-rotation: on (out of combat only; Alt-click trinkets in the menu to list them).",
                "Rodízio automático de berloques: ligado (só fora de combate; Alt + clique nos berloques do menu para listá-los).")
        else
            Say("Trinket auto-rotation: off.", "Rodízio automático de berloques: desligado.")
        end
    else
        Help()
    end
end

-- "/trc trinket" and "/trm trinket": the /trc handler calls
-- SlashCmdList["TROLLREGENCOMPANION"] when it runs, so wrapping that entry
-- once here (Core.lua loaded before this file) serves both. Every other
-- command goes on to Core's handler unchanged.
do
    local base = SlashCmdList and SlashCmdList["TROLLREGENCOMPANION"]
    if type(base) == "function" then
        SlashCmdList["TROLLREGENCOMPANION"] = function(msg, ...)
            local cmd, rest = strtrim(string.lower(msg or "")):match("^(%S*)%s*(.-)$")
            if cmd == "trinket" or cmd == "trinkets" or cmd == "berloque" or cmd == "berloques" then
                Safe("trinket command", Trinkets.Slash, rest)
                return
            end
            return base(msg, ...)
        end
    end
end

-------------------------------------------------------------------------------
-- Options rows: Trinkets.BuildOptions(parent, y) -> the y under the last row.
-- Plain Blizzard check boxes and buttons, 16 px from the left; each row
-- reloads its value when the parent is shown.
-------------------------------------------------------------------------------
local function OptTip(frame, tip)
    frame:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(tip, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    frame:HookScript("OnLeave", GameTooltip_Hide)
end

local function NextIn(list, v)
    for i, x in ipairs(list) do
        if x == v then return list[i % #list + 1] end
    end
    return list[1]
end

function Trinkets.BuildOptions(parent, y)
    y = y or -16
    local X, CHECK_H, BUTTON_H = 16, 26, 30
    local rows = {}
    local function Check(key, label, tip)
        local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
        cb:SetSize(24, 24)
        cb:SetPoint("TOPLEFT", parent, "TOPLEFT", X, y)
        local fs = cb:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        fs:SetPoint("LEFT", cb, "RIGHT", 4, 0)
        fs:SetText(label)
        cb:SetScript("OnClick", function(self) Trinkets.Set(key, self:GetChecked() and true or false) end)
        OptTip(cb, tip)
        function cb:Load() self:SetChecked(Trinkets.Get(key) and true or false) end
        rows[#rows + 1] = cb
        y = y - CHECK_H
    end
    -- a button that steps through the values; its label names the current one
    local function Cycle(key, values, text, tip)
        local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
        b:SetHeight(22)
        b:SetPoint("TOPLEFT", parent, "TOPLEFT", X + 4, y - 2)
        function b:Load()
            self:SetText(text(Trinkets.Get(key)))
            local fs = self:GetFontString()
            self:SetWidth(math.max(200, math.ceil(fs and fs:GetStringWidth() or 0) + 28))
        end
        b:SetScript("OnClick", function(self)
            Trinkets.Set(key, NextIn(values, Trinkets.Get(key)))
            self:Load()
        end)
        OptTip(b, tip)
        rows[#rows + 1] = b
        y = y - BUTTON_H
    end
    Check("shown", L2("Show the trinket bar", "Mostrar a barra de berloques"),
        L2("Two buttons for your trinket slots (13 top, 14 bottom): click to use, hover for your other trinkets. Hidden, their keys still work.",
            "Dois botões para os espaços de berloque (13 em cima, 14 embaixo): clique para usar, passe o mouse para ver os outros berloques. Escondida, as teclas continuam funcionando."))
    Check("locked", L2("Lock the trinket bar", "Travar a barra de berloques"),
        L2("Unlocked, a strip above the bar lets you drag it (out of combat).",
            "Destravada, uma faixa acima da barra permite arrastá-la (fora de combate)."))
    Check("horizontal", L2("Horizontal (off: vertical)", "Horizontal (desligado: vertical)"),
        L2("The two slots side by side, or one above the other. Changes out of combat.",
            "Os dois espaços lado a lado, ou um sobre o outro. Muda fora de combate."))
    Check("alert", L2("Say when a trinket is ready", "Avisar quando um berloque ficar pronto"),
        L2("A chat line when the cooldown of a worn trinket ends.", "Uma linha no chat quando a recarga de um berloque equipado termina."))
    Check("sound", L2("Ready alert sound", "Som do aviso de pronto"),
        L2("Also plays a sound with the ready line.", "Também toca um som junto com a linha de pronto."))
    Check("rotate", L2("Auto-rotation (out of combat)", "Rodízio automático (fora de combate)"),
        L2("When a listed trinket you wear has more than 30 s of cooldown left, swaps in the first ready one from your list. Alt-click trinkets in the menu to list them. Never in combat, while casting or dead; only soulbound trinkets.",
            "Quando um berloque da lista que você usa tem mais de 30 s de recarga, troca pelo primeiro pronto da sua lista. Alt + clique nos berloques do menu para listá-los. Nunca em combate, lançando ou morto; só berloques vinculados."))
    Cycle("hover", HOVER_MODES, function(v)
        local name = (v == "shift" and L2("Shift + hover", "Shift + passar o mouse"))
            or (v == "right" and L2("Right-click", "Botão direito")) or L2("Hover", "Passar o mouse")
        return L2("Menu opens on: ", "Menu abre com: ") .. name
    end, L2("How the trinket menu opens from a slot. Click to change.", "Como o menu de berloques abre a partir de um espaço. Clique para mudar."))
    Cycle("click", CLICK_MODES, function(v)
        if v == "split" then return L2("Menu click: left = 13, right = 14", "Clique no menu: esquerdo = 13, direito = 14") end
        return L2("Menu click: the slot you opened it from", "Clique no menu: o espaço de onde ele abriu")
    end, L2("Which slot a click in the menu equips into. Click to change.", "Em qual espaço um clique no menu equipa. Clique para mudar."))
    Cycle("cols", { 2, 3, 4, 5, 6, 7, 8 }, function(v)
        return L2("Menu columns: ", "Colunas do menu: ") .. tostring(v)
    end, L2("How many trinkets per row in the menu. Click to change.", "Quantos berloques por linha no menu. Clique para mudar."))
    Cycle("scale", SCALES, function(v)
        return L2("Bar size: ", "Tamanho da barra: ") .. string.format("%d%%", math.floor(v * 100 + 0.5))
    end, L2("The size of the bar and its menu. Changes out of combat. Click to change.",
        "O tamanho da barra e do menu. Muda fora de combate. Clique para mudar."))
    local reset = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    reset:SetSize(200, 22)
    reset:SetPoint("TOPLEFT", parent, "TOPLEFT", X + 4, y - 2)
    reset:SetText(L2("Reset the bar's place and size", "Voltar o lugar e o tamanho da barra"))
    local rfs = reset:GetFontString()
    reset:SetWidth(math.max(200, math.ceil(rfs and rfs:GetStringWidth() or 0) + 28))
    reset:SetScript("OnClick", function()
        Trinkets.Reset()
        for _, r in ipairs(rows) do r:Load() end
    end)
    y = y - BUTTON_H
    local function LoadAll() for _, r in ipairs(rows) do r:Load() end end
    parent:HookScript("OnShow", LoadAll)
    LoadAll()
    return y
end

-------------------------------------------------------------------------------
-- Key binding rows (Blizzard's Keybindings page reads these). The rows
-- themselves are in Bindings.xml; the header BINDING_HEADER_TROLLREGEN is
-- set by Markers.lua.
-------------------------------------------------------------------------------
local function LB(en, pt)
    local usePt
    if TRM.db and TRM.db.lang then
        usePt = TRM.db.lang == "pt"
    else
        usePt = GetLocale and GetLocale() == "ptBR"
    end
    return usePt and pt or en
end

local function SetBindingLabels()
    _G["BINDING_NAME_CLICK " .. SLOT_NAME[13] .. ":LeftButton"] = LB("Use top trinket (slot 13)", "Usar berloque de cima (espaço 13)")
    _G["BINDING_NAME_CLICK " .. SLOT_NAME[14] .. ":LeftButton"] = LB("Use bottom trinket (slot 14)", "Usar berloque de baixo (espaço 14)")
end
SetBindingLabels()

-------------------------------------------------------------------------------
-- Events
-------------------------------------------------------------------------------
local ev = CreateFrame("Frame")
Trinkets.frame = ev
local started
local tick, rotateTick = 0, 0

local function Start()
    if started then return end
    started = true
    Fill()
    SetBindingLabels()
    for _, e in ipairs({ "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "PLAYER_EQUIPMENT_CHANGED",
        "BAG_UPDATE_DELAYED", "MODIFIER_STATE_CHANGED", "EQUIP_BIND_CONFIRM", "EQUIP_BIND_TRADEABLE_CONFIRM",
        "EQUIP_BIND_REFUNDABLE_CONFIRM" }) do
        pcall(ev.RegisterEvent, ev, e)
    end
    TryBuild()
    for _, s in ipairs(SLOTS) do
        cdState[s].id = WornID(s)
        cdState[s].active = (CooldownLeft(InvCooldown(s)))
    end
end

ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function(_, event, arg1)
    if event == "PLAYER_LOGIN" then
        Safe("trinket menu", Start)
    elseif event == "PLAYER_REGEN_ENABLED" then
        if pendingBuild then TryBuild() end
        if pendingLayout and bar then
            Safe("trinket bar", Layout)
            RefreshSlots()
        end
        Safe("trinket queue", ProcessQueue)
    elseif event == "PLAYER_REGEN_DISABLED" then
        StopMoving()             -- the last moment before the lockdown
    elseif event == "PLAYER_EQUIPMENT_CHANGED" then
        if arg1 == 13 or arg1 == 14 or arg1 == nil then
            RefreshSlots()
            if RefreshMenu then Safe("trinket menu", RefreshMenu) end
        end
    elseif event == "BAG_UPDATE_DELAYED" then
        if RefreshMenu then Safe("trinket menu", RefreshMenu) end
    elseif event == "MODIFIER_STATE_CHANGED" then
        if hoverSlot and Trinkets.Get("hover") == "shift" and IsShiftKeyDown() then
            if not (menu and menu:IsShown() and menuOwner == hoverSlot) then OpenMenu(hoverSlot) end
        end
    else
        bindPromptAt = GetTime()          -- the game asks the player to bind an item
    end
end)

local function Tick()
    if bar then RefreshSlots() end
    for _, s in ipairs(SLOTS) do ReadyCheck(s) end
    RefreshMenuCooldowns()
end

ev:SetScript("OnUpdate", function(_, elapsed)
    if not started then return end
    tick = tick + elapsed
    if tick < TICK then return end
    rotateTick = rotateTick + tick
    tick = 0
    Safe("trinket cooldowns", Tick)
    if next(queue) then Safe("trinket queue", ProcessQueue) end
    if rotateTick >= ROTATE_EVERY then
        rotateTick = 0
        Safe("trinket rotation", Rotate)
    end
end)

TRM.loadedFiles = TRM.loadedFiles or {}
TRM.loadedFiles["TrinketMenu.lua"] = true
