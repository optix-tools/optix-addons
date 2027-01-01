# Optix Chat

## [0.3.1] - 2027-01-01

### Fixed
- Optix Marketplace's hidden channel never shows up as a channel in the sidebar.

## [0.3.0] - 2026-12-31

### Added
- **Channel groups.** Right-click any channel in the sidebar to move it into a group, start a new group with it, or take it out of one. Each group has its own header inside Channels: click it to fold the group away, right-click it to rename it, move it up or down, or remove it. A **World** group starts out holding the numbered channels (General, Trade, Defense, Services, and the rest) and starts folded.
- A folded group or section shows the total unread count on its header (an @ if your name came up), instead of listing every channel with news, so folding really saves room.

### Changed
- **New channel order:** Guild, Officers, Party, Raid, and Instance at the top, then Loot, Nearby, the numbered channels and your groups, with Combat and System at the very bottom.
- **Whispers sit at the top of the sidebar,** newest first, so they're never pushed out of sight by channels. Settings > Window > **Whispers above channels** puts them back under Channels.
- Whispers keep their newest-first order after a /reload. A whisper with no new lines since the last session used to lose its time and drop to alphabetical order.

## [0.2.5] - 2026-12-29

### Fixed
- **Raid chat (and other chat) no longer shows each line twice.** When more than one of the game's chat windows shows the same channel, the line reached Optix Chat from each of them and was shown twice. Now each kind of chat is taken from just one of the game's chat windows, which works even in boss fights, where the game hides the words from addons. Outside fights, the same line said by the same person within half a second is also shown once. Someone really repeating themselves is still shown.

## [0.2.4] - 2026-12-28

- **Combat shows everyone.** A new setting (Messages > Combat channel) picks what Combat shows: Everyone (all damage, healing, and casts in the combat log, the new default), My actions, or Done to me. It sets the game's own combat log filter (adding an "Everyone (Optix)" filter to the game's list), which takes effect after a /reload.
- Combat lines show up as they happen, instead of in bursts: the game's combat log keeps running (invisible and out of the way) instead of being hidden, since the game pauses it while it's hidden.
- Select isn't offered on Combat: the game protects combat log text, so it can be shown but not copied.

## [0.2.3] - 2026-12-28

- **Every roll goes to Loot.** Typed rolls ("Zell rolls 45 (1-100)") now land in Loot with the need and greed rolls, instead of System.
- **The Combat channel fills in again.** The game adds its combat log lines in a way the chat couldn't see, so Combat now reads them straight from the game's combat log a few times a second.

## [0.2.2] - 2026-12-28

- American spelling throughout ("Class colors for names").

## [0.2.1] - 2026-12-28

- Linking a quest from Optix Questline's tracker or Optix Map opens the message box on the conversation you're in with the link already in it.
- **Select text with the mouse.** The Select chip at the top switches the conversation to plain text: drag across the lines you want and press Ctrl+C (Ctrl+A takes everything). Done or Escape switches back. /ochat copy does the same.
- The message box and the label in front of what you type ("Tell Zell Zidane:", "Guild:") now use the same font and size as the chat text, and change with the Text size setting.
- **Choose what's kept across reloads and logins.** History and copy has a switch for each kind of chat. Guild, Officers, Party, Raid, Instance, and whispers are kept by default. Trade, General, and the other public channels, plus Nearby, Loot, and System, are off, since they'd save a lot of lines nobody reads again. Combat is never kept. Turning one off also forgets what's saved for it.
- The Layout setting's name is no longer cut off.
- The message box no longer writes over its "Message General" hint. The hint hides while you type, and the box clears away when you're done, instead of leaving its last channel and text showing.
- Lines are now sorted by the kind of chat they really are, not guessed from their text. Crafting ("... creates ..."), loot, and money go to Loot instead of filling System, and experience and reputation go to Combat.

## [0.2.0] - 2026-12-28

Chat is now one window laid out like Microsoft Teams.

- **Sidebar:** your channels under **Channels**, and one entry per person under **Whispers**, newest first. Each entry shows an unread count, or an @ when someone says your name. Click a header to fold it away. Point at a whisper to close it with its x.
- **Channels:** Nearby (say, yell, and emotes), Guild, Officers, Party, Raid, Instance, and every channel you've joined (General, Trade, LFG, and the rest). There are also three new ones: **Loot** for loot, money, rolls, and crafting; **Combat** for damage and healing from the combat log, plus experience and reputation; and **System** for game and addon messages. Party, Raid, Officers, and Instance show when you're in one or they have something new.
- **Conversation:** the channel's name at the top (Guild shows how many are online), its lines on the right without the repeated [Guild] tag, and a "Jump to latest" chip when you've scrolled up. Item, spell, and quest links show their tooltip when you point at them.
- **Message box:** pick a channel or a whisper and what you type goes there. It's the game's own edit box, so slash commands, links, and tab-completion all work. Starting a whisper with /w opens that person's conversation.
- **History** is kept per channel and per whisper, and your whisper list comes back after a reload.
- Drag the top bar to move the window and the bottom-right corner to resize it. Settings cover the background, font, text size, scale, locking the window, and resetting it. /ochat show, hide, and reset work too.
- The game's chat windows stay loaded but hidden. To make sure every kind of chat reaches the new window, the main chat window is set to receive all of them. The old restyled layout is still available: set **Layout** to **Game's windows**.

## [0.1.0] - 2026-12-28

The first build. Optix Chat restyles the game's own chat windows, so docking, moving, resizing, and the game's chat menu all keep working.

- **Look:** a dark rounded panel behind each chat window, chip tabs with the selected one lit, and a rounded edit box, which can sit above the tabs. Background strength, the Outfit font, and hiding the chat buttons are in the settings.
- **Channel names:** short ([Guild], [Trade]), letters ([G], [2]), or the game's full names.
- **Timestamps** in front of every line (14:05, 14:05:09, or 2:05 pm); the game's own timestamps are turned off while these are on, and come back if you turn them off.
- **Names:** class colors in every kind of chat, and no brackets around names.
- **Web links** turn blue and are clickable; a click opens a box with the link selected, ready for Ctrl+C.
- **Your name highlighted** in chat, plus any words you add, with an optional sound when someone says them.
- **Copy:** a Copy chip when you point at a chat window (or /ochat copy) shows its lines as plain text.
- **History:** each chat window shows its last lines again after a /reload or a new login. Whispers can be left out, and /ochat clear forgets it.
- Settings are in the Optix window: /ochat or /optix chat.
