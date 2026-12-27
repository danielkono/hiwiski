import 'package:dio/dio.dart';

import '../api/hiwiski_failure.dart';
import '../common/log_record.dart';

/// What the app log keeps of an error: its type, its message without anything that
/// could be content, and where it happened.
///
/// An exception's text is not safe as it stands. A database error names the
/// statement and its values, a file error the path with an image's name, a network
/// error the server's address, an object's `toString` all its fields. So the message
/// is cut to its first line, and what is quoted, every address, path and e-mail
/// address is replaced. A failure from the server keeps its code and the names of its
/// parameters, never their values — one names the family.
Map<String, Object?> describeError(Object error, StackTrace? stack) => {
  LogFormat.errorTypeKey: '${error.runtimeType}',
  ...switch (error) {
    HiwiskiFailure(
      :final code,
      :final status,
      :final correlationId,
      :final params,
    ) =>
      {
        _code: code,
        _status: ?status,
        _correlation: ?correlationId,
        if (params.isNotEmpty) _params: params.keys.toList(),
      },
    DioException(:final type, :final response, error: final cause) => {
      _dio: type.name,
      _status: ?response?.statusCode,
      if (cause != null) _cause: '${cause.runtimeType}',
      if (cause != null) LogFormat.errorMessageKey: scrubMessage('$cause'),
    },
    // Written by the runtime from type names alone — and useless without them.
    TypeError() => {LogFormat.errorMessageKey: _scrubAddresses('$error')},
    _ => {LogFormat.errorMessageKey: scrubMessage('$error')},
  },
  if (stack != null) LogFormat.errorStackKey: stackFrames(stack),
};

const _code = 'code';
const _status = 'status';
const _correlation = 'correlation';
const _params = 'params';
const _dio = 'dio';
const _cause = 'cause';

/// The frames that name where it happened — code locations only, nothing the member
/// wrote. Cut, so that a deep stack does not fill the log; in the browser a frame
/// names the server it was loaded from, which is replaced like any address.
List<String> stackFrames(StackTrace stack) => [
  for (final frame in '$stack'.split('\n').take(_frames))
    if (frame.trim().isNotEmpty) _scrubAddresses(frame.trim()),
];

const _frames = 24;

/// An exception's message without content: its first line, with every quoted part,
/// address, path and e-mail address replaced.
String scrubMessage(String text) {
  final firstLine = text.split('\n').first;
  final scrubbed = _scrubAddresses(firstLine)
      .replaceAll(_singleQuoted, "'…'")
      .replaceAll(_doubleQuoted, '"…"');
  return scrubbed.length <= _messageLength
      ? scrubbed
      : '${scrubbed.substring(0, _messageLength)}…';
}

const _messageLength = 240;

String _scrubAddresses(String text) => text
    .replaceAll(_url, _urlStandIn)
    .replaceAll(_email, _emailStandIn)
    .replaceAll(_path, _pathStandIn)
    .replaceAll(_ipv6, _ipStandIn)
    .replaceAll(_ipv4, _ipStandIn)
    .replaceAllMapped(_assigned, (match) => '${match[1]}$_hostStandIn');

const _urlStandIn = '<url>';
const _emailStandIn = '<email>';
const _pathStandIn = '<path>';
const _ipStandIn = '<ip>';
const _hostStandIn = ' = <host>';

final _url = RegExp(r'\b[a-zA-Z][a-zA-Z0-9+.-]*://[^\s,)\]]+');
final _email = RegExp(r'[^\s@<>()]+@[^\s@<>()]+\.[a-zA-Z]{2,}');
final _path = RegExp(r'(?<=^|[\s=(])/[^\s,)]+');
final _ipv6 = RegExp(r'\b(?:[0-9a-fA-F]{1,4}:){2,7}[0-9a-fA-F]{0,4}\b');
final _ipv4 = RegExp(r'\b\d{1,3}(?:\.\d{1,3}){3}(?::\d+)?\b');
final _assigned = RegExp(
  r'\b(address|host|hostname|uri|url)\s*[=:]\s*(?!<)[^\s,)]+',
  caseSensitive: false,
);
final _singleQuoted = RegExp(r"'[^'\n]*'");
final _doubleQuoted = RegExp(r'"[^"\n]*"');

/// A field's value as the log writes it: what cannot carry content as it is, an
/// [Enum] by its name, a [Duration] in milliseconds; a text cut short; anything else
/// by its type alone.
Object? safeValue(Object? value) => switch (value) {
  null || bool() || num() => value,
  final String text when text.length > _valueLength =>
    '${text.substring(0, _valueLength)}…',
  String() => value,
  Enum(:final name) => name,
  Duration(:final inMilliseconds) => inMilliseconds,
  final DateTime time => time.toUtc().toIso8601String(),
  final Iterable<Object?> items => [for (final item in items) safeValue(item)],
  Type() => '$value',
  _ => '${value.runtimeType}',
};

const _valueLength = 120;
