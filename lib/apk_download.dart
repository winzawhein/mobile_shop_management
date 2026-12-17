import 'dart:async';
import 'dart:io';

const maxApkSize = 300 * 1024 * 1024;

/// Only expose a complete file to the Android package verifier.
Future<bool> saveApk(
  Stream<List<int>> stream,
  File target,
  int expected,
  bool Function() cancelled,
  void Function(int) progress,
) async {
  if (expected > maxApkSize || expected == 0) throw const FormatException();
  final part = File(
    '${target.path}.${DateTime.now().microsecondsSinceEpoch}.part',
  );
  var count = 0;
  try {
    final sink = await part.open(mode: FileMode.write);
    try {
      await for (final chunk in stream.timeout(const Duration(seconds: 45))) {
        if (cancelled()) return false;
        count += chunk.length;
        if (count > maxApkSize || (expected > 0 && count > expected)) {
          throw const FormatException();
        }
        await sink.writeFrom(chunk);
        progress(count);
      }
    } finally {
      await sink.close();
    }
    if (cancelled()) return false;
    if (count == 0 || (expected > 0 && count != expected)) {
      throw const FormatException();
    }
    await part.rename(target.path);
    return true;
  } finally {
    if (await part.exists()) await part.delete();
  }
}
