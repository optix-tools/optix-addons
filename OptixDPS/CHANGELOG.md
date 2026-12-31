# Optix DPS Changelog

## [1.2.0] - 2026-12-31

### Added
- **Raid buff check.** Out of combat in a raid, a small panel lists everything you're missing, with the count in your bags for each:
  - **Buffs from your raid:** Arcane Intellect, Power Word: Fortitude, Mark of the Wild, and the Blessings that fit your role, only when that class is in your raid. Divine Spirit, Blessing of Kings, and Blessing of Salvation are only asked for once someone in the raid has them.
  - **Your flask**, by role: Supreme Power for casters, Distilled Wisdom for healers, the Titans for tanks.
  - **Your elixirs, each on its own line, since they stack:** Greater Arcane Elixir, your school elixir (Shadow Power, Greater Firepower, or Frost Power), Elixir of the Mongoose (its +2% crit helps spells on Forever), and Mageblood for casters; Mongoose, Giants or Juju Power, and Firewater or Juju Might for melee; Superior Defense and Fortitude for tanks.
  - **Food:** any Well Fed buff, suggesting the food that fits your role (Lobster Stew for casters, +28 spell damage on Forever).
  - **A weapon oil or stone.** Wizard and mana oils are only asked for once you're carrying one, since Forever doesn't have them all yet; it then suggests the best one in your bags.
- The panel works out your role from the group, your talents, or your Optix DPS spec, or you can pick it. It folds away in combat and once you have everything, and comes back on a ready check if you closed it. Settings > DPS > **Raid buffs** (also for dungeons, or off). `/optixdps buffs` shows it anywhere.

## [1.1.2] - 2026-12-29

### Changed
- **No tooltip in combat.** Pointing at the suggestion box (or its warning marks) during a fight no longer opens the tooltip over the action. Out of combat it still explains the suggestions.

## [1.1.1] - 2026-12-29

### Changed
- **The class modules sit under Optix DPS in the AddOn List.** Optix DPS is now its own group there, with the nine class modules listed beneath it, instead of the class modules sitting loose at the top level. The game only nests one level deep, so Optix DPS is no longer listed under Optix.

## [1.1.0] - 2026-12-28

### Added
- **Report a bug from inside the game: `/optix bug`.** It's also at the bottom of the settings sidebar. The window gathers your game version, every Optix addon's version, and any recent errors from Optix addons, and makes a link you paste into your browser. The link opens a bug report on GitHub with all of it already filled in. Nothing is sent from the game, and you can see everything that goes into the report before you submit it.
- **Optix tells you when it hits an error.** The first time an Optix addon has a Lua error or a blocked action, a line in chat says so and points to `/optix bug`. Optix only notes errors from Optix addons, never other addons, and it works alongside BugSack and the game's own error window.

### Fixed
- **Closing an Optix window with Escape no longer gets an addon blamed.** Optix windows closed on Escape through the game's own list of windows, and on WoW Forever that made the game refuse to stop your casting and pop up "has been blocked from an action only available to the Blizzard UI". Each window now takes the Escape key itself. (In combat, Escape is left to the game.)

## [1.0.1] - 2026-12-28

### Fixed
- **The settings window draws all its text the first time it opens.** On the first open after logging in, some sidebar names and card titles could come out blank until you closed and reopened it; the fonts now load at login.

## [1.0.0] - 2026-12-27

### Changed
- **The next-spell box** sits on the night-sky panel, with an orange edge.
- **One settings window for every Optix addon.** A new night-sky window, in the style of the Optix logos: a sidebar with every Optix addon you have and its sections, and the settings on the right in cards. Checkboxes are now switches, short lists are a row of choices, and sliders and colors are easier to read. Each addon keeps its own accent color.
- **Search every setting.** Type in the search box at the top of the window to find any setting in any Optix addon; click a result to jump to it.
- **/optix opens it all.** /optix opens the settings for every Optix addon, and /optix followed by an addon's name goes straight to it: /optix uf, /optix bars, /optix dps, /optix gear, /optix map, /optix questline, /optix angler. Each addon's own command still works.
- **Settings are split into Suggestions, Rotation, Talents, and Rhythm lane.** Your class's own choices are on the Rotation page, under your priority list, and each rule shows what it does under its name.

## [0.3.0] - 2026-12-25

### Added
- **The rhythm lane: Guitar Hero for your rotation.** A lane under the next-spell box where your next three spells scroll in from the right, each timed to the moment you should press it, toward a hit zone on the left. Press as a spell enters the zone (it lights up and the icon pulses): the game holds a press made then and fires it the instant you're free, so you never lose time waiting for a cast to end. If you're free and haven't pressed, the spell parks on the line and the zone turns amber, with a count of the seconds going to waste.
- **Every press is graded** by how long you left the game idle: Perfect, Great, Good, or Late (with how late), plus a streak for presses in a row that wasted no time. Pressing something other than the suggestion says so.
- **Channels are timed to their end**, since pressing during one cuts it short.
- **An optional click** as each spell reaches the zone, in combat, to keep time by ear. Both are off until you want them: turn the lane on in /optixdps under Settings > Rhythm lane, or type /optixdps rhythm.

## [0.2.8] - 2026-12-16

### Changed
- **A frame around the box:** the next-spell icons now sit in a dark panel with a thin black edge and a faint Optix-blue line along the top, fitted to the icons showing. Turn it off with "Frame around the box" in Options.
- **No text under the box:** the explanation under it is now off (your setting too); hover the box for what to cast and why, or turn "Explain each suggestion under the box" back on.

## [0.2.7] - 2026-12-15

### Fixed
- Sees your pet when the game hides it from addons (it also checks the pet bar and your pet's name), so class checks stop saying you have no pet when you do.

## [0.2.6] - 2026-12-14

### Fixed
- Fixed a Lua error on login, "Attempt to register unknown event LEARNED_SPELL_IN_TAB". WoW Forever doesn't have that event; Optix DPS now notices new spells through SPELLS_CHANGED instead.

## [0.2.5] - 2026-12-11

### Added
- **Every class is now covered.** Optix DPS loads the new class modules automatically: **Optix DPS - Paladin** (Retribution), **Optix DPS - Priest** (Shadow), **Optix DPS - Rogue** (Combat), **Optix DPS - Shaman** (Enhancement and Elemental), and **Optix DPS - Warrior** (Arms and Fury). Install the one for your class.

## [0.2.4] - 2026-12-10

### Added
- **Three new classes:** Optix DPS now loads the new class modules automatically: **Optix DPS - Mage** (Frost, Fire, and Arcane), **Optix DPS - Druid** (Balance and Feral), and **Optix DPS - Hunter** (Beast Mastery, Marksmanship, and Survival). Install the one for your class.

## [0.2.3] - 2026-12-06

### Fixed
- **Survival spells (Drain Life, Death Coil) not suggested when you're low on health.** WoW Forever can hide your own health in combat. Optix DPS now tries every way the game offers to read it (exact health, health percent, and missing health) before giving up.

### Added
- `/optixdps why` shows your health and mana as Optix DPS sees them, whether survival is on, and why it's off (a healer is with you, or a heal is coming in).

## [0.2.2] - 2026-12-06

### Fixed
- **Talents still not read on WoW Forever.** Optix DPS now also reads talents through the newer talent system (the one behind talent windows with Apply Changes), and tries more ways of asking for each talent.
- `/optixdps debug talents` now also lists what each talent function in the game returns, to pin down any remaining problem.

## [0.2.1] - 2026-12-06

### Fixed
- **Talents tab said every talent was "not found in your talent trees."** WoW Forever reads talents through a newer game function than the one Optix DPS used. It now uses Forever's, with the old one as a fallback, and works out unspent points from your level.
- The Talents tab no longer says your talents match the build when it couldn't read them; it says so and points to `/optixdps debug talents`.

### Added
- `/optixdps debug talents` shows how many talents were read, points per tree, and any talent in your build that isn't in your trees.

## [0.2.0] - 2026-12-06

### Added
- **Time to kill:** Optix DPS estimates how long your target will live from its health (remembered from the last time the game showed it, minus what you've dealt since) and your damage per second, which Optix learns from your fights (needs Optix 2.7.0). `/optixdps why` shows it.
- DoTs aren't suggested on a mob that will die before they do more than a filler cast would. Bosses are exempt.

## [0.1.1] - 2026-12-06

### Fixed
- **Suggesting a spell that was still on cooldown** (such as Amplify Curse). In combat WoW Forever hides both the cooldown and which spell you cast, so Optix DPS never saw the cooldown start. It now learns your casts from Optix (needs Optix 2.6.1), and if you press a suggested spell and the game says it isn't ready, Optix DPS moves on to the next spell instead of asking again.

## [0.1.0] - 2026-12-06

### Added
- First release: the suggestion engine, next-spell box (now, next, and after, with keybinds and reasons), Optix bar highlight, readable and editable rotations, talent builds with next-point reminders and a talent-window marker, and pre-fight checks.
- Class modules load automatically. First module: Optix DPS - Warlock.
