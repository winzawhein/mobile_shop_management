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
            '$appName ကို အဆင့်မြှင့်ရန် အက်ပ်ထဲတွင် ဒေါင်းလုဒ်လုပ်ပြီး Android မှာ အတည်ပြုပေးပါ။',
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
      if (ok == true && shop.mounted) {
        await showDialog<void>(
          context: shop.context,
          barrierDismissible: false,
          builder: (_) => _UpdateDownload(code),
        );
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

class _UpdateDownload extends StatefulWidget {
  const _UpdateDownload(this.code);
  final int code;
  @override
  State<_UpdateDownload> createState() => _UpdateDownloadState();
}

class _UpdateDownloadState extends State<_UpdateDownload> {
  HttpClient? client;
  int received = 0, total = 0;
  String? error;
  bool verifying = false, cancelled = false;

  @override
  void initState() {
    super.initState();
    unawaited(start());
  }

  @override
  void dispose() {
    cancelled = true;
    client?.close(force: true);
    super.dispose();
  }

  Future<void> start() async {
    setState(() {
      error = null;
      received = total = 0;
      verifying = false;
    });
    final http = HttpClient()..connectionTimeout = const Duration(seconds: 20);
    client = http;

    try {
      final code = widget.code;
      final path = await UpdateCheck.channel.invokeMethod<String>(
        'updateDirectory',
      );
      final dir = await Directory(path!).create(recursive: true);
      final apk = File('$path/$code.apk');
      if (!await apk.exists()) {
        await for (final old in dir.list()) {
          if (old is File &&
              old.path.endsWith('.apk') &&
              old.path != apk.path) {
            await old.delete();
          }
        }
        if (cancelled) return;
        final uri = Uri.https(
          'github.com',
          '/winzawhein/mobile_shop_management/releases/download/android-$code/mobile-shop.apk',
        );
        final response = await http
            .getUrl(uri)
            .then((r) => r.close())
            .timeout(const Duration(seconds: 45));

        total = response.contentLength;
        if (response.statusCode != 200 ||
            response.redirects.any((r) => r.location.scheme == 'http')) {
          throw const FormatException();
        }
        final clock = Stopwatch()..start();
        final complete = await saveApk(response, apk, total, () => cancelled, (
          count,
        ) {
          received = count;
          if (mounted && clock.elapsedMilliseconds >= 100) {
            setState(() {});
            clock.reset();
          }
        });
        if (!complete) return;
      }
      if (!mounted || cancelled) return;
      setState(() => verifying = true);
      final status = await UpdateCheck.channel.invokeMethod<String>(
        'installUpdate',
        {'code': code},
      );
      if (!mounted) return;
      if (status == 'opened') {
        Navigator.pop(context);
        return;
      }
      setState(
        () => error = switch (status) {
          'permission' => 'အက်ပ်တင်ခွင့် လိုအပ်ပါသည်။ ပြန်စမ်းပြီး ခွင့်ပြုပါ။',
          'invalid' =>
            'ဖိုင် သို့မဟုတ် လက်မှတ် မကိုက်ညီပါ။ ပြန်ဒေါင်းလုဒ်လုပ်ပါ။',
          _ => 'အဆင့်မြှင့်ရန် ပြန်စမ်းပါ။',
        },
      );
    } catch (_) {
      if (mounted && !cancelled) {
        setState(
          () => error =
              'ဒေါင်းလုဒ် မပြီးပါ။ အင်တာနက်နှင့် ဖုန်းနေရာလွတ်ကို စစ်ပါ။',
        );
      }
    } finally {
      http.close(force: true);
    }
  }

  String mb(int bytes) => (bytes / 1048576).toStringAsFixed(1);
  @override
  Widget build(BuildContext context) {
    final ratio = total > 0 ? (received / total).clamp(0.0, 1.0) : null;
    return PopScope(
      canPop: !verifying || error != null,
      child: AlertDialog(
        title: Text(
          error != null
              ? 'အဆင့်မြှင့်၍ မရသေးပါ'
              : verifying
              ? 'ဖိုင်စစ်နေသည်'
              : 'ဒေါင်းလုဒ်လုပ်နေသည်',
        ),
        content: error != null
            ? Text(error!)
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  LinearProgressIndicator(
                    value: verifying ? 1 : ratio,
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  const SizedBox(height: 14),
                  if (verifying)
                    const Text(
                      'ဒေါင်းလုဒ်ပြီးပါပြီ။ တောင်းဆိုပါက ဤအက်ပ်မှ ထည့်သွင်းခွင့်ပြုပြီး ပြန်လာပါ။',
                    )
                  else
                    Text(
                      ratio == null
                          ? '${mb(received)} MB'
                          : '${(ratio * 100).floor()}%   ·   ${mb(received)} / ${mb(total)} MB',
                    ),
                ],
              ),
        actions: [
          if (!verifying || error != null)
            TextButton(
              onPressed: () {
                cancelled = true;
                client?.close(force: true);
                Navigator.pop(context);
              },
              child: const Text('ပယ်ဖျက်မည်'),
            ),
          if (error != null)
            FilledButton(onPressed: start, child: const Text('ပြန်စမ်းမည်')),
        ],
      ),
    );
  }
}
