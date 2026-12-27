import 'dart:async';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/app/repositories.dart';
import 'package:hiwiski/components/rich_text/view/image_stack.dart';
import 'package:hiwiski/components/rich_text/view/rich_text_keys.dart';
import 'package:hiwiski/core/api/hiwiski_api.dart';
import 'package:hiwiski/core/common/wire.dart';
import 'package:hiwiski/core/db/hiwiski_database.dart';
import 'package:hiwiski/core/l10n/generated/app_localizations.dart';
import 'package:hiwiski/core/storage/local_image_store.dart';
import 'package:hiwiski/core/sync/outbox.dart';
import 'package:hiwiski/core/theme/hiwiski_theme.dart';
import 'package:hiwiski/data/media/media_repository.dart';
import 'package:hiwiski/domain/wiki/page_images.dart';
import 'package:hiwiski/domain/wiki/wiki_page.dart';
import 'package:hiwiski/features/wiki/page/view/recipe/recipe_image.dart';
import 'package:hiwiski/features/wiki/page/view/text/text_blocks.dart';

import 'support/fakes.dart';

/// **Images uploaded into a recipe's preparation show**, and **the recipe's own picture
/// loads and opens as a text's images do.** The recipe rendered its text as plain
/// Markdown, which left the image lines out; it now reads them as a page does. Its
/// picture waited for the whole photo, with nothing to open it large.
void main() {
  final pixel = Uint8List.fromList([
    0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, //
    0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01, //
    0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00, //
    0x0D, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00, //
    0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49, //
    0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
  ]);

  testWidgets('an image line in the text shows as an image', (tester) async {
    final media = _Media(pixel);
    final page = WikiPage(
      id: 'r1',
      ownerId: 'anna',
      version: 1,
      position: 0,
      kind: PageKinds.recipe,
      title: 'Pancakes',
      content: 'Mix it.\n\n${imageMarkdown('img-1')}\n\nBake it.',
      tags: '',
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [mediaRepositoryProvider.overrideWithValue(media)],
        child: MaterialApp(
          theme: HiwiskiTheme.light(),
          localizationsDelegates: L.localizationsDelegates,
          supportedLocales: L.supportedLocales,
          locale: const Locale('en'),
          home: Scaffold(
            body: SingleChildScrollView(
              child: TextBlocks(
                page: page,
                writable: false,
                styleSheet: MarkdownStyleSheet(),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ImageStack), findsOneWidget);
    expect(media.asked, contains('img-1'));
    expect(find.textContaining('Bake it.'), findsOneWidget);

    // Unmounted within the test: the database's streams finish closing with a timer
    // of their own.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(Duration.zero);
  });

  group('the recipe\'s picture', () {
    Future<_Media> pumpPicture(
      WidgetTester tester, {
      bool preview = false,
    }) async {
      // The photo itself never comes: what shows is the server's preview.
      final media = _Media(pixel, photosCome: false);
      const page = WikiPage(
        id: 'r1',
        ownerId: 'anna',
        version: 1,
        position: 0,
        kind: PageKinds.recipe,
        title: 'Pancakes',
        content: '',
        tags: '',
        properties: '{"${WireFields.imageId}":"img-1"}',
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [mediaRepositoryProvider.overrideWithValue(media)],
          child: MaterialApp(
            theme: HiwiskiTheme.light(),
            localizationsDelegates: L.localizationsDelegates,
            supportedLocales: L.supportedLocales,
            locale: const Locale('en'),
            home: Scaffold(
              body: RecipeImage(page: page, height: 200, preview: preview),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return media;
    }

    // The page asked for the photo alone, and a large one took long to come.
    testWidgets('asks for the preview, and the photo to lie over it', (
      tester,
    ) async {
      final media = await pumpPicture(tester);

      expect(media.previews, contains('img-1'));
      expect(media.originals, contains('img-1'));
    });

    testWidgets('opens large with the button of a text\'s images', (
      tester,
    ) async {
      await pumpPicture(tester);

      await tester.tap(find.byTooltip('Show large'));
      await tester.pumpAndSettle();
      expect(find.byKey(RichTextKeys.imageGallery), findsOneWidget);
    });

    testWidgets('in a card, only the preview and no button', (tester) async {
      final media = await pumpPicture(tester, preview: true);

      expect(media.previews, contains('img-1'));
      expect(media.originals, isEmpty);
      expect(find.byTooltip('Show large'), findsNothing);
    });
  });
}

class _Media extends MediaRepository {
  _Media(this._bytes, {this.photosCome = true})
    : super(
        HiwiskiApi(tokens: NoTokens(), baseUrl: 'http://hiwiski.test'),
        localImages: LocalImageStore(_unused),
        outbox: Outbox(_unused),
        serverless: false,
      );

  /// Never opened: the fake answers every image itself.
  static final _unused = HiwiskiDatabase(NativeDatabase.memory());

  final Uint8List _bytes;

  /// Whether a photo itself comes, not only its preview.
  final bool photosCome;

  /// The images asked for, in order.
  final asked = <String>[];

  /// The images whose preview was asked for.
  final previews = <String>[];

  /// The images whose photo itself was asked for.
  final originals = <String>[];

  @override
  Stream<Uint8List> watchImage(String id, {required bool preview}) {
    asked.add(id);
    (preview ? previews : originals).add(id);
    // On its way and never there.
    if (!preview && !photosCome) return StreamController<Uint8List>().stream;
    return .value(_bytes);
  }
}
