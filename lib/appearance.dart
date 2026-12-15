part of 'main.dart';

// Only cosmetic, publicly readable settings are loaded before PIN unlock.
const palette = [
  0xff392457,
  0xff1556aa,
  0xff006454,
  0xff97355c,
  0xff993e12,
  0xff243649,
];
final appearance = ValueNotifier<Data>({});
Color get plum => Color(palette[appearance.value['theme'] ?? 0]);
Color get paper =>
    appearance.value['theme'] == null || appearance.value['theme'] == 0
    ? const Color(0xfff7f4fc)
    : Color.lerp(Colors.white, plum, .045)!;
Color get lavender => Color.lerp(Colors.white, plum, .12)!;
double corner(double fallback) =>
    (appearance.value['radius'] as num?)?.toDouble() ?? fallback;
String get appName => appearance.value['name'] ?? 'FAST FIX';
Widget logo(double height) {
  final bytes = appearance.value['bytes'];
  final image = bytes == null
      ? Image.asset(brand, height: height, fit: BoxFit.contain)
      : Image.memory(
          bytes,
          height: height,
          fit: BoxFit.contain,
          errorBuilder: (_, e, t) => Image.asset(brand, height: height),
        );
  if (bytes == null && appName == 'FAST FIX') return image;
  return Row(
    mainAxisSize: MainAxisSize.min,
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      if (bytes != null) ...[Flexible(child: image), const SizedBox(width: 8)],
      Flexible(
        flex: 2,
        child: Text(
          appName,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: height >= 56 ? 21 : 16,
            fontWeight: FontWeight.bold,
            color: plum,
          ),
        ),
      ),
    ],
  );
}

Future<bool> homeShortcut({bool pin = false}) async {
  if (defaultTargetPlatform != TargetPlatform.android) return false;
  try {
    return await const MethodChannel('fast_fix/upgrade').invokeMethod<bool>(
          'shortcut',
          {'pin': pin, 'name': appName, 'bytes': appearance.value['bytes']},
        ) ??
        false;
  } catch (_) {
    return false;
  }
}

class AppearanceSync {
  int version = -1;
  bool busy = false;
  void apply(Data r) {
    final Data s = r['settings'];
    final String image = s['logo'] ?? '';
    if (s.isNotEmpty &&
        (!palette.asMap().containsKey(s['theme']) ||
            s['radius'] is! int ||
            s['radius'] < 0 ||
            s['radius'] > 32)) {
      return;
    }
    appearance.value = {
      ...s,
      if (image.isNotEmpty) 'bytes': base64Decode(image),
    };
    version = r['version'];
    unawaited(homeShortcut());
  }

  Future<void> sync(ShopServices service) async {
    if (busy) return;
    busy = true;
    try {
      final db = service.database;
      if (version < 0) {
        await db.execute(
          'CREATE TABLE IF NOT EXISTS public_brand (id INTEGER PRIMARY KEY, payload TEXT)',
        );
        final cached = await db.query('public_brand', limit: 1);
        if (cached.isNotEmpty) {
          apply(jsonDecode(cached.first['payload'] as String));
        }
      }
      final r = await service.fetchAppearance(
        projectUrl,
        publishableKey,
        version,
      );
      if (r['settings'] == null) return;
      apply(r);
      await db.rawInsert(
        'INSERT OR REPLACE INTO public_brand (id,payload) VALUES (1,?)',
        [jsonEncode(r)],
      );
    } catch (_) {
      /* Keep the last known appearance when offline. */
    } finally {
      busy = false;
    }
  }
}
