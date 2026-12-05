-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...
local Skin = TRM.Skin

-------------------------------------------------------------------------------
-- (2.6.0) The "Quality of life" window: every QoL setting in one place, the
-- ones of QoL.lua (TRM.QoL, TRM.db.qol) and of QoL2.lua (TRM.QoL2,
-- TRM.db.qol2), read and written through their own Get / Set.
-- Open: TRM:ShowQoLPanel([category]), /trc qol [category] (or /trm qol).
--
-- Layout (docs/LAYOUT.md rhythm), 720 x 520:
--   title band 32 (logo 24, TitleFont 16, close), hairline at -32
--   left: categories, x 12, 172 wide, from -44: 6 tabs x 36 (32 + 4) = 216
--   right: Section x 196 .. -12, -44 .. 36 from the foot (440): band 28 +
--     pad 12 -> content 400 x 490: rows 40 -> (400 + 4) / 44 = 9 rows
--     (the longest category has 7)
--   foot: one hint line at y 14 .. 30 (Shift skips, the loot feed moves)
-------------------------------------------------------------------------------
local win
local WIN_W, WIN_H = 720, 520
local TITLE_H = 32
local TOP = -44
local LEFT_W = 172
local TAB_H, TAB_STEP = 32, 36
local ROW_H = 40
local FOOT = 36

local function PT() return TRM.db and TRM.db.lang == "pt" end
local function L2(en, pt) return PT() and pt or en end

local CATS = {
    { key = "automation", en = "Automation", pt = "Automação", icon = "Interface\\Icons\\Trade_Engineering",
        alias = { "auto", "automacao", "automação" } },
    { key = "social", en = "Social", pt = "Social", icon = "Interface\\Icons\\Ability_Warrior_BattleShout",
        alias = {} },
    { key = "loot", en = "Loot", pt = "Saque", icon = "Interface\\Icons\\INV_Misc_Bag_10", alias = { "saque", "bags" } },
    { key = "chat", en = "Chat", pt = "Chat", icon = "Interface\\Icons\\INV_Misc_Note_01", alias = {} },
    { key = "interface", en = "Interface", pt = "Interface", icon = "Interface\\Icons\\INV_Misc_Spyglass_02",
        alias = { "ui", "screen", "tela" } },
    { key = "system", en = "System", pt = "Sistema", icon = "Interface\\Icons\\INV_Misc_Gear_01",
        alias = { "sistema", "camera" } },
}

-- { key, module ("qol" = QoL.lua, "qol2" = QoL2.lua), label EN, PT, one line EN, PT, more EN, PT [, kind] }
local DEFS = {
    automation = {
        { "lootConfirm", "qol2", "Disable loot warnings", "Desligar avisos de saque",
            "Bind on pickup loot, rolls and the tradable-item sell question are confirmed for you.",
            "Saque vinculado ao pegar, rolagens e a pergunta de venda de item negociável confirmados.",
            "Answers the game's \"this item will be bound to you\" question when you loot or roll, and the \"you can still trade this item: sell it anyway?\" question at a vendor.",
            "Responde a pergunta \"este item ficará vinculado a você\" ao saquear ou rolar, e a pergunta \"você ainda pode negociar este item: vender mesmo assim?\" no vendedor." },
        { "skipCinematics", "qol2", "Skip cinematics and movies", "Pular cinemáticas e vídeos",
            "Cinematics and movies close as they start. Hold Shift to watch one.",
            "Cinemáticas e vídeos fecham ao começar. Segure Shift para assistir.",
            "Hold Shift when one starts and it plays as usual. Some scenes can't be skipped by the game: those play.",
            "Segure Shift quando uma começar e ela passa normalmente. Algumas cenas o jogo não deixa pular: essas passam." },
        { "autoQuest", "qol", "Auto accept and turn in quests", "Aceitar e entregar missões sozinho",
            "Accepts, turns in and takes the only reward. With choices, you pick. Shift skips.",
            "Aceita, entrega e pega a única recompensa. Com opções, você escolhe. Shift pula.",
            "Quests that cost money to turn in are left to you, and repeatable or grey quests are not picked from a list.",
            "Missões que custam dinheiro para entregar ficam com você, e missões repetíveis ou cinza não são escolhidas de uma lista." },
        { "questSellMark", "qol", "Mark the best reward to sell", "Marcar a melhor recompensa para vender",
            "A gold coin on the reward choice with the highest vendor price.",
            "Uma moeda de ouro na recompensa com o maior preço no vendedor." },
        { "sellJunk", "qol", "Sell grey items at a vendor", "Vender itens cinza no vendedor",
            "Sells every grey item when you open a vendor, with the total in chat. Shift skips.",
            "Vende todos os itens cinza ao abrir um vendedor, com o total no chat. Shift pula." },
        { "repair", "qol", "Auto repair at a vendor", "Reparar sozinho no vendedor",
            "Repairs everything at a vendor that repairs, with the cost in chat. Shift skips.",
            "Repara tudo num vendedor que repara, com o custo no chat. Shift pula." },
    },
    social = {
        { "blockDuels", "qol2", "Block duel requests", "Bloquear pedidos de duelo",
            "Every duel request is refused, with one chat line naming who asked.",
            "Todo pedido de duelo é recusado, com uma linha no chat dizendo quem pediu." },
        { "blockInvites", "qol2", "Block group invites from strangers", "Bloquear convites de grupo de desconhecidos",
            "Invites from players who are not your friends or in your guild are declined.",
            "Convites de jogadores que não são seus amigos nem da sua guilda são recusados." },
        { "acceptFriendInvites", "qol2", "Accept invites from friends and guild", "Aceitar convites de amigos e da guilda",
            "Group invites from your friends and guild members are accepted at once.",
            "Convites de grupo de amigos e membros da guilda são aceitos na hora." },
        { "acceptRes", "qol2", "Accept resurrection", "Aceitar ressurreição",
            "A resurrection is accepted, with a chat line. Not during a fight: you decide.",
            "Uma ressurreição é aceita, com uma linha no chat. Durante uma luta não: você decide.",
            "Skipped when the caster is still in combat or a boss fight is on, so a battle resurrection never pulls you up at the wrong time.",
            "Pulada quando quem ressuscita ainda está em combate ou há uma luta de chefe, para uma ressurreição de batalha nunca te levantar na hora errada." },
        { "acceptSummon", "qol2", "Accept summons", "Aceitar invocações",
            "A summon is accepted a second after it comes (after combat when you fight).",
            "Uma invocação é aceita um segundo depois de chegar (depois do combate se estiver lutando)." },
    },
    loot = {
        { "quickLoot", "qol", "Quick autoloot", "Saque automático rápido",
            "With autoloot on, takes every slot at once; stops when your bags are full.",
            "Com o saque automático ligado, pega tudo de uma vez; para quando as bolsas enchem." },
        { "lootFeed", "qol2", "Loot feed on screen", "Saque recente na tela",
            "The last items you looted, with their vendor value, fading after a few seconds.",
            "Os últimos itens saqueados, com o valor no vendedor, sumindo após alguns segundos.",
            "While this window is open the feed shows its box: drag it where you want it.",
            "Com esta janela aberta a lista mostra a sua caixa: arraste para onde quiser." },
        { "bagWarn", "qol", "Bags full: warn and offer", "Bolsas cheias: avisar e oferecer",
            "A chat line at 0 free slots and a Yes / No offer to delete your cheapest grey.",
            "Uma linha no chat com 0 espaços livres e uma pergunta Sim / Não para apagar o cinza mais barato." },
        { "fastDelete", "qol2", "Fast delete", "Apagar rápido",
            "The \"type DELETE\" box of a good item is filled in. You still click Accept.",
            "A caixa \"digite DELETE\" de um item bom vem preenchida. Você ainda clica em Aceitar.",
            "Nothing is ever deleted for you: only the word is typed.",
            "Nada é apagado por você: só a palavra é digitada." },
    },
    chat = {
        { "chatNoFade", "qol2", "Chat never fades", "Chat nunca some",
            "Chat lines stay on screen instead of fading out after a while.",
            "As linhas do chat ficam na tela em vez de sumirem depois de um tempo." },
        { "chatNoButtons", "qol2", "Hide the chat side buttons", "Esconder os botões ao lado do chat",
            "The scroll arrows and menu buttons go away; the mouse wheel still scrolls.",
            "As setas de rolagem e os botões de menu somem; a roda do mouse ainda rola.",
            "Shift + wheel jumps to the top or the bottom.",
            "Shift + roda vai para o topo ou para o fim." },
        { "chatArrows", "qol2", "Arrow keys in the chat box", "Setas no campo do chat",
            "The arrow keys move the cursor while you type, without holding Alt.",
            "As setas movem o cursor enquanto você digita, sem segurar Alt." },
        { "chatNoDuelSpam", "qol2", "Filter duel spam", "Filtrar spam de duelos",
            "Other players' \"has defeated ... in a duel\" lines are hidden; yours stay.",
            "As linhas \"derrotou ... em um duelo\" de outros jogadores somem; as suas ficam." },
        { "swapDiff", "qol", "Gear swap line", "Linha de troca de equipamento",
            "When you change gear, one chat line with what you gained or lost, and your regen.",
            "Ao trocar de equipamento, uma linha no chat com o que ganhou ou perdeu, e a sua regen." },
    },
    interface = {
        { "hideZoneText", "qol2", "Hide zone text", "Esconder o nome da zona",
            "The big zone and subzone names no longer show when you enter a place.",
            "Os nomes grandes da zona e subzona não aparecem mais ao entrar num lugar." },
        { "hideAlerts", "qol2", "Hide alerts and toasts", "Esconder alertas e avisos",
            "The pop-up alert frames (loot won and the like) are closed as they appear.",
            "Os quadros de alerta (item ganho e afins) são fechados ao aparecer." },
        { "coords", "qol", "Coordinates under the minimap", "Coordenadas abaixo do minimapa",
            "Your position on the zone map, under the minimap.",
            "Sua posição no mapa da zona, abaixo do minimapa." },
        { "volumeSlider", "qol2", "Volume slider", "Controle de volume",
            "A small master volume slider under the minimap (wheel or drag).",
            "Um pequeno controle do volume geral abaixo do minimapa (roda ou arraste)." },
        { "vendorPrice", "qol", "Vendor price in tooltips", "Preço no vendedor nas dicas",
            "The vendor price of one item, and of the stack when there is more than one.",
            "O preço de venda de um item, e da pilha quando há mais de um." },
        { "itemLevel", "qol", "Item level in tooltips", "Nível do item nas dicas",
            "The item level of gear in its tooltip.",
            "O nível de item dos equipamentos na dica." },
    },
    system = {
        { "maxZoom", "qol2", "Camera max zoom", "Zoom máximo da câmera",
            "The camera can zoom out as far as the game allows. Off: your old limit is back.",
            "A câmera afasta o máximo que o jogo permite. Desligado: o seu limite antigo volta.",
            "Changes the game setting cameraDistanceMaxZoomFactor out of combat (during a fight it waits).",
            "Muda a configuração do jogo cameraDistanceMaxZoomFactor fora de combate (durante uma luta, espera)." },
        { "durability", "qol", "Durability warning", "Aviso de durabilidade",
            "A chat line and a red message when your most worn item drops to the limit below.",
            "Uma linha no chat e uma mensagem vermelha quando o item mais gasto chega ao limite abaixo." },
        { "durabilityPct", "qol", "Durability warning at (%)", "Aviso de durabilidade em (%)",
            "The warning shows at this percentage or lower (0 to 100).",
            "O aviso aparece nesta porcentagem ou menos (0 a 100).",
            nil, nil, kind = "number", needs = "durability" },
        { "hideErrors", "qol", "Hide red error messages in combat", "Esconder erros vermelhos em combate",
            "\"Not enough rage\", \"Out of range\" and the like stay off screen while you fight.",
            "\"Not enough rage\", \"Out of range\" e afins ficam fora da tela enquanto você luta." },
    },
}

local function Mod(d)
    return (d[2] == "qol2") and TRM.QoL2 or TRM.QoL
end

local function GetVal(d)
    local m = Mod(d)
    if m and m.Get then return m.Get(d[1]) end
    local t = TRM.db and TRM.db[d[2]]
    return t and t[d[1]]
end

local function SetVal(d, v)
    local m = Mod(d)
    if m and m.Set then
        TRM:Safe("quality of life setting", m.Set, d[1], v)
    elseif TRM.db then
        TRM.db[d[2]] = TRM.db[d[2]] or {}
        TRM.db[d[2]][d[1]] = v
    end
end

local function Supported(d)
    if d[2] ~= "qol2" then return Mod(d) ~= nil end
    local m = TRM.QoL2
    if not m then return false end
    return not m.Supported or m.Supported(d[1])
end

local function Enabled(d)
    if not Supported(d) then return false end
    if d.needs then
        for _, o in ipairs(DEFS.system) do
            if o[1] == d.needs then return GetVal(o) and true or false end
        end
    end
    return true
end

local function CatOf(key)
    if not key then return nil end
    key = strtrim(tostring(key)):lower()
    for _, c in ipairs(CATS) do
        if c.key == key or c.en:lower() == key or c.pt:lower() == key then return c.key end
        for _, a in ipairs(c.alias) do if a == key then return c.key end end
    end
    return nil
end

local function LastCat()
    local q = TRM.db and TRM.db.qol2
    return (q and CatOf(q.lastCat)) or "automation"
end

-------------------------------------------------------------------------------
-- Rows: a check box (or a number box), the setting's name over one line of
-- what it does; hover reads it all, click the row to turn it on or off
-------------------------------------------------------------------------------
local Refresh

local function RowTooltip(row)
    local d = row.def
    if not d then return end
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:SetText(L2(d[3], d[4]), 1, 1, 1)
    local c, bad = Skin.BEIGE, Skin.COMBAT
    GameTooltip:AddLine(L2(d[5], d[6]), c[1], c[2], c[3], true)
    if d[7] then GameTooltip:AddLine(L2(d[7], d[8]), c[1], c[2], c[3], true) end
    if not Supported(d) then
        GameTooltip:AddLine(L2("This game client does not offer it.", "Este cliente do jogo não oferece isso."), bad[1], bad[2], bad[3], true)
    end
    if d.kind == "number" then
        Skin.AddClickHint(GameTooltip, "Type a number, then Enter", "Digite um número e Enter")
    else
        Skin.AddClickHint(GameTooltip, "Click: turn on or off", "Clique: ligar ou desligar")
    end
    GameTooltip:Show()
end

local function Toggle(row)
    local d = row.def
    if not d or d.kind == "number" or not Enabled(d) then return end
    SetVal(d, not GetVal(d))
    if d[1] == "lootFeed" and TRM.QoL2 and TRM.QoL2.SetFeedMoveMode then TRM.QoL2.SetFeedMoveMode(true) end
    if Refresh then Refresh() end
end

local function MakeRow(list)
    local row = CreateFrame("Button", nil, list)
    row:SetHeight(ROW_H)
    row.hl = row:CreateTexture(nil, "HIGHLIGHT")
    row.hl:SetTexture(Skin.FLAT)
    row.hl:SetVertexColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], 0.08)
    row.hl:SetAllPoints()
    row.rule = Skin.Hairline(row, Skin.LINE, 1)
    row.rule:SetPoint("BOTTOMLEFT", 0, -2)
    row.rule:SetPoint("BOTTOMRIGHT", 0, -2)
    row.check = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
    row.check:SetSize(24, 24)
    row.check:SetPoint("LEFT", row, "LEFT", 2, 0)
    row.check:SetScript("OnClick", function(self)
        local r = self:GetParent()
        local d = r.def
        if d and Enabled(d) then
            SetVal(d, self:GetChecked() and true or false)
            if d[1] == "lootFeed" and TRM.QoL2 and TRM.QoL2.SetFeedMoveMode then TRM.QoL2.SetFeedMoveMode(true) end
        end
        if Refresh then Refresh() end
    end)
    row.check:SetScript("OnEnter", function(self) RowTooltip(self:GetParent()) end)
    row.check:SetScript("OnLeave", GameTooltip_Hide)
    -- the number box (durability %): Enter or clicking away saves it
    row.box = CreateFrame("EditBox", nil, row, "InputBoxTemplate")
    row.box:SetSize(44, 20)
    row.box:SetPoint("RIGHT", row, "RIGHT", -8, 0)
    row.box:SetAutoFocus(false)
    row.box:SetNumeric(true)
    row.box:SetMaxLetters(3)
    local function Save(self)
        local d = self:GetParent().def
        local v = tonumber(self:GetText() or "")
        if d and v then SetVal(d, math.max(0, math.min(100, math.floor(v + 0.5)))) end
        if d then self:SetText(tostring(GetVal(d) or "")) end
    end
    row.box:SetScript("OnEnterPressed", function(self)
        Save(self)
        self:ClearFocus()
    end)
    row.box:SetScript("OnEditFocusLost", Save)
    row.box:SetScript("OnEscapePressed", function(self)
        local d = self:GetParent().def
        if d then self:SetText(tostring(GetVal(d) or "")) end
        self:ClearFocus()
    end)
    row.box:SetScript("OnEnter", function(self) RowTooltip(self:GetParent()) end)
    row.box:SetScript("OnLeave", GameTooltip_Hide)
    row.label = Skin.RoleText(row, "body")
    row.label:SetPoint("TOPLEFT", row, "TOPLEFT", 34, -4)
    row.label:SetPoint("RIGHT", row, "RIGHT", -60, 0)
    row.label:SetWordWrap(false)
    row.desc = Skin.RoleText(row, "meta")
    row.desc:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 34, 5)
    row.desc:SetPoint("RIGHT", row, "RIGHT", -8, 0)
    row.desc:SetWordWrap(false)
    row:SetScript("OnClick", Toggle)
    row:SetScript("OnEnter", RowTooltip)
    row:SetScript("OnLeave", GameTooltip_Hide)
    return row
end

local function FillRow(row, d)
    row.def = d
    local enabled = Enabled(d)
    row.label:SetText(L2(d[3], d[4]))
    row.desc:SetText(Supported(d) and L2(d[5], d[6])
        or L2("This game client does not offer it.", "Este cliente do jogo não oferece isso."))
    local c = enabled and Skin.TEXT or Skin.BEIGE_DIM
    row.label:SetTextColor(c[1], c[2], c[3])
    if d.kind == "number" then
        row.check:Hide()
        row.box:Show()
        if not row.box:HasFocus() then row.box:SetText(tostring(GetVal(d) or "")) end
        row.box:SetEnabled(enabled)
        row.box:SetAlpha(enabled and 1 or 0.5)
    else
        row.box:Hide()
        row.check:Show()
        row.check:SetChecked(GetVal(d) and true or false)
        row.check:SetEnabled(enabled)
    end
end

-------------------------------------------------------------------------------
-- The window
-------------------------------------------------------------------------------
local function Select(key)
    if not win then return end
    win.cat = CatOf(key) or "automation"
    if TRM.db then
        TRM.db.qol2 = TRM.db.qol2 or {}
        TRM.db.qol2.lastCat = win.cat
    end
    win.list.offset = 0
    if Refresh then Refresh() end
end

Refresh = function()
    if not win then return end
    win.title:SetText(L2("Quality of life", "Qualidade de vida"))
    local cat
    for _, c in ipairs(CATS) do
        local b = win.tabs[c.key]
        b.label:SetText(L2(c.en, c.pt))
        b:SetSelected(c.key == win.cat)
        if c.key == win.cat then cat = c end
    end
    local defs = DEFS[win.cat] or {}
    win.section:SetTitle(cat and cat.en or "", cat and cat.pt)
    local on, total = 0, 0
    for _, d in ipairs(defs) do
        if d.kind ~= "number" and Supported(d) then
            total = total + 1
            if GetVal(d) then on = on + 1 end
        end
    end
    win.section:SetNote(string.format(L2("%d of %d on", "%d de %d ligados"), on, total))
    win.list.items = defs
    win.list:Refresh()
    win.hint:SetText(L2("Hold Shift to skip the vendor, quest and cinematic helpers once.  -  Hover a line to read it all.",
        "Segure Shift para pular uma vez as ajudas de vendedor, missão e cinemática.  -  Passe o mouse numa linha para ler tudo."))
end

local function Create()
    win = Skin.Panel("TrollRegenCompanionQoL", UIParent, WIN_W, WIN_H, 0.97)
    win:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
    win:SetFrameStrata("DIALOG")
    win:SetClampedToScreen(true)
    win:SetMovable(true)
    win:EnableMouse(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", win.StartMoving)
    win:SetScript("OnDragStop", win.StopMovingOrSizing)
    if not TRM.qolEscAdded then           -- ESC closes it (by name: a rebuilt window keeps it)
        TRM.qolEscAdded = true
        tinsert(UISpecialFrames, "TrollRegenCompanionQoL")
    end
    Skin.Art(win, 110, 0.15)
    -- title band: logo, the window title (TitleFont 16), close; a hairline under it
    local logo = win:CreateTexture(nil, "ARTWORK")
    logo:SetTexture(Skin.LOGO)
    logo:SetSize(24, 24)
    logo:SetPoint("LEFT", win, "TOPLEFT", 10, -TITLE_H / 2)
    win.title = win:CreateFontString(nil, "OVERLAY")
    Skin.TitleFont(win.title, 16)
    win.title:SetTextColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3])
    win.title:SetPoint("LEFT", logo, "RIGHT", 6, 0)
    local close = Skin.CloseButton(win, function() win:Hide() end)
    close:SetPoint("RIGHT", win, "TOPRIGHT", -6, -TITLE_H / 2)
    local rule = Skin.Hairline(win, Skin.LINE, 1)
    rule:SetPoint("TOPLEFT", 5, -TITLE_H)
    rule:SetPoint("TOPRIGHT", -5, -TITLE_H)

    -- categories down the left
    win.tabs = {}
    for i, c in ipairs(CATS) do
        local b = Skin.Tab(win, L2(c.en, c.pt), c.icon, LEFT_W, function() Select(c.key) end)
        b:SetHeight(TAB_H)
        b:SetPoint("TOPLEFT", win, "TOPLEFT", 12, TOP - (i - 1) * TAB_STEP)
        win.tabs[c.key] = b
    end

    -- the selected category's settings on the right
    local s = Skin.Section(win, "Automation", "Automação")
    s:SetPoint("TOPLEFT", win, "TOPLEFT", 12 + LEFT_W + 12, TOP)
    s:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -12, FOOT)
    win.section = s
    local list = Skin.List(s.content, ROW_H, 9, MakeRow, FillRow)
    list:SetAllPoints(s.content)
    s:TakeFooter(list)
    win.list = list

    win.hint = Skin.RoleText(win, "hint")
    win.hint:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", 12, 14)
    win.hint:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -12, 14)
    win.hint:SetWordWrap(false)
    Skin.HoverText(win.hint)

    -- the loot feed shows its box to be dragged while this window is open
    win:SetScript("OnShow", function()
        if TRM.QoL2 and TRM.QoL2.SetFeedMoveMode then TRM.QoL2.SetFeedMoveMode(true) end
        Refresh()
    end)
    win:SetScript("OnHide", function()
        if TRM.QoL2 and TRM.QoL2.SetFeedMoveMode then TRM.QoL2.SetFeedMoveMode(false) end
        GameTooltip_Hide()
    end)
    win:Hide()
end

function TRM:ShowQoLPanel(category)
    if not TRM.ready then
        TRM:Print(L2("Idle on non-Warrior characters.", "Parado em personagens que não são Guerreiros."))
        return
    end
    if not win then Create() end
    win.cat = CatOf(category) or win.cat or LastCat()
    win:Show()
    win:Raise()
    Select(win.cat)
end

function TRM:ToggleQoLPanel(category)
    if win and win:IsShown() and not category then
        win:Hide()
    else
        self:ShowQoLPanel(category)
    end
end

-- A new theme or language rebuilds the Companion (TRM:RebuildBook): this
-- window is made again with the new colours and texts.
local function Rebuild()
    if not win then return end
    local wasShown, cat = win:IsShown(), win.cat
    win:Hide()
    win = nil
    if wasShown then TRM:ShowQoLPanel(cat) end
end

-------------------------------------------------------------------------------
-- /trc qol [category] and /trm qol [category]: /trc hands every word to the
-- /trm handler (SlashCmdList.TROLLREGENCOMPANION, looked up when it runs),
-- so wrapping that one entry covers both. Wrapped once, at load (before any
-- chat line is typed); anything but "qol" goes to Core.lua's handler as before.
-------------------------------------------------------------------------------
local function HookSlash()
    if type(SlashCmdList) ~= "table" then return end
    local orig = SlashCmdList["TROLLREGENCOMPANION"]
    if type(orig) ~= "function" or TRM.qolSlashHooked then return end
    TRM.qolSlashHooked = true
    SlashCmdList["TROLLREGENCOMPANION"] = function(msg, ...)
        local m = strtrim(string.lower(msg or ""))
        local cmd, rest = m:match("^(%S*)%s*(.-)$")
        if cmd == "qol" then
            TRM:Safe("quality of life window", TRM.ToggleQoLPanel, TRM, (rest ~= "") and rest or nil)
            return
        end
        return orig(msg, ...)
    end
end
HookSlash()

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function()
    if type(TRM.RebuildBook) == "function" and hooksecurefunc then
        hooksecurefunc(TRM, "RebuildBook", function() TRM:Safe("quality of life window", Rebuild) end)
    end
    ev:UnregisterEvent("PLAYER_LOGIN")
end)

TRM.loadedFiles = TRM.loadedFiles or {}
TRM.loadedFiles["UI/QoL2Panel.lua"] = true
