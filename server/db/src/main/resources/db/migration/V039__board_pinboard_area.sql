-- The part of its pinboard a board opens on, and the button on the board goes back
-- to: a rectangle in the pinboard's units ({"x", "y", "width", "height"}), chosen in
-- the board's settings as what a screen showed. NULL: the whole pinboard.
--
-- One JSON value, replaced as a whole like a tile's configuration: a part is chosen at
-- once, and two devices choosing at the same time mean the same field, not four.
--
-- One nullable column: the previous server version starts on this schema unchanged.

ALTER TABLE board ADD COLUMN pinboard_area jsonb;
