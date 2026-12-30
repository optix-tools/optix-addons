# Optix Angler Changelog

All notable changes to Optix Angler, a fishing helper for World of Warcraft: Forever.

## [2.1.1] - 2026-12-30

### Changed
- The settings code Optix Angler shares with the other Optix addons matches theirs again, including a check Optix Map's right-click uses.
- American spelling in the settings and changelog.

## [2.1.0] - 2026-12-28

### Added
- **Report a bug from inside the game: `/optix bug`.** It's also at the bottom of the settings sidebar. The window gathers your game version, every Optix addon's version, and any recent errors from Optix addons, and makes a link you paste into your browser. The link opens a bug report on GitHub with all of it already filled in. Nothing is sent from the game, and you can see everything that goes into the report before you submit it.
- **Optix tells you when it hits an error.** The first time an Optix addon has a Lua error or a blocked action, a line in chat says so and points to `/optix bug`. Optix only notes errors from Optix addons, never other addons, and it works alongside BugSack and the game's own error window.

### Fixed
- **Closing an Optix window with Escape no longer gets an addon blamed.** Optix windows closed on Escape through the game's own list of windows, and on WoW Forever that made the game refuse to stop your casting and pop up "has been blocked from an action only available to the Blizzard UI". Each window now takes the Escape key itself. (In combat, Escape is left to the game.)

## [2.0.1] - 2026-12-28

### Fixed
- **The settings window draws all its text the first time it opens.** On the first open after logging in, some sidebar names and card titles could come out blank until you closed and reopened it; the fonts now load at login.

## [2.0.0] - 2026-12-27

### Changed
- **The Angler panel wears the night sky,** in Angler's teal.
- **One settings window for every Optix addon.** A new night-sky window, in the style of the Optix logos: a sidebar with every Optix addon you have and its sections, and the settings on the right in cards. Checkboxes are now switches, short lists are a row of choices, and sliders and colors are easier to read. Each addon keeps its own accent color.
- **Search every setting.** Type in the search box at the top of the window to find any setting in any Optix addon; click a result to jump to it.
- **/optix opens it all.** /optix opens the settings for every Optix addon, and /optix followed by an addon's name goes straight to it: /optix uf, /optix bars, /optix dps, /optix gear, /optix map, /optix questline, /optix angler. Each addon's own command still works.
- **Angler settings are split into Angler panel, One-key fishing, Hear the splash, and Lures and gear.** The panel still shows while the settings are open so you can place it. Clearing the catch log now asks you to click twice.

## [1.0.1] - 2026-12-17

### Fixed
- **No more "blocked" errors in combat.** The panel holds a secure cast button, so the game won't let it be shown or hidden during combat, and Angler was trying every second. It now leaves the panel as it is until combat ends, then shows or hides it.

## [1.0.0] - 2026-11-22

First release as a standalone addon. Angler previously shipped inside Optix (see History below).

### Added
- **Standalone addon:** works on its own, with or without Optix. Open settings with `/angler`; `/angler gear` swaps your fishing gear.
- **Its own settings window** for everything below, plus a "Lock the panel in place" option.
- **Drag to move** the Angler panel. The panel also shows while settings are open so you can place it.
- **Key binding category:** your Angler key is listed under Key Bindings > AddOns > Optix Angler.
- **Optix integration:** with Optix installed, Angler matches Optix's font, bar texture, and borders, and lures glow on your Optix action bars when your pole has no lure.

### Changed
- **Automatic move from Optix:** the first time Angler loads, it brings across your Angler settings, saved fishing outfit, catch log, and Angler key from Optix. If a fishing session was cut short by a crash, your sound and auto-loot settings are put back.

### Fixed
- The lure glow on action bars no longer breaks because of a name clash between the Angler panel and the addon itself.
- `/angler` opens the settings window the first time you type it (it previously needed a second try).

---

## History (inside Optix, formerly Lumen)

### Optix 1.5.1 - 2026-11-21
- Fishing skill on the Angler panel shows your base skill and your lure or gear bonus separately, for example "Fishing 18 +25 / 75". Hover the panel for base, bonus, and effective skill.

### Optix 1.5.0 - 2026-11-21
- **One-key fishing:** press your Angler key to cast; while the bobber is out, the same key reels in using the game's interact key.
- **Double right-click to cast** while a fishing pole is equipped.
- **Louder splash:** raises sound effects and mutes music and ambient sound while you fish, then restores your settings when you stop, enter combat, or take off your pole (even after a /reload or crash).
- **Auto-loot while fishing**, restored afterward.
- **Angler panel:** fishing skill, a countdown bar for each cast, lure time left, and catches this session, with buttons to cast, apply your best lure, and swap gear.
- **Lure reminder:** a big alert when your lure wears off, and lures on your action bars glow while your pole has none.
- **Gear swap:** save a fishing outfit and swap between it and your normal gear with one click.
- **Catch log:** hover the panel to see what you've caught in the current zone.
