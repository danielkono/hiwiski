package de.danielkononov.hiwiski.sync;

import static org.assertj.core.api.Assertions.assertThat;

import de.danielkononov.hiwiski.support.Family;
import de.danielkononov.hiwiski.support.IntegrationTest;
import de.danielkononov.hiwiski.support.SyncClient;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.BlockingQueue;
import java.util.concurrent.LinkedBlockingQueue;
import java.util.concurrent.TimeUnit;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.test.web.servlet.client.RestTestClient;

@IntegrationTest
class EventStreamIT {

    @Autowired RestTestClient rest;

    @Value("${local.server.port}")
    int port;

    /** An open stream, read line by line as it comes. */
    private record Stream(HttpClient http, BlockingQueue<String> lines) {

        /** The next line that starts with [prefix], or a failure after [timeout]. */
        String await(String prefix, Duration timeout) throws InterruptedException {
            long until = System.nanoTime() + timeout.toNanos();
            while (true) {
                String line = lines.poll(until - System.nanoTime(), TimeUnit.NANOSECONDS);
                if (line == null) {
                    throw new AssertionError("no " + prefix + " within " + timeout);
                }
                if (line.startsWith(prefix)) {
                    return line;
                }
            }
        }

        /** Fails if a line that starts with [prefix] comes within [window]. */
        void none(String prefix, Duration window) throws InterruptedException {
            long until = System.nanoTime() + window.toNanos();
            while (true) {
                String line = lines.poll(until - System.nanoTime(), TimeUnit.NANOSECONDS);
                if (line == null) {
                    return;
                }
                if (line.startsWith(prefix)) {
                    throw new AssertionError("unexpected " + line + " within " + window);
                }
            }
        }
    }

    private Stream open(Family.Session device) {
        var ticket = rest.post()
                .uri("/api/v1/events/ticket")
                .headers(device.auth())
                .exchange()
                .expectStatus()
                .isCreated()
                .expectBody(Map.class)
                .returnResult()
                .getResponseBody()
                .get("ticket");
        var http = HttpClient.newHttpClient();
        var lines = new LinkedBlockingQueue<String>();
        http.sendAsync(
                        HttpRequest.newBuilder(
                                        URI.create("http://localhost:" + port + "/api/v1/events?ticket=" + ticket))
                                .header("Accept", "text/event-stream")
                                .build(),
                        HttpResponse.BodyHandlers.ofLines())
                .thenAccept(response -> response.body().forEach(lines::add));
        return new Stream(http, lines);
    }

    /**
     * Waits for the stream's first event -- the server sends the current position
     * first -- instead of a fixed pause: on a slow runner the device was revoked before
     * the stream was registered, and the revocation never came.
     */
    @Test
    void aSignedOutDeviceHearsItOnItsStream() throws Exception {
        var phone = Family.setUp(rest);
        var laptop = Family.login(rest, "anna", "geheim-genug", "Laptop");
        var stream = open(laptop);
        try {
            stream.await("event:seq", Duration.ofSeconds(10));

            rest.delete()
                    .uri("/api/v1/devices/" + laptop.deviceId())
                    .headers(phone.auth())
                    .exchange()
                    .expectStatus()
                    .isNoContent();

            stream.await("event:revoked", Duration.ofSeconds(10));
        } finally {
            stream.http().shutdownNow();
        }
    }

    /**
     * Members and groups come over REST: a new group -- or a member who joined, was
     * renamed or moved to another group -- tells every app to fetch them again. Before,
     * an app kept the family of the moment it started.
     */
    @Test
    void everyStreamHearsTheFamilyChange() throws Exception {
        var phone = Family.setUp(rest);
        var stream = open(phone);
        try {
            stream.await("event:seq", Duration.ofSeconds(10));

            rest.post()
                    .uri("/api/v1/groups")
                    .headers(phone.auth())
                    .contentType(org.springframework.http.MediaType.APPLICATION_JSON)
                    .body(Map.of("name", "Parents"))
                    .exchange()
                    .expectStatus()
                    .isCreated();

            stream.await("event:family", Duration.ofSeconds(10));
            assertThat(stream.await("data:", Duration.ofSeconds(10))).isEqualTo("data:changed");
        } finally {
            stream.http().shutdownNow();
        }
    }

    /**
     * A refused mutation uses up a sequence number and writes nothing: no device is sent
     * to pull for it. One app that kept sending a refused change woke every device of
     * the family four times a second. What is written is announced as before.
     */
    @Test
    void onlyWhatIsWrittenIsAnnounced() throws Exception {
        var phone = Family.setUp(rest);
        var sync = new SyncClient(rest, phone);
        var stream = open(phone);
        try {
            stream.await("event:seq", Duration.ofSeconds(10));

            var refused = sync.push(SyncClient.mutation("NO_SUCH_TYPE", UUID.randomUUID(), null, Map.of()));
            assertThat(refused).allMatch(result -> "rejected".equals(result.get("status")));
            stream.none("event:seq", Duration.ofSeconds(2));

            var applied = sync.push(SyncClient.mutation(
                    "TODO_LIST", UUID.randomUUID(), null, Map.of("name", "Groceries", "kind", "SHOPPING")));
            assertThat(applied).allMatch(result -> "applied".equals(result.get("status")));
            stream.await("event:seq", Duration.ofSeconds(10));
        } finally {
            stream.http().shutdownNow();
        }
    }

    @org.springframework.beans.factory.annotation.Autowired
    de.danielkononov.hiwiski.platform.RestoreInProgress restore;

    /**
     * A restore begins: every app hears it at once and stops taking changes -- not at
     * its next start. One that connects while it runs hears it right away.
     */
    @Test
    void everyStreamHearsARestore() throws Exception {
        var phone = Family.setUp(rest);
        var stream = open(phone);
        Stream late = null;
        try {
            stream.await("event:seq", Duration.ofSeconds(10));
            restore.begin();
            stream.await("event:restoring", Duration.ofSeconds(10));
            org.assertj.core.api.Assertions.assertThat(stream.await("data:", Duration.ofSeconds(10)))
                    .isEqualTo("data:true");

            late = open(phone);
            late.await("event:restoring", Duration.ofSeconds(10));

            restore.end();
            stream.await("event:restoring", Duration.ofSeconds(10));
            org.assertj.core.api.Assertions.assertThat(stream.await("data:", Duration.ofSeconds(10)))
                    .isEqualTo("data:false");
        } finally {
            restore.end();
            stream.http().shutdownNow();
            if (late != null) {
                late.http().shutdownNow();
            }
        }
    }

    /**
     * The phone's stream still carries what happens after the laptop is signed out --
     * not merely "still open after a second", which a stream closed later would pass.
     */
    @Test
    void anotherDeviceOfTheSameMemberKeepsItsStream() throws Exception {
        var phone = Family.setUp(rest);
        var laptop = Family.login(rest, "anna", "geheim-genug", "Laptop");
        var stream = open(phone);
        try {
            stream.await("event:seq", Duration.ofSeconds(10));
            rest.delete()
                    .uri("/api/v1/devices/" + laptop.deviceId())
                    .headers(phone.auth())
                    .exchange()
                    .expectStatus()
                    .isNoContent();

            new de.danielkononov.hiwiski.support.SyncClient(rest, phone)
                    .push(de.danielkononov.hiwiski.support.SyncClient.mutation(
                            "TODO_LIST", java.util.UUID.randomUUID(), null, Map.of("name", "After")));

            stream.await("event:seq", Duration.ofSeconds(10));
        } finally {
            // Hang up, or the server waits for this stream when it shuts down.
            stream.http().shutdownNow();
        }
    }

    /** A ticket fetched before the device was signed out opens nothing afterwards. */
    @Test
    void aTicketDoesNotOutliveItsDevice() throws Exception {
        var phone = Family.setUp(rest);
        var laptop = Family.login(rest, "anna", "geheim-genug", "Laptop");
        var ticket = rest.post()
                .uri("/api/v1/events/ticket")
                .headers(laptop.auth())
                .exchange()
                .expectBody(Map.class)
                .returnResult()
                .getResponseBody()
                .get("ticket");

        rest.delete()
                .uri("/api/v1/devices/" + laptop.deviceId())
                .headers(phone.auth())
                .exchange()
                .expectStatus()
                .isNoContent();

        // As soon as the headers are there: an opened stream would not end on its own.
        var http = HttpClient.newHttpClient();
        try {
            var response = http.send(
                    HttpRequest.newBuilder(URI.create("http://localhost:" + port + "/api/v1/events?ticket=" + ticket))
                            .header("Accept", "text/event-stream")
                            .timeout(Duration.ofSeconds(10))
                            .build(),
                    HttpResponse.BodyHandlers.ofInputStream());
            response.body().close();
            assertThat(response.statusCode()).isEqualTo(403);
        } finally {
            http.shutdownNow();
        }
    }
}
