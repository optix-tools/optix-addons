# Optix

Clean, modern unit frames and action bars for World of Warcraft: Forever, in one addon.

## Install

1. Unzip so the folder sits at `World of Warcraft\_forever_\Interface\AddOns\Optix`
   (`Optix.toc` must be directly inside `Optix`).
2. **Upgrading from the separate OptixUF / OptixBars addons:** leave the old folders in place for one login.
   Optix detects them, disables them, and takes over their settings. Type `/reload` when it asks, then
   delete the old `OptixUF` and `OptixBars` folders.
3. Disable X-Perl, Bartender, or any other unit frame / bar addon.

## One command

| Command | What it does |
|---|---|
| `/optix` | Open settings (tabs for Unit Frames and Bars) |
| `/optix unlock` / `lock` | Move everything at once: frames, bars, XP, micro menu, bags |
| `/optix kb` | Keybind mode for the action bars |
| `/optix test` | Preview party, raid, boss, target, and focus frames with sample data |
| `/optix reset` | Reset all positions |
| `/optix debug` | Aura diagnostics |

`/optixuf` and `/optixbars` open the matching tab directly.

# Unit Frames module

## Unit frame commands

| Command | What it does |
|---|---|
| `/optix` | Open or close the settings window |
| `/optix unlock` | Show movers and a grid; drag frames, mouse wheel nudges (Shift = horizontal), right-click jumps to that frame's settings |
| `/optix lock` | Lock frames |
| `/optix test` | Toggle test mode (shows party, boss, target, etc. with fake data) |
| `/optix reset` | Reset all positions |

The addon also appears in the minimap AddOn compartment menu.

## Frames

Player, Target, Target of Target, Focus, Pet, Party (1 to 4), Raid (up to 40, by group), Boss (1 to 5), plus a class resource bar
(combo points for Rogues and cat-form Druids; it only appears when your class actually has a secondary resource).

## What you can control

**Global:** bar texture (with live previews; any LibSharedMedia texture or font shows up automatically),
font, outline, shadow, health color mode (class/reaction, dark with class-colored loss, health gradient,
or a custom color), background brightness and opacity, border color, drop shadows, aura timer numbers,
Shift+click to focus, party and raid range fading, global scale, class resource bar, and which Blizzard frames
to hide.

**Per frame:** enabled, size, scale, tooltip mode, group spacing and growth direction, health text
format and size, power bar on/off and height, power text format and size, name, level, class-colored
names, portrait (3D, 2D, class icon, or none) and side, cast bar (height, icon, time, detached with its
own mover and width), buffs and debuffs (only mine, only dispellable, position above/below/left/right,
growth, icon size, max, per row, spacing), and indicators (raid marker, leader, combat, resting, role).

**Profiles:** create, switch, reset, and delete. Every character remembers its own profile.

## Secret values

Forever runs on the modern (12.x) engine, and in combat the game can return "secret values" for
health, power, names, auras, and casts. Addons can display them but cannot do math or logic on them. Optix passes
those values straight to the game's widgets (status bars, text, cooldown spirals, duration-driven
cast bars), so frames keep working in those environments. A few cosmetic touches only apply when the
data is readable: difficulty-colored levels, dispel-type debuff borders, and non-interruptible shading
fall back to neutral styling while those values are hidden.

Clique click-casting is registered automatically, though early Forever builds reported click-casting
addons having trouble with secret health values.

## Files

- `Core.lua`: settings, profiles, media, secret-value helpers, Blizzard frame hiding, slash commands
- `Elements.lua`: frame visuals and element updates (health, power, text, portrait, cast bar, auras, indicators)
- `ClassPower.lua`: class resource pips
- `Frames.lua`: secure unit buttons, layout, movers, test mode, events
- `Options.lua`: the settings window
- `Media/`: Optix Smooth and Optix Glass bar textures

# Bars module

## Bar commands

| Command | What it does |
|---|---|
| `/optix bars` | Open or close settings |
| `/optix unlock` / `lock` | Move bars (drag; mouse wheel nudges, Shift = horizontal; right-click opens that bar's settings) |
| `/optix kb` | Keybind mode: hover a button, press a key; Esc clears |
| `/optix reset` | Reset bar positions |

## Your existing setup carries over

Each Optix bar reads the same action slots as a default bar and answers that bar's keybinds:

| Optix bar | Default UI bar | Keybinds |
|---|---|---|
| Bar 1 | Main action bar (pages with stance/form/stealth) | Action Button 1-12 |
| Bar 2 | Bottom Left | Bottom Left 1-12 |
| Bar 3 | Bottom Right | Bottom Right 1-12 |
| Bar 4 | Right | Right 1-12 |
| Bar 5 | Right Bar 2 | Right Bar 2 1-12 |
| Bar 6 | Action page 2 | none (bind with /optix kb) |
| Pet Bar | Pet bar | Pet 1-10 |
| Stance Bar | Stance bar | Stance 1-10 |
| Micro Menu | Micro menu | (clicks forwarded) |
| Bags | Bags bar | (clicks forwarded) |

## Per bar

Enabled, show (always / in combat / out of combat / hidden), button count, per row, size, spacing, scale,
opacity, show empty buttons, mouseover fade with faded opacity, keybind text on/off and size, macro names
on/off and size, stack/charge count size, cooldown numbers on/off and size.

## Micro menu and bags

Optix-style micro menu (your character portrait plus flat icons, or Blizzard's art if you prefer) and a bag
bar with backpack, bag slots, reagent bag, and keyring. Both mirror exactly the buttons the game is
showing, in order, and close gaps when one disappears. Every click is passed securely to Blizzard's own
(hidden) button, so windows open exactly as normal without addon taint. Bags: click to open, drag a bag
onto a slot to equip it; bag borders show item quality, and the backpack shows free space.

## XP, reputation, and pet XP bars

Thin, flat bars with a 1px border and soft shadow, movable like every other bar (`/optix unlock`; they show
as placeholders while unlocked even if you're max level or have no faction watched). Per bar: enabled,
show (always / out of combat / hidden), width, height, scale, opacity, 5% tick marks, mouseover fade, text
(always / on mouseover / never), text format, and size. XP turns blue while you have rested XP, with a
lighter extension showing how far it reaches; it hides itself at max level. Reputation follows the faction
you mark "Show as experience bar" and is colored by standing; click it to open the Reputation panel. Pet XP
shows a hunter pet's experience. Hover any of them for a detailed tooltip.

## Global

Font, bar texture, outline, border color, shadows, scale, proc glow, out-of-range indicator (tint icon or hotkey) and
colors for out of range / no mana / unusable, button lock (Shift-drag to move spells), bar 1 stance paging,
which Blizzard bars to hide (including the default XP and reputation bars). Profiles work like Optix Unit Frames.

## How it works on Forever

- Paging uses Blizzard's attribute driver and the secure button's built-in page inheritance, so it does not
  rely on secure snippets.
- Cooldowns use the game's duration objects, so they keep counting in combat when raw cooldown numbers are hidden.
- Pet buttons: right-click toggles autocast (gold edge means autocast is on).
