import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;

import 'scene_app.dart';
import 'scene_shots.dart';

/// The website's screenshots of the scenes: every
/// scene the demo's sample data can show, light and dark, in German and English,
/// written as `<SCENES_OUT>/<lang>/<scene>-<light|dark>.png`.
///
/// Skipped unless `SCENES_OUT` is set — the release workflow sets it:
///
/// ```sh
/// SCENES_OUT=../site/static/scenes flutter test test/scenes
/// ```
void main() {
  final out = Platform.environment['SCENES_OUT'];
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    tzdata.initializeTimeZones();
    if (out != null) await loadSceneFonts();
  });

  for (final language in const ['de', 'en']) {
    // The tiles only when the pictures are written: they read the website's pages,
    // which an ordinary test run does not need.
    for (final shot in [...sceneShots, if (out != null) ..._tiles]) {
      for (final brightness in Brightness.values) {
        testWidgets(
          '${shot.name} · $language · ${brightness.name}',
          (tester) async => (await renderScene(
            tester,
            shot,
            language: language,
            brightness: brightness,
            screen: SceneScreen(Size(shot.width, shot.height), _pixelRatio),
            file: File('$out/$language/${shot.name}-${brightness.name}.png'),
          )).dispose(),
          // Not a test of the app: it writes the website's pictures, and only
          // when asked to.
          // ignore: many_lints/avoid_skipped_tests
          skip: out == null,
        );
      }
    }
  }
}

const _pixelRatio = 2.0;

/// The pictures of the feature overview's cards and of a page's link preview: the
/// scene each page names in its front matter (`scene: pinboard`), all of one size,
/// as on a larger screen, so the cards line up.
///
/// Taken from the pages rather than listed here, so a new feature page cannot go
/// without its card; a scene a page names that does not exist fails the run.
Iterable<SceneShot> get _tiles {
  final names = {
    for (final file in Directory(_siteContent).listSync(recursive: true))
      if (file is File && file.path.endsWith('.md'))
        for (final match in _sceneParam.allMatches(file.readAsStringSync()))
          match.group(1) ?? '',
  };
  return [
    for (final name in names.toList()..sort())
      sceneShots
          .firstWhere((shot) => shot.name == name)
          .resized('$name-tile', width: 1000, height: 625),
  ];
}

/// The website's pages, from `app/`, where the tests run.
const _siteContent = '../site/content';

final _sceneParam = RegExp(r'^scene:\s*(\S+)\s*$', multiLine: true);
