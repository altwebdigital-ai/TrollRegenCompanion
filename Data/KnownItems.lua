-- Troll Regen Companion - Copyright (c) 2026 Azr. All rights reserved. Inspired by KallTorak. See LICENSE.txt.
local _, TRM = ...

-- Warrior Spirit / HP5 items confirmed in WoW Forever, kept here so they show
-- in the Gear tab even before a player's game has been sent their data
-- (Forever hides new items until someone loots them). Stats come from
-- in-game tooltips and public item pages. Add more as they're confirmed:
-- /trm why <itemID> tells you whether the scanner already finds an item.
--
-- loc = equip slot (INVTYPE_*), type = armor type, q = quality (3 = rare),
-- bind: 1 = BoP, 2 = BoE. Stat keys match the gear score (spi, sta, str, agi,
-- hp5, hitPct, critPct, def, armor).
TRM.KnownItems = {
    [280073] = {
        name = "Burnished Pridescales", loc = "INVTYPE_CHEST", type = "Plate", q = 3,
        ilvl = 61, req = 56, bind = 1,
        spi = 19, sta = 16, str = 16, hitPct = 1, armor = 637,
        source = "Unbound Spirit, Blackmaw Hold",
    },
    [280010] = {
        name = "Gargantuan Wristguards", loc = "INVTYPE_WRIST", type = "Plate", q = 3,
        ilvl = 58, req = 58, bind = 1,
        spi = 5, sta = 11, hitPct = 0.8, armor = 287,
        source = "Titanosaur, Shaper's Terrace (reported)",
    },
}
