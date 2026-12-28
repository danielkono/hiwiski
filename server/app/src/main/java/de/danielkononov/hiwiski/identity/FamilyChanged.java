package de.danielkononov.hiwiski.identity;

/**
 * The family's members or groups changed: someone joined, was renamed, got another
 * colour or picture, was disabled or enabled, or a group was made, renamed, given other
 * members or deleted.
 *
 * <p>Members and groups are no sync items: the apps fetch them over REST, and without
 * a word from the server kept the family of the moment they started — a member who
 * joined, or moved to "Parents", showed up elsewhere only after a restart. This tells
 * the event stream to let every app know.
 */
public record FamilyChanged() {}
