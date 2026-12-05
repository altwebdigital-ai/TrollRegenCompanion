-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...

-- Options -> AddOns -> Troll Warrior Companion. Pages: General, Appearance, Gear
-- list, Weapons and armor, Stat weights, Tank weights, Display, Quality of
-- life. (1.9.5: the Auction house page is gone, it is Spirit Watch's.) Each
-- page reads its values when shown, so the slash commands and the windows
-- stay in step with it.
--
-- (2.5.0) Layout (docs/LAYOUT.md, Options pages). The controls stay Blizzard's
-- own (check boxes, panel buttons, input boxes): the Settings panel is the
-- game's world. Only the rhythm is shared with the Companion:
--   - a builder adds items (header, note, check, number, buttons, grid...) to
--     the page; Relayout places them from the top each time the page is shown
--     or resized, so the description's real height (it wraps in Portuguese) and
--     the canvas width decide where things go, never a guessed y;
--   - the content starts 12 under the measured description: -(50 + desc + 12);
--   - header: 16 above (none for the first item), the title, 8 below;
--     check rows 26, number rows 28, button rows 30, a note its own height
--     (16 or more: it wraps instead of running into the next row);
--   - a number's label is max(190, its text + 12) wide (PT labels are longer);
--   - check grids: 3 columns x 210 only when the canvas is >= 660 wide and the
--     labels fit, else 2 x 300, else 1; the theme cards the same (3 x 210 / 2);
--   - a page taller than the canvas scrolls with the mouse wheel (a thin
--     marker on the right shows where you are).
-- Text uses the Companion's type roles (Skin.RoleText): section titles,
-- descriptions (meta) and notes (hint), recoloured on each show so a theme
-- picked on the Appearance page reads right at once.

local Options = {}
TRM.Options = Options
local pages = {}
Options.pages = pages          -- (2.5.7) TRM:MemReport counts their frames
local ORDER = { "general", "appearance", "gearlist", "weapons", "weights", "specweights", "display", "qol", "trinkets", "mmbuttons" }
local category

local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

local function Changed()
    TRM.gearIndex = nil
    if TRM.TankBis then TRM.TankBis:Reset() end     -- (2.1.0) mail / leather caps, level estimate
    if TRM.RefreshBook then TRM:RefreshBook() end
end

local function Fmt(v)
    v = tonumber(v) or 0
    if v == math.floor(v) then return tostring(v) end
    return string.format("%.2f", v)
end

local function ReloadPage(p)
    for _, c in ipairs(p.controls) do c:Load() end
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

local function NewPage(key, name, desc, isChild)
    local p = CreateFrame("Frame")
    p.name = name
    p.parent = isChild and "Troll Warrior Companion" or nil
    p.controls = {}
    p.items = {}
    p.roleTexts = {}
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

    local body = p.body
    local logo = body:CreateTexture(nil, "ARTWORK")
    logo:SetSize(30, 30)
    logo:SetPoint("TOPLEFT", 14, -12)
    logo:SetTexture("Interface\\AddOns\\TrollRegenCompanion\\Art\\Logo")
    local title = body:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("LEFT", logo, "RIGHT", 8, 0)
    title:SetText(isChild and ("Troll Warrior Companion  |cffa99b82>|r  " .. name) or name)
    -- the description: measured on each layout (it wraps in Portuguese)
    p.sub = RoleFS(body, "meta", "GameFontHighlightSmall", "LEFT")
    p.sub:SetPoint("TOPLEFT", logo, "BOTTOMLEFT", 2, -8)
    p.sub:SetText(desc .. "  " .. L2("Hover a setting to see what it does.", "Passe o mouse em uma opção para ver o que ela faz."))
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

local function Tip(frame, tip)
    if not tip then return end
    frame:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(tip, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    frame:HookScript("OnLeave", GameTooltip_Hide)
end

-- A check box and its label (not placed: an item or a grid places it).
-- enabled: optional function; off greys the box and its label.
local function MakeCheck(p, label, tip, get, set, enabled)
    local cb = CreateFrame("CheckButton", nil, p.body, "UICheckButtonTemplate")
    cb:SetSize(24, 24)
    local fs = cb:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    fs:SetPoint("LEFT", cb, "RIGHT", 4, 0)
    fs:SetText(label)
    cb.labelText = fs
    cb:SetScript("OnClick", function(self)
        set(self:GetChecked() and true or false)
        Changed()
        ReloadPage(p)
    end)
    Tip(cb, tip)
    function cb:Load()
        self:SetChecked(get() and true or false)
        local on = not enabled or enabled()
        self:SetEnabled(on)
        self.labelText:SetTextColor(on and 1 or 0.5, on and 1 or 0.5, on and 1 or 0.5)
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
    local function save(self)
        local v = tonumber(self:GetText())
        if v and v ~= tonumber(get()) then
            set(v)
            Changed()
        end
        self:SetText(Fmt(get()))
    end
    box:SetScript("OnEnterPressed", function(self)
        save(self)
        self:ClearFocus()
    end)
    box:SetScript("OnEditFocusLost", save)
    box:SetScript("OnEscapePressed", function(self)
        self:SetText(Fmt(get()))
        self:ClearFocus()
    end)
    Tip(box, tip)
    function box:Load()
        if not self:HasFocus() then self:SetText(Fmt(get())) end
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

-- A Blizzard panel button (not placed). Its width follows its text.
local function MakeButton(p, label, w, onClick, tip)
    local b = CreateFrame("Button", nil, p.body, "UIPanelButtonTemplate")
    b:SetSize(w, 22)
    b:SetText(label)
    b.minW = w
    b:SetScript("OnClick", function()
        onClick()
        Changed()
        ReloadPage(p)
    end)
    Tip(b, tip)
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

local function Clamp(v, lo, hi)
    return math.max(lo, math.min(hi, v))
end

local function Gear()
    return TRM:GearSettings()
end

-------------------------------------------------------------------------------
-- Pages
-------------------------------------------------------------------------------
local function BuildGeneral()
    local p = NewPage("general", "Troll Warrior Companion", L2("Your companion for Spirit-stacking Troll warriors on WoW Forever.", "Seu companheiro para guerreiros Troll que acumulam Espírito no WoW Forever."))
    Button(p, L2("Open the Troll Warrior Companion window", "Abrir a janela do Troll Warrior Companion"), 240, function()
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
    Check(p, L2("Show the regen window", "Mostrar a janela de regeneração"), L2("The floating window with in-combat and out-of-combat regen. Also: /trm", "A janela flutuante com a regeneração em combate e fora de combate. Também: /trm"),
        function() return TRM.db.hudShown end,
        function(v)
            TRM.db.hudShown = v
            if TRM.hud then TRM.hud:SetShown(v) end
        end)
    Check(p, L2("Lock its position", "Travar a posição"), L2("Stops the window from being dragged.", "Impede que a janela seja arrastada."),
        function() return TRM.db.locked end,
        function(v)
            TRM.db.locked = v
            TRM:ApplyLayout()
        end)
    Number(p, L2("Scale (0.5 - 2)", "Escala (0,5 - 2)"), L2("Size of the regen window.", "Tamanho da janela de regeneração."),
        function() return TRM.db.scale or 1 end,
        function(v)
            TRM.db.scale = Clamp(v, 0.5, 2)
            TRM:ApplyLayout()
        end)
    Number(p, L2("Background opacity (0.2 - 1)", "Opacidade do fundo (0,2 - 1)"), L2("How see-through the window background is.", "O quanto o fundo da janela é transparente."),
        function() return TRM.db.alpha or 0.85 end,
        function(v)
            TRM.db.alpha = Clamp(v, 0.2, 1)
            TRM:ApplyLayout()
        end)

    Header(p, L2("Fold away in combat", "Recolher em combate"))
    Note(p, L2("These parts of the regen window fold up (like an accordion) while you fight, and come back when combat ends.", "Estas partes da janela de regeneração se recolhem (como um acordeão) enquanto você luta e voltam quando o combate acaba."))
    local foldDefs = {}
    for _, d in ipairs(TRM.HUD_SECTIONS or {}) do foldDefs[#foldDefs + 1] = d end
    foldDefs[#foldDefs + 1] = { key = "solo", label = L2("Ready-to-solo line", "Linha de solo pronto"), raw = true }   -- (1.9.5)
    Grid(p, foldDefs, 3, function(s)
        return MakeCheck(p, s.raw and s.label or TRM.Translate(s.label), L2("Hidden while you're in combat; back when combat ends.", "Escondido enquanto você está em combate; volta quando o combate acaba."),
            function() return TRM:CombatCollapse(s.key) end,
            function(v) TRM:SetCombatCollapse(s.key, v) end)
    end)

    Header(p, L2("Buffs, pulls and the regen formula", "Buffs, lutas e a fórmula de regeneração"))
    Check(p, L2("Show optional buff categories", "Mostrar categorias opcionais de buffs"), L2("Extra buff slots in the Buffs tab and the buff icons. Also: /trm optional", "Espaços extras de buffs na aba Buffs e nos ícones de buffs. Também: /trm optional"),
        function() return TRM.db.showOptional end,
        function(v)
            TRM.db.showOptional = v
            TRM:MarkBuffsDirty()
        end)
    Number(p, L2("Shortest pull saved (seconds)", "Luta mais curta salva (segundos)"), L2("Fights shorter than this aren't saved in the pull log.", "Lutas mais curtas que isso não são salvas no histórico de lutas."),
        function() return TRM.db.minPullSeconds or 3 end,
        function(v) TRM.db.minPullSeconds = Clamp(v, 0, 120) end)
    Number(p, L2("Troll regen bonus", "Bônus de regeneração Troll"), L2("Regeneration racial multiplier on Spirit regen (guide value 1.2). Changes all regen numbers.", "Multiplicador racial Regeneration sobre a regeneração de Espírito (valor do guia: 1,2). Muda todos os números de regen."),   -- (1.9.4)
        function() return TRM.db.trollBonus end,
        function(v) TRM.db.trollBonus = Clamp(v, 0, 5) end)
    Number(p, L2("In-combat fraction", "Fração em combate"), L2("Share of Spirit regen that keeps going in combat (guide value 0.2). Changes all regen numbers.", "Parte da regeneração de Espírito que continua em combate (valor do guia: 0,2). Muda todos os números de regen."),   -- (1.9.4)
        function() return TRM.db.combatFraction end,
        function(v) TRM.db.combatFraction = Clamp(v, 0, 1) end)
end

local function BuildGearList()
    local p = NewPage("gearlist", L2("Gear list", "Lista de equipamento"), L2("How the Gear finder and BiS Set tabs choose items.", "Como as abas Achar equipamento e Melhor conjunto escolhem os itens."), true)
    Check(p, L2("Estimate the level of quest rewards", "Estimar o nível das recompensas de missão"),
        L2("Rewards with no required level are listed about 6 levels under their item level (close to the quest's level), ", "Recompensas sem nível exigido aparecem cerca de 6 níveis abaixo do nível do item (perto do nível da missão), ") ..
        L2("so a reward like Amberglow Talisman (item level 44) shows at ~38. Off: they list at their item level.", "então uma recompensa como Amberglow Talisman (nível de item 44) aparece em ~38. Desligado: aparecem no nível do item."),
        function() return TRM.db.estimateQuestLevel ~= false end,
        function(v) TRM.db.estimateQuestLevel = v end)
    Check(p, L2("Spirit suffix hints (Whale / Boar)", "Dicas de sufixos de Espírito (Whale / Boar)"),
        L2("Shows which random suffixes carry Spirit, and how much for each slot at your level, in the gear tab and the BiS slot tooltips.", "Mostra quais sufixos aleatórios trazem Espírito, e quanto em cada espaço no seu nível, na aba de equipamento e nas dicas dos espaços do Melhor conjunto."),
        function() return TRM.db.showSuffixHints ~= false end,
        function(v) TRM.db.showSuffixHints = v end)
    Check(p, L2("Include HP5 gear", "Incluir equipamento com HP5"), L2("1 HP5 counts like 2 Spirit in the score.", "1 de HP5 conta como 2 de Espírito na pontuação."),
        function() return Gear().hp5 end, function(v) Gear().hp5 = v end)
    Check(p, L2("Hide items above my level", "Esconder itens acima do meu nível"), L2("The gear list only shows what you can wear now.", "A lista de equipamento mostra só o que você pode usar agora."),
        function() return Gear().hideAbove end, function(v) Gear().hideAbove = v end)
    Check(p, L2("Show items I hid", "Mostrar itens que eu escondi"), L2("Items you right-clicked away in the gear list.", "Itens que você escondeu com o botão direito na lista de equipamento."),
        function() return Gear().showHidden end, function(v) Gear().showHidden = v end)
    Space(p, GAP)          -- the button stands apart from the switches above
    Button(p, L2("Rescan the game's item data", "Reler os dados de itens do jogo"), 220, function()
        TRM.Scanner:Start(true)
        TRM:Print(L2("rebuilding the Spirit gear database in the background (pauses in combat).", "refazendo o banco de equipamento de Espírito em segundo plano (pausa em combate)."))
    end, L2("Rebuilds the Spirit / HP5 gear database from scratch. Also: /trm rescan", "Refaz do zero o banco de equipamento de Espírito / HP5. Também: /trm rescan"))
end

local function BuildWeapons()
    local p = NewPage("weapons", L2("Weapons and armor", "Armas e armaduras"),
        L2("What the gear lists and Spirit Watch may suggest. Saved per character. Changes nothing in the game.", "O que as listas de equipamento e o Spirit Watch podem sugerir. Salvo por personagem. Não muda nada no jogo."), true)
    Header(p, L2("Weapons", "Armas"))
    Grid(p, TRM.TYPE_DEFS.weapons, 3, function(d)
        return MakeCheck(p, TRM.Translate(d.label), nil,
            function() return TRM:TypeEnabled(d) end,
            function(v) TRM:SetTypeEnabled(d.key, v) end)
    end)
    Header(p, L2("Armor", "Armadura"))
    Grid(p, TRM.TYPE_DEFS.armor, 3, function(d)
        return MakeCheck(p, TRM.Translate(d.label), d.key == "cloth" and L2("Cloaks always count, whatever this says.", "Capas sempre contam, não importa o que diga aqui.") or nil,
            function() return TRM:TypeEnabled(d) end,
            function(v) TRM:SetTypeEnabled(d.key, v) end)
    end)
    Space(p, GAP)          -- the level caps are a second group under the armor types
    Check(p, L2("Leather only up to level ", "Couro só até o nível ") .. TRM.LEATHER_MAX_LEVEL, L2("Past that, mail and plate win.", "Depois disso, malha e placas ganham."),
        function() return Gear().capLeather end, function(v) Gear().capLeather = v end)
    Check(p, L2("Mail only up to level ", "Malha só até o nível ") .. TRM.MAIL_MAX_LEVEL, L2("Warriors are in plate by then.", "Nessa altura os guerreiros já usam placas."),
        function() return Gear().capMail end, function(v) Gear().capMail = v end)
    Space(p, GAP)
    Button(p, L2("Automatic", "Automático"), 120, function()
        local g = Gear()
        g.allow = {}
        g.capLeather, g.capMail = true, true
    end, L2("Back to the defaults: every warrior weapon, no cloth, leather until 40, mail until 50.", "Volta ao padrão: todas as armas de guerreiro, sem tecido, couro até 40, malha até 50."))
end

local WEIGHT_ROWS = {
    { "spi", "Spirit" }, { "hp5", "HP5" }, { "sta", "Stamina" }, { "str", "Strength" },
    { "agi", "Agility" }, { "armor", "Armor" },
    { "hit", "Hit rating" }, { "crit", "Crit rating" }, { "def", "Defense" },
    { "hitPct", "% Hit" }, { "critPct", "% Crit" }, { "dps", "Weapon DPS" },
}

local function BuildWeights()
    local p = NewPage("weights", L2("Stat weights", "Pesos dos atributos"),
        L2("Gear score = each stat x its weight (0 to 10). 1 HP5 is worth about 2 Spirit of in-combat regen.", "Pontuação do equipamento = cada atributo x o seu peso (0 a 10). 1 de HP5 vale cerca de 2 de Espírito em regeneração em combate."), true)
    Note(p, L2("Type a value and press Enter. Also: /trm weight <stat> <value>", "Digite um valor e aperte Enter. Também: /trm weight <stat> <value>"))
    Space(p, GAP)
    local cells = {}
    for i, row in ipairs(WEIGHT_ROWS) do
        cells[i] = MakeNumber(p, TRM.Translate(row[2]), nil,
            function() return TRM:Weights()[row[1]] end,
            function(v)
                TRM.db.weights = TRM.db.weights or {}
                TRM.db.weights[row[1]] = Clamp(v, 0, 10)   -- (1.9.4) 0..10
                TRM:InvalidateScores()
            end, { labelW = 120 })
    end
    NumGrid(p, cells, 2)
    Space(p, GAP)
    Button(p, L2("Reset values", "Restaurar valores"), 120, function()
        -- (1.9.4) ask first
        TRM:Confirm(L2("Reset every stat weight to the built-in values?", "Restaurar todos os pesos para os valores padrão?"), function()
            TRM.db.weights = {}
            TRM:InvalidateScores()
            Changed()       -- the yes comes after the button's own refresh: lists follow now
            ReloadPage(p)   -- show the built-in values at once
        end)
    end, L2("Back to the built-in weights. Also: /trm weight reset", "Volta aos pesos padrão. Também: /trm weight reset"))
end

-- Tank (Protection) weights: what the item tooltips' Tank line is based on.
-- Regen uses the Stat weights page above. (1.9.8) Fury is gone.
local function BuildSpecWeights()
    local p = NewPage("specweights", L2("Tank weights", "Pesos de tanque"),
        L2("Item tooltips compare items for tanking (Protection) with these weights. Spirit and HP5 lead: they follow your Regen weights (Stat weights page) unless you set them here.", "As dicas de item comparam itens para tanquear (Proteção) com estes pesos. Espírito e HP5 lideram: seguem os seus pesos de regeneração (página Pesos dos atributos), a não ser que você os defina aqui."), true)
    Note(p, L2("Type a value and press Enter. 0 = the stat doesn't count. Also: /trm specweight prot str 1.2", "Digite um valor e aperte Enter. 0 = o atributo não conta. Também: /trm specweight prot str 1.2"))
    -- (1.9.9) the gear score itself can use these (Spirit + Tank)
    Check(p, L2("Gear score: Spirit + Tank", "Pontuação do equipamento: Espírito + Tanque"),
        L2("Every list, target and upgrade ranks gear by Spirit and HP5 first, then these tank stats. Off: your Regen weights only (Stat weights page).",
            "Todas as listas, alvos e melhorias ordenam o equipamento por Espírito e HP5 primeiro, depois estes atributos de tanque. Desligado: só os seus pesos de regeneração (página Pesos dos atributos)."),
        function() return TRM:ScoreTank() end,
        function(v) TRM.db.scoreTank = v and true or false; TRM:InvalidateScores() end)
    local C = TRM.SpecCompare
    for _, key in ipairs({ "prot" }) do
        Header(p, L2("Tank (Protection)", "Tanque (Proteção)"))
        local cells = {}
        for i, row in ipairs(C.STATS) do
            cells[i] = MakeNumber(p, TRM.Translate(row[2]), nil,
                function() return C:Weights(key)[row[1]] end,
                function(v) C:SetWeight(key, row[1], v) end, { labelW = 120 })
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
    local p = NewPage("display", L2("Display", "Exibição"), L2("Where Troll Warrior Companion shows its numbers.", "Onde o Troll Warrior Companion mostra os seus números."), true)
    -- (2.5.0) the same switches as before, in four groups
    Header(p, L2("Item tooltips", "Dicas de item"))
    Check(p, L2("Item tooltips: regen value and upgrade", "Dicas de item: valor de regeneração e melhoria"),
        L2("Spirit and HP5 as in-combat hp/s, and the gear score gained over what you wear in that slot.", "Espírito e HP5 como hp/s em combate, e a pontuação ganha sobre o que você usa naquele espaço."),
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
    Check(p, L2("Minimap icon", "Ícone no minimapa"), L2("Left-click: regen window. Right-click: the Companion. Also: /trm minimap", "Clique esquerdo: janela de regeneração. Clique direito: o Companion. Também: /trm minimap"),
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
    Check(p, L2("Chat alert for new upgrades in your bags", "Aviso no chat de melhorias novas nas suas bolsas"), L2("One line in chat when you loot or buy a Spirit / HP5 upgrade.", "Uma linha no chat quando você pega ou compra uma melhoria de Espírito / HP5."),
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
    if Options.ready then return end
    Options.ready = true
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
    -- a first layout at the fallback width; each page lays out again when shown
    for _, key in ipairs(ORDER) do
        if pages[key] then Relayout(pages[key]) end
    end
    TRM.memBuild = TRM.memBuild or {}
    TRM.memBuild.options = math.max(0, collectgarbage("count") - memStart)
    Options.sub = {}
    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        category = Settings.RegisterCanvasLayoutCategory(pages.general, "Troll Warrior Companion")
        if Settings.RegisterCanvasLayoutSubcategory then
            for _, key in ipairs(ORDER) do
                if key ~= "general" and pages[key] then
                    Options.sub[key] = Settings.RegisterCanvasLayoutSubcategory(category, pages[key], pages[key].name)
                end
            end
        end
        Settings.RegisterAddOnCategory(category)
    elseif InterfaceOptions_AddCategory then
        for _, key in ipairs(ORDER) do
            if pages[key] then InterfaceOptions_AddCategory(pages[key]) end
        end
    end
end

local function CategoryID(c)
    if not c then return nil end
    if c.GetID then return c:GetID() end
    return c.ID
end

-- Opens the options, on one page when `key` is given ("weapons", "weights"...).
-- (1.9.5) fromTab: the Companion tab we came from. When the game's options panel closes, the Companion comes back on it.
function TRM:OpenOptions(key, fromTab)
    if not Options.ready then self:InitOptions() end
    Options.reopenTab = fromTab
    if Settings and Settings.OpenToCategory and category then
        local id = CategoryID(key and Options.sub[key]) or CategoryID(category)
        if not pcall(Settings.OpenToCategory, id) then
            pcall(Settings.OpenToCategory, CategoryID(category))
        end
    elseif InterfaceOptionsFrame_OpenToCategory then
        local page = pages[key or "general"] or pages.general
        InterfaceOptionsFrame_OpenToCategory(page)
        InterfaceOptionsFrame_OpenToCategory(page)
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
