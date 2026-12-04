import 'dart:typed_data';

const available = false;

Future<Uint8List?> read(String key) async => null;

Future<bool> contains(String key) async => false;

Future<void> write(String key, Uint8List bytes) async {}

Future<void> removeWhere(bool Function(String key) test) async {}

Future<int> size() async => 0;

Future<void> clear() async {}

Future<int?> databaseSize() async => null;
