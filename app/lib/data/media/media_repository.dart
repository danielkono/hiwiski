import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../core/api/hiwiski_api.dart';
import '../../core/api/hiwiski_failure.dart';
import '../../core/api/image_client.dart';
import '../../core/storage/image_disk_cache.dart';
import '../../core/storage/local_image_store.dart';
import '../../core/sync/outbox.dart';
import '../query.dart';

export '../../core/api/image_client.dart' show ImageOwnerTypes;

/// Images for recipes, wiki pages and avatars — not a file module.
///
/// Images are **not mirrored**: what is viewed gets fetched, and then it stays.
/// The ID never changes when the image changes — a new image is a new ID —, so the
/// cache never has to ask whether it is still current.
///
/// **An image in a text is kept on the device first** ([LocalImageStore]) under the
/// id the text points to — like the text, it does not wait for the server: offline,
/// for an item not on the server yet, and when the editor is saved before an upload
/// would have finished. [carryOver] uploads it under that same id after the sync,
/// once its carrier is on the server. **Without a server** every image goes this way
/// and waits until the device connects.
class MediaRepository {
  MediaRepository(
    this._api, {
    required this._localImages,
    required this._outbox,
    required this._serverless,
    this._board,
  });

  static const _previewSuffix = '-preview';

  final HiwiskiApi _api;
  final LocalImageStore _localImages;
  final Outbox _outbox;
  final bool _serverless;

  /// The token of the board whose images these are — the wall tablet's, which has no
  /// session and fetches them under the board's address instead.
  final String? _board;

  /// Images the server would not take now, though they are no less the family's:
  /// kept on the device, and not uploaded again until the app starts anew.
  final _heldBack = <String>{};

  late final _images = Query<(String, bool), Uint8List>(
    (key) => image(key.$1, preview: key.$2),
    retryAfter: imageRetryAfter,
  );

  /// An image while it is shown — in memory only then: kept, every image ever loaded
  /// stayed, full-size recipe pictures included, until the OS killed the app; the disk
  /// cache has it anyway.
  Stream<Uint8List> watchImage(String id, {required bool preview}) =>
      _images.watch((id, preview));

  /// Asks again for the images shown that failed and have given up their tries — after
  /// a sync, or the wall tablet's next load: a picture uploaded only once another
  /// device's tries were over stayed failed for as long as its page was open, on a
  /// board for days. A few times per image, each a moment apart from the others.
  void refreshFailed() =>
      _images.refreshFailed(rounds: _imageRounds, spread: _imageSpread);

  /// An image — from the device first, otherwise from the server.
  Future<Uint8List> image(String id, {required bool preview}) async {
    // Added without a server and not uploaded yet: the only copy there is. There is
    // no preview of it — the original serves as one.
    if (await _localImages.read(id) case final bytes?) return bytes;
    final key = preview ? '$id$_previewSuffix' : id;
    // The cache is a speed-up, not a requirement: if it fails, the image simply comes
    // from the server.
    try {
      final cached = await ImageDiskCache.read(key);
      if (cached != null) return cached;
    } catch (error) {
      debugPrint('hiwiski: image cache not read: $error');
    }
    final board = _board;
    final bytes = await HiwiskiApi.run(
      () => board == null
          ? _api.images.fetch(id, preview: preview)
          : _api.images.fetchFromBoard(board, id, preview: preview),
    );
    try {
      await ImageDiskCache.write(key, bytes);
    } catch (error) {
      debugPrint('hiwiski: image cache not written: $error');
    }
    return bytes;
  }

  /// Uploads an image with its carrier and returns its id — the item points to it
  /// through a field that travels like any other. Without a server it is kept on the
  /// device instead.
  Future<String> upload({
    required String ownerType,
    required String ownerItemId,
    required Uint8List bytes,
    required String filename,
  }) => _serverless
      ? _localImages.put(
          ownerType: ownerType,
          ownerItemId: ownerItemId,
          bytes: bytes,
          filename: filename,
        )
      : HiwiskiApi.run(
          () => _api.images.upload(
            ownerType: ownerType,
            ownerItemId: ownerItemId,
            bytes: bytes,
            filename: filename,
          ),
        );

  /// Keeps an image on the device and returns the id its item can point to at once —
  /// an image added to a text in the editor, and an import's, which creates its pages
  /// and their images in one go. [carryOver] uploads it under that id once the item
  /// has arrived; an upload now would be refused for an item still waiting in the
  /// outbox, and fail offline.
  ///
  /// A field that holds an image (a recipe's picture) may name one kept here too:
  /// the server takes an id no image has yet, and refuses only one that belongs to
  /// something else.
  Future<String> keep({
    required String ownerType,
    required String ownerItemId,
    required Uint8List bytes,
    required String filename,
  }) => _localImages.put(
    ownerType: ownerType,
    ownerItemId: ownerItemId,
    bytes: bytes,
    filename: filename,
  );

  /// What this device keeps: the database and the image cache, in bytes. The
  /// database's size is `null` where it cannot be measured (the browser).
  Future<({int? data, int images})> storage() async => (
    data: await ImageDiskCache.databaseSize(),
    images: await ImageDiskCache.size(),
  );

  /// Throws the cached images away — they come back from the server when viewed.
  Future<void> clearCache() => ImageDiskCache.clear();

  /// Uploads what was kept on the device ([keep]), each image under the id its
  /// carrier already points to — once the carrier itself is on the server: nothing of
  /// it waits in the outbox any more. Returns the images uploaded now.
  ///
  /// An image whose carrier the server does not know (deleted meanwhile, refused)
  /// is given up; one past the member's quota or under an id already taken stays on
  /// the device; one that fails otherwise stays for the next try.
  ///
  /// One run at a time: a call while one runs gets that run. Run twice side by side —
  /// after a sync and before signing out — every image would go up twice: the server
  /// takes it as one, but the phone's connection carries it twice.
  Future<List<({String id, String ownerType})>> carryOver() =>
      _carrying ??= _carryOver().whenComplete(() => _carrying = null);

  Future<List<({String id, String ownerType})>>? _carrying;

  Future<List<({String id, String ownerType})>> _carryOver() async {
    if (_serverless) return const [];
    final uploaded = <({String id, String ownerType})>[];
    for (final image in await _localImages.all()) {
      if (_heldBack.contains(image.id)) continue;
      if (image.ownerType != ImageOwnerTypes.member &&
          await _outbox.lastPendingFor(image.ownerItemId) != null) {
        continue;
      }
      try {
        await HiwiskiApi.run(
          () => _api.images.upload(
            ownerType: image.ownerType,
            ownerItemId: image.ownerItemId,
            bytes: image.bytes,
            filename: image.filename,
            id: image.id,
          ),
        );
      } on HiwiskiFailure catch (failure) {
        if (failure.isNetwork || failure.isTransient) rethrow;
        // Past the member's quota, or the id taken — by someone who read it in the
        // carrier before this device uploaded: the only copy stays, shown here, and
        // is tried again on the next start, not with every sync.
        if (failure.code == FailureCodes.mediaQuotaExceeded ||
            failure.code == FailureCodes.mediaIdTaken) {
          debugPrint('hiwiski: image ${image.id} waits for room: $failure');
          _heldBack.add(image.id);
          continue;
        }
        debugPrint('hiwiski: image ${image.id} not carried over: $failure');
        await _localImages.remove(image.id);
        continue;
      }
      try {
        await ImageDiskCache.write(image.id, image.bytes);
      } catch (error) {
        debugPrint('hiwiski: image cache not written: $error');
      }
      await _localImages.remove(image.id);
      uploaded.add((id: image.id, ownerType: image.ownerType));
    }
    return uploaded;
  }
}

/// How long to wait before an image that could not be fetched is asked for again —
/// `null`: it failed for good.
///
/// Not there yet is the usual case: a picture is put on a map or a page at once and
/// uploaded only once its carrier has reached the server — a large one some seconds
/// later. Another device showing the carrier meanwhile asked too early, and nothing
/// told it when the upload was done: it showed the failure until it was reloaded. So
/// such an image, or one the network or the server failed to bring, is asked for
/// again, ever less often, for some minutes — showing its failure meanwhile, and
/// itself in its place once it comes.
///
/// Each wait is up to a quarter longer, by chance ([spread], from 0 to 1; left out,
/// drawn): the pictures of a pinboard fail together when the connection does, and
/// would otherwise be asked for together again with every try.
Duration? imageRetryAfter(Object error, int tries, {double? spread}) {
  final failure = HiwiskiFailure.from(error);
  final worth =
      // No answer at all, the server unreachable among it: a connection that broke
      // off on the way — a phone that changed networks, or came back from the
      // background with its connections gone — is no network error to Dio but an
      // unknown one, and such a picture was never asked for again.
      failure.status == null ||
      failure.isTransient ||
      failure.code == FailureCodes.mediaImageNotFound;
  if (!worth || tries > _imageRetries) return null;
  final seconds = math.min(
    _imageRetryLongest,
    1 << math.min(tries - 1, _doublings),
  );
  final share = 1 + _imageRetrySpread * (spread ?? _random.nextDouble());
  return Duration(
    milliseconds: (seconds * Duration.millisecondsPerSecond * share).round(),
  );
}

/// Tries after the first, and the longest wait between two, in seconds: a minute
/// and a half in all before the tries reach the longest wait, about five minutes
/// with them.
const _imageRetries = 12;
const _imageRetryLongest = 30;
const _doublings = 5;

/// How much longer a wait may be by chance, as a share of it.
const _imageRetrySpread = 0.25;

/// How often an image that gave up is tried again after a sync while it is shown
/// ([MediaRepository.refreshFailed]) — each time with its tries anew.
const _imageRounds = 3;

/// The longest an image waits before it is asked for again after a sync, in
/// milliseconds: the failed ones of a page go one by one within it.
const _imageRefreshSpread = 2000;

Duration _imageSpread() =>
    .new(milliseconds: _random.nextInt(_imageRefreshSpread));

final _random = math.Random();
