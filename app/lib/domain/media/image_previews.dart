/// What a device keeps of every image its member can see, to show offline (Account →
/// Storage): nothing beyond the images viewed, or a thumbnail in one of the server's
/// three sizes — L is the preview itself. Each device chooses for itself — a phone
/// with little room S, a tablet that shows pictures large L.
enum ImagePreviews {
  off,
  small,
  medium,
  large;

  /// The size's place among the server's thumbnail edges, smallest first; `null` for
  /// [off].
  int? get edgeIndex => switch (this) {
    off => null,
    small => 0,
    medium => 1,
    large => 2,
  };
}
