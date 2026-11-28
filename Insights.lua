-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...

-- "What your fights say": reads the saved pulls and boss tries and turns
-- them into a few concrete suggestions, each with the numbers behind it.
--
-- Honest about the data: regen healed is modeled from Spirit and HP5 (the
-- game doesn't log it), so a rule never claims more than that. What is
-- measured: deaths, fight length, buffs at the pull, Bloodrage uses, boss
-- tries, and how much regen landed while you were already at full health.
--
-- Each insight: { key, icon, tone = "good" | "tip" | "warn", title, text,
-- action = { label, fn } }. A rule only speaks with enough fights behind it.

local MIN_PULLS = 5

local function T(en, pt)
    return (TRM.db and TRM.db.lang == "pt") and pt or en
end

local function Avg(list, f)
    local s, n = 0, 0
    for _, x in ipairs(list) do
        local v = f(x)
        if v then s, n = s + v, n + 1 end
    end
    return n > 0 and s / n or nil, n
end

-- The fight's own average (potential regen / time). combatHPS is the rate at
-- the pull and reads 0 when the fight opened under Bloodrage.
local function Rate(p)
    if p.avgHPS and p.avgHPS > 0 then return p.avgHPS end
    return p.combatHPS or 0
end

local function Num(n)
    return TRM.FormatNumber and TRM.FormatNumber(n) or tostring(math.floor(n + 0.5))
end

-------------------------------------------------------------------------------
-- Rules
-------------------------------------------------------------------------------
local RULES = {}

-- 1. Fights started without Spirit buffs, and what the buffed ones did.
RULES[#RULES + 1] = function(pulls, out)
    local bare, buffed = {}, {}
    for _, p in ipairs(pulls) do
        if (p.buffCount or 0) == 0 then bare[#bare + 1] = p else buffed[#buffed + 1] = p end
    end
    if #bare < 3 then
        if #buffed >= MIN_PULLS and #bare == 0 then
            out[#out + 1] = { key = "buffs", tone = "good", icon = "Interface\\Icons\\Spell_Nature_Regeneration",
                title = T("Buffed every fight", "Com buff em todas as lutas"),
                text = T(string.format("All of your last %d fights started with at least one Spirit buff. Keep it up.", #buffed),
                    string.format("Suas últimas %d lutas começaram com pelo menos um buff de Espírito. Continue assim.", #buffed)) }
        end
        return
    end
    local share = #bare / #pulls
    local rb = Avg(bare, Rate)
    local rf = Avg(buffed, Rate)
    local gain = (rb and rf and rb > 0 and #buffed >= 3) and (rf / rb - 1) or nil
    local text
    if gain and gain > 0.05 then
        text = T(string.format("%d of your last %d fights started with no Spirit buff. Buffed fights regen about %.1f hp/s, bare ones %.1f (+%d%%).",
                #bare, #pulls, rf, rb, math.floor(gain * 100 + 0.5)),
            string.format("%d das suas últimas %d lutas começaram sem buff de Espírito. Com buff a regeneração fica em %.1f hp/s, sem buff em %.1f (+%d%%).",
                #bare, #pulls, rf, rb, math.floor(gain * 100 + 0.5)))
    else
        text = T(string.format("%d of your last %d fights started with no Spirit buff. Food and buffs are the cheapest regen you can get.", #bare, #pulls),
            string.format("%d das suas últimas %d lutas começaram sem buff de Espírito. Comida e buffs são a regeneração mais barata que existe.", #bare, #pulls))
    end
    out[#out + 1] = { key = "buffs", tone = share > 0.4 and "warn" or "tip", icon = "Interface\\Icons\\INV_Misc_Food_15",
        title = T("Fighting without buffs", "Lutando sem buffs"), text = text, weight = share * 3,
        action = { T("Buffs", "Buffs"), function() TRM:OpenBook("buffs") end } }
end

-- 2. Bloodrage: Spirit regen is off while it lasts.
RULES[#RULES + 1] = function(pulls, out)
    local uses, lost, fights = 0, 0, 0
    for _, p in ipairs(pulls) do
        if p.bloodrages then
            uses = uses + p.bloodrages
            lost = lost + (p.bloodrageLost or 0)
            fights = fights + 1
        end
    end
    if uses < 2 or lost < 50 then return end
    out[#out + 1] = { key = "bloodrage", tone = "warn", icon = "Interface\\Icons\\Ability_Racial_BloodRage",
        title = T("Bloodrage is costing you regen", "O Bloodrage está custando regeneração"),
        text = T(string.format("Used %d times in %d fights: about %s Spirit regen lost (no Spirit ticks while it's up). Save it for when you're rage-starved.",
                uses, fights, Num(lost)),
            string.format("Usado %d vezes em %d lutas: cerca de %s de regeneração de Espírito perdida (sem ticks de Espírito enquanto dura). Guarde para quando faltar raiva.",
                uses, fights, Num(lost))),
        weight = math.min(3, lost / 500) }
end

-- 3. Regen that landed while already at full health: room to pull faster.
RULES[#RULES + 1] = function(pulls, out)
    local pot, eff, n = 0, 0, 0
    for _, p in ipairs(pulls) do
        if (p.potential or 0) > 0 then
            pot, eff, n = pot + p.potential, eff + (p.effective or 0), n + 1
        end
    end
    if n < MIN_PULLS or pot <= 0 then return end
    local waste = 1 - eff / pot
    -- When the game hides your health, nothing can be counted as wasted
    -- (healed == potential on every tick): no data, so no claim either way.
    if waste < 0.01 then return end
    if waste >= 0.30 then
        out[#out + 1] = { key = "waste", tone = "tip", icon = "Interface\\Icons\\Ability_Rogue_Sprint",
            title = T("You can pull faster", "Dá para puxar mais rápido"),
            text = T(string.format("%d%% of your regen ticked while you were already at full health. Chain the next pull sooner: you heal during it.",
                    math.floor(waste * 100 + 0.5)),
                string.format("%d%% da sua regeneração caiu com a vida já cheia. Puxe o próximo grupo antes: você se cura durante a luta.",
                    math.floor(waste * 100 + 0.5))),
            weight = waste * 2 }
    elseif waste <= 0.08 and n >= 10 then
        out[#out + 1] = { key = "waste", tone = "good", icon = "Interface\\Icons\\Spell_Nature_Rejuvenation",
            title = T("Every tick counts", "Cada tick conta"),
            text = T("Almost none of your regen is wasted at full health: your pace matches your healing.",
                "Quase nada da sua regeneração é desperdiçada com a vida cheia: seu ritmo combina com a sua cura.") }
    end
end

-- 4. Deaths: the Spirit you had when you died vs when you won, same enemy.
RULES[#RULES + 1] = function(pulls, out)
    local by = {}
    local deaths = 0
    for _, p in ipairs(pulls) do
        local k = p.name or "?"
        local e = by[k] or { died = {}, won = {} }
        by[k] = e
        if p.died then
            deaths = deaths + 1
            table.insert(e.died, p)
        else
            table.insert(e.won, p)
        end
    end
    if deaths == 0 then return end
    -- the enemy with the most deaths
    local worst, wk
    for k, e in pairs(by) do
        if #e.died > 0 and (not worst or #e.died > #worst.died) then worst, wk = e, k end
    end
    local sd = Avg(worst.died, function(p) return p.spirit end)
    local sw = #worst.won > 0 and Avg(worst.won, function(p) return p.spirit end) or nil
    local text
    if sw and sd and sw > sd + 5 then
        text = T(string.format("You died %d time%s to %s at about %d Spirit and beat it at about %d. Aim for %d+ before trying again.",
                #worst.died, #worst.died > 1 and "s" or "", wk, sd, sw, math.ceil(sw / 5) * 5),
            string.format("Você morreu %d vez%s para %s com cerca de %d de Espírito e venceu com cerca de %d. Chegue a %d+ antes de tentar de novo.",
                #worst.died, #worst.died > 1 and "es" or "", wk, sd, sw, math.ceil(sw / 5) * 5))
    else
        text = T(string.format("%d death%s in your last %d fights, %d of them to %s (at about %d Spirit).",
                deaths, deaths > 1 and "s" or "", #pulls, #worst.died, wk, sd or 0),
            string.format("%d morte%s nas suas últimas %d lutas, %d delas para %s (com cerca de %d de Espírito).",
                deaths, deaths > 1 and "s" or "", #pulls, #worst.died, wk, sd or 0))
    end
    out[#out + 1] = { key = "deaths", tone = "warn", icon = "Interface\\Icons\\Ability_Rogue_FeignDeath",
        title = T("Where you die", "Onde você morre"), text = text, weight = 2 + #worst.died,
        action = { T("Fights", "Lutas"), function() TRM:ShowPullsFor(wk) end } }
end

-- 5. Progress: Spirit and combat regen from your oldest to newest fights.
RULES[#RULES + 1] = function(pulls, out)
    if #pulls < 10 then return end
    local newest, oldest = {}, {}
    for i = 1, 5 do newest[i] = pulls[i] end
    for i = #pulls - 4, #pulls do oldest[#oldest + 1] = pulls[i] end
    local s1 = Avg(oldest, function(p) return p.spirit end)
    local s2 = Avg(newest, function(p) return p.spirit end)
    local r1 = Avg(oldest, Rate)
    local r2 = Avg(newest, Rate)
    if not (s1 and s2 and r1 and r2) then return end
    local ds = s2 - s1
    if ds >= 5 and r2 > r1 + 0.1 then
        out[#out + 1] = { key = "progress", tone = "good", icon = "Interface\\Icons\\Spell_Holy_DivineSpirit",
            title = T("You're getting stronger", "Você está ficando mais forte"),
            text = T(string.format("Spirit %d -> %d across your saved fights; combat regen %.1f -> %.1f hp/s.", s1, s2, r1, r2),
                string.format("Espírito %d -> %d nas suas lutas salvas; regeneração em combate %.1f -> %.1f hp/s.", s1, s2, r1, r2)) }
    elseif ds >= 5 then
        -- more Spirit, but the fights themselves didn't regen more: something eats the gain
        out[#out + 1] = { key = "progress", tone = "tip", icon = "Interface\\Icons\\Spell_Holy_DivineSpirit",
            title = T("More Spirit, same regen", "Mais Espírito, mesma regeneração"),
            text = T(string.format("Spirit %d -> %d, but your fights still regen %.1f -> %.1f hp/s. Bloodrage and fights without buffs are eating the gain.", s1, s2, r1, r2),
                string.format("Espírito %d -> %d, mas suas lutas seguem em %.1f -> %.1f hp/s. O Bloodrage e as lutas sem buff estão comendo o ganho.", s1, s2, r1, r2)),
            weight = 1.5 }
    elseif ds <= -5 then
        out[#out + 1] = { key = "progress", tone = "warn", icon = "Interface\\Icons\\Spell_Holy_DivineSpirit",
            title = T("Spirit went down", "Seu Espírito caiu"),
            text = T(string.format("Your recent fights average %d Spirit, your older ones %d. A gear swap or a missing buff?", s2, s1),
                string.format("Suas lutas recentes têm em média %d de Espírito, as antigas %d. Trocou de equipamento ou falta um buff?", s2, s1)),
            weight = 2, action = { T("Gear", "Equipamento"), function() TRM:OpenBook("gear") end } }
    end
end

-- 6. Bosses: what your own tries say.
RULES[#RULES + 1] = function(_, out)
    local D = TRM.Dungeon
    local logs = TRM.char.dungeonLog
    if not (D and logs) then return end
    for key, log in pairs(logs) do
        if #log > 0 then
            local dk, bossName = key:match("^(.-)/(.+)$")
            local boss, dungeon = D:Boss(dk, bossName)
            if boss then
                local wins, losses, winSpi, lossSpi = 0, 0, {}, {}
                for _, a in ipairs(log) do
                    if a.r == "solo" then
                        wins = wins + 1
                        winSpi[#winSpi + 1] = a
                    else
                        losses = losses + 1
                        lossSpi[#lossSpi + 1] = a
                    end
                end
                local go = { T("Boss", "Chefe"), function() TRM:ShowBoss(dk, bossName) end }
                if wins > 0 and losses > 0 then
                    local sw = Avg(winSpi, function(a) return a.spi end) or 0
                    local sl = Avg(lossSpi, function(a) return a.spi end) or 0
                    out[#out + 1] = { key = "boss:" .. key, tone = "good", icon = "Interface\\Icons\\Ability_Warrior_BattleShout",
                        title = string.format("%s (%s)", bossName, dungeon.name),
                        text = T(string.format("%d solo, %d died. Your wins came at about %d Spirit, your losses at %d.", wins, losses, sw, sl),
                            string.format("%d solo, %d morte%s. Você venceu com cerca de %d de Espírito e perdeu com %d.", wins, losses, losses > 1 and "s" or "", sw, sl)),
                        weight = 1.5, action = go }
                elseif losses > 0 then
                    local _, _, needs = D:Estimate(boss)
                    local parts = {}
                    for _, nd in ipairs(needs or {}) do
                        if not nd.info then parts[#parts + 1] = nd.text end
                    end
                    out[#out + 1] = { key = "boss:" .. key, tone = "warn", icon = "Interface\\Icons\\Ability_Warrior_BattleShout",
                        title = string.format("%s (%s)", bossName, dungeon.name),
                        text = T(string.format("%d tr%s, no solo yet. %s", losses, losses > 1 and "ies" or "y",
                                #parts > 0 and ("Still missing: " .. table.concat(parts, ", ") .. ".") or "Your numbers look ready: check the boss tips."),
                            string.format("%d tentativa%s, nenhum solo ainda. %s", losses, losses > 1 and "s" or "",
                                #parts > 0 and ("Ainda falta: " .. table.concat(parts, ", ") .. ".") or "Seus números parecem prontos: veja as dicas do chefe.")),
                        weight = 2.5, action = go }
                end
            end
        end
    end
end

-- 7. A gear set (Krol'dok Battlegear...) or more Spirit? In hp/s, from your
-- measured damage taken.
RULES[#RULES + 1] = function(_, out)
    local S = TRM.Smart
    if not S then return end
    local link = S:KnownSetLink()
    local plan = link and S:SetPlan(link)
    if plan then
        local text
        if not plan.phys then
            text = T(string.format("To weigh %s's armor against Spirit I need your damage taken: fight a few times with the add-on on.", plan.name),
                string.format("Para pesar a armadura do %s contra Espírito eu preciso do dano que você leva: lute algumas vezes com o addon ligado.", plan.name))
        else
            local A = S:Assumptions()
            local win = plan.total > 0
            text = T(string.format("Full set vs your pieces: %+d Spirit (%+.1f hp/s regen), %+d armor and %+d Defense (%+.1f hp/s less damage)%s. Net %+.1f hp/s: %s%s",
                    plan.dSpi, plan.regen, plan.dArmor, plan.dDef, (plan.armorHPS or 0) + (plan.defHPS or 0),
                    plan.procHPS > 0 and string.format(", heal on block %+.1f (your chance %d%%)", plan.procHPS, (A.procChance or 0) * 100) or "",
                    plan.total, win and "the set wins" or "more Spirit wins",
                    (win and plan.spiritToMatch) and string.format(" - it's worth about %d Spirit to you.", plan.spiritToMatch) or "."),
                string.format("Conjunto completo contra as suas peças: %+d de Espírito (%+.1f hp/s de regeneração), %+d de armadura e %+d de Defesa (%+.1f hp/s de dano a menos)%s. Saldo %+.1f hp/s: %s%s",
                    plan.dSpi, plan.regen, plan.dArmor, plan.dDef, (plan.armorHPS or 0) + (plan.defHPS or 0),
                    plan.procHPS > 0 and string.format(", cura ao bloquear %+.1f (sua chance %d%%)", plan.procHPS, (A.procChance or 0) * 100) or "",
                    plan.total, win and "o conjunto ganha" or "mais Espírito ganha",
                    (win and plan.spiritToMatch) and string.format(" - ele vale uns %d de Espírito para você.", plan.spiritToMatch) or "."))
            if plan.found < plan.pieces then
                text = text .. T(string.format(" (%d of %d pieces known so far.)", plan.found, plan.pieces),
                    string.format(" (%d de %d peças conhecidas até agora.)", plan.found, plan.pieces))
            end
        end
        out[#out + 1] = { key = "set", tone = (plan.phys and plan.total > 0) and "tip" or "good",
            icon = "Interface\\Icons\\INV_Chest_Plate06",
            title = T(plan.name .. " or more Spirit?", plan.name .. " ou mais Espírito?"), text = text, weight = 4 }
    end
    -- the exchange rate behind it
    local r = S:ExchangeRate()
    if r.armorInSpirit then
        out[#out + 1] = { key = "rate", tone = "good", icon = "Interface\\Icons\\INV_Shield_06",
            title = T("Your exchange rate", "Sua taxa de troca"),
            text = T(string.format("For you, 100 armor is worth about %.0f Spirit (%.2f vs %.2f hp/s per 10 Spirit), from %.1f physical damage/s over %d fights.",
                    r.armorInSpirit, r.arm100, r.spi10, r.phys, r.fights),
                string.format("Para você, 100 de armadura valem uns %.0f de Espírito (%.2f contra %.2f hp/s a cada 10 de Espírito), com %.1f de dano físico/s em %d lutas.",
                    r.armorInSpirit, r.arm100, r.spi10, r.phys, r.fights)),
            weight = 0.5 }
    end
end

-------------------------------------------------------------------------------
function TRM:Insights()
    local pulls = {}
    for i, p in ipairs(self.char.pulls or {}) do
        if i > 60 then break end            -- the recent picture, newest first
        pulls[#pulls + 1] = p
    end
    local out = {}
    if #pulls >= MIN_PULLS then
        for _, rule in ipairs(RULES) do
            pcall(rule, pulls, out)
        end
    else
        -- boss tries and the set / Spirit question speak even with few fights
        for i = 6, #RULES do pcall(RULES[i], pulls, out) end
    end
    -- warnings first, then tips, then good news; heavier first inside each
    local rank = { warn = 1, tip = 2, good = 3 }
    table.sort(out, function(a, b)
        if rank[a.tone] ~= rank[b.tone] then return rank[a.tone] < rank[b.tone] end
        return (a.weight or 0) > (b.weight or 0)
    end)
    return out, #pulls, MIN_PULLS
end

TRM.loadedFiles = TRM.loadedFiles or {}
TRM.loadedFiles["Insights.lua"] = true
