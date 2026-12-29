import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:project11/data/offline_store.dart';

void main() {
  late HttpServer server;
  late Directory folder;
  late OfflineStore store;

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('lumora_offline');
    store = OfflineStore(folder.path);
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final response = request.response;
      if (request.uri.path == '/missing') {
        response.statusCode = HttpStatus.notFound;
      } else {
        response.contentLength = 4000;
        response.add(List.filled(4000, 7));
      }
      await response.close();
    });
  });

  tearDown(() async {
    await server.close(force: true);
    await folder.delete(recursive: true);
  });

  Uri url(String path) => Uri.parse('http://127.0.0.1:${server.port}/$path');

  Future<bool> fetch(String path, {bool cancel = false}) => store.download(
        'a',
        url(path),
        onProgress: (_) {},
        cancelled: () => cancel,
      );

  test('saves the whole file, then deletes it', () async {
    expect(await fetch('clip'), isTrue);
    expect(File(store.path('a')!).lengthSync(), 4000);
    await store.delete('a');
    expect(store.path('a'), isNull);
  });

  test('a failed or cancelled download leaves nothing behind', () async {
    await expectLater(fetch('missing'), throwsA(isA<HttpException>()));
    expect(await fetch('clip', cancel: true), isFalse);
    expect(store.path('a'), isNull);
    expect(folder.listSync(), isEmpty);
  });
}
