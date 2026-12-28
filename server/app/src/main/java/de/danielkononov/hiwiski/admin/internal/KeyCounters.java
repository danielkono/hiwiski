package de.danielkononov.hiwiski.admin.internal;

import static de.danielkononov.hiwiski.db.generated.Tables.ENTITY_KEY_CLAIMABLE;
import static de.danielkononov.hiwiski.db.generated.Tables.ENTITY_KEY_COUNTER;

import java.util.Map;
import org.jooq.DSLContext;
import org.springframework.stereotype.Component;

/**
 * The readable keys' counters over a restore.
 *
 * <p>The archive's counters stand where they stood at the backup. The numbers issued
 * since are in the texts written since ("see #TD-405") and on the items the devices
 * bring back -- and the counter, started again at the archive's value, gave them to
 * other items: a mention then led to the wrong task, which is worse than to none.
 *
 * <p>So the counters go on from the higher of the archive's and the current value, and
 * the numbers in between -- issued after the backup, lost with the restore -- may be
 * claimed by the items that had them ({@code entity_key_claimable}). A fresh server
 * has no current value to compare with: its counters jump ahead by {@link #FRESH_GAP},
 * and that gap is what may be claimed.
 */
@Component
class KeyCounters {

    /**
     * Numbers kept free on a fresh server for what the lost one issued after the backup:
     * more than a family creates of one kind between two backups.
     */
    static final long FRESH_GAP = 1000;

    private final DSLContext db;

    KeyCounters(DSLContext db) {
        this.db = db;
    }

    /** The current counters, by type -- taken before the restore replaces them. */
    Map<String, Long> capture() {
        return db.select(ENTITY_KEY_COUNTER.ENTITY_TYPE, ENTITY_KEY_COUNTER.NEXT)
                .from(ENTITY_KEY_COUNTER)
                .fetchMap(ENTITY_KEY_COUNTER.ENTITY_TYPE, ENTITY_KEY_COUNTER.NEXT);
    }

    /**
     * Over the restored counters: each goes on past what was issued, and what the
     * restore lost may be claimed again. {@code before} is what {@link #capture()} took;
     * on a {@code fresh} server it tells nothing about the lost one and is not read.
     */
    void carryOver(Map<String, Long> before, boolean fresh) {
        // What the archive brought is about the archive's own past restore: the numbers
        // lost now are counted from the archive's counters, which already go past it.
        db.deleteFrom(ENTITY_KEY_CLAIMABLE).execute();
        var restored = db.select(ENTITY_KEY_COUNTER.ENTITY_TYPE, ENTITY_KEY_COUNTER.NEXT)
                .from(ENTITY_KEY_COUNTER)
                .fetchMap(ENTITY_KEY_COUNTER.ENTITY_TYPE, ENTITY_KEY_COUNTER.NEXT);
        restored.forEach((type, archived) -> {
            long issued = fresh ? archived + FRESH_GAP : before.getOrDefault(type, archived);
            if (issued <= archived) {
                return;
            }
            db.update(ENTITY_KEY_COUNTER)
                    .set(ENTITY_KEY_COUNTER.NEXT, issued)
                    .where(ENTITY_KEY_COUNTER.ENTITY_TYPE.eq(type))
                    .execute();
            db.insertInto(ENTITY_KEY_CLAIMABLE)
                    .set(ENTITY_KEY_CLAIMABLE.ENTITY_TYPE, type)
                    .set(ENTITY_KEY_CLAIMABLE.CLAIMABLE_FROM, archived)
                    .set(ENTITY_KEY_CLAIMABLE.CLAIMABLE_TO, issued)
                    .execute();
        });
    }
}
