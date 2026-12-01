package de.danielkononov.hiwiski.dashboard.internal;

import static de.danielkononov.hiwiski.db.generated.Tables.CALENDAR;
import static de.danielkononov.hiwiski.db.generated.Tables.EVENT;
import static de.danielkononov.hiwiski.db.generated.Tables.MEMBER;
import static de.danielkononov.hiwiski.db.generated.Tables.PINBOARD_EDGE;
import static de.danielkononov.hiwiski.db.generated.Tables.PINBOARD_NODE;
import static de.danielkononov.hiwiski.db.generated.Tables.TODO;
import static de.danielkononov.hiwiski.db.generated.Tables.TODO_LIST;
import static de.danielkononov.hiwiski.db.generated.Tables.WIKI_PAGE;

import de.danielkononov.hiwiski.access.Access;
import de.danielkononov.hiwiski.access.AccessLevel;
import de.danielkononov.hiwiski.api.model.BoardItemAccess;
import de.danielkononov.hiwiski.api.model.ChangeEnvelope;
import de.danielkononov.hiwiski.api.model.ColorToken;
import de.danielkononov.hiwiski.api.model.Member;
import de.danielkononov.hiwiski.db.generated.tables.records.BoardRecord;
import de.danielkononov.hiwiski.sync.VisibleItems;
import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.regex.Pattern;
import org.jooq.DSLContext;
import org.springframework.stereotype.Component;

/**
 * What a board shows when it shows a pinboard instead of its tiles -- in its owner's
 * name, and nothing beyond what the pinboard names.
 *
 * <p>The one place that says so: the content the wall tablet gets, what it may tick off
 * and which images it may fetch all follow from {@link #of}. Decided apart, the tablet
 * could have ticked off a list it was never shown, or fetched an image of a page that
 * is not on the board.
 */
@Component
class BoardPinboard {

    static final String PAGE = "WIKI_PAGE";
    static final String NODE = "PINBOARD_NODE";
    static final String EDGE = "PINBOARD_EDGE";
    static final String LIST = "TODO_LIST";
    static final String TASK = "TODO";
    static final String CALENDAR_TYPE = "CALENDAR";
    static final String EVENT_TYPE = "EVENT";

    private static final String PINBOARD_KIND = "PINBOARD";
    private static final String LINK_KIND = "LINK";
    private static final String CALENDAR_KIND = "CALENDAR";

    /** A link element's target: {@code hiwiski://todo_list/<uuid>} and the like. */
    private static final Pattern TARGET = Pattern.compile("hiwiski://([a-z_]+)/([0-9a-fA-F-]{36})");

    private final DSLContext db;
    private final VisibleItems visible;
    private final Access access;

    BoardPinboard(DSLContext db, VisibleItems visible, Access access) {
        this.db = db;
        this.visible = visible;
        this.access = access;
    }

    /**
     * What the board shows.
     *
     * @param items containers before their content, as a pull delivers them: the page
     *     before its elements, a list before its tasks, a calendar before its events
     * @param access what the board may do with its lists and tasks: {@code CHECK} where
     *     its owner may tick them off, {@code READ} otherwise -- never more
     */
    record Shown(List<ChangeEnvelope> items, List<BoardItemAccess> access) {

        static final Shown NOTHING = new Shown(List.of(), List.of());

        /** Whether the board shows this item -- what its images may be fetched for. */
        boolean shows(String itemType, UUID itemId) {
            return items.stream()
                    .anyMatch(item -> item.getEntityType().equals(itemType) && item.getEntityId().equals(itemId));
        }

        /** Whether the board may tick this task off. */
        boolean mayCheck(UUID taskId) {
            var task = items.stream()
                    .filter(item -> item.getEntityType().equals(TASK) && item.getEntityId().equals(taskId))
                    .findFirst()
                    .orElse(null);
            if (task == null) {
                return false;
            }
            return access.stream()
                    .filter(entry -> entry.getLevel() == de.danielkononov.hiwiski.api.model.AccessLevel.CHECK)
                    .anyMatch(entry -> (entry.getItemType().equals(TASK) && entry.getItemId().equals(taskId))
                            || (entry.getItemType().equals(LIST) && entry.getItemId().equals(task.getContainerId())));
        }
    }

    /**
     * The pinboard the board names, with what its elements show.
     *
     * <p>A page that is gone, archived, no pinboard (any more) or out of its owner's sight
     * shows nothing: the tablet then says the pinboard is not there, instead of showing
     * the tiles the board was set up not to show.
     */
    Shown of(BoardRecord board) {
        UUID pageId = board.getPinboardId();
        if (pageId == null) {
            return Shown.NOTHING;
        }
        UUID owner = board.getOwnerId();
        var page = visible.visibleTo(
                owner,
                PAGE,
                WIKI_PAGE.ID.eq(pageId).and(WIKI_PAGE.KIND.eq(PINBOARD_KIND)).and(WIKI_PAGE.ARCHIVED_AT.isNull()));
        if (page.isEmpty()) {
            return Shown.NOTHING;
        }
        var nodes = visible.visibleTo(owner, NODE, PINBOARD_NODE.PAGE_ID.eq(pageId));
        var edges = visible.visibleTo(owner, EDGE, PINBOARD_EDGE.PAGE_ID.eq(pageId));

        // What the elements point to: a link element's target, a week's calendars.
        Set<UUID> lists = new LinkedHashSet<>();
        Set<UUID> tasks = new LinkedHashSet<>();
        Set<UUID> pages = new LinkedHashSet<>();
        Set<UUID> calendars = new LinkedHashSet<>();
        Set<UUID> events = new LinkedHashSet<>();
        for (var node : nodes) {
            Map<String, Object> fields = node.getFields() == null ? Map.of() : node.getFields();
            Object kind = fields.get("kind");
            if (LINK_KIND.equals(kind) && fields.get("target") instanceof String target) {
                var matcher = TARGET.matcher(target);
                if (!matcher.matches()) {
                    continue;
                }
                UUID id = uuid(matcher.group(2));
                if (id == null) {
                    continue;
                }
                switch (matcher.group(1).toUpperCase(Locale.ROOT)) {
                    case LIST -> lists.add(id);
                    case TASK -> tasks.add(id);
                    case PAGE -> pages.add(id);
                    case CALENDAR_TYPE -> calendars.add(id);
                    case EVENT_TYPE -> events.add(id);
                    default -> {
                        // A kind of item a board shows nothing of.
                    }
                }
            } else if (CALENDAR_KIND.equals(kind) && fields.get("calendars") instanceof String chosen) {
                for (String part : chosen.trim().split("\\s+")) {
                    UUID id = uuid(part);
                    if (id != null) {
                        calendars.add(id);
                    }
                }
            }
        }

        // A task on its own is shown with its list -- its name and kind -- but without
        // the list's other tasks; an event with its calendar, but without the others.
        Set<UUID> listRows = new LinkedHashSet<>(lists);
        if (!tasks.isEmpty()) {
            listRows.addAll(db.selectDistinct(TODO.LIST_ID).from(TODO).where(TODO.ID.in(tasks)).fetch(TODO.LIST_ID));
        }
        Set<UUID> calendarRows = new LinkedHashSet<>(calendars);
        if (!events.isEmpty()) {
            calendarRows.addAll(db.selectDistinct(EVENT.CALENDAR_ID)
                    .from(EVENT)
                    .where(EVENT.ID.in(events))
                    .fetch(EVENT.CALENDAR_ID));
        }

        List<ChangeEnvelope> items = new ArrayList<>();
        if (!calendarRows.isEmpty()) {
            items.addAll(visible.visibleTo(owner, CALENDAR_TYPE, CALENDAR.ID.in(calendarRows)));
            items.addAll(visible.visibleTo(
                    owner, EVENT_TYPE, EVENT.CALENDAR_ID.in(calendars).or(EVENT.ID.in(events))));
        }
        List<ChangeEnvelope> shownLists = listRows.isEmpty()
                ? List.of()
                : visible.visibleTo(owner, LIST, TODO_LIST.ID.in(listRows));
        items.addAll(shownLists);
        List<ChangeEnvelope> shownTasks = lists.isEmpty() && tasks.isEmpty()
                ? List.of()
                : visible.visibleTo(owner, TASK, TODO.LIST_ID.in(lists).or(TODO.ID.in(tasks)));
        items.addAll(shownTasks);
        // The pinboard's own page first among the pages: its elements follow it.
        items.addAll(page);
        pages.remove(pageId);
        if (!pages.isEmpty()) {
            items.addAll(visible.visibleTo(owner, PAGE, WIKI_PAGE.ID.in(pages)));
        }
        items.addAll(nodes);
        items.addAll(edges);

        List<BoardItemAccess> levels = new ArrayList<>();
        for (var list : shownLists) {
            levels.add(levelOf(owner, LIST, list.getEntityId()));
        }
        for (var task : shownTasks) {
            if (tasks.contains(task.getEntityId())) {
                levels.add(levelOf(owner, TASK, task.getEntityId()));
            }
        }
        return new Shown(items, levels);
    }

    /**
     * Ticking off at most, whatever the owner may do: a board is looked at and ticked
     * off, nothing on it is edited.
     */
    private BoardItemAccess levelOf(UUID owner, String itemType, UUID itemId) {
        boolean checks = access.may(owner, itemType, itemId, AccessLevel.CHECK);
        return new BoardItemAccess(
                itemType,
                itemId,
                checks
                        ? de.danielkononov.hiwiski.api.model.AccessLevel.CHECK
                        : de.danielkononov.hiwiski.api.model.AccessLevel.READ);
    }

    /**
     * The family's members, as its member list shows them -- whom member elements and
     * assignees name. A member's picture is the whole family's to see.
     */
    List<Member> members() {
        return db.select(
                        MEMBER.ID,
                        MEMBER.USERNAME,
                        MEMBER.DISPLAY_NAME,
                        MEMBER.IS_ADMIN,
                        MEMBER.COLOR_TOKEN,
                        MEMBER.AVATAR_IMAGE_ID,
                        MEMBER.DISABLED_AT,
                        MEMBER.CREATED_AT)
                .from(MEMBER)
                .orderBy(MEMBER.DISPLAY_NAME.asc(), MEMBER.ID.asc())
                .fetch(row -> {
                    var member = new Member(
                            row.value1(),
                            row.value2(),
                            row.value3(),
                            Boolean.TRUE.equals(row.value4()),
                            colorToken(row.value5()));
                    member.setAvatarImageId(row.value6());
                    member.setDisabled(row.value7() != null);
                    member.setCreatedAt(row.value8());
                    return member;
                });
    }

    /** A token this server does not know shows as slate, as everywhere else. */
    private static ColorToken colorToken(String value) {
        try {
            return value == null ? ColorToken.SLATE : ColorToken.fromValue(value);
        } catch (IllegalArgumentException unknown) {
            return ColorToken.SLATE;
        }
    }

    private static UUID uuid(String value) {
        try {
            return UUID.fromString(value);
        } catch (IllegalArgumentException e) {
            return null;
        }
    }
}
