-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local Skin = TRM.Skin
local BK = TRM.BookUI

-------------------------------------------------------------------------------
-- Upgrades tab ("Easy upgrades"): items that beat what you wear by your Regen
-- weights, up to 2 levels above you, that are easy to get:
--   guaranteed  quest rewards, with Map to open the quest's zone
--   boss drops  from the Dungeons tab's bosses near your level, with Farm
--   craft       (1.7.0) crafted items and their profession
-- (2.2.0) Quests, reputation and recipes come from TRC's own item database
-- (TRM.ItemSource), no other add-on.
-- (1.7.0) a level range button (up to +0 / +2 / +5 / +10 levels above you),
-- and an icon on every group header.
-- Cloth / Leather / Mail / Plate switches choose the armor types listed.
-- (2.4.4) Items on the MMONerds pre-raid list carry their rank after the name,
-- and a "Pre-BiS options" group gives, for each guide slot where you don't
-- have its BiS yet, the best pick you don't have (the next one in the source
-- line), with the guide's source; Farm when a known boss drops it. From level
-- 58 the group leads the list, below that it closes it.
-- (2.5.0) The shared layout (docs/LAYOUT.md): Skin.PageHeader, one Skin.Toolbar,
-- Skin.Columns for the row columns, Skin.EmptyState; the y arithmetic is in
-- BuildUpgrades.
-------------------------------------------------------------------------------
local function PT() return TRM.db and TRM.db.lang == "pt" end
local function L(en, pt) return PT() and pt or en end

-- " (lvl 13-18)", or nothing when the dungeon's level is not known (2.2.0)
local function LevelTag(d)
    local D = TRM.Dungeon
    local lv = D and D.LevelText and D:LevelText(d)
    return lv and (" (" .. L("lvl ", "nível ") .. lv .. ")") or ""
end

-- (2.3.1) each group shows at most 20 rows: the header says so
local GROUP_CAP = 20
local function Shown(n) return math.min(n, GROUP_CAP) end
local function More(n)
    return n > GROUP_CAP and string.format(L("  -  +%d more not shown", "  -  +%d a mais não mostrados"), n - GROUP_CAP) or ""
end

-- (2.5.0) the row's columns, from Skin.Columns on the row's width (the item and
-- its source are the flexible column; the three right-hand columns are fixed,
-- 8 px apart): slot 88, gain 104, button 64. They are anchored from the row's
-- right edge, so their offsets do not depend on the page width: BuildUpgrades
-- reads them (and the column labels' offsets) from one Columns object.
local COL_SLOT_W, COL_GAIN_W, COL_GO_W = 88, 104, 64
local COL_TEXT_X = 44                       -- icon (28) + its padding, from the row's left
local ROW_PAD = 8                           -- the row's right padding (the Farm / Map button's right edge)
local LIST_ROW_R = 5                        -- Skin.List: a row ends 5 px inside the list

-- (2.4.4) the "Pre-BiS options" group
local GUIDE_ICON = "Interface\\Icons\\INV_Shield_06"
local GUIDE_FIRST_LEVEL = 58                -- pre-raid gear: from here the group comes first

-- name, link, icon, quality and level of an item the guide names (the game may
-- not have sent it yet: asked for, the page redraws when it comes)
local function GuideItem(id)
    local GetInfo = TRM.API and TRM.API.GetItemInfo
    local name, link, quality, ilvl, req, tex
    if GetInfo then
        local ok, n, l, q, il, rq, _, _, _, _, t = pcall(GetInfo, id)
        if ok then name, link, quality, ilvl, req, tex = n, l, q, il, rq, t end
    end
    if not name and BK.WaitItem then BK.WaitItem(id) end
    local level = (type(req) == "number" and req > 0) and req or (type(ilvl) == "number" and ilvl) or 0
    return { id = id, name = name or L("Loading the item...", "Carregando o item..."), link = link, quality = quality,
        icon = tex or (BK.ItemIconFor and BK.ItemIconFor(id)) or "Interface\\Icons\\INV_Misc_QuestionMark", level = level }
end

-- the group: a header, then one row per guide slot without its BiS
local function GuideRows()
    local TB = TRM.TankBis
    if not (TB and TB.GuideSlots) then return nil end
    local slots = TB:GuideSlots()
    local rows = {}
    for _, s in ipairs(slots) do
        local opts = TB:NextOptions(s, 2)
        if #opts > 0 then
            rows[#rows + 1] = { it = GuideItem(opts[1][1]), gain = 0, slot = s.name, guideOpt = opts[1], also = opts[2] }
        end
    end
    local best, _, total = TB:GuideProgress(slots)
    table.insert(rows, 1, { header = L("Pre-BiS options (MMONerds)", "Opções pré-BiS (MMONerds)"), icon = GUIDE_ICON,
        sub = #rows > 0 and string.format(L("%d of %d slots have its BiS  -  the best pick you don't have yet",
            "%d de %d espaços com o BiS dele  -  a melhor escolha que você ainda não tem"), best, total)
            or L("you have the guide's best pick in every slot", "você tem a melhor escolha do guia em todos os espaços") })
    return rows
end

local function BuildUpgrades(page)
    -- (2.5.0) the shared layout, from the top of the page (834 x 584 at the smallest):
    --   header   y 0 .. -28   "Easy upgrades" + one dim line of explanation (hover: all of it)
    --   toolbar  y -36 .. -58 [For you now | Crafting by level]  [Up to +N levels]     Show: armor types
    --   labels   y -66 .. -78 Item / where to get it | Slot | Gain | (button)
    --   list     y -82 .. 20 above the foot: 482 high = 11 rows of 40 + 4 (was 10)
    --   foot     the click hint (left) and the list's "1-11 of 40" (right), 6 above the page's foot
    page.head = Skin.PageHeader(page, "Easy upgrades", "Melhorias fáceis")
    local tb = Skin.Toolbar(page, page.head)
    page.types = BK.ArmorToggles(tb, function() TRM:RefreshBook() end)
    -- (1.9.0) two views: what beats your gear now, and the crafting guide by level
    page.mode = Skin.Segmented(tb, {
        { "now", L("For you now", "Para você agora"), L("Quest, reputation, boss and crafted items that beat what you wear, near your level.",
            "Itens de missão, reputação, chefe e craft que superam o que você usa, perto do seu nível.") },
        { "craft", L("Crafting by level", "Craft por nível"), L("Every crafted Spirit / HP5 piece of your types, level 1 to 60, against the best item that isn't crafted. Star = far above it.",
            "Cada peça de Espírito / HP5 fabricável dos seus tipos, do nível 1 ao 60, contra o melhor item que não é fabricado. Estrela = bem acima dele.") },
    }, 148, function(k)
        TRM.db.upgradeMode = k
        page.at = nil
        TRM:RefreshBook()
    end)
    page.range = Skin.Button(tb, "", 112, Skin.ROW, function()
        local steps = { 0, 2, 5, 10 }
        local cur, nxt = tonumber(TRM.db.upgradeAhead) or 2, 2
        for i, v in ipairs(steps) do
            if v == cur then nxt = steps[i % #steps + 1] end
        end
        TRM.db.upgradeAhead = nxt
        page.at = nil
        TRM:RefreshBook()
    end, L("How far above your level to look: +0, +2, +5 or +10 levels.", "Até quantos níveis acima do seu procurar: +0, +2, +5 ou +10."))
    tb:Add(page.mode)
    tb:Spacer()
    tb:Add(page.range, { min = 112 })       -- 112: "Up to +2 levels" and "+10" keep the same width
    tb:AddRight(page.types)

    -- the row's right-hand columns (see the constants above)
    local cols = Skin.Columns(nil, { "*", COL_SLOT_W, COL_GAIN_W, COL_GO_W, gap = Skin.GAP })
    cols:Layout(834)
    local GO_R = ROW_PAD + cols:R(4)                  -- 8
    local GAIN_R = ROW_PAD + cols:R(3)                -- 80
    local SLOT_R = ROW_PAD + cols:R(2)                -- 192
    local COLS_Y = tb.bottom                          -- -66
    local LIST_TOP = COLS_Y - 12 - Skin.GAP_S         -- -82: the labels are 12 high, 4 above the list

    -- column labels, on the same right-hand offsets as the row columns below
    local function ColLabel(justify, rightX, w)
        local fs = Skin.RoleText(page, "label", justify)
        fs:SetWidth(w)
        fs:SetHeight(12)
        fs:SetWordWrap(false)
        fs:SetPoint("TOPRIGHT", page, "TOPRIGHT", -(LIST_ROW_R + rightX), COLS_Y)
        return fs
    end
    page.colItem = Skin.RoleText(page, "label")
    page.colItem:SetPoint("TOPLEFT", page, "TOPLEFT", COL_TEXT_X, COLS_Y)
    page.colItem:SetHeight(12)
    page.colItem:SetWordWrap(false)
    page.colSlot = ColLabel("LEFT", SLOT_R, COL_SLOT_W)
    page.colGain = ColLabel("RIGHT", GAIN_R, COL_GAIN_W)

    page.list = Skin.List(page, 40, 11, function(parent)
        local r = Skin.ItemRow(parent, 40)
        r.go = Skin.Button(r.fg, L("Map", "Mapa"), COL_GO_W, Skin.ROW_S, function(btn)
            if btn.quest then TRM.Quest:ShowOnMap(btn.quest)
            elseif btn.rep then TRM.Rep.ShowVendor(btn.rep)
            elseif btn.craft then TRM.Craft.ShowVendor(btn.craft.e)
            elseif btn.boss then TRM.Dungeon:SetTarget(btn.dungeon.key, btn.boss.name) end
        end)
        r.go:SetPoint("RIGHT", r, "RIGHT", -GO_R, 0)
        r.go:HookScript("OnEnter", function(btn)
            GameTooltip:SetOwner(btn, "ANCHOR_TOP")
            GameTooltip:SetText(btn.quest and L("Open the quest's zone on your map", "Abrir no mapa a zona da missão")
                or btn.rep and L("Open the quartermaster's zone on your map", "Abrir no mapa a zona do vendedor da facção")
                or btn.craft and L("Mark the recipe vendor on your map", "Marcar no mapa o vendedor da receita")
                or L("Make this boss your farm target", "Fazer deste chefe o seu alvo de farm"), 1, 1, 1)
            GameTooltip:Show()
        end)
        r.go:HookScript("OnLeave", GameTooltip_Hide)
        -- the columns: gain (+N over level and Spirit), slot; the source line
        -- ends where the gain column starts
        r.right:ClearAllPoints()
        r.right:SetPoint("TOPRIGHT", r, "TOPRIGHT", -GAIN_R, -6)
        r.right:SetWidth(COL_GAIN_W)
        r.right:SetWordWrap(false)
        r.right2:ClearAllPoints()
        r.right2:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -GAIN_R, 6)
        r.right2:SetWidth(COL_GAIN_W)
        r.right2:SetWordWrap(false)
        r.slot = Skin.Text(r.fg, "GameFontHighlightSmall", nil, "LEFT")
        r.slot:SetTextColor(Skin.BEIGE_DIM[1], Skin.BEIGE_DIM[2], Skin.BEIGE_DIM[3])
        r.slot:SetPoint("TOPRIGHT", r, "TOPRIGHT", -SLOT_R, -8)
        r.slot:SetWidth(COL_SLOT_W)
        r.slot:SetWordWrap(false)
        r.left:ClearAllPoints()
        r.left:SetPoint("TOPLEFT", r, "TOPLEFT", COL_TEXT_X, -6)
        r.left:SetPoint("RIGHT", r.slot, "LEFT", -8, 0)
        r.sub:ClearAllPoints()
        r.sub:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", COL_TEXT_X, 6)
        r.sub:SetPoint("RIGHT", r.right2, "LEFT", -8, 0)
        r:SetScript("OnEnter", function(self)
            if not self.link then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetHyperlink(self.link)
            -- (2.4.0) the source line is one line in the row: all of it here
            if self.where then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine(self.where, 0.86, 0.79, 0.63, true)
            end
            -- (2.4.4) on the MMONerds pre-raid list: its rank, where, the source
            if self.guideId and TRM.TankBis and TRM.TankBis.AddGuideTooltip then TRM.TankBis:AddGuideTooltip(self.guideId) end
            Skin.AddClickHint(GameTooltip, "Shift-click: link  -  Ctrl-click: try on  -  Right-click: wishlist",
                "Shift + clique: link  -  Ctrl + clique: provar  -  Botão direito: lista de desejos")
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", GameTooltip_Hide)
        -- (2.3.1) shift-click links the item, ctrl-click tries it on
        r:SetScript("OnClick", function(self)
            if self.link and IsModifiedClick("CHATLINK") and ChatEdit_InsertLink then
                ChatEdit_InsertLink(self.link)
            elseif self.link and IsModifiedClick("DRESSUP") and DressUpItemLink then
                DressUpItemLink(self.link)
            end
        end)
        return r
    end, function(r, e)
        local header = e.header ~= nil
        r.icon:SetShown(not header or e.icon ~= nil)
        r.iconBorder:SetShown(not header)
        r.sub:SetShown(not header)
        r.right:SetShown(not header)
        r.right2:SetShown(not header)
        r.slot:SetShown(not header)
        r.go:SetShown(not header)
        r.bar:SetShown(not header)
        r.hl:SetShown(not header)
        if r.SetBackdropColor then
            r:SetBackdropColor(header and 0 or Skin.IRON_2[1], header and 0 or Skin.IRON_2[2], header and 0 or Skin.IRON_2[3], header and 0 or 0.97)
            r:SetBackdropBorderColor(Skin.ROW_EDGE[1], Skin.ROW_EDGE[2], Skin.ROW_EDGE[3], header and 0 or 1)
        end
        if header then
            r.link, r.where, r.guideId = nil, nil, nil
            r:SetStar(nil)
            r.light:SetShown(false)
            if e.icon then
                r.icon:SetTexture(e.icon)
                r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            end
            -- a group header: its title in the accent colour, the count beside it, a rule under it
            r.left:ClearAllPoints()
            r.left:SetPoint("LEFT", r, "LEFT", COL_TEXT_X, 0)
            r.left:SetPoint("RIGHT", r, "RIGHT", -8, 0)
            r.left:SetText(Skin.HEX.accent .. e.header .. "|r  |cffa09d97" .. e.sub .. "|r")
            if not r.rule then
                r.rule = Skin.Hairline(r, Skin.LINE, 1, "ARTWORK")
                r.rule:SetPoint("BOTTOMLEFT", 6, 0)
                r.rule:SetPoint("BOTTOMRIGHT", -6, 0)
            end
            r.rule:Show()
            return
        end
        if r.rule then r.rule:Hide() end
        r.light:SetShown(true)
        r.left:ClearAllPoints()
        r.left:SetPoint("TOPLEFT", r, "TOPLEFT", COL_TEXT_X, -6)
        r.left:SetPoint("RIGHT", r.slot, "LEFT", -8, 0)
        local it = e.it
        r.link = it.link
        r.guideId = it.id
        r:SetStar(it.id)
        r.bar:SetValue(0)
        r.icon:SetTexture(it.icon)
        local hex = "ffffffff"
        if it.quality and TRM.API.GetItemQualityColor then
            local cr, cg, cb, h = TRM.API.GetItemQualityColor(it.quality)
            if cr then r.iconBorder:SetVertexColor(cr, cg, cb, 1) end
            hex = h or hex
        end
        -- (2.4.0) the name alone on line 1; the slot has its own column
        -- (2.4.4) an item on the MMONerds list: its rank after the name (the
        -- Pre-BiS rows have it in their own column)
        local tag = not e.guideOpt and TRM.TankBis and TRM.TankBis.GuideTag and TRM.TankBis:GuideTag(it.id)
        r.left:SetText(string.format("|c%s%s|r", hex, it.name) .. (tag and ("  " .. tag) or ""))
        r.slot:SetText(TRM.Translate(e.slot or ""))
        r.go.craft, r.go.rep = nil, nil
        local src
        if e.guideOpt then
            -- (2.4.4) the guide's source; the slot's next pick after it; Farm when a boss drops it
            local TB = TRM.TankBis
            src = TB:SourceText(it.id) or L("Source unknown", "Fonte desconhecida")
            if e.also then
                local ok, alsoName = pcall(TRM.API.GetItemInfo, e.also[1])
                src = src .. L("   -   next: ", "   -   depois: ") .. ((ok and alsoName) or ("item " .. e.also[1]))
                    .. " (" .. TB:RankName(e.also[2]) .. ")"
            end
            local boss, dungeon
            if TRM.Wish then boss, dungeon = TRM.Wish:DropFor(it.id) end
            r.go:SetText(L("Farm", "Farmar"))
            r.go.quest, r.go.boss, r.go.dungeon = nil, boss, dungeon
            r.go:SetShown(boss ~= nil and dungeon ~= nil)
        elseif e.quest then
            src = TRM.Quest.Line(e.quest)
            r.go:SetText(L("Map", "Mapa"))
            r.go.quest, r.go.boss, r.go.dungeon = e.quest, nil, nil
            r.go:SetShown(e.quest.zoneId ~= nil)
        elseif e.rep then
            -- (1.8.9) "Honored with Darkspear Raiders (you: Friendly) - Creeg Bothunk, The Barrens"
            local need, at = TRM.Rep.Lines(e.rep)
            src = need .. (at and (" - " .. at) or "")
            r.go:SetText(L("Map", "Mapa"))
            r.go.quest, r.go.boss, r.go.dungeon, r.go.rep = nil, nil, nil, e.rep
            r.go:SetShown(e.rep.vendors[1] ~= nil)
        elseif e.guide then
            -- (1.9.0) crafting guide row: profession, your skill
            src = TRM.Craft.Line(e.guide)
            r.go:SetText(L("Map", "Mapa"))
            r.go.quest, r.go.boss, r.go.dungeon, r.go.craft = nil, nil, nil, e.guide
            r.go:SetShown(TRM.Craft.Vendor(e.guide.e) ~= nil)
        elseif e.craft then
            src = TRM.Craft.Line(e.craft)
            r.go:SetText(L("Map", "Mapa"))
            r.go.quest, r.go.boss, r.go.dungeon, r.go.craft = nil, nil, nil, e.craft
            r.go:SetShown(TRM.Craft.Vendor(e.craft.e) ~= nil)
        else
            -- (2.2.0) a "Trash drops" list reads as the dungeon's trash
            src = e.boss.trash
                and string.format(L("Drops from the trash mobs of %s%s", "Cai dos mobs comuns de %s%s"), e.dungeon.name, LevelTag(e.dungeon))
                or string.format(L("Drops from %s, %s%s", "Cai de %s, %s%s"), e.boss.name, e.dungeon.name, LevelTag(e.dungeon))
            r.go:SetText(L("Farm", "Farmar"))   -- (2.3.1)
            r.go.quest, r.go.boss, r.go.dungeon = nil, e.boss, e.dungeon
            r.go:SetShown(true)
        end
        r.where = src
        r.sub:SetText(Skin.HEX.accent .. src .. "|r")
        -- gain column: "+N" over the item's level and Spirit (the numbers stay put
        -- when there is no button: the columns line up down the whole list)
        r.right:SetText(string.format("+%.0f", e.gain))
        r.right2:SetText(string.format(L("lvl %s%d  %d Spi", "nív %s%d  %d Esp"), it.estimated and "~" or "", it.level, it.spi or 0))
        if e.guideOpt then
            -- (2.4.4) the guide's rank instead of a gain; the item's level under it
            local TB = TRM.TankBis
            r.right:SetText(TB:RankText(e.guideOpt[2]) .. (e.guideOpt[3] and "  |cffa09c92Off|r" or ""))
            r.right2:SetText((it.level or 0) > 0 and string.format(L("lvl %d", "nív %d"), it.level) or "")
        end
        if e.guide then
            -- against the best item that isn't crafted, wearable by its level
            local g = e.guide
            if g.best == 0 then
                r.right:SetText(L("|cffffd100* only one|r", "|cffffd100* único|r"))
            elseif g.outlier then
                r.right:SetText(string.format(L("|cffffd100* +%.0f%%|r", "|cffffd100* +%.0f%%|r"), g.pct))
            else
                r.right:SetText(string.format("|cffa09c92%+.0f%%|r", g.pct or 0))
            end
        end
    end)
    page.list:SetPoint("TOPLEFT", page, "TOPLEFT", 0, LIST_TOP)         -- under the column labels
    page.list:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 20)
    -- the click hint once, under the list, left of its "1-11 of 40"
    page.hint = Skin.HintLine(page, "Shift-click: link  -  Ctrl-click: try on  -  Right-click: wishlist",
        "Shift + clique: link  -  Ctrl + clique: provar  -  Botão direito: lista de desejos")
    page.hint:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 0, 6)
    page.hint:SetPoint("RIGHT", page.list.footer, "LEFT", -Skin.GAP, 0)
    -- nothing to list: a state in the list's own area
    page.empty = Skin.EmptyState(page.list, "", "", {})
    page.empty:Hide()
end

-- the empty state's text, or none
local function SetEmpty(page, en, pt)
    if en and en ~= "" then
        page.empty:Set(en, pt)
        page.empty:Show()
    else
        page.empty:Hide()
    end
end

-- the list is worked out again at most every 5 s (it reads the whole gear list)
local function RefreshUpgrades(page)
    page.head:SetTitle("Easy upgrades", "Melhorias fáceis")
    local ahead = tonumber(TRM.db.upgradeAhead) or 2
    page.range:SetText(string.format(L("Up to +%d levels", "Até +%d níveis"), ahead))
    -- (1.9.9) the score in use: Spirit + Tank (default) or Regen
    local by = TRM:ScoreTank() and L("the Spirit + Tank score", "a pontuação Espírito + Tanque") or L("your Regen weights", "os seus pesos de Regen")
    -- (2.2.0) quests, reputation and recipes: TRC's own item database. (2.4.0) One
    -- line; hover it for all of it.
    page.head:SetSubtitle((ahead == 0 and string.format(L("Better than what you wear by %s, at your level.  +N = score gained.  Data: TRC's item database",
        "Melhor do que o que você usa por %s, no seu nível.  +N = pontuação ganha.  Dados: banco de itens do TRC"), by)
        or string.format(L("Better than what you wear by %s, up to %d levels above you.  +N = score gained.  Data: TRC's item database",
        "Melhor do que o que você usa por %s, até %d níveis acima.  +N = pontuação ganha.  Dados: banco de itens do TRC"), by, ahead))
        .. (TRM.Quest:Available() and "" or L(" (not loaded)", " (não carregado)")))
    -- column labels above the list
    page.colItem:SetText(L("Item  /  where to get it", "Item  /  onde conseguir"))
    page.colSlot:SetText(L("Slot", "Posição"))
    page.colGain:SetText(TRM.db.upgradeMode == "craft" and L("vs best", "vs melhor") or L("Gain", "Ganho"))
    page.types:Update()
    local key = table.concat({ tostring(TRM:TypeEnabled(TRM.TYPE_DEFS.armor[1])), tostring(TRM:TypeEnabled(TRM.TYPE_DEFS.armor[2])),
        tostring(TRM:TypeEnabled(TRM.TYPE_DEFS.armor[3])), tostring(TRM:TypeEnabled(TRM.TYPE_DEFS.armor[4])) }, ",")
    local mode = TRM.db.upgradeMode == "craft" and "craft" or "now"
    page.mode:Select(mode)
    page.range:SetShown(mode == "now")
    if mode == "craft" then
        page.head:SetSubtitle(L("Crafted Spirit / HP5 gear of your types by level, vs the best item that isn't crafted up to that level.  * = 20%+ above it (or the only one).  Recipes: TRC's item database.",
            "Equipamento de Espírito / HP5 fabricável dos seus tipos por nível, contra o melhor item não fabricado até aquele nível.  * = 20%+ acima dele (ou o único).  Receitas: banco de itens do TRC."))
    end
    if mode == "craft" and (not page.at or GetTime() - page.at > 5 or page.key ~= key .. "craft") then
        page.at, page.key = GetTime(), key .. "craft"
        local guide, pending = {}, 0
        if TRM.Craft and TRM.Craft:Available() then guide, pending = TRM.Craft:Guide() end
        local rows, band, bandRows, stars = {}, nil, nil, 0
        local function Close()
            if band then
                bandRows.sub = string.format(L("%d items, %d far above the rest", "%d itens, %d bem acima do resto"), bandRows.n, stars)
            end
        end
        for _, g in ipairs(guide) do
            local b = math.floor((math.max(1, g.it.level or 1) - 1) / 10)
            if b ~= band then
                Close()
                band, stars = b, 0
                bandRows = { header = string.format(L("Levels %d-%d", "Níveis %d-%d"), b * 10 + 1, b * 10 + 10),
                    icon = TRM.Craft.HEADER_ICON, sub = "", n = 0 }
                rows[#rows + 1] = bandRows
            end
            bandRows.n = bandRows.n + 1
            if g.outlier then stars = stars + 1 end
            rows[#rows + 1] = { it = g.it, gain = g.gain or 0, slot = g.it.equipLoc and _G[g.it.equipLoc] or "", guide = g }
        end
        Close()
        page.rows = rows
        page.pending = pending
        page.list.offset = 0
    elseif mode == "now" and (not page.at or GetTime() - page.at > 5 or page.key ~= key) then
        page.at, page.key = GetTime(), key
        local quests, bosses, crafts, reps = TRM:EasyUpgrades()
        crafts, reps = crafts or {}, reps or {}
        local rows = {}
        if #quests > 0 then
            rows[#rows + 1] = { header = L("Guaranteed: quest rewards", "Garantidos: recompensas de missão"),
                icon = "Interface\\Icons\\INV_Misc_Note_02",
                sub = string.format(L("%d for your level", "%d para o seu nível"), Shown(#quests)) .. More(#quests) }
            for i = 1, Shown(#quests) do rows[#rows + 1] = quests[i] end
        end
        -- (1.8.9) bought from a faction's quartermaster ((2.2.0) TRC's item database)
        if #reps > 0 then
            rows[#rows + 1] = { header = L("Reputation rewards", "Recompensas de reputação"),
                icon = "Interface\\Icons\\INV_Misc_Token_ArgentDawn",
                sub = string.format(L("%d from quartermasters", "%d de vendedores de facção"), Shown(#reps)) .. More(#reps) }
            for i = 1, Shown(#reps) do rows[#rows + 1] = reps[i] end
        end
        if #bosses > 0 then
            rows[#rows + 1] = { header = L("Boss drops near your level", "Loot de chefes perto do seu nível"),
                icon = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01",
                sub = string.format(L("%d bosses in the Dungeons tab", "%d chefes na aba Masmorras"), Shown(#bosses)) .. More(#bosses) }
            for i = 1, Shown(#bosses) do rows[#rows + 1] = bosses[i] end
        end
        if #crafts > 0 then
            rows[#rows + 1] = { header = L("Crafted", "Craft"), icon = TRM.Craft.HEADER_ICON,
                sub = string.format(L("%d you or a crafter can make", "%d que você ou um artesão pode fazer"), Shown(#crafts)) .. More(#crafts) }
            for i = 1, Shown(#crafts) do rows[#rows + 1] = crafts[i] end
        end
        -- (1.9.4) honest states: a quiet line, not an error. (2.2.0) Only
        -- when TRC's own item database failed to load (no add-on to ask).
        if not TRM.Quest:Available() then
            rows[#rows + 1] = { header = L("Quests, crafted, reputation", "Missões, craft, reputação"),
                sub = L("TRC's item database didn't load (Data/ItemDB.lua)", "O banco de itens do TRC não carregou (Data/ItemDB.lua)"),
                icon = "Interface\\Icons\\INV_Misc_Note_02" }
        end
        page.rows = rows
        page.list.offset = 0
    end
    local items = page.rows or {}
    if mode == "now" then
        -- (2.4.4) the Pre-BiS options, worked out on every redraw (15 slots:
        -- cheap), so an item the game sends later shows at once
        local guide = GuideRows()
        if guide then
            local merged = {}
            local first = UnitLevel("player") >= GUIDE_FIRST_LEVEL
            for _, r in ipairs(first and guide or items) do merged[#merged + 1] = r end
            for _, r in ipairs(first and items or guide) do merged[#merged + 1] = r end
            items = merged
        end
    end
    page.list.items = items
    page.list:Refresh()
    if mode == "craft" then
        if #(page.rows or {}) > 0 then
            SetEmpty(page)
        elseif not (TRM.Craft and TRM.Craft:Available()) then
            SetEmpty(page, "The crafting guide needs TRC's item database (Data/ItemDB.lua), which didn't load.",
                "O guia de craft precisa do banco de itens do TRC (Data/ItemDB.lua), que não carregou.")
        elseif (page.pending or 0) > 0 then
            SetEmpty(page, "Loading item data... look again in a moment.", "Carregando os dados dos itens... veja de novo daqui a pouco.")
        else
            SetEmpty(page, "No crafted Spirit / HP5 piece of the types you use.", "Nenhuma peça de Espírito / HP5 fabricável dos tipos que você usa.")
        end
        return
    end
    if #items == 0 then
        SetEmpty(page, "Nothing found right now: your gear already beats what the gear list knows near your level,\nor item data is still loading (look again in a moment).",
            "Nada por agora: o seu equipamento já supera o que a lista conhece perto do seu nível,\nou os dados dos itens ainda estão carregando (veja de novo daqui a pouco).")
    else
        SetEmpty(page)
    end
end

BK.BuildUpgrades = BuildUpgrades
BK.RefreshUpgrades = RefreshUpgrades
