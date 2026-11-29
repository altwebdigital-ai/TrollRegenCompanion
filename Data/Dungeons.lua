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

-------------------------------------------------------------------------------
-- Tips by boss. kind: route | consumes | gear | tip
-------------------------------------------------------------------------------
DD.tips = {
    -- From the video's auto captions, watched 27 Nov 2026; times are video times.
    ["Withermaw"] = {
        { kind = "tip", src = "kt_withermaw", text = "Soloed at level 58-59 with about 250-270 Spirit, three kills on stream. " ..
            "The key is a ledge: from it he could control Withermaw, regen passively while the boss couldn't reach him, and bandage in the downtime (3:13)." },
        { kind = "tip", src = "kt_withermaw", text = "This kind of stalling and juggling is where a Troll beats an Undead: the Troll heals passively while out of reach (2:05, 3:52)." },
        { kind = "route", src = "kt_withermaw", text = "On the way in: don't go near the rock by the fisherman (it pulls), and Hamstring the patrolling fish if they come. " ..
            "Interrupt the plague casters' Summon Swarm with Concussion Blow; Shield Bash doesn't work on them (6:34-8:12)." },
        { kind = "route", src = "kt_withermaw", text = "The rat packs are the hardest trash: their disease hits every 5 s. He opens with Demoralizing Shout and Shield Wall " ..
            "(Improved Shield Wall, Protection), kills rats fast, uses Victory Rush on cooldown, Retaliation, Healthstone and a potion (9:39-11:13)." },
        { kind = "consumes", src = "kt_withermaw", text = "The owlbeast pack's Moonfire takes about a third of his health: he uses a Greater Arcane Protection Potion " ..
            "and Recklessness, and calls it harder than the boss (12:32-14:14, 15:33)." },
        { kind = "gear", src = "kt_withermaw", text = "His set is mostly BoE from the auction house: Imbued Plate Armor, Bloodstone Hammer, Garrett Family Crest, " ..
            "Girdle of Uther, Lightforge Gauntlets; plus Fury Visor (warrior quest) and Lifeblood Amulet (14:20-15:29, names from auto captions)." },
        { kind = "tip", src = "kt_withermaw_vod", text = "Full stream of the Withermaw solo for the shield (no written notes)." },
    },
    ["The Questioner"] = {
        { kind = "tip", src = "kt_questioner", text = "Soloed by a level 59 deep Protection troll with 270 Spirit buffed, about 34.6 HP/s in combat, " ..
            "farming the Girdle of Extracted Answers (0:12-1:24)." },
        { kind = "tip", src = "kt_questioner", text = "He's immune to stuns. Interrupt his Drain Life, keep Demoralizing Shout up (a big hit landed when it fell off), " ..
            "use Disarm, and keep Recklessness and Retaliation for later (8:27-10:31)." },
        { kind = "consumes", src = "kt_questioner", text = "Save the Lifestone heal for very low health: it heals more the lower you are (10:40)." },
        { kind = "consumes", src = "kt_questioner", text = "His buffs for it: Spirit food, the campfire stats buff, Elixir of the Whale, a Troll's Blood elixir and Elixir of Fortitude (3:18-3:28)." },
        { kind = "gear", src = "kt_questioner", text = "Lifeblood Amulet (14 Sta, 18 HP5) beats any Spirit amulet. Lifestone (15 HP5 + heal), Ankh of Life (12 Spirit + heal), " ..
            "Garrett Family Crest (17 Spirit), Girdle of Uther and Lightforge gauntlets; cheap greens from the AH fill the rest (1:37-3:18)." },
    },
    ["Princess Theradras"] = {
        { kind = "tip", src = "kt_princess", text = "Soloed at level 55, 4 levels above her, with deep Protection and 200+ Spirit; " ..
            "at 60 she should be easy (4:49, 11:56)." },
        { kind = "tip", src = "kt_princess", text = "She fears: keep Berserker Rage for it. Bleeds don't work on her, so skip Rend. " ..
            "Her Thrash is the dangerous part. Keep Sunder Armor up (14:29-16:59)." },
        { kind = "tip", src = "kt_princess", text = "Worst case, run: the in-combat regen heals you while you kite her (16:26)." },
        { kind = "consumes", src = "kt_princess", text = "Pop every cooldown at the pull, drink health potions, and bandage in the breaks: " ..
            "the bandage is only a 60 s cooldown. Keep the Lifestone heal for under 20% health (13:35-16:12)." },
        { kind = "route", src = "kt_princess", text = "On the way: you'll have to kill a four-lizard pack, the behemoth can be avoided, " ..
            "and some level 49 groups can be tanked aside so the patrol doesn't join (6:19-7:10)." },
        { kind = "gear", src = "kt_princess", text = "Mostly cheap gear from quests and the AH: Mug'thol's Helm (BoE, 10 Str, 17 Sta, 17 Spirit), " ..
            "Girdle of Uther, Lightforge Gauntlets, Lifestone and Ankh of Life (both with on-use heals) (3:35-4:23, 8:54-9:12)." },
        { kind = "gear", src = "kt_princess", text = "Her drop worth farming: the Blackstone Ring (hit, attack power, Stamina) (5:05)." },
        { kind = "gear", src = "fr_princess", text = "Before swapping gear for a target, test the swap on safe pulls: compare health and downtime " ..
            "with the same weapon and consumables, and keep enough damage and defense." },
        { kind = "tip", src = "fr_princess", text = "A solo example, not a guaranteed kill. Regeneration keeps 20% of normal health regen " ..
            "running in combat, not 20% of max health." },
    },
}

-- Notes for a whole dungeon (solo runs on video), shown on each of its bosses.
DD.dungeonTips = {
    zf = { { src = "kt_zf", text = "Stream of a Spirit-stacking Troll soloing Zul'Farrak (no written notes)." } },
    dalaran = { { src = "kt_dalaran", text = "Stream of a solo City of Dalaran run (no written notes)." } },
    rol = { { src = "kt_farm", text = "Stream of a Protection warrior solo-farming Ruins of Lordaeron (no written notes)." } },
    wetlands = { { src = "kt_farm", text = "Stream of a Protection warrior solo-farming the Wetlands excavation site (no written notes)." } },
    alcaz = { { src = "kt_alcaz", text = "Pushed in-combat regen past 2,000 HP per minute and tested it by soloing Alcaz Prison, boss by boss." } },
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
local function M(src, text) return { src = src, text = text } end
DD.mechanics = {
    -- Hall of Thanes
    ["Faldrim Anvilmar"] = { M("wc_thanes", "Curse: -20% attack and cast speed. Interruptible shadow blasts.") },
    ["Magmatus"] = { M("wc_thanes", "Fire damage over time and a fire pulse. Kill the Dark Iron Summoner first.") },
    ["Plunder"] = { M("wc_thanes", "Knock Away can throw you into another pack: pull him alone with a wall behind you.") },
    ["Durgen Dirgehammer"] = { M("wc_thanes", "Fears and makes the tank bleed. Two Lesser Stone Golems. A fear break is recommended.") },
    -- Ruins of Lordaeron
    ["Witherfang"] = { M("wc_rol", "Leech Poison; adds.") },
    ["The Baron"] = { M("wc_rol", "Hits very hard and can knock the tank out; skeleton packs.") },
    ["The Abandoned"] = { M("wc_rol", "Frost Nova root. Life Drain heals him: interrupt or stun it.") },
    ["Bjork"] = { M("wc_rol", "3 s magic immunity; ghoul packs nearby.") },
    ["Rath'mael"] = { M("wc_rol", "Flamestrike: fire on the ground.") },
    ["Viktor the Vile"] = { M("wc_rol", "Optional boss: waves of undead.") },
    -- Excavation Site: Wetlands
    ["Saltspine"] = { M("wc_wetlands", "Fatal Bite steals 40 life. Dust Storm: -25% hit chance.") },
    ["Shadetooth"] = { M("wc_wetlands", "5 s fear roar; enrages near death; two Thicket Hunters.") },
    ["Highland Horror"] = { M("wc_wetlands", "Slime adds.") },
    ["Relic Guardian"] = { M("wc_wetlands", "Frontal smash, knocks the tank back, stuns nearby, slowing thunderclap.") },
    -- City of Dalaran
    ["Atrexis the Grave Knight"] = { M("wc_dalaran", "Skeleton adds; Unholy Frenzy.") },
    ["Lyn"] = { M("wc_dalaran", "Optional. Undead adds; Shadow Bolt Volley (interrupt it); Curse of Thorns.") },
    ["Arcane Anomaly"] = { M("wc_dalaran", "Focal Blast: a frontal beam.") },
    ["Arcanic Enigma"] = { M("wc_dalaran", "Polymorph up to 8 s; waves of Manalings.") },
    ["Unstable Sentinel"] = { M("wc_dalaran", "Arcane pulses.") },
    ["Mana Devourer"] = { M("wc_dalaran", "Drains.") },
    ["Fel Ancient"] = { M("wc_dalaran", "Poison on the ground; 6 s root.") },
    ["Shade of the Archmage"] = { M("wc_dalaran", "Mass Polymorph 8 s; Evocation.") },
    -- The Drowned City
    ["Zul'Alai"] = { M("wc_drowned", "Stun slam. At 30% health he gains attack speed and heals himself.") },
    ["Var'Taka"] = { M("wc_drowned", "Harpoon pull and cleave. Two healer priestesses: kill them first.") },
    ["Primeval Elemental"] = { M("wc_drowned", "Optional. Interruptible Waterbolt.") },
    ["Captain Dreadrise"] = { M("wc_drowned", "Water-bubble stun; interruptible volley. Kill the crew first.") },
    ["Deathless Marrow"] = { M("wc_drowned", "Waves of adds (the Guardians' Shield Slam stuns). Each dead add makes him take 20% more damage.") },
    ["Min'loth the Serpent"] = { M("wc_drowned", "Comes back at full health once at 0 HP; poison volley and Fear (Tremor Totem counters it).") },
    -- Krol'dok Stronghold
    ["Slavecrusher Grox"] = { M("wc_kroldok", "Calls prisoners; attack-speed buff; knockdown.") },
    ["Twilight Commander Zarmok"] = { M("wc_kroldok", "8-yard bleeding whirl; charge; enrages late.") },
    ["War Handler Ashka"] = { M("wc_kroldok", "Two wolves (bring stuns).") },
    ["Nar'gurk"] = { M("wc_kroldok", "Shadow Bolt Volley; mind control up to 20 s; adds.") },
    ["Bossman Toof"] = { M("wc_kroldok", "Mortal Strike, Thunder Clap, Demoralizing Shout; two shamans; brutes in pairs.") },
    ["Overlord Mugg"] = { M("wc_kroldok", "Fury (attack speed); swaps weapons; Crushing Slam leap with knockback; two Centurions.") },
    -- Zul'Farrak (wowcalc: Classic values, not yet confirmed for Forever)
    ["Hydromancer Velratha"] = { M("wc_zf", "Skeletons; Healing Wave.") },
    ["Gahz'rilla"] = { M("wc_zf", "10 s stun; knockback.") },
    ["Theka the Martyr"] = { M("wc_zf", "Immune to physical damage while transformed; scarabs.") },
    ["Antu'sul"] = { M("wc_zf", "Immobilizing totem, healing ward, basilisk adds.") },
    ["Witch Doctor Zum'rah"] = { M("wc_zf", "Zombies and skeletons; heals.") },
    ["Zerillis"] = { M("wc_zf", "10 s Net.") },
    ["Sandarr Dunereaver"] = { M("wc_zf", "Pummel 5 s.") },
    ["Nekrum Gutchewer"] = { M("wc_zf", "Plague.") },
    ["Shadowpriest Sezz'ziz"] = { M("wc_zf", "Psychic Scream: 6 s fear; heals.") },
    ["Sergeant Bly"] = { M("wc_zf", "Shield Bash 8 s; his crew attacks all at once.") },
    ["Ruuzlu"] = { M("wc_zf", "Execute and Cleave.") },
    ["Chief Ukorz Sandscalp"] = { M("wc_zf", "Enrage: +60% attack speed for 2 min; cleaves.") },
    -- Maraudon (wowcalc: Classic values, not yet confirmed for Forever)
    ["Noxxion"] = { M("wc_mara", "Uppercut knockback; splits into spawns.") },
    ["Razorlash"] = { M("wc_mara", "Cleave.") },
    ["Lord Vyletongue"] = { M("wc_mara", "Smoke Bomb: 4 s stun; stealthed satyrs.") },
    ["Meshlok the Harvester"] = { M("wc_mara", "War Stomp: 8 s stun and knockback.") },
    ["Celebras the Cursed"] = { M("wc_mara", "10 s roots; three adds.") },
    ["Landslide"] = { M("wc_mara", "Shardling adds; 8 s area stun; Knock Away.") },
    ["Tinkerer Gizlock"] = { M("wc_mara", "Flash Bomb blinds.") },
    ["Rotgrip"] = { M("wc_mara", "Fatal Bite heals him (15,689 HP).") },
    ["Princess Theradras"] = { M("wc_mara", "Repulsive Gaze: 8 s fear (23,192 HP). Fight with your back to a wall, away from ledges.") },
    -- Alcaz Prison
    ["Tidemistress Ca'zass"] = { M("wc_alcaz", "Blizzard: 50% slow; two adds that cast Polymorph.") },
    ["Overseer Wrex"] = { M("wc_alcaz", "Pulling him also pulls the side rooms.") },
    ["Katerina the Cleaner"] = { M("wc_alcaz", "A bleed that lasts until you're healed above 90%; two Chaplains.") },
    ["Blazeroar"] = { M("wc_alcaz", "Dragon form: frontal fire and fear.") },
    ["The Questioner"] = { M("wc_alcaz", "Interruptible Drain Life; adds in his room.") },
    -- Blackmaw Hold
    ["Withermaw"] = { M("wc_blackmaw", "A Flesh Maggot every 2.5 s. Intimidating Roar: 8 s paralysis and fear (have a fear break ready).") },
    ["Bonesnout the Unbroken"] = { M("wc_blackmaw", "Takes 25% less damage per stack until the four Ritualists die; 2 s Stomp stun.") },
    ["Impaan the Imprisoner"] = { M("wc_blackmaw", "Nearly immune while his three imps live.") },
    ["Unbound Spirit"] = { M("wc_blackmaw", "Immune while its three totems stand.") },
    ["Elder Shaman Bloodmane"] = { M("wc_blackmaw", "Two wolves; Purge 3 s stun; Chain Lightning.") },
    ["Blackmaw Behemoth"] = { M("wc_blackmaw", "Bestial Roar; after eating Clawbert, Thunder Roar stuns everyone; Whirlwind.") },
    ["Varrox Bleakhoof"] = { M("wc_blackmaw", "Pulls you in, with an explosion debuff.") },
}

-------------------------------------------------------------------------------
-- Troll regen basics, shown on every boss. `short` is the one line shown in
-- the tip strip of the tabs listed in `tabs`; hovering shows `text` in full.
-------------------------------------------------------------------------------
DD.general = {
    { src = "kt_withermaw", tabs = { "buffs" }, short = "Kings, a priest Spirit buff and Mark of the Wild push you near 400 Spirit.",
        text = "Spirit buffs he was missing on that run: Kings (+10% Spirit), the priest Spirit buff and Mark of the Wild; fully buffed he gets close to 400 Spirit (4:33)." },
    { src = "kt_withermaw", tabs = { "gear", "bis", "ah" }, short = "Spirit gear costs hit, crit, Stamina and Strength: plan for it.",
        text = "The Spirit tax: Spirit gear gives up hit, crit, Stamina, attack power and Strength, so plan for it (5:06)." },
    { src = "kt_guide", tabs = { "pulls" }, short = "Bloodrage stops all Spirit regen for 10 s. HP5 keeps ticking.",
        text = "Bloodrage turns off ALL Spirit regen for 10 s after each cast, before the pull or mid-fight. HP5 keeps ticking." },
    { src = "kt_guide", tabs = { "gear", "bis", "dungeons" }, short = "Goal: heal 25% of your max HP per minute in combat.",
        text = "Aim for in-combat regen of 25% of max HP per minute (at 60 with 5,000 HP that's about 219 Spirit). Every 20 HP5 cuts about 44 Spirit from that." },
    { src = "kt_guide", tabs = { "gear", "bis", "ah" }, short = "In a fight, 1 HP5 is worth about 2.2 Spirit.",
        text = "In a fight 1 HP5 is worth about 2.2 Spirit, so HP5 pieces usually beat Spirit pieces; Spirit still wins for resting." },
    { src = "kt_guide", tabs = { "gear", "bis" }, short = "Hit cap: 6% against bosses two levels above you.",
        text = "Hit: 5% against level 60-61 trash, 6% against level 62 bosses (2H or 1H + shield); a warrior gets all of it from gear." },
    { src = "kt_guide", tabs = { "buffs" }, short = "Best Spirit food: Wicked Smoothie (+20 Spirit, level 45).",
        text = "Consumables: Wicked Smoothie (level 45, +20 Spirit), Troll's Blood elixirs (2 / 6 / 12 / 20 HP5), Elixir of the Sages or of the Whale and Gizzard Gum (+25 Spirit), Scrolls of Spirit. Max-health elixirs are optional: more HP needs more Spirit." },
    { src = "kt_guide", tabs = { "buffs" }, short = "Major Troll's Blood (20 HP5) is about 44 Spirit in a fight.",
        text = "Troll's Blood elixirs give 2 / 6 / 12 / 20 HP5; the Major one is roughly 44 Spirit of combat regen." },
    { src = "kt_gear", tabs = { "gear", "ah" }, short = "Video: Spirit gear, consumables and enchants.",
        text = "Video guide to Spirit gear, consumables and enchants: random-enchant gear at 13:25, HP5 at 30:00, consumables at 30:52, enchants at 32:45." },
    { src = "kt_withermaw", tabs = { "gear", "bis" }, short = "Most of a 250-Spirit set can be bought as BoE on the AH.",
        text = "His 250-Spirit set at 60 was mostly BoE from the auction house (Imbued Plate Armor, Bloodstone Hammer, Girdle of Uther and more) (14:20-15:29)." },
    { src = "kt_questioner", tabs = { "gear", "bis", "ah" }, short = "Lifeblood Amulet (18 HP5) beats any Spirit amulet.",
        text = "Lifeblood Amulet (14 Stamina, 18 HP5) is better than any Spirit amulet you will get (1:58)." },
    { src = "kt_questioner", tabs = { "pulls" }, short = "Regen healed is an estimate: the game hides real combat data.",
        text = "The add-on can't read combat data: regen healed is a prediction from your Spirit, HP5 and max health (4:57)." },
    { src = "kt_princess", tabs = { "pulls" }, short = "Keep Demoralizing Shout up on big pulls.",
        text = "On multi-mob pulls, letting Demoralizing Shout fall off makes the damage you take noticeably bigger (4:34-4:42)." },
    { src = "kt_princess", tabs = { "pulls" }, short = "Kill mobs one at a time: regen catches up fast as damage drops.",
        text = "On a 3-mob pull, each kill lowers the damage until regen outheals it; with one left you heal to full quickly (1:24-2:19)." },
    { src = "kt_princess", tabs = { "gear", "ah" }, short = "Mug'thol's Helm: BoE, 17 Stamina, 17 Spirit.",
        text = "Mug'thol's Helm is a BoE on the auction house with 10 Strength, 17 Stamina and 17 Spirit (12:27)." },
    { src = "kami_hp5", tabs = { "pulls" }, short = "Pulling more than 4 mobs adds nothing: Thunder Clap hits 4.",
        text = "A level 25 troll warrior with 183 HP5 pulled 6-8 mobs of his level. Pulling more than 4 adds nothing (Thunder Clap hits 4); three elites at once call for consumables." },
}

TRM.loadedFiles = TRM.loadedFiles or {}
TRM.loadedFiles["Data/Dungeons.lua"] = true
