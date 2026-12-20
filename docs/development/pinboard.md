# The pinboard

A page of the kind `PINBOARD` keeps its elements (`pinboard_node`) and connections
(`pinboard_edge`) as items of their own, whose container is the page
([wiki-page-kinds.md](wiki-page-kinds.md), "A kind with items of its own"). This page
says where things go when the map grows: a field, a value, an element kind.

## A field of an element or a connection

Every synced field goes by its name on the wire, from the contract to the screen. An
element's fields are in `PinboardNode.fields`, a connection's in `PinboardEdge.fields`,
and what goes over every field goes over that map: reading a row, storing what the
sync brings, writing a change, bringing an element back, telling two versions apart,
this device's version in a conflict, "Undo" and "Redo". A new field is added in these
places and nowhere else:

1. **The contract**: the field in `PinboardNodeFields` or `PinboardEdgeFields`
   (`api/components/wiki.yaml`) — optional, and described with what an app that
   does not know it shows. Then `./gradlew :api:updateBundledSpec` in `server/` and
   the client generated again ([api.md](api.md)).
2. **The server**: its column in a new Flyway migration — a released one is never
   edited —, its `SyncField` in `PinboardSyncTypes`, and, for a name in capitals or a
   number with bounds, its check in the type's `refusal`; a test in `PinboardIT`.
3. **The device's database**: its column in `PinboardNodes` or `PinboardEdges`
   (`lib/core/db/tables.dart`) — until the pinboard's first release, schema step 20
   creates both tables whole and a column needs no step of its own; after it, a step
   that adds the column ([app.md](app.md), "The local database"). Its line in the
   element of `test/core/stored_item_test.dart`, which sends every field back out, and
   in `pinboardNodeColumns` or `pinboardEdgeColumns` (`lib/core/db/synced_columns.dart`),
   which maps the field to its column for the sync codec and the repository alike.
4. **The domain**: its name in `WireFields` and, for named values, a class of
   constants in `lib/core/common/wire.dart` that says what an unknown one is drawn as;
   its property on `PinboardNode` or `PinboardEdge`, its line in `fields` and its line in
   `fromFields` (`lib/domain/wiki/pinboard.dart`) — next to each other.
5. **Its name**: in the history (`historyFieldLabel`) and, where its value means
   something to read in a conflict, in `pinboard_conflict_bar.dart`.
6. **The screen**: it is set with `PinboardViewModel.setFields(node, {field: value})`
   — `setFieldsOfAll` for a group, `setEdgeFields` for a connection — and drawn where
   the element is drawn. "Undo", "Redo", the sync and conflicts come with it.

`test/pinboard_fields_test.dart` takes the fields from the contract and follows each one
through all of that: stored and read, sent again whole, two versions told apart,
changed and taken back, this device's in a conflict, named in the history. A field
forgotten anywhere on the way fails there, by its name. On the server,
`PinboardIT.everyFieldTheContractNamesIsKeptAndHandedOn` does the same with the
contract's generated classes: every field is kept and handed to the next device.

## A value of a field

A new shape, a new place for a note's text, a new kind of line: its constant in
`wire.dart`, its name for people in the ARB files, and where it is drawn. The server
takes any name in capitals for these fields, and an older app draws a value it does
not know as the field's default — the constants' class says which.

## An element kind

An element's `kind` is a name in capitals (`PinboardKinds`); the server takes any, and
an app that does not know one keeps it and draws a placeholder that is only moved,
coloured, connected and taken away. A kind is described once for each part of the
app:

1. **What it is** — `lib/domain/wiki/pinboard_kinds.dart`: its `PinboardKind`, which
   says whether it is drawn on a surface of its own, takes a colour, shows text with
   a colour and size, has an outline to choose, room to place its text, a line to
   thicken; whether it keeps its shape when resized, takes the size of the last of
   its kind, can be edited and connected; and how its words read for a search and in
   lists. The rules and the choices offered for a selected element ask this, so a new
   kind is offered what its description allows without naming it anywhere else.
2. **How it is drawn** — `PinboardElementView.lookOf`
   (`lib/features/wiki/view/pinboard/pinboard_element.dart`): its symbol, what a screen
   reader says for it, and the widget that shows it — on the canvas, on the page's
   preview and in the map saved as a picture alike.
3. **How it is made and changed** — `_kindTools` on the map's screen
   (`lib/features/wiki/pinboard/view/pinboard_screen.dart`): its entry on the "Add"
   menu, what is asked for a new one and its size, what is asked to change it, and
   what a tap does where the map is read.

What it holds goes into the fields an element already has — `text` for words or a
picture, `target` for what it points to (`hiwiski://<type>/<id>`) — and into fields of
its own where it needs more ("A field of an element or a connection" above). The
choices for a selected element are plain data (`PinboardCornerOption`): the corner
draws them, and another way to offer them would draw the same list.

`test/pinboard_kinds_test.dart` checks that every kind the app knows is drawn as
itself; `pinboard_screen_test.dart` that every kind but a stroke is on the "Add" menu.

A kind that is a view of an item elsewhere in the app — a list, a page — may not need
to be a kind at all: a link element points to any item the link index knows and shows
its content as its preview does (`PinboardLinkContent`). A new kind is for what a
link's preview cannot show. The week of calendars (`CALENDAR`) is one: several
calendars at once, in a week of its own (`week`, or the current one for whoever
looks), with fields of its own for both. Its view is a component,
`lib/components/calendar_week/`, which shows what the calendar shows — a calendar
the reader cannot see is not on their device, and its events show nowhere.

## An outline

An element with a surface — a note, a link — is drawn in an outline (`shape`,
`PinboardShapes`); an unknown one is a rounded rectangle. An outline is described in
two places:

1. **Its geometry** — `lib/domain/wiki/pinboard_shapes.dart`: its `PinboardShape`, how
   far a connection reaches from the element's middle towards it, how wide it is at a
   height (the lines of a note that follows its shape), and the same outline a margin
   inside it.
2. **Its look** — `PinboardElementView.shapeLookOf`: its name, its border, and the room
   between it and the largest box of text inside it.

The outline sheet offers every outline there is (`pinboardShapes`), in that order, and
a conflict names them by their look; `test/pinboard_kinds_test.dart` checks that each
is drawn and named as itself. What an outline is drawn with — a border's colour and
thickness — are fields of the element, read where its border is drawn
(`PinboardElementView.build`).

## A pen option

The pen draws strokes, elements of the kind `DRAWING`, with what it is set to on the
map's screen — its colour, its thickness, the shape it draws. A new option is a field
of the element (above), its setting next to the others on the screen with its choice
in the pen's menu, and its value in the fields `PinboardViewModel.draw` is given. The
stroke being drawn and the stroke drawn are both painted by `paintStroke`, so what the
option changes in the drawing is changed there once.

## The choices and the tools

The corner shows what can be added, drawn and done with a selection; each choice is
plain data (`PinboardCornerOption`: a key, a symbol, a name, what a tap does), built by
the screen from what the selection's kind allows. Another way to offer them — a bar,
a panel — draws the same lists.

## Moving and zooming

The canvas (`PinboardCanvas`) builds the map for a camera, not for every frame of it.
While the map is moved or zoomed, only the transform it is drawn with follows the
camera (`PinboardCamera`); the map itself — every element, a list's rows, a week's
events — is the one built before, drawn once behind a `RepaintBoundary` and moved as
drawn. It is built anew once the camera has kept still for a moment, once it has zoomed
by a factor of two from what was built, or once the view comes within half a screen of
the edge of what was built: a screen's worth around the view
(`PinboardCamera.around`). Built anew in every frame, the map stuttered in the browser,
in Safari above all.

A picture shows the server's preview, and past the preview's size on screen the
original, decoded in steps of half an octave of the size it is seen at (`_Picture` in
`pinboard_element.dart`) — so it turns sharp once the map has been built for the zoom.
Seen smaller, it keeps the original it has as long as that is at most twice as wide as
wanted: each decode of an original reads the whole file again, which in Safari holds up
the screen for a moment.

## The demo's pinboard

The demo has a pinboard (`app/assets/demo/demo-<lang>.json`, the page whose entry has
`pinboard`): its elements in the order they lie on each other, each with its kind, box,
`text` and `look` — fields by their names on the wire — and its connections by the
`key`s of their ends. What an element shows is named in the sample data's own words:

- `image`: a picture in `app/assets/demo/images/`, without its location and camera
  data; `text` is its name.
- `target`: a page or a list, by `page:<key>` or `list:<key>`.
- `member`: a member, by their place in the family.
- `calendars`: the calendars of a calendar week, by their `key`s; `week` the week, that
  many after this one — or, with `date` (`MM-DD`), after the week of the next such day,
  so a summer holiday stays in summer. Its events are placed the same way (`week`,
  `weekday`, `date`).
- `points`: a stroke on the pinboard — with `pen`, the two corners of a shape the pen
  draws; or `stroke`, the points as a pinboard keeps them, for a stroke copied from one.

`Demo` places them as the pinboard's screen does; a new kind or field can be shown
there, and `demo_seed_test.dart` checks that every element arrives. The pinboard is the
website's scene `pinboard` too ([website.md](website.md)).

## On a board

A board — the start page, the dashboard on the wall tablet — can show a pinboard
instead of its tiles (`pinboardId` on the board, chosen in the setup of each: the
start page's under *Customise*, the dashboard's under *Account*). The tiles stay on the
board meanwhile. What the board shows is the pinboard's canvas, never edited
(`PinboardOnBoard`, reached from the board's screens through
`core/routing/board_pinboard.dart`): it opens on the part chosen for the board, is
moved and zoomed freely, and its button brings that part back.

The part (`pinboardArea` on the board, a rectangle in the map's units; none: the whole
map) is chosen as it was seen: *Choose part* in the setup opens the pinboard as the
board shows it (`PinboardAreaScreen`), and *Use* takes exactly what is in view
(`PinboardCamera.shown`). The board shows it with `PinboardCamera.frame`: all of the
part as large as the screen allows, without the margin a fit leaves, and more of the
map beside it where the screen has another shape than the one it was chosen on — the
same part on a phone held upright and on a tablet across.

On the start page the pinboard runs under the greeting, which lies over it on a fading
ground (`HiwiskiPage.bodyUnderHeader`), and on a phone under the status bar too: more
of the pinboard is seen. The page tells it how much the header and the status bar
cover as the top of `MediaQuery.paddingOf`, measured in the same layout; the board
gives that to the camera as its `padding`, so the part chosen and the whole map are
placed below the greeting, not under it. Its part is chosen under the same greeting
(`over` of `PinboardAreaScreen`, given by the start page's setup): what is seen below
it there is what the start page shows below it. A new part chosen while a
board shows the pinboard moves it there; choosing another pinboard drops the part,
which belonged to the one before.

On the start page it is read as on the pinboard's own page: a tap on an element does
what it does there (`openPinboardElement`, shared by both), a note's boxes tick, a
calendar's event opens. On the wall tablet nothing opens and no text changes. That is
not passed down to each element but said once around the canvas
(`core/ui/board_reading.dart`); the places that open or tick a text's box ask for it
themselves — `openLinkTarget`, `openOccurrence`, a link chip, a link in a text, the
boxes in `LinkedMarkdown` and `LinkedFlow` — so whatever an element shows inside it, a
list, a page, a task, a week, follows without being told. What stays is ticking a task
off and moving a card: those are the item's own fields, not a text.

On the wall tablet the pinboard is read from the board's content
(`getPublicBoardContent`): its page, its elements and connections, and what they show
— the items its link elements point to, the calendars of its weeks — with the
family's members and what the board may tick off. The server decides all three in one
place (`BoardPinboard` in `dashboard`), so that what the tablet is shown, what it may
tick off (`pushToBoard`) and which images it may fetch under its address cannot drift
apart. On the tablet the same repositories write the same way as on a phone
(`LocalWrites`); their sync trigger sends to the board's address instead
(`KioskRepository.push`). While the server is out of reach the board shows what it had
and ticks nothing off.

A new element kind that shows an item of its own has to be named in `BoardPinboard` as
well, or the wall tablet shows it empty.
