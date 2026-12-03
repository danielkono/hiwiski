-- A board can show a pinboard instead of its tiles: the start page and the wall
-- tablet then show that page's canvas, to be moved around and ticked off on. The tiles
-- stay where they are, for when the pinboard is taken off the board again.
--
-- No foreign key to wiki_page: pages are deleted softly and come back from the trash,
-- and a board pointing to a page that is gone or no longer visible to its owner shows a
-- notice rather than losing the choice. What the board may show is decided where it is
-- read, by its owner's access, as for the ids in a tile's configuration.
--
-- One nullable column: the previous server version starts on this schema unchanged.

ALTER TABLE board ADD COLUMN pinboard_id uuid;
