import 'dart:async';

import 'package:clock/clock.dart';
import 'package:dio/dio.dart';

import '../common/app_log.dart';
import '../storage/token_store.dart';
import 'hiwiski_failure.dart';
import 'generated/export.dart';
import 'backup_file_client.dart';
import 'image_client.dart';

/// Access to the server.
///
/// This is where the device token is attached to every request, and where every Dio
/// exception is translated into a [HiwiskiFailure]. The calls themselves come from the
/// spec; generated code is never tinkered with.
class HiwiskiApi {
  static const _authorization = 'Authorization';
  static const _bearer = 'Bearer';

  HiwiskiApi({required this.tokens, String? baseUrl})
    : _dio = Dio(
        BaseOptions(
          baseUrl: baseUrl ?? '',
          // Kept short: an unreachable home server is the normal case on the go,
          // and the app should not stand still for half a minute before it says
          // "offline".
          connectTimeout: const Duration(seconds: 6),
          receiveTimeout: const Duration(seconds: 20),
          sendTimeout: const Duration(seconds: 20),
          // The caller evaluates status codes; Dio should not throw on its own
          // before the error body has been read.
          validateStatus: (status) => status != null && status < 400,
        ),
      ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) =>
            unawaited(_authorize(options, handler)),
        onResponse: (response, handler) {
          if (_cutShort(response)) {
            // On to the error interceptors, this one's included, which records it.
            handler.reject(
              DioException(
                requestOptions: response.requestOptions,
                response: response,
                type: .connectionError,
                message: _cutShortMessage,
              ),
              true,
            );
            return;
          }
          _record(
            response.requestOptions,
            status: response.statusCode,
            correlationId: response.headers.value(_correlationHeader),
          );
          handler.next(response);
        },
        onError: (error, handler) {
          _record(
            error.requestOptions,
            status: error.response?.statusCode,
            correlationId: error.response?.headers.value(_correlationHeader),
            failure: error.type,
          );
          handler.next(error);
        },
      ),
    );
  }

  /// Whether [response] says it carries JSON and carries nothing: the connection
  /// dropped after the headers. The generated client failed on the missing body —
  /// recorded as a bug, shown as the server's error — where it was the way there,
  /// and trying again was all it took. An answer without a body names no type.
  static bool _cutShort(Response<Object?> response) =>
      response.data == null &&
      response.requestOptions.responseType == .json &&
      (response.headers.value(Headers.contentTypeHeader) ?? '').contains(
        _jsonType,
      );

  static const _jsonType = 'json';
  static const _cutShortMessage = 'answer cut short';

  static const _correlationHeader = 'X-Correlation-Id';
  static const _startedKey = 'hiwiski.started';

  /// Every request into the app log: its method and the pattern of its path, how it
  /// ended and how long it took — never the address, a query or a body.
  static void _record(
    RequestOptions options, {
    required int? status,
    required String? correlationId,
    DioExceptionType? failure,
  }) {
    if (!AppLog.records(.network)) return;
    final started = options.extra[_startedKey];
    AppLog.network(_request, {
      _method: options.method,
      _path: pathPattern(_apiPath(options)),
      _status: ?status,
      _failure: ?failure,
      if (started is DateTime) _took: clock.now().difference(started),
      _correlation: ?correlationId,
    });
  }

  /// The path within the API. Not the whole path of the address: a server behind a
  /// reverse proxy may sit under a path of its own, and that may name the family.
  static String _apiPath(RequestOptions options) {
    final path = options.uri.path;
    final base = Uri.tryParse(options.baseUrl)?.path ?? '';
    final prefix = base.endsWith('/')
        ? base.substring(0, base.length - 1)
        : base;
    return prefix.isNotEmpty && path.startsWith('$prefix/')
        ? path.substring(prefix.length)
        : path;
  }

  static const _request = 'http.request';
  static const _method = 'method';
  static const _path = 'path';
  static const _status = 'status';
  static const _failure = 'failure';
  static const _took = 'ms';
  static const _correlation = 'correlation';

  /// A request's path without what it carries: an id, an invitation code, the wall
  /// tablet's token each become `{}`. Only lowercase words stay — the API's own —
  /// and nothing after `invitations` or `boards`, where a code typed in lowercase
  /// would pass for one.
  static String pathPattern(String path) {
    final segments = path.split('/');
    return [
      for (final (index, segment) in segments.indexed)
        if (index > 0 && _secretAfter.contains(segments[index - 1]))
          _placeholder
        else if (_word.hasMatch(segment))
          segment
        else
          _placeholder,
    ].join('/');
  }

  static const _secretAfter = {'invitations', 'boards'};
  static final _word = RegExp(r'^(?:[a-z]+(?:-[a-z]+)*|v\d+)?$');
  static const _placeholder = '{}';

  final Dio _dio;
  final TokenStore tokens;

  /// Calls that take as long as the archive is large — without a timeout.
  static const _backupPaths = [
    '/api/v1/admin/backups',
    '/api/v1/setup/uploads',
  ];

  Future<void> _authorize(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    // **No server, no request.** Without an address — the app used without a server,
    // the demo — a call went to a path relative to wherever the app came
    // from: on the web, the page's own host answered with its `index.html`. A call
    // that slips through is unreachable instead, which every caller already handles
    // as offline.
    if (options.baseUrl.isEmpty) {
      // On to the error interceptors, this one's included: otherwise the log of
      // requests did not show a call that never left the device.
      handler.reject(
        DioException(requestOptions: options, type: .connectionError),
        true,
      );
      return;
    }
    // A backup writes, a restore migrates and swaps, an archive goes up or down: on a
    // small server with years of photos that takes minutes, not the twenty seconds
    // a call is given.
    options.extra[_startedKey] = clock.now();
    if (_backupPaths.any(options.path.startsWith)) {
      options
        ..receiveTimeout = Duration.zero
        ..sendTimeout = Duration.zero;
    }
    try {
      final token = await tokens.read();
      if (token != null && token.isNotEmpty) {
        options.headers[_authorization] = '$_bearer $token';
      }
      handler.next(options);
    } catch (error, stackTrace) {
      // An unreadable token fails the request, not the app — recorded, as above.
      handler.reject(
        DioException(
          requestOptions: options,
          error: error,
          stackTrace: stackTrace,
        ),
        true,
      );
    }
  }

  Dio get dio => _dio;

  String get baseUrl => _dio.options.baseUrl;

  set baseUrl(String value) => _dio.options.baseUrl = value;

  PlatformClient get platform => .new(_dio);

  SetupClient get setup => .new(_dio);

  AuthClient get auth => .new(_dio);

  /// The auth calls in the name of [token] instead of the stored one — for a
  /// sign-out, which drops the token on the device first and tells the server
  /// afterwards. By then the store is empty, or already holds the token of whoever
  /// signed in next: without the interceptor, that one cannot slip in and be revoked.
  AuthClient authAs(String token) => .new(
    _dio.clone(
      options: _dio.options.copyWith(
        headers: {..._dio.options.headers, _authorization: '$_bearer $token'},
      ),
      interceptors: Interceptors(),
    ),
  );

  DevicesClient get devices => .new(_dio);

  MembersClient get members => .new(_dio);

  GroupsClient get groups => .new(_dio);

  InvitationsClient get invitations => .new(_dio);

  /// Pull and push. Everything that lives on the device goes through this --
  /// there is deliberately no CRUD over REST for synced entities.
  SyncClient get sync => .new(_dio);

  /// The share sheet. The same on every item.
  AccessClient get access => .new(_dio);

  /// Trash -- without it every disappearance is final.
  TrashClient get trash => .new(_dio);

  /// Settings, backups, log -- administrator only.
  AdminClient get admin => .new(_dio);

  /// Archives in and out, streamed — by hand, see [BackupFileClient].
  BackupFileClient get backupFiles => .new(_dio);

  /// Restoring an archive on a fresh server, from the setup wizard.
  SetupRestoreClient get setupRestore => .new(_dio);

  /// Only the trigger for a subscription sync. Calendars and events themselves go
  /// through sync — a second write path would have to implement sharing and conflict
  /// logic twice.
  CalendarClient get calendar => .new(_dio);

  /// History, links and recipe import. The pages themselves go through sync —
  /// revisions never change and are rarely needed.
  WikiClient get wiki => .new(_dio);

  /// The product catalog — the only domain entity without an owner and without sharing.
  CatalogClient get catalog => .new(_dio);

  /// The wall tablet board under its own address — **without sign-in**.
  DashboardClient get dashboard => .new(_dio);

  /// Search and history. On the server the share check sits **in the same query** as
  /// the hits.
  SearchClient get search => .new(_dio);

  /// Images on pages and recipes — by hand, see [ImageClient].
  ImageClient get images => .new(_dio);

  static const _unreadable = 'answer not readable';

  /// Runs a call and translates every error into a [HiwiskiFailure].
  ///
  /// That way no call site has a `catch (DioException)` — and none forgets it.
  static Future<T> run<T>(Future<T> Function() call) async {
    try {
      return await call();
    } catch (error, stack) {
      if (error is DioException || error is HiwiskiFailure) {
        Error.throwWithStackTrace(HiwiskiFailure.from(error), stack);
      }
      // Anything else is an answer the generated client could not read — a router's
      // page, a captive portal, a server of another kind. That is the address or the
      // server, not this device: as a device error it told the member to restart the
      // app. Recorded here, where its stack still says where.
      AppLog.error(_unreadable, error, stack);
      Error.throwWithStackTrace(
        const HiwiskiFailure(code: FailureCodes.serverError),
        stack,
      );
    }
  }
}
