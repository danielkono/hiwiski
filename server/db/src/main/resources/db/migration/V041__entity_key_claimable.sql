-- The readable keys a restore lost. Issued by the server after the backup, they are in
-- the texts written since ("see #TD-405") but on no item any more once the archive is
-- back. A device bringing such an item back may claim its key again, while it is free:
-- a number from `claimable_from` up to, not including, `claimable_to`. Without this,
-- the counter started again at the archive's value and gave those numbers to other
-- items -- a mention then led to the wrong task.
--
-- A table of its own rather than columns of `entity_key_counter`: the previous server
-- version restores an archive by copying the tables it migrated a staging schema to,
-- and skips a table only this schema has; a column it does not know would stop it.
--
-- Forward compatible: the previous server version starts on this schema and never
-- reads this table.

CREATE TABLE entity_key_claimable (
    entity_type text NOT NULL PRIMARY KEY,
    claimable_from bigint NOT NULL,
    claimable_to bigint NOT NULL,
    CONSTRAINT entity_key_claimable_range CHECK (claimable_from < claimable_to)
);
