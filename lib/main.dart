import 'package:flutter_localizations/flutter_localizations.dart';

import 'dart:async';
import 'dart:io' show HttpClient, Directory, File;
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import 'apk_download.dart';
import 'ledger.dart';
import 'shop_services.dart';
part 'screens.dart';
part 'forms.dart';
part 'account.dart';

part 'appearance.dart';
part 'updates.dart';
part 'notifications.dart';
part 'subscription.dart';

const gold = Color(0xfffcf2d0);
const brand = 'assets/fast_fix/fast-fix-brand.png';
const labels = {
  'home': 'ပင်မ',
  'sales': 'အရောင်း',
  'jobs': 'ပြင်ဆင်',
  'products': 'လက်ကျန်',
  'reports': 'စာရင်းချုပ်',
  'settings': 'ဆက်တင်',
};
const actions = {
  'sale': 'အရောင်းသစ်',
  'repair': 'ဖုန်းလက်ခံမည်',
  'delivery': 'ဖုန်းပြန်အပ်မည်',
  'repairStatus': 'အခြေအနေ ပြောင်းရန်',
  'repairWork': 'ပြင်ဆင်ခဲ့မှု ထည့်ရန်',
  'stockNew': 'ပစ္စည်းအသစ်',
  'stockMove': 'အဝင် / အထွက်',
  'stockPrice': 'ဈေးနှုန်းပြင်ရန်',
  'cash': 'ငွေစာရင်းသစ်',
};
const projectUrl = String.fromEnvironment(
  'SUPABASE_URL',
  defaultValue: 'https://tzmmqezyghnigtvvyykw.supabase.co',
);
const publishableKey = String.fromEnvironment(
  'SUPABASE_PUBLISHABLE_KEY',
  defaultValue: 'sb_publishable_OjoCH4Yt6-vxrefhWt0Dog_T1PuKcE_',
);
const errors = {
  'billing_changed': 'ဈေးနှုန်း သို့မဟုတ် ငွေလက်ခံအကောင့် ပြောင်းထားပါသည်။ ငွေလွှဲပြီးပါက ထပ်မလွှဲဘဲ စီမံသူထံ ဆက်သွယ်ပါ။',
  'config': 'အွန်လိုင်းဆိုင်ကို ချိတ်ဆက်ရန် ပြင်ဆင်နေဆဲပါ။',
  'credentials': 'အကောင့် သို့မဟုတ် စကားဝှက် မှားနေပါသည်။',
  'pin': 'ကုဒ်မမှန်ပါ။ ပြန်ထည့်ပါ။',
  'photo': 'အထောက်အထား ဓာတ်ပုံ ထည့်ပါ။',
  'stock': 'လက်ကျန် မလုံလောက်ပါ။',
  'serial': 'စက်နံပါတ် ထပ်နေပါသည်။',
  'conflict': 'စာရင်းပြောင်းလဲသွားပါပြီ။ ပြန်ဖွင့်ပါ။',
  'unauthorized': 'အကောင့် ပြန်ဝင်ပါ။',
  'network': 'ဆာဗာနှင့် ချိတ်ဆက်၍ မရပါ။',
  'file': 'မိတ္တူဖိုင် မမှန်ပါ။',
  'missing': 'ပစ္စည်း ရွေးချယ်ပါ။',
  'invalid': 'အချက်အလက်များ ပြန်စစ်ပါ။',
  'forbidden': 'အသုံးပြုခွင့် မရှိပါ။',
  'backup_size': 'ဖိုင်အရွယ်အစား ကြီးလွန်းပါသည်။',
};
void main() => runApp(const FastFixApp());

class FastFixApp extends StatelessWidget {
  const FastFixApp({super.key, this.services});
  final ShopServices? services;
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Data>(
    valueListenable: appearance,
    builder: (_, settings, child) => MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: const Locale('my'),
      supportedLocales: const [Locale('my')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      title: appName,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: plum, primary: plum),
        scaffoldBackgroundColor: paper,
        appBarTheme: AppBarTheme(backgroundColor: paper),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(corner(14)),
            ),
          ),
        ),
        chipTheme: ChipThemeData(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(corner(10)),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(corner(13)),
          ),
          enabledBorder: OutlineInputBorder(
            borderSide: const BorderSide(color: Color(0xffded4ec)),
            borderRadius: BorderRadius.circular(corner(13)),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 50),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(corner(14)),
            ),
          ),
        ),
      ),
      home: Shop(services),
    ),
  );
}

class Shop extends StatefulWidget {
  const Shop(this.services, {super.key});
  final ShopServices? services;
  @override
  State<Shop> createState() => _Shop();
}

class _Shop extends State<Shop> {
  late ShopServices service;
  Data boot = {}, state = empty(), d = {}, account = {}, session = {};
  Data? pending;
  List staff = [];
  String page = 'opening', parent = 'home';
  bool busy = false, syncing = false;
  int generation = 0;
  final receipt = GlobalKey();
  Timer? timer;
  final pushListeners = <StreamSubscription<RemoteMessage>>[];
  int unread = 0;
  bool pushEnabled = false;
  StreamSubscription<String>? tokenRefresh;
  String? pushRegistration;
  final updates = UpdateCheck();
  final branding = AppearanceSync();
  Timer? brandTimer;
  bool allowed(String key) => !cloud || account['features']?[key] != false;
  bool canOpen(String action) => allowed(switch (action) {
    'sale' => 'sales',
    'repair' || 'repairWork' || 'repairStatus' || 'delivery' => 'repairs',
    'stockNew' || 'stockMove' || 'stockPrice' => 'stock',
    'export' => 'backup',
    _ => action,
  });
  bool get manager => account['role'] == 'manager';
  bool get cloud => session.isNotEmpty;
  List<Data> list(String k) => rows(state, k);
  List<Data> get products => list('products');
  Data get item => find(state, d['bucket'], d['id']);
  Map<String, String> get kinds => {
    ...devices,
    if (manager) 'Buy-in': 'ဝယ်ယူ / အလဲအထပ်',
  };
  @override
  void initState() {
    super.initState();
    scheduleMicrotask(() => run(start));
    timer = Timer.periodic(const Duration(seconds: 12), (_) {
      if (!busy &&
          !syncing &&
          cloud &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        refresh();
      }
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    brandTimer?.cancel();
    tokenRefresh?.cancel();
    for (final sub in pushListeners) {
      unawaited(sub.cancel());
    }
    super.dispose();
  }

  void draw([VoidCallback? fn]) {
    if (mounted) setState(fn ?? () {});
  }

  void go(String name, [Data? draft, String? back]) {
    if (!canOpen(name)) {
      toast(errors['forbidden']!);
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    draw(() {
      generation++;
      parent = back ?? 'home';
      page = name;
      d = draft ?? {};
    });
  }

  void back() {
    if (page == 'repair' && (d['step'] ?? 0) > 0) {
      draw(() {
        d['step']--;
      });
      return;
    }
    if (parent == 'detail') {
      detail(d['bucket'] ?? 'jobs', d['id']);
      return;
    }
    go(parent, {}, parent == 'team' ? 'settings' : 'home');
  }

  void toast(String msg) {
    if (mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  Future<dynamic> call(String op, [Data? data]) => service.run(op, data ?? {});
  Future<void> run(Future<void> Function() fn) async {
    if (busy) return;
    draw(() => busy = true);
    try {
      await fn();
    } catch (e) {
      final code = e is ShopFailure ? e.code : 'operation';
      if (code == 'unauthorized' && cloud && page != 'login') {
        await forget();
      }
      if (code == 'billing_changed') await refresh();
      if (code == 'conflict') {
        await refresh();
        go('home');
      }
      toast(errors[code] ?? 'လုပ်ဆောင်၍ မရပါ။ ထပ်မံကြိုးစားပါ။');
    } finally {
      draw(() => busy = false);
    }
  }

  Future<Data> request(String route, Data? body, [String? token]) async {
    dynamic r;
    try {
      r = await call('network', {
        'path': route,
        'base': projectUrl,
        'key': publishableKey,
        'token': token,
        'body': ?body,
      });
    } on ShopFailure {
      rethrow;
    } catch (_) {
      throw const ShopFailure('network');
    }
    if (r['status'] >= 500) throw const ShopFailure('network');
    if (r['status'] >= 400) {
      if (route.startsWith('/auth/')) {
        throw ShopFailure(
          route.endsWith('password') ? 'credentials' : 'unauthorized',
        );
      }
      throw ShopFailure(
        r['status'] == 401 ? 'unauthorized' : r['body']['error'] ?? 'operation',
      );
    }
    return r['body'];
  }

  Future<Data> tokens(String grant, Data body) async {
    final r = await request('/auth/v1/token?grant_type=$grant', body);
    return {
      'token': r['access_token'],
      'refresh': r['refresh_token'],
      'expires':
          r['expires_at'] ??
          DateTime.now().millisecondsSinceEpoch ~/ 1000 + r['expires_in'],
    };
  }

  Future<void>? renewing;
  Future<void> renew(Data a) async {
    final updated = await tokens('refresh_token', {
      'refresh_token': a['refresh'],
    });
    if (!identical(a, session)) throw const ShopFailure('unauthorized');
    a.addAll(updated);
    await call('storeSession', {'session': a});
  }

  Future<Data> api(String path, [Data? body, Data? auth]) async {
    final a = auth ?? session;
    if (a['expires'] <= DateTime.now().millisecondsSinceEpoch ~/ 1000 + 60) {
      if (auth != null) {
        a.addAll(
          await tokens('refresh_token', {'refresh_token': a['refresh']}),
        );
        await call('storeSession', {'session': a});
      } else {
        await (renewing ??= renew(a).whenComplete(() {
          renewing = null;
        }));
      }
    }
    if (path == 'state' || path.startsWith('state?')) {
      path += path.contains('?') ? '&renew=1' : '?renew=1';
    }
    if (path == 'logout') {
      return request('/auth/v1/logout?scope=local', {}, a['token']);
    }
    return request('/functions/v1/fast-fix/$path', body, a['token']);
  }

  Future<void> start() async {
    service = widget.services ?? await ShopServices.open();
    if (widget.services == null) {
      unawaited(startNotifications());
      unawaited(branding.sync(service));
      unawaited(updates._check(this));
      brandTimer?.cancel();
      brandTimer = Timer.periodic(const Duration(seconds: 30), (_) {
        if (WidgetsBinding.instance.lifecycleState ==
            AppLifecycleState.resumed) {
          unawaited(registerDevice());
          unawaited(branding.sync(service));
          unawaited(updates._check(this));
        }
      });
    }
    boot = await call('boot');
    if (boot['pin'] == true) {
      go('unlock');
    } else {
      await resume();
    }
  }

  Future<void> resume() async {
    boot = await call('boot');
    if (boot['mode'] == 'local') {
      await local();
    } else if (boot['mode'] == 'cloud') {
      final Data? a = await call('session');
      if (a == null) {
        go('welcome');
        return;
      }
      go('login', {'login': a['login']}, 'welcome');
      if (a['project'] != projectUrl) return;
      final r = await api('state', null, a);
      session = a;
      unawaited(registerDevice());
      account = r['user'];
      state = r['state'];
      go('home');
    } else {
      go('welcome');
    }
  }

  Future<void> local() async {
    await call('setMode', {'mode': 'local'});
    state = await call('load') ?? empty();
    account = owner;
    session = {};
    go('home');
  }

  Future<void> forget([bool lock = false]) async {
    await call(lock ? 'lock' : 'signout');
    session = {};
    account = {};
    staff = [];
    state = empty();
    pending = null;
    go(lock ? 'unlock' : 'welcome');
  }

  Future<void> refresh([bool manual = false]) async {
    if (!cloud || syncing) return;
    syncing = true;
    final a = session;
    try {
      final r = await api(
        expired ? 'state' : 'state?version=${state['version']}',
      );
      if (session != a) return;
      if (r['user']['role'] != account['role']) {
        throw const ShopFailure('unauthorized');
      }
      if (expired != (r['user']['expired'] == true)) {
        account = r['user'];
        state = r['state'] ?? empty();
        pending = null;
        staff = [];
        go('home');
        return;
      }
      if (!mapEquals(account, r['user'])) {
        draw(() => account = r['user']);
        if (!canOpen(page)) go('home');
      }
      if (r['state'] != null && r['state']['version'] >= state['version']) {
        draw(() => state = r['state']);
      }
      if (manual) toast('နောက်ဆုံးစာရင်းကို ရယူထားပါသည်။');
    } catch (e) {
      if (session == a &&
          e is ShopFailure &&
          e.code == 'unauthorized' &&
          !busy) {
        await forget();
      } else if (manual) {
        rethrow;
      }
    } finally {
      syncing = false;
    }
  }

  Future<void> submit([Data? retry]) async {
    final String type = retry?['type'] ?? page;
    final Data data = retry?['data'] ?? Map<String, dynamic>.of(d);
    if (['sale', 'repair', 'delivery'].contains(type)) {
      require(data['photo'] != null, 'photo');
    }
    if (['stockNew', 'stockPrice', 'delivery', 'sale'].contains(type)) {
      require(latin(data['price']).trim().isNotEmpty);
    }
    if (['stockNew', 'stockPrice'].contains(type)) {
      require(latin(data['cost']).trim().isNotEmpty);
    }
    String target;
    if (cloud) {
      final command = retry ?? {'key': uid(), 'type': type, 'data': data};
      try {
        final r = await api('change', command);
        target = r['target'];
        if (r['state']['version'] >= state['version']) state = r['state'];
        pending = null;
      } on ShopFailure catch (e) {
        pending = e.code == 'network' ? command : null;
        rethrow;
      }
    } else {
      final ledger = Ledger(state);
      target = ledger.apply(type, data, account);
      await call('save', {'state': ledger.state, 'photos': ledger.photos});
      state = ledger.state;
    }
    if (type == 'cash') {
      go('reports');
    } else {
      detail(
        type == 'sale'
            ? 'sales'
            : type.startsWith('stock')
            ? 'products'
            : 'jobs',
        target,
      );
    }
    toast('စာရင်းသိမ်းပြီးပါပြီ။');
  }

  void detail(String key, String id) =>
      go('detail', {'bucket': key, 'id': id}, key);
  Widget button(
    String label,
    VoidCallback? tap, [
    IconData? icon,
    bool light = false,
  ]) {
    final child = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[Icon(icon, size: 19), const SizedBox(width: 7)],
        Flexible(child: Text(label, textAlign: TextAlign.center)),
      ],
    );
    return light
        ? OutlinedButton(onPressed: tap, child: child)
        : FilledButton(onPressed: tap, child: child);
  }

  Widget task(String label, Future<void> Function() fn, [IconData? icon]) =>
      button(label, () => run(fn), icon);
  Widget field(
    String k,
    String label, [
    dynamic initial = '',
    bool numeric = false,
    bool secret = false,
    int lines = 1,
  ]) {
    d.putIfAbsent(k, () => initial);
    return TextFormField(
      key: ValueKey('$generation-$k-${d['product']}-${d['kind']}-${d['type']}'),
      initialValue: '${d[k] ?? ''}',
      obscureText: secret,
      autocorrect: !secret,
      enableSuggestions: !secret,
      maxLines: lines,
      keyboardType: numeric
          ? const TextInputType.numberWithOptions(signed: true)
          : null,
      decoration: InputDecoration(labelText: label),
      onChanged: (v) {
        d[k] = v;
        if (k == 'query') draw();
      },
    );
  }

  Widget select(
    String k,
    String label,
    Map<String, String> opts, [
    void Function(String)? changed,
  ]) {
    d.putIfAbsent(k, () => opts.keys.first);
    return InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          isExpanded: true,
          value: opts.containsKey(d[k]) ? d[k] : null,
          items: [
            for (final e in opts.entries)
              DropdownMenuItem(
                value: e.key,
                child: Text(e.value, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (v) {
            if (v != null) {
              draw(() {
                d[k] = v;
                changed?.call(v);
              });
            }
          },
        ),
      ),
    );
  }

  Widget chips(
    String key,
    Map<String, String> opts, [
    void Function(String)? changed,
  ]) {
    d.putIfAbsent(key, () => opts.keys.first);
    return Wrap(
      spacing: 7,
      children: [
        for (final e in opts.entries)
          ChoiceChip(
            showCheckmark: false,
            selectedColor: plum,
            labelStyle: TextStyle(
              color: d[key] == e.key ? Colors.white : plum,
              fontSize: 12,
            ),
            label: Text(e.value),
            selected: d[key] == e.key,
            onSelected: (_) => draw(() {
              d[key] = e.key;
              changed?.call(e.key);
            }),
          ),
      ],
    );
  }

  Widget date(String key, String label) {
    d.putIfAbsent(key, () => today);
    return button(
      '$label  ·  ${dateLabel(d[key])}',
      () async {
        final v = await showDatePicker(
          context: context,
          initialDate: DateTime.parse(d[key]),
          firstDate: DateTime(1900),
          lastDate: DateTime.parse(today),
          helpText: label,
          confirmText: 'ရွေးမည်',
          cancelText: 'ပိတ်မည်',
          initialEntryMode: DatePickerEntryMode.calendarOnly,
        );
        if (v != null) {
          draw(() => d[key] = v.toIso8601String().substring(0, 10));
        }
      },
      Icons.calendar_month,
      true,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (expired) {
      return Scaffold(
        body: SafeArea(
          child: AbsorbPointer(
            absorbing: busy,
            child: ListView(
              padding: const EdgeInsets.all(18),
              children: [
                logo(52),
                if (busy) const LinearProgressIndicator(),
                for (final w in subscriptionScreen())
                  Padding(padding: const EdgeInsets.only(top: 14), child: w),
              ],
            ),
          ),
        ),
      );
    }
    final open = account.isNotEmpty;
    final nav = [
      'home',
      'sales',
      'jobs',
      'products',
      manager ? 'reports' : 'settings',
    ];
    final top =
        nav.contains(page) ||
        ['opening', 'unlock', 'welcome', 'home'].contains(page);
    final current = nav.contains(page)
        ? page
        : nav.contains(parent)
        ? parent
        : 'home';
    final body = switch (page) {
      'subscription' => subscriptionScreen(),
      'home' => homeScreen(),
      'sales' || 'jobs' || 'products' || 'search' => browse(),
      'detail' => details(),
      'reports' => reports(),
      'receipt' => voucher(),
      _ => actions.containsKey(page) ? forms() : accounts(),
    };
    return PopScope(
      canPop: !busy && ['opening', 'unlock', 'welcome', 'home'].contains(page),
      onPopInvokedWithResult: (popped, _) {
        if (!popped && !busy) back();
      },
      child: AbsorbPointer(
        absorbing: busy,
        child: Scaffold(
          appBar: open || !top
              ? AppBar(
                  automaticallyImplyLeading: false,
                  leading: top ? null : BackButton(onPressed: back),
                  title: logo(40),
                  actions: open
                      ? [
                          IconButton(
                            tooltip: 'အသိပေးချက်များ',
                            onPressed: showInbox,
                            icon: Badge(
                              isLabelVisible: unread > 0,
                              label: Text('$unread'),
                              child: const Icon(Icons.notifications_none),
                            ),
                          ),
                          IconButton(
                            onPressed: () => go('search'),
                            icon: const Icon(Icons.search),
                          ),
                          IconButton(
                            onPressed: () => go('settings'),
                            icon: CircleAvatar(
                              radius: 18,
                              backgroundColor: lavender,
                              child: Text(
                                manager ? 'ရှင်' : 'ဝန်',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                          ),
                        ]
                      : [],
                )
              : null,
          body: SafeArea(
            child: Column(
              children: [
                if (busy) const LinearProgressIndicator(),
                if (pending != null)
                  task('မပြီးသေးသော စာရင်း ပြန်တင်မည်', () => submit(pending)),
                Expanded(
                  child: ListView(
                    key: ValueKey('$generation-${d['step']}'),
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 36),
                    children: [
                      if (!open && top)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 42),
                          child: logo(82),
                        ),
                      for (final w in body)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 13),
                          child: w,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: open
              ? NavigationBar(
                  height: 70,
                  backgroundColor: Colors.white,
                  indicatorColor: lavender,
                  selectedIndex: nav.indexOf(current),
                  onDestinationSelected: (i) => go(nav[i]),
                  destinations: [
                    for (final k in nav)
                      NavigationDestination(
                        icon: Icon(
                          {
                            'home': Icons.home_outlined,
                            'jobs': Icons.build_outlined,
                            'sales': Icons.shopping_bag_outlined,
                            'products': Icons.inventory_2_outlined,
                            'reports': Icons.bar_chart,
                            'settings': Icons.settings,
                          }[k],
                        ),
                        label: labels[k]!,
                      ),
                  ],
                )
              : null,
        ),
      ),
    );
  }
}

Widget heading(String text, [double size = 19]) => Text(
  text,
  style: TextStyle(fontSize: size, fontWeight: FontWeight.w800, color: plum),
);
Widget pair(Widget a, Widget b) => Row(
  children: [
    Expanded(child: a),
    const SizedBox(width: 9),
    Expanded(child: b),
  ],
);
Widget card(List<Widget> children, [Color color = Colors.white]) => Container(
  padding: const EdgeInsets.all(15),
  decoration: BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(corner(19)),
  ),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 13,
    children: children,
  ),
);
Widget info(String a, Object? b) => Row(
  children: [
    Flexible(
      fit: FlexFit.tight,
      child: Text(
        a,
        style: const TextStyle(color: Color(0xff655879), fontSize: 12),
      ),
    ),
    Expanded(
      child: Text(
        b == null || b == '' ? '—' : '$b',
        textAlign: TextAlign.end,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
  ],
);
Map<String, String> options(List<String> l) => {for (final v in l) v: v};
