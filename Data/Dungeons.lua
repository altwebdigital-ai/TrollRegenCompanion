-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...

-- Dungeons tab data. Rules for this file:
--   * every tip and mechanic names its source; an entry without one is never shown
--   * summaries in our own words, 1-3 lines, never copied text
--   * nothing invented: when no source covers a boss, it stays "No tip recorded yet"
-- Boss names and levels: the DungeonJournal addon (Exehn) and wowcalc.net.
-- Collected 27 Nov 2026. Not found and left out on purpose: Frenziiii (no
-- public page found), and anything said only inside a video (no transcript).

TRM.DungeonData = {}
local DD = TRM.DungeonData

-------------------------------------------------------------------------------
-- Sources
-------------------------------------------------------------------------------
local WC = "https://wowcalc.net/en/forever/guides/dungeons/"
DD.sources = {
    kt_guide = { author = "KallTorak", title = "Regen Troll Warrior - A Guide To Spirit Stacking (Mobalytics)",
        url = "https://mobalytics.gg/wow-forever/classes/regen-troll-warrior-spirit-stacking-guide" },
    kt_gear = { author = "KallTorak", title = "The Troll Regen Warrior Guide: Spirit Gear, Consumes & Enchants (YouTube)",
        url = "https://www.youtube.com/watch?v=9myI36q_nsQ" },
    kt_withermaw = { author = "KallTorak", title = "This Boss Should NOT Be Soloable, Troll Regeneration Says Otherwise (YouTube)",
        url = "https://www.youtube.com/watch?v=oALjM0mVzqU" },
    kt_withermaw_vod = { author = "KallTorak", title = "Solo Dungeon Challenge - Blackmaw Hold - Soloing Withermaw For Shield (stream)",
        url = "https://www.youtube.com/watch?v=VXf0tqmAbWU" },
    kt_questioner = { author = "KallTorak", title = "Can a 270 Spirit Troll Warrior Solo the Questioner in Alcaz Prison? (YouTube)",
        url = "https://www.youtube.com/watch?v=rGYyLDEuCtQ" },
    kt_alcaz = { author = "KallTorak", title = "How I Turned My Troll Warrior Into a Life Regeneration God (YouTube)",
        url = "https://www.youtube.com/watch?v=c-epowtr3r8" },
    kt_princess = { author = "KallTorak", title = "Can a Troll Warrior Solo Princess with 200+ Spirit? (YouTube)",
        url = "https://www.youtube.com/watch?v=99lMd3Gcxbs" },
    kt_zf = { author = "KallTorak", title = "Spirit Stacking Troll - Solo ZF + Leveling Later (stream)",
        url = "https://www.youtube.com/watch?v=KiUvUMyq4G4" },
    kt_dalaran = { author = "KallTorak", title = "Solo Dalaran Dungeon Challenge (stream)",
        url = "https://www.youtube.com/watch?v=_PdKj34f86w" },
    kt_farm = { author = "KallTorak", title = "Protection Warrior Solo Dungeon Farm - Farming SFK, ROL, and Wetlands (stream)",
        url = "https://www.youtube.com/watch?v=wMO6G0eA-hc" },
    fr_princess = { author = "@foreverrouteswow", title = "235 SPIRIT / LEVEL 55 WARRIOR (Instagram)",
        url = "https://www.instagram.com/reel/DgGiappCn_M/" },
    kami_hp5 = { author = "Kami (KamiLabs), on MetaGoblin's video", title = "WoW Forever HP5 Build: Items, Enchants and Limits",
        url = "https://kami-labs.fr/en/wow-forever/wow-forever-build-hp5-regeneration-guerrier/" },
    wc_thanes = { author = "wowcalc.net", title = "Hall of Thanes (group guide)", url = WC .. "hall-of-thanes" },
    wc_rol = { author = "wowcalc.net", title = "Ruins of Lordaeron (group guide)", url = WC .. "ruins-of-lordaeron" },
    wc_wetlands = { author = "wowcalc.net", title = "Excavation Site: Wetlands (group guide)", url = WC .. "excavation-site-wetlands" },
    wc_dalaran = { author = "wowcalc.net", title = "City of Dalaran (group guide)", url = WC .. "city-of-dalaran" },
    wc_drowned = { author = "wowcalc.net", title = "Drowned City (group guide)", url = WC .. "drowned-city" },
    wc_kroldok = { author = "wowcalc.net", title = "Krol'dok Stronghold (group guide)", url = WC .. "krol-dok-stronghold" },
    wc_zf = { author = "wowcalc.net", title = "Zul'Farrak (group guide, Classic values)", url = WC .. "zul-farrak" },
    wc_mara = { author = "wowcalc.net", title = "Maraudon (group guide, Classic values)", url = WC .. "maraudon" },
    wc_alcaz = { author = "wowcalc.net", title = "Alcaz Prison (group guide)", url = WC .. "alcaz-prison" },
    wc_blackmaw = { author = "wowcalc.net", title = "Blackmaw Hold (group guide)", url = WC .. "blackmaw-hold" },
}

-- Hit cap used by the estimate (KallTorak's guide: 6% against bosses two
-- levels above you, 2H or 1H + shield, all of it from gear).
DD.hitCap = {
    { gap = 2, pct = 6, src = "kt_guide" },
}

-------------------------------------------------------------------------------
-- Dungeons and bosses (levels: DungeonJournal / wowcalc; nil = not known yet)
-------------------------------------------------------------------------------
DD.dungeons = {
    { key = "thanes", name = "Hall of Thanes", min = 13, max = 18, fdj = "Hall of Thanes", bosses = {
        { name = "Faldrim Anvilmar", level = 16 }, { name = "Magmatus", level = 16 },
        { name = "Plunder", level = 16 }, { name = "Durgen Dirgehammer", level = 16 },
    } },
    { key = "rol", name = "Ruins of Lordaeron", min = 15, max = 20, fdj = "Ruins of Lordaeron", bosses = {
        { name = "The Baron", level = 17 }, { name = "Witherfang", level = 17 }, { name = "The Abandoned", level = 18 },
        { name = "Bjork", level = 19 }, { name = "Viktor the Vile", level = 19 }, { name = "Lordaeron Captain", level = 19 },
        { name = "Rath'mael", level = 20 },
    } },
    { key = "wetlands", name = "Excavation Site: Wetlands", min = 26, max = 31, fdj = "Excavation Site: Wetlands", bosses = {
        { name = "Saltspine", level = 28 }, { name = "Shadetooth", level = 29 }, { name = "Highland Horror" },
        { name = "Relic Guardian", level = 31 },
    } },
    { key = "dalaran", name = "City of Dalaran", min = 28, max = 33, fdj = "City of Dalaran", bosses = {
        { name = "Atrexis the Grave Knight", level = 29 }, { name = "Lyn" }, { name = "Arcane Anomaly", level = 30 },
        { name = "Arcanic Enigma", level = 30 }, { name = "Unstable Sentinel", level = 31 }, { name = "Mana Devourer", level = 31 },
        { name = "Fel Ancient", level = 32 }, { name = "Shade of the Archmage", level = 33 },
    } },
    { key = "drowned", name = "The Drowned City", min = 35, max = 40, fdj = "The Drowned City", bosses = {
        { name = "Zul'Alai" }, { name = "Var'Taka" }, { name = "Primeval Elemental" }, { name = "Captain Dreadrise" },
        { name = "Deathless Marrow" }, { name = "Gill" }, { name = "Umbra" }, { name = '"Pyromancer" Braxton' },
        { name = "Min'loth the Serpent" },
    } },
    { key = "kroldok", name = "Krol'dok Stronghold", min = 40, max = 45, fdj = "Krol'dok Stronghold", bosses = {
        { name = "Kroog", level = 41 }, { name = "Slavecrusher Grox", level = 42 }, { name = "Bossman Toof", level = 42 },
        { name = "Twilight Commander Zarmok", level = 43 }, { name = "War Handler Ashka", level = 43 },
        { name = "Nar'gurk", level = 44 }, { name = "Overlord Mugg", level = 45 },
    } },
    { key = "zf", name = "Zul'Farrak", min = 44, max = 54, fdj = "Zul'Farrak", bosses = {
        { name = "Nekrum Gutchewer", level = 45 }, { name = "Sergeant Bly", level = 45 }, { name = "Zerillis", level = 45 },
        { name = "Sandarr Dunereaver", level = 45 }, { name = "Dustwraith", level = 45 }, { name = "Theka the Martyr", level = 46 },
        { name = "Witch Doctor Zum'rah", level = 46 }, { name = "Hydromancer Velratha", level = 46 }, { name = "Gahz'rilla", level = 46 },
        { name = "Ruuzlu", level = 46 }, { name = "Shadowpriest Sezz'ziz", level = 47 }, { name = "Antu'sul", level = 48 },
        { name = "Chief Ukorz Sandscalp", level = 48 },
    } },
    { key = "mara", name = "Maraudon", min = 46, max = 55, fdj = "Maraudon", bosses = {
        { name = "Lord Vyletongue", level = 47 }, { name = "Noxxion", level = 48 }, { name = "Razorlash", level = 48 },
        { name = "Meshlok the Harvester", level = 48 }, { name = "Celebras the Cursed", level = 49 }, { name = "Landslide", level = 50 },
        { name = "Tinkerer Gizlock", level = 50 }, { name = "Rotgrip", level = 50 }, { name = "Princess Theradras", level = 51 },
    } },
    { key = "alcaz", name = "Alcaz Prison", min = 48, max = 53, fdj = "Alcaz Prison", bosses = {
        { name = "Overseer Wrex", level = 50 }, { name = "Tidemistress Ca'zass", level = 50 }, { name = "The Questioner", level = 51 },
        { name = "Katerina the Cleaner", level = 52 }, { name = "Blazeroar", level = 53 },
    } },
    { key = "blackmaw", name = "Blackmaw Hold", min = 55, max = 60, fdj = "Blackmaw Hold", bosses = {
        { name = "Moontouched Wanderer", level = 55 }, { name = "Gortek the Apprentice", level = 55 },
        { name = "Tunnelweb Matriarch", level = 55 }, { name = "Impaan the Imprisoner", level = 57 }, { name = "Withermaw", level = 58 },
        { name = "Bonesnout the Unbroken", level = 58 }, { name = "Elder Shaman Bloodmane", level = 59 },
        { name = "Blackmaw Behemoth", level = 59 }, { name = "Unbound Spirit", level = 59 }, { name = "Varrox Bleakhoof", level = 60 },
    } },
}

-- (2.2.0) Every other dungeon and raid comes from TRC's item database
-- (Data/ItemDB.lua DB.instances, wowsims): its bosses are the NPCs that drop
-- items there. Entries above win over it (levels, boss names and order).

-- (2.2.0) The icon of each dungeon in the list, by the item database's zone
-- id: a game icon picked to fit the place (an art choice, not data). Others
-- get a map.
DD.icons = {
    [2437] = "Spell_Fire_FlameShock",            -- Ragefire Chasm
    [1581] = "Trade_Mining",                     -- The Deadmines
    [718] = "Spell_Nature_Sleep",                -- Wailing Caverns
    [209] = "Ability_Mount_BlackDireWolf",       -- Shadowfang Keep
    [719] = "Ability_Hunter_Pet_Turtle",         -- Blackfathom Deeps
    [717] = "INV_Misc_Key_03",                   -- The Stockade
    [721] = "Trade_Engineering",                 -- Gnomeregan
    [491] = "Ability_Hunter_Pet_Boar",           -- Razorfen Kraul
    [796] = "Spell_Holy_HolySmite",              -- Scarlet Monastery
    [722] = "Spell_Frost_FrostNova",             -- Razorfen Downs
    [1337] = "Spell_Nature_Earthquake",          -- Uldaman
    [1176] = "Spell_Nature_InsectSwarm",         -- Zul'Farrak
    [2100] = "INV_Misc_Gem_Amethyst_02",         -- Maraudon
    [1477] = "INV_Misc_Head_Dragon_Green",       -- The Temple of Atal'Hakkar
    [1584] = "Spell_Fire_LavaSpawn",             -- Blackrock Depths
    [1583] = "INV_Misc_Head_Dragon_Black",       -- Blackrock Spire
    [2557] = "Ability_Druid_Maul",               -- Dire Maul
    [2017] = "Spell_Shadow_AnimateDead",         -- Stratholme
    [2057] = "Spell_Shadow_RaiseDead",           -- Scholomance
    [16919] = "INV_Hammer_09",                   -- Hall of Thanes
    [16611] = "Spell_Shadow_DeathCoil",          -- Ruins of Lordaeron
    [16732] = "INV_Pick_02",                     -- Excavation Site: Wetlands
    [16544] = "Spell_Arcane_PortalDalaran",      -- City of Dalaran
    [16550] = "Spell_Frost_SummonWaterElemental", -- The Drowned City
    [16842] = "Ability_Warrior_WarCry",          -- Krol'dok Stronghold
    [16620] = "Spell_Frost_ChainsOfIce",         -- Alcaz Prison
    [16554] = "Ability_Racial_BearForm",         -- Blackmaw Hold
    [16667] = "Ability_Hunter_Pet_Raptor",       -- The Shaper's Terrace
    [1977] = "Ability_Mount_JungleTiger",        -- Zul'Gurub
    [2717] = "Spell_Fire_Volcano",               -- Molten Core
    [2159] = "INV_Misc_Head_Dragon_01",          -- Onyxia's Lair
    [2677] = "Spell_Shadow_ShadowWordDominate",  -- Blackwing Lair
    [3429] = "INV_Misc_AhnQirajTrinket_01",      -- Ruins of Ahn'Qiraj
    [3428] = "INV_Misc_AhnQirajTrinket_03",      -- Ahn'Qiraj
    [3456] = "Spell_Shadow_AbominationExplosion", -- Naxxramas
    -- wings (key "z" .. zone .. "_" .. wing, see tools/gen_itemdb.py WINGS)
    ["z1583_lbrs"] = "INV_Misc_MonsterSpiderCarapace_01", -- Lower Blackrock Spire
    ["z1583_ubrs"] = "INV_Misc_Head_Dragon_Black",        -- Upper Blackrock Spire
    ["z796_gy"] = "INV_Misc_Bone_HumanSkull_01",          -- SM Graveyard
    ["z796_lib"] = "INV_Misc_Book_09",                    -- SM Library
    ["z796_arm"] = "INV_Shield_06",                       -- SM Armory
    ["z796_cath"] = "Spell_Holy_HolySmite",               -- SM Cathedral
    ["z2557_east"] = "Spell_Nature_Thorns",               -- Dire Maul East
    ["z2557_west"] = "Spell_Arcane_StarFire",             -- Dire Maul West
    ["z2557_north"] = "INV_Crown_01",                     -- Dire Maul North
}

-- (2.2.0) Other names the game's group finder may use for a dungeon (its
-- levels are read from there when the data has none), by zone id, or by key
-- for a wing (a wing the finder doesn't list alone gets its whole dungeon's
-- range, and says so).
DD.lfgNames = {
    ["z1583_lbrs"] = { "Blackrock Spire Lower", "LBRS" },
    ["z1583_ubrs"] = { "Blackrock Spire Upper", "UBRS" },
    ["z796_gy"] = { "Scarlet Monastery Graveyard" },
    ["z796_lib"] = { "Scarlet Monastery Library" },
    ["z796_arm"] = { "Scarlet Monastery Armory", "Scarlet Monastery Armoury" },
    ["z796_cath"] = { "Scarlet Monastery Cathedral" },
    ["z2557_east"] = { "Dire Maul East", "Warpwood Quarter" },
    ["z2557_west"] = { "Dire Maul West", "Capital Gardens" },
    ["z2557_north"] = { "Dire Maul North", "Gordok Commons" },
    [1477] = { "Sunken Temple" },
    [3428] = { "Temple of Ahn'Qiraj" },
    [1581] = { "Deadmines" },
    [717] = { "Stormwind Stockade" },
}

-------------------------------------------------------------------------------
-- Tips by boss. kind: route | consumes | gear | tip
-------------------------------------------------------------------------------
DD.tips = {
    -- From the video's auto captions, watched 27 Nov 2026; times are video times.
    ["Withermaw"] = {
        { kind = "tip", src = "kt_withermaw", text = "Soloed at level 58-59 with about 250-270 Spirit, three kills on stream. " ..
            "The key is a ledge: from it he could control Withermaw, regen passively while the boss couldn't reach him, and bandage in the downtime (3:13).", textPt = "Matou com nível 58-59 e cerca de 250-270 de Spirit, três vitórias na live. A chave é um barranco: de lá ele controlava o Withermaw, regenerava passivamente sem o chefe alcançá-lo e usava bandagem nas pausas (3:13)." },
        { kind = "tip", src = "kt_withermaw", text = "This kind of stalling and juggling is where a Troll beats an Undead: the Troll heals passively while out of reach (2:05, 3:52).", textPt = "Esse tipo de enrolar e malabarismo é onde o Troll supera o Undead: o Troll se cura passivamente fora do alcance (2:05, 3:52)." },
        { kind = "route", src = "kt_withermaw", text = "On the way in: don't go near the rock by the fisherman (it pulls), and Hamstring the patrolling fish if they come. " ..
            "Interrupt the plague casters' Summon Swarm with Concussion Blow; Shield Bash doesn't work on them (6:34-8:12).", textPt = "No caminho: não chegue perto da pedra ao lado do pescador (ela puxa mobs) e use Hamstring nos peixes que patrulham, se vierem. Interrompa o Summon Swarm dos conjuradores de praga com Concussion Blow; o Shield Bash não funciona neles (6:34-8:12)." },
        { kind = "route", src = "kt_withermaw", text = "The rat packs are the hardest trash: their disease hits every 5 s. He opens with Demoralizing Shout and Shield Wall " ..
            "(Improved Shield Wall, Protection), kills rats fast, uses Victory Rush on cooldown, Retaliation, Healthstone and a potion (9:39-11:13).", textPt = "Os grupos de ratos são o lixo mais difícil: a doença deles acerta a cada 5 s. Ele abre com Demoralizing Shout e Shield Wall (Improved Shield Wall, Proteção), mata os ratos rápido, usa Victory Rush a cada recarga, Retaliation, Healthstone e uma poção (9:39-11:13)." },
        { kind = "consumes", src = "kt_withermaw", text = "The owlbeast pack's Moonfire takes about a third of his health: he uses a Greater Arcane Protection Potion " ..
            "and Recklessness, and calls it harder than the boss (12:32-14:14, 15:33).", textPt = "O Moonfire do grupo de owlbeasts tira cerca de um terço da vida dele: ele usa uma Greater Arcane Protection Potion e Recklessness, e diz que é mais difícil que o chefe (12:32-14:14, 15:33)." },
        { kind = "gear", src = "kt_withermaw", text = "His set is mostly BoE from the auction house: Imbued Plate Armor, Bloodstone Hammer, Garrett Family Crest, " ..
            "Girdle of Uther, Lightforge Gauntlets; plus Fury Visor (warrior quest) and Lifeblood Amulet (14:20-15:29, names from auto captions).", textPt = "O set dele é quase todo BoE da casa de leilões: Imbued Plate Armor, Bloodstone Hammer, Garrett Family Crest, Girdle of Uther, Lightforge Gauntlets; mais Fury Visor (missão de guerreiro) e Lifeblood Amulet (14:20-15:29, nomes tirados das legendas automáticas)." },
        { kind = "tip", src = "kt_withermaw_vod", text = "Full stream of the Withermaw solo for the shield (no written notes).", textPt = "Live completa do solo no Withermaw para pegar o escudo (sem notas escritas)." },
    },
    ["The Questioner"] = {
        { kind = "tip", src = "kt_questioner", text = "Soloed by a level 59 deep Protection troll with 270 Spirit buffed, about 34.6 HP/s in combat, " ..
            "farming the Girdle of Extracted Answers (0:12-1:24).", textPt = "Morto solo por um troll Proteção profundo nível 59 com 270 de Spirit com buffs, cerca de 34,6 HP/s em combate, farmando o Girdle of Extracted Answers (0:12-1:24)." },
        { kind = "tip", src = "kt_questioner", text = "He's immune to stuns. Interrupt his Drain Life, keep Demoralizing Shout up (a big hit landed when it fell off), " ..
            "use Disarm, and keep Recklessness and Retaliation for later (8:27-10:31).", textPt = "Ele é imune a stun. Interrompa o Drain Life dele, mantenha o Demoralizing Shout ativo (um golpe forte entrou quando caiu), use Disarm e guarde Recklessness e Retaliation para mais tarde (8:27-10:31)." },
        { kind = "consumes", src = "kt_questioner", text = "Save the Lifestone heal for very low health: it heals more the lower you are (10:40).", textPt = "Guarde a cura da Lifestone para vida muito baixa: ela cura mais quanto menor sua vida (10:40)." },
        { kind = "consumes", src = "kt_questioner", text = "His buffs for it: Spirit food, the campfire stats buff, Elixir of the Whale, a Troll's Blood elixir and Elixir of Fortitude (3:18-3:28).", textPt = "Os buffs dele para isso: comida de Spirit, o buff de stats da fogueira, Elixir of the Whale, um elixir de Troll's Blood e Elixir of Fortitude (3:18-3:28)." },
        { kind = "gear", src = "kt_questioner", text = "Lifeblood Amulet (14 Sta, 18 HP5) beats any Spirit amulet. Lifestone (15 HP5 + heal), Ankh of Life (12 Spirit + heal), " ..
            "Garrett Family Crest (17 Spirit), Girdle of Uther and Lightforge gauntlets; cheap greens from the AH fill the rest (1:37-3:18).", textPt = "Lifeblood Amulet (14 Sta, 18 HP5) é melhor que qualquer amuleto de Spirit. Lifestone (15 HP5 + cura), Ankh of Life (12 Spirit + cura), Garrett Family Crest (17 Spirit), Girdle of Uther e Lightforge Gauntlets; verdes baratos da casa de leilões completam o resto (1:37-3:18)." },
    },
    ["Princess Theradras"] = {
        { kind = "tip", src = "kt_princess", text = "Soloed at level 55, 4 levels above her, with deep Protection and 200+ Spirit; " ..
            "at 60 she should be easy (4:49, 11:56).", textPt = "Morta solo no nível 55, 4 níveis acima dela, com Proteção profunda e 200+ de Spirit; no 60 deve ser fácil (4:49, 11:56)." },
        { kind = "tip", src = "kt_princess", text = "She fears: keep Berserker Rage for it. Bleeds don't work on her, so skip Rend. " ..
            "Her Thrash is the dangerous part. Keep Sunder Armor up (14:29-16:59).", textPt = "Ela dá medo: guarde o Berserker Rage para isso. Sangramentos não funcionam nela, então pule o Rend. O Thrash dela é a parte perigosa. Mantenha o Sunder Armor ativo (14:29-16:59)." },
        { kind = "tip", src = "kt_princess", text = "Worst case, run: the in-combat regen heals you while you kite her (16:26).", textPt = "No pior caso, corra: a regen em combate cura você enquanto você kita ela (16:26)." },
        { kind = "consumes", src = "kt_princess", text = "Pop every cooldown at the pull, drink health potions, and bandage in the breaks: " ..
            "the bandage is only a 60 s cooldown. Keep the Lifestone heal for under 20% health (13:35-16:12).", textPt = "Use todas as recargas na puxada, tome poções de vida e use bandagem nas pausas: a bandagem tem só 60 s de recarga. Guarde a cura da Lifestone para menos de 20% de vida (13:35-16:12)." },
        { kind = "route", src = "kt_princess", text = "On the way: you'll have to kill a four-lizard pack, the behemoth can be avoided, " ..
            "and some level 49 groups can be tanked aside so the patrol doesn't join (6:19-7:10).", textPt = "No caminho: você terá de matar um grupo de quatro lagartos, o behemoth pode ser evitado, e alguns grupos de nível 49 podem ser tankados à parte para a patrulha não se juntar (6:19-7:10)." },
        { kind = "gear", src = "kt_princess", text = "Mostly cheap gear from quests and the AH: Mug'thol's Helm (BoE, 10 Str, 17 Sta, 17 Spirit), " ..
            "Girdle of Uther, Lightforge Gauntlets, Lifestone and Ankh of Life (both with on-use heals) (3:35-4:23, 8:54-9:12).", textPt = "Quase tudo equipamento barato de missões e da casa de leilões: Mug'thol's Helm (BoE, 10 Str, 17 Sta, 17 Spirit), Girdle of Uther, Lightforge Gauntlets, Lifestone e Ankh of Life (ambos com cura de uso) (3:35-4:23, 8:54-9:12)." },
        { kind = "gear", src = "kt_princess", text = "Her drop worth farming: the Blackstone Ring (hit, attack power, Stamina) (5:05).", textPt = "O drop dela que vale farmar: o Blackstone Ring (acerto, poder de ataque, Stamina) (5:05)." },
        { kind = "gear", src = "fr_princess", text = "Before swapping gear for a target, test the swap on safe pulls: compare health and downtime " ..
            "with the same weapon and consumables, and keep enough damage and defense.", textPt = "Antes de trocar de equipamento para um alvo, teste a troca em puxadas seguras: compare vida e tempo parado com a mesma arma e os mesmos consumíveis, e mantenha dano e defesa suficientes." },
        { kind = "tip", src = "fr_princess", text = "A solo example, not a guaranteed kill. Regeneration keeps 20% of normal health regen " ..
            "running in combat, not 20% of max health.", textPt = "Um exemplo de solo, não uma vitória garantida. A Regeneração mantém 20% da regen de vida normal rodando em combate, não 20% da vida máxima." },
    },
}

-- Notes for a whole dungeon (solo runs on video), shown on each of its bosses.
DD.dungeonTips = {
    zf = { { src = "kt_zf", text = "Stream of a Spirit-stacking Troll soloing Zul'Farrak (no written notes).", textPt = "Live de um Troll de Spirit stacking fazendo Zul'Farrak solo (sem notas escritas)." } },
    dalaran = { { src = "kt_dalaran", text = "Stream of a solo City of Dalaran run (no written notes).", textPt = "Live de uma run solo em City of Dalaran (sem notas escritas)." } },
    rol = { { src = "kt_farm", text = "Stream of a Protection warrior solo-farming Ruins of Lordaeron (no written notes).", textPt = "Live de um guerreiro Proteção farmando Ruins of Lordaeron solo (sem notas escritas)." } },
    wetlands = { { src = "kt_farm", text = "Stream of a Protection warrior solo-farming the Wetlands excavation site (no written notes).", textPt = "Live de um guerreiro Proteção farmando o Excavation Site: Wetlands solo (sem notas escritas)." } },
    alcaz = { { src = "kt_alcaz", text = "Pushed in-combat regen past 2,000 HP per minute and tested it by soloing Alcaz Prison, boss by boss.", textPt = "Levou a regen em combate acima de 2.000 de vida por minuto e testou fazendo Alcaz Prison solo, chefe por chefe." } },
}

-------------------------------------------------------------------------------
-- (1.9.2) Solo references: only the numbers the source itself states (copied
-- from the tips above, same videos). level: number or "lo-hi"; spirit / hps /
-- perMin only when said; plus = "or more".
-------------------------------------------------------------------------------
DD.solos = {
    ["The Questioner"] = {
        { src = "kt_questioner", level = 59, spirit = 270, hps = 34.6, note = "deep Protection, buffed", notePt = "Proteção profunda, com buffs" },
    },
    ["Withermaw"] = {
        { src = "kt_withermaw", level = "58-59", spirit = 250, spiritMax = 270, note = "three kills on stream", notePt = "três vitórias na live" },
    },
    ["Princess Theradras"] = {
        { src = "kt_princess", level = 55, spirit = 200, plus = true, note = "deep Protection, 4 levels above her", notePt = "Proteção profunda, 4 níveis acima dela" },
        { src = "fr_princess", level = 55, spirit = 235 },
    },
}
DD.dungeonSolos = {
    alcaz = { { src = "kt_alcaz", perMin = 2000, plus = true, note = "boss by boss", notePt = "chefe por chefe" } },
}

-------------------------------------------------------------------------------
-- Mechanics (wowcalc.net group guides: a factual base, not solo advice)
-------------------------------------------------------------------------------
-- M(src, text, textPt): textPt is the Portuguese version (optional).
local function M(src, text, textPt) return { src = src, text = text, textPt = textPt } end
DD.mechanics = {
    -- Hall of Thanes
    ["Faldrim Anvilmar"] = { M("wc_thanes", "Curse: -20% attack and cast speed. Interruptible shadow blasts.", "Maldição: -20% de velocidade de ataque e de conjuração. Rajadas de sombra interrompíveis.") },
    ["Magmatus"] = { M("wc_thanes", "Fire damage over time and a fire pulse. Kill the Dark Iron Summoner first.", "Dano de fogo contínuo e um pulso de fogo. Mate o Dark Iron Summoner primeiro.") },
    ["Plunder"] = { M("wc_thanes", "Knock Away can throw you into another pack: pull him alone with a wall behind you.", "O Knock Away pode te jogar em outro grupo: puxe ele sozinho com uma parede atrás de você.") },
    ["Durgen Dirgehammer"] = { M("wc_thanes", "Fears and makes the tank bleed. Two Lesser Stone Golems. A fear break is recommended.", "Dá medo e faz o tank sangrar. Dois Lesser Stone Golems. Recomenda-se um quebra-medo.") },
    -- Ruins of Lordaeron
    ["Witherfang"] = { M("wc_rol", "Leech Poison; adds.", "Leech Poison; adds.") },
    ["The Baron"] = { M("wc_rol", "Hits very hard and can knock the tank out; skeleton packs.", "Bate muito forte e pode derrubar o tank; grupos de esqueletos.") },
    ["The Abandoned"] = { M("wc_rol", "Frost Nova root. Life Drain heals him: interrupt or stun it.", "Frost Nova prende no lugar. O Life Drain cura ele: interrompa ou atordoe.") },
    ["Bjork"] = { M("wc_rol", "3 s magic immunity; ghoul packs nearby.", "3 s de imunidade a magia; grupos de carniçais por perto.") },
    ["Rath'mael"] = { M("wc_rol", "Flamestrike: fire on the ground.", "Flamestrike: fogo no chão.") },
    ["Viktor the Vile"] = { M("wc_rol", "Optional boss: waves of undead.", "Chefe opcional: ondas de mortos-vivos.") },
    -- Excavation Site: Wetlands
    ["Saltspine"] = { M("wc_wetlands", "Fatal Bite steals 40 life. Dust Storm: -25% hit chance.", "Fatal Bite rouba 40 de vida. Dust Storm: -25% de chance de acerto.") },
    ["Shadetooth"] = { M("wc_wetlands", "5 s fear roar; enrages near death; two Thicket Hunters.", "Rugido de medo de 5 s; enfurece perto da morte; dois Thicket Hunters.") },
    ["Highland Horror"] = { M("wc_wetlands", "Slime adds.", "Adds de gosma.") },
    ["Relic Guardian"] = { M("wc_wetlands", "Frontal smash, knocks the tank back, stuns nearby, slowing thunderclap.", "Pancada frontal, joga o tank para trás, atordoa quem está perto, trovão que reduz a velocidade.") },
    -- City of Dalaran
    ["Atrexis the Grave Knight"] = { M("wc_dalaran", "Skeleton adds; Unholy Frenzy.", "Adds de esqueleto; Unholy Frenzy.") },
    ["Lyn"] = { M("wc_dalaran", "Optional. Undead adds; Shadow Bolt Volley (interrupt it); Curse of Thorns.", "Opcional. Adds mortos-vivos; Shadow Bolt Volley (interrompa); Curse of Thorns.") },
    ["Arcane Anomaly"] = { M("wc_dalaran", "Focal Blast: a frontal beam.", "Focal Blast: um raio frontal.") },
    ["Arcanic Enigma"] = { M("wc_dalaran", "Polymorph up to 8 s; waves of Manalings.", "Polymorph de até 8 s; ondas de Manalings.") },
    ["Unstable Sentinel"] = { M("wc_dalaran", "Arcane pulses.", "Pulsos arcanos.") },
    ["Mana Devourer"] = { M("wc_dalaran", "Drains.", "Drena.") },
    ["Fel Ancient"] = { M("wc_dalaran", "Poison on the ground; 6 s root.", "Veneno no chão; 6 s preso.") },
    ["Shade of the Archmage"] = { M("wc_dalaran", "Mass Polymorph 8 s; Evocation.", "Mass Polymorph de 8 s; Evocation.") },
    -- The Drowned City
    ["Zul'Alai"] = { M("wc_drowned", "Stun slam. At 30% health he gains attack speed and heals himself.", "Pancada que atordoa. Com 30% de vida ele ganha velocidade de ataque e se cura.") },
    ["Var'Taka"] = { M("wc_drowned", "Harpoon pull and cleave. Two healer priestesses: kill them first.", "Puxão de arpão e golpe em área. Duas sacerdotisas curandeiras: mate elas primeiro.") },
    ["Primeval Elemental"] = { M("wc_drowned", "Optional. Interruptible Waterbolt.", "Opcional. Waterbolt interrompível.") },
    ["Captain Dreadrise"] = { M("wc_drowned", "Water-bubble stun; interruptible volley. Kill the crew first.", "Stun de bolha d'água; rajada interrompível. Mate a tripulação primeiro.") },
    ["Deathless Marrow"] = { M("wc_drowned", "Waves of adds (the Guardians' Shield Slam stuns). Each dead add makes him take 20% more damage.", "Ondas de adds (o Shield Slam dos Guardians atordoa). Cada add morto faz ele receber 20% a mais de dano.") },
    ["Min'loth the Serpent"] = { M("wc_drowned", "Comes back at full health once at 0 HP; poison volley and Fear (Tremor Totem counters it).", "Volta com a vida cheia uma vez ao chegar a 0 de vida; rajada de veneno e Fear (o Tremor Totem anula).") },
    -- Krol'dok Stronghold
    ["Slavecrusher Grox"] = { M("wc_kroldok", "Calls prisoners; attack-speed buff; knockdown.", "Chama prisioneiros; buff de velocidade de ataque; derrubada.") },
    ["Twilight Commander Zarmok"] = { M("wc_kroldok", "8-yard bleeding whirl; charge; enrages late.", "Redemoinho de sangramento de 8 jardas; investida; enfurece no fim.") },
    ["War Handler Ashka"] = { M("wc_kroldok", "Two wolves (bring stuns).", "Dois lobos (leve stuns).") },
    ["Nar'gurk"] = { M("wc_kroldok", "Shadow Bolt Volley; mind control up to 20 s; adds.", "Shadow Bolt Volley; controle mental de até 20 s; adds.") },
    ["Bossman Toof"] = { M("wc_kroldok", "Mortal Strike, Thunder Clap, Demoralizing Shout; two shamans; brutes in pairs.", "Mortal Strike, Thunder Clap, Demoralizing Shout; dois xamãs; brutamontes em duplas.") },
    ["Overlord Mugg"] = { M("wc_kroldok", "Fury (attack speed); swaps weapons; Crushing Slam leap with knockback; two Centurions.", "Fury (velocidade de ataque); troca de armas; salto Crushing Slam com repulsão; dois Centurions.") },
    -- Zul'Farrak (wowcalc: Classic values, not yet confirmed for Forever)
    ["Hydromancer Velratha"] = { M("wc_zf", "Skeletons; Healing Wave.", "Esqueletos; Healing Wave.") },
    ["Gahz'rilla"] = { M("wc_zf", "10 s stun; knockback.", "Stun de 10 s; repulsão.") },
    ["Theka the Martyr"] = { M("wc_zf", "Immune to physical damage while transformed; scarabs.", "Imune a dano físico enquanto transformado; escaravelhos.") },
    ["Antu'sul"] = { M("wc_zf", "Immobilizing totem, healing ward, basilisk adds.", "Totem que imobiliza, ward de cura, adds de basilisco.") },
    ["Witch Doctor Zum'rah"] = { M("wc_zf", "Zombies and skeletons; heals.", "Zumbis e esqueletos; cura.") },
    ["Zerillis"] = { M("wc_zf", "10 s Net.", "Net de 10 s.") },
    ["Sandarr Dunereaver"] = { M("wc_zf", "Pummel 5 s.", "Pummel de 5 s.") },
    ["Nekrum Gutchewer"] = { M("wc_zf", "Plague.", "Praga.") },
    ["Shadowpriest Sezz'ziz"] = { M("wc_zf", "Psychic Scream: 6 s fear; heals.", "Psychic Scream: medo de 6 s; cura.") },
    ["Sergeant Bly"] = { M("wc_zf", "Shield Bash 8 s; his crew attacks all at once.", "Shield Bash de 8 s; a tripulação ataca toda de uma vez.") },
    ["Ruuzlu"] = { M("wc_zf", "Execute and Cleave.", "Execute e Cleave.") },
    ["Chief Ukorz Sandscalp"] = { M("wc_zf", "Enrage: +60% attack speed for 2 min; cleaves.", "Enrage: +60% de velocidade de ataque por 2 min; golpes em área.") },
    -- Maraudon (wowcalc: Classic values, not yet confirmed for Forever)
    ["Noxxion"] = { M("wc_mara", "Uppercut knockback; splits into spawns.", "Uppercut com repulsão; se divide em cria.") },
    ["Razorlash"] = { M("wc_mara", "Cleave.", "Cleave.") },
    ["Lord Vyletongue"] = { M("wc_mara", "Smoke Bomb: 4 s stun; stealthed satyrs.", "Smoke Bomb: stun de 4 s; sátiros furtivos.") },
    ["Meshlok the Harvester"] = { M("wc_mara", "War Stomp: 8 s stun and knockback.", "War Stomp: stun de 8 s e repulsão.") },
    ["Celebras the Cursed"] = { M("wc_mara", "10 s roots; three adds.", "Raízes de 10 s; três adds.") },
    ["Landslide"] = { M("wc_mara", "Shardling adds; 8 s area stun; Knock Away.", "Adds Shardling; stun em área de 8 s; Knock Away.") },
    ["Tinkerer Gizlock"] = { M("wc_mara", "Flash Bomb blinds.", "Flash Bomb cega.") },
    ["Rotgrip"] = { M("wc_mara", "Fatal Bite heals him (15,689 HP).", "Fatal Bite cura ele (15.689 de vida).") },
    ["Princess Theradras"] = { M("wc_mara", "Repulsive Gaze: 8 s fear (23,192 HP). Fight with your back to a wall, away from ledges.", "Repulsive Gaze: medo de 8 s (23.192 de vida). Lute de costas para uma parede, longe de barrancos.") },
    -- Alcaz Prison
    ["Tidemistress Ca'zass"] = { M("wc_alcaz", "Blizzard: 50% slow; two adds that cast Polymorph.", "Blizzard: 50% de lentidão; dois adds que lançam Polymorph.") },
    ["Overseer Wrex"] = { M("wc_alcaz", "Pulling him also pulls the side rooms.", "Puxar ele também puxa as salas laterais.") },
    ["Katerina the Cleaner"] = { M("wc_alcaz", "A bleed that lasts until you're healed above 90%; two Chaplains.", "Um sangramento que dura até você estar curado acima de 90%; dois Chaplains.") },
    ["Blazeroar"] = { M("wc_alcaz", "Dragon form: frontal fire and fear.", "Forma de dragão: fogo frontal e medo.") },
    ["The Questioner"] = { M("wc_alcaz", "Interruptible Drain Life; adds in his room.", "Drain Life interrompível; adds na sala dele.") },
    -- Blackmaw Hold
    ["Withermaw"] = { M("wc_blackmaw", "A Flesh Maggot every 2.5 s. Intimidating Roar: 8 s paralysis and fear (have a fear break ready).", "Um Flesh Maggot a cada 2,5 s. Intimidating Roar: paralisia e medo de 8 s (deixe um quebra-medo pronto).") },
    ["Bonesnout the Unbroken"] = { M("wc_blackmaw", "Takes 25% less damage per stack until the four Ritualists die; 2 s Stomp stun.", "Recebe 25% a menos de dano por acúmulo até os quatro Ritualists morrerem; stun de 2 s do Stomp.") },
    ["Impaan the Imprisoner"] = { M("wc_blackmaw", "Nearly immune while his three imps live.", "Quase imune enquanto seus três imps estiverem vivos.") },
    ["Unbound Spirit"] = { M("wc_blackmaw", "Immune while its three totems stand.", "Imune enquanto seus três totems estiverem de pé.") },
    ["Elder Shaman Bloodmane"] = { M("wc_blackmaw", "Two wolves; Purge 3 s stun; Chain Lightning.", "Dois lobos; stun de 3 s do Purge; Chain Lightning.") },
    ["Blackmaw Behemoth"] = { M("wc_blackmaw", "Bestial Roar; after eating Clawbert, Thunder Roar stuns everyone; Whirlwind.", "Bestial Roar; depois de comer o Clawbert, o Thunder Roar atordoa todos; Whirlwind.") },
    ["Varrox Bleakhoof"] = { M("wc_blackmaw", "Pulls you in, with an explosion debuff.", "Puxa você para perto, com um debuff de explosão.") },
}

-------------------------------------------------------------------------------
-- Troll regen basics, shown on every boss. `short` is the one line shown in
-- the tip strip of the tabs listed in `tabs`; hovering shows `text` in full.
-------------------------------------------------------------------------------
DD.general = {
    { src = "kt_withermaw", tabs = { "buffs" }, short = "Kings, a priest Spirit buff and Mark of the Wild push you near 400 Spirit.", shortPt = "Kings, um buff de Spirit de sacerdote e Mark of the Wild levam você perto de 400 de Spirit.",
        text = "Spirit buffs he was missing on that run: Kings (+10% Spirit), the priest Spirit buff and Mark of the Wild; fully buffed he gets close to 400 Spirit (4:33).", textPt = "Buffs de Spirit que faltavam nessa run: Kings (+10% de Spirit), o buff de Spirit do sacerdote e Mark of the Wild; com todos os buffs ele chega perto de 400 de Spirit (4:33)." },
    { src = "kt_withermaw", tabs = { "gear", "bis", "ah" }, short = "Spirit gear costs hit, crit, Stamina and Strength: plan for it.", shortPt = "Equipamento de Spirit custa acerto, crítico, Stamina e Strength: planeje isso.",
        text = "The Spirit tax: Spirit gear gives up hit, crit, Stamina, attack power and Strength, so plan for it (5:06).", textPt = "O custo do Spirit: equipamento de Spirit abre mão de acerto, crítico, Stamina, poder de ataque e Strength, então planeje isso (5:06)." },
    { src = "kt_guide", tabs = { "pulls" }, short = "Bloodrage stops all Spirit regen for 10 s. HP5 keeps ticking.", shortPt = "O Bloodrage para toda a regen de Spirit por 10 s. O HP5 continua.",
        text = "Bloodrage turns off ALL Spirit regen for 10 s after each cast, before the pull or mid-fight. HP5 keeps ticking.", textPt = "O Bloodrage desliga TODA a regen de Spirit por 10 s depois de cada uso, antes da puxada ou no meio da luta. O HP5 continua funcionando." },
    { src = "kt_guide", tabs = { "gear", "bis", "dungeons" }, short = "Goal: heal 25% of your max HP per minute in combat.", shortPt = "Meta: curar 25% da sua vida máxima por minuto em combate.",
        text = "Aim for in-combat regen of 25% of max HP per minute (at 60 with 5,000 HP that's about 219 Spirit). Every 20 HP5 cuts about 44 Spirit from that.", textPt = "Mire em uma regen em combate de 25% da vida máxima por minuto (no 60 com 5.000 de vida, são cerca de 219 de Spirit). Cada 20 de HP5 tira cerca de 44 de Spirit disso." },
    { src = "kt_guide", tabs = { "gear", "bis", "ah" }, short = "In a fight, 1 HP5 is worth about 2.2 Spirit.", shortPt = "Em luta, 1 de HP5 vale cerca de 2,2 de Spirit.",
        text = "In a fight 1 HP5 is worth about 2.2 Spirit, so HP5 pieces usually beat Spirit pieces; Spirit still wins for resting.", textPt = "Em luta, 1 de HP5 vale cerca de 2,2 de Spirit, então peças de HP5 costumam ganhar das de Spirit; o Spirit ainda vence para descansar." },
    { src = "kt_guide", tabs = { "gear", "bis" }, short = "Hit cap: 6% against bosses two levels above you.", shortPt = "Limite de acerto: 6% contra chefes dois níveis acima de você.",
        text = "Hit: 5% against level 60-61 trash, 6% against level 62 bosses (2H or 1H + shield); a warrior gets all of it from gear.", textPt = "Acerto: 5% contra lixo de nível 60-61, 6% contra chefes de nível 62 (2H ou 1H + escudo); um guerreiro consegue tudo isso só com equipamento." },
    { src = "kt_guide", tabs = { "buffs" }, short = "Best Spirit food: Wicked Smoothie (+20 Spirit, level 45).", shortPt = "Melhor comida de Spirit: Wicked Smoothie (+20 de Spirit, nível 45).",
        text = "Consumables: Wicked Smoothie (level 45, +20 Spirit), Troll's Blood elixirs (2 / 6 / 12 / 20 HP5), Elixir of the Sages or of the Whale and Gizzard Gum (+25 Spirit), Scrolls of Spirit. Max-health elixirs are optional: more HP needs more Spirit.", textPt = "Consumíveis: Wicked Smoothie (nível 45, +20 de Spirit), elixires de Troll's Blood (2 / 6 / 12 / 20 de HP5), Elixir of the Sages ou of the Whale e Gizzard Gum (+25 de Spirit), Scrolls of Spirit. Elixires de vida máxima são opcionais: mais vida exige mais Spirit." },
    { src = "kt_guide", tabs = { "buffs" }, short = "Major Troll's Blood (20 HP5) is about 44 Spirit in a fight.", shortPt = "O Major Troll's Blood (20 de HP5) vale cerca de 44 de Spirit em luta.",
        text = "Troll's Blood elixirs give 2 / 6 / 12 / 20 HP5; the Major one is roughly 44 Spirit of combat regen.", textPt = "Os elixires de Troll's Blood dão 2 / 6 / 12 / 20 de HP5; o Major vale mais ou menos 44 de Spirit de regen em combate." },
    { src = "kt_gear", tabs = { "gear", "ah" }, short = "Video: Spirit gear, consumables and enchants.", shortPt = "Vídeo: equipamento de Spirit, consumíveis e encantamentos.",
        text = "Video guide to Spirit gear, consumables and enchants: random-enchant gear at 13:25, HP5 at 30:00, consumables at 30:52, enchants at 32:45.", textPt = "Vídeo-guia de equipamento de Spirit, consumíveis e encantamentos: equipamento com encantamento aleatório em 13:25, HP5 em 30:00, consumíveis em 30:52, encantamentos em 32:45." },
    { src = "kt_withermaw", tabs = { "gear", "bis" }, short = "Most of a 250-Spirit set can be bought as BoE on the AH.", shortPt = "Quase todo um set de 250 de Spirit dá para comprar BoE na casa de leilões.",
        text = "His 250-Spirit set at 60 was mostly BoE from the auction house (Imbued Plate Armor, Bloodstone Hammer, Girdle of Uther and more) (14:20-15:29).", textPt = "O set de 250 de Spirit dele no 60 era quase todo BoE da casa de leilões (Imbued Plate Armor, Bloodstone Hammer, Girdle of Uther e mais) (14:20-15:29)." },
    { src = "kt_questioner", tabs = { "gear", "bis", "ah" }, short = "Lifeblood Amulet (18 HP5) beats any Spirit amulet.", shortPt = "Lifeblood Amulet (18 de HP5) ganha de qualquer amuleto de Spirit.",
        text = "Lifeblood Amulet (14 Stamina, 18 HP5) is better than any Spirit amulet you will get (1:58).", textPt = "O Lifeblood Amulet (14 Stamina, 18 HP5) é melhor que qualquer amuleto de Spirit que você vá conseguir (1:58)." },
    { src = "kt_questioner", tabs = { "pulls" }, short = "Regen healed is an estimate: the game hides real combat data.", shortPt = "A regen curada é uma estimativa: o jogo esconde os dados reais de combate.",
        text = "The add-on can't read combat data: regen healed is a prediction from your Spirit, HP5 and max health (4:57).", textPt = "O addon não consegue ler os dados de combate: a regen curada é uma previsão a partir do seu Spirit, HP5 e vida máxima (4:57)." },
    { src = "kt_princess", tabs = { "pulls" }, short = "Keep Demoralizing Shout up on big pulls.", shortPt = "Mantenha o Demoralizing Shout ativo em puxadas grandes.",
        text = "On multi-mob pulls, letting Demoralizing Shout fall off makes the damage you take noticeably bigger (4:34-4:42).", textPt = "Em puxadas de vários mobs, deixar o Demoralizing Shout cair faz o dano que você recebe ficar bem maior (4:34-4:42)." },
    { src = "kt_princess", tabs = { "pulls" }, short = "Kill mobs one at a time: regen catches up fast as damage drops.", shortPt = "Mate os mobs um de cada vez: a regen alcança rápido conforme o dano cai.",
        text = "On a 3-mob pull, each kill lowers the damage until regen outheals it; with one left you heal to full quickly (1:24-2:19).", textPt = "Em uma puxada de 3 mobs, cada morte reduz o dano até a regen curar mais do que você recebe; com um só restante você cura até a vida cheia rápido (1:24-2:19)." },
    { src = "kt_princess", tabs = { "gear", "ah" }, short = "Mug'thol's Helm: BoE, 17 Stamina, 17 Spirit.", shortPt = "Mug'thol's Helm: BoE, 17 Stamina, 17 Spirit.",
        text = "Mug'thol's Helm is a BoE on the auction house with 10 Strength, 17 Stamina and 17 Spirit (12:27).", textPt = "O Mug'thol's Helm é um BoE da casa de leilões com 10 Strength, 17 Stamina e 17 Spirit (12:27)." },
    { src = "kami_hp5", tabs = { "pulls" }, short = "Pulling more than 4 mobs adds nothing: Thunder Clap hits 4.", shortPt = "Puxar mais de 4 mobs não adiciona nada: o Thunder Clap acerta 4.",
        text = "A level 25 troll warrior with 183 HP5 pulled 6-8 mobs of his level. Pulling more than 4 adds nothing (Thunder Clap hits 4); three elites at once call for consumables.", textPt = "Um guerreiro troll nível 25 com 183 de HP5 puxava 6-8 mobs do nível dele. Puxar mais de 4 não adiciona nada (o Thunder Clap acerta 4); três elites de uma vez pedem consumíveis." },
}

TRM.loadedFiles = TRM.loadedFiles or {}
TRM.loadedFiles["Data/Dungeons.lua"] = true
