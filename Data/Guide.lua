-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
-- Reference data from KallTorak's "Regen Troll Warrior - A Guide To Spirit Stacking"
-- (mobalytics.gg, WoW Forever). Levels are required levels unless noted.
local _, TRM = ...
TRM.memMarks = TRM.memMarks or {}     -- (2.5.7) Lua memory while the files load (TRM:MemReport)
TRM.memMarks[#TRM.memMarks + 1] = { "start", collectgarbage("count") }

TRM.Guide = {}

-------------------------------------------------------------------------------
-- Regen math. Warrior numbers measured from combat logs by the WoWSims
-- Forever team (github.com/wowsims/forever PR #655):
--   tick every 2.02 sec
--   warrior tick = 0.9476 * Spirit           for the first 50 Spirit
--                = 9.48 + 0.758 * Spirit     past 50
--   troll tick   = base * 1.2                (Regeneration racial)
--   combat tick  = troll * 0.2               (20% continues in combat; trolls only)
--   HP5          = HP5 / 5 per second, in and out of combat
--   Bloodrage stops the Spirit part for 10 sec (HP5 keeps going)
-------------------------------------------------------------------------------
TRM.Guide.Formula = {
    firstSpirit = 50,
    firstCoef = 0.9476,       -- per Spirit, up to 50
    spiritCoef = 0.758,       -- per Spirit past 50
    flatPerTick = 9.48,       -- so tick = 9.48 + 0.758 * Spirit once past 50
    trollBonus = 1.2,
    combatFraction = 0.2,
    tickSeconds = 2.02,
    bloodrageSeconds = 10,
    nakedSpirit60 = 46,
    targetPctPerMin = 0.25,   -- guide goal: regen 25% of max HP per minute in combat
}

-- Health per regen tick from Spirit, before the Troll bonus.
function TRM.SpiritTick(spirit)
    local F = TRM.Guide.Formula
    spirit = spirit or 0
    if spirit <= F.firstSpirit then
        return spirit * F.firstCoef
    end
    return F.flatPerTick + F.spiritCoef * spirit
end

-- Random-suffix gear: "of the Whale" (Sta/Spi) and "of the Boar" (Str/Spi).
-- Spirit roll by level band: { minLevel, maxLevel, big, medium, small }
-- big = chest/legs/head/2H, medium = shoulder/hands/waist/feet, small = wrist/back/ring/neck
TRM.Guide.SuffixRolls = {
    { 5, 7, "1", "1", "-" },
    { 8, 10, "1-2", "1-2", "1" },
    { 11, 13, "2-3", "2-3", "1-2" },
    { 14, 16, "3-4", "2-3", "2" },
    { 17, 19, "4-5", "3-4", "2-3" },
    { 20, 22, "5-6", "4-5", "3-4" },
    { 23, 25, "6-7", "5-6", "3-4" },
    { 26, 28, "7-8", "5-6", "4-5" },
    { 29, 31, "8-9", "6-7", "4-5" },
    { 32, 34, "9-10", "7-8", "5-6" },
    { 35, 37, "10-11", "8-9", "6" },
    { 38, 40, "11-12", "8-9", "6-7" },
    { 41, 43, "12-13", "9-10", "7-8" },
    { 44, 46, "13-14", "10-11", "7-8" },
    { 47, 52, "14-16", "11-12", "8-9" },
    { 53, 55, "16-17", "12-13", "9-10" },
    { 56, 58, "17-18", "13-14", "9-10" },
    { 59, 60, "18-19", "13-14", "10-11" },
}
TRM.Guide.SuffixSize = {
    Head = 3, Chest = 3, Legs = 3, TwoHand = 3,
    Shoulder = 4, Hands = 4, Waist = 4, Feet = 4, OneHand = 4, SecondaryHand = 4, Shield = 4,
    Wrist = 5, Back = 5, Finger0 = 5, Finger1 = 5, Neck = 5,
}

-- Spirit enchants by slot: { name, spirit, enchantingSkill }
TRM.Guide.Enchants = {
    Wrist = {
        { "Minor Spirit", 3, 60 }, { "Lesser Spirit", 4, 120 }, { "Spirit", 5, 165 },
        { "Greater Spirit", 7, 220 }, { "Superior Spirit", 9, 270 },
    },
    SecondaryHand = {
        { "Mighty Spirit (any melee weapon)", 22, 300 },
    },
    Shield = {
        { "Shield - Lesser Spirit", 3, 130 }, { "Shield - Spirit", 5, 180 },
        { "Shield - Greater Spirit", 7, 230 }, { "Shield - Superior Spirit", 9, 280 },
    },
    OneHand = {
        { "Mighty Spirit (any melee)", 22, 300 },
    },
    TwoHand = {
        { "2H - Lesser Spirit", 5, 110 }, { "2H - Major Spirit", 9, 300 },
        { "Mighty Spirit (any melee)", 22, 300 },
    },
    Chest = {
        { "Minor Stats (+2 all)", 2, 150 }, { "Lesser Stats (+2 all)", 2, 200 },
        { "Stats (+3 all)", 3, 245 }, { "Greater Stats (+4 all)", 4, 300 },
    },
    Feet = {
        { "Lesser Spirit", 4, 190 }, { "Spirit", 5, 275 },
    },
    Head = { { "Lesser Arcanum of Voracity (Dire Maul, may not exist)", 8, 0 } },
    Legs = { { "Lesser Arcanum of Voracity (Dire Maul, may not exist)", 8, 0 } },
}

-------------------------------------------------------------------------------
-- Buff / consumable categories shown in the Buffs panel and the HUD strip.
-- match: spell IDs and/or exact aura names. text: Lua pattern found in the
-- aura's tooltip (checked after ids/names). options: what to use when missing,
-- { name, level, effect }.
-------------------------------------------------------------------------------
TRM.Guide.BuffCategories = {
    -- camp = lower-case object names that appear as lines in the "Camp
    -- Benefits" buff; campText = Lua patterns for the same lines. Each camp
    -- buff is exclusive with the class buff in the same slot. Only the camp
    -- objects that raise Spirit are tracked (Fish Bowl, Enchanted Lute,
    -- Faction Banner and their upgrades).
    {
        key = "priest", label = "Divine Spirit / Faction Banner",
        icon = "Interface\\Icons\\Spell_Holy_DivineSpirit",
        ids = { [14752] = 1, [14818] = 1, [14819] = 1, [27841] = 1, [27681] = 1 },
        names = { ["Divine Spirit"] = true, ["Prayer of Spirit"] = true },
        camp = { "faction banner", "spinning wheel", "loom" },
        campText = { "spirit increased", "increases spirit", "increased spirit" },
        options = {
            { "Camp: Faction Banner (Tailoring)", 1, "+Spirit while camping" },
            { "Ask a Discipline Priest", 30, "+Spirit (up to +40)" },
        },
    },
    {
        key = "druid", label = "Mark of the Wild / Enchanted Lute",
        icon = "Interface\\Icons\\Spell_Nature_Regeneration",
        ids = { [1126] = 1, [5232] = 1, [6756] = 1, [5234] = 1, [8907] = 1, [9884] = 1, [9885] = 1,
                [21849] = 1, [21850] = 1 },
        names = { ["Mark of the Wild"] = true, ["Gift of the Wild"] = true },
        camp = { "enchanted lute", "arcane salvager", "arcane forge" },
        options = {
            { "Camp: Enchanted Lute (Enchanting)", 1, "+armor, all stats, resistances" },
            { "Ask a Druid", 1, "+all stats incl. Spirit" },
        },
    },
    {
        key = "kings", label = "Kings / Fish Bowl",
        icon = "Interface\\Icons\\Spell_Magic_MageArmor",
        ids = { [20217] = 1, [25898] = 1 },
        names = { ["Blessing of Kings"] = true, ["Greater Blessing of Kings"] = true },
        camp = { "fish bowl", "fishing rack", "fishing hut" },
        campText = { "all stats increased by %d+%%" },
        text = "stats increased by %d+%%",
        options = {
            { "Camp: Fish Bowl (Fishing)", 1, "+8% all stats, Spirit included" },
            { "Ask a Paladin", 20, "+10% all stats, Spirit included" },
        },
    },
    {
        key = "food", label = "Spirit Food",
        icon = "Interface\\Icons\\INV_Misc_Food_15",
        foodText = "[Ss]pirit",
        names = { ["Blessed Sunfruit Juice"] = true },
        options = {
            { "Cactus Apple Surprise", 1, "+2 Sta & Spi" },
            { "Slimy Smoothie", 5, "+3 Spi" },
            { "Mrrggl Smrrthle", 15, "+5 Spi" },
            { "Calcified Smoothie", 25, "+10 Spi" },
            { "Spicy Smoothie", 35, "+15 Spi" },
            { "Clamlette Surprise", 40, "+12 Sta & Spi" },
            { "Blessed Sunfruit Juice", 45, "+10 Spi (Argent Dawn Revered)" },
            { "Wicked Smoothie", 45, "+20 Spi, +5% kill XP (best)" },
        },
    },
    {
        -- Elixirs and scrolls of Spirit overwrite each other in Forever.
        key = "elixir", label = "Spirit Elixir / Scroll",
        icon = "Interface\\Icons\\INV_Potion_06",
        ids = { [17535] = 1, [10692] = 1, [8112] = 1, [8113] = 1, [8114] = 1, [12177] = 1 },
        names = {
            ["Elixir of the Sages"] = true, ["Elixir of Sages"] = true, ["Elixir of the Whale"] = true,
            ["Elixir of Greater Spirit"] = true, ["Elixir of Spirit"] = true, ["Elixir of Lesser Spirit"] = true,
            ["Elixir of Minor Spirit"] = true, ["Greater Spirit"] = true, ["Lesser Spirit"] = true,
            ["Minor Spirit"] = true, ["Spiritual Domination"] = true, ["Gizzard Gum"] = true,
            ["Kreeg's Stout Beatdown"] = true, ["Spirit"] = true,
        },
        -- ordered weakest to strongest so the suggestion is the best you can use
        options = {
            { "Scroll of Spirit", 1, "+3 Spi" },
            { "Elixir of Minor Spirit", 5, "+3 Spi, 30m" },
            { "Elixir of Lesser Spirit", 25, "+6 Spi, 30m" },
            { "Scroll of Spirit II", 15, "+7 Spi" },
            { "Scroll of Spirit III", 30, "+11 Spi" },
            { "Scroll of Spirit IV", 45, "+15 Spi" },
            { "Elixir of the Sages", 38, "+18 Spi & Int, 1h" },
            { "Elixir of Greater Spirit", 55, "+18 Spi, 30m" },
            { "Gizzard Gum", 45, "+25 Spi, 1h" },
            { "Elixir of the Whale", 55, "+25 Spi & 2% crit, 30m" },
            { "Kreeg's Stout Beatdown", 55, "+25 Spi, -5 Int, 15m (Dire Maul)" },
        },
    },
    {
        key = "trollsblood", label = "Troll's Blood (HP5)",
        icon = "Interface\\Icons\\INV_Potion_12",
        ids = { [3219] = 1, [3222] = 1, [3223] = 1, [24361] = 1 },
        text = "[Hh]ealth every 5",
        options = {
            { "Minor Troll's Blood Elixir", 6, "+2 HP5, 1h" },
            { "Lesser Troll's Blood Elixir", 15, "+6 HP5, 1h" },
            { "Troll's Blood Elixir", 26, "+12 HP5, 1h" },
            { "Major Troll's Blood Elixir", 53, "+20 HP5, 1h" },
        },
    },
    {
        key = "fortitude", label = "Max Health Elixir", optional = true,
        icon = "Interface\\Icons\\INV_Potion_44",
        names = {
            ["Elixir of Minor Fortitude"] = true, ["Elixir of Lesser Fortitude"] = true,
            ["Elixir of Fortitude"] = true, ["Elixir of Greater Fortitude"] = true,
            ["Flask of the Titans"] = true, ["Elixir of the Phalanx"] = true,
            ["Health II"] = true, ["Greater Health"] = true,
        },
        note = "Optional: more max HP means you need more Spirit to hit the same % regen.",
        options = {
            { "Elixir of Minor Fortitude", 2, "+27 HP" },
            { "Elixir of Lesser Fortitude", 25, "+120 HP" },
            { "Elixir of Fortitude", 45, "+200 HP" },
            { "Flask of the Titans", 50, "+1200 HP, 2h" },
            { "Elixir of Greater Fortitude", 55, "+400 HP" },
            { "Elixir of the Phalanx", 55, "+400 HP & 500 armor" },
        },
    },
    {
        key = "world", label = "World Buffs", optional = true,
        icon = "Interface\\Icons\\Spell_Holy_MindVision",
        ids = { [15366] = 1, [24425] = 1 },
        names = { ["Songflower Serenade"] = true, ["Spirit of Zandalar"] = true },
        options = {
            { "Songflower Serenade (Felwood)", 1, "+15 all stats" },
            { "Spirit of Zandalar", 1, "+15% all stats" },
        },
    },
    {
        key = "other", label = "Other Spirit Buffs", optional = true, catchAll = true,
        icon = "Interface\\Icons\\Spell_Holy_PrayerOfSpirit",
        text = "[Ss]pirit",
        note = "Any other aura whose tooltip mentions Spirit.",
    },
}
