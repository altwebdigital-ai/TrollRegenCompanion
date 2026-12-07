# Clean-room rewrite: shared brief for every package agent

Add-on: C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\TrollRegenCompanion
(visible name "Troll Warrior Companion", author Azr; WoW Forever, interface 16001, Lua 5.1, secret values).

WHY: parts of this add-on were inherited from another author's add-on ("Troll Regen Meter"), plus small
pieces from GuildOS and OneForAll. The owner wants them rewritten from scratch so the add-on is entirely
his own. Behaviour specs for every inherited part are in docs/spec/ (start with docs/spec/README.md).

## Clean-room rules (strict)
1. NEVER open, read or grep the reference add-ons (anything under ...\_forever_\Interface\TrollRegenMeter*,
   GuildOS, OneForAll). Do not read the audit's excerpt columns.
2. For each file you own, the inherited line ranges are listed on the LEFT side of each line in
   docs/spec/inherited_ranges.txt
   (format: `File.lua:A-B`).
3. Whole-file rewrite (the spec says the file is mostly inherited): write the new file from the spec only,
   without reading the old file's body. You may read its first 3 lines (header) and grep it for names the
   spec's Public contract lists, nothing more.
4. Partly-inherited file: FIRST, with a script and without reading them, cut the inherited ranges out and
   leave a marker comment `-- [REWRITE: <spec file> <range>]` in their place. THEN read the remaining file
   (that code is Azr's own) and write the missing behaviour from the spec, fitting around it.
5. New code must use your own structure, local names, helpers and comments. Public names listed in the
   spec's "Public contract" and the Spirit Watch contract (README section 4) MUST keep their exact names,
   arguments, returns and saved-data shapes. Internal helper names must be new.
6. Facts (game API names, slot ids, stat keys, spell/item ids, the regen coefficients credited to
   WoWSims Forever PR #655, tooltip phrases) are fine to use as facts.
7. Visible strings: keep the product copy in the specs (EN + PT through the file's own local L2) unless the
   spec says a string came verbatim from elsewhere - then write fresh wording. No real player or creator
   names in visible text (remove the two visible KallTorak mentions the README flags).

## Owner decisions already made
- Keep current tab names and labels (no relabels).
- Fix the small bugs the specs list (rounding in SWDealText, number boxes accept a decimal comma, clamp tank
  weights, BiS hit search must not pick the same unique ring/trinket twice) and the Guide data errors
  (spell 10692, chest Minor Stats +1, the +8 Spirit head/legs enchant name).
- `SpiritForCombatPct` should apply the regen calibration factor like the model does.
- Keep `TRM`, `/trm`, `TRMScanTooltip` names for now (renamed later in one pass).

## Engineering rules
- Use TRM.API.GetItemInfo, never the global GetItemInfo. pcall around anything that may be secret or missing.
- Keep each file's line endings (check CRLF vs LF first). If you script edits, write backslashes with chr(92).
- Only edit the files your package owns. Append new Blizzard globals to tools/globals_baseline.txt.
- Run from the add-on folder; all must pass (if a failure is only in another package's file, say so):
  python tools/luacheck.py *.lua UI/*.lua UI/Tabs/*.lua Data/*.lua
  python tools/escapes.py *.lua UI/*.lua UI/Tabs/*.lua Data/*.lua
  python tools/globals.py --known tools/globals_baseline.txt *.lua UI/*.lua UI/Tabs/*.lua Data/*.lua
- No git. Nothing can be tested in game: double-check every public contract by grepping its callers.

## Report (concise English)
Files rewritten (whole / partly), the ranges cut, contracts kept, behaviour changes or bug fixes made,
new globals, anything you could not do from the spec alone.
