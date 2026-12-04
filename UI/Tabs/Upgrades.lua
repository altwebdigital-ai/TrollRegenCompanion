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

-- (2.4.0) the row's columns, as offsets from the row's right edge: button (64),
-- gain (104), slot (88), 8 px between them; the item and its source take the
-- rest. The column labels above the list use the same numbers.
local COL_GO_W = 64
local COL_GAIN_R, COL_GAIN_W = 8 + COL_GO_W + 8, 104
local COL_SLOT_R, COL_SLOT_W = COL_GAIN_R + COL_GAIN_W + 8, 88
local COL_TEXT_X = 44                       -- icon (28) + its padding, from the row's left
local LIST_INSET, ROW_INSET = 4, 9          -- list from the page edge; the row's right edge inside the page

local function BuildUpgrades(page)
    -- (2.4.0) layout on a 4 / 8 px grid, from the top of the page:
    --   row 1  title (left)                  armor types (right)
    --   row 2  the two views (left)          level range (right)
    --   row 3  one line of explanation (hover for all of it)
    --   row 4  column labels: Item / Source - Slot - Gain - (button)
    --   list
    page.title = Skin.Text(page, "GameFontNormal")
    Skin.TitleFont(page.title, 17)
    page.title:SetTextColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3])
    page.title:SetPoint("TOPLEFT", 8, -4)
    page.types = BK.ArmorToggles(page, function() TRM:RefreshBook() end)
    page.types:SetPoint("TOPRIGHT", page, "TOPRIGHT", -8, -4)
    -- (1.9.0) two views: what beats your gear now, and the crafting guide by level
    page.mode = Skin.Segmented(page, {
        { "now", L("For you now", "Para você agora"), L("Quest, reputation, boss and crafted items that beat what you wear, near your level.",
            "Itens de missão, reputação, chefe e craft que superam o que você usa, perto do seu nível.") },
        { "craft", L("Crafting by level", "Craft por nível"), L("Every crafted Spirit / HP5 piece of your types, level 1 to 60, against the best item that isn't crafted. Star = far above it.",
            "Cada peça de Espírito / HP5 fabricável dos seus tipos, do nível 1 ao 60, contra o melhor item que não é fabricado. Estrela = bem acima dele.") },
    }, 148, function(k)
        TRM.db.upgradeMode = k
        page.at = nil
        TRM:RefreshBook()
    end)
    page.mode:SetPoint("TOPLEFT", page, "TOPLEFT", 8, -32)
    page.range = Skin.Button(page, "", 148, 20, function()
        local steps = { 0, 2, 5, 10 }
        local cur, nxt = tonumber(TRM.db.upgradeAhead) or 2, 2
        for i, v in ipairs(steps) do
            if v == cur then nxt = steps[i % #steps + 1] end
        end
        TRM.db.upgradeAhead = nxt
        page.at = nil
        TRM:RefreshBook()
    end, L("How far above your level to look: +0, +2, +5 or +10 levels.", "Até quantos níveis acima do seu procurar: +0, +2, +5 ou +10."))
    page.range:SetPoint("TOPRIGHT", page, "TOPRIGHT", -8, -32)
    page.note = Skin.Text(page, "GameFontDisableSmall")
    page.note:SetPoint("TOPLEFT", page, "TOPLEFT", 8, -60)
    page.note:SetPoint("RIGHT", page, "RIGHT", -8, 0)
    page.note:SetWordWrap(false)      -- (2.4.0) one line: hover for the whole text
    page.note:SetHeight(14)
    Skin.HoverText(page.note)

    -- column labels, on the same right-hand offsets as the row columns below
    local function ColLabel(text, justify, rightX, w)
        local fs = Skin.Text(page, "GameFontDisableSmall", nil, justify)
        fs:SetWidth(w)
        fs:SetHeight(12)
        fs:SetWordWrap(false)
        fs:SetPoint("TOPRIGHT", page, "TOPRIGHT", -rightX, -78)
        fs:SetText(text)
        return fs
    end
    page.colItem = Skin.Text(page, "GameFontDisableSmall")
    page.colItem:SetPoint("TOPLEFT", page, "TOPLEFT", LIST_INSET + COL_TEXT_X, -78)
    page.colItem:SetHeight(12)
    page.colSlot = ColLabel("", "LEFT", ROW_INSET + COL_SLOT_R, COL_SLOT_W)
    page.colGain = ColLabel("", "RIGHT", ROW_INSET + COL_GAIN_R, COL_GAIN_W)

    page.list = Skin.List(page, 40, 12, function(parent)
        local r = Skin.ItemRow(parent, 40)
        r.go = Skin.Button(r.fg, L("Map", "Mapa"), COL_GO_W, 20, function(btn)
            if btn.quest then TRM.Quest:ShowOnMap(btn.quest)
            elseif btn.rep then TRM.Rep.ShowVendor(btn.rep)
            elseif btn.craft then TRM.Craft.ShowVendor(btn.craft.e)
            elseif btn.boss then TRM.Dungeon:SetTarget(btn.dungeon.key, btn.boss.name) end
        end)
        r.go:SetPoint("RIGHT", r, "RIGHT", -8, 0)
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
        r.right:SetPoint("TOPRIGHT", r, "TOPRIGHT", -COL_GAIN_R, -6)
        r.right:SetWidth(COL_GAIN_W)
        r.right:SetWordWrap(false)
        r.right2:ClearAllPoints()
        r.right2:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -COL_GAIN_R, 6)
        r.right2:SetWidth(COL_GAIN_W)
        r.right2:SetWordWrap(false)
        r.slot = Skin.Text(r.fg, "GameFontHighlightSmall", nil, "LEFT")
        r.slot:SetTextColor(Skin.BEIGE_DIM[1], Skin.BEIGE_DIM[2], Skin.BEIGE_DIM[3])
        r.slot:SetPoint("TOPRIGHT", r, "TOPRIGHT", -COL_SLOT_R, -8)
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
            GameTooltip:AddLine(L("Ctrl-click: try on  -  Shift-click: link  -  Right-click: wishlist", "Ctrl-clique: experimentar  -  Shift-clique: link  -  Clique direito: lista de desejos"), 0.7, 0.7, 0.7, true)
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
            r.link, r.where = nil, nil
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
        r.left:SetText(string.format("|c%s%s|r", hex, it.name))
        r.slot:SetText(TRM.Translate(e.slot or ""))
        r.go.craft, r.go.rep = nil, nil
        local src
        if e.quest then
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
    page.list:SetPoint("TOPLEFT", LIST_INSET, -92)      -- (2.4.0) under the column labels
    page.list:SetPoint("BOTTOMRIGHT", -LIST_INSET, 20)
    page.empty = Skin.Text(page, "GameFontHighlight", nil, "CENTER")
    page.empty:SetPoint("CENTER", 0, 20)
    page.empty:SetWidth(560)
    page.empty:SetTextColor(Skin.BEIGE_DIM[1], Skin.BEIGE_DIM[2], Skin.BEIGE_DIM[3])
end

-- the list is worked out again at most every 5 s (it reads the whole gear list)
local function RefreshUpgrades(page)
    page.title:SetText(L("Easy upgrades", "Melhorias fáceis"))
    local ahead = tonumber(TRM.db.upgradeAhead) or 2
    page.range:SetText(string.format(L("Up to +%d levels", "Até +%d níveis"), ahead))
    -- (1.9.9) the score in use: Spirit + Tank (default) or Regen
    local by = TRM:ScoreTank() and L("the Spirit + Tank score", "a pontuação Espírito + Tanque") or L("your Regen weights", "os seus pesos de Regen")
    -- (2.2.0) quests, reputation and recipes: TRC's own item database. (2.4.0) One
    -- line; hover it for all of it.
    page.note:SetText((ahead == 0 and string.format(L("Better than what you wear by %s, at your level.  +N = score gained.  Data: TRC's item database",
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
        page.note:SetText(L("Crafted Spirit / HP5 gear of your types by level, vs the best item that isn't crafted up to that level.  * = 20%+ above it (or the only one).  Recipes: TRC's item database.",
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
    page.list.items = page.rows or {}
    page.list:Refresh()
    if mode == "craft" then
        page.empty:SetText(#(page.rows or {}) > 0 and ""
            or not (TRM.Craft and TRM.Craft:Available()) and L("The crafting guide needs TRC's item database (Data/ItemDB.lua), which didn't load.",
                "O guia de craft precisa do banco de itens do TRC (Data/ItemDB.lua), que não carregou.")
            or (page.pending or 0) > 0 and L("Loading item data... look again in a moment.", "Carregando os dados dos itens... veja de novo daqui a pouco.")
            or L("No crafted Spirit / HP5 piece of the types you use.", "Nenhuma peça de Espírito / HP5 fabricável dos tipos que você usa."))
        return
    end
    page.empty:SetText(#(page.rows or {}) == 0 and L("Nothing found right now: your gear already beats what the gear list knows near your level,\nor item data is still loading (look again in a moment).",
        "Nada por agora: o seu equipamento já supera o que a lista conhece perto do seu nível,\nou os dados dos itens ainda estão carregando (veja de novo daqui a pouco).") or "")
end

BK.BuildUpgrades = BuildUpgrades
BK.RefreshUpgrades = RefreshUpgrades
