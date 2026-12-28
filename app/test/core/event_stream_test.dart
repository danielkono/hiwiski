import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hiwiski/core/sync/event_stream.dart';

/// **The family changed: the stream says so, and it is no sequence number.** Members
/// and groups come over REST; without the word from the server an app kept the family
/// of the moment it started.
void main() {
  late HttpServer server;
  late StreamSubscription<HttpRequest> requests;

  setUp(() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    requests = server.listen((request) {
      request.response.headers.contentType = ContentType(
        'text',
        'event-stream',
      );
      // Sent at once, as the server streams it — buffered, nothing arrives.
      request.response.bufferOutput = false;
      request.response.write(
        'event:seq\ndata:5\n\nevent:family\ndata:changed\n\nevent:seq\ndata:6\n\n',
      );
    });
  });

  tearDown(() async {
    await requests.cancel();
    await server.close(force: true);
  });

  test('a family change is heard, and the numbers around it still', () async {
    final stream = EventStream();
    addTearDown(stream.close);
    int heard = 0;
    final seqs = await stream
        .connect(
          baseUrl: 'http://${server.address.host}:${server.port}',
          ticket: 'ticket',
          onFamily: () => heard++,
        )
        .take(2)
        .toList()
        .timeout(const Duration(seconds: 10));

    expect(seqs, orderedEquals([5, 6]));
    expect(heard, equals(1));
  });
}
