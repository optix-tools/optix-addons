## [3.2.6] - 2027-01-01

### Added
- **What your bags and bank are worth.** The bottom of each Optix Bags window shows what everything in it would sell for on the auction house, using the prices from your last Auctionator scan. Hover it for the vendor total too, your most valuable stacks, and how many items have no auction price. Soulbound items count only toward the vendor total. Without Auctionator it shows the vendor total.
- **The guild bank too:** the bottom of the guild bank shows what the open tab is worth on the auction house. Hover it for the vendor price, the most valuable stacks, and a total for every tab you've opened this visit. Its item tooltips get the same stack prices.
- **Stack prices on item tooltips** in Optix Bags: what the stack you're hovering sells for, and what a full stack would, from your Auctionator prices.

### Changed
- The spellbook's expand / shrink arrow is gone again; the spellbook stays at the size you last left it.

## [3.2.5] - 2026-12-31

### Fixed
- The spellbook's shrink and expand buttons are back, beside the close button, in the Optix gray. Optix had hidden them, so once the spellbook opened at full width (two pages, which the game switches to after the talents tab, for example) there was no way to shrink it back to one page. The game remembers your choice.

## [3.2.4] - 2026-12-29

### Added
- **The Legacy window in the Optix look**, all three pages:
  - The Optix panel, title, and close button, with the navy side tabs and no portrait.
  - **Challenges:** the category list as Optix rows under blue header bars (the open one lit blue), and each challenge on a quiet card with its icon in a gear-slot well and its name in the Optix title font.
  - **Reward track:** each reward on a card with its icon in a gear-slot well.
  - **Legacy Tree:** the rings in navy (blue when picked), and each trait's border in Optix colors: green when learned, blue when you can take it, gray when it's locked.
  - The Legacy Points bars as the smooth blue Optix bar, and the gold text in Optix white.
- **Dropdown menus in the Optix look:** the menu a dropdown opens (like the group finder's playstyle list) is navy with an Optix blue edge instead of gold. Its choices use Optix round and square boxes with a blue mark on the picked one, the row under your mouse glows soft blue instead of gold, and the text is Optix white.

- **A fight record for DoT tracking.** In combat, Optix keeps a short running record of your DoT casts, what the game reports on your target (hits, misses, and resists), and each change in what your action buttons show. It's saved with Optix's settings when you /reload, so a fight where the DoT timers went wrong can be looked at afterwards.

- **Optix Bags: Empty bag.** Right-click a bag in the row at the bottom of the bags window and choose **Empty bag**. Optix moves everything in it into free slots in your other bags, one item at a time, so you can swap it for a bigger bag. Soul, herb, and other special bags only take what fits them. If there isn't room for everything, it says how many items are left. Bank bags work the same way while you're at the bank.
- **Optix Bags: buy bank slots.** At the bank, a **+** slot at the end of the bag row buys your next bank bag slot. Its tooltip shows the price, and an Optix box asks you to confirm before it spends anything.
- **Optix Bags: putting a bag away.** The Empty tile now points at a free slot in your fullest bag, never in a bag you're holding. Dragging an emptied bag from the bag row onto the Empty tile no longer says "I can't put that there" (it was trying to put the bag inside itself).

- **The meter starts fresh in each new instance.** Entering a dungeon or raid clears the meter, so the numbers are for this run. Going back into the same instance within 30 minutes of leaving it (a corpse run, or a repair trip mid-raid) keeps them. It's on by default; turn it off with **Start fresh in each new instance** in /optix meter.

- **Ready check window.** When a ready check starts, an Optix window opens with everyone in the group by party, each with a mark for ready, not ready, or still deciding, plus a count ("18 of 20 ready") and a bar for the time left. It stays a few seconds after the check ends, can be dragged anywhere, and remembers where you put it. The hidden game raid frames no longer show through: their ready check marks and their target and threat boxes are hidden too.

### Fixed
- The Legacy window's side tabs have the same navy bevel as every other window's side tabs, the search box no longer overlaps the close button, and the Legacy Tree's three choices on the left keep their pictures.
- The dressing room: its item list and saved-sets panels beside the window are Optix panels instead of the gold side frame, and the "Link Custom Set" button no longer has a second "Link" label printed over it.
- The loot window: every item gets the Optix card, however many there are. Before, items past the second could show the game's white card.
- **Escape no longer sets off "Optix has been blocked".** Some of the game's windows (the guild and communities member list, among others) hand addons hidden color values. Optix's restyling tried to compare them, which is an error, and an error inside the game's own windows left Optix's mark on shared game state that the Escape menu reads. Optix now leaves hidden values alone.
  Optix also no longer opens or closes the game's own windows from its own code, which left the same kind of mark: Optix Bags shows and hides its own window without touching the game's hidden bag frames (the B key still toggles it); clicking the reputation bar no longer opens your character window (press C); and the minimap header's right-click opens the calendar through the game's own calendar button. Left-clicking the minimap header no longer opens the world map (press M).
  The biggest one: the micro menu and bag buttons on Optix's bars used to carry the game's own buttons laid over them. A game button sitting on an Optix-made parent made the game's own code read Optix's frame, so windows opened from those buttons (your character window, the spellbook) carried Optix's mark. That blocked the Escape menu and, in combat, flooded errors from the character window's health and experience bars. Optix's buttons now hand your click to the game's own buttons through the game's secure click instead, and the game's buttons are never moved. (Dropping a bag on a bag button still puts it on.)
  The last one: Optix Bags' "buy a bank slot" question wrote into the game's own popup list, which marked the list as Optix's. After that, every game popup, every item you used from your bags (a campfire, an enchant), and the Escape menu read Optix's mark and could be blocked. The question is now Optix's own box, and the game's popup list is never touched.
- Optix Bags: enchanting materials all sort together with the trade goods. Essences were landing in Consumables because the game gives them a "use" (combining lesser and greater essences), while dusts and shards have none. Elemental materials that combine (motes, say) stay with the trade goods too. Mana oils and other trade goods you really use still go with the consumables.
- The macro window: its icon grid, the selected macro's icon, and the Change Name/Icon, Save, and Cancel buttons no longer vanish behind the window when it's opened in combat. The "Create Macros" title is in the Optix title font, and the close button sits on the title line instead of over the tabs.
- Right-click menus: submenus like **Target Marker Icon** open properly again. Optix's blue menu edge sat inside the menu, which squashed submenus to nothing; it now sits over the menu instead. Submenus get the same Optix look as the menu they open from, and raid marker icons in menus keep their own colors.
- The micro menu buttons respond to clicks again (they did nothing after the change above, because the game acts on mouse down by default and the buttons only listened for mouse up).
- Group finder: the small filter options gear sits beside the refresh button in Optix gray, instead of under the close button.
- Group finder: the check boxes in the dungeon list are proper Optix check boxes (a small flat square with an even one-pixel edge, blue with a white check when picked) instead of tall dark boxes.

## [3.2.3] - 2026-12-29

### Fixed
- Optix Bags: mana oils (and any other trade good you use from your bags) sort with the consumables, next to wizard oils, instead of with the trade goods. Plain materials stay where they are.

## [3.2.2] - 2026-12-28

### Added
- The trade window: the accepted glow is a soft green Optix card, the other player's money sits in an Optix well, and item names use the Optix font. The top matches every other Optix window ("Trade" as the title, no portrait), and like the game's own trade window, each player gets a panel of their own: their name on a header bar, their money, and a bar beside each item slot for the item's name. The other player's panel is a shade lighter, and their money reads "No money offered" until they put some in.

- The mailbox: each mail in the inbox is a whole row you can click anywhere on, with a card that lights blue on hover. The message (writing one or reading one) sits in a darker box like any mail client, clicking anywhere in it starts typing, attachment slots use the gear-slot look, and an open mail is laid out like a mail client: From and Subject on a card under the title, then the message, then the attachments, all on the same edges. On Send Mail the title and the X sit a little higher, clear of the To row. Labels and the subject are in Optix white instead of gold.

- Window tabs along the bottom (Inbox and Send Mail, the character and guild bank tabs, and the rest) are solid instead of see-through: the open one in Optix blue with a bright edge, the others in dark navy, so it's clear at a glance which is open.

- The group finder: its title in the Optix title font, no eye portrait, the role buttons as Optix rings around flat role icons (blue when picked), Optix lines for the separators, and the group list as Optix rows (blue when picked) under an Optix header, in its own box that ends above the Send Message and Group Invite buttons. The Who List page matches: Optix title, Optix gray search icon, and its results as Optix rows with Optix gray invite buttons.
- Check boxes everywhere are a fixed small Optix square, dark when off and Optix blue with a white check when on, instead of stretching with the button.

### Fixed
- `/optix bags` opens your bags (it opened the Bags settings); the settings are `/optix bags options`. `/optix help` lists every command.
- No more stray vertical line through the group finder: the game's tall section divider is hidden instead of drawn as a line.
- Window styling skips the game's protected pieces instead of stopping at them, so the whole trade window gets the Optix look. Your own gold, silver, and copper boxes are protected by the game and keep its look.
- `/optix dump` and the automatic window notes skip the game's protected pieces instead of stopping at the first one.

## [3.2.1] - 2026-12-28

### Added
- The loot window (Items) in the Optix look: Optix panel, title, and close button, with each item in a gear-slot well. It still opens where the game puts it. The panel reaches up to make a proper header, so the title and the X no longer sit on its edge, and each item gets a quiet card that lights blue on hover.

### Fixed
- The damage meter's per-second numbers (DPS, HPS) show one decimal place (429.9) during a fight, instead of long decimals like 429.94049904031.
- The meter's title no longer runs under the fight button: when "Damage per second" doesn't fit, it shows "DPS" (and the like).

## [3.2.0] - 2026-12-28

### Added
- **Optix Bags: every bag in one Optix window**, replacing the game's bags (and Bagnon). /optix bags to open them; settings under Bags.
  - Items are grouped by type: Equipment, Consumables, Trade goods, Quest, Other, and Junk, each under a small header with its count.
  - Each item sits in the gear-slot well, with its quality on the edge. Using, moving, splitting, and selling items work as always (they're the game's own item buttons).
  - Search dims everything that doesn't match. Clean up sorts your bags with the game's own sort.
  - Your reagent bag is part of your bags (not the bank's). A special bag (the reagent bag slot, or a soul, herb, enchanting, ammo, or quiver bag) gets its own section, named for the bag, with its own free-slot tile.
  - The bank follows WoW Forever's bank tabs: the bank's own slots (shown as a chest) and the tabs you've bought, each named in its tooltip.
  - Your keyring sits with your bags, in a Keyring section of its own.
  - Your bags sit in a row at the foot: point at one and the items in it light up; click one to leave its items out. Drop a bag on a slot to equip it.
  - Empty slots show as one slot with how many are free (drop an item on it), or every one if you'd rather.
  - At a banker, your bank opens in its own Optix window beside your bags, with the same look, search, and clean up. Away from one, the Bank chip shows what it held when you were last there.
  - Every character's bags and bank are remembered: click your name at the top to look through an alt's.
  - The B key, vendors, the mailbox, and the banker open and close it just like the game's bags. If Bagnon is still on, Optix Bags offers to turn it off.
- **The game's other windows in the Optix look**, like the character window: professions, the spellbook, talents, friends and guild, the guild bank, vendors, mail, trainers, crafting, inspect, achievements, collections, the dungeon finder, macros, trade, flight maps, books, and the dressing room.
  - They stay the game's own windows: every tab, button, and list works as before, and other addons' panels docked on them are left alone.
  - Parchment, stone, and gilded borders give way to the night sky, with the Optix title and close button.
  - Spell, profession, and other icon buttons get rounded wells, and tabs become chips (the open one lit).
  - Skill and progress bars go flat, search boxes get a rounded well, and dark text written for parchment turns light.
  - Each profession on the professions overview sits on its own card, so the sections read apart. Profession skill bars are real Optix bars built like the unit frames' bars (a dark border, a dark track, and the smooth fill), with the skill text centered on them in a larger size. Unlearn is a quiet word in the card's corner that turns red when you point at it.
  - All the text in these windows uses the Optix fonts, and the game's gold text turns to the Optix text color. Numbers on icons (talent ranks, counts) keep their outline.
  - A window's search box and its filter arrow sit together under the close button, lined up with it.
  - `/optix debug` opens the bug report window again (same as `/optix bugs`); the aura diagnostics moved to `/optix debug auras`.
  - Fixed an error when a tooltip opened over something in the world from the game's protected code.
  - Channel tick marks on the cast bar are easier to see: a bolder white line in a thin dark outline, clear on both the filled and drained parts.
  - Loot rolls (need, greed, pass): Optix panels edged in the item's quality color, the item in a gear-slot well, the Optix font, the smooth blue timer bar, and the roll buttons in quiet Optix squares.
  - The flight master's map keeps its continent picture inside the Optix window and its route lines (both were being cleared away with the old frame art). The map now sits below a proper header, so the title and close button line up as on every other Optix window.
  - The party and raid tools that slide out from the left edge: Optix panel, group and role filters as Optix chips, raid markers in gear-slot wells, the Unit/Ground tabs, dropdowns, chevrons, check boxes, and Leave buttons all in the Optix look.
  - Tabs widen to fit their names in the Optix font (no more "Guild B..."), and their words stay centered like the Optix chips: muted on the others, white on the open one.
  - The guild bank: its crest above the window comes off, its tab icons are lit blue when open (like the character window's), and its Info text sits in one well filling the page.
  - The close button is the clean Optix one, set in from the corner on the same line as the title, here and on the character window. The button that links a profession in chat is an Optix "Link" button, the height of the skill bar, right beside it.
  - Each piece of a window is styled on its own, so a problem with one piece can't leave the rest of the window in the game's look.
  - List rows are styled the moment the game makes them as you scroll, so a new row never shows the game's art first.
  - The game's tooltips sit on the Optix panel instead of the dark box with a silver border (what they say, and their colors, stay the game's).
  - The "World refresh in 7 Minutes" banner takes the Optix panel and fonts, and its small arrow button is an Optix arrow button.
  - The selected recipe in a crafting list stays lit Optix blue, not gold.
  - Windows are styled the moment they open, and again right after each click inside, so a new tab or page never shows the game's art first.
  - The game's standard buttons (Filter, Create, Accept), check boxes, and scroll bars take the Optix look, and the gold category bars in recipe lists become quiet bands with a blue edge. The selected row is lit blue.
  - Every one of these windows can be dragged by any empty spot, and it stays where you put it, even when the game opens another window beside it.
  - Dropdown, page, scroll, and step arrows become small Optix chevrons. The spellbook's expand/shrink button is gone. Talent tabs become chips, and the gilded frames and dividers in the talents window give way to thin blue lines.
  - The side tabs on the professions and character windows keep the game's beveled look, the same on both, with the frame in the Optix navy instead of bronze, with a matching outline on the tabs that aren't open. The character window's stats and equipment tabs are all the same size, outlined, with the open one lit blue.
  - On the professions overview, the cooking, fishing, and first aid spells sit right under their bars instead of at the foot of the card.
  - The character window's stats scroll bar, the arrow that shows and hides the stats, and the buttons beside each gear slot that open its gear choices (with the equipment manager) take the Optix look: a quiet rounded strip with a chevron pointing away from the slot. The gear choices they open sit on the Optix navy panel, each in a gear-slot well (the "put in bags" choice too), with the slot's highlight in Optix blue.
  - Spell borders, profession side tabs, and reagent slots stay styled when the game redraws them, and the selected tab or side tab is lit blue.
  - The game's confirmation boxes (such as "Would you like to save the equipment set?") take the Optix panel, buttons, and fonts. Only their look changes, so the Escape key keeps working.
  - The equipment manager's New Set, Equip, and Save buttons are Optix buttons, and its sets are Optix list rows (the chosen one lit blue), each set's icon in a gear-slot well.
  - The zoom, turn, and reset buttons over your character are quiet Optix squares, their icons in Optix gray.
  - The character window's other tabs (Reputation, Skills, PvP, Statistics, Currency) keep the character window's section headers (a soft blue strip), and get the Optix check boxes, buttons (Next Rewards too), and scroll bars. Their bars are the unit frames' smooth bar: skill ranks in Optix blue, reputation in a color for each standing (red for Hated through orange, gold, and greens to blue for Revered and violet for Exalted), and the title stays Optix white on every tab.
  - The minus and plus marks that open and close a list's sections are Optix gray (the game's old red squares beside Statistics' groups become the same marks), and text the game colors gold through its font turns to the Optix text color too.
  - The first time each window opens in a session, Optix notes its layout (written out on /reload), which helps finish the look of each window.
  - Windows that load when first opened are styled as they appear. Switch it off under Bars → General → Style the game's other windows (then /reload).

### Changed
- American spelling throughout: color, gray, canceled ("Class colors" in the meter settings, "Pull canceled" in raid warnings).

## [3.1.0] - 2026-12-28

### Added
- **Optix Meter: a damage meter in the Optix look.** Class-colored bars with rank, name, amount, per second, and share, in a small night-sky window you can drag and size. Click its title for damage, DPS, healing, HPS, absorbs, damage taken, interrupts, or dispels, and the chip beside it for this fight, overall, or any earlier fight the game still holds (by name, with its length). The reset button beside Report clears every fight (click it twice, so a stray click doesn't). It reads the game's own meter (the same numbers as the built-in meter and Details), so you can turn those off and use this one. During a fight the game seals the numbers from addons: the bars and amounts still move, and the share and per-second figures fill in when the fight ends. Settings under Meter in /optix: size, background, bar height, text size, class colors, rank, per second, share, lock, and show only in a group or in combat.
- **Report the meter to chat.** The Report chip on the meter (or `/optix meter report`) sends a tidy list to party, raid, instance, guild, officer, say, or a whisper, with a preview first: `Optix · Damage done · Current fight (1:23)`, then `1. Randy Rootkit  365.2K  (4.40K/s, 69%)`. Straight to chat: `/optix meter report damage party`.
- **Report a bug from inside the game: `/optix bug`.** It's also at the bottom of the settings sidebar. The window gathers your game version, every Optix addon's version, and any recent errors from Optix addons, and makes a link you paste into your browser. The link opens a bug report on GitHub with all of it already filled in. Nothing is sent from the game, and you can see everything that goes into the report before you submit it.
- **Optix tells you when it hits an error.** The first time an Optix addon has a Lua error or a blocked action, a line in chat says so and points to `/optix bug`. Optix only notes errors from Optix addons, never other addons, and it works alongside BugSack and the game's own error window.
- **The character window in the Optix look.** The character window (C) takes the night sky: the stone frame, portrait ring, and parchment give way to the Optix panel, gear slots sit in rounded wells, section titles use the Optix title font, and stats read as soft labels with bright values. It's still the game's own window, so every tab and button works as before, and other addons' buttons on it (Pawn, for one) are left alone. Turn it off under Bars, General ("Style the character window"), then /reload.
- **Report a bug** in the Titan Panel menu.
- **Errors survive a /reload.** The last 10 are kept until you clear them in the report window.

### Fixed
- **Closing an Optix window with Escape no longer gets an addon blamed.** Optix windows closed on Escape through the game's own list of windows, and on WoW Forever that made the game refuse to stop your casting and pop up "has been blocked from an action only available to the Blizzard UI". Each window now takes the Escape key itself. (In combat, Escape is left to the game.)

## [3.0.1] - 2026-12-28

### Fixed
- **The settings window draws all its text the first time it opens.** On the first open after logging in, some sidebar names and card titles could come out blank until you closed and reopened it; the fonts now load at login.

## [3.0.0] - 2026-12-27

### Changed
- **Addons with their own window say so.** The settings for Map, Questline, and Gear Inspector have a bold button in the addon's color at the top of every page ("Open the map", "Open Questline", "Open Gear Inspector"), and the same button sits under the addon's sections in the sidebar.
- **The Titan Panel menu lists every Optix addon you have,** built from the settings window, so a new Optix addon appears there by itself. Each addon opens to its sections and its own buttons (open the map, the mini guide, swap fishing gear, equip every upgrade, rhythm lane on or off...). Titan's show icon / show label options no longer appear twice.
- **The Raid Lead panel and the quest and gossip windows** wear the same night sky, with Cinzel titles.
- **One settings window for every Optix addon.** A new night-sky window, in the style of the Optix logos: a sidebar with every Optix addon you have and its sections, and the settings on the right in cards. Checkboxes are now switches, short lists are a row of choices, and sliders and colors are easier to read. Each addon keeps its own accent color.
- **Search every setting.** Type in the search box at the top of the window to find any setting in any Optix addon; click a result to jump to it.
- **/optix opens it all.** /optix opens the settings for every Optix addon, and /optix followed by an addon's name goes straight to it: /optix uf, /optix bars, /optix dps, /optix gear, /optix map, /optix questline, /optix angler. Each addon's own command still works.
- **Bars are grouped.** Bars 1 to 6 share one section with a 1–6 switch at the top, and so do Pet and Stance, Micro menu and Bags, and XP, Reputation and Pet XP, so the list is shorter.
- **Unlock, Test mode / Keybind mode, and Reload UI** sit at the top of every Unit Frames and Bars page.

## [2.7.19] - 2026-12-26

### Added
- **Raid groups are labeled.** Each raid group with anyone in it now shows "Group 1", "Group 2" and so on above it (beside it, if your groups grow sideways), so you can tell groups apart at a glance. Turn it off under Raid in /optix: Show group numbers.
- **Channel ticks on the cast bar.** Channels like Mind Flay, Drain Life, Drain Soul, Arcane Missiles, Blizzard, Hellfire, and Tranquility now show a mark on the cast bar for each tick, so you can see when the next one lands and clip a channel right after a tick. Turn them off per frame under Cast bar: Channel ticks.

## [2.7.18] - 2026-12-26

### Fixed
- **Character window tabs no longer come up empty.** Currency (and other tabs) could open blank until you reloaded. With Optix holding the micro menu buttons, the game's own micro menu was left with a hidden button that had no position, and when a window opened, the game's micro menu code tried to compare that position and errored partway through opening the window. Optix now makes sure every button it leaves behind has a position, so that code runs clean.

### Added
- **A Request Stop button on flight paths.** The game's own button sits on its main action bar, which Optix hides, so it went with it. Optix now shows its own while you're flying (Request Stop: land at the next flight master) or in a vehicle you can leave, beside your stance bar if it's showing, else just above Bar 1.

## [2.7.17] - 2026-12-25

### Fixed
- **The cast bar no longer vanishes mid-cast.** Pressing a spell while you were already casting or channeling (or one that wasn't ready) made the game report a failed cast, and the bar showed "Failed" and then hid, staying gone until your next cast started. Those presses are now ignored while your cast carries on, and if the bar does hide while you're still casting, it comes straight back.

## [2.7.16] - 2026-12-22

### Fixed
- **The raid lead window shows who the master looter is.** On Forever the game reports the loot method as a number, which the Looter box didn't recognize, so it stayed on "-" even after you picked someone. It now reads the looter correctly and updates as soon as you pick one.
- **The raid lead window's marks work in dungeons and raids.** Forever keeps marking to the game's own code there, so clicking a mark set off the "Optix has been blocked" warning. The marks are now secure buttons that work anywhere, in combat too. Because of that, the window waits for combat to end before it shows, hides, or folds.

## [2.7.15] - 2026-12-21

### Fixed
- **Bar 1 switches with your form on Forever.** Forever doesn't flip the action bar when you change form or stance, so bear form left you on your caster bar. Optix now pages bar 1 by the form you're in: cat 7 (prowling 8), bear 9, moonkin 10; battle 7, defensive 8, berserker 9; rogue stealth 7. Put your bear abilities on bar 1 while in bear form once, and they stay there.
- **Clicking a form you're in takes you out of it.** The stance bar cast forms by spell ID, which Forever ignores when you're already in that form, so there was no way back out from the bar. It now casts them by name, the same as typing /cast Bear Form, so clicking the form you're in takes you out.
- **The stance bar stays where you put it.** When locked, the bar shrinks to just the forms you have, and it shrank toward its middle, so a druid with one form saw it jump several buttons to the right. It now keeps its left edge, and its first button sits exactly where it was while unlocked.

## [2.7.14] - 2026-12-21

### Fixed
- **Every addon's map button joins the minimap's row.** Buttons an addon makes by hand instead of through LibDBIcon (Quest Pilot's, for one) were left floating where the round map used to be. They now sit with the others in the row under the minimap.

## [2.7.13] - 2026-12-18

### Fixed
- **Right-click turning works everywhere again.** Once Optix moves the minimap out of the game's corner frame, that empty frame could be laid out far bigger than the map (on a new character it covered the bottom half of the screen) and caught your clicks, so holding the right mouse button there didn't turn the camera. It now lets clicks through.

## [2.7.12] - 2026-12-17

### Added
- **Gear for riding.** Optix puts on your "Riding" equipment set when you mount and your "Default" set when you're back on foot, however you get off: clicked off, knocked off, or by attacking. Your mount needs no macro, just cast it as usual (the game won't change gear while you cast, so a macro can't do it in one click). In combat the swap waits until combat ends. Under Behavior in `/optixbars`: turn it off, or use other set names from the game's equipment manager.

## [2.7.11] - 2026-12-17

### Fixed
- **Quest windows with several quests from one NPC** no longer throw a Lua error (shown 29 times in one session): the quest picker's rows are tinted again, gold for quests to pick up and brighter for ones to turn in.

## [2.7.10] - 2026-12-16

### Added
- **Quest and gossip windows in Optix's style, with a quest look.** Talking to an NPC, taking a quest, and turning one in now use a dark panel with a warm gold theme: a gold-edged title bar with the quest "!" by the NPC's name, a thin gold inner edge, and a soft warm glow under the title. In the NPC's list, quests sit on gold-tinted rows in gold text (brighter when ready to turn in, muted while still in progress) and plain conversation options are light blue, with a highlight under the pointer. Text is light on dark with gold headings. Buttons: the way forward (Accept, Continue, Complete) is solid Optix blue, the way out (Decline, Cancel, Goodbye) a lighter gray, both brighter on hover and dimmed when they can't be clicked. Same windows and behavior; turn it off under General in `/optixbars` (then /reload). It stays off when ElvUI is styling them.

## [2.7.9] - 2026-12-15

### Added
- **Optix on Titan Panel.** With Titan Panel installed, an Optix button joins your Titan bar. Left-click it for a menu straight to any Optix settings page (unit frames, raid frames, Raid Lead, action bars, minimap), to unlock or lock frames and bars, test mode, and keybind mode, plus Optix Map, Optix Questline, Optix DPS, and Optix Angler if you have them. Right-click for Titan's usual options for the button.

## [2.7.8] - 2026-12-15

### Added
- **Raid frames.** In a raid, Optix shows its own compact raid frames, one block of five per raid group. **Each group moves on its own:** unlock frames and drag any group where you want it (test mode shows all eight); "Line up the groups" under Raid puts them back side by side. Members stack down (or up, right, or left) within their group. Each frame has class-colored health, a thin power bar, the name, role, leader and raid target icons, and up to two small debuffs you can dispel in its corner, with the game's dispel-type borders. Members out of range fade like the party frames do. Blizzard's raid frames are hidden (the raid manager tab for markers and ready checks stays); turn that off under General, Hide Blizzard frames.
- **Raid Lead panel**, for leading a raid (or a party). It shows while you lead the group or assist in a raid, and moves with Unlock frames:
  - **Loot:** loot method (free for all, round robin, master looter, group loot, need before greed), the quality threshold, and who master loots.
  - **Ready check**, a **pull countdown** (the game's own big countdown for everyone where the game offers it, otherwise counted down in raid warnings; right-click to cancel), **All assist**, and **To raid** for a party.
  - **Marks:** the eight raid target icons, to mark your target in one click (or clear it).
  - **Raid warnings:** type one and press Enter, or click one of six saved ones (right-click to edit it before sending). Set your saved warnings, the pull length, and raid warning or raid chat under Raid Lead in `/optix`.
  - Click its title bar to fold it away.
- **Minimap in Optix's style:** a square map with a thin dark border and soft shadow (no round frame, north arrow, or zoom buttons; the mouse wheel zooms), and a slim bar under it with the zone in its PvP color, your coordinates, and the clock (click for the world map, right-click for the calendar). Tracking and the calendar sit in the map's top corners and mail in the bottom left. Addon buttons are gathered from around the edge into a tidy row of flat squares under the bar, always shown or only when you point at the minimap. Settings under Minimap in `/optixbars`; it stays off if Leatrix Plus's minimap options or another minimap addon is already restyling it.
- **Move key for action buttons:** hold it and drag a button to move its spell to another slot. While it's held, clicking a button does nothing, so it never casts by accident on the way to a drag. It's Ctrl by default (choose Ctrl, Alt, Shift, or the game's own pick-up key under General in `/optixbars`); Shift-drag could cast the spell before the drag began.
- Debuffs (and buffs) on any frame can now sit **inside the frame's corner**, as raid frames use them.

## [2.7.7] - 2026-12-15

### Fixed
- **Doubled DoT icons over mobs.** Optix's DoT icons and the game's own debuff icons were drawn in the same spot above enemy nameplates. While Optix is showing its icons on a nameplate, the game's debuff row on that nameplate is now hidden, and it comes back as soon as Optix's icons go away.

## [2.7.6] - 2026-12-14

### Fixed
- **Windows opened in combat went behind the unit frames.** The game won't let addons move unit frames in combat, so now the window comes up instead: a window you open mid-fight (character, quest log, spellbook, and the like) is lifted above your unit frames while it's open, then put back when you close it. Windows the game protects are left alone.

### Added
- **`/optix mem`:** measures every loaded addon's memory for 10 seconds, then lists the fastest-growing addons and the largest ones. Use it to track down an addon that's leaking memory.
