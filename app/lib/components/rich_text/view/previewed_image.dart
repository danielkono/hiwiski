import 'package:material_ui/material_ui.dart';

import '../../../core/theme/hiwiski_metrics.dart';
import 'image_gallery.dart';
import 'open_large_button.dart';
import 'rich_image.dart';

/// One image of the media store filling its box — a recipe's — loaded as a text's
/// images are: the server's preview first, there quickly even for a large photo,
/// and the image itself over it once it has come. A recipe waited for the whole
/// photo and showed nothing until then.
///
/// [placeholder] stands there until the preview shows, and where there is nothing of
/// the image to show. With [openable], the button in the corner — or a tap — opens
/// the image in the large view of a text's images, out of which it grows; without,
/// the preview alone, for a card that opens something else.
class PreviewedImage extends StatefulWidget {
  const PreviewedImage({
    super.key,
    required this.imageId,
    required this.placeholder,
    this.openable = true,
  });

  final String imageId;
  final Widget placeholder;
  final bool openable;

  @override
  State<PreviewedImage> createState() => _PreviewedImageState();
}

class _PreviewedImageState extends State<PreviewedImage> {
  /// The same image may stand in two places of a page, and a hero's tag must be
  /// unique.
  final _heroScope = Object();

  /// Width over height, once the preview is decoded: the large view lays the image
  /// out at its shape from its first frame.
  double? _aspect;

  /// The width the image is decoded at; the large view's flight shows that version.
  int _decodeWidth = 0;

  Object _heroTag(String imageId) => (_heroScope, imageId);

  @override
  void didUpdateWidget(PreviewedImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageId != widget.imageId) _aspect = null;
  }

  void _decoded(double aspect) {
    if (!mounted || _aspect == aspect) return;
    setState(() => _aspect = aspect);
  }

  Future<void> _showLarge() => showImageGallery(
    context,
    imageIds: [widget.imageId],
    initial: 0,
    heroTag: _heroTag,
    aspects: {widget.imageId: ?_aspect},
    previewWidth: _decodeWidth,
    onShown: (_) {},
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      // As a text's cards: decoded at the size it shows, not at the photo's, and a
      // third wider — filling a box of another shape, a picture needs it.
      _decodeWidth =
          (constraints.maxWidth *
                  MediaQuery.devicePixelRatioOf(context) *
                  4 /
                  3)
              .round();
      final picture = Stack(
        fit: .expand,
        children: [
          RichImage(
            imageId: widget.imageId,
            fit: .cover,
            decodeWidth: _decodeWidth,
            onAspect: _decoded,
            preview: true,
            // The placeholder below stands for loading and failing.
            placeholder: false,
          ),
          if (widget.openable)
            RichImage(
              imageId: widget.imageId,
              fit: .cover,
              decodeWidth: _decodeWidth,
              placeholder: false,
            ),
        ],
      );
      return Stack(
        fit: .expand,
        children: [
          if (_aspect == null) widget.placeholder,
          if (widget.openable) ...[
            GestureDetector(
              onTap: _showLarge,
              child: Hero(tag: _heroTag(widget.imageId), child: picture),
            ),
            Positioned(
              top: HiwiskiMetrics.space8,
              right: HiwiskiMetrics.space8,
              child: OpenLargeButton(onPressed: _showLarge),
            ),
          ] else
            picture,
        ],
      );
    },
  );
}
