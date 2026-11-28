-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local Skin = TRM.Skin
local BK = TRM.BookUI

-------------------------------------------------------------------------------
-- Upgrades tab ("Easy upgrades"): items that beat what you wear by your Regen
-- weights, up to 2 levels above you, that are easy to get:
--   guaranteed  quest rewards (Questie's database), with Map to find the giver
--   boss drops  from the Dungeons tab's bosses near your level, with Farm
-- Cloth / Leather / Mail / Plate switches choose the armor types listed.
-------------------------------------------------------------------------------
local function PT() return TRM.db and TRM.db.lang == "pt" end
local function L(en, pt) return PT() and pt or en end

local function BuildUpgrades(page)
    page.title = Skin.Text(page, "GameFontNormal")
    Skin.TitleFont(page.title, 17)
    page.title:SetTextColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3])
    page.title:SetPoint("TOPLEFT", 6, -4)
    page.types = BK.ArmorToggles(page, function() TRM:RefreshBook() end)
    page.types:SetPoint("TOPRIGHT", page, "TOPRIGHT", -6, -4)
    page.note = Skin.Text(page, "GameFontDisableSmall")
    page.note:SetPoint("TOPLEFT", page.title, "BOTTOMLEFT", 0, -4)
    page.note:SetPoint("RIGHT", page, "RIGHT", -6, 0)
    page.note:SetWordWrap(false)

    page.list = Skin.List(page, 40, 12, function(parent)
        local r = Skin.ItemRow(parent, 40)
        r.go = Skin.Button(r.fg, L("Map", "Mapa"), 64, 20, function(btn)
            if btn.quest then TRM.Quest:ShowOnMap(btn.quest)
            elseif btn.boss then TRM.Dungeon:SetTarget(btn.dungeon.key, btn.boss.name) end
        end)
        r.go:SetPoint("RIGHT", r, "RIGHT", -10, 0)
        r.go:HookScript("OnEnter", function(btn)
            GameTooltip:SetOwner(btn, "ANCHOR_TOP")
            GameTooltip:SetText(btn.quest and L("Mark the quest giver on your map", "Marcar no mapa quem dá a missão")
                or L("Make this boss your farm target", "Fazer deste chefe o seu alvo de farm"), 1, 1, 1)
            GameTooltip:Show()
        end)
        r.right:ClearAllPoints()
        r.right:SetPoint("TOPRIGHT", r.go, "TOPLEFT", -10, 0)
        r.right2:ClearAllPoints()
        r.right2:SetPoint("BOTTOMRIGHT", r.go, "BOTTOMLEFT", -10, -2)
        r:SetScript("OnEnter", function(self)
            if not self.link then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetHyperlink(self.link)
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", GameTooltip_Hide)
        return r
    end, function(r, e)
        local header = e.header ~= nil
        r.icon:SetShown(not header)
        r.iconBorder:SetShown(not header)
        r.sub:SetShown(not header)
        r.right:SetShown(not header)
        r.right2:SetShown(not header)
        r.go:SetShown(not header)
        r.bar:SetShown(not header)
        if r.SetBackdropColor then
            r:SetBackdropColor(header and 0 or Skin.IRON_2[1], header and 0 or Skin.IRON_2[2], header and 0 or Skin.IRON_2[3], header and 0 or 0.97)
            r:SetBackdropBorderColor(Skin.ROW_EDGE[1], Skin.ROW_EDGE[2], Skin.ROW_EDGE[3], header and 0 or 1)
        end
        if header then
            r.link = nil
            r:SetStar(nil)
            r.left:SetText(Skin.HEX.accent .. e.header .. "|r  |cffa09d97" .. e.sub .. "|r")
            return
        end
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
        r.left:SetText(string.format("|c%s%s|r  |cffa09d97%s|r", hex, it.name, TRM.Translate(e.slot)))
        if e.quest then
            r.sub:SetText(Skin.HEX.accent .. TRM.Quest.Line(e.quest) .. "|r")
            r.go:SetText(L("Map", "Mapa"))
            r.go.quest, r.go.boss, r.go.dungeon = e.quest, nil, nil
            r.go:SetShown(e.quest.starterId ~= nil)
        else
            r.sub:SetText(Skin.HEX.accent .. string.format(L("Drops from %s, %s (lvl %d-%d)", "Cai de %s, %s (nível %d-%d)"),
                e.boss.name, e.dungeon.name, e.dungeon.min, e.dungeon.max) .. "|r")
            r.go:SetText("Farm")
            r.go.quest, r.go.boss, r.go.dungeon = nil, e.boss, e.dungeon
        end
        r.right:SetText(string.format("+%.0f", e.gain))
        r.right2:SetText(string.format(L("lvl %s%d  %d Spi", "nível %s%d  %d de Espírito"), it.estimated and "~" or "", it.level, it.spi or 0))
    end)
    page.list:SetPoint("TOPLEFT", 4, -46)
    page.list:SetPoint("BOTTOMRIGHT", -4, 20)
    page.empty = Skin.Text(page, "GameFontHighlight", nil, "CENTER")
    page.empty:SetPoint("CENTER", 0, 20)
    page.empty:SetWidth(560)
    page.empty:SetTextColor(Skin.BEIGE_DIM[1], Skin.BEIGE_DIM[2], Skin.BEIGE_DIM[3])
end

-- the list is worked out again at most every 5 s (it reads the whole gear list)
local function RefreshUpgrades(page)
    page.title:SetText(L("Easy upgrades", "Melhorias fáceis"))
    page.note:SetText(L("Better than what you wear by your Regen weights, up to 2 levels above you.  +N = score gained.  Quests from Questie",
        "Melhor do que o que você usa pelos seus pesos de Regen, até 2 níveis acima.  +N = pontuação ganha.  Missões do Questie")
        .. (TRM.Quest:Available() and "" or L(" (not loaded: no quest list)", " (não carregado: sem lista de missões)")))
    page.types:Update()
    local key = table.concat({ tostring(TRM:TypeEnabled(TRM.TYPE_DEFS.armor[1])), tostring(TRM:TypeEnabled(TRM.TYPE_DEFS.armor[2])),
        tostring(TRM:TypeEnabled(TRM.TYPE_DEFS.armor[3])), tostring(TRM:TypeEnabled(TRM.TYPE_DEFS.armor[4])) }, ",")
    if not page.at or GetTime() - page.at > 5 or page.key ~= key then
        page.at, page.key = GetTime(), key
        local quests, bosses = TRM:EasyUpgrades()
        local rows = {}
        if #quests > 0 then
            rows[#rows + 1] = { header = L("Guaranteed: quest rewards", "Garantidos: recompensas de missão"),
                sub = string.format(L("%d for your level", "%d para o seu nível"), #quests) }
            for i = 1, math.min(#quests, 20) do rows[#rows + 1] = quests[i] end
        end
        if #bosses > 0 then
            rows[#rows + 1] = { header = L("Boss drops near your level", "Loot de chefes perto do seu nível"),
                sub = string.format(L("%d bosses in the Dungeons tab", "%d chefes na aba Masmorras"), #bosses) }
            for i = 1, math.min(#bosses, 20) do rows[#rows + 1] = bosses[i] end
        end
        page.rows = rows
        page.list.offset = 0
    end
    page.list.items = page.rows or {}
    page.list:Refresh()
    page.empty:SetText(#(page.rows or {}) == 0 and L("Nothing found right now: your gear already beats what the gear list knows near your level,\nor item data is still loading (look again in a moment).",
        "Nada por agora: o seu equipamento já supera o que a lista conhece perto do seu nível,\nou os dados dos itens ainda estão carregando (veja de novo daqui a pouco).") or "")
end

BK.BuildUpgrades = BuildUpgrades
BK.RefreshUpgrades = RefreshUpgrades
