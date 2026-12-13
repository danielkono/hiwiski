---
title: Boards & the wall tablet
description: 'Start boards every family member arranges for themselves, and a dashboard for the wall tablet in the hallway: no sign-in, readable from two metres.'
weight: 40
scene: start-board
lead: A start board for every member and a dashboard for a wall tablet.
---

## The start board

Tiles for calendar, week, lists and boards — or a pinboard instead of the tiles. Every member arranges their own, and each of their devices on its own: widgets on the phone, a pinboard on the tablet. A single list can be ticked off right on its tile; on a pinboard everything opens and ticks as on the pinboard itself.

{{< scene name="start-board" live=true height=560 >}}The sample family's start board.{{< /scene >}}

## The wall tablet

One dashboard per member, in the browser under an address of its own: no sign-in, no app, with high contrast and large type. The screen stays on, and the board updates itself.

{{< scene name="dashboard" height=500 >}}The dashboard on the wall tablet.{{< /scene >}}

## The tiles

Clock, calendar, week, task lists, shopping list, Kanban board, recipe of the day, wiki page and note.

## How to

{{< steps id="arrange-start-board" title="Arrange your start board" >}}
1. Open **Account → Customise → Start page**.
2. Add tiles with **+ Calendar** or **+ Tasks** — or choose a pinboard under **Pinboard** to show instead of the tiles. The tiles stay as they are. With **Choose part**, move and zoom the pinboard until what the start page should open on fills the screen, then tap **Use**.
3. Tap a tile to set it up: which calendars, which lists, how wide.
4. Back on the start page you see what you set up. Only your own start page changes, and only on this device; a new device starts from the start page you changed last.

{{< scene name="start-setup" live=true height=560 >}}Try it: add a tile.{{< /scene >}}
{{< /steps >}}

{{< steps id="wall-tablet" title="Set up a wall tablet" >}}
*You need:* a server.

1. Create a member of its own for the tablet, for example "Hallway", and share with it the lists and calendars it should show.
2. Sign in as that member and open **Account → Dashboard**. Set the number of columns and arrange the tiles — or choose a pinboard under **Pinboard** for the tablet to show instead, and with **Choose part** the part of it the tablet opens on.
3. The dashboard's address is at the top. Open it in the tablet's browser, for example through **Show as QR**.
4. Put the browser in full screen. The board keeps the screen awake.

If the tablet is lost or the address has been passed on: **Regenerate** makes the old address invalid at once.
{{< /steps >}}

## Good to know

- Whoever knows the address sees the board. It does not expire and can be regenerated at any time.
- Where the tablet shows a pinboard, its tasks and shopping are ticked off and Kanban cards moved — in the tablet member's name and only as far as it may tick off. Nothing else opens there or is edited.
- If the server cannot be reached, the tablet keeps the last state with "last updated 14:32"; a pinboard is then there to look at only.
- Without a server there is no wall tablet.
