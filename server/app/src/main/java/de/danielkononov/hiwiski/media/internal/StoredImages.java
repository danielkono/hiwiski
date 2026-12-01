package de.danielkononov.hiwiski.media.internal;

import static de.danielkononov.hiwiski.db.generated.Tables.MEDIA;

import de.danielkononov.hiwiski.media.Images;
import java.util.Optional;
import java.util.UUID;
import org.jooq.DSLContext;
import org.springframework.stereotype.Component;

/** The stored images as files, for the dashboard's address ({@link Images}). */
@Component
class StoredImages implements Images {

    private final DSLContext db;
    private final MediaStore store;

    StoredImages(DSLContext db, MediaStore store) {
        this.db = db;
        this.store = store;
    }

    @Override
    public Optional<Stored> find(UUID id, boolean preview) {
        var row = db.selectFrom(MEDIA).where(MEDIA.ID.eq(id)).fetchOne();
        if (row == null || row.getSha256() == null || row.getItemId() == null) {
            return Optional.empty();
        }
        // Where no preview could be made (a format Java cannot read), the original is
        // the preview — as on the app's own path, a missing image would be worse than a
        // large one.
        var made = preview ? store.preview(row.getSha256()) : null;
        var file = made != null ? made : store.original(row.getSha256());
        if (!java.nio.file.Files.isRegularFile(file)) {
            return Optional.empty();
        }
        String type = made != null ? MediaStore.PREVIEW_TYPE : row.getContentType();
        return Optional.of(new Stored(row.getItemType(), row.getItemId(), file, type));
    }
}
