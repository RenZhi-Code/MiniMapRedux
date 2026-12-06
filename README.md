# MiniMap Redux

MiniMap Redux gives World of Warcraft a cleaner minimap. It tucks the clutter of addon buttons into a tidy bar and adds data texts: small readouts such as the clock, gold, durability and your guild count. Type `/mmr` to open the settings. The first page is an overview of what's on and off, and you can click any line to go to its settings.

It runs on Retail, WoW Forever and the Classic versions (Classic Era, TBC, Wrath, Cataclysm and Mists). Data texts for things a version of the game doesn't have, such as Mythic+ keystones on Classic, simply aren't offered there.

## The minimap

- Square or round, with scale and opacity settings.
- A border with adjustable thickness, in a colour you pick or your class colour.
- An option to fade the minimap in combat or out of combat, or hide it in combat completely. Hovering over it always brings it back.
- Choose which of Blizzard's minimap icons to show: mail, calendar, crafting orders, instance difficulty, the expansion button and the addon compartment.
- Zoom buttons shown, hidden, or shown only when you hover. When they're hidden, the mouse wheel still zooms.
- An option to drag the minimap around, which is mostly useful on versions of the game without Edit Mode.

## Button bar

Addon buttons that normally sit around the edge of the minimap are gathered into one bar. You can put the bar on any side or corner of the minimap, lay it out horizontally or vertically, set the button size and background opacity, and have it hide until you hover. Blizzard's own buttons can be included as well. If an addon loads late, "Collect buttons now" picks up its button. Turning collection off puts every button back where it came from.

## Data bars

There's a bar attached to the minimap, plus up to ten more bars you can place anywhere and lock in place. Each bar has its own opacity and font size. On the Assignments page you choose which bar each data text goes on, or hide it. Turning data bars off completely frees everything they use.

### Data texts

- **System:** memory use, with the heaviest addons in the tooltip, FPS and latency, session stats (time, experience and gold gained, with hourly rates), time played, and game volume (click to mute).
- **World:** zone, coloured by PvP status, coordinates, the clock in local or realm time and 12 or 24 hour format, the calendar with pending invites, and movement speed.
- **Character:** gold across all your characters plus the Warband bank, durability with your worst item called out, repair cost, experience and rested experience, bag space, item level, talents, loot specialization (click to change it) and professions.
- **Social:** online guild members, grouped by zone in the tooltip, friends on WoW and Battle.net, and new mail with the sender's name.
- **Factions:** watched reputation, currencies, and renown.
- **Dungeons and PvP:** your Mythic+ keystone and rating, Great Vault progress, raid and dungeon lockouts, Delves, PvP rating, quest log count, your house and its level, and queue timers from the QueueMaster addon if you use it.

The gold tracker remembers each character's money. If a character transfers or is renamed, old entries can be left behind, and the `/mmr gold` commands let you tidy them up.

## Slash commands

| Command | What it does |
|---|---|
| `/mmr` | Open the settings |
| `/mmr bar` | Show or hide the button bar |
| `/mmr buttons collect` | Collect minimap buttons again |
| `/mmr databars on`, `/mmr databars off` | Turn the data bars on or off |
| `/mmr showbars` | Bring back the first data bar if it has gone missing |
| `/mmr gold` | List each character's gold |
| `/mmr gold remove N` | Remove entry N from that list |
| `/mmr gold prune` | Remove old entries for this character left behind by a transfer or rename |
| `/mmr gold reset` | Clear the list. Each character is added again the next time you log in on it |
| `/mmr reset` | Reset all settings (asks first) |

## Installing

Download the latest release and unzip it into your `Interface\AddOns` folder, so that you end up with `Interface\AddOns\MiniMapRedux`. Then restart the game or type `/reload`.

## Licence

All rights reserved. You are welcome to download and use the addon, but please do not copy, change or re-upload it without permission. See the LICENSE file for the details.
