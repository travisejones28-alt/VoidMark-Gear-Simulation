# VoidMark Gear Sim

WoW Forever addon that saves everything the **VoidMark Warpath Gear Sim** needs to rank your
gear for world PvP:

- every worn item (enchants included), and the gear in your bags and bank
- each item's stats and full tooltip text (Equip:, Use: and set bonuses)
- your character sheet: health, mana, stats, spell damage per school, healing, hit, crit,
  armor, resistances, mana regen
- your talents and the buffs you had up

Nothing is sent anywhere. The data stays in `VoidMarkGearSim.lua` (SavedVariables).

## Use it

1. Open your bank once, so bank gear is known (it is remembered after that).
2. Click **Sim** beside your character window, or type `/vmsim`.
3. Either `/reload` and press **Load from WoW** in Warpath > ⚔ Gear Sim, or press
   **Ctrl+C** in the box and paste it into Warpath.

The snapshot also refreshes by itself on login, gear changes, bag/bank changes, talent
changes and logout.

## The paste text

`VMGS1:<length>:<adler32>:<json>`. The length and checksum let Warpath refuse a cut-off or
edited paste. The same text is saved as `export` for each character at /reload and logout.

## Files

| File | Purpose |
| --- | --- |
| VoidMarkGearSim.toc | Addon metadata (folder name `VoidMarkGearSim`) |
| Core.lua | Snapshot: worn, bags, bank, item details, stats, buffs, talents |
| Export.lua | JSON text with length and checksum |
| UI.lua | Copy window, Sim button on the character window, `/vmsim` |
| Usage.lua | Shared VoidMark usage stamps (same file as Warpath's `addon-shared/Usage.lua`) |
| Tests/run.lua | Tests with mocked game API: `lua5.1 Tests/run.lua` |

`Tests/run.lua` writes `Tests/sample-export.txt`; Warpath's `tests/fixtures/gear-sim-addon.txt`
is a copy of it, so both sides are tested against the same text.
