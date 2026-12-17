# SHRaidOrganizer

Store raid strategies and assignments in game and post them to chat in one click, without using any macro slots. Built for OctoWoW (1.12 client).

SHRaidOrganizer replaces the weekly raid spreadsheet and the pile of hand-made macros. Pick a raid, dungeon or world boss, build macro-style buttons with any game icon, and post assignments and kill orders to raid, raid warning, party, guild and more.

## Features

- Raid, dungeon and world boss lists for OctoWoW. Dungeons are in level order with level ranges, and world bosses show their location.
- Unlimited buttons per encounter. The grid scrolls, and you can drag buttons to rearrange them.
- Macro-style editor: name, icon and a multi-line text box. The icon picker offers every icon the game's own macro window offers, with search.
- Raid mark shortcuts (`{Skull}`, `{Cross}` and so on) and an assignments / kill order template.
- Paging action bar that follows your selected raid, dungeon or boss. It is scalable (50-200%), holds 1-15 buttons, can be locked, and fades after 3 seconds when idle (fading can be switched off).
- Swap an absent player's name across every button of an encounter in one step.
- Roster tab: paste a roster, invite everyone, and sort them into raid groups. A saved nickname list maps names such as Discord names to character names.
- Share one button, or a whole raid, with another player who has the addon. They are asked first, and what they accept is added to their buttons without replacing any.
- Preview mode to test posts in your own chat instead of the group.

## Install

1. Download this repository as a ZIP, unpack it, and rename the folder to `SHRaidOrganizer` (remove any `-main` ending). Put it in `Interface\AddOns`.
2. Start the game. Open the addon with the minimap button or `/shro`.

After an update that adds files, restart the game fully. `/reload` is not enough.

## Using it

1. Use the first dropdown for Raids, World Bosses or Dungeons, and the second to pick the encounter. The last choice is remembered per category.
2. Click an empty button, give it a name and an icon, and write the text in the editor. One command per line:

```
/raid ***ASSIGNMENTS***
/raid Tank = Name | {Skull},{Cross} = Name
/rw ***KILL ORDER***
/rw {Skull}>{Cross}>{Square}
```

Supported chat commands: `/raid`, `/rw`, `/p`, `/s`, `/y`, `/g`, `/o`, `/bg`. Without assist or leader, `/rw` falls back to `/raid`. Long lines are split automatically.

3. Click a button (or use the Post button) to send it. The click behaviour can be swapped in Settings.
4. Drag a button onto the action bar to keep it within reach. The bar pages with the encounter, so each raid has its own set. Right-click the name above the bar to jump to any raid, dungeon or boss.

### Roster

Open the Roster tab, paste your roster and use Invite all and Arrange groups.

The expected format is one group of five per line, separated by commas:

- `-` is an empty slot.
- `A / B` means two characters for one person. The one already in your raid is used, otherwise the first is invited.
- If a name in the export is not a character name, add it to the Nicknames list once and it is translated from then on.

If your composition tool has export options, choose "Groups as columns, players side by side" with a comma as the delimiter.

### Sharing

Press Share next to the Post button, type a player name (or use My target), then send the selected button or all buttons of the open encounter. The other player sees an Accept / Decline prompt. A single button is added to the encounter they have open, and a whole raid goes to the same encounter on their side. Nothing they already have is replaced.

The data is sent as hidden whispers and is filtered from the chat windows. A player without the addon would see the raw whisper text, so both players need SHRaidOrganizer.

## Commands

| Command | What it does |
| --- | --- |
| `/shro` | Open or close the window |
| `/shro post <number>` | Post that button of the open encounter |
| `/shro preview` | Toggle preview mode (posts go to your own chat) |
| `/shro bar` | Show or hide the action bar |
| `/shro icons` | Report how many icons were found |

`/raidorganizer` works as an alias.

## Saved data

Everything is stored in the `SHRaidOrganizerDB` saved variable, so your buttons, bar settings and nicknames carry over between sessions.

## Notes

Made by Fayz. Written for the 1.12 client (Lua 5.0 API).
