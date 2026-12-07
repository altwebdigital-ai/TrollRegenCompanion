-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local TRM = select(2, ...)

-- The add-on's whole look hangs off one shared table. It is handed to TRM
-- before any colour is defined, because the UI files pick it up as they load.
-- Two stock client textures ride along from the start: FLAT, the plain white
-- square tinted for every solid fill, hairline and highlight, and BAR, the
-- client's usual status-bar fill (only older callers ever asked for it).
local Skin = {
    BAR = "Interface\\TargetingFrame\\UI-StatusBar",
    FLAT = "Interface\\Buttons\\WHITE8X8",
}
TRM.Skin = Skin

-- The colour tables below are filled in place by Skin.ApplyTheme.

Skin.IRON = { 0.055, 0.056, 0.060 }      -- window body
Skin.IRON_2 = { 0.085, 0.086, 0.092 }    -- raised surface (rows, insets)
Skin.IRON_3 = { 0.125, 0.126, 0.134 }    -- hover / pressed surface
Skin.LINE = { 0.20, 0.20, 0.21 }         -- hairlines between iron parts
Skin.BEIGE = { 0.86, 0.79, 0.63 }        -- parchment: the accent
Skin.BEIGE_DEEP = { 0.78, 0.71, 0.55 }   -- the card, a little deeper so it never glares
Skin.BEIGE_DIM = { 0.60, 0.56, 0.47 }    -- secondary text on iron
Skin.TEXT = { 0.93, 0.91, 0.86 }         -- primary text on iron
Skin.INK = { 0.17, 0.13, 0.08 }          -- text on parchment
Skin.INK_DIM = { 0.36, 0.29, 0.19 }
Skin.ACCENT = { 0.42, 0.88, 0.54 }       -- regen green
Skin.COMBAT = { 0.92, 0.38, 0.32 }       -- missing / warning
Skin.AMBER = { 0.95, 0.76, 0.36 }
Skin.DIM = { 0.6, 0.6, 0.6 }

-- Older names still used across the addon, mapped into the new world.
Skin.GOLD = { 0.93, 0.80, 0.52 }         -- warm beige-gold for headings
Skin.BROWN = Skin.LINE
Skin.WOOD = Skin.IRON
Skin.INSET_BG = Skin.IRON_2
Skin.FRAME = Skin.IRON
Skin.DARK = Skin.IRON
Skin.HEADER = Skin.IRON_2
Skin.WINE = Skin.IRON_2
Skin.WINE_HI = Skin.BEIGE

-- Edges and fields (the theme sets these too).
Skin.EDGE = { 0.62, 0.56, 0.44 }         -- window outline
Skin.CARD_EDGE = { 0.34, 0.27, 0.16 }    -- the card's outline
Skin.ROW_EDGE = { 0.17, 0.17, 0.18 }     -- list rows
Skin.ROW_EDGE2 = { 0.26, 0.25, 0.23 }    -- suggestion rows
Skin.BOX = { 0.03, 0.031, 0.035 }        -- page groups
Skin.BOX_EDGE = { 0.36, 0.34, 0.30 }
Skin.FIELD = { 0.025, 0.026, 0.03 }      -- search boxes, A- / A+
Skin.FIELD_EDGE = { 0.40, 0.38, 0.34 }
Skin.INSET = { 0.035, 0.036, 0.04 }
Skin.BTN_EDGE = { 0.27, 0.26, 0.24 }
Skin.ART_TINT = { 0.85, 0.92, 1 }        -- tint of the background scene
Skin.RED = { 0.45, 0.10, 0.08 }             -- "on" buttons in the Gold & Wine theme
Skin.RED_HI = { 0.60, 0.14, 0.10 }
Skin.HEX = { accent = "|cffd8c9a3", bright = "|cffe8dcbf" }

-------------------------------------------------------------------------------
-- Themes: colours only, the layout never changes. Options -> Appearance
-- picks one; it is applied as the add-on loads (TRM.db.theme), before any
-- window is built, by copying its values into the colour tables above (in
-- place, so every file that holds a reference sees the new colour).
-------------------------------------------------------------------------------
local function Mix(a, b, t)
    return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t }
end
local function Scale(a, k)
    return { a[1] * k, a[2] * k, a[3] * k }
end

-- (1.5.9) five concepts, then the plain one; arcane / classic stay for saved settings
Skin.THEME_ORDER = { "ascension", "jungle", "horde", "alliance", "pirate", "iron" }
Skin.THEMES = {
    -- the default since 1.5.1: warm black, gold-bronze edges, dark tiles with a
    -- gold-ringed icon, wine-red buttons for what's on (style = "bevel")
    ascension = {
        -- colours measured from the reference shots: tools/design/ascension-reference.json
        -- (1.5.4: warm wood and leather browns; gold only on ornaments, edges and titles)
        name = "Gold & Wine", pt = "Ouro e Vinho", style = "bevel",
        desc = "Warm wood browns, gold ornaments, wine-red buttons.", descPt = "Marrom madeira quente, ornamentos dourados, botões vinho.",
        IRON = { 0.120, 0.085, 0.065 }, IRON_2 = { 0.205, 0.128, 0.092 }, IRON_3 = { 0.270, 0.180, 0.120 },
        LINE = { 0.30, 0.20, 0.11 }, BEIGE = { 0.816, 0.680, 0.400 }, BEIGE_DEEP = { 0.765, 0.710, 0.565 },
        BEIGE_DIM = { 0.70, 0.62, 0.48 }, TEXT = { 0.93, 0.88, 0.78 }, INK = { 0.20, 0.13, 0.06 },
        INK_DIM = { 0.42, 0.31, 0.18 }, GOLD = { 0.871, 0.765, 0.275 },
        EDGE = { 0.330, 0.225, 0.140 }, CARD_EDGE = { 0.341, 0.267, 0.212 }, ROW_EDGE = { 0.275, 0.184, 0.094 },
        BTN_EDGE = { 0.58, 0.44, 0.23 }, INSET = { 0.150, 0.102, 0.078 },
        FIELD = { 0.085, 0.062, 0.048 }, FIELD_EDGE = { 0.36, 0.26, 0.15 },
        RED = { 0.36, 0.01, 0.00 }, RED_HI = { 0.50, 0.03, 0.02 }, ART_TINT = { 1, 0.86, 0.62 },
        -- Gold & Wine extras: wood frame, tab tiles, button letters
        WOOD = { 0.322, 0.227, 0.145 }, WOOD_DARK = { 0.220, 0.122, 0.075 }, ORN = { 0.761, 0.635, 0.361 }, ornTint = false,
        SET = "", FRAME_TEX = "wood", BODY_TEX = "leather", TITLE_FONT = false, TITLE_SCALE = 0.82,
        TAB = { 0.220, 0.133, 0.098 }, TAB_ON = { 0.300, 0.190, 0.115 },
        TAB_TEXT = { 0.86, 0.78, 0.56 }, TAB_TEXT_ON = { 0.95, 0.82, 0.40 },
        BTN_TEXT = { 0.92, 0.85, 0.66 }, BTN_TEXT_ON = { 1.00, 0.86, 0.60 },
        BTN = { 0.215, 0.145, 0.098 }, BTN_HI = { 0.300, 0.205, 0.130 }, BTN_SEL = { 0.330, 0.215, 0.115 },
    },
    iron = {
        name = "Iron & Parchment", pt = "Ferro e Pergaminho",
        desc = "Neutral dark iron, parchment beige.", descPt = "Ferro escuro neutro, bege pergaminho.",
        -- the original values, kept exactly
        IRON = { 0.055, 0.056, 0.060 }, IRON_2 = { 0.085, 0.086, 0.092 }, IRON_3 = { 0.125, 0.126, 0.134 },
        LINE = { 0.20, 0.20, 0.21 }, BEIGE = { 0.86, 0.79, 0.63 }, BEIGE_DEEP = { 0.78, 0.71, 0.55 },
        BEIGE_DIM = { 0.60, 0.56, 0.47 }, TEXT = { 0.93, 0.91, 0.86 }, INK = { 0.17, 0.13, 0.08 },
        INK_DIM = { 0.36, 0.29, 0.19 }, GOLD = { 0.93, 0.80, 0.52 },
        EDGE = { 0.62, 0.56, 0.44 }, CARD_EDGE = { 0.34, 0.27, 0.16 }, ROW_EDGE = { 0.17, 0.17, 0.18 },
        ROW_EDGE2 = { 0.26, 0.25, 0.23 }, BOX = { 0.03, 0.031, 0.035 }, BOX_EDGE = { 0.36, 0.34, 0.30 },
        FIELD = { 0.025, 0.026, 0.03 }, FIELD_EDGE = { 0.40, 0.38, 0.34 }, INSET = { 0.035, 0.036, 0.04 },
        BTN_EDGE = { 0.27, 0.26, 0.24 }, ART_TINT = { 0.85, 0.92, 1 },
    },
    horde = {
        name = "Horde", pt = "Horda", style = "bevel",
        desc = "Black iron, spikes and rivets, blood red and bronze.", descPt = "Ferro negro, cravos e rebites, vermelho sangue e bronze.",
        IRON = { 0.075, 0.060, 0.058 }, IRON_2 = { 0.150, 0.110, 0.100 }, IRON_3 = { 0.220, 0.150, 0.130 },
        LINE = { 0.300, 0.200, 0.170 }, BEIGE = { 0.960, 0.300, 0.200 }, BEIGE_DEEP = { 0.820, 0.720, 0.600 },
        BEIGE_DIM = { 0.760, 0.640, 0.580 }, TEXT = { 0.970, 0.920, 0.860 }, INK = { 0.240, 0.070, 0.040 },
        INK_DIM = { 0.440, 0.200, 0.150 }, GOLD = { 1.000, 0.680, 0.320 }, EDGE = { 0.260, 0.240, 0.230 },
        CARD_EDGE = { 0.360, 0.220, 0.170 }, ROW_EDGE = { 0.320, 0.220, 0.180 }, BTN_EDGE = { 0.640, 0.320, 0.200 },
        INSET = { 0.100, 0.075, 0.070 }, FIELD = { 0.050, 0.040, 0.040 }, FIELD_EDGE = { 0.420, 0.260, 0.200 },
        RED = { 0.620, 0.050, 0.030 }, RED_HI = { 0.800, 0.100, 0.050 }, ART_TINT = { 1.000, 0.700, 0.600 },
        WOOD = { 0.260, 0.240, 0.230 }, ORN = { 0.780, 0.780, 0.820 }, TAB = { 0.110, 0.080, 0.075 },
        TAB_ON = { 0.280, 0.060, 0.040 }, TAB_TEXT = { 0.920, 0.840, 0.760 }, TAB_TEXT_ON = { 1.000, 0.740, 0.420 },
        BTN = { 0.170, 0.120, 0.100 }, BTN_HI = { 0.240, 0.160, 0.130 }, BTN_SEL = { 0.320, 0.080, 0.050 },
        BTN_TEXT = { 0.960, 0.880, 0.780 }, BTN_TEXT_ON = { 1.000, 0.840, 0.620 },
        ornTint = true, SET = "_horde", FRAME_TEX = "iron", BODY_TEX = "iron", TITLE_FONT = "Fonts\\SKURRI.TTF", TITLE_SCALE = 1.0,
    },
    jungle = {
        name = "Troll", pt = "Troll", style = "bevel",
        desc = "Jungle wood, bone tusks, voodoo purple and orange.", descPt = "Madeira da selva, presas de osso, roxo e laranja vodu.",
        IRON = { 0.035, 0.085, 0.075 }, IRON_2 = { 0.060, 0.150, 0.130 }, IRON_3 = { 0.090, 0.220, 0.190 },
        LINE = { 0.130, 0.300, 0.250 }, BEIGE = { 0.780, 0.520, 1.000 }, BEIGE_DEEP = { 0.860, 0.820, 0.680 },
        BEIGE_DIM = { 0.640, 0.760, 0.700 }, TEXT = { 0.930, 0.970, 0.920 }, INK = { 0.080, 0.160, 0.100 },
        INK_DIM = { 0.200, 0.320, 0.240 }, GOLD = { 0.880, 0.960, 0.620 }, EDGE = { 0.100, 0.240, 0.190 },
        CARD_EDGE = { 0.300, 0.340, 0.240 }, ROW_EDGE = { 0.160, 0.320, 0.260 }, BTN_EDGE = { 0.420, 0.660, 0.520 },
        INSET = { 0.050, 0.120, 0.100 }, FIELD = { 0.025, 0.060, 0.050 }, FIELD_EDGE = { 0.220, 0.420, 0.340 },
        RED = { 0.700, 0.260, 0.050 }, RED_HI = { 0.860, 0.340, 0.080 }, ART_TINT = { 0.720, 1.000, 0.860 },
        WOOD = { 0.100, 0.240, 0.190 }, ORN = { 0.920, 0.880, 0.740 }, TAB = { 0.045, 0.110, 0.095 },
        TAB_ON = { 0.150, 0.080, 0.220 }, TAB_TEXT = { 0.840, 0.940, 0.860 }, TAB_TEXT_ON = { 0.900, 0.740, 1.000 },
        BTN = { 0.070, 0.160, 0.140 }, BTN_HI = { 0.100, 0.220, 0.190 }, BTN_SEL = { 0.180, 0.100, 0.280 },
        BTN_TEXT = { 0.900, 0.970, 0.920 }, BTN_TEXT_ON = { 1.000, 0.900, 0.700 },
        ornTint = true, SET = "_troll", FRAME_TEX = "wood", BODY_TEX = "leather", TITLE_FONT = "Fonts\\MORPHEUS.TTF", TITLE_SCALE = 1.0,
    },
    arcane = {
        name = "Arcane", pt = "Arcano", style = "bevel",
        desc = "Deep indigo, silver ornaments, violet buttons.", descPt = "Índigo profundo, ornamentos de prata, botões violeta.",
        IRON = { 0.058, 0.050, 0.098 }, IRON_2 = { 0.110, 0.090, 0.180 }, IRON_3 = { 0.160, 0.130, 0.260 },
        LINE = { 0.220, 0.190, 0.340 }, BEIGE = { 0.800, 0.750, 0.980 }, BEIGE_DEEP = { 0.780, 0.760, 0.880 },
        BEIGE_DIM = { 0.640, 0.610, 0.780 }, TEXT = { 0.940, 0.930, 0.990 }, INK = { 0.110, 0.070, 0.250 },
        INK_DIM = { 0.270, 0.210, 0.420 }, GOLD = { 0.880, 0.840, 1.000 }, EDGE = { 0.160, 0.130, 0.280 },
        CARD_EDGE = { 0.300, 0.260, 0.440 }, ROW_EDGE = { 0.220, 0.190, 0.360 }, BTN_EDGE = { 0.460, 0.420, 0.660 },
        INSET = { 0.080, 0.068, 0.140 }, FIELD = { 0.040, 0.035, 0.070 }, FIELD_EDGE = { 0.320, 0.280, 0.500 },
        RED = { 0.360, 0.120, 0.550 }, RED_HI = { 0.480, 0.180, 0.700 }, ART_TINT = { 0.800, 0.780, 1.000 },
        WOOD = { 0.160, 0.130, 0.280 }, ORN = { 0.840, 0.840, 0.950 }, ornTint = true,
        TAB = { 0.070, 0.060, 0.120 }, TAB_ON = { 0.130, 0.100, 0.220 }, TAB_TEXT = { 0.840, 0.820, 0.940 }, TAB_TEXT_ON = { 0.920, 0.860, 1.000 },
        BTN = { 0.120, 0.100, 0.200 }, BTN_HI = { 0.170, 0.140, 0.280 }, BTN_SEL = { 0.180, 0.140, 0.320 }, BTN_TEXT = { 0.900, 0.880, 0.980 }, BTN_TEXT_ON = { 1.000, 0.920, 1.000 },
    },
    classic = {
        name = "Blizzard Classic", pt = "Clássico Blizzard", style = "bevel",
        desc = "Black stone, bright gold, red buttons - close to the game.", descPt = "Pedra preta, ouro vivo, botões vermelhos - perto do jogo.",
        IRON = { 0.040, 0.038, 0.035 }, IRON_2 = { 0.090, 0.084, 0.074 }, IRON_3 = { 0.140, 0.128, 0.108 },
        LINE = { 0.260, 0.220, 0.140 }, BEIGE = { 1.000, 0.820, 0.100 }, BEIGE_DEEP = { 0.860, 0.770, 0.560 },
        BEIGE_DIM = { 0.720, 0.640, 0.460 }, TEXT = { 1.000, 1.000, 1.000 }, INK = { 0.200, 0.120, 0.030 },
        INK_DIM = { 0.380, 0.260, 0.090 }, GOLD = { 1.000, 0.820, 0.100 }, EDGE = { 0.240, 0.220, 0.190 },
        CARD_EDGE = { 0.320, 0.270, 0.160 }, ROW_EDGE = { 0.260, 0.230, 0.170 }, BTN_EDGE = { 0.620, 0.500, 0.180 },
        INSET = { 0.060, 0.057, 0.052 }, FIELD = { 0.020, 0.020, 0.020 }, FIELD_EDGE = { 0.400, 0.340, 0.200 },
        RED = { 0.500, 0.020, 0.020 }, RED_HI = { 0.660, 0.050, 0.040 }, ART_TINT = { 1.000, 0.920, 0.750 },
        WOOD = { 0.240, 0.220, 0.190 }, ORN = { 0.960, 0.780, 0.300 }, ornTint = false,
        TAB = { 0.060, 0.058, 0.054 }, TAB_ON = { 0.120, 0.100, 0.060 }, TAB_TEXT = { 0.920, 0.880, 0.780 }, TAB_TEXT_ON = { 1.000, 0.820, 0.100 },
        BTN = { 0.100, 0.092, 0.080 }, BTN_HI = { 0.160, 0.140, 0.110 }, BTN_SEL = { 0.180, 0.150, 0.080 }, BTN_TEXT = { 1.000, 0.920, 0.700 }, BTN_TEXT_ON = { 1.000, 0.860, 0.500 },
    },
    alliance = {
        name = "Alliance", pt = "Aliança", style = "bevel",
        desc = "Royal blue, white stone and gold, sapphire details.", descPt = "Azul real, pedra branca e ouro, detalhes de safira.",
        IRON = { 0.050, 0.070, 0.130 }, IRON_2 = { 0.090, 0.130, 0.240 }, IRON_3 = { 0.130, 0.190, 0.340 },
        LINE = { 0.200, 0.260, 0.420 }, BEIGE = { 1.000, 0.840, 0.380 }, BEIGE_DEEP = { 0.900, 0.880, 0.820 },
        BEIGE_DIM = { 0.680, 0.740, 0.880 }, TEXT = { 0.950, 0.960, 1.000 }, INK = { 0.080, 0.100, 0.240 },
        INK_DIM = { 0.220, 0.260, 0.440 }, GOLD = { 1.000, 0.860, 0.400 }, EDGE = { 0.560, 0.580, 0.640 },
        CARD_EDGE = { 0.400, 0.420, 0.520 }, ROW_EDGE = { 0.240, 0.320, 0.540 }, BTN_EDGE = { 0.720, 0.620, 0.300 },
        INSET = { 0.070, 0.100, 0.190 }, FIELD = { 0.030, 0.045, 0.090 }, FIELD_EDGE = { 0.360, 0.440, 0.660 },
        RED = { 0.100, 0.280, 0.700 }, RED_HI = { 0.160, 0.380, 0.860 }, ART_TINT = { 0.820, 0.900, 1.000 },
        WOOD = { 0.560, 0.580, 0.640 }, ORN = { 1.000, 0.840, 0.400 }, TAB = { 0.060, 0.090, 0.170 },
        TAB_ON = { 0.120, 0.180, 0.360 }, TAB_TEXT = { 0.880, 0.920, 1.000 }, TAB_TEXT_ON = { 1.000, 0.860, 0.400 },
        BTN = { 0.100, 0.150, 0.280 }, BTN_HI = { 0.140, 0.210, 0.380 }, BTN_SEL = { 0.140, 0.240, 0.460 },
        BTN_TEXT = { 0.930, 0.950, 1.000 }, BTN_TEXT_ON = { 1.000, 0.930, 0.680 },
        ornTint = false, SET = "_alliance", FRAME_TEX = "marble", BODY_TEX = "marble", TITLE_FONT = false, TITLE_SCALE = 0.82,
    },
    pirate = {
        name = "Pirate", pt = "Pirata", style = "bevel",
        desc = "Tarred ship planks, rope and brass, sea-green and crimson.", descPt = "Tábuas de navio, corda e latão, verde-mar e carmim.",
        IRON = { 0.085, 0.065, 0.050 }, IRON_2 = { 0.170, 0.120, 0.080 }, IRON_3 = { 0.240, 0.170, 0.110 },
        LINE = { 0.300, 0.220, 0.140 }, BEIGE = { 0.360, 0.860, 0.800 }, BEIGE_DEEP = { 0.860, 0.780, 0.600 },
        BEIGE_DIM = { 0.740, 0.660, 0.520 }, TEXT = { 0.960, 0.910, 0.800 }, INK = { 0.200, 0.130, 0.060 },
        INK_DIM = { 0.420, 0.310, 0.180 }, GOLD = { 0.980, 0.780, 0.360 }, EDGE = { 0.220, 0.150, 0.090 },
        CARD_EDGE = { 0.360, 0.270, 0.180 }, ROW_EDGE = { 0.300, 0.210, 0.130 }, BTN_EDGE = { 0.640, 0.500, 0.260 },
        INSET = { 0.110, 0.080, 0.060 }, FIELD = { 0.060, 0.045, 0.035 }, FIELD_EDGE = { 0.400, 0.300, 0.180 },
        RED = { 0.580, 0.080, 0.060 }, RED_HI = { 0.740, 0.120, 0.080 }, ART_TINT = { 1.000, 0.880, 0.700 },
        WOOD = { 0.220, 0.150, 0.090 }, ORN = { 0.860, 0.680, 0.340 }, TAB = { 0.120, 0.085, 0.060 },
        TAB_ON = { 0.070, 0.200, 0.190 }, TAB_TEXT = { 0.920, 0.840, 0.680 }, TAB_TEXT_ON = { 0.520, 0.960, 0.900 },
        BTN = { 0.180, 0.130, 0.085 }, BTN_HI = { 0.250, 0.180, 0.110 }, BTN_SEL = { 0.070, 0.220, 0.210 },
        BTN_TEXT = { 0.960, 0.890, 0.740 }, BTN_TEXT_ON = { 1.000, 0.900, 0.700 },
        ornTint = false, SET = "_pirate", FRAME_TEX = "planks", BODY_TEX = "planks", TITLE_FONT = "Fonts\\MORPHEUS.TTF", TITLE_SCALE = 1.0,
    },
}

-- Fill in the edges a theme leaves out, from its own colours.
local function Derive(t)
    t.CARD_EDGE = t.CARD_EDGE or Mix(t.INK, t.BEIGE_DEEP, 0.3)
    t.ROW_EDGE = t.ROW_EDGE or Scale(t.LINE, 0.85)
    t.ROW_EDGE2 = t.ROW_EDGE2 or Mix(t.LINE, t.BEIGE, 0.08)
    t.BOX = t.BOX or Scale(t.IRON, 0.55)
    t.BOX_EDGE = t.BOX_EDGE or Mix(t.LINE, t.BEIGE, 0.22)
    t.FIELD = t.FIELD or Scale(t.IRON, 0.45)
    t.FIELD_EDGE = t.FIELD_EDGE or Mix(t.LINE, t.BEIGE, 0.28)
    t.INSET = t.INSET or Scale(t.IRON, 0.65)
    t.BTN_EDGE = t.BTN_EDGE or Mix(t.LINE, t.BEIGE, 0.12)
    t.ART_TINT = t.ART_TINT or { 1, 1, 1 }
    t.RED = t.RED or { 0.45, 0.10, 0.08 }
    t.RED_HI = t.RED_HI or { 0.60, 0.14, 0.10 }
end

local function HexOf(c)
    return string.format("|cff%02x%02x%02x", math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5))
end

local COLOR_KEYS = { "IRON", "IRON_2", "IRON_3", "LINE", "BEIGE", "BEIGE_DEEP", "BEIGE_DIM", "TEXT", "INK", "INK_DIM",
    "GOLD", "EDGE", "CARD_EDGE", "ROW_EDGE", "ROW_EDGE2", "BOX", "BOX_EDGE", "FIELD", "FIELD_EDGE", "INSET", "BTN_EDGE", "ART_TINT", "RED", "RED_HI" }

function Skin.ApplyTheme(key)
    local t = Skin.THEMES[key] or Skin.THEMES.iron
    Derive(t)
    for _, k in ipairs(COLOR_KEYS) do
        local dst, src = Skin[k], t[k]
        if dst and src then
            dst[1], dst[2], dst[3] = src[1], src[2], src[3]
        end
    end
    -- more contrast (1.4.8): secondary text a step closer to the main text,
    -- row outlines a step closer to the accent, so rows read apart
    local dim, edge = Mix(t.BEIGE_DIM, t.TEXT, 0.22), Mix(t.ROW_EDGE, t.BEIGE, 0.10)
    Skin.BEIGE_DIM[1], Skin.BEIGE_DIM[2], Skin.BEIGE_DIM[3] = dim[1], dim[2], dim[3]
    Skin.ROW_EDGE[1], Skin.ROW_EDGE[2], Skin.ROW_EDGE[3] = edge[1], edge[2], edge[3]
    if t == Skin.THEMES.iron then
        Skin.HEX.accent, Skin.HEX.bright = "|cffd8c9a3", "|cffe8dcbf"     -- the original inks
    else
        Skin.HEX.accent = HexOf(Mix(t.BEIGE, t.TEXT, 0.35))
        Skin.HEX.bright = HexOf(Mix(t.BEIGE, { 1, 1, 1 }, 0.4))
    end
    Skin.theme = Skin.THEMES[key] and key or "iron"
    Skin.style = t.style or "pill"
    if Skin.SetCanonColours then
        local function hex(c) return string.format("%02x%02x%02x", math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5)) end
        Skin.SetCanonColours(hex(Skin.GOLD), hex(Skin.BEIGE_DIM))
    end
    Skin.T = setmetatable({}, { __index = function(_, k)
        local v = t[k]
        if v == nil then v = Skin.THEMES.ascension[k] end
        return v
    end })
end

-- Tint an ornament (gold art) to the theme: bronze, jade or silver themes
-- turn it grey first and colour it with their ORN.
function Skin.Orn(tex, setArt)
    local T = Skin.T or Skin.THEMES.ascension
    if setArt and T.SET and T.SET ~= "" then
        tex:SetDesaturated(false)
        tex:SetVertexColor(1, 1, 1, 1)
    elseif T.ornTint then
        tex:SetDesaturated(true)
        local o = T.ORN
        tex:SetVertexColor(math.min(1, o[1] * 1.25), math.min(1, o[2] * 1.25), math.min(1, o[3] * 1.25), 1)
    else
        tex:SetDesaturated(false)
        tex:SetVertexColor(1, 1, 1, 1)
    end
    return tex
end

-- The bevel style (Gold & Wine): squarer tiles with a lit top.
function Skin.Bevel()
    return Skin.style == "bevel"
end

local FLAT = Skin.FLAT
local TEMPLATE = BackdropTemplateMixin and "BackdropTemplate" or nil
Skin.TEMPLATE = TEMPLATE

local EDGE1 = { bgFile = FLAT, edgeFile = FLAT, edgeSize = 1, insets = { left = 1, right = 1, top = 1, bottom = 1 } }
Skin.EDGE1 = EDGE1

local function Backdrop(f, bg, a, edge, ea)
    if not f.SetBackdrop then return end
    Skin.Rounded(f, 5)
    f:SetBackdropColor(bg[1], bg[2], bg[3], a or 1)
    edge = edge or Skin.LINE
    f:SetBackdropBorderColor(edge[1], edge[2], edge[3], ea or 1)
end
Skin.Backdrop = Backdrop

function Skin.Fill(parent, r, g, b, a, layer)
    local t = parent:CreateTexture(nil, layer or "BACKGROUND")
    t:SetTexture(FLAT)
    t:SetVertexColor(r, g, b, a or 1)
    return t
end

-- Vertical gradient on a flat texture, on whichever API this client has.
function Skin.Gradient(tex, top, bottom)
    if tex.SetGradient and CreateColor then
        local ok = pcall(tex.SetGradient, tex, "VERTICAL",
            CreateColor(bottom[1], bottom[2], bottom[3], bottom[4] or 1),
            CreateColor(top[1], top[2], top[3], top[4] or 1))
        if ok then return end
    end
    if tex.SetGradientAlpha then
        pcall(tex.SetGradientAlpha, tex, "VERTICAL",
            bottom[1], bottom[2], bottom[3], bottom[4] or 1, top[1], top[2], top[3], top[4] or 1)
    end
end

-- 1-pixel line.
function Skin.Hairline(parent, color, alpha, layer)
    local c = color or Skin.LINE
    local t = Skin.Fill(parent, c[1], c[2], c[3], alpha or 1, layer or "ARTWORK")
    t:SetHeight(1)
    return t
end

-- Small parchment ticks on the four corners: the detail that makes an iron
-- box read as made, not default.
function Skin.Corners(f, len, color, alpha, inset)
    len, inset = len or 7, inset or 0
    local c = color or Skin.BEIGE
    local a = alpha or 0.55
    local function Tick(p, w, h, x, y)
        local t = Skin.Fill(f, c[1], c[2], c[3], a, "OVERLAY")
        t:SetSize(w, h)
        t:SetPoint(p, x, y)
        return t
    end
    local i = inset
    f.corners = {
        Tick("TOPLEFT", len, 1, i, -i), Tick("TOPLEFT", 1, len, i, -i),
        Tick("TOPRIGHT", len, 1, -i, -i), Tick("TOPRIGHT", 1, len, -i, -i),
        Tick("BOTTOMLEFT", len, 1, i, i), Tick("BOTTOMLEFT", 1, len, i, i),
        Tick("BOTTOMRIGHT", len, 1, -i, i), Tick("BOTTOMRIGHT", 1, len, -i, i),
    }
    return f.corners
end

-- Soft shadow under a window: a fading band below the bottom edge, kept
-- inside the rounded corners so no square corner shows.
function Skin.Shadow(f)
    local s = f:CreateTexture(nil, "BACKGROUND", nil, -8)
    s:SetTexture(FLAT)
    s:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 6, 2)
    s:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT", -6, 2)
    s:SetHeight(8)
    s:SetVertexColor(1, 1, 1, 1)
    Skin.Gradient(s, { 0, 0, 0, 0.45 }, { 0, 0, 0, 0 })
    f.shadow = s
end

-- A faint light on the top edge of a raised surface, kept off the round corners.
local function TopLight(f, a)
    local t = Skin.Fill(f, 1, 1, 1, a or 0.05, "BORDER")
    t:SetHeight(1)
    t:SetPoint("TOPLEFT", 5, -1)
    t:SetPoint("TOPRIGHT", -5, -1)
    return t
end
Skin.TopLight = TopLight

-- Rounded edge: the game's tooltip border has soft corners; tinted, it
-- gives windows a rounded outline without any mask.
local ROUND = {
    bgFile = FLAT, edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = false, edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 },
}
local ROUND_SM = {
    bgFile = FLAT, edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = false, edgeSize = 10, insets = { left = 2, right = 2, top = 2, bottom = 2 },
}
Skin.ROUND, Skin.ROUND_SM = ROUND, ROUND_SM

-------------------------------------------------------------------------------
-- Our own art (tools/make_art.py): white shapes on a clear ground, coloured in
-- game. Skin.ART maps a short key to its file.
-------------------------------------------------------------------------------
local ART_DIR = "Interface\\AddOns\\TrollRegenCompanion\\Art\\"
local ART = {}
for key, file in pairs({
    card = "card", line = "line", shadow = "shadow", grain = "grain",
    corner = "orn_corner", flourish = "orn_flourish", ring = "orn_ring",
    wood = "tex_wood", leather = "tex_leather", iron = "tex_iron", marble = "tex_marble", planks = "tex_planks",
}) do
    ART[key] = ART_DIR .. file
end
Skin.ART = ART

-- A gilded ornament ("corner", "flourish") in the open theme's own set when it
-- has one (orn_corner_horde...), else the plain gold one.
local function OrnArt(kind)
    local set = Skin.T and Skin.T.SET
    if type(set) ~= "string" then set = "" end
    return ART_DIR .. "orn_" .. kind .. set
end

-- Spacing on a 4-unit grid. Only RADIUS is read (the default corner of
-- Skin.Rounded); the page layout further down has its own flat measures.
Skin.SP = { UNIT = 4, PAD = 12, GAP = 10, SECTION = 16, TITLE_GAP = 6, ROW = 28, FIELD = 22, HIT = 20, RADIUS = 6 }

-------------------------------------------------------------------------------
-- Soft-cornered boxes from a small file: the picture is cut into a 3 x 3 grid,
-- corners drawn at a fixed size, the strips and the middle stretched. The
-- share of the file's side that holds one corner differs per drawing.
-------------------------------------------------------------------------------
do
    local CORNER_SHARE = { card = 0.25, line = 0.25, shadow = 0.375 }

    -- A box is just its nine textures in an array; the two methods live once,
    -- in the metatable (thousands of boxes exist: every list row has two).
    local boxMethods = {}
    boxMethods.__index = boxMethods
    function boxMethods:SetRGBA(r, g, b, a)
        a = a or 1
        for i = 1, 9 do self[i]:SetVertexColor(r, g, b, a) end
    end
    function boxMethods:SetShown(v)
        for i = 1, 9 do
            if v then self[i]:Show() else self[i]:Hide() end
        end
    end

    -- Along each axis the box has four cut lines (outer edge, corner end,
    -- corner start, outer edge). Line k hangs from this side of the frame...
    local X_SIDE = { "LEFT", "LEFT", "RIGHT", "RIGHT" }
    local Y_SIDE = { "TOP", "TOP", "BOTTOM", "BOTTOM" }
    -- ...at this offset (near = inset on the near side, far = on the far side)
    local function LineOffset(k, near, far, s)
        if k == 1 then return near end
        if k == 2 then return near + s end
        if k == 3 then return far - s end
        return far
    end
    -- and cuts the file at this texture coordinate
    local function LineCoord(k, share)
        if k == 1 then return 0 end
        if k == 2 then return share end
        if k == 3 then return 1 - share end
        return 1
    end

    -- Skin.Nine(frame, kind, size, layer, sub, inset): cell (row, col) spans
    -- cut lines row..row+1 and col..col+1. Offsets grow rightward and upward,
    -- so the top and right insets enter with a minus sign.
    function Skin.Nine(frame, kind, size, layer, sub, inset)
        local share = CORNER_SHARE[kind] or 0.25
        local file = ART[kind]
        local il, it, ir, ib = 0, 0, 0, 0
        if inset then il, it, ir, ib = inset[1] or 0, inset[2] or 0, inset[3] or 0, inset[4] or 0 end
        local box = setmetatable({}, boxMethods)
        for row = 1, 3 do
            for col = 1, 3 do
                local t = frame:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 0)
                t:SetTexture(file)
                t:SetTexCoord(LineCoord(col, share), LineCoord(col + 1, share), LineCoord(row, share), LineCoord(row + 1, share))
                t:SetPoint("TOPLEFT", frame, Y_SIDE[row] .. X_SIDE[col],
                    LineOffset(col, il, -ir, size), LineOffset(row, -it, ib, -size))
                t:SetPoint("BOTTOMRIGHT", frame, Y_SIDE[row + 1] .. X_SIDE[col + 1],
                    LineOffset(col + 1, il, -ir, size), LineOffset(row + 1, -it, ib, -size))
                box[#box + 1] = t
            end
        end
        return box
    end

    -- Backdrop calls on a dressed frame. Shared functions (no closure per
    -- frame); the colours live in two small arrays made once per frame and
    -- rewritten in place, so a row repainting 4 times a second allocates nothing.
    local function Remember(f, slot, r, g, b, a)
        local c = f[slot]
        if not c then
            c = {}
            f[slot] = c
        end
        c[1], c[2], c[3], c[4] = r, g, b, a or 1
        return c
    end
    local function PaintBody(f, r, g, b, a)
        local c = Remember(f, "rbBodyRGBA", r, g, b, a)
        if f.rbBody then f.rbBody:SetRGBA(c[1], c[2], c[3], c[4]) end
    end
    local function PaintEdge(f, r, g, b, a)
        local c = Remember(f, "rbEdgeRGBA", r, g, b, a)
        if f.rbEdge then f.rbEdge:SetRGBA(c[1], c[2], c[3], c[4]) end
    end
    local function ReadBody(f)
        local c = f.rbBodyRGBA
        if c then return c[1], c[2], c[3], c[4] end
    end
    local function ReadEdge(f)
        local c = f.rbEdgeRGBA
        if c then return c[1], c[2], c[3], c[4] end
    end
    local function IgnoreBackdrop() end

    -- Skin.Hand(f, fill, line): the game's backdrop colour calls on f now
    -- colour our boxes (body -> fill, border -> line); SetBackdrop does nothing.
    function Skin.Hand(f, fill, line)
        f.rbBody, f.rbEdge, f.rbDressed = fill, line, true
        f.SetBackdrop = IgnoreBackdrop
        f.SetBackdropColor = PaintBody
        f.SetBackdropBorderColor = PaintEdge
        f.GetBackdropColor = ReadBody
        f.GetBackdropBorderColor = ReadEdge
        return f
    end

    -- Skin.Rounded(f, radius): a rounded body with a 1 px rounded outline.
    -- Safe to call again on a frame that is already dressed.
    function Skin.Rounded(f, radius)
        if f.rbDressed then return f end
        if f.SetBackdrop then f:SetBackdrop(nil) end
        local r = radius or Skin.SP.RADIUS
        local body = Skin.Nine(f, "card", r, "BACKGROUND", -6)
        local outline = Skin.Nine(f, "line", r, "BACKGROUND", -5)
        return Skin.Hand(f, body, outline)
    end
end

-------------------------------------------------------------------------------
-- Fonts (after GuildOS's Salao): Cinzel for titles, Alegreya Sans for text,
-- both under the SIL Open Font License (Art/Fonts/OFL-*.txt). Options ->
-- Appearance can switch back to the game's font. Fonts only load after a full
-- game restart, so the add-on checks the files are there before using them.
-------------------------------------------------------------------------------
local FONT_DIR = ART_DIR .. "Fonts\\"
Skin.FONT_BODY = FONT_DIR .. "AlegreyaSans-Regular.ttf"
Skin.FONT_MEDIUM = FONT_DIR .. "AlegreyaSans-Medium.ttf"
Skin.FONT_BOLD = FONT_DIR .. "AlegreyaSans-Bold.ttf"
Skin.FONT_TITLE = FONT_DIR .. "Cinzel-Bold.ttf"

local fontsOk
local function FontsLoaded()
    if fontsOk == nil then
        local probe = UIParent:CreateFontString(nil, "OVERLAY")
        local ok = probe:SetFont(Skin.FONT_BODY, 12, "")
        fontsOk = ok ~= false and probe:GetFont() ~= nil
        probe:Hide()
    end
    return fontsOk
end

function Skin.OwnFonts()
    return not (TRM.db and TRM.db.gameFont) and FontsLoaded()
end

-- Which of the add-on's fonts stands in for a game font object.
local BODY_FOR = {
    GameFontNormal = "MEDIUM", GameFontHighlight = "MEDIUM", GameFontNormalSmall = "MEDIUM",
    GameFontNormalLarge = "TITLE", GameFontHighlightLarge = "TITLE",
}

-- Put a font string made from a game font object into the add-on's fonts,
-- keeping its colour and outline. Alegreya Sans draws a touch smaller than the
-- game's font, so text gets one pixel more; Cinzel draws wider, so titles get less.
function Skin.Restyle(fs, fontObject, size)
    local gameFile, gameSize, outline = fs:GetFont()
    if Skin.OwnFonts() then
        local role = BODY_FOR[fontObject or ""] or "BODY"
        local px = size or gameSize or 12
        px = (role == "TITLE") and math.floor(px * 0.9 + 0.5) or (px + 1)
        fs:SetFont(Skin["FONT_" .. role], px, outline or "")
    elseif size then
        -- the game's own font, only resized
        fs:SetFont(gameFile, size, outline)
    end
    return fs
end

-- A title font for screens that set their own (they asked for Morpheus).
function Skin.TitleFont(fs, size)
    local T = Skin.T
    if T and Skin.Bevel() and T.TITLE_FONT then
        -- Skurri has no accented letters: Portuguese titles use Morpheus
        local path = T.TITLE_FONT
        if TRM.db and TRM.db.lang == "pt" and path == "Fonts\\SKURRI.TTF" then path = "Fonts\\MORPHEUS.TTF" end
        fs:SetFont(path, math.floor(size * (T.TITLE_SCALE or 1) + 0.5), "")
        return fs
    end
    if Skin.OwnFonts() then
        fs:SetFont(Skin.FONT_TITLE, math.floor(size * 0.82 + 0.5), "")
    else
        fs:SetFont("Fonts\\MORPHEUS.TTF", size, "")
    end
    return fs
end

Skin.BACKDROP_ART = "Interface\\AddOns\\TrollRegenCompanion\\Art\\Backdrop"
Skin.LOGO = "Interface\\AddOns\\TrollRegenCompanion\\Art\\Logo"

-- Faint WoW Forever scenery at the top of a window, fading into the body.
function Skin.Art(f, height, alpha)
    local t = f:CreateTexture(nil, "BACKGROUND", nil, 1)
    t:SetTexture(Skin.BACKDROP_ART)
    t:SetPoint("TOPLEFT", 4, -4)
    t:SetPoint("TOPRIGHT", -4, -4)
    t:SetHeight(height or 140)
    t:SetAlpha(alpha or 0.16)
    t:SetVertexColor(Skin.ART_TINT[1], Skin.ART_TINT[2], Skin.ART_TINT[3])
    f.art = t
    return t
end

-- Gold & Wine ornaments (our own art, tools/make_art.py): a layer above a
-- frame's children, so the gilding sits on top of the edges it decorates.
local function OrnamentLayer(f)
    if f.ornLayer then return f.ornLayer end
    local o = CreateFrame("Frame", nil, f)
    o:SetAllPoints()
    o:SetFrameLevel(f:GetFrameLevel() + 30)
    f.ornLayer = o
    return o
end

-- A tiled surface texture (wood / leather: black with alpha, it darkens what's
-- under it) across f, inset px from the edges, at the given strength.
function Skin.Surface(f, name, alpha, inset, layer, sub)
    local t = f:CreateTexture(nil, layer or "BACKGROUND", nil, sub or -3)
    t:SetTexture(ART[name], "REPEAT", "REPEAT")
    if t.SetHorizTile then t:SetHorizTile(true) end
    if t.SetVertTile then t:SetVertTile(true) end
    inset = inset or 0
    t:SetPoint("TOPLEFT", inset, -inset)
    t:SetPoint("BOTTOMRIGHT", -inset, inset)
    t:SetAlpha(alpha or 0.5)
    return t
end

-- Edges that darken inward (a vignette): depth without a flat colour.
function Skin.Vignette(f, size, alpha, inset, layer)
    inset, size, alpha = inset or 0, size or 30, alpha or 0.35
    local function side(p1, p2, horiz, from, to)
        local t = f:CreateTexture(nil, layer or "BORDER", nil, -2)
        t:SetTexture(FLAT)
        t:SetPoint(p1, f, p1, p1:find("LEFT") and inset or -inset, p1:find("TOP") and -inset or inset)
        t:SetPoint(p2, f, p2, p2:find("LEFT") and inset or -inset, p2:find("TOP") and -inset or inset)
        if horiz then t:SetWidth(size) else t:SetHeight(size) end
        local a, b = CreateColor and CreateColor(0, 0, 0, from), CreateColor and CreateColor(0, 0, 0, to)
        if t.SetGradient and a then
            pcall(t.SetGradient, t, horiz and "HORIZONTAL" or "VERTICAL", a, b)
        else
            t:SetVertexColor(0, 0, 0, (from + to) / 2)
        end
        return t
    end
    -- SetGradient runs min -> max: left -> right, bottom -> top
    side("TOPLEFT", "TOPRIGHT", false, 0, alpha)          -- top: dark at the top edge
    side("BOTTOMLEFT", "BOTTOMRIGHT", false, alpha, 0)    -- bottom: dark at the bottom edge
    side("TOPLEFT", "BOTTOMLEFT", true, alpha, 0)         -- left
    side("TOPRIGHT", "BOTTOMRIGHT", true, 0, alpha)       -- right
end

-- An icon or portrait sitting in a round gold ring (our orn_ring art). The
-- ring's band hides a square icon's corners, so no mask is needed: size the
-- picture to `inner` (about 0.62 of the ring for square icons, 0.70 for the
-- game's round portraits). Returns the ring texture.
function Skin.RingIcon(parent, icon, ringSize, inner)
    local r = parent:CreateTexture(nil, "OVERLAY", nil, 3)
    r:SetTexture(ART.ring)
    Skin.Orn(r)
    r:SetSize(ringSize, ringSize)
    r:SetPoint("CENTER", icon, "CENTER", 0, 0)
    icon:SetSize(inner, inner)
    return r
end

-- A small round badge with a number (a level), in a gold ring.
function Skin.Badge(parent, size)
    local b = CreateFrame("Frame", nil, parent)
    b:SetSize(size, size)
    b.disc = b:CreateTexture(nil, "ARTWORK")
    b.disc:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
    b.disc:SetPoint("CENTER")
    b.disc:SetSize(size * 0.78, size * 0.78)
    b.disc:SetVertexColor(0.08, 0.05, 0.03, 1)
    b.ring = b:CreateTexture(nil, "OVERLAY")
    b.ring:SetTexture(ART.ring)
    Skin.Orn(b.ring)
    b.ring:SetAllPoints()
    b.text = Skin.Text(b, "GameFontHighlightSmall", nil, "CENTER")
    b.text:SetPoint("CENTER", 0, 0)
    b.text:SetTextColor(1, 0.92, 0.75)
    return b
end

-- Gilded corner brackets on all four corners of f.
function Skin.Corners4(f, size, inset)
    local o = OrnamentLayer(f)
    size, inset = size or 34, inset or 3
    local spec = {
        { "TOPLEFT", inset, -inset, 0, 1, 0, 1 }, { "TOPRIGHT", -inset, -inset, 1, 0, 0, 1 },
        { "BOTTOMLEFT", inset, inset, 0, 1, 1, 0 }, { "BOTTOMRIGHT", -inset, inset, 1, 0, 1, 0 },
    }
    f.corners4 = {}
    for i, s in ipairs(spec) do
        local t = o:CreateTexture(nil, "OVERLAY")
        t:SetTexture(OrnArt("corner"))
        Skin.Orn(t, true)
        t:SetSize(size, size)
        t:SetPoint(s[1], f, s[1], s[2], s[3])
        t:SetTexCoord(s[4], s[5], s[6], s[7])
        f.corners4[i] = t
    end
end

-- A gilded flourish centred on f's top edge, shown only on boxes big enough
-- to carry it (a small row would look crowded).
function Skin.Flourish(f, w, minH)
    local o = OrnamentLayer(f)
    local t = o:CreateTexture(nil, "OVERLAY")
    t:SetTexture(OrnArt("flourish"))
    Skin.Orn(t, true)
    t:SetSize(w or 96, (w or 96) / 4)
    t:SetPoint("CENTER", f, "TOP", 0, 4)     -- mostly above the edge, clear of the first row
    f.flourish = t
    local function fit()
        local h, fw = f:GetHeight() or 0, f:GetWidth() or 0
        t:SetShown(h >= (minH or 140) and fw >= (w or 96) * 2)
    end
    f:HookScript("OnSizeChanged", fit)
    fit()
    return t
end

-- Every box maker below starts from the same shell: a frame that can take a
-- backdrop, sized only when a width comes in. `bare` drops any stock backdrop,
-- so nothing but our own nine-slice layers shows on it.
local function Shell(name, parent, w, h, bare)
    local f = CreateFrame("Frame", name, parent, TEMPLATE)
    if w then f:SetSize(w, h) end
    if bare and f.SetBackdrop then f:SetBackdrop(nil) end
    return f
end

-- Stack nine-slice layers onto f, back to front. Each spec reads
-- { art, corner, sublevel, inset or nil, tint or nil }; an untinted layer is
-- left for Skin.Hand to colour. Returns the boxes in spec order.
local function Layers(f, specs)
    local out = {}
    for i = 1, #specs do
        local spec = specs[i]
        local box = Skin.Nine(f, spec[1], spec[2], "BACKGROUND", spec[3], spec[4])
        local tint = spec[5]
        if tint then box:SetRGBA(tint[1], tint[2], tint[3], tint[4]) end
        out[i] = box
    end
    return out
end

-- A tiled art texture stretched over f between the given insets.
local function Tiled(f, file, sub, pad)
    local t = f:CreateTexture(nil, "BACKGROUND", nil, sub)
    t:SetTexture(file, "REPEAT", "REPEAT")
    if t.SetHorizTile then t:SetHorizTile(true) end
    if t.SetVertTile then t:SetVertTile(true) end
    t:SetPoint("TOPLEFT", pad, -pad)
    t:SetPoint("BOTTOMRIGHT", -pad, pad)
    return t
end

-- The main window. Its look borrows the idea of GuildOS's hall window and is
-- drawn here from scratch: a wide dark halo, then the outer frame in the
-- theme's edge colour (round 8-unit corners, 2 units thick, 7 for the Gold &
-- Wine wood), a dark hairline just inside it and the iron body, lighter at the
-- top and sinking to deep iron below. SetBackdropColor tints the body and
-- SetBackdropBorderColor the frame, as on any backdrop.
function Skin.Panel(name, parent, w, h, alpha)
    local f = Shell(name, parent or UIParent, w, h, true)
    local wood = Skin.Bevel()
    local fw = wood and 7 or 2
    local band = { fw, fw, fw, fw }
    local parts = Layers(f, {
        { "shadow", 24, -8, { -14, -10, -14, -18 }, { 0, 0, 0, 0.6 } },
        { "card", 8, -7 },                               -- the frame
        { "card", 7, -6, band },                         -- the body
        { "line", 7, -5, band, { 0, 0, 0, 0.7 } },       -- dark line inside the frame
    })
    Skin.Hand(f, parts[3], parts[2])
    local iron, edge = Skin.IRON, Skin.EDGE
    f:SetBackdropColor(iron[1], iron[2], iron[3], alpha or 0.97)
    f:SetBackdropBorderColor(edge[1], edge[2], edge[3], 1)

    -- the light-to-dark wash over the body
    local pad = wood and fw or 5
    f.sheen = Skin.Fill(f, 1, 1, 1, 1, "BACKGROUND")
    f.sheen:SetPoint("TOPLEFT", pad, -pad)
    f.sheen:SetPoint("BOTTOMRIGHT", -pad, pad)
    if not wood then
        Skin.Gradient(f.sheen, { 0.16, 0.165, 0.18, 0.55 }, { 0, 0, 0, 0.35 })
        return f
    end

    -- Gold & Wine from here on
    local T = Skin.T
    Skin.Gradient(f.sheen, { 0.30, 0.20, 0.11, 0.30 }, { 0, 0, 0, 0.40 })
    -- a two-unit catch of light along the top of the wood
    local k = 1.25
    local lit = Skin.Fill(f, T.WOOD[1] * k, T.WOOD[2] * k, T.WOOD[3] * k, 1, "BACKGROUND")
    lit:SetDrawLayer("BACKGROUND", -6)
    lit:SetHeight(2)
    lit:SetPoint("TOPLEFT", 6, -1)
    lit:SetPoint("TOPRIGHT", -6, -1)
    -- grain under the whole frame (the body hides its middle), leather on the
    -- body, and edges that darken toward the centre
    f.grainWood = Tiled(f, ART[T.FRAME_TEX or "wood"], -7, 1)
    f.grainWood:SetAlpha(0.9)
    Skin.Surface(f, T.BODY_TEX or "leather", 0.55, fw, "BACKGROUND", -3)
    Skin.Vignette(f, 46, 0.40, fw)
    -- gilt hairline one unit inside the wood, and the corner brackets on top
    local g = fw + 1
    Layers(f, { { "line", 6, -4, { g, g, g, g }, { T.ORN[1], T.ORN[2], T.ORN[3], 0.45 } } })
    Skin.Corners4(f, 28, 1)      -- (1.6.0) smaller, sitting on the frame, clear of the content
    return f
end

-- A sunken area inside a window, for lists and detail panes.
function Skin.Inset(parent, w, h)
    local f = Shell(nil, parent, w, h)
    Skin.Rounded(f, 6)
    local wood = Skin.Bevel()
    local body, rim = Skin.INSET, (wood and Skin.ROW_EDGE or Skin.LINE)
    f:SetBackdropColor(body[1], body[2], body[3], 0.9)
    f:SetBackdropBorderColor(rim[1], rim[2], rim[3], 1)
    if not wood then return f end
    Skin.Surface(f, Skin.T.BODY_TEX or "leather", 0.40, 2, "BACKGROUND", -3)
    Skin.Vignette(f, 22, 0.30, 2)
    Skin.Flourish(f, 76, 140)
    return f
end

-- A parchment card (same source of inspiration as the window): a soft halo,
-- a darker rim peeking out under the lower edge as if the sheet had some
-- thickness, then the paper itself with a grain and a pale-to-warm wash.
-- SetBackdropBorderColor recolours that rim.
function Skin.Card(parent)
    local f = Shell(nil, parent, nil, nil, true)
    local parts = Layers(f, {
        { "shadow", 16, -8, { -8, -4, -8, -12 }, { 0, 0, 0, 0.45 } },
        { "card", 6, -7, { 0, 2, 0, -2 } },              -- the rim below the sheet
        { "card", 6, -6 },                               -- the sheet
    })
    Skin.Hand(f, parts[3], parts[2])
    local paper, rim = Skin.BEIGE_DEEP, Skin.CARD_EDGE
    f:SetBackdropColor(paper[1], paper[2], paper[3], 1)
    f:SetBackdropBorderColor(rim[1], rim[2], rim[3], 1)
    f.grain = Tiled(f, ART.grain, -4, 3)
    f.fade = Skin.Fill(f, 1, 1, 1, 1, "BORDER")
    f.fade:SetPoint("TOPLEFT", 3, -3)
    f.fade:SetPoint("BOTTOMRIGHT", -3, 3)
    Skin.Gradient(f.fade, { 1, 0.97, 0.88, 0.18 }, { 0.28, 0.20, 0.09, 0.16 })
    return f
end

-- Title text sitting on a window's top edge (kept for older callers).
function Skin.TitlePlaque(parent, text)
    local fs = Skin.Text(parent, "GameFontNormal")
    fs:SetPoint("TOP", 0, -9)
    fs:SetTextColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3])
    fs:SetText(text)
    return nil, fs
end

-- Flat "x": beige on hover, red when pressed.
function Skin.CloseButton(parent, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(20, 20)
    b.bg = Skin.Fill(b, 1, 1, 1, 0, "BACKGROUND")
    b.bg:SetAllPoints()
    b.x = b:CreateFontString(nil, "OVERLAY")
    b.x:SetFont("Fonts\\FRIZQT__.TTF", 13, "")
    b.x:SetPoint("CENTER", 0, 1)
    b.x:SetText("x")
    b.x:SetTextColor(Skin.BEIGE_DIM[1], Skin.BEIGE_DIM[2], Skin.BEIGE_DIM[3])
    b:SetScript("OnEnter", function(self)
        self.bg:SetVertexColor(0.70, 0.20, 0.16, 0.85)
        self.x:SetTextColor(1, 0.95, 0.9)
    end)
    b:SetScript("OnLeave", function(self)
        self.bg:SetVertexColor(1, 1, 1, 0)
        self.x:SetTextColor(Skin.BEIGE_DIM[1], Skin.BEIGE_DIM[2], Skin.BEIGE_DIM[3])
    end)
    b:SetScript("OnClick", onClick)
    if Skin.Bevel() then
        -- Gold & Wine: a small wine-red square with a gold edge
        Skin.Rounded(b, 3)
        b:SetBackdropColor(Skin.RED[1], Skin.RED[2], Skin.RED[3], 1)
        b:SetBackdropBorderColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], 0.9)
        b.x:SetTextColor(1, 0.93, 0.8)
        b:SetScript("OnEnter", function(self)
            self:SetBackdropColor(Skin.RED_HI[1], Skin.RED_HI[2], Skin.RED_HI[3], 1)
        end)
        b:SetScript("OnLeave", function(self)
            self:SetBackdropColor(Skin.RED[1], Skin.RED[2], Skin.RED[3], 1)
        end)
    end
    return b
end

-- Texts made here follow the EN/PT switch (Data/Locale.lua).
-- Item quality colours made for the game's black read dim on our coloured
-- backgrounds: rare blue and epic purple get a lighter shade of their hue
-- (4.5:1 or better on every theme's tiles).
local ON_DARK = { ["0070dd"] = "4da3ff", a335ee = "c27bff" }

-- (1.6.0) Colour discipline: the tabs grew a dozen near-identical greens,
-- reds, golds and greys. Each now folds into one colour with one meaning:
--   good (green), bad (red), label (the theme's gold), secondary (the theme's
--   dim text). Item quality colours, white and separators are left alone.
local CANON = {}
local GOOD, BAD = "6fdc8c", "ff7a6a"
for _, h in ipairs({ "3fe08a", "7fd99a", "7ba884", "40ff40", "4cff66" }) do CANON[h] = GOOD end
for _, h in ipairs({ "db867a", "ff6d6d", "ff6e62", "ff6e5f", "ff6e60", "ff8060", "e8a080", "ff6060", "ff6a5a", "ff5a4d" }) do CANON[h] = BAD end
local LABELS = { "ffd100", "ffd700", "ffcc4d" }
local DIMS = { "9c9c9c", "a09c92", "a09d97", "a09d96", "aaaaaa", "bbbbbb", "c7c7cf", "c8c0b0", "a99b82", "a99b7e", "9c8a66", "c8a060", "888888", "999999" }
function Skin.SetCanonColours(gold, dim)
    for _, h in ipairs(LABELS) do CANON[h] = gold end
    for _, h in ipairs(DIMS) do CANON[h] = dim end
end
local function Brighten(t)
    if type(t) ~= "string" or not t:find("|c", 1, true) then return t end
    return (t:gsub("|c(%x%x)(%x%x%x%x%x%x)", function(a, rgb)
        rgb = rgb:lower()
        local n = CANON[rgb] or ON_DARK[rgb]
        return n and ("|c" .. a .. n) or nil
    end))
end
Skin.Brighten = Brighten

local function Translated(set)
    return function(self, t, ...)
        -- (2.5.7) English text without colour codes is shown as it is: when it
        -- is already the text on screen (refreshes run up to 4 times a second)
        -- there is nothing to do. Nothing is stored per text for this.
        if type(t) == "string" and not (TRM.db and TRM.db.lang == "pt") and not t:find("|c", 1, true)
            and self:GetText() == t then
            return
        end
        if TRM.Translate then t = TRM.Translate(t) end
        return set(self, Brighten(t), ...)
    end
end

function Skin.Text(parent, font, size, justify)
    font = font or "GameFontHighlightSmall"
    local fs = parent:CreateFontString(nil, "OVERLAY", font)
    Skin.Restyle(fs, font, size)
    fs:SetJustifyH(justify or "LEFT")
    -- the game's grey "disabled" text is hard to read on iron: use the
    -- theme's warm secondary colour instead, and a little air between lines
    if font:find("^GameFontDisable") then
        fs:SetTextColor(Skin.BEIGE_DIM[1], Skin.BEIGE_DIM[2], Skin.BEIGE_DIM[3])
    end
    fs:SetSpacing(2)        -- wrapped lines never touch (1.5.6)
    fs.SetText = Translated(fs.SetText)
    return fs
end

-- A one-line text that may be cut with "...": mouse over it to read it all.
-- Only for text that is not inside a clickable row (the hover area takes the mouse).
function Skin.HoverText(fs)
    local f = CreateFrame("Frame", nil, fs:GetParent())
    f:SetAllPoints(fs)
    f:EnableMouse(true)
    f:SetScript("OnEnter", function(self)
        local t = fs:GetText()
        if not t or t == "" then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(t, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    f:SetScript("OnLeave", GameTooltip_Hide)
    return f
end

-- Button: iron with a hairline edge and beige letters; hover warms the edge;
-- selected = a switch that is on: parchment fill, ink letters.
function Skin.Button(parent, label, w, h, onClick, tip)
    local b = CreateFrame("Button", nil, parent, TEMPLATE)
    b:SetSize(w, math.max(h or 20, 18))
    -- a pill (the corners meet in a half circle), or in the bevel style a
    -- squarer tile with a lit top fading down
    local r = Skin.Bevel() and 3 or math.floor(b:GetHeight() / 2)
    Skin.Rounded(b, r)
    b.light = TopLight(b, 0.06)
    if Skin.Bevel() then
        Skin.Surface(b, Skin.T.BODY_TEX or "leather", 0.30, 2, "BACKGROUND", -3)
        -- relief: a gold-lit top hairline and a shadowed bottom one
        b.light:SetVertexColor(1, 0.88, 0.55, 0.28)
        b.shade = Skin.Fill(b, 0, 0, 0, 0.45, "BORDER")
        b.shade:SetHeight(1)
        b.shade:SetPoint("BOTTOMLEFT", 3, 1)
        b.shade:SetPoint("BOTTOMRIGHT", -3, 1)
        b.gloss = Skin.Fill(b, 1, 1, 1, 1, "BORDER")
        b.gloss:SetPoint("TOPLEFT", 2, -2)
        b.gloss:SetPoint("BOTTOMRIGHT", -2, 2)
        Skin.Gradient(b.gloss, { 1, 0.95, 0.8, 0.10 }, { 0, 0, 0, 0.22 })
    end
    b.light:ClearAllPoints()
    b.light:SetPoint("TOPLEFT", r, -1)
    b.light:SetPoint("TOPRIGHT", -r, -1)
    local fs = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    Skin.Restyle(fs, "GameFontNormalSmall")
    fs:SetPoint("LEFT", 6, 0)
    fs:SetPoint("RIGHT", -6, 0)
    fs:SetWordWrap(false)
    b:SetFontString(fs)
    b.text = fs
    b.SetText = Translated(b.SetText)
    b:SetText(label)
    b:SetScript("OnClick", onClick)
    local function paint(self)
        local on, enabled, over = self.selected, self:IsEnabled(), self.over
        if self.SetBackdropColor and Skin.Bevel() then
            -- Gold & Wine: a brown tile with a bronze edge; a switch that is on
            -- keeps its tile but gets a gold edge and gold letters (like the open
            -- tab); wine red is kept for the main action of a screen (SetPrimary)
            local t = Skin.T
            if self.primary then
                local c = (over or on) and Skin.RED_HI or Skin.RED
                self:SetBackdropColor(c[1], c[2], c[3], enabled and 1 or 0.5)
                self:SetBackdropBorderColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], 1)
            elseif on then
                local c = over and t.BTN_HI or t.BTN_SEL
                self:SetBackdropColor(c[1], c[2], c[3], enabled and 1 or 0.5)
                self:SetBackdropBorderColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], 1)
            else
                local t = Skin.T
                local c = over and t.BTN_HI or t.BTN
                self:SetBackdropColor(c[1], c[2], c[3], enabled and 1 or 0.5)
                local e = over and Skin.BEIGE or Skin.BTN_EDGE
                self:SetBackdropBorderColor(e[1], e[2], e[3], 1)
            end
        elseif self.SetBackdropColor then
            if on then
                self:SetBackdropColor(Skin.BEIGE_DEEP[1], Skin.BEIGE_DEEP[2], Skin.BEIGE_DEEP[3], enabled and 1 or 0.5)
                self:SetBackdropBorderColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], 1)
            else
                local c = over and Skin.IRON_3 or Skin.IRON_2
                self:SetBackdropColor(c[1], c[2], c[3], enabled and 1 or 0.5)
                local e = over and Skin.BEIGE or Skin.BTN_EDGE
                self:SetBackdropBorderColor(e[1], e[2], e[3], over and 0.8 or 1)
            end
        end
        if not enabled then
            self.text:SetTextColor(0.62, 0.58, 0.50)   -- (1.9.3) disabled text, readable
        elseif Skin.Bevel() then
            local t = Skin.T
            local c = self.primary and t.BTN_TEXT_ON or (on and Skin.GOLD) or t.BTN_TEXT
            self.text:SetTextColor(c[1], c[2], c[3])
            self.text:SetShadowOffset(1, -1)
            -- lacquer: the red is darker at the top; a plain tile is lit at the top
            if self.gloss then
                if self.primary then
                    Skin.Gradient(self.gloss, { 0, 0, 0, 0.30 }, { 1, 0.25, 0.15, 0.06 })
                else
                    Skin.Gradient(self.gloss, { 1, 0.90, 0.65, 0.12 }, { 0, 0, 0, 0.28 })
                end
            end
        elseif on then
            self.text:SetTextColor(Skin.INK[1], Skin.INK[2], Skin.INK[3])
            self.text:SetShadowOffset(0, 0)
        else
            self.text:SetTextColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3])
            self.text:SetShadowOffset(1, -1)
        end
    end
    b:SetScript("OnEnable", paint)
    b:SetScript("OnDisable", paint)
    b:SetScript("OnMouseDown", function(self) if self:IsEnabled() then self.text:SetPoint("LEFT", 7, -1) end end)
    b:SetScript("OnMouseUp", function(self) self.text:SetPoint("LEFT", 6, 0) end)
    b:SetScript("OnEnter", function(self)
        self.over = true
        paint(self)
        if tip then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText((TRM.Translate or tostring)(tip), 1, 1, 1, 1, true)
            GameTooltip:Show()
        end
    end)
    b:SetScript("OnLeave", function(self)
        self.over = false
        paint(self)
        GameTooltip_Hide()
    end)
    function b:SetSelected(on)
        self.selected = on
        paint(self)
    end
    -- the main action of a screen: wine red in the Gold & Wine theme
    function b:SetPrimary(on)
        self.primary = on and true or nil
        paint(self)
    end
    paint(b)
    return b
end

-- Bar colours that callers pass (gold = the target, red = warning, green =
-- fine) are mapped to the quiet palette, so a list never turns into a
-- traffic light.
local function QuietBarColor(r, g, b, a, strength)
    strength = strength or 1
    if r and r > 0.85 and g and g > 0.6 and b and b < 0.4 then
        return 0.86, 0.76, 0.52, 0.55 * strength          -- gold: the target
    elseif r and r > 0.45 and g and g < 0.3 then
        return 0.78, 0.26, 0.22, 0.50 * strength          -- warnings
    elseif g and r and g > r * 1.4 then
        return 0.38, 0.70, 0.46, 0.38 * strength          -- regen / fine
    end
    return 0.55, 0.53, 0.50, math.min(0.4, (a or 0.2) * 1.4) * strength
end
Skin.QuietBarColor = QuietBarColor

-- Small parts shared by the row, tab and icon makers below.

-- A plain button, sized on whichever sides are given.
local function NewButton(parent, w, h, template)
    local b = CreateFrame("Button", nil, parent, template)
    if w then b:SetWidth(w) end
    if h then b:SetHeight(h) end
    return b
end

-- The faint wash a button shows under the mouse (the client's HIGHLIGHT layer),
-- in colour c at strength a; pad keeps it off a rounded edge.
local function Wash(owner, c, a, pad)
    local t = Skin.Fill(owner, c[1], c[2], c[3], a, "HIGHLIGHT")
    if pad then
        t:SetPoint("TOPLEFT", pad, -pad)
        t:SetPoint("BOTTOMRIGHT", -pad, pad)
    else
        t:SetAllPoints()
    end
    return t
end

-- An icon texture with the game icon's own dark rim trimmed away.
local function TrimmedIcon(owner, layer, size)
    local t = owner:CreateTexture(nil, layer or "ARTWORK")
    t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    if size then t:SetSize(size, size) end
    return t
end

-- A solid plate behind `inner`, one unit larger on every side (the coloured
-- rim around an icon). Untinted it is white, ready for SetVertexColor.
local function Plate(owner, inner, layer, c, a)
    local t = owner:CreateTexture(nil, layer)
    t:SetTexture(FLAT)
    if c then t:SetVertexColor(c[1], c[2], c[3], a or 1) end
    t:SetPoint("TOPLEFT", inner, "TOPLEFT", -1, 1)
    t:SetPoint("BOTTOMRIGHT", inner, "BOTTOMRIGHT", 1, -1)
    return t
end

-- A meter line: a quiet bar filling the row, a brighter cap where the fill
-- stops, a name on the left and a value on the right.
function Skin.BarRow(parent, h)
    local row = NewButton(parent, nil, h or 18)
    local base = Skin.IRON_2
    row.bg = Skin.Fill(row, base[1], base[2], base[3], 0.95)
    row.bg:SetAllPoints()

    local bar = CreateFrame("StatusBar", nil, row)
    bar:SetAllPoints(row)
    bar:SetStatusBarTexture(FLAT)
    bar:SetMinMaxValues(0, 1)
    row.bar = bar

    -- the cap: two units wide, riding the right end of the fill, under the text
    local fillTex = bar:GetStatusBarTexture()
    local cap = bar:CreateTexture(nil, "ARTWORK")
    cap:SetTexture(FLAT)
    cap:SetWidth(2)
    cap:SetPoint("TOP", fillTex, "TOPRIGHT", -1, 0)
    cap:SetPoint("BOTTOM", fillTex, "BOTTOMRIGHT", -1, 0)
    row.tip = cap

    -- whatever colour a caller asks for goes through the quiet palette, and
    -- the cap follows at a stronger alpha
    local paintFill = bar.SetStatusBarColor
    function bar.SetStatusBarColor(self, r, g, b, a)
        local qr, qg, qb, qa = QuietBarColor(r, g, b, a, 0.75)
        paintFill(self, qr, qg, qb, qa)
        if row.tip then row.tip:SetVertexColor(qr, qg, qb, math.min(1, qa * 2.2)) end
    end
    local accent = Skin.ACCENT
    bar:SetStatusBarColor(accent[1], accent[2], accent[3], 0.55)

    local value = Skin.Text(bar, "GameFontHighlightSmall", nil, "RIGHT")
    value:SetPoint("RIGHT", -6, 0)
    local name = Skin.Text(bar, "GameFontHighlightSmall")
    name:SetWordWrap(false)
    name:SetPoint("LEFT", 6, 0)
    name:SetPoint("RIGHT", value, "LEFT", -6, 0)
    row.left, row.right = name, value

    row.hl = Wash(row, Skin.BEIGE, 0.07)
    return row
end

-- Square icon button with a hairline that turns beige on hover.
-- crop = false keeps the whole texture (arrows, UI art); icons are cropped.
function Skin.IconButton(parent, icon, size, tip, onClick, crop)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(size, size)
    b.border = Skin.Fill(b, Skin.LINE[1], Skin.LINE[2], Skin.LINE[3], 1, "BACKGROUND")
    b.border:SetPoint("TOPLEFT", -1, 1)
    b.border:SetPoint("BOTTOMRIGHT", 1, -1)
    b.tex = b:CreateTexture(nil, "ARTWORK")
    b.tex:SetAllPoints()
    if crop ~= false then b.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    if icon then b.tex:SetTexture(icon) end
    b.hl = b:CreateTexture(nil, "HIGHLIGHT")
    b.hl:SetTexture(FLAT)
    b.hl:SetVertexColor(1, 0.95, 0.8, 0.14)
    b.hl:SetAllPoints()
    b:SetScript("OnClick", onClick)
    b:SetScript("OnEnter", function(self)
        self.border:SetVertexColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], 1)
        if self.tip then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(type(self.tip) == "function" and self.tip() or self.tip, 1, 1, 1, 1, true)
            GameTooltip:Show()
        end
    end)
    b:SetScript("OnLeave", function(self)
        local c = self.active and Skin.BEIGE or Skin.LINE
        self.border:SetVertexColor(c[1], c[2], c[3], 1)
        GameTooltip_Hide()
    end)
    b.tip = tip
    function b:SetActive(on)
        self.active = on
        local c = on and Skin.BEIGE or Skin.LINE
        self.border:SetVertexColor(c[1], c[2], c[3], 1)
    end
    return b
end

-- Kept square: this client has no round mask texture.
function Skin.Round(tex)
    return tex
end

local BLACK = { 0, 0, 0 }

-- How a plain-theme tab shows open or shut: open is a parchment strip with ink
-- lettering and a full-colour icon; shut is see-through with dim text and a
-- greyed icon. One shared function, set as each tab's SetSelected.
local function PlainTabSelect(self, on)
    self.selected = on
    local label, ring = self.label, self.ring
    if self.SetBackdropColor then
        local paper, edge, a = Skin.BEIGE_DEEP, Skin.BEIGE, 1
        if not on then paper, edge, a = BLACK, BLACK, 0 end
        self:SetBackdropColor(paper[1], paper[2], paper[3], a)
        self:SetBackdropBorderColor(edge[1], edge[2], edge[3], a)
    end
    local ink, rim = Skin.INK, Skin.LINE
    if on then
        label:SetTextColor(ink[1], ink[2], ink[3])
        ring:SetVertexColor(ink[1], ink[2], ink[3], 1)
        label:SetShadowOffset(0, 0)
    else
        local dim = Skin.BEIGE_DIM
        label:SetTextColor(dim[1] + 0.12, dim[2] + 0.12, dim[3] + 0.1)
        ring:SetVertexColor(rim[1], rim[2], rim[3], 1)
        label:SetShadowOffset(1, -1)
    end
    self.icon:SetDesaturated(not on)
    self.icon:SetAlpha(on and 1 or 0.75)
end

-- The Gold & Wine take on the same: a dark tile that warms up when open, the
-- label in the theme's tab inks, and the metal ring gold (open) or silver.
local function GildedTabSelect(self, on)
    self.selected = on
    local T = Skin.T
    local tile, edge, ink, ring
    if on then
        tile, edge, ink, ring = T.TAB_ON, Skin.BEIGE, T.TAB_TEXT_ON, Skin.BEIGE
        Skin.Gradient(self.glow, { 0.9, 0.7, 0.3, 0.14 }, { 0.5, 0.1, 0.05, 0.10 })
        self.metal:SetVertexColor(1, 1, 1, 1)
    else
        tile, edge, ink, ring = T.TAB, Skin.ROW_EDGE, T.TAB_TEXT, Skin.EDGE
        Skin.Gradient(self.glow, { 1, 0.9, 0.7, 0.04 }, { 0, 0, 0, 0.15 })
        self.metal:SetVertexColor(0.85, 0.85, 0.88, 1)
    end
    self.metal:SetDesaturated(not on)
    self:SetBackdropColor(tile[1], tile[2], tile[3], 1)
    self:SetBackdropBorderColor(edge[1], edge[2], edge[3], 1)
    self.label:SetTextColor(ink[1], ink[2], ink[3])
    self.label:SetShadowOffset(1, -1)
    self.ring:SetVertexColor(ring[1], ring[2], ring[3], 1)
    self.icon:SetDesaturated(false)
    self.icon:SetAlpha(on and 1 or 0.85)
end

-- A sidebar entry: the tab's icon inside a hairline square, its name to the
-- right. Selection is drawn by PlainTabSelect / GildedTabSelect above.
function Skin.Tab(parent, label, icon, w, onClick)
    local b = NewButton(parent, w or 170, 38, TEMPLATE)
    Skin.Rounded(b, 7)
    b:SetScript("OnClick", onClick)

    local line = Skin.LINE
    local ring = Skin.Fill(b, line[1], line[2], line[3], 1, "BORDER")
    ring:SetPoint("LEFT", 7, 0)
    ring:SetSize(26, 26)
    b.ring = ring

    b.icon = TrimmedIcon(b, "ARTWORK", 24)
    b.icon:SetPoint("CENTER", ring, "CENTER", 0, 0)
    if icon then b.icon:SetTexture(icon) end

    local name = Skin.Text(b, "GameFontNormal")
    name:SetText(label)
    name:SetJustifyH("LEFT")
    name:SetWordWrap(false)
    name:SetPoint("LEFT", ring, "RIGHT", 10, 0)
    name:SetPoint("RIGHT", -10, 0)
    b.label = name

    b.hl = Wash(b, Skin.BEIGE, 0.06, 1)

    if not Skin.Bevel() then
        b.SetSelected = PlainTabSelect
        b:SetSelected(false)
        return b
    end
    -- Gold & Wine: a leather tile, a glow layer for the open state, and the
    -- icon cut round inside a metal ring (the hairline square is hidden)
    Skin.Surface(b, Skin.T.BODY_TEX or "leather", 0.45, 3, "BACKGROUND", -3)
    b.glow = Skin.Fill(b, 1, 1, 1, 1, "BORDER")
    b.glow:SetPoint("TOPLEFT", 2, -2)
    b.glow:SetPoint("BOTTOMRIGHT", -2, 2)
    ring:SetAlpha(0)
    -- no round mask on this client: shrink the square icon to sit inside the ring
    local masked = pcall(b.icon.SetMask, b.icon, "Interface\\CharacterFrame\\TempPortraitAlphaMask")
    b.icon:SetSize(masked and 21 or 15, masked and 21 or 15)
    b.metal = b:CreateTexture(nil, "OVERLAY")
    b.metal:SetTexture(ART.ring)
    b.metal:SetSize(31, 31)
    b.metal:SetPoint("CENTER", b.icon, "CENTER", 0, 0)
    b.SetSelected = GildedTabSelect
    b:SetSelected(false)
    return b
end

-- Text colours meant for a dark background, swapped for darker inks that read
-- on parchment (|cff3fe08a green -> deep green, white -> ink, and so on).
-- Every ink here reads at 4.5:1 or better on the parchment (WCAG, small text).
local ON_PAPER = {
    ffffff = "33210f", ["888888"] = "5e4e3b", aaaaaa = "5c4b36", ["999999"] = "5c4b36", ["777777"] = "5e4e3b",
    cfe8d0 = "3d5a3d", c8a060 = "7a4a10", ["3fe08a"] = "105c22", ["40ff40"] = "105c22", ["1eff00"] = "0f5c00",
    ffd100 = "6e4800", ffd700 = "6a5000", c7c7cf = "4f4f57", eda55f = "7a3f14", ff6060 = "a52015", ff6a5a = "a52015",
    ff8060 = "8a3008", ["9d9d9d"] = "4d4d4d", ff5a4d = "a52015", ffffd0 = "33210f",
    ["0070dd"] = "0050a8", a335ee = "7a1fb8", ff8000 = "a85400",
    -- 1.5.6: the brighter greys and reds used on dark get the same inks
    ["9c9c9c"] = "5e4e3b", ["ff6e62"] = "a52015", ["ff6d6d"] = "a52015", ["ff6e5f"] = "a52015",
    ["4da3ff"] = "0050a8", c27bff = "7a1fb8",
}
local function Paper(text)
    if type(text) ~= "string" then return text end
    return (text:gsub("|c(%x%x)(%x%x%x%x%x%x)", function(a, rgb)
        local ink = ON_PAPER[rgb:lower()]
        return "|c" .. a .. (ink or rgb)
    end))
end
Skin.Paper = Paper

-- One text line of an item row: a value pinned 9 units in from the right
-- edge, and a text starting at x that stops 8 units short of it (cut, never
-- wrapped). edge is "TOP" or "BOTTOM", y the offset from that edge.
local function RowLine(row, host, x, edge, y, leftFont, leftRGB, rightFont, rightRGB)
    local right = Skin.Text(host, rightFont, nil, "RIGHT")
    right:SetTextColor(rightRGB[1], rightRGB[2], rightRGB[3])
    right:SetPoint(edge .. "RIGHT", -9, y)
    local left = Skin.Text(host, leftFont)
    left:SetTextColor(leftRGB[1], leftRGB[2], leftRGB[3])
    left:SetWordWrap(false)
    left:SetPoint(edge .. "LEFT", row, edge .. "LEFT", x, y)
    left:SetPoint("RIGHT", right, "LEFT", -8, 0)
    return left, right
end

-- A two-line item row. An iron tile holds the icon (its rim shows the
-- quality), the name with a detail line under it, and on the right the value
-- over the stats. The score is not a fill behind the text but a two-unit
-- parchment line along the bottom edge.
function Skin.ItemRow(parent, h)
    local height = h or 36
    local row = NewButton(parent, nil, height, TEMPLATE)
    Backdrop(row, Skin.IRON_2, 0.97, Skin.ROW_EDGE)
    row.light = TopLight(row, 0.04)
    if Skin.Bevel() then
        -- Gold & Wine: leather, and a gloss that is lighter at the top
        Skin.Surface(row, Skin.T.BODY_TEX or "leather", 0.35, 2, "BACKGROUND", -3)
        local gloss = Skin.Fill(row, 1, 1, 1, 1, "BORDER")
        gloss:SetPoint("TOPLEFT", 2, -2)
        gloss:SetPoint("BOTTOMRIGHT", -2, 2)
        Skin.Gradient(gloss, { 1, 0.85, 0.55, 0.07 }, { 0, 0, 0, 0.25 })
        row.gloss = gloss
    end

    -- the score line, kept clear of the rounded corners
    local bar = CreateFrame("StatusBar", nil, row)
    bar:SetHeight(2)
    bar:SetPoint("BOTTOMLEFT", 5, 1)
    bar:SetPoint("BOTTOMRIGHT", -5, 1)
    bar:SetStatusBarTexture(FLAT)
    bar:SetMinMaxValues(0, 1)
    row.bar = bar
    local paintScore = bar.SetStatusBarColor
    function bar.SetStatusBarColor(self, r, g, b, a)
        local qr, qg, qb, qa = QuietBarColor(r, g, b, a)
        paintScore(self, qr, qg, qb, math.min(1, qa * 1.8))
        if not row.SetBackdropBorderColor then return end
        -- a gold request marks the target item: its row gets a parchment edge
        local edge, ea = Skin.ROW_EDGE, 1
        if r and r > 0.85 and g and g > 0.6 and b and b < 0.4 then edge, ea = Skin.BEIGE, 0.55 end
        row:SetBackdropBorderColor(edge[1], edge[2], edge[3], ea)
    end

    -- icon and texts sit on a layer just above the score line
    local front = CreateFrame("Frame", nil, row)
    row.fg = front
    front:SetAllPoints(row)
    front:SetFrameLevel(bar:GetFrameLevel() + 1)
    local accent = Skin.ACCENT
    bar:SetStatusBarColor(accent[1], accent[2], accent[3], 0.15)

    local side = height - 12
    row.icon = TrimmedIcon(front, "ARTWORK", side)
    row.icon:SetPoint("LEFT", 7, 0)
    row.iconBorder = Plate(front, row.icon, "BORDER")
    local x = 7 + side + 9
    local dim = Skin.BEIGE_DIM
    row.left, row.right = RowLine(row, front, x, "TOP", -5,
        "GameFontHighlight", Skin.TEXT, "GameFontNormal", Skin.GOLD)
    row.sub, row.right2 = RowLine(row, front, x, "BOTTOM", 6,
        "GameFontHighlightSmall", dim, "GameFontHighlightSmall", { dim[1] + 0.1, dim[2] + 0.1, dim[3] + 0.1 })
    -- Wishlist star on the icon's corner, on a dark disc so it reads on any
    -- icon: gold when the item is on your wishlist, a pale outline when not.
    -- Click the star or right-click anywhere on the row to add / remove.
    local star = CreateFrame("Button", nil, front)
    star:SetSize(18, 18)
    star:SetPoint("CENTER", row.icon, "TOPRIGHT", -2, -2)
    star:SetFrameLevel(front:GetFrameLevel() + 3)
    star.disc = star:CreateTexture(nil, "BACKGROUND")
    star.disc:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
    star.disc:SetPoint("TOPLEFT", 1, -1)
    star.disc:SetPoint("BOTTOMRIGHT", -1, 1)
    star.disc:SetVertexColor(0, 0, 0, 0.85)
    star.tex = star:CreateTexture(nil, "OVERLAY")
    star.tex:SetPoint("TOPLEFT", 2, -2)
    star.tex:SetPoint("BOTTOMRIGHT", -2, 2)
    star.tex:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_1")
    star:SetScript("OnClick", function(self)
        if self.id and TRM.Wish then TRM.Wish:Toggle(self.id) end
    end)
    star:SetScript("OnEnter", function(self)
        self:SetScale(1.15)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        local on = TRM.Wish and TRM.Wish:Has(self.id)
        local tr = TRM.Translate or tostring
        GameTooltip:SetText(tr(on and "On your wishlist" or "Add to your wishlist"), 1, 0.85, 0.2)
        GameTooltip:AddLine(tr(on and "Click the star or right-click the row to remove." or "Click the star or right-click the row."), 0.8, 0.8, 0.8)
        GameTooltip:Show()
    end)
    star:SetScript("OnLeave", function(self)
        self:SetScale(1)
        GameTooltip_Hide()
    end)
    star:Hide()
    row.star = star
    function row:SetStar(id)
        if not id or not TRM.Wish then
            self.star:Hide()
            self.star.id = nil
            return
        end
        local on = TRM.Wish:Has(id)
        self.star.id = id
        self.star.tex:SetDesaturated(not on)
        self.star.tex:SetVertexColor(on and 1 or 0.85, on and 1 or 0.85, on and 1 or 0.85)
        self.star.tex:SetAlpha(on and 1 or 0.55)
        self.star.disc:SetAlpha(on and 1 or 0.7)
        self.star:Show()
    end
    -- Right-click a row to star it. A separate mouse-up script, so the
    -- row's own left-click (set by each list) keeps working. A list that uses
    -- right-click for something else sets row.noRightStar (the star still works).
    row:SetScript("OnMouseUp", function(self, button)
        if button == "RightButton" and not self.noRightStar and self.star.id and self.star:IsShown() and TRM.Wish then
            TRM.Wish:Toggle(self.star.id)
            local _, link = TRM.API.GetItemInfo(self.star.id)
            local pt = TRM.db and TRM.db.lang == "pt"
            TRM:Print((TRM.Wish:Has(self.star.id) and (pt and "adicionado à lista de desejos: " or "added to your wishlist: ")
                or (pt and "removido da lista de desejos: " or "removed from your wishlist: "))
                .. (link or ("item " .. self.star.id)))
        end
    end)
    row.hl = Wash(front, Skin.BEIGE, 0.06, 1)
    return row
end

-- Text field with a placeholder, a magnifier glyph drawn from two lines and a
-- clear button. onChange(text) fires on every keystroke (lowercased, trimmed).
function Skin.SearchBox(parent, w, placeholder, onChange, onEnter)
    local box = CreateFrame("EditBox", nil, parent, TEMPLATE)
    box:SetSize(w, 22)
    box:SetAutoFocus(false)
    box:SetFontObject("GameFontHighlightSmall")
    if Skin.OwnFonts() then box:SetFont(Skin.FONT_BODY, 12, "") end
    box:SetTextInsets(22, 20, 0, 0)
    box:SetMaxLetters(60)
    if box.SetBackdrop then
        Skin.Rounded(box, 6)
        box:SetBackdropColor(Skin.FIELD[1], Skin.FIELD[2], Skin.FIELD[3], 0.95)
        box:SetBackdropBorderColor(Skin.FIELD_EDGE[1], Skin.FIELD_EDGE[2], Skin.FIELD_EDGE[3], 1)
    end
    -- the game's own magnifier icon, tinted beige
    local lens = box:CreateTexture(nil, "OVERLAY")
    lens:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
    lens:SetSize(14, 14)
    lens:SetPoint("LEFT", 6, -1)
    lens:SetVertexColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], 0.85)
    box.hint = box:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    box.hint:SetPoint("LEFT", 22, 0)
    box.hint:SetText(placeholder or "Search")
    local clear = CreateFrame("Button", nil, box)
    clear:SetSize(16, 16)
    clear:SetPoint("RIGHT", -4, 0)
    clear.t = clear:CreateFontString(nil, "OVERLAY")
    clear.t:SetFont("Fonts\\FRIZQT__.TTF", 11, "")
    clear.t:SetPoint("CENTER", 0, 1)
    clear.t:SetText("x")
    clear.t:SetTextColor(Skin.BEIGE_DIM[1], Skin.BEIGE_DIM[2], Skin.BEIGE_DIM[3])
    clear:SetScript("OnClick", function() box:SetText("") box:ClearFocus() end)
    clear:Hide()
    box.clear = clear
    box:SetScript("OnEscapePressed", function(self) self:SetText("") self:ClearFocus() end)
    box:SetScript("OnEnterPressed", function(self)
        if onEnter then onEnter(self) end
        self:ClearFocus()
    end)
    box:SetScript("OnEditFocusGained", function(self)
        if self.SetBackdropBorderColor then self:SetBackdropBorderColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], 1) end
    end)
    box:SetScript("OnEditFocusLost", function(self)
        if self.SetBackdropBorderColor then self:SetBackdropBorderColor(Skin.FIELD_EDGE[1], Skin.FIELD_EDGE[2], Skin.FIELD_EDGE[3], 1) end
    end)
    box:SetScript("OnTextChanged", function(self)
        local t = strtrim(self:GetText() or ""):lower()
        self.hint:SetShown(t == "" and not self:HasFocus())
        self.clear:SetShown(t ~= "")
        if onChange then onChange(t, self) end
    end)
    box:HookScript("OnEditFocusGained", function(self) self.hint:Hide() end)
    box:HookScript("OnEditFocusLost", function(self) self.hint:SetShown((self:GetText() or "") == "") end)
    return box
end

-- Shared Select for every segmented control: light the button whose key matches.
local function SegmentSelect(self, key)
    local list = self.buttons
    for i = 1, #list do list[i]:SetSelected(list[i].key == key) end
end

-- A strip of toggle buttons side by side (a segmented control).
-- defs = { {key, label, tip}, ... }; picking one calls onPick(key).
function Skin.Segmented(parent, defs, w, onPick)
    local seg = CreateFrame("Frame", nil, parent)
    local step = w + 2      -- two units apart, so every button keeps its round corners
    local list = {}
    for i, d in ipairs(defs) do
        local b = Skin.Button(seg, d[2], w, 20, function() onPick(d[1]) end, d[3])
        b.key = d[1]
        b:SetPoint("LEFT", (i - 1) * step, 0)
        list[i] = b
    end
    seg.buttons = list
    seg.Select = SegmentSelect
    seg:SetSize(#list * step - 2, 20)
    return seg
end

-- A bare square icon: the picture with the game icon's rim trimmed off, on a
-- black plate one unit wider all round. Callers recolour .border (quality,
-- "on") and set the picture and the scripts themselves.
function Skin.Icon(parent, size)
    local b = NewButton(parent, size, size)
    b.tex = TrimmedIcon(b, "ARTWORK")
    b.tex:SetAllPoints(b)
    b.border = Plate(b, b, "BACKGROUND", BLACK, 1)
    return b
end

-------------------------------------------------------------------------------
-- Skin.List(parent, rowH, numRows, makeRow, fill): a window onto a long array.
-- A pool of row frames (made by makeRow(list), painted by fill(row, item,
-- index)) shows list.items from list.offset + 1 on. The pool grows with the
-- list's height and never shrinks. The wheel scrolls (Shift: a page), a 2-unit
-- bar on the right shows where you are, list.footer says which rows show.
-- Callers lay out around the 4-unit gap between rows and the 5-unit right margin.
-------------------------------------------------------------------------------
do
    local ROW_GAP, RIGHT_MARGIN = 4, 5
    local NOTCH, KNOB_MIN = 3, 12
    local NOTHING = {}

    local function Say(en, pt)
        return (TRM.db and TRM.db.lang == "pt") and pt or en
    end

    -- make pool rows until there are `want` of them
    local function Grow(list, want)
        local pool = list.rowPool
        for i = #pool + 1, want do
            local row = list.makeRowFn(list)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -(i - 1) * list.rowStep)
            row:SetPoint("RIGHT", list, "RIGHT", -RIGHT_MARGIN, 0)
            if (row:GetHeight() or 0) <= 0 then row:SetHeight(list.rowStep - ROW_GAP) end
            row:Hide()
            pool[i] = row
        end
    end

    local function Repaint(list)
        local data = list.items or NOTHING
        local total, visible = #data, list.numRows
        local lastStart = total - visible
        if lastStart < 0 then lastStart = 0 end
        local first = list.offset or 0
        if first > lastStart then first = lastStart end
        if first < 0 then first = 0 end
        list.offset = first

        local pool = list.rowPool
        for i = 1, #pool do
            local row, at = pool[i], first + i
            if i <= visible and at <= total then
                list.fillFn(row, data[at], at)
                row:Show()
            else
                row:Hide()
            end
        end

        local h = list:GetHeight() or 0
        if total > visible and h > 0 then
            local knobH = h * visible / total
            if knobH < KNOB_MIN then knobH = KNOB_MIN end
            list.knob:SetHeight(knobH)
            list.knob:ClearAllPoints()
            list.knob:SetPoint("TOPRIGHT", list, "TOPRIGHT", 0, -(h - knobH) * first / lastStart)
            list.groove:Show()
            list.knob:Show()
            local upTo = first + visible
            if upTo > total then upTo = total end
            list.footer:SetText(string.format(Say("rows %d-%d / %d", "linhas %d-%d / %d"), first + 1, upTo, total))
        else
            list.groove:Hide()
            list.knob:Hide()
            list.footer:SetText("")
        end
    end

    local function OnResize(list)
        local fit = math.floor(((list:GetHeight() or 0) + ROW_GAP) / list.rowStep)
        if fit < 1 then fit = 1 end
        if fit ~= list.numRows then
            list.numRows = fit
            Grow(list, fit)
        end
        list:Refresh()
    end

    local function OnWheel(list, delta)
        local stride = IsShiftKeyDown() and list.numRows or NOTCH
        list.offset = (list.offset or 0) - delta * stride
        list:Refresh()
    end

    function Skin.List(parent, rowH, numRows, makeRow, fill)
        local list = CreateFrame("Frame", nil, parent)
        list.rowStep = rowH + ROW_GAP
        list.makeRowFn, list.fillFn = makeRow, fill
        list.rowPool = {}
        list.items, list.offset, list.numRows = {}, 0, numRows
        list.Refresh = Repaint

        list.groove = Skin.Fill(list, 1, 1, 1, 0.05, "BACKGROUND")
        list.groove:SetWidth(2)
        list.groove:SetPoint("TOPRIGHT", list, "TOPRIGHT", 0, 0)
        list.groove:SetPoint("BOTTOMRIGHT", list, "BOTTOMRIGHT", 0, 0)
        list.groove:Hide()
        list.knob = Skin.Fill(list, Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], 0.55, "ARTWORK")
        list.knob:SetWidth(2)
        list.knob:Hide()

        list.footer = Skin.Text(list, "GameFontDisableSmall", nil, "RIGHT")
        list.footer:SetPoint("BOTTOMRIGHT", list, "BOTTOMRIGHT", 0, -14)

        Grow(list, numRows)
        list:EnableMouseWheel(true)
        list:SetScript("OnMouseWheel", OnWheel)
        list:SetScript("OnSizeChanged", OnResize)
        return list
    end
end

-------------------------------------------------------------------------------
-- (2.5.0) Layout system: one set of page measures and a few building blocks
-- that every tab uses, so margins, headers, toolbars, type and empty states
-- match across the Companion. docs/LAYOUT.md says how each tab uses them.
--
-- The page frame (UI/Book.lua) already sits 12 px right of the sidebar rule
-- and about 11 px inside the wood frame, so a page's content starts at its
-- own x = 0 (no second margin). The smallest page is 834 x 584.
-- Everything below only adds to Skin: no older helper changed.
-------------------------------------------------------------------------------
Skin.PAD = 12           -- inner padding of a Section or card; loose text inside a box
Skin.PAD_S = 8          -- inner padding of a dense strip (a stats row)
Skin.GAP = 8            -- between sibling controls, columns and stacked sections
Skin.GAP_S = 4          -- inside one group: a label and its control, list rows
Skin.GAP_L = 16         -- between two groups on a toolbar, title to subtitle
Skin.ROW = 22           -- control height: buttons, search boxes, segmented
Skin.ROW_S = 20         -- a control inside a list row or a section's title band
Skin.LINE_H = 16        -- one line of small text in a stack
Skin.HEADER_H = 28      -- the page header band; its hairline is at the band's foot
Skin.CONTENT_TOP = -(Skin.HEADER_H + Skin.GAP)    -- -36: where content starts under a page header
Skin.SECTION_HEAD = 28  -- a titled Section's title band
Skin.EMPTY_W = 440      -- the widest an empty state's text runs
Skin.TITLE_SIZE = 17    -- page title (TitleFont)
Skin.NUMBER_SIZE = 22   -- a headline number

local function LL(en, pt)
    if TRM.db and TRM.db.lang == "pt" and pt then return pt end
    return en
end

-- Type roles: one font object and one colour per job, so the same job reads
-- the same on every tab. Skin.RoleText(parent, role, justify):
--   title    page title, TitleFont 17, theme accent        (one per page)
--   section  a section's title, 13 px bold, gold
--   label    toolbar group label, column header, 11-12 px, gold
--   body     main text, 13 px
--   small    dense text, 11 px
--   meta     secondary text, 11 px, the theme's dim text (still >= 4.5:1)
--   hint     click hints and notes, 11 px, dim
--   number   a headline number, 22 px
local ROLES = {
    title = { "GameFontNormal", "BEIGE", "title" },
    section = { "GameFontNormal", "GOLD" },
    label = { "GameFontNormalSmall", "GOLD" },
    body = { "GameFontHighlight", "TEXT" },
    small = { "GameFontHighlightSmall", "TEXT" },
    meta = { "GameFontHighlightSmall", "BEIGE_DIM" },
    hint = { "GameFontDisableSmall", "BEIGE_DIM" },
    number = { "GameFontHighlightLarge", "TEXT", "number" },
}
Skin.ROLES = ROLES

function Skin.RoleText(parent, role, justify)
    local r = ROLES[role] or ROLES.body
    local fs = Skin.Text(parent, r[1], nil, justify)
    if r[3] == "title" then
        Skin.TitleFont(fs, Skin.TITLE_SIZE)
        fs:SetShadowOffset(1, -1)
    elseif r[3] == "number" then
        fs:SetFont("Fonts\\ARIALN.TTF", Skin.NUMBER_SIZE, "")
    elseif role == "section" and Skin.OwnFonts() then
        -- a section title is bold, not only gold: hierarchy never by colour alone
        local _, size, flags = fs:GetFont()
        fs:SetFont(Skin.FONT_BOLD, size or 13, flags or "")
    end
    local c = Skin[r[2]]
    fs:SetTextColor(c[1], c[2], c[3])
    fs.role = role
    return fs
end

-- The width a font string's text needs (the unbounded width: a label already
-- cut short to its box still reads its full length).
function Skin.TextWidth(fs)
    if not fs then return 0 end
    if fs.GetUnboundedStringWidth then return fs:GetUnboundedStringWidth() or 0 end
    return fs:GetStringWidth() or 0
end

-- A Skin.Button as wide as its label (Portuguese runs longer), at least minW,
-- at most maxW. Returns the width.
function Skin.FitButton(b, minW, maxW)
    local w = math.max(minW or 0, math.ceil(Skin.TextWidth(b.text)) + 18)
    if maxW and w > maxW then w = maxW end
    b:SetWidth(w)
    return w
end

-- A Skin.Segmented with each part fitted to its label. Returns the width.
function Skin.FitSegmented(seg, minW, h)
    local x = 0
    for _, b in ipairs(seg.buttons or {}) do
        if h then b:SetHeight(h) end
        local w = Skin.FitButton(b, minW)
        b:ClearAllPoints()
        b:SetPoint("LEFT", seg, "LEFT", x, 0)
        x = x + w + 2
    end
    seg:SetSize(math.max(1, x - 2), h or seg:GetHeight() or Skin.ROW_S)
    return seg:GetWidth()
end

-- What kind of control this is, for fitting: a Skin.Button, a Skin.Segmented
-- or anything else (kept at its own width).
local function FitKind(o)
    if o.buttons and o.Select then return "seg" end
    if o.text and o.SetSelected and o.SetPrimary then return "button" end
    return nil
end

-- Calls fn when a fitted control's text changes width (a Refresh that swaps
-- "Show" / "Hide"), so its row lays out again. Once per control.
local function WatchText(o, fn)
    local target = o
    if o.buttons and o.Select then target = nil end    -- a segmented control keeps its labels
    if not target or not target.text then return end
    if target.layoutHooks then
        target.layoutHooks[#target.layoutHooks + 1] = fn
        return
    end
    target.layoutHooks = { fn }
    target.fitTextW = math.ceil(Skin.TextWidth(target.text))
    local set = target.SetText
    target.SetText = function(self, ...)
        set(self, ...)
        local w = math.ceil(Skin.TextWidth(self.text))
        if w ~= self.fitTextW then
            self.fitTextW = w
            for _, f in ipairs(self.layoutHooks) do f() end
        end
    end
end

-- Calls fn when a control is shown or hidden (the row closes the gap).
local function WatchShown(o, fn)
    o:HookScript("OnShow", fn)
    o:HookScript("OnHide", fn)
end

-------------------------------------------------------------------------------
-- Page header: the page title on the left, an optional one-line dim subtitle
-- after it (cut with "..." when long: hover reads it), up to three action
-- buttons on the right, a hairline under the band and a short gold accent
-- under the title.
--   local h = Skin.PageHeader(page, "Pulls", "Lutas", function() return text end)
--   h:AddAction(btn [, minW])   right to left, GAP apart, fitted to their text
--   h:SetTitle(en, pt)  h:SetSubtitle(text)  h:Refresh() (runs the subtitle function)
--   h.bottom = Skin.CONTENT_TOP (-36): the y where the content starts
-------------------------------------------------------------------------------
function Skin.PageHeader(page, titleEN, titlePT, subtitle)
    local h = CreateFrame("Frame", nil, page)
    h:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
    h:SetPoint("TOPRIGHT", page, "TOPRIGHT", 0, 0)
    h:SetHeight(Skin.HEADER_H)
    h.bottom = Skin.CONTENT_TOP
    h.title = Skin.RoleText(h, "title")
    h.title:SetPoint("LEFT", h, "LEFT", 0, 1)
    h.title:SetWordWrap(false)
    h.sub = Skin.RoleText(h, "meta")
    h.sub:SetWordWrap(false)
    h.subHover = Skin.HoverText(h.sub)
    h.rule = Skin.Hairline(h, Skin.LINE, 1)
    h.rule:SetPoint("BOTTOMLEFT", h, "BOTTOMLEFT", 0, 0)
    h.rule:SetPoint("BOTTOMRIGHT", h, "BOTTOMRIGHT", 0, 0)
    h.accent = Skin.Hairline(h, Skin.BEIGE, 0.6, "OVERLAY")
    h.accent:SetPoint("BOTTOMLEFT", h, "BOTTOMLEFT", 0, 0)
    h.actions = {}
    h.subtitle = subtitle

    function h:Layout()
        local prev
        for _, b in ipairs(self.actions) do
            if b:IsShown() then
                b:ClearAllPoints()
                if prev then
                    b:SetPoint("RIGHT", prev, "LEFT", -Skin.GAP, 0)
                else
                    b:SetPoint("RIGHT", self, "RIGHT", 0, 0)
                end
                prev = b
            end
        end
        self.sub:ClearAllPoints()
        self.sub:SetPoint("LEFT", self.title, "RIGHT", Skin.GAP_L, -1)
        if prev then
            self.sub:SetPoint("RIGHT", prev, "LEFT", -Skin.GAP_L, 0)
        else
            self.sub:SetPoint("RIGHT", self, "RIGHT", 0, 0)
        end
        self.accent:SetWidth(math.max(24, math.ceil(Skin.TextWidth(self.title)) + 8))
    end
    function h:SetTitle(en, pt)
        self.title:SetText(LL(en, pt))
        self:Layout()
    end
    function h:SetSubtitle(text)
        self.sub:SetText(text or "")
    end
    function h:Refresh()
        local s = self.subtitle
        if type(s) == "function" then s = s() end
        if type(s) == "string" then self.sub:SetText(s) end
    end
    function h:AddAction(b, minW)
        self.actions[#self.actions + 1] = b
        b:SetHeight(Skin.ROW)
        local kind = FitKind(b)
        local function refit()
            if kind == "button" then Skin.FitButton(b, minW or 60, 260)
            elseif kind == "seg" then Skin.FitSegmented(b, minW, Skin.ROW) end
            self:Layout()
        end
        refit()
        WatchText(b, refit)
        WatchShown(b, function() self:Layout() end)
        return b
    end
    h:SetTitle(titleEN or "", titlePT)
    h:Refresh()
    return h
end

-------------------------------------------------------------------------------
-- Toolbar: one row of controls (ROW high) across the parent, left to right,
-- GAP apart; a group label sits GAP_S before its controls; Spacer() opens a
-- wider gap between groups; AddRight() fills from the right edge. Buttons and
-- segmented controls are fitted to their text (PT included); a flex control
-- (a search box) takes the room left over. If the row is still too wide the
-- fitted buttons shrink evenly (their text is cut) - keep to the limits in
-- docs/LAYOUT.md so that never happens.
--   local tb = Skin.Toolbar(page, header)     -- or a y offset, or another toolbar
--   tb:Label("Sort", "Ordem")  tb:Add(seg)  tb:Spacer()  tb:Add(box, { flex = true, min = 160 })
--   tb:AddRight(btn)  tb:Layout()   tb.bottom: the y under it (with GAP)
-- anchorBelow: anything with .bottom (a page header, a toolbar) or a number
-- (y from the parent's top); any other frame: the toolbar sits GAP below it.
-------------------------------------------------------------------------------
function Skin.Toolbar(parent, anchorBelow)
    local tb = CreateFrame("Frame", nil, parent)
    local top
    if type(anchorBelow) == "number" then
        top = anchorBelow
    elseif type(anchorBelow) == "table" and anchorBelow.bottom then
        top = anchorBelow.bottom
    end
    if top then
        tb:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, top)
        tb:SetPoint("TOPRIGHT", parent, "TOPRIGHT", 0, top)
        tb.top = top
        tb.bottom = top - Skin.ROW - Skin.GAP
    elseif type(anchorBelow) == "table" then
        tb:SetPoint("TOPLEFT", anchorBelow, "BOTTOMLEFT", 0, -Skin.GAP)
        tb:SetPoint("TOPRIGHT", anchorBelow, "BOTTOMRIGHT", 0, -Skin.GAP)
    else
        tb:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
        tb:SetPoint("TOPRIGHT", parent, "TOPRIGHT", 0, 0)
        tb.top = 0
        tb.bottom = -Skin.ROW - Skin.GAP
    end
    tb:SetHeight(Skin.ROW)
    tb.left, tb.right = {}, {}

    local function Item(list, obj, kind, opts)
        opts = opts or {}
        local it = { obj = obj, kind = kind, min = opts.min, flex = opts.flex, fit = (kind == "control" and not opts.fixed) and FitKind(obj) or nil }
        list[#list + 1] = it
        if kind == "control" then
            if it.fit == "button" then obj:SetHeight(Skin.ROW) end
            WatchText(obj, function() tb:Layout() end)
            WatchShown(obj, function() tb:Layout() end)
        end
        tb:Layout()
        return obj
    end
    function tb:Label(en, pt)
        local fs = Skin.RoleText(self, "label")
        fs:SetWordWrap(false)
        fs:SetText(LL(en, pt))
        return Item(self.left, fs, "label")
    end
    function tb:Add(control, opts) return Item(self.left, control, "control", opts) end
    function tb:AddRight(control, opts) return Item(self.right, control, "control", opts) end
    function tb:Spacer(px)
        self.left[#self.left + 1] = { kind = "spacer", w = px or Skin.GAP_L }
        self:Layout()
    end

    -- natural width of an item (fits buttons as a side effect)
    local function Natural(it)
        if it.kind == "spacer" then return it.w end
        local o = it.obj
        if it.kind == "label" then return math.ceil(Skin.TextWidth(o)) end
        if it.flex then return it.min or 120 end
        if it.fit == "button" then return Skin.FitButton(o, it.min or 48) end
        if it.fit == "seg" then return Skin.FitSegmented(o, it.min, Skin.ROW) end
        return math.max(it.min or 0, math.floor((o:GetWidth() or 0) + 0.5))
    end
    local function Shown(it)
        return it.kind == "spacer" or it.obj:IsShown()
    end
    -- widths and the gaps between them, for one side
    local function Measure(list)
        local total, prevKind, n, ws = 0, nil, 0, {}
        for i, it in ipairs(list) do
            if Shown(it) then
                local w = Natural(it)
                ws[i] = w
                if it.kind ~= "spacer" and prevKind and prevKind ~= "spacer" then
                    total = total + (prevKind == "label" and Skin.GAP_S or Skin.GAP)
                end
                total = total + w
                prevKind = it.kind
                n = n + 1
            end
        end
        return total, ws, n
    end

    function tb:Layout()
        if self.inLayout then return end
        self.inLayout = true
        local W = self:GetWidth() or 0
        if W < 10 then W = 834 end           -- not sized yet: the smallest page
        local lw, lws, ln = Measure(self.left)
        local rw, rws, rn = Measure(self.right)
        local free = W - lw - rw - ((ln > 0 and rn > 0) and Skin.GAP or 0)
        -- flex controls share the room left over
        local flex = 0
        for _, it in ipairs(self.left) do if it.flex and Shown(it) then flex = flex + 1 end end
        for _, it in ipairs(self.right) do if it.flex and Shown(it) then flex = flex + 1 end end
        local extra = (flex > 0 and free > 0) and math.floor(free / flex) or 0
        -- still too wide: fitted buttons shrink evenly (never below 36 px)
        local k = 1
        if free < 0 then
            local fitted = 0
            for _, list in ipairs({ self.left, self.right }) do
                for _, it in ipairs(list) do
                    if it.fit == "button" and Shown(it) then fitted = fitted + it.obj:GetWidth() end
                end
            end
            if fitted > 0 then k = math.max(0.5, (fitted + free) / fitted) end
        end
        local function Place(list, ws, fromRight)
            local x, prevKind = 0, nil
            for i, it in ipairs(list) do
                if Shown(it) then
                    local w = ws[i]
                    if it.flex then w = w + extra end
                    if it.fit == "button" and k < 1 then w = math.max(36, math.floor(w * k)) end
                    if it.kind ~= "spacer" and prevKind and prevKind ~= "spacer" then
                        x = x + (prevKind == "label" and Skin.GAP_S or Skin.GAP)
                    end
                    if it.kind ~= "spacer" then
                        local o = it.obj
                        if it.flex or (it.fit == "button" and k < 1) then o:SetWidth(w) end
                        o:ClearAllPoints()
                        if fromRight then
                            o:SetPoint("RIGHT", self, "RIGHT", -x, 0)
                        else
                            o:SetPoint("LEFT", self, "LEFT", x, 0)
                        end
                    end
                    x = x + w
                    prevKind = it.kind
                end
            end
        end
        Place(self.left, lws, false)
        Place(self.right, rws, true)
        self.inLayout = nil
    end
    tb:SetScript("OnSizeChanged", function(self) self:Layout() end)
    return tb
end

-------------------------------------------------------------------------------
-- Section: a framed card (the Inset look) with a small gold title on the
-- left of a title band, an optional dim note (a count) and up to two small
-- action buttons on its right, and s.content: the area inside, PAD from the
-- edges. With no title, the content starts PAD from the top.
--   local s = Skin.Section(page, "Fights", "Lutas" [, { flourish = true, padBottom = n }])
--   s:SetPoint(...)  s:SetTitle(en, pt)  s:SetNote(text)  s:AddAction(btn)
--   s:TakeFooter(list)  -- a Skin.List's "1-12 of 40" moves into the title band
-------------------------------------------------------------------------------
function Skin.Section(parent, titleEN, titlePT, opts)
    opts = opts or {}
    local s = Skin.Inset(parent)
    -- the gilded flourish hangs above the top edge: only where asked (it
    -- would sit on the toolbar above a section)
    if s.flourish and not opts.flourish then s.flourish:SetAlpha(0) end
    local titled = titleEN ~= nil
    s.headH = titled and Skin.SECTION_HEAD or Skin.PAD
    local mid = -Skin.SECTION_HEAD / 2
    s.title = Skin.RoleText(s, "section")
    s.title:SetPoint("LEFT", s, "TOPLEFT", Skin.PAD, mid)
    s.title:SetWordWrap(false)
    s.title:SetShown(titled)
    s.note = Skin.RoleText(s, "meta", "RIGHT")
    s.note:SetWordWrap(false)
    s.noteHover = Skin.HoverText(s.note)
    s.actions = {}
    s.content = CreateFrame("Frame", nil, s)
    s.content:SetPoint("TOPLEFT", s, "TOPLEFT", Skin.PAD, -s.headH)
    s.content:SetPoint("BOTTOMRIGHT", s, "BOTTOMRIGHT", -Skin.PAD, opts.padBottom or Skin.PAD)

    function s:Layout()
        local prev
        for _, b in ipairs(self.actions) do
            if b:IsShown() then
                b:ClearAllPoints()
                if prev then
                    b:SetPoint("RIGHT", prev, "LEFT", -Skin.GAP_S, 0)
                else
                    b:SetPoint("RIGHT", self, "TOPRIGHT", -Skin.PAD, mid)
                end
                prev = b
            end
        end
        if self.footerList then
            local f = self.footerList.footer
            f:ClearAllPoints()
            if prev then
                f:SetPoint("RIGHT", prev, "LEFT", -Skin.GAP, 0)
            else
                f:SetPoint("RIGHT", self, "TOPRIGHT", -Skin.PAD, mid)
            end
            prev = f
        end
        self.note:ClearAllPoints()
        if prev then
            self.note:SetPoint("RIGHT", prev, "LEFT", -Skin.GAP, 0)
        else
            self.note:SetPoint("RIGHT", self, "TOPRIGHT", -Skin.PAD, mid)
        end
        if self.title:IsShown() then
            self.note:SetPoint("LEFT", self.title, "RIGHT", Skin.GAP_L, 0)
        else
            self.note:SetPoint("LEFT", self, "TOPLEFT", Skin.PAD, mid)
        end
    end
    function s:SetTitle(en, pt)
        self.title:SetText(LL(en, pt))
        self:Layout()
    end
    function s:SetNote(text)
        self.note:SetText(text or "")
    end
    function s:AddAction(b, minW)
        self.actions[#self.actions + 1] = b
        b:SetHeight(Skin.ROW_S)
        local kind = FitKind(b)
        local function refit()
            if kind == "button" then Skin.FitButton(b, minW or 48, 200)
            elseif kind == "seg" then Skin.FitSegmented(b, minW, Skin.ROW_S) end
            self:Layout()
        end
        refit()
        WatchText(b, refit)
        WatchShown(b, function() self:Layout() end)
        return b
    end
    function s:TakeFooter(list)
        self.footerList = list
        list.footer:SetParent(self)
        self:Layout()
    end
    if titled then s:SetTitle(titleEN, titlePT) else s:Layout() end
    return s
end

-------------------------------------------------------------------------------
-- Columns: split a width into fixed and flexible columns, so a header and its
-- list rows (or the page's panes) line up. spec: numbers are fixed widths,
-- "*" is a flexible column (or { flex = 2, min = 120 }); spec.gap (GAP),
-- spec.inset (0) on both sides, spec.width: the width to assume before the
-- parent has one (834).
--   local cols = Skin.Columns(page, { 300, "*", gap = 12 })
--   cols:Place(frame, 1, -36, 0)        -- TOPLEFT at column 1, y -36; bottom 0 from the foot
--   cols:Place(frame, 1, -36, 0, 2)     -- spans columns 1 to 2
--   cols:X(i)  cols:W(i)  cols:R(i)     -- left x, width, distance from the right edge
-- With a parent, placed frames follow its width. With parent nil it is pure
-- math: cols:Layout(rowWidth) then read X / W / R (list rows).
-------------------------------------------------------------------------------
function Skin.Columns(parent, spec)
    local c = { parent = parent, gap = spec.gap or Skin.GAP, inset = spec.inset or 0,
        fallback = spec.width or 834, cols = {}, placed = {}, total = 0 }
    for i, v in ipairs(spec) do
        if type(v) == "number" then
            c.cols[i] = { fixed = v }
        elseif type(v) == "table" then
            c.cols[i] = { fixed = v.w, flex = (not v.w) and (v.flex or 1) or nil, min = v.min }
        else
            c.cols[i] = { flex = 1 }
        end
    end
    function c:Layout(total)
        total = total or (self.parent and self.parent:GetWidth()) or 0
        if total < 10 then total = self.fallback end
        self.total = total
        local n, fixed, weight = #self.cols, 0, 0
        for _, col in ipairs(self.cols) do
            if col.flex then weight = weight + col.flex else fixed = fixed + (col.fixed or 0) end
        end
        local free = total - 2 * self.inset - fixed - math.max(0, n - 1) * self.gap
        local used, last = 0, nil
        for _, col in ipairs(self.cols) do
            if col.flex then
                col.w = math.max(col.min or 0, math.floor(free * col.flex / weight))
                used = used + col.w
                last = col
            else
                col.w = col.fixed or 0
            end
        end
        if last and free - used > 0 then last.w = last.w + (free - used) end     -- rounding
        local x = self.inset
        for _, col in ipairs(self.cols) do
            col.x = x
            col.r = total - x - col.w
            x = x + col.w + self.gap
        end
        if self.parent then
            for _, p in ipairs(self.placed) do self:Apply(p) end
        end
        return self
    end
    function c:X(i) return self.cols[i] and self.cols[i].x or 0 end
    function c:W(i) return self.cols[i] and self.cols[i].w or 0 end
    function c:R(i) return self.cols[i] and self.cols[i].r or 0 end
    function c:Apply(p)
        local a, b = self.cols[p.i], self.cols[p.last or p.i]
        if not (a and b) then return end
        local r = p.region
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", self.parent, "TOPLEFT", a.x, p.top or 0)
        if p.bottom then r:SetPoint("BOTTOMLEFT", self.parent, "BOTTOMLEFT", a.x, p.bottom) end
        r:SetWidth(b.x + b.w - a.x)
    end
    function c:Place(region, i, top, bottom, last)
        local p = { region = region, i = i, top = top, bottom = bottom, last = last }
        self.placed[#self.placed + 1] = p
        if self.parent then self:Apply(p) end
        return region
    end
    if parent then
        -- its own watcher: a tab's SetScript("OnSizeChanged") can't drop it
        local w = CreateFrame("Frame", nil, parent)
        w:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
        w:SetPoint("TOPRIGHT", parent, "TOPRIGHT", 0, 0)
        w:SetHeight(1)
        w:SetScript("OnSizeChanged", function(_, width) c:Layout(width) end)
        c.watcher = w
    end
    c:Layout()
    return c
end

-------------------------------------------------------------------------------
-- Empty state: centred in its parent, an optional icon, a gold title, a dim
-- text that says what goes here and how to get it, and up to three buttons
-- (the first may be the page's primary action).
--   local e = Skin.EmptyState(list, "No fights saved yet.", "Nenhuma luta...", {
--       { "Open Dungeons", "Abrir Masmorras", function() ... end, "tip en", "tip pt", primary = true } })
--   e:SetTitle(en, pt)  e:Set(textEN, textPT)  e:SetIcon(texture)  e:SetShown(v)
-------------------------------------------------------------------------------
function Skin.EmptyState(parent, textEN, textPT, buttons)
    local e = CreateFrame("Frame", nil, parent)
    e:SetPoint("CENTER", parent, "CENTER", 0, 0)
    e:SetSize(Skin.EMPTY_W, 40)
    e.icon = e:CreateTexture(nil, "ARTWORK")
    e.icon:SetSize(32, 32)
    e.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    e.icon:Hide()
    e.title = Skin.RoleText(e, "section", "CENTER")
    e.text = Skin.RoleText(e, "body", "CENTER")
    e.text:SetTextColor(Skin.BEIGE_DIM[1], Skin.BEIGE_DIM[2], Skin.BEIGE_DIM[3])
    e.text:SetWordWrap(true)
    e.buttons = {}
    for i, d in ipairs(buttons or {}) do
        local b = Skin.Button(e, LL(d[1], d[2]), 80, Skin.ROW, d[3], d[4] and LL(d[4], d[5]) or nil)
        if d.primary then b:SetPrimary(true) end
        e.buttons[i] = b
    end
    function e:Relayout()
        local pw = parent:GetWidth() or 0
        local w = (pw > 10) and math.min(Skin.EMPTY_W, pw - 2 * Skin.PAD) or Skin.EMPTY_W
        self:SetWidth(w)
        self.title:SetWidth(w)
        self.text:SetWidth(w)
        local y = 0
        if self.icon:IsShown() then
            self.icon:ClearAllPoints()
            self.icon:SetPoint("TOP", self, "TOP", 0, y)
            y = y - 32 - Skin.GAP
        end
        if (self.title:GetText() or "") ~= "" then
            self.title:ClearAllPoints()
            self.title:SetPoint("TOP", self, "TOP", 0, y)
            y = y - math.ceil(self.title:GetStringHeight() or 14) - Skin.GAP_S
        end
        self.text:ClearAllPoints()
        self.text:SetPoint("TOP", self, "TOP", 0, y)
        y = y - math.ceil(self.text:GetStringHeight() or 14)
        local total, shown = 0, 0
        for _, b in ipairs(self.buttons) do
            if b:IsShown() then
                total = total + Skin.FitButton(b, 80, 240)
                shown = shown + 1
            end
        end
        if shown > 0 then
            total = total + (shown - 1) * Skin.GAP
            y = y - Skin.GAP_L
            local x = -math.floor(total / 2)
            for _, b in ipairs(self.buttons) do
                if b:IsShown() then
                    b:ClearAllPoints()
                    b:SetPoint("TOPLEFT", self, "TOP", x, y)
                    x = x + b:GetWidth() + Skin.GAP
                end
            end
            y = y - Skin.ROW
        end
        self:SetHeight(math.max(1, -y))
    end
    function e:SetTitle(en, pt)
        self.title:SetText(en and LL(en, pt) or "")
        self:Relayout()
    end
    function e:Set(en, pt)
        self.text:SetText(en and LL(en, pt) or "")
        self:Relayout()
    end
    function e:SetIcon(tex)
        self.icon:SetTexture(tex)
        self.icon:SetShown(tex ~= nil)
        self:Relayout()
    end
    e:SetScript("OnShow", function(self) self:Relayout() end)
    for _, b in ipairs(e.buttons) do WatchShown(b, function() e:Relayout() end) end
    e.text:SetText(textEN and LL(textEN, textPT) or "")
    e:Relayout()
    return e
end

-------------------------------------------------------------------------------
-- Small shared pieces.
-------------------------------------------------------------------------------
-- A headline number over a one-line dim label (Buffs, Pulls, Home). tip: a
-- string, or a function(self) that fills GameTooltip (already owned).
function Skin.Stat(parent, labelEN, labelPT, w, tip)
    local s = CreateFrame("Frame", nil, parent)
    w = w or 120
    s:SetSize(w, 40)
    s.v = Skin.RoleText(s, "number")
    s.v:SetPoint("TOPLEFT", s, "TOPLEFT", 0, 0)
    s.l = Skin.RoleText(s, "hint")
    s.l:SetPoint("TOPLEFT", s, "TOPLEFT", 0, -26)
    s.l:SetWidth(w)
    s.l:SetWordWrap(false)
    s.l:SetText(LL(labelEN, labelPT))
    s.base = LL(labelEN, labelPT)
    s.tip = tip
    s:EnableMouse(true)
    s:SetScript("OnEnter", function(self)
        local t = self.tip
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
        if type(t) == "function" then
            t(self)
        else
            GameTooltip:SetText(t or self.l:GetText() or "", 1, 1, 1, 1, true)
        end
        GameTooltip:Show()
    end)
    s:SetScript("OnLeave", GameTooltip_Hide)
    return s
end

-- One dim line of how to use a list ("Click: ... - Shift-click: ..."), cut
-- with "..." when long: hover reads it all.
function Skin.HintLine(parent, en, pt)
    local fs = Skin.RoleText(parent, "hint")
    fs:SetWordWrap(false)
    fs:SetText(LL(en, pt))
    fs.hover = Skin.HoverText(fs)
    return fs
end

-- The last line of a row's tooltip: what a click does, in one quiet colour.
function Skin.AddClickHint(tooltip, en, pt)
    tooltip:AddLine(LL(en, pt), 0.70, 0.70, 0.70, true)
end

-------------------------------------------------------------------------------
-- (2.5.7) Sort header: a list's column label that sorts the list. The active
-- column shows a small arrow (up = low to high / A to Z, down = high to low /
-- Z to A); every other sortable column a faint double arrow. Click: sort by
-- this column in its natural direction (opts.desc = true: high to low first),
-- click again: the other way; right-click: the list's default order
-- (onClick(nil, nil)). The tooltip names the column and what a click does.
--   local h = Skin.SortHeader(parent, "Score", "Pontos", "score", function(key, desc) ... end,
--       { justify = "RIGHT", desc = true, kind = "number", tipEN = "...", tipPT = "...",
--         words = { ascEN, ascPT, descEN, descPT }, noReset = true, height = 16 })
--   h:SetState(activeKey, desc)  h:SetLabel(en, pt)  h.label  h.key
--   Skin.SetSortState(headers, activeKey, desc)       every header of one list
--   Skin.GetSort(name, defKey, defDesc) -> key, desc  Skin.SaveSort(name, key, desc)
--     (TRM.db.sorts[name] = { key, desc }; nil-safe, nil key = the default order)
-- The arrows are drawn from 1-pixel lines (Skin.FLAT): no game texture to
-- miss on this client, and they point the same way everywhere.
-- Size: the arrow box is 9 x 9, 3 px after (or before, RIGHT) the text; give
-- the header the column's width and 16 px of height (the label is 11 px).
-------------------------------------------------------------------------------
local SORT_ARROW, SORT_ARROW_GAP = 9, 3

-- n one-pixel rows drawn as a triangle in box f: x, yTop from f's top left;
-- up = the point at the top
local function ArrowRows(f, n)
    local rows = {}
    for i = 1, n do
        local t = f:CreateTexture(nil, "ARTWORK")
        t:SetTexture(Skin.FLAT)
        rows[i] = t
    end
    return rows
end
local function PlaceArrow(rows, f, x, yTop, up)
    local n = #rows
    for i, t in ipairs(rows) do
        local w = up and (2 * i - 1) or (2 * (n - i) + 1)
        t:ClearAllPoints()
        t:SetSize(w, 1)
        t:SetPoint("TOPLEFT", f, "TOPLEFT", x + n - (w + 1) / 2, yTop - (i - 1))
    end
end
local function TintRows(rows, c, a, shown)
    for _, t in ipairs(rows) do
        t:SetVertexColor(c[1], c[2], c[3], a)
        t:SetShown(shown)
    end
end

function Skin.SortHeader(parent, labelEN, labelPT, key, onClick, opts)
    opts = opts or {}
    local h = CreateFrame("Button", nil, parent)
    h:SetHeight(opts.height or 16)
    h.key, h.onClick, h.opts = key, onClick, opts
    h.desc = opts.desc and true or false               -- the column's first direction
    h.kind = opts.kind or (h.desc and "number" or "text")
    h.justify = opts.justify or "LEFT"
    h.label = Skin.RoleText(h, "label", h.justify)
    h.label:SetWordWrap(false)
    h.arrow = CreateFrame("Frame", nil, h)
    h.arrow:SetSize(SORT_ARROW, SORT_ARROW)
    h.one = ArrowRows(h.arrow, 5)                      -- the active arrow, 9 x 5
    h.up, h.down = ArrowRows(h.arrow, 3), ArrowRows(h.arrow, 3)   -- the faint pair, 5 x 3 each, 1 apart
    PlaceArrow(h.up, h.arrow, 2, -1, true)
    PlaceArrow(h.down, h.arrow, 2, -5, false)
    h.hl = h:CreateTexture(nil, "HIGHLIGHT")
    h.hl:SetTexture(Skin.FLAT)
    h.hl:SetVertexColor(Skin.BEIGE[1], Skin.BEIGE[2], Skin.BEIGE[3], 0.08)
    h.hl:SetAllPoints()
    h:RegisterForClicks("LeftButtonUp", "RightButtonUp")

    function h:Layout()
        local W = self:GetWidth() or 0
        local tw = math.ceil(Skin.TextWidth(self.label))
        if W < 1 then W = tw + SORT_ARROW_GAP + SORT_ARROW end
        local room = math.max(8, W - SORT_ARROW_GAP - SORT_ARROW)
        if tw > room then tw = room end
        self.label:ClearAllPoints()
        self.label:SetWidth(math.max(1, tw))
        self.arrow:ClearAllPoints()
        if self.justify == "RIGHT" then
            self.label:SetPoint("RIGHT", self, "RIGHT", 0, 0)
            self.arrow:SetPoint("RIGHT", self.label, "LEFT", -SORT_ARROW_GAP, 0)
        elseif self.justify == "CENTER" then
            local x = math.max(0, math.floor((W - tw - SORT_ARROW_GAP - SORT_ARROW) / 2))
            self.label:SetPoint("LEFT", self, "LEFT", x, 0)
            self.arrow:SetPoint("LEFT", self.label, "RIGHT", SORT_ARROW_GAP, 0)
        else
            self.label:SetPoint("LEFT", self, "LEFT", 0, 0)
            self.arrow:SetPoint("LEFT", self.label, "RIGHT", SORT_ARROW_GAP, 0)
        end
    end
    function h:Paint()
        if self.active then
            PlaceArrow(self.one, self.arrow, 0, -2, not self.curDesc)
            TintRows(self.one, Skin.GOLD, 1, true)
            TintRows(self.up, Skin.BEIGE_DIM, 0, false)
            TintRows(self.down, Skin.BEIGE_DIM, 0, false)
        else
            TintRows(self.one, Skin.GOLD, 0, false)
            local a = self.over and 0.95 or 0.55
            TintRows(self.up, Skin.BEIGE_DIM, a, true)
            TintRows(self.down, Skin.BEIGE_DIM, a, true)
        end
    end
    function h:SetLabel(en, pt)
        self.label:SetText(LL(en, pt))
        self:Layout()
    end
    function h:SetState(activeKey, desc)
        self.active = activeKey ~= nil and activeKey == self.key
        self.curDesc = desc and true or false
        self:Paint()
    end
    -- "high to low" / "A to Z" ... for a direction
    function h:Words(desc)
        local w = self.opts.words
        if w then return desc and LL(w[3], w[4]) or LL(w[1], w[2]) end
        if self.kind == "number" then
            return desc and LL("high to low", "do maior para o menor") or LL("low to high", "do menor para o maior")
        end
        return desc and LL("Z to A", "de Z a A") or LL("A to Z", "de A a Z")
    end
    local function Enter(self)
        self.over = true
        self:Paint()
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(self.label:GetText() or "", Skin.GOLD[1], Skin.GOLD[2], Skin.GOLD[3])
        if self.opts.tipEN then GameTooltip:AddLine(LL(self.opts.tipEN, self.opts.tipPT), 1, 1, 1, true) end
        if self.active then
            GameTooltip:AddLine(LL("Sorted by this column: ", "Ordenado por esta coluna: ") .. self:Words(self.curDesc),
                Skin.BEIGE_DIM[1], Skin.BEIGE_DIM[2], Skin.BEIGE_DIM[3], true)
        end
        local click = self.active and (LL("Click: sort ", "Clique: ordenar ") .. self:Words(not self.curDesc))
            or (LL("Click: sort by this column, ", "Clique: ordenar por esta coluna, ") .. self:Words(self.desc))
        if not self.opts.noReset then
            click = click .. LL("  -  Right-click: default order", "  -  Botão direito: ordem padrão")
        end
        Skin.AddClickHint(GameTooltip, click, click)
        GameTooltip:Show()
    end
    h:SetScript("OnEnter", Enter)
    h:SetScript("OnLeave", function(self)
        self.over = false
        self:Paint()
        GameTooltip_Hide()
    end)
    h:SetScript("OnClick", function(self, button)
        if not self.onClick then return end
        if button == "RightButton" then
            if self.opts.noReset then return end
            self.onClick(nil, nil, self)
        else
            local desc
            if self.active then desc = not self.curDesc else desc = self.desc end
            self.onClick(self.key, desc, self)
        end
        local okO, owner = pcall(GameTooltip.GetOwner, GameTooltip)
        if okO and owner == self then Enter(self) end      -- the tooltip follows the new state
    end)
    h:SetScript("OnSizeChanged", function(self) self:Layout() end)
    h:SetLabel(labelEN or "", labelPT)
    h:SetState(nil, false)
    return h
end

function Skin.SetSortState(headers, activeKey, desc)
    for _, h in pairs(headers or {}) do h:SetState(activeKey, desc) end
end

function Skin.GetSort(name, defKey, defDesc)
    local all = TRM.db and TRM.db.sorts
    local s = type(all) == "table" and all[name]
    if type(s) == "table" and s.key ~= nil then return s.key, s.desc and true or false end
    return defKey, defDesc
end

function Skin.SaveSort(name, key, desc)
    if not TRM.db then return end
    if type(TRM.db.sorts) ~= "table" then TRM.db.sorts = {} end
    TRM.db.sorts[name] = key ~= nil and { key = key, desc = desc and true or false } or nil
end
