package de.danielkononov.hiwiski.dashboard.internal;

import static de.danielkononov.hiwiski.db.generated.Tables.BOARD;
import static de.danielkononov.hiwiski.db.generated.Tables.MEMBER;

import de.danielkononov.hiwiski.db.generated.tables.records.BoardRecord;
import de.danielkononov.hiwiski.platform.HiwiskiException;
import org.jooq.DSLContext;
import org.springframework.stereotype.Component;

/** The dashboard a wall tablet opened, by the token in its address. */
@Component
class BoardByAddress {

    private static final String DASHBOARD = "DASHBOARD";

    private final DSLContext db;

    BoardByAddress(DSLContext db) {
        this.db = db;
    }

    /**
     * A newly generated token kills the old address immediately -- and disabling the
     * owner does too: the address can do nothing its owner cannot, and a member who left
     * the household keeps no wall tablet showing the family's board.
     */
    BoardRecord find(String token) {
        var board = db.select(BOARD.fields())
                .from(BOARD)
                .join(MEMBER)
                .on(MEMBER.ID.eq(BOARD.OWNER_ID))
                .where(BOARD.TOKEN.eq(token))
                // Only a dashboard has an address; a token on another board, synced
                // by a broken client, opens nothing.
                .and(BOARD.KIND.eq(DASHBOARD))
                .and(BOARD.DELETED_AT.isNull())
                .and(MEMBER.DISABLED_AT.isNull())
                .fetchOneInto(BOARD);
        if (board == null) {
            // A revoked address looks like a made-up one.
            throw HiwiskiException.notFound("dashboard.board_not_found");
        }
        return board;
    }
}
