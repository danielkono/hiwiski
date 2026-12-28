-- Whether members who see a calendar may put it into a calendar link of their own (the
-- ICS address a phone or grandma subscribes to). Only the owner sets it. Without it, a
-- link served only its maker's own calendars, and a shared calendar chosen for it
-- delivered nothing, without a word.
--
-- Forward compatible: the previous server version starts on this schema. It does not
-- write the column (the default applies) and serves its links from their maker's own
-- calendars, as before.

ALTER TABLE calendar ADD COLUMN publishable boolean NOT NULL DEFAULT false;
