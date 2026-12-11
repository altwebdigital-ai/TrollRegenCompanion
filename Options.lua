-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local TRM = select(2, ...)

-- The add-on's pages in the game's options (Options -> AddOns -> Troll Warrior
-- Companion): General, Appearance, Gear list, Weapons and armor, Stat weights,
-- Tank weights, Display, Quality of life, plus the trinket menu and the
-- minimap button bag. The Auction house page left in 1.9.5 (Spirit Watch owns
-- it now). A page loads its values every time it opens, so a slash command or
-- a Companion window that changed a setting never leaves it showing old ones.
--
-- Layout, since 2.5.0 (docs/LAYOUT.md, the Options pages section):
--   * the widgets stay the game's own (check boxes, panel buttons, input
--     boxes), as the options panel is Blizzard's ground; only the spacing
--     follows the Companion;
--   * builders only queue items on a page (header, note, check, number,
--     buttons, grids, custom pieces). Relayout walks that queue from the top on
--     every show or resize, so placement comes from what is really there (the
--     measured description, which wraps in Portuguese, and the canvas width),
--     never from a fixed y;
--   * content begins 12 below the description: y = -(50 + its height + 12);
--   * a header has 16 of air above it (not on the first item) and 8 below;
--     rows are 26 for a check, 28 for a number, 30 for buttons, and a note is
--     as tall as its wrapped text, 16 at least;
--   * a number's label column is max(190, text width + 12), for longer PT text;
--   * check grids use 3 columns of 210 on a canvas 660+ wide when the labels
--     fit, else 2 of 300, else 1; the theme cards go 3 x 210 or 2 the same way;
--   * a page taller than its canvas scrolls on the mouse wheel, with a slim
--     marker on the right edge showing the position.
-- Titles, descriptions and notes use the Companion's type roles (section, meta,
-- hint through Skin.RoleText) and are recoloured on every show, so a theme
-- chosen on the Appearance page applies here straight away.

local pages = {}
-- (2.5.7) pages is public so TRM:MemReport can count the frames
local Options = { pages = pages }
TRM.Options = Options
local ORDER = { "general", "appearance", "gearlist", "weapons", "weights", "specweights", "display", "qol", "trinkets", "mmbuttons" }
local category

local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

local function Changed()
    TRM.gearIndex = nil
    if TRM.TankBis then TRM.TankBis:Reset() end     -- (2.1.0) mail / leather caps, level estimate
    if TRM.RefreshBook then TRM:RefreshBook() end   -- the Companion's lists follow at once
end

-- Every control of a page reads its value again (shown, clicked, reset).
local function ReloadPage(p)
    for _, control in ipairs(p.controls) do
        if control.Load then control:Load() end
    end
end

-- What a number box shows: 3 stays "3", anything else gets two decimals.
local function ShowNumber(v)
    if type(v) ~= "number" then return "0" end
    if v == math.floor(v) and math.abs(v) < 1e15 then return string.format("%d", v) end
    return string.format("%.2f", v)
end

-- What the player typed, as a number. A decimal comma reads like a dot, so
-- "0,5" (how Portuguese writes it) is 0.5. Anything else unreadable: nil.
local function ReadNumber(text)
    if type(text) ~= "string" then return nil end
    return tonumber((text:gsub(",", ".")))
end

-- measures (docs/LAYOUT.md, Options pages)
local X = 16                -- left edge of every row
local X_NUM = 20            -- a number's label: lines up with the check box art
local HEAD_ABOVE, HEAD_BELOW = 16, 8
local CHECK_ROW, NUMBER_ROW, BUTTON_ROW, NOTE_MIN = 26, 28, 30, 16
local GAP = 8               -- between buttons on one row; air before a separate control
local GAP_S = 4             -- a control that belongs to the row just above
local FALLBACK_W = 640      -- before the canvas has given the page a width

-- A text in one of the Companion's type roles (falls back to a plain game font).
local function RoleFS(parent, role, font, justify)
    local S = TRM.Skin
    local fs
    if S and S.RoleText then
        fs = S.RoleText(parent, role, justify)
    else
        fs = parent:CreateFontString(nil, "ARTWORK", font)
        if justify then fs:SetJustifyH(justify) end
    end
    fs.optRole = role
    return fs
end

-- the theme may have changed since the page was built: colour the role texts again
local function Recolour(fs)
    local S = TRM.Skin
    local r = S and S.ROLES and fs.optRole and S.ROLES[fs.optRole]
    local c = r and S[r[2]]
    if c then fs:SetTextColor(c[1], c[2], c[3]) end
end

local function PageW(p)
    local w = (p.scroll and p.scroll:GetWidth()) or p:GetWidth() or 0
    if w < 10 then w = FALLBACK_W end
    return w
end

local function Add(p, item)
    p.items[#p.items + 1] = item
    return item
end

-- A Blizzard panel button as wide as its text needs (PT runs longer), at least w.
local function FitPanelButton(b, w)
    local fs = b.GetFontString and b:GetFontString()
    local tw = fs and math.ceil(fs:GetStringWidth() or 0) or 0
    b:SetWidth(math.max(w or 0, tw + 24))
    return b:GetWidth()
end

local Relayout

local ROOT_NAME = "Troll Warrior Companion"
local LOGO = "Interface\\AddOns\\TrollRegenCompanion\\Art\\Logo"

local function NewPage(key, name, desc, isChild)
    local p = CreateFrame("Frame")
    -- what the builders below fill in: queued layout items, controls that
    -- reload their value, and role texts that follow the theme
    p.items, p.controls, p.roleTexts = {}, {}, {}
    p.name = name
    if isChild then p.parent = ROOT_NAME end     -- the legacy panel nests by this name
    -- everything sits on a scroll child, so a long page scrolls inside the canvas
    p.scroll = CreateFrame("ScrollFrame", nil, p)
    p.scroll:SetPoint("TOPLEFT", 0, 0)
    p.scroll:SetPoint("BOTTOMRIGHT", 0, 0)
    p.body = CreateFrame("Frame", nil, p.scroll)
    p.body:SetSize(FALLBACK_W, 400)
    p.scroll:SetScrollChild(p.body)
    p.scroll:EnableMouseWheel(true)
    p.scroll:SetScript("OnMouseWheel", function(self, delta)
        local range = self:GetVerticalScrollRange() or 0
        local v = math.max(0, math.min(range, (self:GetVerticalScroll() or 0) - delta * 40))
        self:SetVerticalScroll(v)
        p:UpdateThumb()
    end)
    -- a thin marker on the right edge while the page is taller than the canvas
    p.thumb = p:CreateTexture(nil, "OVERLAY")
    p.thumb:SetTexture("Interface\\Buttons\\WHITE8X8")
    p.thumb:SetWidth(2)
    p.thumb:Hide()
    function p:UpdateThumb()
        local range = self.scroll:GetVerticalScrollRange() or 0
        local h = self.scroll:GetHeight() or 0
        if range <= 0 or h <= 0 then
            self.thumb:Hide()
            return
        end
        local S = TRM.Skin
        local c = (S and S.BEIGE) or { 0.86, 0.79, 0.63 }
        self.thumb:SetVertexColor(c[1], c[2], c[3], 0.55)
        local th = math.max(16, h * h / (h + range))
        self.thumb:SetHeight(th)
        self.thumb:ClearAllPoints()
        self.thumb:SetPoint("TOPRIGHT", self, "TOPRIGHT", -2, -(h - th) * ((self.scroll:GetVerticalScroll() or 0) / range))
        self.thumb:Show()
    end

    -- the page head: the logo, and beside it the page name (a sub-page shows
    -- its place under the add-on, like a breadcrumb)
    local body = p.body
    local logo = body:CreateTexture(nil, "ARTWORK")
    logo:SetTexture(LOGO)
    logo:SetPoint("TOPLEFT", 14, -12)
    logo:SetSize(30, 30)
    local heading = name
    if isChild then heading = ROOT_NAME .. "  |cffa99b82>|r  " .. name end
    local title = body:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetText(heading)
    title:SetPoint("LEFT", logo, "RIGHT", 8, 0)
    -- the description: measured on each layout (it wraps in Portuguese)
    p.sub = RoleFS(body, "meta", "GameFontHighlightSmall", "LEFT")
    p.sub:SetPoint("TOPLEFT", logo, "BOTTOMLEFT", 2, -8)
    p.sub:SetText(desc .. "  " .. L2("Point at a setting for details.", "Aponte para uma opção para ver detalhes."))
    p.roleTexts[#p.roleTexts + 1] = p.sub
    p:SetScript("OnShow", function(self)
        Relayout(self)
        ReloadPage(self)
    end)
    p.scroll:SetScript("OnSizeChanged", function() Relayout(p) end)
    pages[key] = p
    return p
end

local function Header(p, text)
    local fs = RoleFS(p.body, "section", "GameFontNormal")
    fs:SetText(text)
    p.roleTexts[#p.roleTexts + 1] = fs
    Add(p, { kind = "header", fs = fs })
    return fs
end

local function Note(p, text)
    local fs = RoleFS(p.body, "hint", "GameFontDisableSmall", "LEFT")
    fs:SetText(text)
    p.roleTexts[#p.roleTexts + 1] = fs
    Add(p, { kind = "note", fs = fs })
    return fs
end

-- Hover help. The text is kept on the control (optTip) and two shared
-- handlers are hooked on, once per control, so whatever enter / leave
-- scripts the control already has keep running. No text: no help.
local function ShowOptTip(self)
    local tt = GameTooltip
    tt:SetOwner(self, "ANCHOR_RIGHT")
    tt:SetText(self.optTip, 1, 1, 1, 1, true)
    tt:Show()
end
local function HideOptTip() GameTooltip:Hide() end

local function Tip(control, text)
    if not text or text == "" then return end
    if not control.optTip then
        control:HookScript("OnEnter", ShowOptTip)
        control:HookScript("OnLeave", HideOptTip)
    end
    control.optTip = text
end

-- After any edit on a page: the Companion's derived data is rebuilt and every
-- control on the page reads its value again (so dependent boxes grey at once).
local function Edited(p)
    Changed()
    ReloadPage(p)
end

-- A check box and its label (not placed: an item or a grid places it).
-- enabled: optional function; off greys the box and its label.
local function MakeCheck(p, label, tip, get, set, enabled)
    local cb = CreateFrame("CheckButton", nil, p.body, "UICheckButtonTemplate")
    cb:SetSize(24, 24)
    cb:SetScript("OnClick", function(self)
        set(not not self:GetChecked())
        Edited(p)
    end)
    Tip(cb, tip)
    cb.labelText = cb:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    cb.labelText:SetText(label)
    cb.labelText:SetPoint("LEFT", cb, "RIGHT", 4, 0)
    function cb:Load()
        self:SetChecked(get() and true or false)
        local usable = true
        if enabled then usable = enabled() and true or false end
        if self.SetEnabled then
            self:SetEnabled(usable)
        elseif usable then
            self:Enable()
        else
            self:Disable()
        end
        local shade = usable and 1 or 0.5
        self.labelText:SetTextColor(shade, shade, shade)
    end
    -- the width it needs: box 24 + 4 + its label
    function cb:NeedW() return 28 + math.ceil(self.labelText:GetStringWidth() or 0) end
    p.controls[#p.controls + 1] = cb
    return cb
end

-- Checkbox on its own row.
local function Check(p, label, tip, get, set, enabled)
    local cb = MakeCheck(p, label, tip, get, set, enabled)
    Add(p, { kind = "check", cb = cb })
    return cb
end

-- Number box with a label (not placed). Enter (or clicking away) saves it.
-- opts: labelW (the narrowest label column), enabled (function).
local function MakeNumber(p, label, tip, get, set, opts)
    opts = opts or {}
    local fs = p.body:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    fs:SetText(label)
    local box = CreateFrame("EditBox", nil, p.body, "InputBoxTemplate")
    box:SetSize(62, 20)
    box:SetAutoFocus(false)
    box.label = fs
    box.minLabelW = opts.labelW or 190
    Tip(box, tip)
    -- the box always ends up showing what is stored (clamped, or the old value
    -- when the text was not a number)
    local function ShowStored(self) self:SetText(ShowNumber(get())) end
    local function Commit(self)
        local text = self:GetText()
        local stored = get()
        -- untouched text: nothing to save (a stored 0.333 is not cut to 0.33)
        if type(stored) == "number" and text == ShowNumber(stored) then return end
        local typed = ReadNumber(text)
        if typed and (type(stored) ~= "number" or typed ~= stored) then
            set(typed)
            Changed()
        end
        ShowStored(self)
    end
    box:SetScript("OnEnterPressed", function(self)
        Commit(self)
        self:ClearFocus()
    end)
    box:SetScript("OnEscapePressed", function(self)
        ShowStored(self)
        self:ClearFocus()
    end)
    box:HookScript("OnEditFocusLost", Commit)       -- clicking away, Tab, the page closing
    function box:Load()
        if not self:HasFocus() then ShowStored(self) end   -- never under the player's typing
        if opts.enabled then
            local on = opts.enabled() and true or false
            if self.SetEnabled then
                self:SetEnabled(on)
            elseif on and self.Enable then
                self:Enable()
            elseif not on and self.Disable then
                self:Disable()
            end
            self:SetAlpha(on and 1 or 0.6)
            self.label:SetTextColor(on and 1 or 0.5, on and 1 or 0.5, on and 1 or 0.5)
        end
    end
    -- label column: at least minLabelW, else its text + 12 (never into the box)
    function box:LabelW() return math.max(self.minLabelW, math.ceil(self.label:GetStringWidth() or 0) + 12) end
    function box:Place(x, top, labelW)
        self.label:ClearAllPoints()
        self.label:SetPoint("TOPLEFT", p.body, "TOPLEFT", x, top - 5)
        self:ClearAllPoints()
        self:SetPoint("TOPLEFT", p.body, "TOPLEFT", x + (labelW or self:LabelW()), top - 1)
    end
    p.controls[#p.controls + 1] = box
    return box
end

local function Number(p, label, tip, get, set, opts)
    local box = MakeNumber(p, label, tip, get, set, opts)
    Add(p, { kind = "number", box = box })
    return box
end

-- One click handler for every panel button: the button's own action, then
-- the page catches up.
local function PanelButtonClick(self)
    self.optAction()
    Edited(self.optPage)
end

-- A Blizzard panel button (not placed). Its width follows its text, w at least.
local function MakeButton(p, label, w, onClick, tip)
    local b = CreateFrame("Button", nil, p.body, "UIPanelButtonTemplate")
    b.optPage, b.optAction, b.minW = p, onClick, w
    b:SetScript("OnClick", PanelButtonClick)
    Tip(b, tip)
    b:SetText(label)
    b:SetSize(w, 22)
    return b
end

-- One button on its own row.
local function Button(p, label, w, onClick, tip)
    local b = MakeButton(p, label, w, onClick, tip)
    Add(p, { kind = "buttons", list = { b } })
    return b
end

-- Several buttons on one row, GAP apart.
local function ButtonRow(p, list)
    Add(p, { kind = "buttons", list = list })
end

-- Check boxes in columns: make(def) returns a MakeCheck box. maxCols: 3 or 2.
local function Grid(p, defs, maxCols, make)
    local cells = {}
    for i, d in ipairs(defs) do cells[i] = make(d) end
    Add(p, { kind = "grid", cells = cells, maxCols = maxCols or 3 })
end

-- Number boxes in up to two columns (stat weights). cells: MakeNumber boxes.
local function NumGrid(p, cells, maxCols)
    Add(p, { kind = "numgrid", cells = cells, maxCols = maxCols or 2 })
end

local function Space(p, h)
    Add(p, { kind = "space", h = h })
end

-- place(W, y) -> the y under what it placed
local function Custom(p, place)
    Add(p, { kind = "custom", place = place })
end

-- Columns for a check grid: 3 x 210 only on a canvas >= 660 wide, else
-- 2 (300 each, less on a narrow canvas), else 1; never narrower than the
-- widest label needs (need). Returns the count and the column width.
local function ColumnsFor(W, avail, maxCols, need)
    if maxCols >= 3 and W >= 660 and 3 * math.max(210, need) <= avail then return 3, math.max(210, need) end
    if maxCols >= 2 then
        local w = math.max(need, math.min(300, math.floor(avail / 2)))
        if 2 * w <= avail then return 2, w end
    end
    return 1, avail
end

function Relayout(p)
    local W = PageW(p)
    local body = p.body
    local avail = W - 2 * X
    body:SetWidth(W)
    for _, fs in ipairs(p.roleTexts) do Recolour(fs) end
    p.sub:SetWidth(avail)
    local y = -(50 + math.ceil(p.sub:GetStringHeight() or 12) + 12)
    for i, it in ipairs(p.items) do
        local k = it.kind
        if k == "header" then
            if i > 1 then y = y - HEAD_ABOVE end
            it.fs:ClearAllPoints()
            it.fs:SetPoint("TOPLEFT", body, "TOPLEFT", X, y)
            y = y - math.ceil(it.fs:GetStringHeight() or 13) - HEAD_BELOW
        elseif k == "note" then
            it.fs:ClearAllPoints()
            it.fs:SetPoint("TOPLEFT", body, "TOPLEFT", X, y)
            it.fs:SetWidth(avail)
            y = y - math.max(NOTE_MIN, math.ceil(it.fs:GetStringHeight() or 12) + 4)
        elseif k == "check" then
            it.cb:ClearAllPoints()
            it.cb:SetPoint("TOPLEFT", body, "TOPLEFT", X, y)
            y = y - CHECK_ROW
        elseif k == "number" then
            it.box:Place(X_NUM, y)
            y = y - NUMBER_ROW
        elseif k == "buttons" then
            local x = X
            for _, b in ipairs(it.list) do
                local w = FitPanelButton(b, b.minW)
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT", body, "TOPLEFT", x, y)
                x = x + w + GAP
            end
            y = y - BUTTON_ROW
        elseif k == "grid" then
            local need = 0
            for _, cb in ipairs(it.cells) do need = math.max(need, cb:NeedW() + 16) end
            local cols, colW = ColumnsFor(W, avail, it.maxCols, need)
            for n, cb in ipairs(it.cells) do
                local col, row = (n - 1) % cols, math.floor((n - 1) / cols)
                cb:ClearAllPoints()
                cb:SetPoint("TOPLEFT", body, "TOPLEFT", X + col * colW, y - row * CHECK_ROW)
            end
            y = y - math.ceil(#it.cells / cols) * CHECK_ROW
        elseif k == "numgrid" then
            local labelW = 0
            for _, box in ipairs(it.cells) do labelW = math.max(labelW, box:LabelW()) end
            local cellW = labelW + 62 + 2 * GAP + 16      -- label | box 62 | air before the next column
            local cols, colW = 1, avail
            if it.maxCols >= 2 then
                local w = math.max(cellW, math.min(300, math.floor(avail / 2)))
                if 2 * w <= avail then cols, colW = 2, w end
            end
            for n, box in ipairs(it.cells) do
                local col, row = (n - 1) % cols, math.floor((n - 1) / cols)
                box:Place(X_NUM + col * colW, y - row * NUMBER_ROW, labelW)
            end
            y = y - math.ceil(#it.cells / cols) * NUMBER_ROW
        elseif k == "space" then
            y = y - it.h
        elseif k == "custom" then
            y = it.place(W, y)
        end
    end
    -- the scroll child is as tall as the content (16 of air under it), at least the canvas
    local h = p.scroll:GetHeight() or 0
    body:SetHeight(math.max(-y + 16, h, 1))
    if p.scroll.UpdateScrollChildRect then p.scroll:UpdateScrollChildRect() end
    local range = p.scroll:GetVerticalScrollRange() or 0
    if (p.scroll:GetVerticalScroll() or 0) > range then p.scroll:SetVerticalScroll(range) end
    p:UpdateThumb()
end

-- v held inside lo..hi (an out-of-range number lands on the nearer end).
local function Clamp(v, lo, hi)
    local kept = hi
    if v < hi then kept = v end
    if kept > lo then return kept end
    return lo
end

-- The per-character gear rules table (allowed types, level caps, filters).
local Gear = function() return TRM:GearSettings() end

-- Controls bound straight to one key of TRM.db. after(v), when given, runs
-- once the new value is stored (to redraw whatever shows it).
local function DbCheck(p, label, tip, key, after)
    return Check(p, label, tip,
        function() return TRM.db[key] end,
        function(v)
            TRM.db[key] = v
            if after then after(v) end
        end)
end

-- A number read as `default` while the key is unset, saved clamped to lo..hi.
local function DbNumber(p, label, tip, key, default, lo, hi, after)
    return Number(p, label, tip,
        function() return TRM.db[key] or default end,
        function(v)
            TRM.db[key] = Clamp(v, lo, hi)
            if after then after(v) end
        end)
end

local function Relaid() TRM:ApplyLayout() end

-------------------------------------------------------------------------------
-- Pages
-------------------------------------------------------------------------------
local function BuildGeneral()
    local p = NewPage("general", "Troll Warrior Companion", L2("Helps Troll warriors who stack Spirit on WoW Forever.", "Ajuda guerreiros Troll que acumulam Espírito no WoW Forever."))
    Button(p, L2("Open Troll Warrior Companion", "Abrir o Troll Warrior Companion"), 240, function()
        Options.reopenTab = nil            -- (1.9.5) we are going to the Companion ourselves
        if SettingsPanel and SettingsPanel:IsShown() then pcall(HideUIPanel, SettingsPanel) end
        TRM:OpenBook(nil, true)            -- (2.5.0) on the tab you used last
    end, L2("Opens on the tab you used last.", "Abre na última aba que você usou."))

    -- (1.8.6) the language, here too (it was only on the regen window's pill)
    Header(p, L2("Language", "Idioma"))
    Note(p, L2("Windows switch at once; these Options pages after /reload. Also: /trm lang",
        "As janelas mudam na hora; estas Opções depois de /reload. Também: /trm lang"))
    ButtonRow(p, {
        MakeButton(p, "English", 140, function() TRM:SetLanguage("en") end),
        MakeButton(p, "Português", 140, function() TRM:SetLanguage("pt") end),
    })

    Header(p, L2("Regen window", "Janela de regeneração"))
    DbCheck(p, L2("Regen window on screen", "Janela de regeneração na tela"), L2("Shows the small movable window with your regen in and out of combat. Slash command: /trm", "Mostra a janelinha móvel com a sua regeneração em combate e fora dele. Comando: /trm"),
        "hudShown", function(v) if TRM.hud then TRM.hud:SetShown(v) end end)
    DbCheck(p, L2("Keep it where it is (no dragging)", "Manter no lugar (sem arrastar)"), L2("On: the window can't be moved with the mouse.", "Ligado: a janela não pode ser movida com o mouse."),
        "locked", Relaid)
    DbNumber(p, L2("Window size (0.5 to 2)", "Tamanho da janela (0,5 a 2)"), L2("1 is normal size; 2 is twice as big.", "1 é o tamanho normal; 2 é o dobro."),
        "scale", 1, 0.5, 2, Relaid)
    DbNumber(p, L2("Background strength (0.2 to 1)", "Intensidade do fundo (0,2 a 1)"), L2("Lower numbers make the background more transparent.", "Números menores deixam o fundo mais transparente."),
        "alpha", 0.85, 0.2, 1, Relaid)

    Header(p, L2("Hide during combat", "Esconder durante o combate"))
    Note(p, L2("Ticked parts of the regen window collapse while you are fighting and reopen once combat is over.", "As partes marcadas da janela de regeneração se fecham enquanto você luta e reabrem quando o combate termina."))
    local foldDefs = {}
    for _, d in ipairs(TRM.HUD_SECTIONS or {}) do foldDefs[#foldDefs + 1] = d end
    foldDefs[#foldDefs + 1] = { key = "solo", label = L2("Ready-to-solo line", "Linha de solo pronto"), raw = true }   -- (1.9.5)
    Grid(p, foldDefs, 3, function(s)
        return MakeCheck(p, s.raw and s.label or TRM.Translate(s.label), L2("Collapsed during combat, shown again afterwards.", "Fechado durante o combate, volta a aparecer depois."),
            function() return TRM:CombatCollapse(s.key) end,
            function(v) TRM:SetCombatCollapse(s.key, v) end)
    end)

    Header(p, L2("Buffs, fight log and regen math", "Buffs, registro de lutas e cálculo de regeneração"))
    DbCheck(p, L2("Include optional buff types", "Incluir tipos opcionais de buff"), L2("Adds the less common buff types to the Buffs tab and to the icon row. Slash command: /trm optional", "Soma os tipos de buff menos comuns à aba Buffs e à fileira de ícones. Comando: /trm optional"),
        "showOptional", function() TRM:MarkBuffsDirty() end)
    DbNumber(p, L2("Minimum fight length to log (seconds)", "Duração mínima da luta para registrar (segundos)"), L2("Shorter fights are left out of the pull history.", "Lutas mais curtas ficam fora do histórico de lutas."),
        "minPullSeconds", 3, 0, 120)
    DbNumber(p, L2("Troll Regeneration multiplier", "Multiplicador da Regeneração Troll"), L2("How much the Troll racial Regeneration raises Spirit regen (guide value 1.2). Every regen number follows it.", "Quanto a Regeneração racial Troll aumenta a regeneração de Espírito (valor do guia: 1,2). Todos os números de regeneração seguem este valor."),   -- (1.9.4)
        "trollBonus", nil, 0, 5)
    DbNumber(p, L2("Share kept in combat", "Parte mantida em combate"), L2("Part of Spirit regen that still works while fighting (guide value 0.2). Every regen number follows it.", "Parte da regeneração de Espírito que continua durante a luta (valor do guia: 0,2). Todos os números de regeneração seguem este valor."),   -- (1.9.4)
        "combatFraction", nil, 0, 1)
end

local function BuildGearList()
    local p = NewPage("gearlist", L2("Gear list", "Lista de equipamento"), L2("Rules the Gear finder and BiS Set tabs use to pick items.", "Regras que as abas Achar equipamento e Melhor conjunto usam para escolher itens."), true)
    Check(p, L2("Guess quest reward levels", "Adivinhar o nível das recompensas de missão"),
        L2("A reward with no level requirement is placed about 6 levels below its item level, near the quest's own level (for example Amberglow Talisman, item level 44, lists at ~38). Off: it lists at its item level.",
            "Uma recompensa sem nível exigido fica cerca de 6 níveis abaixo do nível do item, perto do nível da própria missão (por exemplo Amberglow Talisman, nível de item 44, aparece em ~38). Desligado: aparece no nível do item."),
        function() return TRM.db.estimateQuestLevel ~= false end,
        function(v) TRM.db.estimateQuestLevel = v end)
    Check(p, L2("Show Spirit suffixes (of the Whale, of the Boar)", "Mostrar sufixos de Espírito (of the Whale, of the Boar)"),
        L2("In the gear tab and the BiS slot tooltips: which random suffixes add Spirit, and how much per slot at your level.", "Na aba de equipamento e nas dicas dos espaços do Melhor conjunto: quais sufixos aleatórios somam Espírito, e quanto por espaço no seu nível."),
        function() return TRM.db.showSuffixHints ~= false end,
        function(v) TRM.db.showSuffixHints = v end)
    Check(p, L2("Count HP5 items", "Contar itens com HP5"), L2("In the score, each HP5 is worth two Spirit.", "Na pontuação, cada HP5 vale dois de Espírito."),
        function() return Gear().hp5 end, function(v) Gear().hp5 = v end)
    Check(p, L2("Only items I can wear now", "Só itens que posso usar agora"), L2("Items with a level above yours are left out of the gear list.", "Itens com nível acima do seu ficam fora da lista de equipamento."),
        function() return Gear().levelMode == "usable" end, function(v) Gear().levelMode = v and "usable" or "all"; Gear().hideAbove = v and true or false end)
    Check(p, L2("List hidden items too", "Listar também os itens escondidos"), L2("Brings back the items you removed from the gear list with a right-click.", "Traz de volta os itens que você tirou da lista de equipamento com o botão direito."),
        function() return Gear().showHidden end, function(v) Gear().showHidden = v end)
    Space(p, GAP)          -- the button stands apart from the switches above
    Button(p, L2("Rebuild the item database", "Refazer o banco de itens"), 220, function()
        TRM.Scanner:Start(true)
        TRM:Print(L2("item database rebuild started; it runs in the background and waits while you fight.", "o banco de itens está sendo refeito em segundo plano; ele espera enquanto você luta."))
    end, L2("Reads every Spirit and HP5 item from the game again. Slash command: /trm rescan", "Lê de novo todos os itens de Espírito e HP5 do jogo. Comando: /trm rescan"))
end

local function BuildWeapons()
    local p = NewPage("weapons", L2("Weapons and armor", "Armas e armaduras"),
        L2("Which item types the gear lists and Spirit Watch can recommend. Kept per character; the game itself is not changed.", "Quais tipos de item as listas de equipamento e o Spirit Watch podem recomendar. Guardado por personagem; o jogo em si não muda."), true)
    Header(p, L2("Weapons", "Armas"))
    Grid(p, TRM.TYPE_DEFS.weapons, 3, function(d)
        return MakeCheck(p, TRM.Translate(d.label), nil,
            function() return TRM:TypeEnabled(d) end,
            function(v) TRM:SetTypeEnabled(d.key, v) end)
    end)
    Header(p, L2("Armor", "Armadura"))
    Grid(p, TRM.TYPE_DEFS.armor, 3, function(d)
        return MakeCheck(p, TRM.Translate(d.label), d.key == "cloth" and L2("Cloaks are cloth but are always included.", "Capas são de tecido mas sempre entram.") or nil,
            function() return TRM:TypeEnabled(d) end,
            function(v) TRM:SetTypeEnabled(d.key, v) end)
    end)
    Space(p, GAP)          -- the level caps are a second group under the armor types
    Check(p, L2("Leather until level ", "Couro até o nível ") .. TRM.LEATHER_MAX_LEVEL, L2("After that level, leather is left out.", "Depois desse nível, couro fica de fora."),
        function() return Gear().capLeather end, function(v) Gear().capLeather = v end)
    Check(p, L2("Mail until level ", "Malha até o nível ") .. TRM.MAIL_MAX_LEVEL, L2("After that level, mail is left out (plate takes over).", "Depois desse nível, malha fica de fora (as placas assumem)."),
        function() return Gear().capMail end, function(v) Gear().capMail = v end)
    Space(p, GAP)
    Button(p, L2("Defaults", "Padrão"), 120, function()
        local rules = Gear()
        rules.capLeather = true      -- leather to 40 and mail to 50 again
        rules.capMail = true
        rules.allow = {}             -- no overrides: every type back to its default
    end, L2("Resets to: all warrior weapons on, cloth off, leather up to 40, mail up to 50.", "Volta para: todas as armas de guerreiro ligadas, tecido desligado, couro até 40, malha até 50."))
end

-- The Regen weights, grouped: regen first, then survival, then the damage
-- stats. "weight key|label" (labels go through the shared Locale dictionary).
local STAT_WEIGHT_KEYS = {
    "spi|Spirit", "hp5|HP5", "sta|Stamina", "armor|Armor", "def|Defense", "str|Strength",
    "agi|Agility", "hit|Hit rating", "hitPct|% Hit", "crit|Crit rating", "critPct|% Crit", "dps|Weapon DPS",
}

local function BuildWeights()
    local p = NewPage("weights", L2("Stat weights", "Pesos dos atributos"),
        L2("The gear score adds up every stat times its weight (weights go from 0 to 10). For regen in combat, 1 HP5 is close to 2 Spirit.",
            "A pontuação do equipamento soma cada atributo vezes o seu peso (pesos de 0 a 10). Para regeneração em combate, 1 de HP5 equivale a cerca de 2 de Espírito."), true)
    Note(p, L2("Enter a number and press Enter to save. Slash command: /trm weight <stat> <value>",
        "Digite um número e aperte Enter para salvar. Comando: /trm weight <stat> <value>"))
    Space(p, GAP)
    local boxes = {}
    for _, spec in ipairs(STAT_WEIGHT_KEYS) do
        local stat, name = spec:match("^([^|]+)|(.+)$")
        boxes[#boxes + 1] = MakeNumber(p, TRM.Translate(name), nil,
            function() return TRM:Weights()[stat] end,
            function(v)
                local saved = TRM.db.weights or {}
                TRM.db.weights = saved
                saved[stat] = Clamp(v, 0, 10)
                TRM:InvalidateScores()
            end, { labelW = 120 })
    end
    NumGrid(p, boxes, 2)
    Space(p, GAP)
    Button(p, L2("Restore defaults", "Restaurar padrão"), 120, function()
        TRM:Confirm(L2("Reset every stat weight to the built-in values?", "Restaurar todos os pesos para os valores padrão?"), function()
            TRM.db.weights = {}
            TRM:InvalidateScores()
            Changed()
            ReloadPage(p)   -- the built-in values show straight away
        end)
    end, L2("Puts every weight back to its built-in value. Slash command: /trm weight reset",
        "Volta todos os pesos para o valor padrão. Comando: /trm weight reset"))
end

-- Tank (Protection) weights: what the item tooltips' Tank line is based on.
-- Regen uses the Stat weights page above. (1.9.8) Fury is gone.
local function BuildSpecWeights()
    local p = NewPage("specweights", L2("Tank weights", "Pesos de tanque"),
        L2("Item tooltips compare items for tanking (Protection) with these weights. Spirit and HP5 lead: they follow your Regen weights (Stat weights page) unless you set them here.", "As dicas de item comparam itens para tanquear (Proteção) com estes pesos. Espírito e HP5 lideram: seguem os seus pesos de regeneração (página Pesos dos atributos), a não ser que você os defina aqui."), true)
    Note(p, L2("Enter a number and press Enter to save. 0 = the stat doesn't count. Slash command: /trm specweight prot str 1.2",
        "Digite um número e aperte Enter para salvar. 0 = o atributo não conta. Comando: /trm specweight prot str 1.2"))
    -- (1.9.9) the gear score itself can use these (Spirit + Tank)
    Check(p, L2("Gear score: Spirit + Tank", "Pontuação do equipamento: Espírito + Tanque"),
        L2("Every list, target and upgrade ranks gear by these tank stats (Spirit and HP5 first, or left out with the Tank score of Gear finder). Off: your Regen weights only (Stat weights page).",
            "Todas as listas, alvos e melhorias ordenam o equipamento por estes atributos de tanque (Espírito e HP5 na frente, ou fora com a pontuação Tanque do Achar equipamento). Desligado: só os seus pesos de regeneração (página Pesos dos atributos)."),
        function() return TRM:ScoreTank() end,
        function(v)
            -- (2.8.0) on keeps a Tank score you chose in the Gear finder; off = Regen
            local cur = TRM:ScoreMode()
            TRM:SetScoreMode(v and (cur == "regen" and "hybrid" or cur) or "regen")
        end)
    local C = TRM.SpecCompare
    for _, key in ipairs({ "prot" }) do
        Header(p, L2("Tank (Protection)", "Tanque (Proteção)"))
        local cells = {}
        for i, row in ipairs(C.STATS) do
            cells[i] = MakeNumber(p, TRM.Translate(row[2]), nil,
                function() return C:Weights(key)[row[1]] end,
                function(v) C:SetWeight(key, row[1], Clamp(v, 0, 10)) end, { labelW = 120 })   -- 0..10, like Stat weights
        end
        NumGrid(p, cells, 2)
        Space(p, GAP)
        Button(p, L2("Reset Tank", "Restaurar Tanque"), 140, function()
            -- (1.9.4) ask first
            TRM:Confirm(L2("Reset these weights to the built-in values?", "Restaurar estes pesos para os valores padrão?"), function() C:ResetWeights(key); Changed(); ReloadPage(p) end)
        end, L2("Back to the built-in weights for this way to play.", "Volta aos pesos padrão para este estilo de jogo."))
    end
end

local function BuildDisplay()
    local p = NewPage("display", L2("Display", "Exibição"), L2("Choose where Troll Warrior Companion puts its information.", "Escolha onde o Troll Warrior Companion mostra as suas informações."), true)
    -- (2.5.0) the same switches as before, in four groups
    Header(p, L2("Item tooltips", "Dicas de item"))
    Check(p, L2("Item tooltips: regen and upgrade score", "Dicas de item: regeneração e pontuação de melhoria"),
        L2("Shows an item's Spirit and HP5 as hp/s in combat, and how much score it adds over what you wear in that slot.", "Mostra o Espírito e o HP5 do item como hp/s em combate, e quanta pontuação ele soma sobre o que você usa naquele espaço."),
        function() return TRM.db.tipUpgrade ~= false end,
        function(v) TRM.db.tipUpgrade = v end)
    Check(p, L2("Item tooltips: Tank / Regen vs what you wear", "Dicas de item: Tanque / Regeneração contra o que você usa"),
        L2("How much the item gains or loses over your item in that slot, for each way to play, and a warning when the armor is lighter than you can wear.", "Quanto o item ganha ou perde em relação ao seu item naquele espaço, para cada estilo de jogo, e um aviso quando a armadura é mais leve do que você pode usar."),
        function() return TRM.db.tipSpecs ~= false end,
        function(v) TRM.db.tipSpecs = v end)
    Check(p, L2("Item tooltips: worth it? (Spirit vs armor vs set bonuses, in hp/s)", "Dicas de item: vale a pena? (Espírito contra armadura contra bônus de conjunto, em hp/s)"),
        L2("Every gain and loss in health per second: Spirit as regen, armor and Defense as the damage you no longer take (measured in your fights), set bonuses and procs included.", "Cada ganho e perda em vida por segundo: Espírito como regeneração, armadura e Defesa como o dano que você deixa de levar (medido nas suas lutas), com bônus de conjunto e procs incluídos."),
        function() return TRM.db.tipSmart ~= false end,
        function(v) TRM.db.tipSmart = v end)
    Check(p, L2("Item tooltips: quest that rewards it", "Dicas de item: missão que dá o item"), L2("Which quest gives the item and its zone, and the reputation it needs (TRC's own item database).", "Qual missão dá o item e a zona dela, e a reputação que ele pede (banco de itens do próprio TRC)."),
        function() return TRM.db.tipQuest ~= false end,
        function(v) TRM.db.tipQuest = v end)
    -- (1.8.8)
    Check(p, L2("Item tooltips: on the AH now", "Dicas de item: na AH agora"), L2("A good deal Spirit Watch has for the item: price, verdict vs the usual price and the seller. Needs Spirit Watch.", "Um bom negócio que o Spirit Watch tem para o item: preço, veredito contra o preço normal e o vendedor. Precisa do Spirit Watch."),
        function() return TRM.db.tipAH ~= false end,
        function(v) TRM.db.tipAH = v end)

    Header(p, L2("Windows and icons", "Janelas e ícones"))
    Check(p, L2("Troll Regen tab on the character window", "Aba do Troll Regen na janela de personagem"),
        L2("A tab with the troll icon in the column of round tabs beside the character window (C). Click opens the Companion.",
            "Uma aba com o ícone do troll na coluna de abas redondas ao lado da janela de personagem (C). O clique abre o Companion."),
        function() return TRM.db.charTab ~= false end,
        function(v)
            TRM.db.charTab = v
            if TRM.PlaceCharacterTab then TRM:Safe("character tab", TRM.PlaceCharacterTab) end
            local t = _G.TrollRegenCompanionCharTab
            if t and not v then t:Hide() end
        end)
    Check(p, L2("Calculator window (Worth swapping?)", "Janela da calculadora (Compensa trocar?)"), L2("The small window you drag two items into to see if you gain or lose health per second. Off: it doesn't open and its button leaves the regen window.", "A janelinha onde você arrasta dois itens para ver se ganha ou perde vida por segundo. Desligada: ela não abre e o botão sai da janela de regeneração."),
        function() return TRM.db.calcWindow ~= false end,
        function(v)
            TRM.db.calcWindow = v
            if TRM.hud and TRM.hud.calcBtn then TRM.hud.calcBtn:SetShown(v) end
        end)
    Check(p, L2("Minimap icon", "Ícone no minimapa"), L2("Left-click opens the regen window, right-click the Companion. Slash command: /trm minimap", "Clique esquerdo abre a janela de regeneração, clique direito o Companion. Comando: /trm minimap"),
        function() return not TRM.db.minimapHidden end,
        function(v) TRM:SetMinimapShown(v) end)

    Header(p, L2("Alerts", "Avisos"))
    Check(p, L2("Wishlist alerts", "Avisos da lista de desejos"), L2("A message at the top of the screen when a wishlist item drops, is up for a roll, goes to someone in your group, is on the auction house after a scan, or reaches your bags.", "Uma mensagem no alto da tela quando um item da lista de desejos cai, está em rolagem, vai para alguém do seu grupo, aparece no leilão depois de uma busca ou chega às suas bolsas."),
        function() return TRM.db.wishAlert ~= false end,
        function(v) TRM.db.wishAlert = v end)
    Check(p, L2("Wishlist alerts: sound", "Avisos da lista de desejos: som"), L2("Play a sound with the wishlist alert.", "Tocar um som com o aviso da lista de desejos."),
        function() return TRM.db.wishSound ~= false end,
        function(v) TRM.db.wishSound = v end,
        function() return TRM.db.wishAlert ~= false end)       -- (2.5.0) no sound without the alert
    Check(p, L2("Chat message when an upgrade reaches your bags", "Mensagem no chat quando uma melhoria chega às suas bolsas"), L2("When you loot or buy a Spirit or HP5 item that beats your gear, one chat line names it.", "Quando você pega ou compra um item de Espírito ou HP5 melhor que o seu equipamento, uma linha no chat mostra qual é."),
        function() return TRM.db.chatAlert ~= false end,
        function(v) TRM.db.chatAlert = v end)

    -- (2.2.0) quest XP on the XP bar
    local function QX()
        TRM.db.questXP = TRM.db.questXP or { on = true, all = false }
        return TRM.db.questXP
    end
    Header(p, L2("XP bar", "Barra de XP"))
    Check(p, L2("Quest XP on the XP bar", "XP de missões na barra de XP"), L2("A gold part on the XP bar: the XP of the quests ready to turn in. Mouse over the bar for the total and the level you reach. Also: /trc questxp", "Uma parte dourada na barra de XP: a XP das missões prontas para entregar. Passe o mouse na barra para ver o total e o nível que você alcança. Também: /trc questxp"),
        function() return QX().on end,
        function(v) if TRM.QuestXP then TRM.QuestXP:SetOn(v) else QX().on = v end end)
    Check(p, L2("Quest XP: unfinished quests too (dimmer)", "XP de missões: as não concluídas também (mais fraca)"), L2("Adds the XP of the quests you haven't finished yet, in a dimmer colour after the gold part.", "Soma a XP das missões que você ainda não terminou, numa cor mais fraca depois da parte dourada."),
        function() return QX().all end,
        function(v) if TRM.QuestXP then TRM.QuestXP:SetAll(v) else QX().all = v end end,
        function() return QX().on end)
end

-------------------------------------------------------------------------------
-- Quality of life (QoL.lua, TRM.db.qol): vendor, loot, bags, quests, tooltips,
-- screen. Two checks per row (their labels are long), one when the canvas is
-- narrow.
-------------------------------------------------------------------------------
local function QGet(key)
    if TRM.QoL then return TRM.QoL.Get(key) end
    local q = TRM.db and TRM.db.qol
    return q and q[key]
end

local function QSet(key, v)
    if TRM.QoL then
        TRM.QoL.Set(key, v)
    else
        TRM.db.qol = TRM.db.qol or {}
        TRM.db.qol[key] = v
    end
end

local function BuildQoL()
    local p = NewPage("qol", L2("Quality of life", "Qualidade de vida"),
        L2("Small helpers for vendors, loot, bags, quests and the screen. Hold Shift to skip the vendor and quest ones once.",
            "Pequenas ajudas para vendedores, saque, bolsas, missões e a tela. Segure Shift para pular as de vendedor e de missão uma vez."), true)
    local function Group(title, defs)
        Header(p, title)
        Grid(p, defs, 2, function(d)
            return MakeCheck(p, d[2], d[3], function() return QGet(d[1]) end, function(v) QSet(d[1], v) end)
        end)
    end
    -- (2.6.0) the Quality of life window is the main place for these settings now
    Button(p, L2("Open the Quality of life window", "Abrir a janela de Qualidade de vida"), 220, function()
        if TRM.ShowQoLPanel then TRM:ShowQoLPanel() end
    end, L2("The window with every quality of life setting. The checks below stay too.",
        "A janela com todas as opções de qualidade de vida. As opções abaixo continuam aqui."))
    Group(L2("Vendor, loot and bags", "Vendedor, saque e bolsas"), {
        { "repair", L2("Auto repair at a vendor", "Reparar sozinho no vendedor"),
            L2("Repairs everything when you open a vendor that repairs, with the cost in chat. Shift skips it.",
                "Repara tudo quando você abre um vendedor que repara, com o custo no chat. Shift pula.") },
        { "sellJunk", L2("Sell grey items at a vendor", "Vender itens cinza no vendedor"),
            L2("Sells every grey (junk) item when you open a vendor, with the count and the total in chat. Shift skips it.",
                "Vende todos os itens cinza (lixo) quando você abre um vendedor, com a quantidade e o total no chat. Shift pula.") },
        { "quickLoot", L2("Quick autoloot", "Saque automático rápido"),
            L2("When autoloot is on, takes every slot at once. Stops taking items when your bags are full.",
                "Com o saque automático ligado, pega tudo de uma vez. Para de pegar itens quando as bolsas enchem.") },
        { "bagWarn", L2("Bags full: warn and offer", "Bolsas cheias: avisar e oferecer"),
            L2("A chat line when your bags reach 0 free slots, and a Yes / No question to delete your cheapest grey item. Never deletes on its own.",
                "Uma linha no chat quando as bolsas chegam a 0 espaços livres, e uma pergunta Sim / Não para apagar o seu item cinza mais barato. Nunca apaga sozinho.") },
    })
    Group(L2("Quests", "Missões"), {
        { "autoQuest", L2("Auto accept and turn in", "Aceitar e entregar sozinho"),
            L2("Accepts quests, turns in finished ones and takes the reward when there is 0 or 1 to choose. With more choices you pick. Shift skips it.",
                "Aceita missões, entrega as concluídas e pega a recompensa quando há 0 ou 1 para escolher. Com mais opções você escolhe. Shift pula.") },
        { "questSellMark", L2("Mark the best reward to sell", "Marcar a melhor recompensa para vender"),
            L2("A gold coin on the reward choice with the highest vendor price.",
                "Uma moeda de ouro na recompensa com o maior preço de venda no vendedor.") },
    })
    Group(L2("Item tooltips", "Dicas de item"), {
        { "vendorPrice", L2("Vendor sell price", "Preço de venda no vendedor"),
            L2("The vendor price of one item, and of the whole stack when there is more than one.",
                "O preço de venda de um item, e da pilha inteira quando há mais de um.") },
        { "itemLevel", L2("Item level", "Nível do item"),
            L2("The item level of gear.", "O nível de item dos equipamentos.") },
        { "swapDiff", L2("Gear swap: what changed", "Troca de equipamento: o que mudou"),
            L2("When you change gear, a chat line with the Spirit, HP5, Stamina, Strength, Agility and armor you gained or lost, and the change in your regen.",
                "Quando você troca de equipamento, uma linha no chat com o Espírito, HP5, Vigor, Força, Agilidade e armadura que você ganhou ou perdeu, e a mudança na sua regen.") },
    })
    Group(L2("Screen", "Tela"), {
        { "durability", L2("Durability warning", "Aviso de durabilidade"),
            L2("A chat line and a red message on screen when your most worn item drops to the threshold below. Once until you repair.",
                "Uma linha no chat e uma mensagem vermelha na tela quando o seu item mais gasto chega ao limite abaixo. Uma vez até você reparar.") },
        { "coords", L2("Coordinates under the minimap", "Coordenadas abaixo do minimapa"),
            L2("Your position on the zone map, under the minimap.", "Sua posição no mapa da zona, abaixo do minimapa.") },
        { "hideErrors", L2("Hide red error messages in combat", "Esconder mensagens de erro vermelhas em combate"),
            L2("\"Not enough rage\", \"Out of range\" and the like stay off the screen while you fight. Back when combat ends.",
                "\"Not enough rage\", \"Out of range\" e afins ficam fora da tela enquanto você luta. Voltam quando o combate acaba.") },
    })
    Space(p, GAP_S)        -- the threshold belongs to "Durability warning" just above
    Number(p, L2("Durability warning at (%)", "Aviso de durabilidade em (%)"),
        L2("The warning shows when your most worn item is at this percentage or lower.",
            "O aviso aparece quando o seu item mais gasto está nesta porcentagem ou menos."),
        function() return QGet("durabilityPct") end,
        function(v) QSet("durabilityPct", Clamp(math.floor(v + 0.5), 0, 100)) end,
        { enabled = function() return QGet("durability") end })     -- (2.5.0) greyed while the warning is off
end

-------------------------------------------------------------------------------
-- (2.6.0) Trinket menu and Minimap buttons: the rows are built by their own
-- files (BuildOptions(parent, y) -> the y under the last row) into a plain
-- container frame, which Relayout places under the description. A container
-- keeps the rows right when the description wraps to another line count.
-------------------------------------------------------------------------------
local function BuildHosted(key, name, desc, build, indent)
    local p = NewPage(key, name, desc, true)
    local f = CreateFrame("Frame", nil, p.body)
    f:SetSize(FALLBACK_W, 40)
    local ok, y, list = pcall(build, f, 0)
    if not ok then
        TRM:Print("options page " .. key .. ": " .. tostring(y))
        y, list = -24, nil
    end
    local top = y or -24
    local function Height()
        local h = -top
        if list and list.GetHeight then
            -- the list sits 10 rows (220) above the returned y: it may be taller
            h = math.max(h, -(top + 220) + (list:GetHeight() or 0))
        end
        return math.ceil(h) + 8
    end
    f:HookScript("OnShow", function() Relayout(p) end)
    Custom(p, function(W, y0)
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", p.body, "TOPLEFT", indent or 0, y0)
        f:SetWidth(math.max(40, W - (indent or 0) - X))
        local h = Height()
        f:SetHeight(h)
        return y0 - h
    end)
    return p
end

local function BuildTrinketMenu()
    if not (TRM.Trinkets and TRM.Trinkets.BuildOptions) then return end
    BuildHosted("trinkets", L2("Trinket menu", "Menu de berloques"),
        L2("The two trinket buttons and the menu that swaps them.", "Os dois botões de berloque e o menu que os troca."),
        TRM.Trinkets.BuildOptions, 0)
end

local function BuildMinimapButtons()
    if not (TRM.MMB and TRM.MMB.BuildOptions) then return end
    BuildHosted("mmbuttons", L2("Minimap buttons", "Botões do minimapa"),
        L2("Gathers the other add-ons' minimap buttons into one.", "Junta os botões de minimapa de outros addons em um só."),
        TRM.MMB.BuildOptions, X)
end

-------------------------------------------------------------------------------
-- Appearance: colour themes. Only colours change; every window keeps its
-- layout. A theme is applied at once: both windows are rebuilt.
-------------------------------------------------------------------------------
local CARD_W, CARD_H, CARD_STEP_X, CARD_STEP_Y = 196, 128, 210, 142     -- 14 px between cards

local function ThemeCard(p, key, onPick)
    local Skin = TRM.Skin
    local t = Skin.THEMES[key]
    local pt = TRM.db and TRM.db.lang == "pt"
    local b = CreateFrame("Button", nil, p.body, Skin.TEMPLATE)
    b:SetSize(CARD_W, CARD_H)
    if b.SetBackdrop then
        Skin.Rounded(b, 8)
        b:SetBackdropColor(t.IRON[1], t.IRON[2], t.IRON[3], 1)
        b:SetBackdropBorderColor(t.EDGE[1], t.EDGE[2], t.EDGE[3], 1)
    end
    -- a miniature of the window: sidebar strip, the selected tab, the card
    local side = b:CreateTexture(nil, "ARTWORK")
    side:SetTexture(Skin.FLAT)
    side:SetVertexColor(t.IRON_2[1], t.IRON_2[2], t.IRON_2[3], 1)
    side:SetPoint("TOPLEFT", 8, -8)
    side:SetSize(44, 64)
    local tab = b:CreateTexture(nil, "OVERLAY")
    tab:SetTexture(Skin.FLAT)
    tab:SetVertexColor(t.BEIGE_DEEP[1], t.BEIGE_DEEP[2], t.BEIGE_DEEP[3], 1)
    tab:SetPoint("TOPLEFT", side, "TOPLEFT", 3, -18)
    tab:SetSize(38, 10)
    local card = b:CreateTexture(nil, "ARTWORK")
    card:SetTexture(Skin.FLAT)
    card:SetVertexColor(t.BEIGE_DEEP[1], t.BEIGE_DEEP[2], t.BEIGE_DEEP[3], 1)
    card:SetPoint("TOPLEFT", side, "TOPRIGHT", 8, 0)
    card:SetPoint("RIGHT", b, "RIGHT", -8, 0)
    card:SetHeight(30)
    local num = b:CreateFontString(nil, "OVERLAY")
    num:SetFont("Fonts\\SKURRI.TTF", 18, "")
    num:SetPoint("LEFT", card, "LEFT", 6, 0)
    num:SetText("13.5")
    num:SetTextColor(t.INK[1], t.INK[2], t.INK[3])
    num:SetShadowOffset(0, 0)
    local line = b:CreateTexture(nil, "ARTWORK")
    line:SetTexture(Skin.FLAT)
    line:SetVertexColor(t.LINE[1], t.LINE[2], t.LINE[3], 1)
    line:SetPoint("TOPLEFT", card, "BOTTOMLEFT", 0, -10)
    line:SetPoint("RIGHT", card, "RIGHT", 0, 0)
    line:SetHeight(1)
    local acc = b:CreateTexture(nil, "OVERLAY")
    acc:SetTexture(Skin.FLAT)
    acc:SetVertexColor(t.BEIGE[1], t.BEIGE[2], t.BEIGE[3], 1)
    acc:SetPoint("TOPLEFT", line, "TOPLEFT", 0, 0)
    acc:SetSize(26, 1)
    local row = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row:SetPoint("TOPLEFT", line, "BOTTOMLEFT", 0, -5)
    row:SetText(L2("Spirit 126", "Espírito 126"))
    row:SetTextColor(t.TEXT[1], t.TEXT[2], t.TEXT[3])
    local name = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    name:SetPoint("BOTTOMLEFT", 10, 26)
    name:SetText(pt and t.pt or t.name)
    name:SetTextColor(t.GOLD[1], t.GOLD[2], t.GOLD[3])
    local desc = b:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    desc:SetPoint("BOTTOMLEFT", 10, 11)
    desc:SetPoint("RIGHT", b, "RIGHT", -8, 0)
    desc:SetJustifyH("LEFT")
    desc:SetWordWrap(false)
    desc:SetText(pt and t.descPt or t.desc)
    desc:SetTextColor(t.BEIGE_DIM[1], t.BEIGE_DIM[2], t.BEIGE_DIM[3])
    -- picked: a bright outline drawn around the card
    b.ring = CreateFrame("Frame", nil, b, Skin.TEMPLATE)
    b.ring:SetPoint("TOPLEFT", -3, 3)
    b.ring:SetPoint("BOTTOMRIGHT", 3, -3)
    if b.ring.SetBackdrop then
        b.ring:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14 })
        b.ring:SetBackdropBorderColor(t.BEIGE[1], t.BEIGE[2], t.BEIGE[3], 1)
    end
    b.ring:Hide()
    b.key = key
    b:SetScript("OnClick", function() onPick(key) end)
    -- (2.5.0) hover: the name and description in full (the card cuts the description)
    b:SetScript("OnEnter", function(self)
        if not self.ring:IsShown() then self:SetAlpha(0.85) end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(pt and t.pt or t.name, 1, 1, 1)
        GameTooltip:AddLine(pt and t.descPt or t.desc, 0.85, 0.85, 0.85, true)
        GameTooltip:AddLine(self.ring:IsShown() and L2("The theme you use now.", "O tema que você usa agora.")
            or L2("Click: use this theme (both windows are redrawn at once).", "Clique: usar este tema (as duas janelas são redesenhadas na hora)."), 0.7, 0.7, 0.7, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function(self)
        self:SetAlpha(1)
        GameTooltip_Hide()
    end)
    return b
end

local function BuildAppearance()
    local pt = TRM.db and TRM.db.lang == "pt"
    local p = NewPage("appearance", pt and "Aparência" or "Appearance",
        pt and "Cores do addon. Só as cores mudam: o layout fica igual em todas as janelas."
        or "The add-on's colours. Only colours change: every window keeps its layout.", true)
    Header(p, pt and "Tema" or "Theme")
    local Skin = TRM.Skin
    local cards = {}
    local status
    -- a click applies the theme at once: both windows are rebuilt in the
    -- new colours, no /reload
    local function Paint()
        local current = Skin.theme or "iron"
        for _, c in ipairs(cards) do c.ring:SetShown(c.key == current) end
        local t = Skin.THEMES[current]
        -- (1.9.3) removed the false "(also on the Home tab)" note
        status:SetText((pt and "Tema atual: " or "Current theme: ") .. (pt and t.pt or t.name))
        Recolour(status)
        for _, fs in ipairs(p.roleTexts) do Recolour(fs) end      -- the page's own texts follow the new theme
    end
    local function Pick(key)
        TRM:SetTheme(key)
        Paint()
    end
    for i, key in ipairs(Skin.THEME_ORDER) do cards[i] = ThemeCard(p, key, Pick) end
    -- 3 cards per row on a canvas >= 660 wide (3 x 210 = 630 + margins), else 2
    Custom(p, function(W, y)
        local cols = (W >= 660 and 3 * CARD_STEP_X <= W - 2 * X) and 3 or 2
        for i, c in ipairs(cards) do
            local col, rowN = (i - 1) % cols, math.floor((i - 1) / cols)
            c:ClearAllPoints()
            c:SetPoint("TOPLEFT", p.body, "TOPLEFT", X + 2 + col * CARD_STEP_X, y - rowN * CARD_STEP_Y)
        end
        local rows = math.ceil(#cards / cols)
        return y - (rows - 1) * CARD_STEP_Y - CARD_H - GAP - 6       -- 6: the picked card's outline hangs 3 px out
    end)
    status = RoleFS(p.body, "small", "GameFontHighlightSmall", "LEFT")
    Custom(p, function(W, y)
        status:ClearAllPoints()
        status:SetPoint("TOPLEFT", p.body, "TOPLEFT", X + 2, y)
        status:SetWidth(W - 2 * X)
        return y - NOTE_MIN
    end)
    p.controls[#p.controls + 1] = { Load = Paint }
    Paint()
    Header(p, pt and "Fonte" or "Font")
    Check(p, pt and "Usar a fonte do jogo" or "Use the game's font",
        pt and "Desligado: títulos em Cinzel e texto em Alegreya Sans, as fontes do addon. As fontes novas só carregam depois de fechar e abrir o jogo."
        or "Off: titles in Cinzel and text in Alegreya Sans, the add-on's own fonts. New fonts only load after a full game restart.",
        function() return TRM.db.gameFont end,
        function(v)
            TRM.db.gameFont = v or nil
            TRM:SetTheme(Skin.theme or "iron")
        end)
end

-------------------------------------------------------------------------------
-- Registration
-------------------------------------------------------------------------------
function TRM:InitOptions()
    local again = Options.ready
    Options.ready = true
    if again then return end
    local memStart = collectgarbage("count")      -- (2.5.7) TRM:MemReport: what building the pages took
    BuildGeneral()
    BuildAppearance()
    BuildGearList()
    BuildWeapons()
    BuildWeights()
    BuildSpecWeights()
    BuildDisplay()
    BuildQoL()
    BuildTrinketMenu()
    BuildMinimapButtons()
    -- lay every page out once now (fallback width), so none is empty before
    -- the canvas gives it a real size; each show lays it out again
    local built = {}
    for _, key in ipairs(ORDER) do
        local page = pages[key]
        if page then
            Relayout(page)
            built[#built + 1] = key
        end
    end
    TRM.memBuild = TRM.memBuild or {}
    TRM.memBuild.options = math.max(0, collectgarbage("count") - memStart)
    Options.sub = {}

    local S = Settings
    local modern = S and S.RegisterCanvasLayoutCategory and S.RegisterAddOnCategory
    if modern then
        category = S.RegisterCanvasLayoutCategory(pages.general, "Troll Warrior Companion")
        for _, key in ipairs(built) do
            if key ~= "general" and S.RegisterCanvasLayoutSubcategory then
                Options.sub[key] = S.RegisterCanvasLayoutSubcategory(category, pages[key], pages[key].name)
            end
        end
        S.RegisterAddOnCategory(category)
    elseif InterfaceOptions_AddCategory then
        -- the legacy panel nests a page under the one named by its .parent
        for _, key in ipairs(built) do InterfaceOptions_AddCategory(pages[key]) end
    end
end

-- The number the Settings panel wants for a category object.
local function NumericID(cat)
    if not cat then return nil end
    if cat.GetID then return cat:GetID() end
    return cat.ID
end

-- Opens the options, on one page when `key` is given ("weapons", "weights"...).
-- (1.9.5) fromTab: the Companion tab we came from. When the game's options panel closes, the Companion comes back on it.
function TRM:OpenOptions(key, fromTab)
    if not Options.ready then self:InitOptions() end
    Options.reopenTab = fromTab
    if Settings and Settings.OpenToCategory and category then
        local target = (key and Options.sub and Options.sub[key]) or category
        local done = pcall(Settings.OpenToCategory, NumericID(target))
        if not done and target ~= category then
            pcall(Settings.OpenToCategory, NumericID(category))
        end
    elseif InterfaceOptionsFrame_OpenToCategory then
        local frame = (key and pages[key]) or pages.general
        -- the legacy panel only opens on the first call; the second selects the page
        for _ = 1, 2 do pcall(InterfaceOptionsFrame_OpenToCategory, frame) end
    end
    -- (1.9.5) hook the panel's OnHide once; it only acts when our flag says we opened it from the Companion
    -- the panel didn't open after all: forget the tab, so a later close doesn't reopen us
    if fromTab and C_Timer then
        C_Timer.After(0.5, function()
            if Options.reopenTab == fromTab and not (SettingsPanel and SettingsPanel:IsShown()) then Options.reopenTab = nil end
        end)
    end
    if fromTab and not Options.hideHooked and SettingsPanel and SettingsPanel.HookScript then
        Options.hideHooked = true
        SettingsPanel:HookScript("OnHide", function()
            local tab = Options.reopenTab
            Options.reopenTab = nil
            if tab and TRM.OpenBook then
                C_Timer.After(0, function() TRM:Safe("reopen Companion", TRM.OpenBook, TRM, tab, true) end)
            end
        end)
    end
end

TRM.memMarks = TRM.memMarks or {}     -- (2.5.7) see Data/Guide.lua
TRM.memMarks[#TRM.memMarks + 1] = { "Optimize.lua to Options.lua (UI files)", collectgarbage("count") }

TRM.loadedFiles = TRM.loadedFiles or {}
TRM.loadedFiles["Options.lua"] = true
