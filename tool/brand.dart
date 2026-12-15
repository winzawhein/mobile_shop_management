import 'dart:io';
import 'dart:convert';

import 'package:image/image.dart' as img;

Future<Map> fetchSettings() async {
  final cfg = jsonDecode(File('supabase.local.json').readAsStringSync());
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    final req = await client.postUrl(
      Uri.parse('${cfg['SUPABASE_URL']}/rest/v1/rpc/ff_appearance'),
    );
    req.headers.set('apikey', cfg['SUPABASE_PUBLISHABLE_KEY']);
    req.headers.contentType = ContentType.json;
    req.write('{"known":-1}');
    final res = await req.close();
    if (res.statusCode != 200) throw StateError('Brand request failed');
    return jsonDecode(await utf8.decoder.bind(res).join())['settings'];
  } finally {
    client.close(force: true);
  }
}

Future<void> main(List<String> args) async {
  final Map settings = args.isEmpty
      ? await fetchSettings()
      : jsonDecode(File(args.single).readAsStringSync());
  final String name = settings['name'] ?? 'FAST FIX';
  final String logo = settings['logo'] ?? '';
  if (name.trim().isEmpty ||
      name.contains(RegExp(r'[\x00-\x1f]')) ||
      logo.length > 240000) {
    throw FormatException('Invalid brand');
  }
  const dir = 'android/app/src/main/res';
  final icon = File('$dir/drawable-xxxhdpi/shop_launcher.png');
  if (logo.isEmpty) {
    File('$dir/drawable-xxxhdpi/fast_fix_icon.png').copySync(icon.path);
  } else {
    final png = img.decodePng(base64Decode(logo))!;
    final scaled = png.width >= png.height
        ? img.copyResize(png, width: 448)
        : img.copyResize(png, height: 448);
    final square = img.fill(
      img.Image(width: 512, height: 512),
      color: img.ColorRgb8(255, 255, 255),
    );
    img.compositeImage(square, scaled, center: true);
    icon.writeAsBytesSync(img.encodePng(square));
  }
  final label = const HtmlEscape(HtmlEscapeMode.element).convert(
    name.replaceAll('\\', '\\\\').replaceAll('"', '\\"').replaceAll("'", "\\'"),
  );
  File('$dir/values/brand.xml').writeAsStringSync(
    '<resources><string name="shop_name" formatted="false" translatable="false">"$label"</string></resources>\n',
  );
  stdout.writeln('Launcher name = $name');
}
