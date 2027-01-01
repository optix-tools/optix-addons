# Tools

- `kit/` is the master copy of **OptixKit**, the shared settings window, fonts and textures. Every addon carries its own copy in `<Addon>/Kit/`; when the kit changes, copy it into each addon (the newest version loaded wins in game).
- `publish.sh` uploads an addon to CurseForge. The token comes from `$CF_TOKEN` or `~/.cf/token_optix` and is never stored in the repo.
- `OptixGear/tools/build_db.py` rebuilds Gear Inspector's item list and crafting data from WoW Forever's game tables, and `merge_log.py` merges recorded play notes (`OptixGearLog`) into its shipped data.

## CurseForge projects

| Addon | Project ID |
|---|---|
| Optix | 1800408 |
| Optix DPS | 1856127 |
| Optix DPS - Warlock | 1856130 |
| Optix DPS - Druid | 1866524 |
| Optix DPS - Hunter | 1866541 |
| Optix DPS - Mage | 1866543 |
| Optix DPS - Paladin | 1867543 |
| Optix DPS - Priest | 1867544 |
| Optix DPS - Shaman | 1867547 |
| Optix DPS - Warrior | 1867550 |
| Optix DPS - Rogue | 1867555 |
| Optix Map | 1877653 |
| Optix Questline | 1823979 |
| Optix Angler | 1823968 |
| Optix Gear Inspector | 1909639 |
| Optix Chat | 1913034 |
| Optix Marketplace | 1927969 |
