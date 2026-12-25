# SHRaidOrganizer

Store raid strategies and assignments in game and post them to chat in one click, without using any macro slots. Built for OctoWoW (1.12 client).

SHRaidOrganizer replaces the weekly raid spreadsheet and the pile of hand-made macros. Pick a raid, dungeon or world boss, build macro-style buttons with any game icon, and post assignments and kill orders to raid, raid warning, party, guild and more.

## Features

- Raid, dungeon and world boss lists for OctoWoW. Dungeons are in level order with level ranges, and world bosses show their location.
- A Personal section (General, Class, PvP, Misc) for your own buttons that are not tied to a raid. Sections are ordered Raids, Dungeons, World Bosses, Personal.
- Unlimited buttons per encounter. The grid scrolls with the mouse wheel or its scroll bar, and you can drag buttons to rearrange them.
- Macro-style editor: name, icon and a multi-line text box. The icon picker offers every icon the game's own macro window offers, with search.
- Raid mark shortcuts (`{Skull}`, `{Cross}` and so on), and a Template button that adds the `/raid ***ASSIGNMENTS***` header to the top of a button. Delete asks for confirmation.
- Paging action bar that follows your selected raid, dungeon or boss. It is scalable (50-200%), holds 1-15 buttons, can be locked, and fades after 3 seconds when idle (fading can be switched off).
- Swap an absent player's name across every button of an encounter in one step.
- Roster tab: import your Raid-Helper composition, invite everyone, and sort them into raid groups. A saved nickname list maps names such as Discord names to character names.
- Share one button, or a whole raid, with another player who has the addon. They are asked first, and what they accept is added to their buttons without replacing any.
- Preview mode to test posts in your own chat instead of the group.

## Install

1. Download this repository as a ZIP, unpack it, and rename the folder to `SHRaidOrganizer` (remove any `-main` ending). Put it in `Interface\AddOns`.
2. Start the game. Open the addon with the minimap button or `/shro`.

**Optional: full icon library.** The addon works on its own. If you also install the [ClassicAPI](https://github.com/brues-code/ClassicAPI) addon (folder `!!!ClassicAPI`), the icon picker offers the full set of about 28,000 icons, the same ones the game's macro window shows when ClassicAPI is present. Without it you still get the icons of your own spellbook and talents plus the game's standard macro icons, and you can always type an icon path by hand.

After an update that adds files, restart the game fully. `/reload` is not enough.

## Using it

1. Use the first dropdown for Raids, Dungeons, World Bosses or Personal, and the second to pick the encounter. The last choice is remembered per category.
2. Click an empty button, give it a name and an icon, and write the text in the editor. One command per line:

```
/raid ***ASSIGNMENTS***
/raid Tank = Name | {Skull},{Cross} = Name
/rw ***KILL ORDER***
/rw {Skull}>{Cross}>{Square}
```

Supported chat commands: `/raid`, `/rw`, `/p`, `/s`, `/y`, `/g`, `/o`, `/bg`. Without assist or leader, `/rw` falls back to `/raid`. Long lines are split automatically.

3. Right-click a button to post it (left-click selects it for editing). The click behaviour can be swapped in Settings, and the tooltip always shows which click does what.
4. Drag a button onto the action bar to keep it within reach. The bar pages with the encounter, so each raid has its own set. Right-click the name above the bar to jump to any raid, dungeon or boss.

### Roster

Import your raid composition from Raid-Helper, invite everyone and sort them into raid groups.

**Export from Raid-Helper**

1. On the Raid-Helper signup post in Discord, click the **Comp** button, then **Visit Site**.
2. On the site, export your composition with the layout **Groups as columns, players side by side** and the **comma** delimiter.
3. Copy the result, open the Roster tab in the addon and paste it in.
4. Use **Invite all** to invite everyone, then **Arrange groups** to put them in the right raid groups.

**How the export is read**

- Each line is one group of five, separated by commas.
- `-` is an empty slot.
- `A / B` means two characters for one person. The one already in your raid is used, otherwise the first is invited.
- If a name in the export is not a character name (for example a Discord name), add it to the Nicknames list once and it is translated from then on.

### Sharing

Press Share next to the name box, type a player name (or use My target), then send the selected button or all buttons of the open encounter. The other player sees an Accept / Decline prompt. A single button is added to the encounter they have open, and a whole raid goes to the same encounter on their side. Nothing they already have is replaced.

The data is sent as hidden whispers and is filtered from the chat windows. A player without the addon would see the raw whisper text, so both players need SHRaidOrganizer.

## Attendance

Merged in from the separate SHAttendance addon. It counts how many times each player has come to each raid, so loot can be limited to the players who show up. It does not need the old addon: the SHAttendance folder can be removed once your records have been imported (see below).

### How the count works

Every raid is counted on its own. Coming to Molten Core does nothing for your Blackwing Lair count.

- Each raid night a player comes to adds 1 to their count for that raid.
- Missing a raid night does not lower the count, as long as they come back in time.
- Missing a set number of raid nights **in a row** (4 by default) puts their count back to 0. The next raid they come to makes it 1.

With the default of 4: a player who comes once, misses 3, comes, misses 2 and comes again is at 3. If they then miss 4 in a row they are back at 0.

Both numbers can be changed at any time in Settings, and either rule can be turned off. With guild sync on, only the guild master can change them:

- **Raids needed to roll on restricted loot**: 3 by default. Turn it off and everyone can roll, while counts are still kept.
- **Missed raids in a row that reset the count**: 4 by default. Turn it off and missed raids never reset anything.

Counts are worked out from the full history every time, so changing a setting, adding someone who was forgotten or deleting a raid night is always reflected right away.

### Recording raid nights

Nothing needs to be done in most cases. When you enter a raid with a raid group, a raid night starts for that raid, and everyone in the raid group is marked present: each time the group changes and once a minute. Anyone who was in the group at any point during the night counts.

- Going back in later that night (after a wipe run, or MC then BWL then MC) carries on the same raid night instead of starting a new one.
- A raid night ends by itself after 12 hours, or when you end it on the **Raid night** tab. Leaving the raid group stops tracking too; joining it again that night carries the same raid night on.
- Back to back raids: zoning into the next raid switches to it by itself, or pick the next raid under **Next raid** on the Raid night tab (or `/shatt start <raid>`). The raid night before keeps everyone it marked.
- Someone on the bench who is not in the group can be added by name.
- With **Only count players inside** on, players in the group but outside the raid are left out.
- When you zone into a raid with a raid group (or form the group inside one), a box asks **Is this a <your guild> raid?** Yes records every raid you enter with that group. No records none of them (`/shatt start` records one after all). The answer lasts until you leave the raid group. If a raid night is already running, because another officer is recording it and most of your group is already on it, you join that night without being asked and no second night is made. The question can be turned off in Settings.

Anyone running the addon in the raid records it. With guild sync on, every officer's records are combined.

### Changing attendance by hand

- **Set a player's count**: click any player on the Attendance tab and type their count. Raids after that count on top of it, and missed raids after it still reset it. Leave it empty to go back to the recorded raid nights. Players with a count set by hand show "set" beside it.
- **Add a player**: on the Attendance tab, use **Add a player or set a starting count** and type a name and a count, like `Fayz 3`. This is the easy way to bring in attendance from before the addon.
- **Add players to a raid night**: on the Raid night tab, or open a night on the History tab. A whole raid can be pasted at once, separated by spaces, commas or new lines (up to 2000 characters).
- **Add a past raid night**: on the History tab, type its date as MM/DD/YYYY (like `12/01/2026`), then who was there.
- **Take a player off a raid night**: shift-click them in that night's list.
- **Delete a raid night**, like a pug that shouldn't count: for tonight's, use **Delete this raid night (a pug)** on the Raid night tab or `/shatt delete`. For an older one, open it on the History tab. Everyone's counts are worked out again without it, and it won't start again by itself that night.

All of these are shared through guild sync.

### Alts

A nickname can list several characters. Typing a saved name again adds another character to it, and clicking a saved nickname in the list fills it in so you can add an alt later. Inviting works through the list in order until it finds a character who is online. Alts count as one player for attendance, shown under the first character listed.

### Guild master approval

In a guild, only the guild master changes attendance directly. When anyone else edits it by hand (add or take off a player, set a count, add or delete a raid night, delete a raid's history), a box first asks them to confirm that the change will be sent to the guild master. It is then shown as **(pending)** at the top of their attendance tabs (click one to withdraw it) and nothing changes for the guild.

The guild master gets a small movable window when a change arrives, and again at login. It says who wants the change and exactly what it does, with **Approve** and **Deny** buttons (and Later to close it for now). It doesn't block anything, so the guild master can keep the attendance tabs open and look around before deciding. Waiting changes are also listed at the top of the attendance tabs: click one to approve it and share it with everyone, shift-click to deny it. Changes wait in a saved queue and are sent again when the guild master is online. Recording who is at a raid works as before and needs no approval. Without a guild, edits apply right away.

### Guild sync

Raid nights are shared with guild members who have the addon, over the hidden guild addon channel. The guild master decides which ranks share, on the attendance **Guild sync** tab. It lists the ranks your guild has, so they can tick Officers only, everyone, or anything in between. Everyone else's addon follows that choice, and the guild master's loot rule too, so every officer sees the same counts.

Nicknames, and the alts on them, are shared the same way. One person only has to enter a nickname or add an alt and everyone who shares gets it. Each character on a nickname is stamped with the time it was added or removed, and the newest change wins, so removing an alt spreads too.

- A player's rank is read from the guild roster, not from what their addon says, so only the chosen ranks can add or change anything.
- When two officers record the same raid night it becomes one raid night with everyone either of them saw.
- Players added, taken off, or raid nights deleted are shared too, and a deleted raid night doesn't come back from someone else's copy.
- It syncs by itself. At login, and every few minutes after a change, the addon sends a one-line summary. Anyone whose records differ sends only the missing raids, so both sides end up with everything. During a raid, new players are shared as they are marked present.
- Until the guild master's addon has shared a choice, the top two ranks (guild master and the rank below) share.
- Only the guild master can change these settings. Everyone else follows them, and guild sharing stays on for them.
- If someone didn't update, the guild master can press **Sync now** on the Guild sync tab. It sends the settings and every raid night to everyone online, and has them send back anything only they have.

### More than one account

All characters on one account already share the same records. To share between accounts on the same PC, SHAttendance does what SHAlts does: with SuperWoW installed, it keeps a small text file in your game folder (`Imports\SHAttendanceSync.txt`). Every account that runs from the same game folder reads and writes that file, so every character on every account sees the same raid nights, counts and settings. Two game windows open at once pick up each other's changes within a few seconds.

Log in once on each account and the rest takes care of itself. It can be turned off on the Guild sync tab. Without SuperWoW the addon still works; each account just keeps its own records (guild sync still shares them between players).

### Using the tabs

The attendance tabs are three side tabs of the SHRaidOrganizer window (Attendance, Raid night, History). Attendance settings and guild sync are pages of the one Settings tab, picked with the Strategies / Attendance / Guild sync buttons at the top. Open them with the side tabs or `/shatt`. Pick a raid from the dropdown at the top, then:

- **Attendance**: everyone who has come to the raid, with their count. Players who can roll are listed first. Hover a player for their history: raid nights attended, missed in a row and a mark for each of the last raid nights.
- **Raid night**: who is here tonight, with buttons to take attendance, add a player, end the night, or start the next raid. When no raid night is going you can start one for any raid.
- **History**: every past raid night for the raid. Click one to see who was there, add a player, or delete it. Shift-click a player to take them off that night.
- **Guild sync**: which guild ranks share attendance, who has been heard from, and Sync now for the guild master.
- **Settings**: the loot rule, how raid nights are recorded and the minimap button.

While in a raid, hovering a player shows their count for that raid on their tooltip. The search box filters players by name.

### Commands

`/shatt`, `/shattendance` or `/attendance`:

| Command | What it does |
| --- | --- |
| `/shatt` | Open or close the window |
| `/shatt start [raid]` | Start a raid night (the raid you are in if no name is given). Ends the one going now, for back to back raids |
| `/shatt take` | Mark everyone in the raid group present now |
| `/shatt end` | End the raid night |
| `/shatt delete` | Delete tonight's raid night, like a pug |
| `/shatt add <names>` | Mark players present at tonight's raid night |
| `/shatt set <raid> <name> <count>` | Set a player's count by hand (no number clears it) |
| `/shatt remove <name>` | Take a player off tonight's raid night |
| `/shatt check <name>` | Show a player's count for every raid |
| `/shatt report [raid]` | Post who can roll in raid chat |
| `/shatt ping` | List guild members who have the addon, and whether they are sharing |
| `/shatt debug` | Show guild sync details, for troubleshooting |

Raid names can be short: `bwl`, `mc`, `ony`, `zg`, `aq20`, `aq40`, `es`, `naxx`.

## Commands

| Command | What it does |
| --- | --- |
| `/shro` | Open or close the window |
| `/shro post <number>` | Post that button of the open encounter |
| `/shro preview` | Toggle preview mode (posts go to your own chat) |
| `/shro bar` | Show or hide the action bar |
| `/shro icons` | Report how many icons were found |

`/raidorganizer` works as an alias.

Attendance commands: `/shatt` (also `/shattendance`, `/attendance`, or `/shro att ...`). `/shatt` opens the attendance tabs. The full list is in the attendance section above, and `/shatt import` copies the records of the old SHAttendance addon.

## Saved data

Everything is stored in the `SHRaidOrganizerDB` saved variable, so your buttons, bar settings and nicknames carry over between sessions. Attendance records are kept in the `att` part of it.

### Moving over from SHAttendance

Leave the SHAttendance addon enabled for one login. When SHRaidOrganizer is enabled, SHAttendance steps aside by itself (nothing of it runs), and SHRaidOrganizer copies its `SHAttendanceDB` records, settings and guild sync choices in at login, once, and only if no attendance has been recorded here yet. After that SHAttendance can be disabled or deleted. Guild sync and account sharing keep using the same channel and the same `Imports\SHAttendanceSync.txt` file, so members still on the old addon keep syncing with you.

## Notes

Made by Fayz. Written for the 1.12 client (Lua 5.0 API).
