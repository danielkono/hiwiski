package de.danielkononov.hiwiski.dashboard.internal;

import static de.danielkononov.hiwiski.db.generated.Tables.WIDGET;

import de.danielkononov.hiwiski.access.AccessLevel;
import de.danielkononov.hiwiski.api.DashboardApi;
import de.danielkononov.hiwiski.api.model.BoardContent;
import de.danielkononov.hiwiski.api.model.BoardPush;
import de.danielkononov.hiwiski.api.model.BoardView;
import de.danielkononov.hiwiski.api.model.DashboardTicket;
import de.danielkononov.hiwiski.api.model.Mutation;
import de.danielkononov.hiwiski.api.model.MutationResult;
import de.danielkononov.hiwiski.api.model.MutationStatus;
import de.danielkononov.hiwiski.api.model.PinboardArea;
import de.danielkononov.hiwiski.api.model.PushResponse;
import de.danielkononov.hiwiski.api.model.WidgetView;
import de.danielkononov.hiwiski.platform.ChangeSequence;
import de.danielkononov.hiwiski.sync.AddressPushes;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.jooq.DSLContext;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.RestController;
import tools.jackson.databind.ObjectMapper;

/**
 * The dashboard at its own address.
 *
 * <p><strong>No login, does not expire, revocable</strong>. A wall tablet as a
 * full account would bring along a lot of questions nobody wants to answer — a token
 * without expiry in the keychain, an app that never logs out, a way out of full screen
 * without a keyboard. The address solves all three.
 *
 * <p><strong>The session of this address is restricted to the board's owner</strong>
 * and can do nothing they cannot: the stream ticket runs in their name, and the stream
 * filters as it would for them. A board therefore never shows anything its owner would
 * not be allowed to see.
 *
 * <p>"Regenerate address" needs no endpoint of its own: the token is a field on the
 * board and goes through sync. Whoever overwrites it kills the old address
 * <strong>immediately</strong> — the query below no longer finds it. A stream opened
 * with the old address runs on until it times out; it carries only change positions,
 * and the content behind them needs a valid address.
 */
@RestController
class PublicBoardController implements DashboardApi {

    private static final org.slf4j.Logger log = org.slf4j.LoggerFactory.getLogger(PublicBoardController.class);

    private final DSLContext db;
    private final DashboardAddresses addresses;
    private final BoardByAddress boards;
    private final BoardPinboard pinboard;
    private final BoardTiles tiles;
    private final AddressPushes pushes;
    private final ChangeSequence sequence;

    /** The application's mapper: one of its own ignored the configured modules. */
    private final ObjectMapper mapper;

    PublicBoardController(
            DSLContext db,
            DashboardAddresses addresses,
            BoardByAddress boards,
            BoardPinboard pinboard,
            BoardTiles tiles,
            AddressPushes pushes,
            ChangeSequence sequence,
            ObjectMapper mapper) {
        this.db = db;
        this.addresses = addresses;
        this.boards = boards;
        this.pinboard = pinboard;
        this.tiles = tiles;
        this.pushes = pushes;
        this.sequence = sequence;
        this.mapper = mapper;
    }

    @Override
    public ResponseEntity<BoardView> getPublicBoard(String token) {
        var board = board(token);

        var widgets = db.selectFrom(WIDGET)
                .where(WIDGET.BOARD_ID.eq(board.getId()))
                .and(WIDGET.DELETED_AT.isNull())
                .orderBy(WIDGET.GRID_Y.asc(), WIDGET.GRID_X.asc(), WIDGET.POSITION.asc())
                .fetch()
                .map(row -> {
                    var widget = new WidgetView(
                            row.getId(),
                            row.getKind(),
                            row.getGridX(),
                            row.getGridY(),
                            row.getGridW(),
                            row.getGridH(),
                            row.getPosition());
                    widget.setConfig(config(row.getConfig()));
                    return widget;
                });

        var view = new BoardView(
                board.getId(),
                board.getOwnerId(),
                layout(board.getLayout()),
                board.getColumns(),
                widgets);
        view.setName(board.getName());
        // As chosen, whether or not its owner can still see it: the tablet then says the
        // pinboard is not there instead of showing the tiles it was set up not to show.
        view.setPinboardId(board.getPinboardId());
        view.setPinboardArea(area(board.getPinboardArea()));
        return ResponseEntity.ok(view);
    }

    /** The part of the pinboard the board opens on, as it was synced; none: the whole. */
    private PinboardArea area(org.jooq.JSONB stored) {
        if (stored == null || stored.data() == null) {
            return null;
        }
        var value = mapper.readValue(stored.data(), Object.class);
        if (!DashboardSyncTypes.area(value)) {
            return null;
        }
        var area = (Map<?, ?>) value;
        return new PinboardArea(
                ((Number) area.get("x")).intValue(),
                ((Number) area.get("y")).intValue(),
                ((Number) area.get("width")).intValue(),
                ((Number) area.get("height")).intValue());
    }

    /**
     * What the tiles name: their calendars and events, their lists and tasks, their
     * pages -- in the owner's name, as a snapshot pull would deliver them to the owner.
     * A calendar tile without a choice shows every calendar, a lists tile
     * without one every list, a recipe tile picks among all recipes.
     */
    @Override
    public ResponseEntity<BoardContent> getPublicBoardContent(String token) {
        var board = board(token);
        if (board.getPinboardId() != null) {
            // The pinboard instead of the tiles: what its elements show, and nothing the
            // tiles would have named besides.
            var shown = pinboard.of(board);
            var content = new BoardContent(shown.items());
            content.setAccess(shown.access());
            content.setMembers(pinboard.members());
            return ResponseEntity.ok(content);
        }
        return ResponseEntity.ok(new BoardContent(tiles.of(board)));
    }

    /**
     * Ticking off on the wall tablet: the board owner's push, cut down to what a board
     * may do -- the check-off fields of a task its pinboard shows. A mutation beyond
     * that is refused before it reaches the sync; what is left goes through the sync's
     * own checks, so the owner's level, the archive and conflicts apply as on their
     * phone.
     */
    @Override
    public ResponseEntity<PushResponse> pushToBoard(String token, BoardPush request) {
        var board = board(token);
        var shown = pinboard.of(board);
        var mutations = request.getMutations();
        List<Mutation> allowed = mutations.stream()
                .filter(mutation -> checksOff(mutation, shown))
                .toList();
        var applied = new java.util.ArrayDeque<>(
                allowed.isEmpty() ? List.<MutationResult>of() : pushes.push(board.getOwnerId(), allowed));
        // In the order they came: the device matches each answer to its mutation.
        List<MutationResult> results = new java.util.ArrayList<>(mutations.size());
        for (Mutation mutation : mutations) {
            if (checksOff(mutation, shown)) {
                results.add(applied.removeFirst());
                continue;
            }
            // A task the board does not show answers like one that does not exist.
            var result = new MutationResult(mutation.getMutationId(), MutationStatus.REJECTED);
            result.setEntityId(mutation.getEntityId());
            result.setCode(ACCESS_DENIED);
            results.add(result);
        }
        // What the tablet sent and the server did not take is said in the log, by its
        // ids: the tablet drops it and shows the server's state, so nobody would ever
        // learn why a box did not stay ticked.
        for (MutationResult result : results) {
            if (result.getStatus() != MutationStatus.APPLIED && result.getStatus() != MutationStatus.DUPLICATE) {
                log.info(
                        "board {} mutation {} on {} {}: {}",
                        board.getId(),
                        result.getMutationId(),
                        result.getEntityId(),
                        result.getStatus().getValue(),
                        result.getCode());
            }
        }
        return ResponseEntity.ok(new PushResponse(results, sequence.current()));
    }

    private static final String ACCESS_DENIED = "access.denied";
    private static final String TASK = "TODO";
    private static final String UPSERT = "upsert";

    /** A change of a task the pinboard shows, in nothing but its check-off fields. */
    private static boolean checksOff(Mutation mutation, BoardPinboard.Shown shown) {
        return TASK.equals(mutation.getEntityType())
                && mutation.getOp() != null
                && UPSERT.equals(mutation.getOp().getValue())
                && mutation.getEntityId() != null
                && mutation.getFields() != null
                && !mutation.getFields().isEmpty()
                && AccessLevel.CHECK_FIELDS.containsAll(mutation.getFields().keySet())
                && shown.mayCheck(mutation.getEntityId());
    }

    @Override
    public ResponseEntity<DashboardTicket> createDashboardTicket(String token) {
        var board = board(token);
        // In the owner's name: the stream then filters as it would for them. And bound
        // to the address: it ends when the address does.
        var issued = addresses.ticket(board.getId(), board.getOwnerId(), token);
        return ResponseEntity.ok(new DashboardTicket(issued.value(), issued.expiresAt()));
    }

    private de.danielkononov.hiwiski.db.generated.tables.records.BoardRecord board(String token) {
        return boards.find(token);
    }

    /**
     * A layout this server does not know -- from a newer or broken client -- shows the
     * board as a grid, which is what a dashboard is, instead of failing the whole board
     * with a 400 on the wall tablet. A broken tile is tolerated the same way.
     */
    private static BoardView.LayoutEnum layout(String value) {
        try {
            return BoardView.LayoutEnum.fromValue(value);
        } catch (IllegalArgumentException unknown) {
            return BoardView.LayoutEnum.GRID;
        }
    }

    @SuppressWarnings("unchecked")
    private Map<String, Object> config(org.jooq.JSONB value) {
        if (value == null || value.data() == null) {
            return Map.of();
        }
        try {
            return mapper.readValue(value.data(), Map.class);
        } catch (RuntimeException e) {
            // A broken configuration must not cost the whole board -- the widget then
            // shows its placeholder.
            return Map.of();
        }
    }
}
