-- A start page for each device: a board of the kind DEVICE_START belongs to one
-- installation of the app, named by `device` (the id the app makes for itself on first
-- use and keeps across sign-ins). A member has one for each of their devices; the
-- board of the kind START they had before stays, as what a new device starts from and
-- what an older app still shows.
--
-- Forward compatible: the previous server version starts on this schema. It knows no
-- `device` and still finds one START and one DASHBOARD per member; only a second
-- DEVICE_START, which it never makes, needs the indexes below.

ALTER TABLE board ADD COLUMN device text;

-- One board of each other kind per member, as before.
DROP INDEX board_one_per_kind;
CREATE UNIQUE INDEX board_one_per_kind ON board USING btree (owner_id, kind)
    WHERE deleted_at IS NULL AND kind <> 'DEVICE_START';

-- One start page per device of a member.
CREATE UNIQUE INDEX board_one_per_device ON board USING btree (owner_id, device)
    WHERE deleted_at IS NULL AND kind = 'DEVICE_START';
