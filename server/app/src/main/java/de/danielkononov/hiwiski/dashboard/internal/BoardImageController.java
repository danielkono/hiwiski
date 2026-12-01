package de.danielkononov.hiwiski.dashboard.internal;

import de.danielkononov.hiwiski.api.BoardImagesApi;
import de.danielkononov.hiwiski.media.Images;
import de.danielkononov.hiwiski.platform.HiwiskiException;
import java.time.Duration;
import java.util.UUID;
import org.springframework.core.io.FileSystemResource;
import org.springframework.core.io.Resource;
import org.springframework.http.CacheControl;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.RestController;

/**
 * The images of what a board shows, for a wall tablet without a session.
 *
 * <p>An image has no share of its own: whoever sees its carrier sees it. Here the carrier
 * must also be on the board -- among what its content delivers in the owner's name --,
 * so an address opens the pictures of its pinboard and nothing else the owner keeps. A
 * member's picture is the whole family's, as in the member list.
 */
@RestController
class BoardImageController implements BoardImagesApi {

    /** As on the app's own path: an image never changes, a new one has a new id. */
    private static final CacheControl IMMUTABLE =
            CacheControl.maxAge(Duration.ofDays(365)).cachePrivate().immutable();

    private static final String NOT_FOUND = "media.image_not_found";

    private final BoardByAddress boards;
    private final BoardPinboard pinboard;
    private final BoardTiles tiles;
    private final Images images;

    BoardImageController(BoardByAddress boards, BoardPinboard pinboard, BoardTiles tiles, Images images) {
        this.boards = boards;
        this.pinboard = pinboard;
        this.tiles = tiles;
        this.images = images;
    }

    @Override
    public ResponseEntity<Resource> getBoardImage(String token, UUID id) {
        return serve(token, id, false);
    }

    @Override
    public ResponseEntity<Resource> getBoardImagePreview(String token, UUID id) {
        return serve(token, id, true);
    }

    private ResponseEntity<Resource> serve(String token, UUID id, boolean preview) {
        var board = boards.find(token);
        var image = images.find(id, preview)
                .filter(stored -> Images.MEMBER_CARRIER.equals(stored.carrierType())
                        || shows(board, stored.carrierType(), stored.carrierId()))
                // Not on the board answers like an image that does not exist.
                .orElseThrow(() -> HiwiskiException.notFound(NOT_FOUND, "id", id));
        return ResponseEntity.ok()
                .cacheControl(IMMUTABLE)
                .contentType(MediaType.parseMediaType(image.contentType()))
                .body(new FileSystemResource(image.file()));
    }

    /** Whether the board shows the carrier: on its pinboard, or on one of its tiles. */
    private boolean shows(
            de.danielkononov.hiwiski.db.generated.tables.records.BoardRecord board, String itemType, UUID itemId) {
        if (board.getPinboardId() != null) {
            return pinboard.of(board).shows(itemType, itemId);
        }
        return tiles.of(board).stream()
                .anyMatch(item -> item.getEntityType().equals(itemType) && item.getEntityId().equals(itemId));
    }
}
