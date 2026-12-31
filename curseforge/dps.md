# Optix DPS

**Know exactly what to cast next.**

Optix DPS watches your target, your DoTs, your cooldowns, and your procs, and shows the spell that does the most damage right now. It highlights that spell on your action bars, shows the next two after it, and tells you why. It never casts anything for you: every cast is still your own key press.

**Requires [Optix](https://www.curseforge.com/wow/addons/optix-complete-ui) 2.6.0 or later.** Install the module for your class too (for example, **Optix DPS - Warlock**). It loads automatically, only on that class.

## The next-spell box

- **Now, next, and after:** the spell to cast now (large), plus the two after it
- **Your keybind** on each spell
- **Why:** a one-line reason under the box ("Corruption is missing or about to fall off")
- **Out of range** spells are tinted red
- **Rhythm lane** (optional): your next spells scroll toward a hit zone, each timed to the moment you should press it, with every press graded Perfect, Great, Good, or Late
- Drag it anywhere with `/optixdps unlock`, then `/optixdps lock`. Choose 1 to 3 spells and a size.

## On your action bars

The button for the next spell gets a bright teal frame on your Optix bars, so you can keep your eyes on the fight.

## Rotations you can read and change

The **Rotation** tab lists your spec's priority, top first, with what each step does and when it applies. Don't like a step? Turn it off and Optix DPS won't suggest it.

`/optixdps why` explains the current suggestion and why every higher step was skipped.

## Talent builds

- The **Talents** tab shows your build level by level: what's done, where your next point goes, and any talents that differ from the build
- A **chat reminder** when you level up tells you where your new point goes
- A **marker in the talent window** points at your next talent
- It never spends points for you

## Pre-fight checks

Out of combat, small icons above the box flag anything you forgot: your armor buff, your pet, a Healthstone, a weapon stone, or low reagents.

## Raid buff check

In a raid, out of combat, a small panel lists everything you're missing, with how many of each you're carrying:

- **Buffs from your raid:** Arcane Intellect, Fortitude, Mark of the Wild, and the Blessings that fit your role, only when that class is in the raid
- **Your flask**, picked for your role
- **Your elixirs, one line per kind,** since they stack: spell power, your school, crit, and mana for casters; agility, strength, and attack power for melee; armor and health for tanks
- **Food** and a **weapon oil or stone**

It works out your role from the group, your talents, or your spec (or pick it yourself), folds away in combat, and comes back on a ready check. Turn it on for dungeons too, or off, in **Raid buffs**. `/optixdps buffs` opens it anywhere.

## Smarter with Optix

Optix DPS uses Optix's DoT tracking (which keeps working in combat, when WoW Forever hides your debuffs from addons), the DoT forecast (no new DoTs on a mob your DoTs will already kill), proc detection, and the count of enemies fighting you (area spells at three or more).

## Commands

| Command | What it does |
|---|---|
| `/optixdps` (or `/odps`, `/optix dps`) | Settings, rotation, and talents |
| `/optixdps why` | Explain the current suggestion |
| `/optixdps lock` / `unlock` / `reset` | The next-spell box |
| `/optixdps toggle` (or `on`, `off`) | Suggestions on or off |
| `/optixdps rhythm` | The rhythm lane on or off |
| `/optixdps talents` | Your talent build |
| `/optixdps buffs` | The raid buff check |
| `/optixdps report [type] [channel]` | Send the Optix damage meter to chat, for example `/optixdps report dps party` |

## Classes

Install the module for your class:

- **Optix DPS - Druid**
- **Optix DPS - Hunter**
- **Optix DPS - Mage**
- **Optix DPS - Paladin**
- **Optix DPS - Priest**
- **Optix DPS - Rogue**
- **Optix DPS - Shaman**
- **Optix DPS - Warlock**
- **Optix DPS - Warrior**
