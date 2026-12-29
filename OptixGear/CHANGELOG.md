# Optix Gear Inspector

## [1.1.2] - 2026-12-28

### Fixed
- **Battleground rewards follow the PvP rep switch.** The six battleground quartermasters (Samuel Hawke, Rutherford Twing, Illiyana Moonblaze, Kelm Hargunth, Thanthaldis Snowgleam, Jekyll Flandring) stand outside the battlegrounds, so what they sell (Highlander's Epaulets, Dryad's Wrist Bindings, Advisor's Ring and the rest) was counted as an ordinary vendor item and showed up with PvP rep off.
- **The Raids switch brings in raid gear.** Where gear comes from is learned from what you've seen drop, GearQuest, and Forever Leveling BiS, and none of them covers raids, so raid gear had no source and was always left out. Bind-on-pickup epics at level 60 from the raid tier (item level 65 and up, above every dungeon's epics) now count as raid drops when nothing else is known about them, so turning Raids on fills Best in slot with raid gear. Anything with a known source keeps it.
- **Every item in Best in slot shows its icon again**, not a red question mark. Once an item's stats were saved between sessions, its icon was no longer read; icons now come from the item's ID, which the game knows even for gear you've never seen.
- **No more repeats in a slot's choices.** The item lists can hold several versions of the same item under one name (Dryad's Wrist Bindings came up three times with different stats); only the best of them is listed now.

## [1.1.1] - 2026-12-28

### Fixed
- **The Abyss Shard (or anything else) no longer pops up as an upgrade over a trinket you're wearing.** The game sometimes returns nothing for a worn item's link, and that slot was then treated as empty, so anything looked like an upgrade (the "+12.0" was the shard's whole value). What you wear is now read from the equipped slot itself, the same tooltip you see when you point at it. While a slot still can't be read, nothing is suggested for it or the slot it pairs with, and Gear Inspector looks again a moment later.
- **Pressing Escape no longer brings up "OptixGear has been blocked from an action only available to the Blizzard UI."** The "Leave out this item?" question used the game's own popups, and setting one up quietly marked the Escape key as touched by an addon, so Escape could no longer stop a cast or a targeting circle. The question now has its own Optix box, which leaves the game's popups alone.

## [1.1.0] - 2026-12-28

### Added
- **Gear Inspector has its own item database.** Best in slot no longer needs GearQuest Forever. The list of gear comes from WoW Forever's own game tables: 5,000 wearable items up to level 60, plus 1,241 crafted items with their profession and skill. Each item's stats are read from the game's tooltip and kept, so they're ready the next time you log in.
- **It notes where gear comes from as you play.** Visiting a vendor notes what they sell and what it costs. Taking a quest notes its gear rewards, and looting notes what each creature or chest dropped, along with a drop chance once you've looted it a few times. These notes count as sources straight away. Before each release they're merged into the database the addon ships with. You can turn it off under Best in slot in the settings, which also shows how much has been noted.
- **Both sources are used while the database fills in.** When GearQuest Forever or Forever Leveling BiS is installed, Optix asks them about anything it doesn't know yet. Every source line says where it came from: "seen" (your own notes), "GearQuest", or "Forever BiS". Bind-on-equip gear with no other source shows as Auction House or world drop.
- **Report a bug from inside the game: `/optix bug`.** It gathers your versions and any recent Optix errors into a filled-in GitHub bug report. Nothing is sent from the game.
- **"Not for me" on the upgrade note.** Click it and that item is never suggested again. Settings, General brings them all back.

### Changed
- **Only gear your class can wear is suggested:** your armor type, with mail or plate from level 40, and your weapon types.
- **Best in slot looks at gear up to 20 levels below yours, plus however far ahead you've set.** Anything older couldn't be the best anyway.
- Includes 1.0.2's fix, which reads each item's real stats from the game.

### Fixed
- The Abyss Shard (and others like it) being suggested in place of a better trinket you wear. Right after login the game can send a half-loaded tooltip with no stats, and that piece was scored as worth nothing for the rest of the session. A read now only counts once it shows the item's slot, and nothing is suggested while something you wear is still loading.
- **Closing an Optix window with Escape no longer gets an addon blamed.** Optix windows closed on Escape through the game's own list of windows, and on WoW Forever that made the game refuse to stop your casting and pop up "has been blocked from an action only available to the Blizzard UI". Each window now takes the Escape key itself. (In combat, Escape is left to the game.)
- **A trinket with an on-use effect you're wearing is never pushed aside by a weaker passive one.** Weakness Analyzer's "Use:" effect wasn't counted, so Abyss Shard could look like an upgrade over it. On-use effects now count for their average value (what they give, times the share of the time they're up), and a worn on-use trinket stays put, since when it's worth pressing is your call.
- **Crit wording like "with all spells and attacks" is read.**
- **Gear read right after login is read again once the game has it.** The game can answer with a near-empty tooltip for an item it hasn't loaded yet; that read was kept for the whole session, so a worn trinket (Royal Seal of Eldre'Thalas, for one) could score 0 and anything looked like an upgrade over it.

## [1.0.2] - 2026-12-28

### Fixed
- **Best in slot reads each item's real stats from the game.** Once the game has an item, Gear Inspector scores it from its own tooltip instead of the GearQuest list. Older GearQuest Forever versions list only an item's first Equip line, so gear like Arcanoweave Cloak lost its +16 spell damage and dropped out of the top choices. Where the game hasn't sent an item yet, the list's stat table now fills in whatever the Equip text left out.

## [1.0.1] - 2026-12-28

### Fixed
- **The upgrade note no longer runs its text under the Equip button.** It's a little wider and taller, and the item name and gain line stop short of the button.
- **The settings window draws all its text the first time it opens.** On the first open after logging in, some sidebar names and card titles could come out blank until you closed and reopened it; the fonts now load at login.

## [1.0.0] - 2026-12-27

### Changed
- **The close button on the Questline and Gear Inspector windows closes the window** (it was hiding only the header).
- **Addons with their own window say so.** The settings for Map, Questline, and Gear Inspector have a bold button in the addon's color at the top of every page ("Open the map", "Open Questline", "Open Gear Inspector"), and the same button sits under the addon's sections in the sidebar.
- **The Gear Inspector window and the upgrade note wear the night sky:** the Optix header with Cinzel title, rounded buttons and source chips, and a slightly wider window so item names fit.

### Fixed
- **Trinkets with an on-use effect score correctly.** Some WoW Forever trinkets (Weakness Analyzer, for one) put their "Use:" and "Equip:" text in the same line, and Gear Inspector skipped the whole line, so the trinket counted for nothing and weaker trinkets (like Abyss Shard) showed up as upgrades. Every "Equip:" effect is now read wherever it sits.

### Added
- **Gear in your bank counts too.** "In your bags" is now "Bags & bank": each time you visit a banker, Gear Inspector notes the gear in your bank (the game only shows it while the bank is open) and weighs it with what you carry. Anything better there shows "in your bank": while the bank is open you can put it on straight from the window; otherwise the button says "In bank" so you know to fetch it. Turn it off in /optix gear: Include gear in my bank.
- **One settings window for every Optix addon.** A new night-sky window, in the style of the Optix logos: a sidebar with every Optix addon you have and its sections, and the settings on the right in cards. Checkboxes are now switches, short lists are a row of choices, and sliders and colors are easier to read. Each addon keeps its own accent color.
- **Search every setting.** Type in the search box at the top of the window to find any setting in any Optix addon; click a result to jump to it.
- **/optix opens it all.** /optix opens the settings for every Optix addon, and /optix followed by an addon's name goes straight to it: /optix uf, /optix bars, /optix dps, /optix gear, /optix map, /optix questline, /optix angler. Each addon's own command still works.
- **Gear Inspector settings.** The play style it scores for, upgrade notes, tooltip lines, the Best in slot sources, how far ahead to look, choices per slot, and bringing back items you left out.

## [0.2.0] - 2026-12-27

### Added
- **The top choices for every slot.** Best in slot isn't always within reach (a raid your guild doesn't run, a dungeon you can't get a group for), so click any slot in Best in slot to fan out its top 3, 4, or 5 choices: each with its score, its main stats for your play style, how much it beats what you wear, and where it comes from. "Open all" fans out every slot at once; pick how many choices under "Choices per slot".
- **Mark what you can't get.** Right-click a choice to leave it out (it asks first): the next one moves up, everywhere it counts (best in slot, Where to go). Everything you've left out sits in a red "Can't get" list at the bottom, each with a Bring back button (or Bring all back); the "Can't get" button at the top shows how many and jumps there.
- The list scrolls once it's taller than the screen.

## [0.1.0] - 2026-12-27

### Added
- **The best gear you're carrying, for how you play.** Optix Gear Inspector reads your talents to work out your spec, and scores every piece in your bags you can wear with stat weights for that spec's play style: a warlock draining mobs solo wants stamina and regen, one tanking with the voidwalker more stamina and intellect, a destruction warlock crit. Feral druids pick cat or bear, priests shadow or healer, warriors and paladins damage or tank, and every class gets its own. Pick a different play style from the menu any time.
- **A window with every upgrade** (/optixgear): each slot shows what you wear, the best thing in your bags for it, how much better it is for your style, and which stats change, with an Equip button. Equip all puts on every upgrade at once. Tick "Show all slots" to see slots with nothing better too.
- **Rings, trinkets and weapons are picked properly:** rings and trinkets as the best pair (never two of a unique item), weapons as a whole set (a two-hander against a main hand with a shield, off-hand item, or a second weapon if you can dual wield).
- **Only gear you can wear counts:** anything the game marks in red (level, class, armor or weapon skill) is left out.
- **An "Upgrade found" note** when you pick up something better, with its own Equip button.
- **Best in slot, and where to get it.** A second view scores every piece of gear your class can use on Forever with your play style's weights, and shows the best for each slot at your level (or up to ten levels ahead), how much it beats what you wear, and exactly where it comes from: the boss and dungeon with its drop chance, the quest, the profession and skill, the vendor (and the reputation it needs), or the Auction House for Bind on Equip drops. Switch sources on and off: dungeons, raids, crafting, BoE and world drops, quests, vendors, and battleground reputation. Hover a slot for the item and two runners-up; "Where to go" lists the dungeons and raids with the most upgrades for you. It reads its item list and sources from GearQuest Forever (which must be installed and enabled) and drop chances from Forever Leveling BiS when that's loaded; the scores are Optix's own.
- **A line on item tooltips** with the item's score for your style and how it compares with what you're wearing in that slot.
