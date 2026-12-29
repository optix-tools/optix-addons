# Optix Map Changelog

## [1.1.2] - 2026-12-28

### Fixed
- Right-clicking the map where the game gives no position no longer shows an error.

## [1.1.1] - 2026-12-28

### Added
- **Right-click the map for a menu.** Right-clicks are caught anywhere over the map, even where a label or another layer lies on top, and the zone under the cursor is found from its outline wherever the game won't say.
  - Point Optix Questline's arrow at that spot (or mark it, without Questline), with its coordinates.
  - Add a note there.
  - Clear the marked spot.
  - Zoom out. Shift-right-click still zooms out straight away.
- **Map notes.** A note is a colored dot with its title, in one of five colors, with an optional line of text. Notes are kept for every character.
  - Point at a note to read it.
  - Click it to point the arrow there.
  - Right-click it to edit or delete it.
  - Switch them off under On the map → Your notes.

### Changed
- Clearing the marked spot (right-click it) also clears the arrow's waypoint there, so it doesn't come back.
- American spelling throughout: color, gray, centered.
- "Mark on map" in a quest preview also points Optix Questline's arrow there, when it's installed.

### Fixed
- **The quest log button (and the map key) closes the map again.** Pressing it a second time used to reopen the map instead of closing it. Opening the map for a quest (from the tracker, a link, or Questie) still keeps it open on that quest.

## [1.1.0] - 2026-12-28

### Added
- **The quest list beside the map matches Optix Questline's new quest tracker.** Zones have small fold arrows with their quest count on the right. Each quest shows its level tag in its difficulty color ([60D] and [60R] when Questline is installed), its objectives indented underneath (finished ones in green), and "Ready to turn in" in green. The game's checkbox is now a small round tracking toggle, and the scroll bar is the slim Optix one.
- **Right-click a quest in the list** to track or stop tracking it, show its details, share it with your group, link it in chat, or abandon it (the game asks you to confirm). Shift-click now links it in chat.
- Linking a quest in chat works even when the message box is closed: it opens on the chat you're in (your whisper, in Optix Chat) with the link in it.
- **Report a bug from inside the game: `/optix bug`.** It's also at the bottom of the settings sidebar. The window gathers your game version, every Optix addon's version, and any recent errors from Optix addons, and makes a link you paste into your browser. The link opens a bug report on GitHub with all of it already filled in. Nothing is sent from the game, and you can see everything that goes into the report before you submit it.
- **Optix tells you when it hits an error.** The first time an Optix addon has a Lua error or a blocked action, a line in chat says so and points to `/optix bug`. Optix only notes errors from Optix addons, never other addons, and it works alongside BugSack and the game's own error window.

### Fixed
- **Closing an Optix window with Escape no longer gets an addon blamed.** Optix windows closed on Escape through the game's own list of windows, and on WoW Forever that made the game refuse to stop your casting and pop up "has been blocked from an action only available to the Blizzard UI". Each window now takes the Escape key itself. (In combat, Escape is left to the game.)

## [1.0.1] - 2026-12-28

### Fixed
- **The settings window draws all its text the first time it opens.** On the first open after logging in, some sidebar names and card titles could come out blank until you closed and reopened it; the fonts now load at login.

## [1.0.0] - 2026-12-27

### Changed
- **Addons with their own window say so.** The settings for Map, Questline, and Gear Inspector have a bold button in the addon's color at the top of every page ("Open the map", "Open Questline", "Open Gear Inspector"), and the same button sits under the addon's sections in the sidebar.
- **The map window wears the night sky too:** the Optix header with Cinzel title, rounded buttons, and the same look for the quest log beside the map, the boss list, the floor bar, and boss cards.
- **One settings window for every Optix addon.** A new night-sky window, in the style of the Optix logos: a sidebar with every Optix addon you have and its sections, and the settings on the right in cards. Checkboxes are now switches, short lists are a row of choices, and sliders and colors are easier to read. Each addon keeps its own accent color.
- **Search every setting.** Type in the search box at the top of the window to find any setting in any Optix addon; click a result to jump to it.
- **/optix opens it all.** /optix opens the settings for every Optix addon, and /optix followed by an addon's name goes straight to it: /optix uf, /optix bars, /optix dps, /optix gear, /optix map, /optix questline, /optix angler. Each addon's own command still works.
- **Map settings are split into General, On the map, Quests, and Paths and gathering.** Herbs, ore and fishing pools are a row of three choices instead of a button you click through. The gear on the map still opens them, and so does /omap options.

## [0.1.14] - 2026-12-23

### Fixed
- **Every zone is clickable on the continent map.** Clicking some zones (Ashenvale and the Barrens) lit them up but didn't zoom in. A big zone can need little or no zoom from a region view, so the click did nothing; it now always takes you to the zone you click. A zone the game won't place on the map still zooms in on the spot you clicked.

## [0.1.13] - 2026-12-22

### Fixed
- **The map clears the character window's side tabs.** When it slid aside for the character window, it stopped at the window's edge, so the tabs sticking out past it (reputation, currency and the rest) stayed covered. It now moves past anything that sticks out of the window it's making room for.
- **The map clears Forever Leveling BiS too.** With its gear window open beside the character window, the map now slides past that as well. Any other panel opened just beside those windows counts too, not only one butted right up against them. Closing one of those panels with its own close button slides the map back.

## [0.1.12] - 2026-12-21

### Fixed
- **Quests show on Zephras Isle.** The island is a zone with no continent over it, and Optix Map only looked for quests in a continent's zones, so it found none there: no quest areas, no quest markers, no zone name. The island now counts as its own zone.

## [0.1.11] - 2026-12-21

### Fixed
- **Zephras Isle shows its terrain.** The new starting island had no terrain pictures in Optix Map's list, so it fell back to the game's drawn parchment map. It now draws the island's real ground close up, like everywhere else.

## [0.1.10] - 2026-12-17

### Fixed
- **Ironforge and the Undercity show their own maps.** Both are built inside the ground, so the terrain only showed the mountain (or the ruins) over them. Inside one, the map now shows the city's own map filling the window, as the game's map does, with you, your quests, and everything else on it. Zoom out past it to get back to the continent; leave the city and the map follows you back out. (`/omap city` reports what it found, if a city's map doesn't show.)

## [0.1.9] - 2026-12-17

### Fixed
- **The open quest keeps up.** The quest you're reading in the side panel now updates as you make progress (an objective ticking to 1/1, or the quest becoming ready to turn in), staying where you'd scrolled to, instead of showing what it said when you opened it.

## [0.1.8] - 2026-12-17

### Changed
- **The map makes room for every game window on the left,** not just quests: your character window, professions, the spellbook and talents, vendors, trainers, the bank, mail, the auction house and more, and any addon's panel docked beside one (like a gear list next to your character). It slides past all of them and goes back when they close. The option is now "Move aside for game windows". Windows whose place the game hides from addons are skipped rather than stopping it, and `/omap room` shows what the map sees on the left if it ever doesn't move.

### Added
- **Clicking a quest shows where it's turned in.** A quest ready to turn in takes the map straight to the quest giver who takes it (the nearest one, from Questie's data). One still in progress takes it to its objective area as before. With no spot from the game, the map goes to the turn-in. Zoomed far out, it comes in close.

## [0.1.7] - 2026-12-17

### Added
- **The whole world:** zoom out past a continent and the map carries on out to Blizzard's world map, with both continents on it, in one smooth zoom (the same spot stays under the cursor at the same size). Drag it around, hover a continent to light it, click one to fly into it, or scroll in over one to zoom straight into the spot under the cursor. Your position shows on it too. There's also a World button beside Kalimdor and Eastern Kingdoms; the right-click and "-" zoom out to it as well.

- **The zoom, at the bottom of the map:** how far in you are in words (World, Continent, Region, Zone, Close, or Dungeon) and how many yards across the view is.

### Fixed
- **The map opens cleanly:** the quest list is there from the first frame, at its final size, and the opening zoom is exact straight away. Before, the map opened full width and then snapped narrower as the list came in a moment later. The default opening zoom is now 1,100 yards across.
- A label in Options ran past the window's edge; it's shorter now (the rest is in its tooltip).
- **The map always opens on you,** close up and following, even if you left it zoomed out (or out on the world map). A quest clicked in a tracker, or a marked spot, still opens it there.
- **Every zone clicks through:** zones the game won't place in the world itself (Mulgore and The Barrens among them on WoW Forever) lit up under the cursor but did nothing when clicked. Their place is now worked out from where the game draws them on the continent map, so a click zooms to them like any other (and their names show on the map).

## [0.1.6] - 2026-12-16

### Added
- **The map makes room for quest windows:** when a quest or gossip window opens over Optix Map on the left side of the screen, the map slides to its right, and goes back to where you keep it when the window closes. Your saved spot never changes (drag the map while it's moved aside and the new spot is yours). Turn it off with "Move aside for quest windows" in Options.

### Fixed
- **Flight points that aren't in WoW Forever are gone** (Northpass Tower and others from later expansions): the game's list of flight points still has them, so the map now shows only those with a flight master by them in Questie's data, plus any you already know.

## [0.1.5] - 2026-12-16

### Fixed
- **Clicking a quest in Questie's tracker** opens it in Optix Map's quest list, with its details and the map moved to it. Before, the game's own map flashed open and closed and Optix Map came up without the quest. The game's map no longer flashes at all when Optix Map takes its place.

## [0.1.4] - 2026-12-16

### Added
- **Click any "!" for the quest's details**, even one you can't take yet: the quest panel shows its level and name, whether you can pick it up now (or what it still needs), who gives it, its objectives, its requirements with a check or cross for each earlier quest and your level, the quest it leads to, and its reputation reward. "Mark on map" pins the quest giver. (The story and item rewards appear once the quest is in your log; the game sends them only then.)

### Fixed
- Clicking a quest's pin on the map now opens its details; it had quietly done nothing.

### Changed
- **Only quests you can pick up:** the "!" now come from the game's own list of quests you can start in each zone (the one Blizzard's map uses), so a quest whose earlier steps you haven't done no longer shows. Questie's "!" are still shown in any zone the game lists nothing for, and turn-ins and objectives are unchanged. Hover a "!" for its quest line. Turn it off under Options ("Only quests you can pick up now") to always use Questie's; `/omap offers` lists what the game says you can pick up where you are.
- **Quest areas are see-through:** the highlighted area of the quest you hover or pick is lightly shaded (15% instead of half), with its outline kept strong, so the terrain under it shows. Set how solid it is with "Quest area shading" in Options.

## [0.1.3] - 2026-12-15

### Added
- **Marked spots:** clicking a quest in Optix Questline's Next list (or its "Set waypoint") opens Optix Map on where to go (the quest giver to pick it up, where to do it, or where to turn it in), close up, with a blue map pin and the step's name. The pin stays until you right-click it, mark another, or type `/omap unmark`. Other addons can use it too: `OptixMap.Mark(uiMapID, x, y, title, open)`.
- **The safest path there:** a dashed line on the map (and dotted on the minimap) from you to the marked spot, keeping to roads where it can (from where the game paints its road textures) and steering around hostile mobs (with a wider berth the higher they are above your level, and none for gray ones), cliffs and mountains, and deep water or lava. Mobs come from Questie's data and the ground from the game's own terrain heights. It's found again whenever you wander off it; hover the pin for its length. Turn it (or the minimap part) off in Options.

## [0.1.2] - 2026-12-15

### Added
- **Dungeon and raid entrances:** a purple swirl at every dungeon's door and an orange one at every raid's, WoW Forever's new instances included (Dalaran, The Drowned City, Blackmaw Hold, Hyjal Summit and more). Hover for the name and level range (colored for your level; shared doors like Blackrock Mountain list everything behind them). Click to open its map.
- **Maps for WoW Forever's new instances** (Blackmaw Hold, The Drowned City, Dalaran, the Hall of Thanes, Ruins of Lordaeron, Shaper's Terrace, Krol'dok Stronghold, Excavation Site: Wetlands): the floor maps players drew for OpenMap, shown from OpenMap's folder when it's installed (enabled or not), credited to their artist, with each instance's bosses listed.
- **Your party on the map:** a dot in each member's class color with their name, moving as they move (raids too, as smaller dots). Hover for their level, class and zone; dead or offline members are faded.

## [0.1.1] - 2026-12-15

### Added
- **Your corpse on the map:** while you're dead or a ghost, a gravestone marks where your body is (hover it for how far away it is). It goes away once you're alive again. Can be turned off in Options.

### Changed
- **Every turn-in uses the game's own "?" button.** Turn-ins Questie knows but the game doesn't mark were drawn with a different icon; they now use the same button, and a quest is never marked twice.

## [0.1.0] - 2026-12-15

First release: a fast world map for WoW Forever that shows the real world.

### The world
- **Real terrain close up:** roads, rivers, cliffs, buildings and towns from the game's own map images. Zoomed out, Blizzard's painted continent takes over.
- **Real water:** sea, lakes and rivers colored by their true depth from the game's own map files, with turquoise shallows, deep open ocean, foam along the shore, and lava, fel, slime and swamps in their own colors. Docks, piers and moored ships show through.
- **Opens on you,** close up, at a zoom you choose in Options. The crosshair button (top right) brings you back and follows you again.
- **Click a zone to zoom to it,** with Blizzard's zone highlight; zone names with level ranges colored for your level.
- Your zone and coordinates in the title bar, and the zone and coordinates under the cursor.

### Quests
- **Blizzard's own quest markers** where the game puts each quest: "..." while you work on it, "?" when it's ready to turn in.
- **Quest areas:** hover a quest (on the map or in the list) to light up where to go; click it to keep it lit and make it the quest the game follows. Right-click tracks or untracks it.
- **Quest log beside the map** (the Quests button), in its own column: quests grouped by area, with the area you're in open and first, each with its objectives, progress and a box to track it.
- **Quest details:** what to do, the story and the rewards (with gold and silver icons, and gear you can hover, click, link or try on), plus Track, Share and Abandon.
- **Questie's pins** (quests to pick up, objectives) with Questie's own tooltips, when Questie is installed.

### Dungeons and raids
- **Maps of every classic dungeon and raid** (26 instances, 62 floors); WoW Forever has none of its own. Inside one, the map opens to the floor you're on and follows you between floors.
- **Bosses list** on every dungeon map, and boss skulls on the floors.
- **Boss card:** hover a boss for its level, its quests (hover for what to do, click one you have to open it) and its loot with icons (hover for the item, click to pin its description, shift-click to link, ctrl-click to try it on). Click a boss to pin its card.
- A Dungeons button to look at any dungeon's map from anywhere.

### Getting around and gathering
- **Flight paths** your faction can use; the ones you know are lit, learned each time you open a flight master.
- **Boats and zeppelins:** every dock and tower with where it goes; click one to jump to the other end.
- **Herbs, ore and fishing pools:** every known spawn point close up, for your professions; the ones you can gather are bright, the next ones up dimmed.

### Light and fast
- Only what's on screen is drawn, from reused textures, and nothing runs while the map is closed.
- **Replaces Blizzard's map:** the M key, quests clicked in the tracker and anything else that would open Blizzard's map open Optix Map instead. One setting gives them back.
- Options (the gear, or `/omap options`): opening zoom, window scale, and everything on the map.
