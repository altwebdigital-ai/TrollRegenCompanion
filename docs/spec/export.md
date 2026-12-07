# Gear list export — behaviour spec
Replaces: `Export.lua` lines 1-63 (whole file). Status: inherited from Troll Regen Meter (later extended with the score and tank stats by TRC).

## 1. Purpose
`/trm export` writes every item of the saved Spirit/HP5 gear list, with name, slot, type, levels, stats and score, into the account saved-variables file so it can be reviewed outside the game (the game writes the file on `/reload` or logout).

## 2. Behaviour
1. Core handles the command: if the export function is missing it prints its own "restart the game" line; if `TRM.Scanner:Progress()` says the scan is not done it prints its own "scan still running, exporting what is found" line; then it calls `TRM:ExportItems()`. (Those two lines belong to the Core spec.)
2. `TRM:ExportItems(attempt)` (attempt defaults to 1) builds the list:
   1. For every entry (item ID → record) of `TRM.db.items`, read `TRM.API.GetItemInfo(id)`.
   2. If the name is missing or a placeholder ("Item N" / "Item #N"), count the item as missing and ask the server to load it (`C_Item.RequestLoadItemDataByID`, when present).
   3. Otherwise add a row (columns in 2.3).
   4. Sort rows by slot name (text order), then Spirit high → low.
3. Columns of each row (keys are the exported field names):
   | Key | Value |
   |---|---|
   | `id` | item ID |
   | `name` | item name |
   | `quality` | game quality number |
   | `ilvl` | item level |
   | `req` | required level |
   | `slot` | slot name from the table below; any other location → the raw `INVTYPE_*` text |
   | `type` | for armor (class 4): Cloth (subclass 1), Leather (2), Mail (3), Plate (4), Shield (6); otherwise the game's item subtype text (e.g. weapon type, "Miscellaneous") |
   | `spi`, `sta`, `str`, `agi`, `armor`, `hp5`, `hit`, `crit`, `def`, `hitPct`, `critPct` | record positions 1-11 (scanner.md 6.2) |
   | `bind` | record position 14 |
   | `score` | `TRM:ItemScore` of the record's stats (positions 1-11 and 15-20 mapped to spi, sta, str, agi, armor, hp5, hit, crit, def, hitPct, critPct, dps, ap, dodgePct, parryPct, blockPct, blockValue); omitted if scoring is unavailable |
   Slot names by equip location: Head, Neck, Shoulder, Cloak → Back, Chest and Robe → Chest, Wrist, Hand → Hands, Waist, Legs, Feet, Finger → Ring, Trinket, one-hand Weapon → One-Hand, Main-hand → Main Hand, Two-hand → Two-Hand, Off-hand weapon → Off Hand, Shield, Ranged and Ranged (right) → Ranged, Thrown → Thrown.
4. Retry while names load: if any item was missing and `attempt` < 6 and `C_Timer` exists, then on attempt 1 print the "waiting for names" line; schedule `ExportItems(attempt + 1)` after **2 seconds** and stop. So at most 5 waits (about 10 s); the 6th attempt (or a client without `C_Timer`) exports whatever is loaded.
5. Save: `TRM.db.export = { date = local time as "YYYY-MM-DD HH:MM", count = number of rows, items = rows }` (replaces any earlier export), then print the "export ready" line, adding the "still loading" note with the count of missing items when that count is above 0.

## 3. Inputs (WoW API and events)
`TRM.API.GetItemInfo` (name, quality, item level, required level, subtype, equip location, class, subclass), `C_Item.RequestLoadItemDataByID` (optional), `C_Timer.After`, `date`, `TRM:ItemScore`, `TRM.db.items`, `TRM.db.lang`. No events.

## 4. Outputs (frames, texts; EN / PT table)
Output data: `TrollRegenCompanionDB.export` in `WTF\Account\<account>\SavedVariables\TrollRegenCompanion.lua`. Chat lines through `TRM:Print`; all three were inherited verbatim, so they get new wording:
| When | EN | PT |
|---|---|---|
| Attempt 1 with missing names; %d = missing | Waiting for %d item names from the server... (new wording; replaces inherited text) | Aguardando %d nomes de itens do servidor... |
| Saved; %d = rows, %s = optional note below | Export ready: %d Spirit items%s. The file is written on /reload or when you log out. (new wording; replaces inherited text) | Exportação pronta: %d itens de Espírito%s. O arquivo é gravado no /reload ou quando você sai do jogo. |
| Note when items were still missing | " (%d not loaded yet; export again to add them)" (new wording; replaces inherited text) | " (%d ainda não carregaram; exporte de novo para incluí-los)" |
Slot and type names in the file are English data values (game vocabulary), not translated.

## 5. Public contract
| Name | Args → returns | Users |
|---|---|---|
| `TRM:ExportItems(attempt)` | attempt: number or nil (internal retry counter). No return. | Core (`/trm export`) |
SpiritWatch does not use this module.

## 6. Saved data
`TrollRegenCompanionDB.export` (written, replaced on each export): `{ date = string "YYYY-MM-DD HH:MM", count = number, items = array of rows (2.3) }`. Reads `TrollRegenCompanionDB.items`. Nothing per character.

## 7. Edge cases and guards
1. Not-yet-cached names: up to 5 retries 2 s apart, then export without them and say how many are missing.
2. No `C_Timer`: no retry. No load-request API: missing items are simply skipped.
3. Records saved before rules version 12 lack positions 15-20: their score uses 0 for those stats.
4. Running the command again while a retry chain is pending starts a second chain; both write the same key (last one wins). Harmless.
5. The language is read per message.

## 8. Notes for the rewrite
- Must keep: the `/trm export` entry point and `TRM:ExportItems` name (Core calls it), the `db.export` key and its three fields; column names are only read by people, but keep them for continuity.
- Safe to change: retry count/delay, sort order, adding columns (e.g. dps, tank stats, source).
- Game facts with one natural expression: slot and armor-type names.
