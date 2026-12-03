package de.danielkononov.hiwiski.media;

import java.nio.file.Path;
import java.util.Optional;
import java.util.UUID;

/**
 * The stored images, for a module that serves them under rules of its own.
 *
 * <p>Public because the <strong>dashboard at its own address</strong> shows the images of
 * what it shows to a wall tablet without a sign-in, and {@code dashboard} must not reach
 * into {@code media.internal}. Whether the image may be served is the caller's to decide
 * by its carrier: an image has no share of its own.
 */
public interface Images {

    /** The carrier type of a member's own picture, which the whole family sees. */
    String MEMBER_CARRIER = "MEMBER";

    /**
     * The image stored under {@code id}, as a file to serve.
     *
     * @param preview the preview (longest edge 640) instead of the original; where none
     *     could be made, the original stands in for it
     * @return empty when there is no such image, it is attached to nothing, or its file
     *     is gone
     */
    Optional<Stored> find(UUID id, boolean preview);

    /**
     * @param carrierType the type of the item the image is attached to, as in the
     *     contract, or {@link #MEMBER_CARRIER}
     */
    record Stored(String carrierType, UUID carrierId, Path file, String contentType) {}
}
