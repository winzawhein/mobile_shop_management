import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_shop/apk_download.dart';

void main() {
  late Directory dir;
  late File file;
  setUp(() {
    dir = Directory.systemTemp.createTempSync();
    file = File('${dir.path}/14.apk');
  });
  tearDown(() => dir.deleteSync(recursive: true));
  Stream<List<int>> bytes() => Stream.fromIterable([
    [1, 2],
    [3, 4],
  ]);
  test('reports half and full progress and preserves all bytes', () async {
    final ticks = <int>[];
    expect(await saveApk(bytes(), file, 4, () => false, ticks.add), isTrue);
    expect(ticks, [2, 4]);
    expect(await file.readAsBytes(), [1, 2, 3, 4]);
  });
  test('truncation never reaches installer', () async {
    await expectLater(
      saveApk(bytes(), file, 5, () => false, (_) {}),
      throwsFormatException,
    );
    expect(dir.listSync(), isEmpty);
  });
  test('cancel removes partial file', () async {
    var stop = false;
    expect(
      await saveApk(bytes(), file, 4, () => stop, (_) => stop = true),
      isFalse,
    );
    expect(dir.listSync(), isEmpty);
  });
}
