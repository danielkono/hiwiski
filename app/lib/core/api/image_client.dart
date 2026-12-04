import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../common/wire.dart';

/// The `ownerType` of an image: the item that carries it.
abstract final class ImageOwnerTypes {
  static const member = 'MEMBER';
  static const wikiPage = EntityTypes.wikiPage;
  static const todo = EntityTypes.todo;
  static const todoList = EntityTypes.todoList;
  static const event = EntityTypes.event;
}

/// The image calls **by hand** — the `images` tag is excluded from Dart generation
/// because the generator maps a binary body to `dart:io File`, which does not compile in
/// the browser.
/// The spec stays the source: `api/paths/images.yaml`.
class ImageClient {
  ImageClient(this._dio);

  static const _path = '/api/v1/images';
  static const _preview = 'preview';
  static const _thumbnail = 'thumbnail';
  static const _edge = 'edge';

  // The list's query and answer.
  static const _since = 'since';
  static const _ids = 'ids';
  static const _asOf = 'asOf';

  // The parts of the upload and the field of its answer.
  static const _ownerType = 'ownerType';
  static const _ownerItemId = 'ownerItemId';
  static const _file = 'file';
  static const _id = 'id';

  final Dio _dio;

  /// `POST /api/v1/images` — always with an owner. Returns the image's ID.
  ///
  /// [id] is the one the image already has on the device — an image added without a
  /// server, which its carrier points to. Sent twice, it is one upload.
  Future<String> upload({
    required String ownerType,
    required String ownerItemId,
    required Uint8List bytes,
    required String filename,
    String? id,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      _path,
      data: FormData.fromMap({
        _ownerType: ownerType,
        _ownerItemId: ownerItemId,
        _id: ?id,
        _file: MultipartFile.fromBytes(bytes, filename: filename),
      }),
    );
    return switch (response.data) {
      {_id: final String id} => id,
      _ => throw const FormatException('upload answered without an image id'),
    };
  }

  /// `GET /api/v1/images/{id}` or `…/preview`.
  Future<Uint8List> fetch(String id, {required bool preview}) =>
      _bytes(preview ? '$_path/$id/$_preview' : '$_path/$id');

  /// `GET /api/v1/images/{id}/thumbnail?edge=` — the small picture the device keeps
  /// of every image, [edge] one of `Handshake.imageThumbnailEdges`.
  Future<Uint8List> fetchThumbnail(String id, {required int edge}) =>
      _bytes('$_path/$id/$_thumbnail', query: {_edge: edge});

  /// `GET /api/v1/images` — the ids of the images the member can see, newest first;
  /// with [since], only those stored since. `asOf` is the [since] of the next call.
  Future<({List<String> ids, DateTime asOf})> list({DateTime? since}) async {
    final response = await _dio.get<Map<String, dynamic>>(
      _path,
      queryParameters: {
        if (since != null) _since: since.toUtc().toIso8601String(),
      },
    );
    return switch (response.data) {
      {_ids: final List<dynamic> ids, _asOf: final String asOf} => (
        ids: [for (final id in ids) id as String],
        asOf: DateTime.parse(asOf),
      ),
      _ => throw const FormatException('image list answered without ids'),
    };
  }

  /// `GET /api/v1/boards/{token}/images/{id}` or `…/preview` — an image of what a
  /// board shows, for the wall tablet, which has no session
  /// (`api/paths/dashboard.yaml`, tag `boardImages`).
  Future<Uint8List> fetchFromBoard(
    String token,
    String id, {
    required bool preview,
  }) {
    final path = '$_boards/$token/$_boardImages/$id';
    return _bytes(preview ? '$path/$_preview' : path);
  }

  static const _boards = '/api/v1/boards';
  static const _boardImages = 'images';

  Future<Uint8List> _bytes(String path, {Map<String, Object>? query}) async {
    final response = await _dio.get<List<int>>(
      path,
      queryParameters: query,
      options: Options(responseType: .bytes),
    );
    return Uint8List.fromList(
      response.data ??
          (throw const FormatException('image answered without bytes')),
    );
  }
}
