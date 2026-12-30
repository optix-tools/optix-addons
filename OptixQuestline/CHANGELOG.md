# Optix Questline Changelog

All notable changes to Optix Questline, a Questie companion for World of Warcraft: Forever.

## [2.3.1] - 2026-12-29

### Fixed
- Clearing a waypoint from the arrow's right-click menu also takes its mark off Optix Map.

## [2.3.0] - 2026-12-28

### Fixed
- The quest tracker no longer hits an error right after logging in, before Questie's quest database is ready.

### Changed
- American spelling throughout ("Gray quests").

### Added
- **The Optix arrow**, in place of TomTom's.
  - It points the way to your waypoint, with its name, how far it is, and about how long until you're there.
  - It's green when you're heading straight for it, then gold, then red when it's behind you. A tick shows when you arrive, and it moves on to the next closest waypoint.
  - Clicking a quest in the tracker, a stop in your route, or a quest giver points it there, and marks the spot on Optix Map.
- **/way, answered before TomTom**, with TomTom's syntax:
  - `/way 45.2 33.1 Title`
  - `/way Elwynn Forest 42 65 Title` (the start of a zone name is enough)
  - `/way #1429 42 65`
  - `/way list` and `/way clear`
  - `/oway` does the same, whatever else is installed.
- **Takes over TomTom's waypoints.** Waypoints other addons (Questie, say) send to TomTom point the Optix arrow instead, and TomTom's own arrow stays hidden. Both can be switched off, which hands /way back to TomTom.
- Clearing a waypoint clears TomTom's copy too, so TomTom doesn't put it back at the next login. Clearing one yourself hides the arrow instead of moving it to another saved waypoint; arriving still moves it on to the next closest. Waypoints TomTom restores at login aren't taken as new ones.
- Your waypoints are kept across reloads and logins, per character. Point at the arrow to see them all. Right-click it to clear one, point to the next closest, or lock it.
- Settings under Questline → Arrow: show it, lock it, time until you're there, how close counts as there, scale, opacity, /way, and TomTom.

## [2.2.0] - 2026-12-28

### Added
- **An Optix quest tracker**, on the right side of the screen under the minimap, to use in place of Questie's.
  - Your quests are grouped under their zones, as in your quest log. Click a zone to fold it.
  - Each quest shows its level and dungeon or raid tag ([60D], [60R]) in its difficulty color, its objectives (finished ones in green), and how far away its next step is.
  - A finished quest shows "Ready to turn in to" and who to take it to.
  - The header shows how many quests you have (29/40). Click it to fold the whole tracker; drag it to move it.
  - Click a quest for a waypoint to its next step (or its turn-in), shift-click to link it, right-click to track or stop tracking it, show its details (in Optix Map when it's installed), show its chain in Questline, share it with your group, link it, or abandon it (the game asks you to confirm).
  - It turns off Questie's tracker (Questie keeps its map pins and everything else) and hides the game's own, so it's the only one on screen. Both are switches; turning Questie's back on brings it back after a /reload.
  - Its background is 90% solid, so it reads over anything behind it; the Background setting changes that.
  - Linking a quest in chat works even when the message box is closed: it opens on the chat you're in (your whisper, in Optix Chat) with the link in it.
  - Settings under Questline → Quest tracker: all quests or tracked only; by zone, ready to turn in first (every quest you can hand in at the top, closest first, then the rest by zone), or closest first (right-click the tracker's title to switch); distances, hiding finished objectives, width, tallest height (it scrolls past that), scale, and background. /questline tracker shows or hides it, and it's in the Titan menu.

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
- **The close button on the Questline and Gear Inspector windows closes the window** (it was hiding only the header).
- **Addons with their own window say so.** The settings for Map, Questline, and Gear Inspector have a bold button in the addon's color at the top of every page ("Open the map", "Open Questline", "Open Gear Inspector"), and the same button sits under the addon's sections in the sidebar.
- **The Questline window and the mini guide wear the night sky,** in Questline's gold: the Optix header, rounded buttons and tabs, slim scroll bars, and the right-click menu to match.

### Added
- **One settings window for every Optix addon.** A new night-sky window, in the style of the Optix logos: a sidebar with every Optix addon you have and its sections, and the settings on the right in cards. Checkboxes are now switches, short lists are a row of choices, and sliders and colors are easier to read. Each addon keeps its own accent color.
- **Search every setting.** Type in the search box at the top of the window to find any setting in any Optix addon; click a result to jump to it.
- **/optix opens it all.** /optix opens the settings for every Optix addon, and /optix followed by an addon's name goes straight to it: /optix uf, /optix bars, /optix dps, /optix gear, /optix map, /optix questline, /optix angler. Each addon's own command still works.
- **Questline settings.** Route (sort, where, highest level, route length, and what to leave out) and Mini guide (show, lock, stops shown, quests along the way, waypoint, scale, opacity) in one place, along with a button that brings skipped quests back.

## [1.3.4] - 2026-12-15

### Added
- With Optix Map installed, clicking a quest in the Next list, the main window's route, or a quest's giver opens Optix Map on that spot (where to pick it up, do it, or turn it in) and marks it with a pin. Your TomTom or in-game waypoint is still set as before.

## [1.3.3] - 2026-12-07

### Fixed
- The Optix Questline window and the mini guide no longer sit behind Optix unit frames (such as the party frames). The window now opens above them, and the mini guide is drawn on top of them.

## [1.3.2] - 2026-11-27

### Fixed
- Clicking an option in the right-click menu now works. In 1.3.1 the click closed the menu before the option could run.

## [1.3.1] - 2026-11-27

### Fixed
- The right-click menu on a stop no longer closes after about a second. It now stays open until you click somewhere else or press Escape (or after 15 seconds with the mouse away from it).

## [1.3.0] - 2026-11-27

### Added
- **Along the way:** quests you finish while doing everything else, such as "kill any beast" or "collect guts from beasts all over the zone," no longer hold up your route.
  - Right-click any stop and choose **Do along the way.** Once you have the quest, it leaves the route and sits in a new **Along the way** list with its progress (for example, 4/10). When it's complete, its turn-in comes back into the route on its own.
  - Questline puts a quest there automatically when ten or more kinds of mobs count toward it. Right-click it and choose **Put back in the route** if you'd rather go do it.
  - Your choices are saved for each character.
  - The mini guide shows up to three along-the-way quests under your next stops, with their progress. Hide them with `/questline mini along`.
- **Skip for now:** right-click a stop to move past it to the next one. Skipped quests stay out of the route until you `/reload` or type `/questline unskip`.
- **Right-click menu** on every stop, in both the big window and the mini guide: do along the way, put back in the route, skip for now, set a waypoint, show its quest chain, and open Questline.
- Stop tooltips show your live objective progress when the game provides it.

### Changed
- Right-clicking a stop in the mini guide now opens the menu above ("Open Questline" is in it) instead of opening Questline directly.

## [1.2.0] - 2026-11-27

### Added
- **Mini guide:** a small, movable window with your next few stops from What next?, so you can close the big Questline window while you quest. Open it with the **Mini guide** button in Questline's title bar or `/questline mini`.
  - Shows each stop's action, level (with "+" for elites), quest, and distance; the next stop is highlighted. It updates as you move and as you pick up, finish, and turn in quests.
  - Click a stop to set a waypoint; right-click it to open Questline. Hover for objectives, XP, and coordinates.
  - Drag the title to move it. Right-click the title to change the sort, and scroll over it to show more or fewer stops (1 to 10, default 5).
  - Uses the same filters as What next? (max level, elites, dungeons, gray quests, and area).
  - Remembers its position, and whether it was open, between sessions.
  - `/questline mini arrow` keeps a waypoint on your next stop automatically (off by default).
  - More commands: `/questline mini 3` (number of stops), `mini lock` / `mini unlock`, `mini scale 1.2`, and `mini reset` (position).

## [1.1.0] - 2026-11-27

### Added
- **What next?** A step-by-step route from where you're standing, and the page Questline now opens to. Each row is one stop (pick up, do the objectives, or turn in) with the quest's level, zone, distance, and XP.
  - **Best route** starts at your position and chooses the stop that earns the most XP for the distance, following each quest from pick up through turn-in. It refreshes as you move.
  - **Sort** by Best route, Most XP, Closest, or Lowest level.
  - **Max level:** choose how far above your level to go (0 to 10 levels; default 2).
  - **Skip elite (+) quests,** on by default, so you won't be sent to a 39+ quest at level 39 without a group. Also skip dungeon quests and hide gray quests.
  - **Where:** this zone only, or anywhere you can walk on your continent.
  - Hover a stop to see its objectives and map coordinates; click it to set a waypoint to the quest giver, the mobs or objects you need, or the turn-in.
  - Shows how much XP the route earns, about how far you'll travel, how much XP you need to level, and how many quests your filters hid.
- `/questline next` (or `/questline route`) opens the planner.

### Changed
- Elite quests show their level with a "+" everywhere in Questline (for example "39+"), the same way the quest log does.
- `/questline` with nothing after it now opens What next? instead of Where to go for XP.

## [1.0.0] - 2026-11-22

First release. Requires Questie.

### Added
- **Where to go for XP:** zones ranked by the XP you can earn right now (quests you can pick up plus quests already in your log), the 25 best quests you can pick up now across every zone, and what unlocks in the next two levels.
- **Quest chains:** every questline in a zone drawn as a top-down tree, colored by status: available now, in your log, done, needs a higher level, or missing an earlier quest. Steps given in another zone are marked.
- **What I'm missing:** every quest in a zone you haven't done, grouped by reason, including the exact earlier quest you need when one is blocking you.
- **Best XP here:** a zone's quests ranked by XP for your level, with who gives each one and where.
- **Quest details on hover:** level, XP for you, quest giver and location, what it leads to, and what's blocking it.
- **Waypoints:** click any quest to set a map waypoint to its quest giver (uses TomTom if installed).
- **Zone list** with your progress in every zone that has quests for you.
- **Commands:** `/questline` or `/oq` to open or close, `/questline here` for your current zone, `/questline xp` for where to go.
- Updates automatically when you accept, turn in, or abandon a quest, and when you level up.

### Known limitations
- WoW Forever's new quests are still being added to Questie's database, so some may be missing or show no XP until Questie adds them.
- Questline reads Questie's internal data. A major Questie update could require a Questline update; if that happens, the affected feature turns off instead of causing errors.
