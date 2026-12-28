package de.danielkononov.hiwiski.platform.internal;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.asyncDispatch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.request;

import jakarta.servlet.AsyncEvent;
import org.junit.jupiter.api.Test;
import org.springframework.http.MediaType;
import org.springframework.mock.web.MockAsyncContext;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.servlet.mvc.method.annotation.SseEmitter;

/**
 * An event stream that runs out its time ends quietly.
 *
 * <p>Every stream ends after its timeout, and the app opens the next. The timeout reached
 * the advice for unexpected errors, which tried to write an error body into an event
 * stream, failed at that too and answered 500 — an error in the log for every stream.
 */
class StreamTimeoutTest {

    @RestController
    static class Streams {
        @GetMapping(value = "/stream", produces = MediaType.TEXT_EVENT_STREAM_VALUE)
        SseEmitter stream() {
            return new SseEmitter(60_000L);
        }
    }

    @Test
    void aStreamThatRunsOutEndsWithoutAnError() throws Exception {
        MockMvc mvc = MockMvcBuilders.standaloneSetup(new Streams())
                .setControllerAdvice(new ErrorAdvice())
                .build();
        var started = mvc.perform(get("/stream").accept(MediaType.TEXT_EVENT_STREAM))
                .andExpect(request().asyncStarted())
                .andReturn();

        var context = (MockAsyncContext) started.getRequest().getAsyncContext();
        for (var listener : context.getListeners()) {
            listener.onTimeout(new AsyncEvent(context));
        }
        var ended = mvc.perform(asyncDispatch(started)).andReturn();

        assertThat(ended.getResponse().getStatus()).isEqualTo(200);
        assertThat(ended.getResponse().getContentAsString()).doesNotContain("server.error");
    }
}
