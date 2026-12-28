import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';

import '../../core/api/hiwiski_api.dart';
import '../../core/api/hiwiski_failure.dart';
import '../../core/api/image_client.dart';
import '../../core/storage/image_disk_cache.dart';
import '../../core/storage/local_image_store.dart';
import '../../core/storage/local_settings.dart';
import '../../core/sync/outbox.dart';
import '../../domain/media/image_previews.dart';
import '../../domain/media/image_unreachable.dart';
import '../query.dart';
import '../../core/common/app_log.dart';

export '../../core/api/image_client.dart' show ImageOwnerTypes;
export '../../domain/media/image_unreachable.dart';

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
///
/// **Offline an image the device does not have is not asked for**: it is
/// [ImageUnreachable] at once, without a request and without the tries a failed
/// request gets, and asked for again once a sync reaches the server. In its place the
/// device shows what it has: the preview for the original, or the thumbnail it keeps
/// of every image ([prefetchThumbnails]) — also online, while the image is on its way,
/// instead of a spinner.
class MediaRepository {
  MediaRepository(
    this._api, {
    required this._localImages,
    required this._outbox,
    required this._serverless,
    this._board,
    this._settings,
    bool Function()? online,
    List<int>? Function()? thumbnailEdges,
    String? Function()? member,
    ImagePreviews Function()? previews,
  }) : _online = online ?? _yes,
       _thumbnailEdges = thumbnailEdges ?? _none,
       _member = member ?? _none,
       _previews = previews ?? _small;

  static bool _yes() => true;
  static Null _none() => null;
  static ImagePreviews _small() => .small;

  static const _previewSuffix = '-preview';
  static const _thumbnailSuffix = '-thumb';

  final HiwiskiApi _api;
  final LocalImageStore _localImages;
  final Outbox _outbox;
  final bool _serverless;

  /// The token of the board whose images these are — the wall tablet's, which has no
  /// session and fetches them under the board's address instead.
  final String? _board;

  /// Where the thumbnails stand ([prefetchThumbnails]); without it, none are kept.
  final LocalSettings? _settings;

  /// Whether the last sync reached the server — not asked per image: offline every
  /// image would wait for its own connection timeout.
  final bool Function() _online;

  /// The edges the server makes thumbnails in, smallest first, from its handshake;
  /// `null` where it makes none.
  final List<int>? Function() _thumbnailEdges;

  /// Who is signed in: another member sees other images.
  final String? Function() _member;

  /// What the device keeps of every image (Account → Storage): off, S, M or L.
  final ImagePreviews Function() _previews;

  /// Whether the thumbnails this device keeps are the previews themselves: the server's
  /// largest edge is its preview's, and L chose it.
  bool _thumbnailIsPreview() {
    final edge = _edge();
    return edge != null && edge == _thumbnailEdges()?.last;
  }

  /// The edge of the thumbnails this device keeps: the size chosen, among those the
  /// server makes. `null` when switched off or where the server makes none.
  int? _edge() {
    final edges = _thumbnailEdges();
    final index = _previews().edgeIndex;
    if (edges == null || edges.isEmpty || index == null) return null;
    return edges[math.min(index, edges.length - 1)];
  }

  /// Images the server would not take now, though they are no less the family's:
  /// kept on the device, and not uploaded again until the app starts anew.
  final _heldBack = <String>{};

  /// The images, by id and size, the server last answered as not found, with when
  /// and what. Noted in the app log once each, and asked for again where there is a
  /// reason to think they are there now: a picture the member could not see, or not
  /// yet, once the server lists it or the member's shares change
  /// ([refreshMissing]); one whose file the server has lost ([isFileGone]) after a
  /// restore ([forgetGone]). Asked anew with every sync and every return to the app
  /// instead, a server that had lost its pictures was sent hundreds of requests for
  /// them within minutes.
  ///
  /// In memory only: the next start of the app asks for each once more.
  final _missing = <(String, bool), _Missing>{};

  /// How long an image the server did not have is left alone at most: nothing tells
  /// the app when an administrator puts a lost file back.
  static const missingFor = Duration(hours: 1);

  late final _images = Query<(String, bool), Uint8List>(
    (key) => image(key.$1, preview: key.$2),
    // Offline nothing is tried again until a sync reaches the server
    // ([refreshFailed]); a connection that broke off while online is, as before.
    retryAfter: (error, tries) => error is ImageUnreachable && !_online()
        ? null
        : imageRetryAfter(error, tries),
  );

  /// An image while it is shown — in memory only then: kept, every image ever loaded
  /// stayed, full-size recipe pictures included, until the OS killed the app; the disk
  /// cache has it anyway.
  ///
  /// Not on the device, what it has of the image comes first ([_standIn]), and the
  /// image itself takes its place once it arrives; while it cannot arrive
  /// ([ImageUnreachable]) the stand-in stays.
  Stream<Uint8List> watchImage(String id, {required bool preview}) {
    late final StreamController<Uint8List> controller;
    StreamSubscription<Uint8List>? images;
    bool arrived = false;
    bool standingIn = false;
    controller = StreamController<Uint8List>(
      onListen: () {
        final standIn = _standIn(id, preview: preview);
        images = _images
            .watch((id, preview))
            .listen(
              (bytes) {
                arrived = true;
                controller.add(bytes);
              },
              onError: (Object error, StackTrace stack) async {
                if (!arrived && error is ImageUnreachable) {
                  // Offline the error comes before the stand-in is read: waited
                  // for, the stand-in shows instead of a placeholder that flashes.
                  final bytes = await standIn;
                  if (controller.isClosed || arrived) return;
                  if (bytes != null) {
                    if (!standingIn) {
                      standingIn = true;
                      controller.add(bytes);
                    }
                    return;
                  }
                }
                if (!controller.isClosed) controller.addError(error, stack);
              },
            );
        unawaited(
          standIn.then((bytes) {
            if (bytes == null || arrived || standingIn || controller.isClosed) {
              return;
            }
            standingIn = true;
            controller.add(bytes);
          }),
        );
      },
      onCancel: () => images?.cancel(),
    );
    return controller.stream;
  }

  /// What the device has of an image it does not have in the size asked for: the
  /// preview for the original, else the thumbnail. `null` when the image itself is
  /// there — then it comes at once and a stand-in would only flash.
  Future<Uint8List?> _standIn(String id, {required bool preview}) async {
    if (!ImageDiskCache.available) return null;
    try {
      if (await _localImages.read(id) != null) return null;
      if (await ImageDiskCache.contains(preview ? '$id$_previewSuffix' : id)) {
        return null;
      }
      if (!preview) {
        if (await ImageDiskCache.read('$id$_previewSuffix') case final bytes?) {
          return bytes;
        }
      }
      final edge = _edge();
      return edge == null
          ? null
          : await ImageDiskCache.read(_thumbnailKey(id, edge));
    } catch (error) {
      AppLog.warning('image stand-in not read', error);
      return null;
    }
  }

  /// The edge is part of the key: another size chosen is another thumbnail, and the
  /// old ones are not taken for it.
  static String _thumbnailKey(String id, int edge) =>
      '$id$_thumbnailSuffix$edge';

  /// Whether [key] is a thumbnail's, and — given [except] — one of another edge.
  static bool _isThumbnail(String key, {int? except}) {
    final at = key.lastIndexOf(_thumbnailSuffix);
    if (at < 0) return false;
    final edge = int.tryParse(key.substring(at + _thumbnailSuffix.length));
    return edge != null && edge != except;
  }

  /// Asks again for the images shown that failed and have given up their tries — after
  /// a sync, or the wall tablet's next load: a picture uploaded only once another
  /// device's tries were over stayed failed for as long as its page was open, on a
  /// board for days. A few times per image, each a moment apart from the others.
  ///
  /// A picture whose file the server has lost is left out — asking would only
  /// repeat the answer. An hour after an image the server did not have was last
  /// asked for, either kind is asked for once more ([missingFor]), however often it
  /// was before.
  void refreshFailed() {
    final now = clock.now();
    final due = [
      for (final MapEntry(:key, :value) in _missing.entries)
        if (now.difference(value.asked) >= missingFor) key,
    ];
    // Asked for once per hour, not with every sync after it: a try that got no
    // answer either would otherwise be repeated with each one.
    for (final size in due) {
      _missing[size]!.asked = now;
    }
    // First: the sync's own asking leaves these alone ([Query.refreshSoon]).
    _images
      ..refreshSoon(due, spread: _imageSpread)
      ..refreshFailed(
        rounds: _imageRounds,
        spread: _imageSpread,
        skip: _stillLost,
      );
  }

  /// Whether the server said, within the hour, that it has lost the file of this
  /// image: asked for again, it answers the same.
  bool _stillLost((String, bool) size) {
    final missing = _missing[size];
    return missing != null &&
        missing.fileGone &&
        clock.now().difference(missing.answered) < missingFor;
  }

  /// Asks again for the images the server did not have for this member, not the
  /// ones whose file it has lost: [ids] is what it now lists as there — a picture
  /// another device has uploaded since —, left out it is every one, as when the
  /// member's shares have changed and a picture may have become visible.
  void refreshMissing([Iterable<String>? ids]) {
    final listed = ids?.toSet();
    _images.refreshSoon(spread: _imageSpread, [
      for (final MapEntry(key: size, value: missing) in _missing.entries)
        if (!missing.fileGone && (listed?.contains(size.$1) ?? true)) size,
    ]);
  }

  /// The server was restored from a backup: the files it had lost may be back, and
  /// every one of them is asked for again — and noted again if it is still lost.
  void forgetGone() {
    final gone = [
      for (final MapEntry(key: size, value: missing) in _missing.entries)
        if (missing.fileGone) size,
    ];
    gone.forEach(_missing.remove);
    _images.refreshSoon(gone, spread: _imageSpread);
  }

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
      // L is the preview itself: kept as a thumbnail, it is not fetched a second
      // time, nor kept twice.
      if (preview && _thumbnailIsPreview()) {
        if (_edge() case final edge?) {
          if (await ImageDiskCache.read(_thumbnailKey(id, edge))
              case final bytes?) {
            return bytes;
          }
        }
      }
    } catch (error) {
      AppLog.warning('image cache not read', error);
    }
    // Offline it could not come: said at once, instead of after a connection
    // timeout per image with a spinner meanwhile.
    if (!_online()) throw const ImageUnreachable();
    final size = (id, preview);
    // A page opened again, or the app back from the background, asked anew for every
    // picture whose file the server had lost.
    if (_stillLost(size)) throw _missing[size]!.failure;
    final board = _board;
    final Uint8List bytes;
    try {
      bytes = await HiwiskiApi.run(
        () => board == null
            ? _api.images.fetch(id, preview: preview)
            : _api.images.fetchFromBoard(board, id, preview: preview),
      );
    } on HiwiskiFailure catch (failure, stack) {
      // No answer at all: the same as offline to whoever looks at it.
      if (failure.status == null) {
        Error.throwWithStackTrace(const ImageUnreachable(), stack);
      }
      if (failure.code == FailureCodes.mediaImageNotFound) {
        _missed(size, failure);
      }
      rethrow;
    }
    _missing.remove(size);
    try {
      await ImageDiskCache.write(key, bytes);
    } catch (error) {
      AppLog.warning('image cache not written', error);
    }
    return bytes;
  }

  /// Notes an image the server did not have: in the app log once for each reason —
  /// as a warning, the device shows its placeholder in its place.
  void _missed((String, bool) size, HiwiskiFailure failure) {
    final missing = _Missing(failure, clock.now());
    final known = _missing[size];
    _missing[size] = missing;
    if (known != null && known.fileGone == missing.fileGone) return;
    AppLog.warning(_imageMissing, null, null, {
      _idField: size.$1,
      _previewField: size.$2,
      _reasonField: missing.fileGone ? _fileGoneReason : _notThereReason,
    });
  }

  static const _imageMissing = 'image missing on the server';
  static const _idField = 'id';
  static const _previewField = 'preview';
  static const _reasonField = 'reason';
  static const _fileGoneReason = 'file_gone';
  static const _notThereReason = 'not_there';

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

  /// Throws the cached images away — they come back from the server when viewed, and
  /// the thumbnails with the next whole list.
  Future<void> clearCache() async {
    await ImageDiskCache.clear();
    await _settings?.setImageList(null);
  }

  /// Whether this device keeps images at all — not the browser.
  bool get keepsImages => ImageDiskCache.available;

  /// Whether this device can keep thumbnails at all: it has a cache, it has a server,
  /// and the server makes them. Where it cannot, there is nothing to choose.
  bool get keepsThumbnails =>
      _settings != null &&
      ImageDiskCache.available &&
      !_serverless &&
      _board == null &&
      (_thumbnailEdges()?.isNotEmpty ?? false);

  /// Switched off: the thumbnails go, and the next size chosen starts with the whole
  /// list.
  Future<void> dropThumbnails() async {
    try {
      await ImageDiskCache.removeWhere(_isThumbnail);
      await _settings?.setImageList(null);
    } catch (error) {
      AppLog.warning('thumbnails not removed', error);
    }
  }

  /// Keeps the thumbnail of every image the member can see, so that offline a picture
  /// never viewed here still shows something. After each sync and in the background
  /// sync, until [until]: what is left goes on with the next run.
  ///
  /// The list since the last one is asked for, and the whole list once a day: an image
  /// whose carrier was shared only later is older than the last list. A run that did
  /// not get through keeps the last one's place, so nothing is skipped.
  ///
  /// Another size chosen starts over with the whole list, and the thumbnails of the
  /// size before go: kept, a device that went from L to S would hold both.
  ///
  /// Nothing where there is no cache (the browser), no server, or no thumbnails on it
  /// (a server older than them), for the wall tablet, and when the member switched it
  /// off. One run at a time: a call while one runs gets that run. Never throws: a
  /// thumbnail is a convenience.
  Future<void> prefetchThumbnails({DateTime? until}) =>
      _prefetching ??= _prefetchThumbnails(until)
          .whenComplete(() => _prefetching = null);

  Future<void>? _prefetching;

  Future<void> _prefetchThumbnails(DateTime? until) async {
    final settings = _settings;
    final edge = _edge();
    final member = _member();
    if (settings == null ||
        edge == null ||
        member == null ||
        _serverless ||
        _board != null ||
        !ImageDiskCache.available ||
        !_online()) {
      return;
    }
    try {
      final last = _ImageList.decode(settings.imageList);
      if (last != null && last.edge != edge) {
        await ImageDiskCache.removeWhere(
          (key) => _isThumbnail(key, except: edge),
        );
      }
      final now = clock.now();
      final whole =
          last == null ||
          last.member != member ||
          last.edge != edge ||
          now.difference(last.wholeAt) > _wholeListEvery;
      final since = whole ? null : last.asOf;
      final list = await HiwiskiApi.run(() => _api.images.list(since: since));
      // A picture listed now that was not there a moment ago has been uploaded
      // meanwhile, by another device after its own sync.
      refreshMissing(list.ids);
      final queue = [...list.ids];
      bool complete = true;
      Future<void> fetchSome() async {
        while (queue.isNotEmpty) {
          if (until != null && clock.now().isAfter(until)) {
            complete = false;
            return;
          }
          final id = queue.removeAt(0);
          if (!await _fetchThumbnail(id, edge)) {
            // The server out of reach: the rest waits for the next run.
            complete = false;
            queue.clear();
          }
        }
      }

      await [for (var i = 0; i < _thumbnailsAtOnce; i++) fetchSome()].wait;
      if (!complete) return;
      await settings.setImageList(
        _ImageList(
          member: member,
          edge: edge,
          asOf: list.asOf,
          wholeAt: whole ? now : last.wholeAt,
        ).encode(),
      );
    } catch (error) {
      AppLog.warning('thumbnails not kept', error);
    }
  }

  /// Fetches the thumbnail of [id] unless the device has the image already. `false`
  /// only when the server could not be reached; an image without a thumbnail, or one
  /// gone meanwhile, is passed over until the next whole list.
  Future<bool> _fetchThumbnail(String id, int edge) async {
    final key = _thumbnailKey(id, edge);
    if (await ImageDiskCache.contains(key) ||
        await ImageDiskCache.contains('$id$_previewSuffix')) {
      return true;
    }
    try {
      final bytes = await HiwiskiApi.run(
        () => _api.images.fetchThumbnail(id, edge: edge),
      );
      await ImageDiskCache.write(key, bytes);
      return true;
    } on HiwiskiFailure catch (failure) {
      return failure.status != null && !failure.isTransient;
    }
  }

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
          AppLog.warning('image waits for room', failure, null, {
            'image': image.id,
          });
          _heldBack.add(image.id);
          continue;
        }
        AppLog.warning('image not carried over', failure, null, {
          'image': image.id,
        });
        await _localImages.remove(image.id);
        continue;
      }
      try {
        await ImageDiskCache.write(image.id, image.bytes);
      } catch (error) {
        AppLog.warning('image cache not written', error);
      }
      await _localImages.remove(image.id);
      uploaded.add((id: image.id, ownerType: image.ownerType));
    }
    return uploaded;
  }
}

/// How many thumbnails are fetched at once — enough to keep the connection busy, few
/// enough not to crowd out what the member is looking at.
const _thumbnailsAtOnce = 4;

/// How often the whole list of images is read, not only what is new since the last.
const _wholeListEvery = Duration(days: 1);

/// Where the thumbnails stand, kept in the local settings as JSON.
class _ImageList {
  const _ImageList({
    required this.member,
    required this.edge,
    required this.asOf,
    required this.wholeAt,
  });

  static const _memberKey = 'member';
  static const _edgeKey = 'edge';
  static const _asOfKey = 'asOf';
  static const _wholeAtKey = 'wholeAt';

  /// Whose list it was: another member sees other images.
  final String member;

  /// The edge its thumbnails have: a new one starts over.
  final int edge;

  /// The `since` of the next list.
  final DateTime asOf;

  /// When the whole list was read last.
  final DateTime wholeAt;

  static _ImageList? decode(String? json) {
    if (json == null) return null;
    try {
      return switch (jsonDecode(json)) {
        {
          _memberKey: final String member,
          _edgeKey: final int edge,
          _asOfKey: final String asOf,
          _wholeAtKey: final String wholeAt,
        } =>
          _ImageList(
            member: member,
            edge: edge,
            asOf: DateTime.parse(asOf),
            wholeAt: DateTime.parse(wholeAt),
          ),
        _ => null,
      };
    } on FormatException {
      return null;
    }
  }

  String encode() => jsonEncode({
    _memberKey: member,
    _edgeKey: edge,
    _asOfKey: asOf.toUtc().toIso8601String(),
    _wholeAtKey: wholeAt.toUtc().toIso8601String(),
  });
}

/// Whether [failure] says the server knows the image but has lost its file — not that
/// it has no such image for this member (yet).
bool isFileGone(HiwiskiFailure failure) =>
    failure.code == FailureCodes.mediaImageNotFound &&
    failure.params.containsKey(_fileParam);

/// The parameter the server names the lost file with.
const _fileParam = 'file';

/// What the server last said of an image it did not have.
final class _Missing {
  _Missing(this.failure, this.answered) : asked = answered;

  final HiwiskiFailure failure;

  /// When it said so.
  final DateTime answered;

  /// When the image was last asked for: then, or an hour later and each hour after
  /// that ([MediaRepository.refreshFailed]).
  DateTime asked;

  bool get fileGone => isFileGone(failure);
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
///
/// Not a picture whose file the server has lost ([isFileGone]): asking again only
/// repeats the answer. And without a note in the app log: a connection that broke
/// off while the device still took itself for online was written there as an error
/// of the device, shown to nobody.
Duration? imageRetryAfter(Object error, int tries, {double? spread}) {
  final failure = HiwiskiFailure.ofServer(error);
  final worth = switch (failure) {
    // Offline, or failed on the device.
    null => true,
    final HiwiskiFailure lost when isFileGone(lost) => false,
    // No answer at all, the server unreachable among it: a connection that broke
    // off on the way — a phone that changed networks, or came back from the
    // background with its connections gone — is no network error to Dio but an
    // unknown one, and such a picture was never asked for again.
    HiwiskiFailure(:final status, :final isTransient, :final code) =>
      status == null || isTransient || code == FailureCodes.mediaImageNotFound,
  };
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
