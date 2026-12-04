/// An image that is not on the device while the server cannot be reached — offline,
/// or a connection that broke off on the way.
///
/// Not a failure of the image: shown as a quiet placeholder (or the thumbnail the
/// device keeps) rather than as an error, and asked for again once the sync reaches
/// the server.
class ImageUnreachable implements Exception {
  const ImageUnreachable();

  @override
  String toString() => 'ImageUnreachable';
}
