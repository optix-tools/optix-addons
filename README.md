# Optix addons for WoW Forever

A suite of addons for **World of Warcraft: Forever** that share one clean, night-sky look and one settings window. Type `/optix` in game to open it, or `/optix <addon>` to jump straight to one (for example `/optix dps` or `/optix map`).

| Addon | What it does |
|---|---|
| **Optix** | Unit frames, action bars, and raid-lead tools. The core of the suite and the shared settings window. |
| **Optix DPS** | Rotation help, talent builds, and next-best-spell highlighting, with a module per class (`OptixDPS_Warlock`, `OptixDPS_Druid`, and so on). |
| **Optix Map** | A light, fast world map and minimap, with dungeon and quest views. |
| **Optix Questline** | Quest chains and what you're missing, plus where to go for the most XP at your level. |
| **Optix Angler** | Fishing helper. |
| **Optix Gear Inspector** | Picks the best gear in your bags and bank for your spec and play style, and plans best in slot with where to get it. |

## Install

The easiest way is [CurseForge](https://www.curseforge.com/wow/addons/optix-complete-ui) (the main Optix page; each addon has its own project there). To install from here, copy the addon folders you want into `World of Warcraft\_forever_\Interface\AddOns\`. Each folder (for example `OptixMap`) must sit directly in `AddOns`, with its `.toc` file inside it. Optix DPS class modules need `OptixDPS` too.

## Found a bug?

Type `/optix bug` in game. Optix gathers your addon versions and any recent Optix errors into a report you can copy, then [open an issue](../../issues/new/choose) and paste it in.

## License

GPL v2; see [LICENSE](LICENSE). The bundled Cinzel and Outfit fonts are under the SIL Open Font License (see each addon's `Kit/OFL-*.txt`). Gear Inspector's item list is built from WoW Forever's own game tables; see [OptixGear/THIRD-PARTY.md](OptixGear/THIRD-PARTY.md). World of Warcraft is a trademark of Blizzard Entertainment; these addons are not made or endorsed by Blizzard.
