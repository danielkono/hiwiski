package de.danielkononov.hiwiski.dashboard.internal;

import static de.danielkononov.hiwiski.db.generated.Tables.CALENDAR;
import static de.danielkononov.hiwiski.db.generated.Tables.EVENT;
import static de.danielkononov.hiwiski.db.generated.Tables.TODO;
import static de.danielkononov.hiwiski.db.generated.Tables.TODO_LIST;
import static de.danielkononov.hiwiski.db.generated.Tables.WIDGET;
import static de.danielkononov.hiwiski.db.generated.Tables.WIKI_PAGE;

import de.danielkononov.hiwiski.api.model.ChangeEnvelope;
import de.danielkononov.hiwiski.db.generated.tables.records.BoardRecord;
import de.danielkononov.hiwiski.sync.VisibleItems;
import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.UUID;
import org.jooq.Condition;
import org.jooq.DSLContext;
import org.jooq.Field;
import org.jooq.impl.DSL;
import org.springframework.stereotype.Component;
import tools.jackson.databind.ObjectMapper;

/**
 * What a board's tiles show, in its owner's name -- the content the wall tablet gets,
 * and what it may fetch the images of.
 */
@Component
class BoardTiles {

    private final DSLContext db;
    private final VisibleItems visible;

    /** The application's mapper: one of its own ignored the configured modules. */
    private final ObjectMapper mapper;

    BoardTiles(DSLContext db, VisibleItems visible, ObjectMapper mapper) {
        this.db = db;
        this.visible = visible;
        this.mapper = mapper;
    }

    /**
     * What the tiles name: their calendars and events, their lists and tasks, their
     * pages -- in the owner's name, as a snapshot pull would deliver them to the owner.
     * A calendar tile without a choice shows every calendar, a lists tile
     * without one every list, a recipe tile picks among all recipes.
     */
    List<ChangeEnvelope> of(BoardRecord board) {
        var calendars = new Wanted();
        var lists = new Wanted();
        var pages = new Wanted();
        boolean recipes = false;
        for (var row : db.selectFrom(WIDGET)
                .where(WIDGET.BOARD_ID.eq(board.getId()))
                .and(WIDGET.DELETED_AT.isNull())
                .fetch()) {
            Map<String, Object> config = config(row.getConfig());
            switch (row.getKind()) {
                case "CALENDAR", "CALENDAR_WEEK" -> calendars.addAll(ids(config.get("calendarIds")));
                case "TODO_LISTS" -> lists.addAll(ids(config.get("listIds")));
                case "TODO_LIST", "SHOPPING_LIST", "KANBAN_BOARD" -> lists.add(id(config.get("listId")));
                case "WIKI_PAGE" -> pages.add(id(config.get("pageId")));
                case "RECIPE" -> recipes = true;
                default -> {
                    // A clock or a note shows nothing it would have to read.
                }
            }
        }

        UUID owner = board.getOwnerId();
        var items = new ArrayList<ChangeEnvelope>();
        if (calendars.asked()) {
            items.addAll(visible.visibleTo(owner, "CALENDAR", calendars.of(CALENDAR.ID)));
            items.addAll(visible.visibleTo(owner, "EVENT", calendars.of(EVENT.CALENDAR_ID)));
        }
        if (lists.asked()) {
            items.addAll(visible.visibleTo(owner, "TODO_LIST", lists.of(TODO_LIST.ID)));
            items.addAll(visible.visibleTo(owner, "TODO", lists.of(TODO.LIST_ID)));
        }
        if (pages.asked() || recipes) {
            Condition wanted = DSL.falseCondition();
            if (pages.asked()) {
                wanted = wanted.or(pages.of(WIKI_PAGE.ID));
            }
            if (recipes) {
                wanted = wanted.or(WIKI_PAGE.KIND.eq("RECIPE"));
            }
            items.addAll(visible.visibleTo(owner, "WIKI_PAGE", wanted));
        }
        return items;
    }

    /**
     * The items of one kind the tiles ask for: some by ID, or -- a tile without a
     * choice -- all of them.
     */
    private static final class Wanted {
        private final Set<UUID> ids = new LinkedHashSet<>();
        private boolean asked;
        private boolean all;

        void add(UUID id) {
            asked = true;
            if (id != null) {
                ids.add(id);
            }
        }

        /** An empty choice is "all". */
        void addAll(List<UUID> chosen) {
            asked = true;
            if (chosen.isEmpty()) {
                all = true;
            }
            ids.addAll(chosen);
        }

        boolean asked() {
            return asked;
        }

        Condition of(Field<UUID> column) {
            return all ? DSL.trueCondition() : column.in(ids);
        }
    }

    private static UUID id(Object value) {
        try {
            return value instanceof String text ? UUID.fromString(text) : null;
        } catch (IllegalArgumentException e) {
            return null;
        }
    }

    private static List<UUID> ids(Object value) {
        if (!(value instanceof List<?> values)) {
            return List.of();
        }
        return values.stream().map(BoardTiles::id).filter(Objects::nonNull).toList();
    }

    /** A broken configuration must not cost the whole board: the tile shows nothing. */
    @SuppressWarnings("unchecked")
    private Map<String, Object> config(org.jooq.JSONB value) {
        if (value == null || value.data() == null) {
            return Map.of();
        }
        try {
            return mapper.readValue(value.data(), Map.class);
        } catch (RuntimeException e) {
            return Map.of();
        }
    }
}
