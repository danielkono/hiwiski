import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../components/rich_text/view/image_gallery.dart';
import '../../../../core/common/wire.dart';
import '../../../../core/routing/item_navigation.dart';
import '../../../../domain/wiki/pinboard.dart';
import '../../view/pinboard/pinboard_element.dart';
import '../pinboard_view_model.dart';

/// What a tap on an element does where the map is read: a link element leads to its
/// target, a picture opens large; the others have nothing to open.
///
/// One place for the pinboard's own screen and for a pinboard on the start page, so
/// that the map is read the same way in both. [leave] closes a screen outside the
/// app's frame before a target is shown — the pinboard's full screen.
Future<void> openPinboardElement(
  BuildContext context,
  WidgetRef ref,
  PinboardState state,
  PinboardNode node, {
  VoidCallback? leave,
}) async {
  switch (node.kind) {
    case PinboardKinds.image:
      final id = node.imageId;
      if (id == null) return;
      await showImageGallery(
        context,
        imageIds: [id],
        initial: 0,
        heroTag: (_) => PinboardElementView.pictureTagOf(node.id),
        aspects: {id: node.width / node.height},
        previewWidth: (node.width * MediaQuery.devicePixelRatioOf(context))
            .round(),
        onShown: (_) {},
      );
    case PinboardKinds.link:
      final item = switch (node.target) {
        final target? => state.targetOf(target),
        null => null,
      };
      if (item != null) {
        await openLinkTarget(context, ref, item, leave: leave);
      }
  }
}
