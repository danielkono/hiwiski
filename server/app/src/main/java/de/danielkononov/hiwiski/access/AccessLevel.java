package de.danielkononov.hiwiski.access;

/**
 * The three levels.
 *
 * <p>There are no more. An earlier version had 23 permissions, four roles and a role editor; what
 * was needed was the question "who sees this".
 */
public enum AccessLevel {

    /** See, search, comment, link. */
    READ,

    /**
     * Additionally: toggle a task's status and check off occurrences of a series.
     * <strong>Nothing else</strong> -- no title, no date, no deleting.
     *
     * <p>This level is not optional: the design requires it on the wall tablet and on the
     * kids' shopping list. With only <em>read</em> and <em>write</em> this cannot be
     * expressed -- either the tablet can do nothing, or it can delete the list.
     */
    CHECK,

    /**
     * Additionally: create, change, delete within the container.
     *
     * <p><strong>Not:</strong> change the share or delete the container. Only the owner
     * may do that.
     */
    WRITE;

    /**
     * The fields that <em>check off</em> covers.
     *
     * <p>They live with the level and not in the domain module because the level itself
     * defines them: "toggle a task's status, move a card to another column of a board and
     * check off occurrences of a series" — on a board the column is the progress, and
     * moving a card into the done column is ticking it off. If a module came along with a
     * check-off field of its own, it would belong here — and the list would stay readable
     * in one place. Public for the dashboard's address, which ticks off and nothing else
     * whatever its owner's level.
     */
    public static final java.util.Set<String> CHECK_FIELDS =
            java.util.Set.of("status", "columnId", "doneAt", "doneBy", "skipped", "occurrenceDate");

    /** Whether this level allows at least as much as the other. */
    public boolean atLeast(AccessLevel other) {
        return ordinal() >= other.ordinal();
    }

    public static AccessLevel parse(String value) {
        for (AccessLevel level : values()) {
            if (level.name().equals(value)) {
                return level;
            }
        }
        return READ;
    }
}
