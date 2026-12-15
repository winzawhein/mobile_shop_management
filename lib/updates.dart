part of 'main.dart';

class UpdateCheck {
  static const channel = MethodChannel('fast_fix/upgrade');
  static final endpoint = Uri.parse(
    'https://github.com/winzawhein/mobile_shop_management/releases/latest/download/update.json',
  );
  DateTime? next;
  bool busy = false;
  int dismissed = 0;

  static int? available(Object? data, int installed) {
    if (data is! Map || data['package'] != 'com.phoneyone.shop') return null;
    final code = data['code'];
    return code is int && code > installed && code <= 2100000000 ? code : null;
  }

  Future<void> _check(_Shop shop, {bool manual = false}) async {
    if (busy || defaultTargetPlatform != TargetPlatform.android) return;
    if (!manual && next?.isAfter(DateTime.now()) == true) return;
    busy = true;
    next = DateTime.now().add(const Duration(minutes: 5));
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10);
    try {
      final installed = await channel.invokeMethod<int>('versionCode');
      final response = await client
          .getUrl(endpoint)
          .then((r) => r.close())
          .timeout(const Duration(seconds: 20));
      if (response.statusCode != 200 || installed == null) {
        throw const FormatException();
      }
      final data = jsonDecode(
        await response
            .transform(utf8.decoder)
            .join()
            .timeout(const Duration(seconds: 10)),
      );
      if (data is! Map ||
          data['package'] != 'com.phoneyone.shop' ||
          data['code'] is! int) {
        throw const FormatException();
      }
      final code = available(data, installed);
      if (!shop.mounted) return;
      if (code == null) {
        if (manual) shop.toast('နောက်ဆုံးဗားရှင်း သုံးနေပါသည်။');
        return;
      }
      if (!manual &&
          (code <= dismissed ||
              WidgetsBinding.instance.lifecycleState !=
                  AppLifecycleState.resumed ||
              ModalRoute.of(shop.context)?.isCurrent != true)) {
        return;
      }
      final ok = await showDialog<bool>(
        context: shop.context,
        builder: (ctx) => AlertDialog(
          title: const Text('ဗားရှင်းအသစ် ရပါပြီ'),
          content: Text(
            '$appName ကို အဆင့်မြှင့်ရန် ဖိုင်ဒေါင်းလုဒ်လုပ်ပြီး ဖွင့်ပါ။ လက်ရှိအက်ပ်ကို မဖျက်ပါနှင့်။',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('နောက်မှ'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('ဒေါင်းလုဒ်လုပ်မည်'),
            ),
          ],
        ),
      );
      if (ok == true) {
        if (await channel.invokeMethod<bool>('downloadUpdate', {
              'code': code,
            }) !=
            true) {
          if (shop.mounted) shop.toast('ဒေါင်းလုဒ်လင့်ခ် ဖွင့်မရပါ။');
          return;
        }
      }
      dismissed = code;
    } catch (_) {
      if (manual && shop.mounted) {
        shop.toast('ဗားရှင်းအသစ် စစ်၍မရသေးပါ။ နောက်မှ ထပ်စမ်းပါ။');
      }
    } finally {
      client.close(force: true);
      busy = false;
    }
  }
}
