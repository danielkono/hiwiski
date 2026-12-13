package de.danielkononov.hiwiski.dashboard;

import static de.danielkononov.hiwiski.db.generated.Tables.TODO;
import static org.assertj.core.api.Assertions.assertThat;

import de.danielkononov.hiwiski.support.Family;
import de.danielkononov.hiwiski.support.IntegrationTest;
import de.danielkononov.hiwiski.support.SyncClient;
import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import javax.imageio.ImageIO;
import org.jooq.DSLContext;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.core.io.ByteArrayResource;
import org.springframework.http.MediaType;
import org.springframework.http.client.MultipartBodyBuilder;
import org.springframework.test.web.servlet.client.RestTestClient;

/**
 * A board that shows a pinboard instead of its tiles: on the wall tablet it is moved
 * around and ticked off on, in its owner's name and nothing beyond what the pinboard
 * names.
 */
@IntegrationTest
class DashboardPinboardIT {

    private static final String PAGE = "WIKI_PAGE";
    private static final String NODE = "PINBOARD_NODE";
    private static final String EDGE = "PINBOARD_EDGE";
    private static final String LIST = "TODO_LIST";
    private static final String TASK = "TODO";

    @Autowired RestTestClient rest;
    @Autowired DSLContext db;

    private Family.Session anna;
    private SyncClient phone;

    private final UUID pinboard = UUID.randomUUID();
    private final UUID groceries = UUID.randomUUID();
    private final UUID milk = UUID.randomUUID();
    private final UUID bread = UUID.randomUUID();
    private final UUID chores = UUID.randomUUID();
    private final UUID vacuum = UUID.randomUUID();
    private final UUID dishes = UUID.randomUUID();
    private final UUID secret = UUID.randomUUID();
    private final UUID present = UUID.randomUUID();
    private final UUID family = UUID.randomUUID();
    private final UUID dentist = UUID.randomUUID();
    private final UUID note = UUID.randomUUID();
    private final UUID groceriesLink = UUID.randomUUID();

    /**
     * Anna's pinboard: her shopping list, one task of her chores, a week of the family
     * calendar and a note connected to the list. Her secret list is on no element.
     */
    @BeforeEach
    void aPinboard() {
        anna = Family.setUp(rest);
        phone = new SyncClient(rest, anna);

        phone.push(SyncClient.mutation(PAGE, pinboard, null, Map.of("title", "Küche", "kind", "PINBOARD")));
        list(groceries, "Einkauf", "SHOPPING");
        task(milk, groceries, "Milch");
        task(bread, groceries, "Brot");
        list(chores, "Haushalt", "STANDARD");
        task(vacuum, chores, "Staubsaugen");
        task(dishes, chores, "Abwasch");
        list(secret, "Geheim", "STANDARD");
        task(present, secret, "Geschenk");
        phone.push(SyncClient.mutation(
                "CALENDAR", family, null, Map.of("name", "Familie", "colorToken", "BLUE", "kind", "LOCAL")));
        phone.push(SyncClient.withContainer(
                SyncClient.mutation("EVENT", dentist, null, Map.of(
                        "title", "Zahnarzt", "timeForm", "TIMED", "startsAt", "2026-10-12T08:00:00Z")),
                "CALENDAR",
                family));

        node(groceriesLink, Map.of("kind", "LINK", "target", "hiwiski://todo_list/" + groceries));
        node(UUID.randomUUID(), Map.of("kind", "LINK", "target", "hiwiski://todo/" + vacuum));
        node(UUID.randomUUID(), Map.of("kind", "CALENDAR", "calendars", family.toString()));
        node(note, Map.of("kind", "NOTE", "text", "- [ ] Blumen gießen"));
        phone.push(SyncClient.withContainer(
                SyncClient.mutation(EDGE, UUID.randomUUID(), null, Map.of(
                        "fromId", note.toString(), "toId", groceriesLink.toString())),
                PAGE,
                pinboard));
    }

    private void list(UUID id, String name, String kind) {
        phone.push(SyncClient.mutation(LIST, id, null, Map.of("name", name, "kind", kind)));
    }

    private void task(UUID id, UUID list, String title) {
        phone.push(SyncClient.withContainer(
                SyncClient.mutation(TASK, id, null, Map.of("title", title, "status", "OPEN")), LIST, list));
    }

    private void node(UUID id, Map<String, Object> fields) {
        var all = new java.util.HashMap<String, Object>(fields);
        all.putAll(Map.of("x", 0, "y", 0, "width", 200, "height", 120));
        phone.push(SyncClient.withContainer(SyncClient.mutation(NODE, id, null, all), PAGE, pinboard));
    }

    /** A dashboard of [who]'s that shows [page]; its token. */
    private String dashboard(SyncClient device, UUID page) {
        String token = "tablet-" + UUID.randomUUID();
        var results = device.push(SyncClient.mutation("BOARD", UUID.randomUUID(), null, Map.of(
                "kind", "DASHBOARD",
                "layout", "GRID",
                "columns", 4,
                "token", token,
                "pinboardId", page.toString())));
        assertThat(results.getFirst().get("status")).isEqualTo("applied");
        return token;
    }

    @SuppressWarnings("unchecked")
    private Map<String, Object> content(String token) {
        return rest.get()
                .uri("/api/v1/boards/" + token + "/content")
                .exchange()
                .expectStatus()
                .isOk()
                .expectBody(Map.class)
                .returnResult()
                .getResponseBody();
    }

    @SuppressWarnings("unchecked")
    private static List<String> ids(Map<String, Object> content) {
        return ((List<Map<String, Object>>) content.get("items"))
                .stream()
                .map(item -> (String) item.get("entityId"))
                .toList();
    }

    @SuppressWarnings("unchecked")
    private static Map<String, String> levels(Map<String, Object> content) {
        var levels = new java.util.HashMap<String, String>();
        for (var entry : (List<Map<String, Object>>) content.get("access")) {
            levels.put((String) entry.get("itemId"), (String) entry.get("level"));
        }
        return levels;
    }

    @SuppressWarnings("unchecked")
    private List<Map<String, Object>> push(String token, Map<String, Object> mutation) {
        var response = rest.post()
                .uri("/api/v1/boards/" + token + "/push")
                .contentType(MediaType.APPLICATION_JSON)
                .body(Map.of("mutations", List.of(mutation)))
                .exchange()
                .expectStatus()
                .isOk()
                .expectBody(Map.class)
                .returnResult()
                .getResponseBody();
        return (List<Map<String, Object>>) response.get("results");
    }

    private long versionOf(UUID task) {
        return db.select(TODO.VERSION).from(TODO).where(TODO.ID.eq(task)).fetchOne(TODO.VERSION);
    }

    private String statusOf(UUID task) {
        return db.select(TODO.STATUS).from(TODO).where(TODO.ID.eq(task)).fetchOne(TODO.STATUS);
    }

    /**
     * The tablet gets the pinboard and what its elements show -- a list with its tasks,
     * a task with its list but not the list's other tasks, a week with its calendar --
     * and nothing the pinboard does not name.
     */
    @Test
    @SuppressWarnings("unchecked")
    void theBoardShowsItsPinboardAndWhatItsElementsShow() {
        String token = dashboard(phone, pinboard);

        var board = rest.get()
                .uri("/api/v1/boards/" + token)
                .exchange()
                .expectStatus()
                .isOk()
                .expectBody(Map.class)
                .returnResult()
                .getResponseBody();
        assertThat(board.get("pinboardId")).isEqualTo(pinboard.toString());

        var content = content(token);
        var ids = ids(content);
        assertThat(ids).contains(
                pinboard.toString(),
                note.toString(),
                groceries.toString(),
                milk.toString(),
                bread.toString(),
                chores.toString(),
                vacuum.toString(),
                family.toString(),
                dentist.toString());
        assertThat(ids).doesNotContain(dishes.toString(), secret.toString(), present.toString());
        // Containers before their content: the page before its elements, a list before
        // its tasks.
        assertThat(ids.indexOf(pinboard.toString())).isLessThan(ids.indexOf(note.toString()));
        assertThat(ids.indexOf(groceries.toString())).isLessThan(ids.indexOf(milk.toString()));
        assertThat(ids.indexOf(family.toString())).isLessThan(ids.indexOf(dentist.toString()));

        // Her own list and task: ticked off, never more.
        var levels = levels(content);
        assertThat(levels).containsEntry(groceries.toString(), "CHECK");
        assertThat(levels).containsEntry(vacuum.toString(), "CHECK");
        assertThat(levels.values()).doesNotContain("WRITE");

        var members = (List<Map<String, Object>>) content.get("members");
        assertThat(members).extracting(member -> member.get("id")).contains(anna.memberId().toString());
    }

    /**
     * Ticking off goes through, in the owner's name -- and nothing else does: no other
     * field, no task the pinboard does not show, no deleting.
     */
    /**
     * The part of the pinboard chosen in the board's settings goes to the tablet with the
     * board; one without a size, or with something besides its four numbers, is refused
     * where it comes in.
     */
    @Test
    @SuppressWarnings("unchecked")
    void theBoardOpensOnThePartChosenForIt() {
        UUID boardId = UUID.randomUUID();
        String token = "tablet-" + UUID.randomUUID();
        phone.push(SyncClient.mutation("BOARD", boardId, null, Map.of(
                "kind", "DASHBOARD",
                "layout", "GRID",
                "columns", 4,
                "token", token,
                "pinboardId", pinboard.toString(),
                "pinboardArea", Map.of("x", -40, "y", 20, "width", 800, "height", 450))));

        var board = rest.get()
                .uri("/api/v1/boards/" + token)
                .exchange()
                .expectStatus()
                .isOk()
                .expectBody(Map.class)
                .returnResult()
                .getResponseBody();
        assertThat((Map<String, Object>) board.get("pinboardArea"))
                .containsExactlyInAnyOrderEntriesOf(Map.of("x", -40, "y", 20, "width", 800, "height", 450));

        for (Object wrong : List.of(
                Map.of("x", 0, "y", 0, "width", 0, "height", 450),
                Map.of("x", 0, "y", 0, "width", 800),
                Map.of("x", 0, "y", 0, "width", 800, "height", 450, "zoom", 2),
                Map.of("x", 0.5, "y", 0, "width", 800, "height", 450),
                "0,0,800,450")) {
            var refused = phone.push(SyncClient.mutation("BOARD", boardId, 1L, Map.of("pinboardArea", wrong)));
            assertThat(refused.getFirst().get("code")).as(wrong.toString()).isEqualTo("dashboard.area_invalid");
        }

        // Back to the whole pinboard.
        var whole = new java.util.HashMap<String, Object>();
        whole.put("pinboardArea", null);
        assertThat(phone.push(SyncClient.mutation("BOARD", boardId, 1L, whole)).getFirst().get("status"))
                .isEqualTo("applied");
        var after = rest.get()
                .uri("/api/v1/boards/" + token)
                .exchange()
                .expectBody(Map.class)
                .returnResult()
                .getResponseBody();
        assertThat(after.get("pinboardArea")).isNull();
    }

    @Test
    void theBoardTicksOffWhatThePinboardShowsAndNothingElse() {
        String token = dashboard(phone, pinboard);

        var ticked = push(token, SyncClient.mutation(TASK, milk, versionOf(milk), Map.of("status", "DONE")));
        assertThat(ticked.getFirst().get("status")).isEqualTo("applied");
        assertThat(statusOf(milk)).isEqualTo("DONE");

        var single = push(token, SyncClient.mutation(TASK, vacuum, versionOf(vacuum), Map.of("status", "DONE")));
        assertThat(single.getFirst().get("status")).isEqualTo("applied");

        // A task of the list beside the single one: not on the pinboard.
        var beside = push(token, SyncClient.mutation(TASK, dishes, versionOf(dishes), Map.of("status", "DONE")));
        assertThat(beside.getFirst().get("code")).isEqualTo("access.denied");
        assertThat(statusOf(dishes)).isEqualTo("OPEN");

        var hidden = push(token, SyncClient.mutation(TASK, present, versionOf(present), Map.of("status", "DONE")));
        assertThat(hidden.getFirst().get("code")).isEqualTo("access.denied");

        var renamed = push(token, SyncClient.mutation(TASK, bread, versionOf(bread), Map.of("title", "Brötchen")));
        assertThat(renamed.getFirst().get("code")).isEqualTo("access.denied");

        var added = push(token, SyncClient.withContainer(
                SyncClient.mutation(TASK, UUID.randomUUID(), null, Map.of("title", "Eier", "status", "OPEN")),
                LIST,
                groceries));
        assertThat(added.getFirst().get("code")).isEqualTo("access.denied");

        var deleted = push(token, SyncClient.deletion(TASK, bread, versionOf(bread)));
        assertThat(deleted.getFirst().get("code")).isEqualTo("access.denied");
        assertThat(statusOf(bread)).isEqualTo("OPEN");

        // A note's checkbox is the note's text: edited, not ticked off.
        var noteTicked = push(token, SyncClient.withContainer(
                SyncClient.mutation(NODE, note, null, Map.of("text", "- [x] Blumen gießen")), PAGE, pinboard));
        assertThat(noteTicked.getFirst().get("code")).isEqualTo("access.denied");
    }

    /**
     * A card moves on the wall tablet again and again: each move builds on the version
     * the board's content gave it, as the tablet's does.
     */
    @Test
    @SuppressWarnings("unchecked")
    void aCardMovesAgainAndAgain() {
        UUID board = UUID.randomUUID();
        UUID card = UUID.randomUUID();
        String open = UUID.randomUUID().toString();
        String doing = UUID.randomUUID().toString();
        String done = UUID.randomUUID().toString();
        phone.push(SyncClient.mutation(LIST, board, null, Map.of(
                "name", "Umzug",
                "kind", "KANBAN",
                "columns", List.of(
                        Map.of("id", open, "name", "Offen", "colorToken", "BLUE", "done", false),
                        Map.of("id", doing, "name", "Dabei", "colorToken", "TEAL", "done", false),
                        Map.of("id", done, "name", "Fertig", "colorToken", "GREEN", "done", true)))));
        phone.push(SyncClient.withContainer(
                SyncClient.mutation(TASK, card, null, Map.of("title", "Kisten", "status", "OPEN", "columnId", open)),
                LIST,
                board));
        node(UUID.randomUUID(), Map.of("kind", "LINK", "target", "hiwiski://todo_list/" + board));
        String token = dashboard(phone, pinboard);

        for (var move : List.of(
                Map.<String, Object>of("columnId", done, "status", "DONE"),
                Map.<String, Object>of("columnId", doing, "status", "OPEN"),
                Map.<String, Object>of("columnId", done, "status", "DONE"))) {
            // The version as the tablet has it: from the board's content.
            long version = ((List<Map<String, Object>>) content(token).get("items")).stream()
                    .filter(item -> card.toString().equals(item.get("entityId")))
                    .map(item -> ((Number) item.get("version")).longValue())
                    .findFirst()
                    .orElseThrow();
            var result = push(token, SyncClient.mutation(TASK, card, version, move));
            assertThat(result.getFirst().get("status")).describedAs("move to %s", move).isEqualTo("applied");
            assertThat(db.select(TODO.COLUMN_ID).from(TODO).where(TODO.ID.eq(card)).fetchOne(TODO.COLUMN_ID))
                    .hasToString((String) move.get("columnId"));
        }
    }

    /**
     * The wall tablet's own member sees what is shared with them and ticks off where the
     * share lets them -- a list they may only read stays read on the board too.
     */
    @Test
    void theBoardDoesNoMoreThanItsOwnerMay() {
        var wall = invite("Flur", "flur");
        var tablet = new SyncClient(rest, wall);
        share(PAGE, pinboard, wall, "READ");
        share(LIST, groceries, wall, "CHECK");
        share(LIST, chores, wall, "READ");
        String token = dashboard(tablet, pinboard);

        var content = content(token);
        var levels = levels(content);
        assertThat(levels).containsEntry(groceries.toString(), "CHECK");
        assertThat(levels).containsEntry(vacuum.toString(), "READ");

        var ticked = push(token, SyncClient.mutation(TASK, milk, versionOf(milk), Map.of("status", "DONE")));
        assertThat(ticked.getFirst().get("status")).isEqualTo("applied");
        var read = push(token, SyncClient.mutation(TASK, vacuum, versionOf(vacuum), Map.of("status", "DONE")));
        assertThat(read.getFirst().get("status")).isEqualTo("rejected");
        assertThat(statusOf(vacuum)).isEqualTo("OPEN");
    }

    /** A pinboard out of the owner's sight shows nothing -- and ticks nothing off. */
    @Test
    void aPinboardOutOfSightShowsNothing() {
        var wall = invite("Flur", "flur");
        var tablet = new SyncClient(rest, wall);
        share(LIST, groceries, wall, "CHECK");
        String token = dashboard(tablet, pinboard);

        var content = content(token);
        assertThat(ids(content)).isEmpty();
        var ticked = push(token, SyncClient.mutation(TASK, milk, versionOf(milk), Map.of("status", "DONE")));
        assertThat(ticked.getFirst().get("code")).isEqualTo("access.denied");
    }

    /**
     * The tablet fetches the pinboard's pictures and members' pictures under its address,
     * and no other image its owner keeps.
     */
    @Test
    @SuppressWarnings("unchecked")
    void theBoardOpensThePicturesOfWhatItShowsOnly() throws IOException {
        String token = dashboard(phone, pinboard);
        UUID elsewhere = UUID.randomUUID();
        phone.push(SyncClient.mutation(PAGE, elsewhere, null, Map.of("title", "Tagebuch")));

        String onBoard = (String) upload(PAGE, pinboard).get("id");
        String offBoard = (String) upload(PAGE, elsewhere).get("id");
        String face = (String) upload("MEMBER", anna.memberId()).get("id");

        image(token, onBoard, "").expectStatus().isOk();
        image(token, onBoard, "/preview").expectStatus().isOk();
        image(token, face, "").expectStatus().isOk();
        image(token, offBoard, "").expectStatus().isNotFound();
        image("does-not-exist", onBoard, "").expectStatus().isNotFound();
    }

    /**
     * A board of tiles opens the pictures of what its tiles show as well: a recipe
     * tile's picture showed on no wall tablet, which has no session to fetch it with.
     */
    @Test
    void aBoardOfTilesOpensThePicturesOfItsTiles() throws IOException {
        String token = "tablet-" + UUID.randomUUID();
        UUID boardId = UUID.randomUUID();
        phone.push(SyncClient.mutation("BOARD", boardId, null, Map.of(
                "kind", "DASHBOARD", "layout", "GRID", "columns", 4, "token", token)));
        phone.push(SyncClient.withContainer(
                SyncClient.mutation("WIDGET", UUID.randomUUID(), null, Map.of(
                        "kind", "RECIPE",
                        "config", Map.of(),
                        "gridX", 0,
                        "gridY", 0,
                        "gridW", 2,
                        "gridH", 2)),
                "BOARD",
                boardId));
        UUID soup = UUID.randomUUID();
        phone.push(SyncClient.mutation(PAGE, soup, null, Map.of("title", "Kürbissuppe", "kind", "RECIPE")));

        String onTile = (String) upload(PAGE, soup).get("id");
        String onPinboard = (String) upload(PAGE, pinboard).get("id");

        image(token, onTile, "/preview").expectStatus().isOk();
        image(token, onPinboard, "").expectStatus().isNotFound();
    }

    private RestTestClient.ResponseSpec image(String token, String id, String suffix) {
        return rest.get().uri("/api/v1/boards/" + token + "/images/" + id + suffix).exchange();
    }

    @SuppressWarnings("unchecked")
    private Map<String, Object> upload(String ownerType, UUID ownerItemId) throws IOException {
        var out = new ByteArrayOutputStream();
        ImageIO.write(new BufferedImage(20, 20, BufferedImage.TYPE_INT_RGB), "png", out);
        var body = new MultipartBodyBuilder();
        body.part("ownerType", ownerType);
        body.part("ownerItemId", ownerItemId.toString());
        body.part("file", new ByteArrayResource(out.toByteArray()) {
                    @Override
                    public String getFilename() {
                        return "image.png";
                    }
                })
                .contentType(MediaType.IMAGE_PNG);
        return rest.post()
                .uri("/api/v1/images")
                .headers(anna.auth())
                .contentType(MediaType.MULTIPART_FORM_DATA)
                .body(body.build())
                .exchange()
                .expectStatus()
                .isCreated()
                .expectBody(Map.class)
                .returnResult()
                .getResponseBody();
    }

    private void share(String itemType, UUID itemId, Family.Session with, String level) {
        rest.put()
                .uri("/api/v1/items/" + itemType + "/" + itemId + "/shares")
                .headers(anna.auth())
                .contentType(MediaType.APPLICATION_JSON)
                .body(Map.of("shares", List.of(Map.of(
                        "subjectType", "MEMBER", "subjectId", with.memberId().toString(), "level", level))))
                .exchange()
                .expectStatus()
                .is2xxSuccessful();
    }

    private Family.Session invite(String displayName, String username) {
        var invitation = rest.post()
                .uri("/api/v1/invitations")
                .headers(anna.auth())
                .contentType(MediaType.APPLICATION_JSON)
                .body(Map.of("validity", "HOURS_24"))
                .exchange()
                .expectBody(Map.class)
                .returnResult()
                .getResponseBody();
        return Family.toSession(rest.post()
                .uri("/api/v1/invitations/" + invitation.get("code") + "/redeem")
                .contentType(MediaType.APPLICATION_JSON)
                .body(Map.of(
                        "displayName", displayName,
                        "username", username,
                        "password", "ein-langes-passwort-fuer-den-flur",
                        "device", Map.of("deviceName", "Flurtablet", "platform", "ANDROID")))
                .exchange()
                .expectBody(Map.class)
                .returnResult()
                .getResponseBody());
    }
}
