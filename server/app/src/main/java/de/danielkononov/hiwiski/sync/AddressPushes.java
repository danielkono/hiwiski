package de.danielkononov.hiwiski.sync;

import de.danielkononov.hiwiski.api.model.Mutation;
import de.danielkononov.hiwiski.api.model.MutationResult;
import java.util.List;
import java.util.UUID;

/**
 * Mutations pushed in a member's name by a reader that holds an address instead of a
 * device: the dashboard on the wall tablet, which ticks off what its pinboard shows.
 *
 * <p>The same path as a device's push, so that there is no second truth about how a
 * change comes about: visibility, the member's level, conflicts field by field, the
 * archive, idempotency. What the address may push at all is decided by its module
 * before; what is left is applied exactly as the member's own push would apply it.
 *
 * <p>Public because {@code dashboard} must not reach into {@code sync.internal}.
 */
public interface AddressPushes {

    /**
     * @param memberId in whose name the mutations are applied; no device is named, so
     *     their log entries and stored answers carry none
     * @return one result per mutation, in their order
     */
    List<MutationResult> push(UUID memberId, List<Mutation> mutations);
}
