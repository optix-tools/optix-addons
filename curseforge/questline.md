# Optix Questline

**See every quest chain, find what you've missed, and know where to go for the most XP.**

Optix Questline is a companion to **Questie** for World of Warcraft: Forever. Questie shows you where quests are; Questline shows you how they connect, which ones you've skipped, and which zone is worth your time right now. It also brings its own quest tracker and waypoint arrow, in the Optix look.

**Requires [Questie](https://www.curseforge.com/wow/addons/questie).**

## Where to go for XP

The page Questline opens to:

- **Best zones for your level,** ranked by the XP you can earn right now from quests you can pick up plus quests already in your log
- **The best quests you can pick up now,** across every zone, with XP for your level
- **What unlocks in the next two levels,** so you can plan your route

## What next?

A route through your quests, stop by stop, and a **mini guide**: a small, movable window with your next few stops, so the big window doesn't have to stay open while you quest. It can point the arrow at your next stop on its own.

## Quest chains

Every questline in a zone, drawn as a tree from first step to last:

- **Blue:** available now
- **Yellow:** in your quest log
- **Green:** done
- **Gray:** needs a higher level
- **Red:** missing an earlier quest

Steps given in another zone are marked, so you can see when a chain starts somewhere else.

## What I'm missing

Every quest in a zone you haven't done, grouped by why:

- Available now
- In your quest log
- Missing an earlier quest, with the exact quest you need
- Needs a higher level
- Skipped because you took an alternative
- Not available to you (reputation, profession, or another requirement)

## Quest tracker

Your quest log on the side of the screen: quests grouped under their zones, each with its level, dungeon or raid tag, objectives, how far away the next step is, and who to turn it in to. Click a quest for a waypoint; right-click to track, share, link, or abandon it. It can turn off Questie's tracker and the game's own, so it's the only one on screen.

## Waypoint arrow

An arrow that points the way, with the name, the distance, and about how long until you're there. It turns from green (straight ahead) through gold to red (behind you) and moves on to the next waypoint when you arrive. It answers `/way` first, using TomTom's syntax, and can take over waypoints other addons send to TomTom, so there's one arrow on screen.

## Every quest at a glance

- **Hover** any quest for its level, XP for you, who starts it and where, what it leads to, and exactly what's blocking it.
- **Click** to set a waypoint to the quest giver.

## Commands

| Command | What it does |
| --- | --- |
| `/questline` (or `/oq`) | Open or close the window |
| `/questline here` | Open your current zone |
| `/questline xp` | Where to go for XP |
| `/questline next` | Your route |
| `/questline unskip` | Put skipped quests back in your route |
| `/questline mini` | Show or hide the mini guide |
| `/questline mini 1`-`10` | How many stops the mini guide shows |
| `/questline mini lock`, `unlock`, or `reset` | Fix, move, or reset the mini guide |
| `/questline mini arrow` | Point the arrow at your next stop on its own, on or off |
| `/questline mini along` | Quests along the way in the mini guide, on or off |
| `/questline mini scale 0.6`-`1.6` | The mini guide's size |
| `/questline tracker` | Show or hide the quest tracker |
| `/questline tracker lock`, `unlock`, or `reset` | Fix, move, or reset the tracker |
| `/way 45.2 33.1 Title` (or `/oway`) | A waypoint in your zone |
| `/way Elwynn Forest 42 65 Title` | A waypoint in another zone (`/way #1429 42 65` by map number) |
| `/way list` / `/way clear` | List or clear your waypoints |
| `/optix questline` | Open the settings |
| `/questline help` | List the commands |

## Notes

- Questline reads Questie's quest database, so Questie must be installed and enabled.
- WoW Forever adds over 1,000 new quests, and Questie is still filling in its data for them. Some new quests may be missing or show no XP until Questie adds them.
