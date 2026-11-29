-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...

-- Recommended talent builds for WoW Forever, each from a named source with
-- its link. WoW Forever's warrior trees are reworked (Bastion, Vanguard,
-- Focused Rage, Master of Defense, Gore Drinker...), so names here are as the
-- Forever calculator and armory show them; the trees themselves are read from
-- the game. A name the server doesn't have is reported "not found".
--
-- order = { { "Talent", points at this step }, ... } in the order to take
-- them (first point at level 10). Researched 27 Nov 2026.

local KT_PROT = "https://mobalytics.gg/wow-forever/profile/kalltorak/classes/protection-warrior-guide-leveling-and-end-game-wow-forever"
local AHL = "https://mobalytics.gg/wow-forever/classes/warrior-leveling-guide"
local KUNGEN = "https://worldofwarcraft.blizzard.com/en-us/forever/eu/armory/character/kungen-forever"

TRM.TalentBuilds = {
    kt_prot = {
        name = "Protection 1-60", pt = "Protection 1-60", author = "KallTorak", url = KT_PROT,
        use = "Sword and board 1-60, no respec: the regen tank", usePt = "Espada e escudo 1-60, sem respec: o tanque de regen",
        icon = "Interface\\Icons\\INV_Shield_06",
        about = "Sword and board from 1 to 60, no respec: Shield Specialization gives rage on block, the build comes online with Shield Block at 16. Protection up to Shield Slam at 40, then 20 points in Fury for crit and rage.",
        aboutPt = "Espada e escudo do 1 ao 60, sem respec: Shield Specialization dá raiva ao bloquear, a build engrena com Shield Block no 16. Protection até Shield Slam no 40, depois 20 pontos em Fury para crítico e raiva.",
        note = "Written order from his guide. The calculator on the same page shows a slightly different 3/15/33 spec.",
        notePt = "Ordem escrita do guia dele. A calculadora na mesma página mostra uma versão um pouco diferente, 3/15/33.",
        order = {
            { "Shield Specialization", 5 }, { "Improved Revenge", 3 }, { "Improved Thunder Clap", 2 },
            { "Last Stand", 1 }, { "Master of Defense", 2 }, { "Improved Thunder Clap", 1 },
            { "Improved Bloodrage", 1 }, { "Vanguard", 1 }, { "Improved Bloodrage", 1 },
            { "Improved Sunder Armor", 3 }, { "Concussion Blow", 1 },
            { "Focused Rage", 3 }, { "Improved Shield Wall", 1 }, { "Bastion", 5 }, { "Shield Slam", 1 },
            { "Cruelty", 5 }, { "Unbridled Wrath", 5 }, { "Blood Craze", 3 }, { "Piercing Howl", 1 },
            { "Lingering Rage", 1 }, { "Enrage", 5 },
        },
    },
    ahl_prot = {
        name = "Protection 1-60", pt = "Protection 1-60", author = "Ahlaundoh (Mobalytics Verified)", url = AHL,
        use = "Protection from 16, with Defiance", usePt = "Proteção desde o 16, com Defiance",
        icon = "Interface\\Icons\\Ability_Warrior_DefensiveStance",
        about = "Protection comes online as early as 16. Defiance instead of Improved Sunder Armor, Shield Slam at 40, then Fury (Cruelty, Lingering Rage, Enrage) and a little Arms.",
        aboutPt = "Protection engrena já no 16. Defiance no lugar de Improved Sunder Armor, Shield Slam no 40, depois Fury (Cruelty, Lingering Rage, Enrage) e um pouco de Arms.",
        order = {
            { "Shield Specialization", 5 }, { "Improved Revenge", 3 }, { "Improved Thunder Clap", 2 },
            { "Last Stand", 1 }, { "Master of Defense", 2 }, { "Improved Thunder Clap", 1 },
            { "Improved Bloodrage", 1 }, { "Vanguard", 1 }, { "Improved Bloodrage", 1 },
            { "Defiance", 3 }, { "Concussion Blow", 1 },
            { "Focused Rage", 3 }, { "Improved Shield Wall", 1 }, { "Bastion", 5 }, { "Shield Slam", 1 },
            { "Cruelty", 5 }, { "Lingering Rage", 5 }, { "Enrage", 5 }, { "Improved Rend", 3 }, { "Deflection", 2 },
        },
    },
    ahl_fury = {
        name = "Fury 1-60", pt = "Fury 1-60", author = "Ahlaundoh (Mobalytics Verified)", url = AHL,
        use = "Dual wield damage, strong from 36", usePt = "Dano com duas armas, forte a partir do 36",
        icon = "Interface\\Icons\\Ability_Warrior_InnerRage",
        about = "Fury doesn't really come online until 36: Cruelty and Unbridled Wrath first, dual wield, Death Wish at 30, Flurry, Bloodthirst at 40.",
        aboutPt = "Fury só engrena de verdade no 36: Cruelty e Unbridled Wrath primeiro, duas armas, Death Wish no 30, Flurry, Bloodthirst no 40.",
        note = "Levels 10-42 follow his order exactly; the points after 42 are his, in the order he lists them.",
        notePt = "Níveis 10-42 seguem a ordem dele; os pontos depois do 42 são os dele, na ordem em que ele lista.",
        order = {
            { "Cruelty", 5 }, { "Unbridled Wrath", 5 }, { "Enrage", 2 }, { "Blood Craze", 3 },
            { "Reckless Swings", 1 }, { "Dual Wield Specialization", 4 }, { "Death Wish", 1 },
            { "Gore Drinker", 2 }, { "Dual Wield Specialization", 1 }, { "Enrage", 1 }, { "Flurry", 3 },
            { "Improved Whirlwind", 2 }, { "Bloodthirst", 1 }, { "Enrage", 2 },
            { "Furious Precision", 3 }, { "Improved Execute", 2 }, { "Improved Berserker Rage", 2 },
            { "Deflection", 5 }, { "Improved Overpower", 2 }, { "Improved Tactical Mastery", 3 }, { "Anger Management", 1 },
        },
    },
    ahl_arms = {
        name = "Arms 1-60", pt = "Arms 1-60", author = "Ahlaundoh (Mobalytics Verified)", url = AHL,
        use = "Two-target damage, little sustain", usePt = "Dano em dois alvos, pouca sustentação",
        icon = "Interface\\Icons\\Ability_Warrior_SavageBlow",
        about = "Strong two-target damage with Sweeping Strikes at 30, Mortal Strike at 40, but no sustain. Then Fury for Cruelty, Unbridled Wrath and Enrage.",
        aboutPt = "Dano forte em dois alvos com Sweeping Strikes no 30, Mortal Strike no 40, mas sem sustentação. Depois Fury para Cruelty, Unbridled Wrath e Enrage.",
        note = "Points are his; between the levels he names, the order follows his list.",
        notePt = "Os pontos são os dele; entre os níveis que ele cita, a ordem segue a lista dele.",
        order = {
            { "Improved Rend", 3 }, { "Deflection", 2 }, { "Improved Overpower", 2 }, { "Deflection", 1 },
            { "Improved Charge", 2 }, { "Deep Wounds", 3 }, { "Deflection", 2 }, { "Spearing Strike", 1 },
            { "Two-Handed Weapon Specialization", 3 }, { "Sweeping Strikes", 1 }, { "Impale", 2 },
            { "Bloodthrill", 2 }, { "Weaponmaster", 5 }, { "Improved Slam", 2 }, { "Mortal Strike", 1 },
            { "Cruelty", 5 }, { "Unbridled Wrath", 5 }, { "Enrage", 5 }, { "Piercing Howl", 1 },
            { "Reckless Swings", 1 }, { "Lingering Rage", 2 },
        },
    },
    kungen = {
        name = "Fury / Prot (level 60)", pt = "Fury / Prot (nível 60)", author = "Kungen's armory", url = KUNGEN,
        use = "A level 60 spec to look at, points only", usePt = "Uma spec de nível 60 para consultar, só os pontos",
        icon = "Interface\\Icons\\Ability_Warrior_BattleShout",
        about = "Not a guide: the spec on the level 60 warrior 'Kungen' (guild Nihilum, EU) on the WoW Forever armory, 27 Nov 2026. Points only; the order is just tier by tier.",
        aboutPt = "Não é um guia: a spec do guerreiro nível 60 'Kungen' (guilda Nihilum, EU) na armory do WoW Forever, 27 nov 2026. Só os pontos; a ordem é apenas fileira por fileira.",
        noOrder = true,
        order = {
            { "Cruelty", 5 }, { "Unbridled Wrath", 5 }, { "Lingering Rage", 1 }, { "Shield Specialization", 5 },
            { "Blood Craze", 3 }, { "Improved Revenge", 3 }, { "Improved Thunder Clap", 2 }, { "Enrage", 5 },
            { "Reckless Swings", 1 }, { "Improved Thunder Clap", 1 }, { "Anticipation", 1 }, { "Last Stand", 1 },
            { "Master of Defense", 2 }, { "Vanguard", 1 }, { "Death Wish", 1 }, { "Improved Berserker Rage", 2 },
            { "Gore Drinker", 2 }, { "Improved Intercept", 2 }, { "Flurry", 3 }, { "Bloodthirst", 1 }, { "Deflection", 4 },
        },
    },
}
TRM.TalentBuildOrder = { "kt_prot", "ahl_prot", "ahl_fury", "ahl_arms", "kungen" }

-- When to level what: what each source says, in its own terms.
TRM.TalentAdvice = {
    { who = "KallTorak", url = KT_PROT,
      en = "Protection from 10 to 60 with no respec. Less raw damage than Arms or Fury, and a slow start before Shield Block at 16.",
      pt = "Protection do 10 ao 60, sem respec. Menos dano que Arms ou Fury, e começo lento antes do Shield Block no 16." },
    { who = "KallTorak", url = "https://www.youtube.com/watch?v=4rd_WQ66494",
      en = "Spirit heals less per point at low level (about 0.5 at level 1, 0.8 by 60); levels 1-20 get boosted regen that fades around 23-24.",
      pt = "O Espírito cura menos por ponto no começo (cerca de 0,5 no nível 1, 0,8 no 60); os níveis 1-20 têm regen aumentada que some perto do 23-24." },
    { who = "Ahlaundoh (Mobalytics Verified)", url = AHL,
      en = "Level as Protection; a respec to Fury around 40 is an option. The earliest Fury is worth it is level 36.",
      pt = "Upe de Protection; trocar para Fury perto do 40 é uma opção. O mais cedo que Fury compensa é o nível 36." },
    { who = "MetaGoblin", url = "https://www.youtube.com/watch?v=fClAXeLVhEg",
      en = "On WoW Forever (HP5 + Troll Spirit): Protection early for the rage from blocks; respec to Arms at 30 for Sweeping Strikes and Whirlwind damage.",
      pt = "No WoW Forever (HP5 + Espírito de Troll): Protection no começo pela raiva dos bloqueios; respec para Arms no 30 por Sweeping Strikes e Whirlwind." },
}

TRM.loadedFiles = TRM.loadedFiles or {}
TRM.loadedFiles["Data/Talents.lua"] = true
