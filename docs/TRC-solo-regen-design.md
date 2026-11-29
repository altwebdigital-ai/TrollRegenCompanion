# TRC "Regen to solo it" — design parked until all fixes are done

DD.solos in Data/Dungeons.lua after DD.tips; fields src, level (number or "lo-hi"), spirit, spiritMax, plus, hps, note. Numbers copied from existing tip texts only:
- The Questioner: kt_questioner, level 59, spirit 270, hps 34.6, "buffed, deep Protection"
- Withermaw: kt_withermaw, level "58-59", spirit 250, spiritMax 270, "three kills on stream"
- Princess Theradras: kt_princess, level 55, spirit 200, plus=true, "deep Protection"; fr_princess, level 55, spirit 235 (title "235 SPIRIT / LEVEL 55 WARRIOR")

Section in RefreshDungeonDetail after "What you need": flow:Section("regen", L2("Regen to solo it","Regen para solar"), "Interface\\Icons\\Spell_Nature_Rejuvenation", count, false); skip when D:IsList.
- Goal: maxHP*0.25/60 hp/s (KallTorak guide) vs p.combatHPS; gap -> +Spirit via SpiritForCombatPct(maxHP,0.25,p.hp5)-p.spirit, or +HP5 = gap*5. Green when met; maxHP unknown -> say so (Dungeons.lua ~294). Label: estimate from guide formula, measured at 60.
- One line per DD.solos entry + LinkButton(DD.sources[src].url); with hps: to match +HP5 = (their-yours)*5; Spirit via formula with pct = hps*60/maxHP only when maxHP known.
- Your solos: avg hps + count of dungeonLog tries with r=="solo", else "no solo logged yet".
- Add rows from scratchpad/solo-research.md (WoW Forever sources first) — only stated numbers, with URL.
