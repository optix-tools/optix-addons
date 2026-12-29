# Optix DPS - Warlock Changelog

## [0.3.9] - 2026-12-29

### Changed
- **Listed under Optix DPS in the AddOn List**, with the other class modules, instead of sitting loose at the top level.

## [0.3.8] - 2026-12-21

### Fixed
- **Demon Armor is seen in battlegrounds.** In a battleground the game's quick lookup of a buff by name can come back empty, so Optix said Demon Armor (or Demon Skin) was missing while you wore it. It now also checks by the spell's ID and reads your buffs one by one before saying a buff is missing, and says nothing when the game won't tell.

## [0.3.7] - 2026-12-18

### Added
- **Grimoire check.** At the demon trainer, each grimoire is tagged: **NEED** (the best rank you can use, and your demon hasn't learned it), **HAVE** (already learned), **SKIP** (a lower rank, with a better one you can use), **LEVEL N** (not yet), or **SUMMON IMP** (and so on) when that demon hasn't been out since you installed this. Type `/grimoires` anywhere to list what each demon is missing. Summon each demon once so it can read what they know.

## [0.3.6] - 2026-12-15

### Fixed
- No longer says you have no demon while your Imp (or any demon) is out. Needs Optix DPS 0.2.7.

### Changed
- The reminder now reads "No pet out" for any demon, and doesn't show at all while a Demonic Sacrifice buff is up. The buffs are found by their spell IDs, so Forever's renamed ones (the Imp's Burning Shadow, the Succubus's Touch of Fire) count too.

### Fixed
- The Demonic Pact reminder ("Sacrifice an Imp") looks for the Imp's buff under Forever's name, Burning Shadow, so it no longer nags after you've sacrificed.

## [0.3.5] - 2026-12-11

### Changed
- Shows the Warlock class icon in the game's AddOns list.

## [0.3.4] - 2026-12-06

### Fixed
- Reads your health and mana through Optix DPS 0.2.3's new fallbacks, so Death Coil, Drain Life, Drain Mana, and Life Tap still work when the game hides your exact health in combat.

## [0.3.3] - 2026-12-06

### Changed
- Amplify Curse is only suggested when the mob will live long enough for the amplified Bane of Agony to run its full 24 seconds (15 on bosses). Until Optix has learned how fast you kill, it waits for bosses, elites, and group fights, so you don't burn the 3-minute cooldown on mobs that die before the Bane lands.

## [0.3.2] - 2026-12-06

### Added
- Which tree each Warlock talent belongs to, for when the game reports talents without their tree.

## [0.3.1] - 2026-12-06

### Fixed
- Tree names (Affliction, Demonology, Destruction) for Optix DPS when the game doesn't provide them.

## [0.3.0] - 2026-12-06

### Changed
- **Smarter Curse of the Elements (Auto):** cast on any mob that will live about 20 more seconds or longer, which is when its 8% bonus pays back the global cooldown it costs. In a group or on a boss, from 12 seconds, since it helps everyone. Until Optix has learned your damage, Auto still uses it on elites, bosses, and in groups.

## [0.2.0] - 2026-12-06

### Added
- **Survival** (Settings: Auto, Always, or Off). In Auto, it's on whenever no healer is with you: you're solo, or nobody in your group is marked as a healer or plays a healing class (Priest, Druid, Shaman, or Paladin), and no heal is incoming on you.
  - **Drain Life comes first when you're in danger** (below 35% health, right after Death Coil), and is suggested whenever you're below 55%.
  - **Drain Mana instead of Life Tap** when you need mana, you're hurt, and the mob has mana to steal.
  - **Safer Life Tap:** with no healer it's only suggested above 60% health (45% with one).

### Changed
- Drain Life now follows the survival setting instead of only applying when you're out of a group.

## [0.1.0] - 2026-12-06

### Added
- First release: Affliction, Demonology, and Destruction rotations for WoW Forever 1.60.1; leveling talent builds for all three specs (level 10 to 60); curse, bane, wand, and Soul Shard choices; Warlock pre-fight checks.
