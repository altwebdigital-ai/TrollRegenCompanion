-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...

-------------------------------------------------------------------------------
-- (2.4.0) Tier 0 / 0.5: the warrior dungeon sets, data and logic only.
-- Was the "Tier 0 / 0.5" tab (UI/Tabs/Tiers.lua, 2.3.0); the sets now show in
-- Gear finder (a tag on each piece, the slot's pieces under the list, and the
-- "Tier 0 / 0.5" view with the whole grid and the quest chain) and in BiS Set
-- (tagged candidates, set progress).
--
-- Sets: Tier 0 (Battlegear of Valor) and the two Tier 0.5 sets WoW Forever
-- gives a warrior (Battlegear of Heroism, Tank and Damage versions).
-- Item ids and the Tier 0 drops: TRC's item database (wowsims db.json).
-- Tier 0.5 stages, the NPCs and what each stage asks: the WoW Forever guides
-- of warcrafttavern.com and guided.news. Nothing guessed.
-------------------------------------------------------------------------------
local T = {}
TRM.Tiers = T

local function L2(en, pt) return (TRM.db and TRM.db.lang == "pt") and pt or en end

-- the Tier 0.5 chain starts at this level
T.MIN_LEVEL = 58

-- the 8 slots, keyed like the Gear finder's slots (TRM.Slots)
T.SLOTS = {
    { key = "Head", en = "Head", pt = "Cabeça" }, { key = "Shoulder", en = "Shoulder", pt = "Ombros" },
    { key = "Chest", en = "Chest", pt = "Peito" }, { key = "Wrist", en = "Wrist", pt = "Pulsos" },
    { key = "Hands", en = "Hands", pt = "Mãos" }, { key = "Waist", en = "Waist", pt = "Cintura" },
    { key = "Legs", en = "Legs", pt = "Pernas" }, { key = "Feet", en = "Feet", pt = "Pés" },
}

-- stage of the Tier 0.5 chain that upgrades each slot (index into STAGES)
T.STAGE_OF = { 4, 3, 4, 1, 2, 2, 3, 3 }

-- ids per slot, in the SLOTS order. tag = the short mark shown on a piece.
T.SETS = {
    { key = "t0", label = { "Tier 0", "Tier 0" }, sub = { "Valor", "Valor" },
      tag = { "T0", "T0" }, color = "ffe0c070",
      icon = "Interface\\Icons\\INV_Helmet_03",
      ids = { 16731, 16733, 16730, 16735, 16737, 16736, 16732, 16734 } },
    { key = "tank", label = { "Tier 0.5", "Tier 0.5" }, sub = { "Tank", "Tanque" }, tank = true,
      tag = { "T0.5 Tank", "T0.5 Tanque" }, color = "ff8fb8ff",
      icon = "Interface\\Icons\\INV_Shield_06",
      ids = { 226869, 226867, 226872, 226865, 226870, 226866, 226868, 226871 } },
    { key = "dps", label = { "Tier 0.5", "Tier 0.5" }, sub = { "Damage", "Dano" },
      tag = { "T0.5 Dmg", "T0.5 Dano" }, color = "ffe8907a",
      icon = "Interface\\Icons\\INV_Sword_27",
      ids = { 226860, 226858, 226862, 226863, 226861, 226864, 226859, 226857 } },
}

-- The four exchange quests (each one also needs the quests before it).
T.STAGES = {
    { name = "An Earnest Proposition", slots = { "Wrist", "Pulsos" },
      need = { "Tier 0 bracers, 20 gold and 15 %s; then Mux Manascrambler's quests in Gadgetzan (Tanaris).",
               "Braçadeiras Tier 0, 20 de ouro e 15 %s; depois as missões de Mux Manascrambler em Gadgetzan (Tanaris)." } },
    { name = "Just Compensation", slots = { "Waist and hands", "Cintura e mãos" },
      need = { "Tier 0 belt and gauntlets.", "Cinto e manoplas Tier 0." } },
    { name = "Anthion's Parting Words", slots = { "Feet, legs and shoulders", "Pés, pernas e ombros" },
      need = { "Anthion Harmon's quests (Stratholme, Dire Maul); Tier 0 boots, legplates and spaulders, and the Top Piece of Lord Valthalak's Amulet.",
               "Missões de Anthion Harmon (Stratholme, Dire Maul); botas, perneiras e espaldares Tier 0, e o Top Piece of Lord Valthalak's Amulet." } },
    { name = "Saving the Best for Last", slots = { "Head and chest", "Cabeça e peito" },
      need = { "Bodley's quests at Upper Blackrock Spire (Lord Valthalak); Tier 0 helm and breastplate. Honored with the Argent Dawn for the Hallowed Brazier.",
               "Missões de Bodley no Upper Blackrock Spire (Lord Valthalak); elmo e peitoral Tier 0. Honrado com a Argent Dawn para o Hallowed Brazier." } },
}

local GetCount = (C_Item and C_Item.GetItemCount) or GetItemCount
local IsEquipped = (C_Item and C_Item.IsEquippedItem) or IsEquippedItem

local function Pt() return TRM.db and TRM.db.lang == "pt" end

-- id -> { set = SETS[r], setIndex = r, slot = i }: built once
local byId
local function Index()
    if byId then return byId end
    byId = {}
    for r, set in ipairs(T.SETS) do
        for i, id in ipairs(set.ids) do byId[id] = { set = set, setIndex = r, slot = i } end
    end
    return byId
end

-- the tier piece behind an item id, or nil
function T:Piece(id)
    return id and Index()[id] or nil
end

-- index into SLOTS for a Gear finder slot key ("Head"...), or nil
function T:SlotIndex(key)
    for i, s in ipairs(T.SLOTS) do
        if s.key == key then return i end
    end
    return nil
end

-- the three pieces (T0, T0.5 Tank, T0.5 Damage) of one slot key, or nil
function T:ForSlot(key)
    local i = self:SlotIndex(key)
    if not i then return nil end
    local out = {}
    for r, set in ipairs(T.SETS) do out[r] = { id = set.ids[i], set = set, setIndex = r, slot = i } end
    return out
end

-- "T0" / "T0.5 Tank" / "T0.5 Dmg", plain and coloured
function T:Tag(id)
    local p = self:Piece(id)
    if not p then return nil end
    return Pt() and p.set.tag[2] or p.set.tag[1]
end

function T:TagText(id)
    local p = self:Piece(id)
    if not p then return nil end
    return "|c" .. p.set.color .. (Pt() and p.set.tag[2] or p.set.tag[1]) .. "|r"
end

-- 2 = worn, 1 = in bags or bank, nil = not yours
function T:Have(id)
    local ok, worn = pcall(IsEquipped, id)
    if ok and worn then return 2 end
    local ok2, n = pcall(GetCount, id, true)
    if ok2 and type(n) == "number" and n > 0 then return 1 end
    return nil
end

-- pieces of a set you have (worn, bags or bank)
function T:Owned(setIndex)
    local set = T.SETS[setIndex]
    local n = 0
    if set then
        for _, id in ipairs(set.ids) do
            if self:Have(id) then n = n + 1 end
        end
    end
    return n, #T.SLOTS
end

-- "T0 3/8   T0.5 Tank 1/8   T0.5 Dmg 0/8", coloured; full sets in green
function T:ProgressText()
    local parts = {}
    for r, set in ipairs(T.SETS) do
        local n, total = self:Owned(r)
        local count = n == total and ("|cff4dff73" .. n .. "/" .. total .. "|r") or (n .. "/" .. total)
        parts[#parts + 1] = "|c" .. set.color .. (Pt() and set.tag[2] or set.tag[1]) .. "|r " .. count
    end
    return table.concat(parts, "   ")
end

-- where a Tier 0 piece drops: short (the boss, or "trash"), long (tooltip
-- lines), and whether a boss drops it (so it can be your farm target)
function T:DropText(id)
    local IS = TRM.ItemSource
    if not (IS and IS.List) then return nil, nil, false end
    local ok, list = pcall(IS.List, IS, id, "drop")
    if not ok or type(list) ~= "table" or #list == 0 then return nil, nil, false end
    local boss
    for _, e in ipairs(list) do
        if not e.world and e.npc then boss = e.npc; break end
    end
    local long = {}
    for _, e in ipairs(list) do long[#long + 1] = IS.EntryText(e) end
    return boss or L2("Trash drops", "Drop de trash"), long, boss ~= nil
end

-- the stage of the Tier 0.5 chain that gives a piece (nil for Tier 0)
function T:StageFor(id)
    local p = self:Piece(id)
    if not p or p.set.key == "t0" then return nil end
    return T.STAGE_OF[p.slot]
end

-- short source of a piece: the Tier 0 boss, or "Stage 4" for Tier 0.5
function T:SourceShort(id)
    local p = self:Piece(id)
    if not p then return nil end
    if p.set.key == "t0" then
        local short = self:DropText(id)
        return short or "?"
    end
    return string.format(L2("Stage %d", "Etapa %d"), T.STAGE_OF[p.slot])
end

-- a stage counts as done when you have every slot of it in one of the two 0.5 sets
function T:StageDone(stage)
    for i, st in ipairs(T.STAGE_OF) do
        if st == stage then
            if not (self:Have(T.SETS[2].ids[i]) or self:Have(T.SETS[3].ids[i])) then return false end
        end
    end
    return true
end

-- the Tank % against what you wear in that slot (nil until the item is loaded)
function T:TankPct(link)
    local C = TRM.SpecCompare
    if not (C and link) then return nil end
    local ok, r = pcall(C.Compare, C, link)
    if not ok or type(r) ~= "table" then return nil end
    for _, row in ipairs(r.rows or {}) do
        if row.key == "prot" then return row.pct end
    end
    return nil
end

local function Horde()
    return UnitFactionGroup and UnitFactionGroup("player") == "Horde"
end

-- the NPC every stage starts and ends with
function T:NpcText()
    return Horde() and "Mokvar (Grommash Hold, Orgrimmar)" or "Deliana (High Seat, Ironforge)"
end

-- what a stage asks for, in the player's language
function T:StageNeed(i)
    local st = T.STAGES[i]
    if not st then return "" end
    local need = Pt() and st.need[2] or st.need[1]
    if i == 1 then
        -- item names as the game client shows them (English)
        need = string.format(need, Horde() and "Silithus Venom Samples" or "Winterspring Blood Samples")
    end
    return need
end

function T:ChainText()
    return string.format(L2(
        "From level %d. Every stage starts and ends with %s. Each turn-in gives up the Tier 0 piece and lets you pick the Tank or the Damage version: read the stats before you choose, a stage can't be undone for free.",
        "A partir do nível %d. Toda etapa começa e termina com %s. Cada entrega troca a peça Tier 0 e deixa você escolher a versão Tanque ou Dano: leia os atributos antes, uma etapa não se desfaz de graça."),
        T.MIN_LEVEL, self:NpcText())
end

function T:SourcesText()
    return L2("Sources: the WoW Forever Tier 0.5 guides of warcrafttavern.com and guided.news; items and drops: TRC's item database (wowsims). Check the quest text in game.",
        "Fontes: guias de Tier 0.5 do WoW Forever da warcrafttavern.com e da guided.news; itens e drops: banco de itens do TRC (wowsims). Confira o texto da missão no jogo.")
end

-- Tier lines for an item tooltip that is already open (GameTooltip).
-- clicks = true adds what a click on a tier piece does.
function T:AddTooltip(id, clicks)
    local p = self:Piece(id)
    if not p then return end
    local set = p.set
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("|c" .. set.color .. (Pt() and set.label[2] or set.label[1]) .. " - "
        .. (Pt() and set.sub[2] or set.sub[1]) .. "|r", 1, 1, 1)
    local have = self:Have(id)
    if have == 2 then
        GameTooltip:AddLine(L2("You wear it", "Você está usando"), 0.3, 1, 0.45)
    elseif have == 1 then
        GameTooltip:AddLine(L2("In your bags or bank", "Nas suas bolsas ou banco"), 0.3, 1, 0.45)
    end
    local farm = false
    if set.key == "t0" then
        local _, long, boss = self:DropText(id)
        farm = boss and true or false
        for _, line in ipairs(long or {}) do GameTooltip:AddLine(line, 1, 0.82, 0, true) end
    else
        local stage = T.STAGE_OF[p.slot]
        GameTooltip:AddLine(string.format(L2("Stage %d: %s", "Etapa %d: %s"), stage, T.STAGES[stage].name), 1, 0.82, 0)
        GameTooltip:AddLine(string.format(L2("Turn in the Tier 0 piece of this slot to %s and choose this version (from level %d).",
            "Entregue a peça Tier 0 deste espaço a %s e escolha esta versão (a partir do nível %d)."), self:NpcText(), T.MIN_LEVEL),
            0.8, 0.8, 0.8, true)
    end
    if clicks then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(TRM.Wish and TRM.Wish:Has(id)
            and L2("Click: remove from the wishlist", "Clique: tirar da lista de desejos")
            or L2("Click: add to the wishlist", "Clique: pôr na lista de desejos"), 0.5, 0.88, 0.6)
        if farm then
            GameTooltip:AddLine(L2("Right-click: make its boss your farm target", "Clique direito: o chefe vira seu alvo de farm"), 0.5, 0.88, 0.6)
        end
        GameTooltip:AddLine(L2("Ctrl-click: try it on   Shift-click: link it", "Ctrl + clique: provar   Shift + clique: linkar"), 0.5, 0.88, 0.6)
    end
end

-- A click on a tier piece (grid cell or slot chip): shift = link, ctrl = try
-- on, right = its Tier 0 boss becomes the farm target, left = wishlist.
function T:Click(id, button, link)
    if not id then return end
    link = link or ("item:" .. id)
    if IsModifiedClick("CHATLINK") and ChatEdit_InsertLink then
        local _, full = TRM.API.GetItemInfo(id)
        if full then ChatEdit_InsertLink(full) end
    elseif IsModifiedClick("DRESSUP") and DressUpItemLink then
        DressUpItemLink(link)
    elseif button == "RightButton" then
        local _, _, boss = self:DropText(id)
        if boss and TRM.Wish and TRM.Wish.Farm then TRM.Wish:Farm(id) end
    elseif TRM.Wish then
        TRM.Wish:Toggle(id)
    end
end

-------------------------------------------------------------------------------
-- Gear entries for the BiS Set candidates (the Spirit list doesn't hold them
-- all). Built like TankBis.lua: names and stats come from the game itself.
-------------------------------------------------------------------------------
local built = {}
TRM.memCaches = TRM.memCaches or {}     -- (2.5.7) name -> { get, clear }: TRM:MemReport and Optimize now
TRM.memCaches["Tier set items"] = { function() return built end, function() wipe(built) end }

local function Build(id)
    local b = built[id]
    if b ~= nil then return b end
    local GetInfo = TRM.API and TRM.API.GetItemInfo
    if not GetInfo then return nil, "notready" end
    local ok, _, link = pcall(GetInfo, id)
    if not ok or not link then return nil, "notready" end
    local it, pools = TRM:MakeItem(id, {})
    if not it then
        if pools == "notready" then return nil, "notready" end
        built[id] = false             -- not for a warrior: don't ask again
        return false
    end
    local st = TRM:LinkStatsRaw(link)
    for _, k in ipairs({ "spi", "sta", "str", "agi", "armor", "hp5", "hit", "crit", "def", "hitPct", "critPct",
        "dps", "ap", "dodgePct", "parryPct", "blockPct", "blockValue" }) do
        it[k] = st[k] or 0
    end
    if TRM.SlimItem then it = TRM.SlimItem(it) end      -- (2.5.7) zero stats not stored (Gear.lua)
    it.source = TRM.SourceFor and TRM.SourceFor(id, it.bind) or nil
    it.pools = pools
    built[id] = it
    return it
end

-- The tier pieces for a gear pool ("Head"...), plus how many are still on
-- their way from the game.
function T:ItemsForPool(pool)
    local out, pending = {}, 0
    local i = self:SlotIndex(pool)
    if not i then return out, 0 end
    local BK = TRM.BookUI
    for _, set in ipairs(T.SETS) do
        local id = set.ids[i]
        local it, why
        if not (BK and BK.ItemFailed and BK.ItemFailed(id)) then it, why = Build(id) end
        if it then
            it.score = TRM:ItemScore(it)      -- your weights can change
            out[#out + 1] = it
        elseif why == "notready" then
            pending = pending + 1
            if BK and BK.WaitItem then BK.WaitItem(id) end
        end
    end
    return out, pending
end

TRM.loadedFiles = TRM.loadedFiles or {}
TRM.loadedFiles["TierSets.lua"] = true
