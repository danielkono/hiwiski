# Changelog

What changed from one version to the next, for the administrator of a family's
instance. The website shows the released versions under "What's new" and the release
candidates under "Preview" (docs/development/website.md, "What's new"); the GitHub
release of a version, or the pre-release of a candidate, carries its section.

Every `feat/…` or `fix/…` branch adds its entry under **Unreleased** — on a release
branch in its candidate's section — written for a family administrator rather than as
a commit subject. *Upgrade notes* say what has to be done or known when updating: a
new `.env` variable, a change to the compose file or the Caddyfile, a rollback that is
not possible, a minimum app version. A release branch turns **Unreleased** into the
candidate's section, and the release gives it its date (`tool/changelog.sh`,
docs/releasing.md).

## Unreleased

## 2026.1.16 — Release candidate {#2026.1.16}

### Added

- **Pictures offline.** Phones and tablets now keep a small preview of every picture
  the member can see, fetched after each sync and in the background, so that offline
  a picture never opened on the device still shows. Offline, a picture the device does
  not have is no longer loaded with a spinner and a warning, only a quiet placeholder;
  it appears by itself once the device is online again. While a picture loads, its
  preview stands in. *Account → Storage → Previews of all pictures* sets their size
  on each device — S (the default), M or L, the same size as a picture shown in a page:
  the larger, the sharper and the more space — or switches them off, for a device that
  should keep only the pictures opened on it.

- **Pinboards.** A new kind of wiki page: its text as on any page, and below it a
  pinboard that grows out of its preview to full screen when opened, and back into it
  when closed. You move around and zoom with fingers, trackpad or mouse wheel — on a
  touch screen also by tapping twice and dragging — and search what is on it, the hits
  in order as they lie, alphabetically or by when they were made. Moving and zooming
  stay smooth in the browser too, with lists, weeks and photos on the board; a photo
  turns sharp once the board is still. With **Edit**, three buttons in a quarter
  circle in the bottom right corner hold what there is to add, draw and do:
  - **Elements:** text written right on the board; notes in Markdown, their text
    placed top, middle or bottom, left, centre or right, their lines filling the box
    inside the shape or following the shape itself; pictures in their own shape,
    several chosen at once side by side; links showing their target's title or its
    content; members of the family in a circle; and **calendar weeks** — one or more
    calendars side by side, the current week moving on with the days or a week of the
    year, an event opening into its card on hover or a long press. Whoever cannot see
    a calendar sees nothing of it there. A note's checklist is ticked off with a tap
    where the pinboard is read.
  - **Look:** a colour of the eight or of your own, see-through too; a text colour, a
    shape and a text size, one of four or of your own; turned by the knob above;
    brought forward or sent back where elements lie on each other.
  - **Connections** with a label: a line, an arrow, a double arrow, dashed or dotted,
    in a colour and thickness chosen beforehand, from one element to the next and on
    from there.
  - **Pen and eraser:** strokes freehand or as a rectangle, ellipse, triangle,
    diamond, line or arrow, as thick on the board as the pen is set at every zoom,
    which can be resized; the eraser takes away every stroke it is swiped over, and
    one tap hides the drawings.
  - **Groups:** a lasso or a rectangle selects several elements to move, colour or
    delete together, to align them, put them side by side or one below the other a
    gap apart, distribute them evenly or give them one width, height or size.
  - **Placing:** what is moved or resized snaps to the edges, middles, gaps and sizes
    around it, a thin guide showing where, or to an optional grid; ⌘ or Ctrl held
    while dragging places freely. A new picture, note, link or member takes the size
    of the last one of its kind. **Undo** and **Redo** take changes back and do them
    again.

  **Save as picture** saves the whole pinboard as a PNG, and a page's export can take
  its pinboards along as pictures; an import makes ordinary pages of them, with the
  picture. Several people can work on one pinboard at once, offline too: each element
  is synced on its own, so a conflict names the one element two people changed and is
  decided for it alone, right on the pinboard. Links on a pinboard count as links from
  its page, and the search finds a page by the words on its pinboard. The demo has one
  to try: the sample family's summer on Sardinia — the places they wish for, their
  to-dos and shopping, and two weeks of holiday dates.

  *Upgrade notes:* update the server before the apps. An older app shows a pinboard as
  an ordinary page and leaves its canvas alone; an older server refuses the elements
  an app places, and they wait in the app's list of changes that could not sync.
- **A pinboard as the start page or on the wall tablet.** In the start page's setup
  (*Account › Customise › Start page*) and in the dashboard's (*Account › Dashboard*) a
  pinboard can be chosen to show instead of the widgets; the widgets stay as they are
  for when the choice goes back to them. The pinboard opens on the part of it chosen
  there — **Choose part**: moved and zoomed until that part fills the screen, then
  **Use**; for the start page under its greeting, as the start page shows it — or,
  without one, with all of it in view. It is moved around and zoomed
  freely from there, and the button in its corner brings that part back into view;
  nothing on it is edited. A screen of another shape than the one the part was chosen
  on shows all of the part and more of the pinboard beside it. On the start page the
  pinboard runs under the greeting, so that more of it is seen — on a phone under the
  status bar too, as on the pinboard's own page. One ground lies over both, fading
  from the screen's top edge down to below the greeting, which stays easy to read. On
  the start page the pinboard is read as on the pinboard
  itself — links, pictures and events open, checklists tick. On the wall tablet
  nothing opens and no text changes: the tasks of the lists and shopping lists on it
  are ticked off and the cards of a Kanban board moved, through the dashboard's
  address, in the name of the dashboard's member and no further than they may tick
  off; its pictures and members show there as well. Without a connection the wall
  tablet shows the pinboard as it was, to look at only, with when it was last up to
  date. A chosen pinboard that is deleted, archived or no longer shared shows a notice
  in its place.

  *Upgrade notes:* update the server first: an older server does not keep the choice
  of a pinboard or of its part, and its wall tablet shows the widgets.
- **The start page shows only what it is for.** Setting it up — its widgets, or a
  pinboard instead — moved from the start page to *Account › Customise › Start page*;
  the start page keeps its greeting and what you chose to see, without buttons.
- **Release candidates.** Every version is now tested before its release, as a release
  candidate. Its server image is `ghcr.io/danielkono/hiwiski:<version>-rc.<n>`, with
  the setup files in a pre-release on GitHub; the apps come through preview groups in
  TestFlight and on Google Play, and its demo runs at `preview.hiwiski.app`. The
  website's *What's new* has three pages now: the released versions, the **preview** —
  what the next version brings and how to try it — and the **roadmap**. A server
  stays on the released versions unless its `HIWISKI_VERSION` names a candidate, and
  goes back from one like after any update; the apps go back from a candidate only by
  being deleted and installed again.
- **Server and app say when one is behind the other.** On a phone or tablet whose app
  is newer than the server, a line says which versions they run and that some things
  only work once the server is updated; closed, it does not come back for that server
  version. An app older than the server needs says so on every page and asks to be
  updated — the server's `HIWISKI_MIN_CLIENT_VERSION`, which the app did not check
  until now.
- **An app log, for when something goes wrong.** *Account → Diagnostics → App log*
  records on the device what the app does — errors, warnings, every tap by the kind of
  button, switch or row it hit, pages opened, changes saved and taken back, settings
  changed, syncs, requests to the server, the app's start and background runs — for as
  long as chosen, from 15 minutes to 7 days, and only the kinds chosen. It is off until
  switched on, never holds what lists, pages or events say, names, passwords or the
  server's address, and leaves the device only when exported from its page. An error
  of the device names a reference that is also in the log, and *Details* opens its
  entry. A sign-out keeps the log; *Delete the log* removes it.

### Changed

- **Each device has its own start page.** The start page — its widgets, or a pinboard
  and the part of it it opens on — is now set up for each phone, tablet and browser
  on its own, so that the phone can show widgets and the tablet a pinboard. A device
  starts from the start page the member changed last, on any of their devices; set up
  there, it changes on that device only. The app installed anew, or opened in another
  browser, is a new device and starts the same way. The dashboard stays one for all
  of its tablets.

  *Upgrade notes:* against an older server the app keeps showing the member's one
  start page of before; each device gets its own once the server is updated. An
  older app keeps showing the start page of before, which this version leaves as it
  was.
- **Postgres 19.** The compose file sets up a new server with Postgres 19 instead of
  18; Hiwiski runs on both.

  *Upgrade notes:* a server set up before needs nothing and stays on Postgres 18 — an
  update changes only `HIWISKI_VERSION`. If you take this version's
  `docker-compose.yml`, keep your line `image: postgres:18-alpine` in it: Postgres 19
  does not start on the data of 18. Moving the database to 19 is optional, with a dump
  and a restore; the website's update guide shows how, under *Postgres 19*.
- **Flutter 3.50.** The apps and the web version are built with Flutter 3.50 and
  the current versions of the libraries they use. A dialog or a sheet now darkens the
  screen behind it a little less.
- **The notices above every page can be closed.** *Offline* stays closed until the
  device has been online again, and comes back the next time it is offline — after a
  restart too. In the demo, its notice stays closed until the page is loaded again.

### Fixed

- **The arrows of export and import are the other way round.** *Export* now shows the
  arrow up, out of Hiwiski, and an import the arrow down, into it — on pages, lists,
  calendars and the app log, as the recipe import already did. Until now the same arrow
  down meant an export on a page and an import on a recipe folder.
- **Archiving someone else's list asks first.** A member who may write to a list
  archived it with one tap, and it was gone from the lists of everyone who sees it,
  its owner included. Whoever archives a list that is not theirs is now asked, and
  told whose list it is.
- **Moving a page says who will see it.** A private page moved under a shared one
  takes on that page's sharing — a diary moved under the family's page was shown to
  the whole family without a word. When a move would show a page to anyone who does
  not see it yet, the app now asks first and names them.
- **An import asks who its new tags are shared with.** Every new tag starts as its
  creator's alone, and an import was no exception: the family saw the imported pages
  without their tags and could not filter by them. The import sheet now has a "Share
  new tags with" section; tags the member already had keep their sharing.
- **Short references keep their target after a restore.** A restore set the counters
  for `#TD-…`, `#LST-…` and the other short references back to the backup, and handed
  the numbers issued since to new items: a `#TD-405` written after the backup led to a
  different task. The counters now go on past every number handed out, and a task,
  list, event or page brought back after the restore gets its old number again. On a
  new server, numbers start 1,000 past the archive's to keep room for what the devices
  bring back.
- **A shared calendar goes into a calendar link only with its owner's say.** "Create
  link" offered every calendar a member sees, but a link only ever delivered its
  maker's own calendars: a shared one chosen for it stayed empty, without a word. A
  calendar's owner can now allow it under **Members may share it as a link**; then
  whoever sees the calendar may put it into a link of their own, and the owner sees
  whose links hold it and can take it out of each. Switched off, it leaves those
  links at once. A calendar its owner keeps to the family is greyed out under
  **Create link**, with who may share it.
- **Android's back no longer closes the app on the way.** From the tasks to the
  account and on to *Family*, back twice closed the app instead of going back. Where
  nothing is left to go back to, back now goes to the start page, and leaves the app
  from there. On the screens before sign-in it does what their arrow does.
- **The upcoming-events widget opens the event you tap.** It opened the calendar,
  where the event had to be found again; on an iPhone this works in the medium and
  large widget, the small one opens the calendar. The widgets also show times as
  the app does, on the 24-hour clock, rather than "10:00 PM" on a phone set to it.
- **The app log says when it ran out of room.** It keeps at most 10 MB; when a
  busy stretch filled that, the oldest entries went without a word, and the log
  reached back far less than the days chosen. The log now records that it was
  trimmed and up to when, and its entries page says so.
- **A task assigned to someone opens for them, even in a list not shared with them.**
  Search found it, but opening it said "This no longer exists", and "Back" led to an
  empty page. Now the task opens with everything it has — ticking it off and comments
  included — just without the name of its list, and "Back" leads to the lists.
- **The backup list is current.** It was fetched once and kept: a web app open
  since the evening showed the evening's list after the night's backup, with the
  next run in the past, and after a restore it lacked the backup made before it.
  The list is now fetched whenever it is shown, and again once a scheduled
  backup is due while it is open.
- **Bringing back after a restore brings back what an item needs.** After a
  server was restored from a backup, bringing back a task before its list was
  refused as "not allowed", and stayed refused; a comment brought back by a
  member who may only tick the card off was refused too, although a new one
  went through. A task now brings its list along, a page its parent page, a
  comment the card it is on, and a comment goes out on its card like a new one.
- **Bringing back after a restore sends only what differs.** An item the
  restored server still had, only older, was brought back with every field, and
  its history read "changed: Amount, Assigned, Column, Text, Due …" when one of
  them had changed. Now only the fields that differ go out, and an item that
  differs in nothing is not sent at all.
- **Shopping list categories go by what a thing is.** An entry went to the
  category of any product name found inside it: "Salzstangen" (pretzel sticks)
  landed under spices for its "Salz", "Milchreis" under dairy. A product name now
  counts where it ends a word, as in "Hafermilch" or "Bio passierte Tomaten".
- **Conflicts read plainly.** Dates and times in a conflict — when a list was
  archived, when an event begins — showed as the server stores them
  ("2026-12-27T20:33:05.123Z"); a recipe's ingredients showed as raw data. They now
  read as dates, times and "500 g flour". On a page's text, a description or a
  note, "Take mine anyway" now says that what the other person changed is lost.
- **An answer cut off on its way counts as offline, not as a server error.** On a poor
  connection that dropped mid-answer, the history, the trash or a sync said the
  server had failed, and the app log recorded it as a bug. It now waits for the
  connection like any other time it is offline.
- **"Discard all" removes what it discards.** Changes that could not sync, once
  discarded, were gone from the list but stayed on the device — a pinboard element an
  older server refused stayed on the pinboard, seen only there. A new item discarded
  is now removed, and a change discarded makes way for what the server has.
- **A double click acts once.** In the browser with the accessibility on — as with a
  screen reader — a double click on a dialog's button ran it twice: a calendar, a
  list or a page was created twice, and the second close left the app blank. A
  double tap on *Restore* in the trash restored twice and showed a raw code, and one
  on a new category said the category existed already. The second click now goes
  nowhere, and the two codes read as sentences.
- **An event shows each of its details once.** Its page listed the reminder and
  who is assigned in the text and again in the info area; while editing, calendar,
  repeat, reminder and the assigned stood beside the fields that change them. They
  are now in the info area only, and leave it while the fields are open.
- **The server log no longer shows an error each time an app's live connection
  ends.** Every live connection ends after half an hour, and the app opens the next.
  Each end was logged as an unhandled failure; it now passes quietly.
- **Members and groups update on every device right away.** A member who joined, was
  renamed or moved to another group showed up on the other phones, tablets and
  browsers only after the app was started again — someone added to "Parents" did not
  even see themselves there. Now every device shows the change within seconds. Needs
  the server of this version; against an older one it stays as before.
- **A page restored from the trash brings its subpages back.** Restoring a folder
  brought back the folder alone, and every subpage deleted with it had to be restored
  on its own. They now come back with it; a subpage deleted by itself earlier stays
  in the trash.
- **A recipe keeps an ingredient row that has no name yet.** A row with only an amount
  or a unit disappeared on saving, without a word. It now stays in the recipe, but
  does not go on a shopping list. The three fields of a row now say which is amount,
  unit and ingredient.
- **Phones keep words whole and fields readable.** In "New page" the kinds broke
  into letters ("Reze/ptsa/mmlu/ng"); they are now chips that wrap, and "Create"
  waits for a title. A title beside "Cancel" and "Save" broke mid-word; it now
  steps down a size first. A Kanban board edited with the keyboard open showed
  "overflowed" stripes over "Add card"; its columns scroll instead. An
  ingredient's unit field was too narrow for "Kugeln".
- **What a restore left on a phone can be told apart and found.** After a backup was
  restored, *Only on this device* listed up to two hundred bare names. Each entry now
  says what it is, where it lies and whose it is; the member's own come first, and a
  long list can be searched.
- **Lines typed one under the other stay that way.** A single line break in a page,
  a description or a pinboard note was shown as a space once saved, and the lines
  ran together into one paragraph. It now stays a line break, as in the editor.
- **A wiki page with a recipe folder among its pages stays a page.** Any recipe
  below made the whole branch a recipe folder: an imported family wiki of
  household and school pages showed "45 recipes" and offered a recipe where a
  page belongs. A page now counts as a recipe folder only when it holds nothing
  but recipes.
- **"My devices" shows when each device last synced as it is now.** The list was
  fetched once per sign-in and kept, so the device in use read "Synced · 3 hours
  ago" while it synced every few seconds. It is now fetched each time it is opened
  and after every sync.
- **A new event from the calendar's list starts today.** After an event of
  another day had been opened — from search, a link or the start page — "Event"
  in the list proposed that day, though the list marks none. The week and month
  views keep the day they show selected.
- **A new item no longer fills the app log with errors.** Opened the moment it was
  created, a page, list or event asked the server for its share, history and
  versions before its creation had reached it, and each "not found" was logged as
  an error — the largest group of errors in every log. The app now waits for the
  next sync before asking.
- **"New page" no longer covers the open page.** On a tablet or a computer the
  wiki's floating button stood over the page beside the tree: over its info
  column, the comment field's Send button, a recipe's "Add to shopping list".
  With a page open it now stands at the foot of the tree, and the tree's last
  pages scroll clear of it.
- **No conflict when both sides chose the same.** Two people who ticked off the same
  task, moved a card to the same column or set the same value while one was offline
  were shown a conflict between two equal values — "Status", "Column", "Placement" —,
  one card restored offline raised eleven of them. A value the item holds already
  now goes through without one.
- **No "Free up storage" in the browser.** The web app keeps nothing on the
  device and says so; the button below that sentence did nothing visible. It is
  now offered only where the app keeps images.
- **Passwords no longer stay in the browser's page.** In the browser, the passwords
  typed during setup — the administrator's and the backup's —, at sign-in or when
  changing one stayed in hidden fields of the page until it was reloaded, readable
  for anything else running in that page. They are now removed as soon as their form
  is left.
- **A pinboard is offered only where the server can keep it.** Against a server
  older than 2026.1.16 the app offered pinboards, and the server refused everything
  placed on them with a raw code. *New page* now leaves them out there, and that
  refusal reads as a sentence saying that the server needs an update. An empty
  pinboard's card has a button that opens it ready for the first element; its hint
  named the page's *Edit*, which places nothing.
- **What someone may only read no longer offers writing.** A new event preselected a
  calendar shared to read only, *Manage calendars* showed its edit button and
  offered it for an import, *Add to shopping list* preselected a list to check off
  only, and the wiki offered new subpages on pages shared to read — each refused
  afterwards, a new subpage even with a wrong "no longer exists". Offline, a task
  never opened before offered editing on a list to check off only. Only what the
  member may write is offered now, their own calendars and lists first.
- **A recurring task goes on after it is ticked off.** Ticking off "Take out the bins,
  every Monday" set the whole task done: the series ended with its first tick, and no
  next date appeared. Now the day is recorded as done — it shows under *Series* in the
  task — and the task stays open, due on its next date, in the list, the calendar and
  the home screen widgets; only the last date of a series that ends sets it done.
  Members who may only check off can tick off a series too. Tasks ticked off before
  this update are still done: untick them once, and they are due on their first open
  date.
- **A refused item is listed and counted once.** An entry added, ticked and
  unticked offline, then refused, stood three times under the same name in the
  list of changes that could not be applied, and the banner counted it three
  times. Both now go by item.
- **A refused text can be copied before it is discarded.** The list of changes the
  server refused showed only their names: a page's text refused after its writer
  lost access went with "Discard all", unseen. The list now shows the text a
  change carries — a page's content, a description, a note, a comment — with a
  Copy button.
- **Reminders on Android come on time.** Android was free to deliver a reminder up to
  an hour late, so one set for the start of an event could ring well into it.
  Reminders now ring on the minute, with nothing to allow in the phone's settings.
- **Something brought back from the trash reads "restored" in its history.** It read
  "opened again, changed: Amount, Assigned, Column, Text, Due …", every field of the
  item, although nobody had changed any of them.
- **Screen readers read what was hidden from them.** In the browser the one-time
  password after a reset, the invitation code, the server's log, the app's log
  entries, a page's earlier version and the texts of a conflict were each an
  empty, disabled text box; they are now read out, and can still be selected and
  copied. A list's card on the task overview was announced as a progress bar and
  is now a button. The amount, unit and product of a recipe's ingredient are named,
  and say so in the empty field. In the start page's and a dashboard's settings,
  the pinboard menu is left out while there is no pinboard to choose.
- **Search keeps its results.** "Back" from a result led into the result's area
  and the results were gone; "Back" from search led to the start page, wherever it
  had been opened. Search now lies over the page it was opened from, and a result
  over search. On a phone with the keyboard open, filters and notes filled the
  screen so that no result could be seen, and the page overflowed; they now scroll
  away with the results.
- **The server's log opens at its newest line.** Settings › Show log opened at
  the oldest line, the server's start-up, and what had just happened was a long
  scroll away.
- **A running app shows the server's new version after an update.** After the server
  was updated, apps left open kept showing the old version — under *About Hiwiski*
  and in the note that the server is older than the app — until they were started
  again. They now ask once the server is back.
- **The setup wizard has a way out.** An app that reached a server before its setup
  stayed in the wizard: there was no way back to the server address, and once the
  setup had been done from another device, finishing it only said the server was
  set up already. Back now leads to the address, and a server set up meanwhile
  takes the app on to the sign-in.
- **Offline, "Sharing" no longer speaks of the history.** Under "Sharing" stood "The
  history is not on the device"; it now says that who sees the item needs the
  server.
- **An inherited share names where it comes from.** The share sheet read "inherited
  from CALENDAR" or "from WIKI_PAGE", and in the sheet itself without the level. It
  now names the calendar, list or page and the level: *write · inherited from
  Family*. A refused change to a start page tile is named by the tile's kind
  instead of its code.
- **An updated app no longer keeps the whole family syncing against an older
  server.** With the app updated before the server — the stores often do that — a
  phone, tablet or browser on the start page made a new start page several times a
  second, which the older server refused; and every refusal sent every other device
  of the family to sync, four times a second for as long as the page stayed open.
  Against an older server the app now shows the start page of before. The server no
  longer sends devices to sync for a change it refused or had already taken.
- **An event's time pickers say which time they set.** The time field opens the
  start's picker and then the end's, both titled "Select time": the second
  looked like the first opened again. They are now titled "Start time" and "End
  time", the date pickers "Start date" and "End date".
- **Page titles in the wiki's tree take a second line.** Deep in the tree on a
  tablet, a title had room for a few letters: sixty imported pages all read
  "Anleitun…". A long title now wraps onto a second line before it is cut; a
  single word too wide for the column is cut rather than broken in two.
- **"Try again" on a change the server refused tries it again.** Before, the server
  was only asked whether it still remembered its answer, and gave the same refusal —
  so a tick refused while its list was archived stayed refused after the list was
  back, and the only way out was to discard it and tick again. The server now judges
  the change anew.
- **"Undo" after archiving a list brings it back.** Archiving a list goes back to the
  lists, and "Undo" there failed: the list stayed archived, and in the browser every
  tap afterwards did nothing until the page was reloaded — losing what had not synced
  yet. The same "Undo" for a wiki page failed once the page was left.
- **Joining asks for the invitation once.** Right after joining, the app looked
  the code up again, now used up: every new member's device left a "not found"
  for its own invitation in the server's log and the browser's console.
- **The week overview no longer breaks titles into letters.** Several events at the
  same time in a narrow day each kept a sliver, and their titles read "R a", "S a".
  A block too narrow for a word now shows only its calendar's color; a tap still
  opens it, and a screen reader still names it.
- **The wiki's locks stay, and mean private.** On a slow or hanging connection
  every lock and group symbol in the wiki list was gone until the server answered,
  so a private diary looked like any other page; the list now shows what the
  server said last until it answers. A page shared with single people showed the
  lock of a private page, to them as well; it now shows a person.
- **Deleting a task no longer takes the one below it out of sight.** Deleted from its
  row in a task list, a task took the row that moved up into its place with it: that
  task was still there, only no longer shown, until *Undo* brought both back or the
  list was opened again. Nothing was deleted but the one task.
- **A picture the server does not have is no longer asked for again and again.** When
  the server has lost the file of a picture — its media folder lost or not restored
  with the database, say — the app asked for it anew with every sync and every return
  to the app, and wrote each answer into the app log as an error: hundreds of requests
  within minutes. It now asks once, then again only after the server was restored
  from a backup, an hour later, or when the app is started anew; a picture that was
  not there yet, or not visible to the member, is asked for again once the server
  lists it or the member's shares change. The app log notes each such picture once,
  as a warning, with why the server did not have it; a picture whose connection broke
  off is no longer written there as an error of the device.
- **A shopping item just added moves like any other.** Picked up right after it was
  added, or brought back with *Undo*, its row could show wrongly while it was held.
- **The app no longer gets stuck on errors after it is opened.** Now and then, mostly
  offline, the app opened on a white page with three times "The server had a problem.
  Reference —" and nothing to do but force-quit it. The cause was on the device: when
  its database could not be opened for a moment — the sync in the background holding
  the file, say — every screen failed with it until the app was closed. The app now
  opens the database anew instead, and whatever failed is asked again by itself when
  the app comes back to the foreground or a sync reaches the server — except what the
  server refused, an item hidden or deleted, which would only be refused again. Every
  page's error has *Try again*, the start page's too. An error that did not come from
  the server no longer says it did: "Something went wrong on this device".
- The pictures on the wall tablet's widgets — a recipe's, a page's — show there. The
  tablet has no sign-in, and fetched them as if it had one: they stayed empty.
- **A picture in a format the server does not take is no longer lost.** A HEIC
  chosen from the files — in the browser, on a Mac, on Android — showed in a page or
  on a pinboard at first, was refused by the server and then given up; in the
  browser it was gone with the next reload. The app now draws such a picture, and
  one larger than an upload may be, again before it is kept — in the browser as a
  JPEG, by the browser itself, which leaves the photo's location and camera data
  out; in the apps as a PNG. A profile picture and a recipe's picture go the same
  way and are picked one at a time.
- Changes made in the same instant — an element and its connections brought back
  together, say — reach the server in the order they were made. Before, a connection
  could arrive ahead of its element and was refused.
- The list of conflicts closes once the last one in it is decided.
- A picture added on another device shows as soon as its upload is through, instead of
  an error until the app was reloaded; and a picture or a backup that cannot be loaded
  says why, instead of "The server had a problem".
- **Pictures on pinboards and in the recipe overview come back by themselves.** One
  whose connection broke off on the way — the phone changed networks or came back from
  the background — showed an error sign until the page was opened again; it is now
  asked for again, a few times and a little apart, like one not uploaded yet. A picture
  uploaded only after those tries were over shows after the next sync, and on the wall
  tablet with its next update, instead of never while the page stayed open.
- **An imported recipe's picture reaches the other devices.** The server refused the
  picture until it was uploaded, and the app uploaded it only once the recipe had gone
  through: the change stayed stuck, and the picture showed only on the device that
  imported it. A recipe stuck like this goes through with *Try again* under *Not
  applied*, once the server runs this version.
- **The server's log names a picture whose file is gone.** A picture whose file was
  missing from the media directory — a volume not mounted, or a folder the system
  cleans — answered like one that never existed: the apps showed an error sign, and
  the log said nothing. It now says once per file which one is missing and in which
  directory it was looked for; a backup brings the files back.
- **Apply anyway** on a conflict about something deleted on the device since no longer
  brings it back — for everyone, once it synced. The conflict is simply settled, as it
  is for something no longer shared with you.
- On an app used without a server, something brought back from the trash after the
  app had been restarted reaches the server complete once the app connects to one.
  Before, a page, list, task or event arrived without its title or kind and was
  refused, and the tasks of a list brought back stayed behind.
- A browser or phone set up with many languages — more than ten, as some Samsung
  phones send — got an error page instead of Hiwiski, and the apps' every request
  failed with it. Such a request is now served like any other.
- **Signing out takes the reminders along.** The reminders already set kept coming
  after signing out, with their events' titles — on a phone or tablet someone else
  uses next, too. Signing out now removes them, the ones already showing as well.
  Whoever wants them to keep coming until someone signs in again turns on **Keep
  reminders after signing out** in *Account › Customize*. Changing the server, or a
  device set to delete everything when it loses its access, takes them away in any
  case.
- On the phone, the row of column names above a Kanban board follows the columns:
  swiped or tapped to a later column, its name scrolls into view instead of staying off
  the screen.
- **A changed share reaches a page that is open.** When the owner lets someone write
  in a page, list or calendar they could only read — or takes writing away again —,
  the page open on that person's device follows within moments: *Edit* appears, or
  goes. Before, it changed only once the page was opened again or the app restarted.

  *Upgrade notes:* both the server and the apps of this version are needed. An older
  app keeps the earlier behaviour and, on such a change, fetches all of its data once
  more.
- **The navigation leads to the tasks again after a list was opened from a link.** A
  list opened with *Open* in a link's preview — from a pinboard on the start page,
  say — and then left through the navigation made *Tasks* lead to the start page
  from then on, until the app was restarted; a task, an event or a page opened the
  same way did it to its own area. Every area now comes back to the page it was left
  on — on the phone a wiki page too, where the wiki opened its tree instead.
- **A new card or entry no longer scrolls the page too far.** On the phone, a card
  added to a Kanban column moved the whole board up and showed the list's details below
  it, and a task or shopping entry added at the end of a list pulled them into view as
  well. Now only the column or the list moves, and only as far as it takes to see the
  new entry — not at all when it is already in view.
- **A new shopping entry is scrolled to its category.** Added while the list was
  scrolled down, an entry for a category near the top sent the page to its end, down
  to the list's details, and the entry stayed out of sight. The list now scrolls to
  where the entry is shown.
- **A recipe's picture shows quickly and opens large.** The recipe waited for the
  whole photo, which took long for a large one, and showed nothing until then. Like
  the pictures in a page's text, it now shows the server's smaller preview at once and
  the photo over it once it has come, and the button in its corner — or a tap — opens
  it in the same large view, to zoom into.

## 2026.1.15 — 2026-11-20 {#2026.1.15}

### Changed

- **The setup wizard no longer asks for a setup code.** Open the server's address and
  set up the family right away — no looking through `docker compose logs` first. On a
  home network nobody else can reach the wizard before you. A server reachable from
  the internet switches the code back on with `HIWISKI_SETUP_CODE_REQUIRED=true` in
  `.env`; then the wizard asks for the code from the log as before. A fixed
  `HIWISKI_SETUP_CODE` keeps it switched on.
- **A wrong setup code is said at once.** Where the wizard asks for one, it checks
  the code before its steps — it used to come back only after the last one, with
  everything filled in.
- **Images go into a text at once, offline too, and are uploaded with the sync.**
  Added to a page, a task's or a list's description or an event's note, an image is in
  the text as soon as it is picked and is kept on the device until the sync has taken
  the text to the server — like the text itself. For the moment the phone needs to
  prepare the photos, "Save" is greyed out; the images are then saved along.
  Saving while the pictures were still uploading used to lose them from the text, and
  a task or page created offline could not get any until it had been synced. Until an
  image is up, it counts among the changes still waiting, which signing out names; a
  device that shows the text before the upload shows the image once the item is opened
  again. A recipe's picture is still uploaded right away.

### Fixed

- **A series moved to another day lands there** — dragged in the week view, or given
  a new date in the editor. A weekly series on named weekdays — every weekly series
  the app creates — kept its weekdays when moved: an event moved from Thursday to
  Friday vanished from its week, or jumped back to Thursday. Now the moved weekday
  moves and the others stay: on Monday and Wednesday, a Monday moved to Tuesday makes
  it Tuesday and Wednesday. A monthly series on, say, the second Tuesday becomes one
  on the weekday it was moved to. The editor's repeat field shows the new rule as
  soon as the date changes. The weeks before stay as they were with *This and all
  following*, and cancelled days stay cancelled.
- **A move in the week view counts days across the end of a month.** A whole series
  or an event over several days dragged from 31 October to 1 November moved by
  70 days, and an all-day event from 30 October to 2 November dragged elsewhere
  became 72 days long.
- **The demo's weekly events repeat.** Events with a time showed only once, and
  dragging one moved the whole series without asking which occurrences.
- **Imported and subscribed calendars read more files as they are meant.**
  - A cancelled event (`STATUS:CANCELLED`) no longer shows as if it took place. A
    cancelled occurrence of a series, as Google writes it, is cancelled.
  - A series with a time that ends on a date (`UNTIL=20261010`) keeps its repeats and
    its last day. It used to come in as a single event.
  - A day excluded from such a series by its date alone is excluded.
- **The calendar feed follows the iCalendar standard more closely.**
  - A series of whole days ends on a date, as RFC 5545 asks, and no longer on an
    instant.
  - A series whose start its rule does not hold now starts in the feed at its first
    occurrence. Other calendar programs showed one occurrence more than Hiwiski.
  - An event with a fixed time that carries a repeat rule goes out once, as Hiwiski
    shows it.
- **The wiki's "New page" button and the dashboard's "+" button no longer fly in.**
  Once the screen had loaded, they grew in and turned, unlike the buttons of the
  tasks and the calendar, which are simply there. In the wiki the button also no
  longer shrinks away and turns back in when a page opens and closes in place on
  the phone.
- **A reminder says "today" and "tomorrow" as of the moment it rings.** It counted
  from when the app had set it up, often the day before: a reminder at 8:00 for an
  event at 8:00 could say "Tomorrow, 08:00". Reminders already set up keep their
  old text until the app next opens or syncs.
- **The week view's red line for the current time moves on.** It stayed where it
  was when the week was shown — on the wall tablet, on a board tile, or in the
  calendar left open or brought back from the background. Now it moves every
  minute, and at midnight today's column moves to the next day.
- **Images in a formatted text no longer cover the lines above them.** While a page,
  a description or a note was written formatted, an added image was drawn over the
  text before it — several over each other, up to the bar above the field — and
  headings were squeezed to the height of a normal line. Now each image takes the
  room it needs, and its thumbnail shows the whole picture: as wide as its shape
  makes it instead of a landscape crop, which cut most of a portrait photo away.
- **Signing out away from home signs out at once.** With the server out of reach, the
  app went to the start screen after "Sign out" but stayed signed in for a while
  without a word — trying again only made it longer. Now the device is signed out and
  cleared right away, and the server is told afterwards; a device it never reaches
  stays in the family's device list until someone removes it there. With nothing
  waiting to be synced, the sign-out dialog no longer waits for the server either;
  with changes still waiting, "Sign out anyway" makes its last try while the dialog
  stays open and says so, instead of on the start screen.
- **Connecting to a server goes straight on.** Once the app reaches a Hiwiski server
  at the address entered, it goes on to sign-in or to the setup wizard by itself —
  there is no "Continue" to tap any more. The sign-in screen shows the server and
  says when the connection is unencrypted.

### Upgrade notes

- **A server reachable from the internet that is not set up yet:** add
  `HIWISKI_SETUP_CODE_REQUIRED=true` to `.env` and fetch the new `docker-compose.yml`,
  which passes the variable through — otherwise whoever opens the wizard first becomes
  the administrator. A server that is set up already is not affected.
- An app older than this version still shows the code field on a server that asks for
  none: any text will do there.

## 2026.1.14 — 2026-11-19 {#2026.1.14}

### Fixed

- **2026.1.13 comes out with this version.** Its server image went out without its
  build provenance, so that release stopped halfway: no GitHub release. Everything
  listed under 2026.1.13 arrives with this version — update to this one rather than
  to 2026.1.13.

## 2026.1.13 — 2026-11-19 {#2026.1.13}

### Added

- **Hiwiski's source code is public.** *Account → About Hiwiski → Source code* opens
  the repository on GitHub, with the code of the app and the server.
- **An open invitation can be withdrawn.** Under *Account → Family*, the ✕ in the row
  of an invitation nobody has redeemed yet withdraws it: its code stops working at
  once. For a code handed to the wrong person, or one no longer needed — until now it
  stayed valid until it ran out.

### Changed

- **The website has an address of its own: [hiwiski.app](https://hiwiski.app),** the
  demo is at demo.hiwiski.app. The addresses under hiwiski.danielkononov.de keep
  working, and so do the links in apps that know them.
- **An invitation's QR code is scanned with the phone's own camera.** The camera app
  opens Hiwiski on "Redeem invitation" with the server and the code filled in; the
  app no longer has a scanner of its own, and the code can still be typed in. The
  apps no longer ask for the camera, and the Android app contains no Google code any
  more: the scanner was built on Google's ML Kit. The web app now loads nothing from
  anywhere but your server.
- **Editing works the same way everywhere.** "Edit" at the top of a list, a task, an
  event and a wiki page now turns the page itself into its fields, and "Cancel" and
  "Save" stand where "Edit" was. An event used to open a dialog for this, a task only
  its title, a wiki page had no "Cancel", and a list had its buttons below the form.
  A wiki page that is being edited is still saved when you leave it; "Cancel" is the
  way to leave it unchanged.
- **The top of every entry reads the same.** The title stands there once, at the same
  place and in the same size on an area and on what is opened from it, with its number
  first in the line below it (`TD-14 · Household`). A task's title no longer stands on
  the page a second time.
- **A wiki page beside its tree looks like a list beside the task lists.** The top
  keeps saying "Wiki"; the page's title, its number, the pages above it and "Edit"
  stand under it, and the text starts at the left under the title. The button that
  hides the tree or the task lists is now at the left of its row, and the one that
  brings them back appears at the same spot — no need to move the pointer.
- **Lists look alike.** Events and due tasks in the calendar's list are rows with a
  line between them, as tasks are in their list, with the calendar's colour as a strip
  at the start; a due task has the same box as in its list. Shopping entries have the
  line and the arrow too. The categories stand in one card like tags and calendars.
- **Something new is always the button at the bottom right**: a list, an event, and now
  a wiki page too. The symbol at the top that picks files to import is an upload arrow
  instead of a plus, and the buttons that create something say "Create".
- **Calendars are also found in the account**, beside tags and categories. The search
  symbol no longer appears twice on a tablet, the arrows of the account's rows stand in
  one line, and lists, entries and the account's pages are equally wide on a large
  screen.

### Fixed

- **The licenses page names the native libraries too.** *Licenses of the packages
  used* in *Account → About* listed the app's Dart packages and fonts, but not what
  the home screen widgets and plugins bring: on Android AndroidX, Kotlin, OkHttp and
  the others, on iPhone and iPad Apple's Swift packages. They are listed now, with
  their licenses and notices.
- **Security: a member could read what was not shared with them.** By sending a change
  again in a particular way, a signed-in member could read fields of an item whose
  address they knew — a page shared with them once and no longer, for one — and the
  address of somebody else's dashboard. Nobody without an account could. Update the
  server; the apps need no update for this.
- **Security: a repeating event or task that stopped the apps.** A repetition "every 0
  weeks" was accepted from an app, a calendar file and a subscribed calendar, and the
  calendar of everyone who saw it stopped responding. The server now refuses such a rule
  and leaves it out on import, and the apps show such an entry once instead of hanging.
- **Security: sign-in attempts could use up the server's memory.** Very long usernames
  sent to the sign-in, without an account, stayed in memory for minutes. Names,
  passwords and display names now have a maximum length (100 characters for a name,
  1024 for a password).
- **Importing a large calendar no longer holds up everyone else.** While a file or a
  subscription with thousands of events was written, no device could save anything —
  for minutes. It is now written in portions. If an import is interrupted, what was
  written stays and the next import or refresh continues from there.
- **The server's log no longer contains what a family wrote.** When a change was refused
  by the database, the log line carried the whole entry — a task's title, a page's
  text. It now names the change and the kind of refusal only. If you have passed logs
  on, for a bug report for example, they may contain such lines.
- **A password reset cannot be "changed" to the same password.** After the
  administrator reset a password, the member could enter the temporary password again
  as the new one; it stayed known to the administrator.
- **A backup file is checked more strictly before it is opened**: one whose header asks
  for an unreasonable amount of memory or time is refused instead of stalling the
  server, and so is one from before the first released version.
- **Values the apps cannot read are refused**: a task status or a repetition the apps
  do not know, an event without a start or with an end before its start, a number out
  of range. They were stored and answered as saved.
- Smaller things: a link preview or a monitor asking the server with `HEAD` gets the
  page instead of "sign in first"; what follows the end of a PNG image is no longer
  stored; a dashboard or calendar link made of one repeated character is refused; the
  server points out in its log when the database password is still the one from
  `.env.example`.

- **The web app in the browser is the new one after an update.** A browser that had
  opened the web app before kept running the version it had loaded first, however often
  the server was updated: fixes that were in a release did not show, and "Reload" changed
  nothing. Only a reload without the browser's cache helped. From this version on the
  browser gets the new web app with the next page load, also where it was stuck on an
  old one. The apps for phone and tablet were not affected.
- **Reminders for events somebody else entered** no longer wait for the app to be
  opened. The apps for iPhone, iPad and Android now fetch changes in the background for
  as long as you are signed in, not only while something of your own waits to be sent,
  and set the reminders from what they fetched. A home screen widget could show such an
  event without a reminder ever ringing for it. How often the system lets the app run in
  the background is up to the system: on iPhone and iPad not at all after the app was
  swiped away, until it is opened again.
- **The home screen widgets on Android show what was chosen for them.** In the released
  app every widget showed the Kanban column, whatever it was set up for. Widgets already
  on the home screen correct themselves after the update; no need to place them again.
- **A reminder stays in the notification centre** after it rang. It used to disappear
  with the next change to any calendar.

### Upgrade notes

- **The Android app needs Android 8.0 or newer.** A phone or tablet with Android 7
  keeps the app it has, but gets no update to this version any more.

## 2026.1.12 — 2026-11-14 {#2026.1.12}

### Fixed

- **2026.1.11 comes out with this version.** Its Android app could not be built, so that
  release stopped halfway: no GitHub release and no new Android app. Everything listed
  under 2026.1.11 arrives with this version.

## 2026.1.11 — 2026-11-13 {#2026.1.11}

### Added

- **Widgets for the home screen** on iPhone, iPad and Android: *Upcoming events* from
  the calendars you choose, a *Shopping list*, a *Task list* and *one column of a Kanban
  board*, each with what is still open and how many entries are open and done. Add them
  on the home screen as any widget; what each one shows is set in the app under
  *Account → Widgets* — a tap on a widget not set up yet leads there, a tap on one that
  is opens the calendar or the list. The widgets refresh themselves from the server
  while the app is closed, as often as the system lets them (about every 15 minutes);
  when the server cannot be reached they keep what they last showed and say how old it
  is, and the app updates them at once whenever something changes on the device. They
  need *Stay signed in*, and signing out clears them. iOS 17 or later.

- Lists and wiki pages can be exported as Markdown and imported again. *Export* is at
  the bottom of a list's or a page's info bar: a task list, a shopping list or a board
  becomes one Markdown file; a wiki page becomes one too, or — with its subpages and
  images, each of which can be left out — a zip archive laid out like a folder of
  notes. The browser downloads the file, every other device asks where to save it.
  The **+** in the header of *Tasks* and of the *Wiki* imports: it takes Markdown
  files and zip archives, shows what it found in them and what it could not read, and
  creates it on *Insert* — as new lists and pages, without changing what is there.
  Notes from other apps import the same way: a folder of Markdown files, zipped,
  becomes a branch of the wiki. Sharing, assignments, comments and the history are
  not part of an export.
- Pages, task and list descriptions and event notes can be written **formatted**:
  headings are large, bold is bold, lists show bullets, tasks their boxes (a tap ticks
  them), links their chips and images the image, while the Markdown that does it stays
  out of sight — it shows, faded, only where the cursor is. The first button of the
  editor's bar switches to the Markdown source and back at any time; *Account →
  Customize* sets which one texts open in (formatted, unless changed). The text is
  saved as the same Markdown either way. Ctrl/⌘+B and +I make the selection bold and
  italic, and pressing *Bold* or *Italic* again takes it back.

### Changed

- Links to other websites in pages, descriptions and notes open in the browser with a
  tap; before that, resting the pointer on one — or a long press on the phone — shows
  the address it leads to. An image from another website, `![label](https://…)`, now
  reads as such a link with its label, instead of the note that it was not loaded: it
  is still never fetched by itself, so that site does not learn who reads the text.
- On the phone, the small hint above lists, the calendar, the wiki and the start page
  ("Pull for filters", "Pull to customize") goes away by itself after the bar has been
  pulled down a few times, and gives its line back to the content. *Account →
  Customize* hides it sooner, or keeps it for good.

### Fixed

- Ticking a nested checkbox in a Markdown list ticked its parent instead, and the
  parent's box ticked the innermost one. Each box now ticks itself.
- In a Markdown list with a blank line in it, the first level showed bullets instead of
  checkboxes; they are boxes again.
- The filter bar no longer slides out by itself when a list bounces back at its top
  after a fast scroll; only pulling down with a finger opens it.
- On the phone, a wiki page's *Edit* (and *Save*) button is in the header like on a task
  or an event, no longer in a row of its own below it.
- In the wiki, every step of a page's breadcrumb is a link that opens that page.
- Signing out on purpose no longer ends on the "Access lost" screen: the server's
  answer to the sign-out was taken for a sign-out from another device, so one had to
  sign out twice.
- On a wide screen, the card that opens when hovering over an event on the last day of
  the week stays inside the window.
- A link to a long title in a comment stays inside the comment instead of running out
  of it.
- The filter bar no longer leaves an empty strip above the list once it has been
  pulled down and scrolled away.
- In the text editor of a task, an event and a wiki page, Tab indents the line (or the
  selected lines) and Shift+Tab takes it back, which nests list items: under the text
  of the item above, so numbered lists nest as well as bullets.
- On a large screen, the calendar and the reminder of an event are picked from a list
  right under the field instead of a sheet from the bottom of the window.
- A task and an event show the list or the calendar they belong to as a link in their
  header.

- On an iPad held upright and in windows of a similar width, wiki pages and recipes
  were squeezed into a narrow strip next to the page tree and the info bar. The info
  bar now moves below the content when there is no room beside it, and up to a width
  of 1200 the navigation is the narrow rail instead of the drawer.
- The row of tag filters above a list or the wiki could run a few pixels past its end
  at some window widths.
- On the phone, a sheet left the status bar and the tab bar bright while it darkened
  the rest of the screen.

### Upgrade notes

- The widgets ask the server with two reads this version adds. Until the server is
  updated, they show only what the app on the device hands them.

## 2026.1.10 — 2026-11-06 {#2026.1.10}

### Changed

- The database starts from one baseline instead of the 36 steps that built it. Nothing
  changes for a family: at its first start the server takes the existing database over
  without migrating anything.

### Fixed

- The sign-in, setup and password screens show the app's icon instead of a plain
  letter, and the website's tab the same icon as the web app's.

### Upgrade notes

- Update from 2026.1.9 or 2026.1.8. An older server goes through 2026.1.9 first.
- There is no rollback to 2026.1.9 once this version has started: the older server no
  longer recognizes the database's history. The backup the server makes before the
  update restores on this version.
- Update the apps with the server: this version's apps expect a server of 2026.1.10 or
  newer. An app older than 2026.1.9 updated straight to this one may have to be
  installed afresh.
- Invitations created before 2026.1.8 no longer open; create them again.

## 2026.1.9 — 2026-11-05 {#2026.1.9}

### Changed

- Nothing changes on an instance: this version is the first whose iOS app comes out
  of the same release as the server and the Android app. Updating from 2026.1.8 needs
  no steps beyond a new image.

## 2026.1.8 — 2026-11-05 {#2026.1.8}

### Added

- Backups are encrypted, always. The setup wizard asks for a backup password; without
  it no backup can be opened, so keep it in your password manager. It can be changed
  in the settings, or set anew if it is forgotten (older backups then open only with
  the old one).
- Backups go to a directory on the machine (`HIWISKI_BACKUP_DIR`), which can be a USB
  disk or a NAS share, and can be downloaded and uploaded in the app.
- A backup restores on its own version and on every newer one, and a new server can
  be set up from a backup right in the setup wizard.
- The server backs up by itself before every update, and before every restore.
- The backup schedule (daily or weekly, the time, how many are kept) is set in the
  settings, a night the server was asleep is caught up, and a failed backup is shown
  with its reason.
- While a backup is restored, every app shows it and takes no changes, also one
  started meanwhile; the server refuses changes until it is done.
- After a restore, devices lose nothing they saw since the backup: what they had not
  sent goes out by itself, and what the restored server no longer has waits on the
  device, to be brought back with one tap ("Only on this device").
- A running server refuses another family's backup and points to the setup wizard
  of a new instance instead.

- A website for Hiwiski: what it does, how to set up a server, and real views of the
  app to try on the feature pages.
- The administrator can disable a member (no sign-in, all devices signed out), enable
  them again, or sign out all of a member's devices, from the family screen.
- Each person can store up to 5 GB of pictures, and the server processes at most four
  uploads at once.
- A long press on a task, a shopping entry or a card edits its title right in the
  row. Where a long press picks the row up, holding it and letting go without moving
  does.
- A Kanban board can have several done columns (for example "Done" and "Handed
  over"); at least one column stays open.
- The wiki overview can expand or collapse all pages at once.

### Changed

- The app's texts are plainer and shorter, in German and English, and use one word for
  each thing: sync, dashboard, web version, version.
- A new server can only be set up with the setup code it prints to its log
  (`docker compose logs app | grep "Setup code"`).
- Changing your password signs out your other devices; a reset by the administrator
  signs out all of the member's devices. Like any loss of access, they are locked, not
  cleared: signing in again sends their waiting changes.
- Members who may *write* a shared list, calendar or page can change what is in it, but
  only the owner deletes, restores or moves the container itself, and only an item's
  owner moves it elsewhere.
- Assigning someone to a list is the list owner's choice. On a task or event, an
  assignment shares the item only when the owner adds that person; one made by someone
  else, or brought along by an import, a refresh or a restore, no longer gives access.
- The app offers deleting a list or calendar, moving a page or event and assigning a list
  only to their owner.
- Dashboards and calendar feeds can no longer be shared; their secret links travel only
  to their owner's devices.
- Images in texts that come from other web servers are no longer loaded; a note shows
  where they would come from.
- Photos are stored without their location, time and camera data.
- Opening an invitation link on a signed-out device, or scanning one on "Redeem
  invitation", shows the server address and asks before connecting. Invitation QR codes include https when the server uses it, and the
  redeem screen warns on plain HTTP.
- A new server signs in to Postgres with a role of its own that is no superuser, and the
  server container runs without Linux capabilities. The web app sends a
  Content-Security-Policy.
- The server believes a client's forwarded address only from its own Caddy; a server
  run without Caddy believes no one but itself.
- A recurrence rule the devices cannot expand is refused; a subscribed feed's event with
  such a rule is imported as a single event.
- A text with a paragraph longer than 10,000 characters is shown as plain text.
- A change too large for the server is kept on the device and waits there, with a note,
  until it is shortened; the page text warns from 90 % of the limit.
- Caddy 2.11 and Spring Boot 4.1.2.
- A list's history also shows what happened to its tasks — ticked off, changed,
  deleted — each with the task's name.
- The website shows the views that need a server too: devices, backups, sharing,
  invitations, subscriptions, ICS links, recipe import and the wall dashboard.
- "More fields" on a task list opens the new task as a sheet over the list, like a new
  event, instead of a page of its own; the list stays where it was.
- A card's history says which column it was moved to ("moved to “Doing”"),
  also in the list's history.

### Fixed

- Security review of 2026-10-31 (one high, nineteen medium and twenty-seven low
  findings):
  - Only the administrator can see open invitations and their codes; codes are stored
    only as a hash and shown once, when created.
  - Comments can only be written on items one can read; the server no longer reveals
    whether an item someone cannot see exists.
  - A deleted task can no longer be brought back by ticking it off; members with
    *check off* can tick off dates of repeating tasks, as documented.
  - "Done by" and "archived by" always show who actually did it.
  - Calendar links include only events their owner may see, need a long random token,
    stop working for disabled members, and can no longer carry forged entries.
    Imports and subscriptions no longer overwrite events the importer may not edit;
    subscribed calendars stay read-only on every device.
  - Restoring a backup no longer brings back signed-out devices or old passwords.
  - Sign-ins, recipe imports, very large syncs, pictures with huge declared sizes,
    extreme repeat rules and long lines of `[` can no longer overload the server or
    freeze the app.
  - Guessing a password, an invitation code or the current password is slowed per
    address, and someone else's failed sign-ins no longer keep you out.
  - Signing in on a device no longer signs out another member who used it before, and
    nobody can block another member's list order or take the id of a picture about to be
    uploaded.
  - Two malformed changes no longer block a device's sync with a server error.
  - The legal notice and privacy buttons open only web addresses.
  - The backup guide explains what an archive contains and how to keep it safe.
- Second pass of the review (2026-11-01):
  - "Try again" on a change the server refused shows the refusal again instead of
    silently dropping the change.
  - A refused push no longer stops the sync before it fetches the others' changes.
  - Very long ingredient lines, crafted recurrence rules, long texts, GIFs with a huge
    canvas and large animations no longer overload the server or freeze the app; WebP
    images get a preview.
  - Wrong passwords for one account are capped across all addresses, without keeping
    the member's own devices or home address out; invitation codes are stored under a
    slow, salted hash.
  - A restore keeps devices signed in however old the archive, and keeps wall-board and
    feed addresses that were replaced since the backup.
  - A calendar subscription can only be added to one's own calendar, and a disabled
    member's subscriptions stop refreshing.
  - An event the ICS feed cannot write is left out instead of failing the whole feed;
    event times need a four-digit year.
  - Recipe pages with `<scripty>`-like tags or a `<script` in a comment import again;
    a line over 500 characters is cut and marked, at most 200 ingredients are imported.
  - Photos also lose what comes after the picture (Motion Photo videos with their
    location); Ultra HDR photos keep showing as HDR.
  - "Delete task" is labelled correctly again.
- "Undo" after deleting a task, card or ticked-off entries scrolls to what it brings
  back, as adding does.
- In the web version, clicking the delete symbol on a task, card or comment shows
  "Hold to delete" instead of opening the task.
- The "Archived" note with "Undo" goes away by itself again, like every "Undo" note.
- "+ Tag" stands level with the tags beside it.
- An address the web version has no page for shows "This page does not exist" with a
  way back to the start, instead of an error page.
- With no calendar yet, the empty calendar offers "New calendar" instead of a new
  event that had no calendar to go into.
- In the web version, the cross on a selected tag and the arrow in the dashboard hints
  no longer show as empty boxes.
- With only subscribed or imported calendars, the calendar offers a calendar of your
  own instead of an event that has nowhere to go.

### Upgrade notes

- Update server and app together: the setup wizard of older apps cannot set up a new
  server, and invitation codes no longer appear in the family list after creation.
- Migrations V033 (hashes existing invitation codes), V034 (existing task and event
  assignments count as the owner's), V035 (removes list orders created under another
  member's id) and V036 (slow hashes for new invitation codes; open invitations keep
  working until they expire). At the first start, existing shares of
  dashboards and calendar feeds are removed.
- Fetch the new `docker-compose.yml`: it puts the stack on a fixed network
  `10.217.84.0/24` with Caddy at a fixed address, the only one the server trusts (if
  Docker reports an overlap, set `HIWISKI_NETWORK_PREFIX`), passes `HIWISKI_SETUP_CODE`
  through, pins Caddy and drops the container's capabilities. Behind a NAS proxy or
  tunnel in front of Caddy, add `trusted_proxies` to the Caddyfile (the new one shows
  how). The old `hiwiski_default` network stays until `docker compose down`.
- New optional variables: `HIWISKI_SETUP_CODE` (a fixed setup code for automated
  deployments), `HIWISKI_MEDIA_QUOTA_PER_MEMBER` (default `5GB`, `0` for no limit) and
  `HIWISKI_MEDIA_PARALLEL_UPLOADS` (default 4). A member who already stores more than
  5 GB cannot upload until the quota is raised.
- New installs get `HIWISKI_DB_ADMIN_USER` and `HIWISKI_DB_ADMIN_PASSWORD` in `.env`.
  Existing servers keep working unchanged; moving to the database's own role is optional
  (Setup → Updates).
- QR codes made before the update assume http; make new ones if your server uses https.
- Calendar feeds with a weak token stop working until their owner creates a new link.
- Events already stored with a refused recurrence rule stay; the app shows them once, on
  their start. WebPs uploaded before have no preview until uploaded again. A member at
  the picture quota because page history still holds images needs a higher
  `HIWISKI_MEDIA_QUOTA_PER_MEMBER`.
- Subscriptions someone attached to another member's calendar stop refreshing; the
  calendar's owner can remove them without losing the calendar.
- Apps older than this version show the cards of a second done column in the first
  one; update the apps before giving a board several done columns.
- **New mandatory variable `HIWISKI_BACKUP_DIR`**, the directory on the machine the
  backups go to (`.env.example`: `./backups`), and a new `docker-compose.yml` that
  mounts it. Archives from before (`*.hiwiski.zip` in the `hiwiski-data` volume) are
  unencrypted and cannot be restored by this version; copy them out first
  (`docker compose cp app:/data/backup ./old-backups`) if you want to keep them, and
  keep them private.
- An existing server has no backup password yet and backs up nothing until one is set:
  *Account → Settings → Backup → Forgot it? Set a new one*. The settings say so.
- The first start of a new version backs up before it migrates; the app is reachable
  once that backup is written. If it fails (a full disk, mostly), the server does not
  start and the previous version still does.
