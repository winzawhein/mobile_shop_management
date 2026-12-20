import 'dart:convert';
import 'dart:math' show Random;
import 'package:file_selector/file_selector.dart';
import 'package:image/image.dart' as img;
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'api.dart';
part 'editor.dart';
part 'controls.dart';
part 'billing.dart';
part 'notify.dart';
part 'original.dart';

const ink = Color(0xff112642),
    violet = Color(0xff1559b5),
    paper = Color(0xfff2f6fb),
    muted = Color(0xff576d86),
    line = Color(0xffdce5ef);
const colors = [
  violet,
  Color(0xff08795d),
  Color(0xffa36106),
  Color(0xffbc3855),
  Color(0xff615d74),
];
const filters = [
  'ဆိုင်အားလုံး',
  'အသုံးပြုဆဲ',
  '၇ ရက်အတွင်း ကုန်မည်',
  'သက်တမ်းကုန်',
  'ပိတ်ထား',
];
const digits = '၀၁၂၃၄၅၆၇၈၉';
String mm(Object v) =>
    '$v'.replaceAllMapped(RegExp('[0-9]'), (m) => digits[int.parse(m[0]!)]);
String date(String? day) =>
    day == null ? 'အကန့်အသတ်မရှိ' : mm(day.split('-').reversed.join('/'));
String iso(DateTime d) => d.toIso8601String().substring(0, 10);
int status(Data s, String today) {
  if (s['enabled'] != true) return 4;
  if (s['valid_until'] == null) return 1;
  final days = DateTime.parse(
    "${s['valid_until']}T00:00:00Z",
  ).difference(DateTime.parse('${today}T00:00:00Z')).inDays;
  return days < 0
      ? 3
      : days <= 7
      ? 2
      : 1;
}

Data manager(Data s) =>
    (s['ff_members'] as List).where((m) => m['role'] != 'staff').firstOrNull ??
    {};
Widget text(
  String s, [
  double size = 14,
  Color c = ink,
  FontWeight weight = FontWeight.w600,
]) => Text(
  s,
  style: TextStyle(fontSize: size, color: c, fontWeight: weight, height: 1.65),
);
Widget panel(Widget child, {Color color = Colors.white, double pad = 20}) =>
    Container(
      padding: EdgeInsets.all(pad),
      decoration: BoxDecoration(
        color: color,
        boxShadow: const [
          BoxShadow(
            color: Color(0x0d0d2948),
            blurRadius: 24,
            offset: Offset(0, 7),
          ),
        ],
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: line),
      ),
      child: child,
    );
Widget brand() =>
    Image.asset('assets/logo.png', width: 157, height: 56, fit: BoxFit.contain);
void main() => runApp(const AdminApp());

class AdminApp extends StatelessWidget {
  const AdminApp({super.key, this.api});
  final AdminApi? api;
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'FAST FIX • ဆိုင်စီမံခန့်ခွဲမှု',
    debugShowCheckedModeBanner: false,
    locale: const Locale('my'),
    supportedLocales: const [Locale('my')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: ThemeData(
      fontFamily: 'Noto Myanmar',
      colorScheme: ColorScheme.fromSeed(seedColor: violet, primary: violet),
      scaffoldBackgroundColor: paper,
      dividerTheme: const DividerThemeData(color: line, thickness: 1),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        margin: const EdgeInsets.only(top: 10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: line),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white,
          minimumSize: const Size(0, 48),
          side: const BorderSide(color: line),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      appBarTheme: const AppBarThemeData(
        backgroundColor: paper,
        foregroundColor: ink,
        centerTitle: false,
        elevation: 0,
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(
          borderSide: const BorderSide(color: line),
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 49),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    ),
    home: Dashboard(api ?? AdminApi()),
  );
}

class Dashboard extends StatefulWidget {
  const Dashboard(this.api, {super.key});
  final AdminApi api;
  @override
  State<Dashboard> createState() => _Dashboard();
}

class _Dashboard extends State<Dashboard> {
  final email = TextEditingController(),
      pass = TextEditingController(),
      search = TextEditingController();
  bool javaMode = false;
  bool busy = false, logged = false, history = false, hidden = true;
  String today = '', error = '', query = '';
  int filter = 0;
  List<Data> shops = [], log = [];
  late final Timer timer;
  AdminApi get api => widget.api;
  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (logged &&
          !javaMode &&
          !busy &&
          ModalRoute.of(context)?.isCurrent == true) {
        run(load);
      }
    });
  }

  @override
  void dispose() {
    timer.cancel();
    email.dispose();
    pass.dispose();
    search.dispose();
    super.dispose();
  }

  void clear() {
    javaMode = false;
    logged = false;
    billing = {};
    shops = [];
    log = [];
    filter = 0;
    history = false;
    query = '';
    search.clear();
    pass.clear();
    api.clear();
  }

  Future<void> run(Future<void> Function() action) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = '';
    });
    try {
      await action();
    } catch (e) {
      if (e == 'login' || e == 'denied') clear();
      error =
          const {
            'login': 'အီးမေးလ်နှင့် စကားဝှက် ပြန်စစ်ပြီး ဝင်ပါ။',
            'denied': 'ဤအကောင့်တွင် စီမံခွင့် မရှိပါ။',
            'no_devices':
                'ဤဆိုင်အတွက် အသိပေးချက် လက်ခံမည့်ဖုန်း မရှိသေးပါ။ အက်ပ်အသစ်တွင် အကောင့်ဝင်ပြီး အသိပေးချက် ဖွင့်ပါ။',
            'push_failed': 'Firebase မှ စာလက်မခံပါ။ ဖုန်းချိတ်ဆက်မှုကို စစ်ပါ။',
            'exists': 'အီးမေးလ် သုံးထားပြီးပါပြီ။',
            'conflict': 'စာရင်းပြောင်းသွားပါပြီ။ ပြန်တင်ပြီး စစ်ပါ။',
            'invalid': 'အချက်အလက်များ ပြန်စစ်ပါ။',
          }[e] ??
          'ဆက်သွယ်မှု မအောင်မြင်ပါ။ စာရင်းပြန်စစ်ပါ။';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Data billing = {};
  Data appearance = {};
  String planFilter = 'all';
  Future<void> controls(Widget view) async {
    final command = await showDialog<Data>(
      context: context,
      builder: (_) => view,
    );
    if (command == null) return;
    await run(() async {
      await api.send(command);
      await load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('ပြောင်းလဲမှု သိမ်းပြီးပါပြီ။')),
        );
      }
    });
  }

  Future<void> load() async {
    final data = await api.send({'action': 'list'});
    billing = data['billing'] ?? {};
    appearance = data['appearance'] ?? {};
    today = data['today'];
    shops = (data['shops'] as List).cast<Data>();
    log = (data['log'] as List).cast<Data>();
    logged = true;
  }

  void login() => run(() async {
    api.clear();
    await api.auth('password', {
      'email': email.text.trim(),
      'password': pass.text,
    });
    pass.clear();
    await load();
  });
  Future<void> edit([Data? s, bool toggle = false]) async {
    final input = await showDialog<Data>(
      context: context,
      barrierDismissible: false,
      builder: (_) => Editor(today, s, toggle),
    );
    if (input == null) return;
    await run(() async {
      await api.send(input);
      filter = 0;
      planFilter = 'all';
      query = '';
      search.clear();
      await load();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('သိမ်းပြီးပါပြီ။')));
      }
    });
  }

  Widget loginPage() => Container(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xff0b1834), Color(0xff12386b), Color(0xff116d7d)],
      ),
    ),
    child: Stack(
      children: [
        Positioned(top: -165, right: -100, child: orbit(500)),
        Positioned(bottom: -220, left: -100, child: orbit(550)),
        Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(18),
            child: Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 65,
              children: [
                if (MediaQuery.sizeOf(context).width > 940)
                  SizedBox(
                    width: 330,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.storefront_rounded,
                          color: Color(0xff7aead8),
                          size: 54,
                        ),
                        const SizedBox(height: 20),
                        text('FAST FIX', 34, Colors.white, FontWeight.w900),
                        text('ဆိုင်စီမံခန့်ခွဲမှု', 25, Colors.white),
                        const SizedBox(height: 22),
                        for (final item in [
                          'ဆိုင်နှင့် ဝန်ထမ်းအကောင့်များ',
                          'သက်တမ်းနှင့် ငွေပေးချေမှုများ',
                          'အသိပေးစာနှင့် အက်ပ်ဆက်တင်များ',
                        ])
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.check_circle_outline,
                                  size: 18,
                                  color: Color(0xff7aead8),
                                ),
                                const SizedBox(width: 12),
                                Expanded(child: text(item, 15, Colors.white)),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                loginCard(),
              ],
            ),
          ),
        ),
      ],
    ),
  );
  Widget orbit(double size) => Container(
    width: size,
    height: size,
    padding: const EdgeInsets.all(42),
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(color: Colors.white12),
    ),
    child: Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white12),
      ),
    ),
  );
  Widget loginCard() => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 435),
    child: panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 19,
        children: [
          Center(child: brand()),
          const Divider(color: line),
          text('ဆိုင်များ စီမံရန်', 23),
          text('စနစ်အုပ်ချုပ်သူ အကောင့်ဖြင့် ဝင်ပါ။', 14, muted),
          TextField(
            controller: email,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              labelText: 'အီးမေးလ်',
              prefixIcon: Icon(Icons.mail_outline),
            ),
          ),
          TextField(
            controller: pass,
            obscureText: hidden,
            onSubmitted: (_) => login(),
            decoration: InputDecoration(
              labelText: 'စကားဝှက်',
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                icon: Icon(
                  hidden
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
                onPressed: () => setState(() => hidden = !hidden),
              ),
            ),
          ),
          if (error.isNotEmpty) text(error, 13, colors[3]),
          FilledButton.icon(
            icon: const Icon(Icons.arrow_forward_rounded),
            onPressed: login,
            label: const Text('အကောင့်ဝင်မည်'),
          ),
        ],
      ),
      pad: MediaQuery.sizeOf(context).width < 400 ? 22 : 32,
    ),
  );
  bool match(Data s, int i) =>
      i == 0 || status(s, today) == i || i == 1 && status(s, today) == 2;
  void switchPage(bool value) => setState(() => history = value);
  Widget nav(bool compact) {
    final buttons = [
      for (final (i, label) in ['ဆိုင်များ', 'လုပ်ဆောင်မှုမှတ်တမ်း'].indexed)
        TextButton.icon(
          style: TextButton.styleFrom(
            backgroundColor: (history ? 1 : 0) == i
                ? const Color(0xffe4efff)
                : null,
            alignment: Alignment.centerLeft,
            minimumSize: const Size(0, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          onPressed: () => switchPage(i == 1),
          icon: Icon(i == 0 ? Icons.storefront_outlined : Icons.history),
          label: Text(label),
        ),
    ];
    final logout = IconButton(
      tooltip: 'အကောင့်ထွက်မည်',
      onPressed: () => run(() async {
        try {
          await api.logout();
        } finally {
          clear();
        }
      }),
      icon: const Icon(Icons.logout),
    );
    if (compact) {
      return Column(
        children: [
          Row(children: [brand(), const Spacer(), logout]),
          Wrap(children: buttons),
        ],
      );
    }
    return Container(
      width: 235,
      color: Colors.white,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          brand(),
          const SizedBox(height: 38),
          ...buttons,
          const Spacer(),
          const Divider(color: line),
          Row(
            children: [
              const CircleAvatar(
                child: Icon(Icons.admin_panel_settings_outlined),
              ),
              const SizedBox(width: 8),
              Expanded(child: text(email.text, 11)),
              logout,
            ],
          ),
        ],
      ),
    );
  }

  Widget renewalCard(Data shop) {
    final Data r = shop['renewal'];
    final days = r['days'] as int;
    final Data? wallet = r['account'];
    final old = shop['valid_until'];
    final end = iso(
      (old != null && old.compareTo(today) >= 0
              ? DateTime.parse(old)
              : DateTime.parse(today).subtract(const Duration(days: 1)))
          .add(Duration(days: days)),
    );
    void decide(bool approve) {
      final label = approve ? 'ငွေလက်ခံပြီး အတည်ပြုမည်' : 'ငြင်းပယ်မည်';
      controls(
        Builder(
          builder: (ctx) => AlertDialog(
            title: text(shop['name'], 17),
            content: Text(
              approve
                  ? 'ငွေလက်ခံရရှိပြီးပါက အတည်ပြုပါ။ ${mm(days)} ရက် တိုးပြီး ${date(end)} အထိ သုံးနိုင်ပါမည်။'
                  : 'ဤတောင်းဆိုချက်ကို ငြင်းပယ်မလား။ လက်ရှိသက်တမ်း မပြောင်းပါ။',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('မလုပ်တော့ပါ'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, <String, dynamic>{
                  'action': approve ? 'approve' : 'reject',
                  'ticket': r['id'],
                  'id': shop['id'],
                  'version': shop['admin_version'],
                }),
                child: Text(label),
              ),
            ],
          ),
        ),
      );
    }

    return panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          text("${shop['name']} · ${mm(days)} ရက်", 16),
          text("${manager(shop)['login']} · ${date(r['date'])}", 13, muted),
          if (wallet == null)
            text(
              'ပုံမပါသော ယခင်တောင်းဆိုချက် ဖြစ်ပါသည်။ ပုံနှင့် ပြန်တင်ရန် လိုအပ်ပါသည်။',
              13,
              colors[3],
            )
          else ...[
            text(
              "${fee(r['amount'])}  •  ${channel(wallet['method'])}  •  ${wallet['name']}  •  ${wallet['phone']}",
              14,
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.image_outlined),
              label: const Text('ငွေလွှဲပုံ ကြည့်မည်'),
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => TransferImage(api, shop['id'], r['id']),
              ),
            ),
            text(
              'ငွေလက်ခံအကောင့်တွင် ငွေဝင်ကြောင်းနှင့် ငွေလွှဲအမှတ်ကို စစ်ပြီးမှ အတည်ပြုပါ။',
              12,
              muted,
            ),
          ],
          if (!shop['enabled'])
            text('အတည်ပြုရန် ဆိုင်ကို အရင်ပြန်ဖွင့်ပါ။', 13, colors[3]),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: [
              FilledButton(
                onPressed: shop['enabled'] && wallet != null
                    ? () => decide(true)
                    : null,
                child: const Text('သက်တမ်းတိုးပေးမည်'),
              ),
              TextButton(
                onPressed: () => decide(false),
                child: const Text('ငြင်းပယ်မည်'),
              ),
            ],
          ),
        ],
      ),
      color: const Color(0xfff0edff),
    );
  }

  Widget stats(double w) {
    if (w < 600) {
      return Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (int i = 0; i < 5; i++)
            ChoiceChip(
              showCheckmark: false,
              selected: filter == i,
              selectedColor: colors[i],
              label: text(
                '${filters[i]}  ${mm(shops.where((s) => match(s, i)).length)}',
                12,
                filter == i ? Colors.white : colors[i],
              ),
              onSelected: (_) => setState(() => filter = i),
            ),
        ],
      );
    }
    final count = w > 870
        ? 5
        : w > 540
        ? 3
        : 2;
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (int i = 0; i < 5; i++)
          SizedBox(
            width: (w - 10 * (count - 1)) / count,
            child: Material(
              color: filter == i ? colors[i] : Colors.white,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => setState(() => filter = i),
                child: Padding(
                  padding: const EdgeInsets.all(15),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            [
                              Icons.storefront,
                              Icons.check_circle_outline,
                              Icons.schedule,
                              Icons.event_busy,
                              Icons.pause_circle_outline,
                            ][i],
                            color: filter == i ? Colors.white : colors[i],
                          ),
                          const Spacer(),
                          text(
                            mm(shops.where((s) => match(s, i)).length),
                            23,
                            filter == i ? Colors.white : ink,
                          ),
                        ],
                      ),
                      text(filters[i], 12, filter == i ? Colors.white : muted),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget row(Data s, bool small) {
    final i = status(s, today), person = manager(s);
    final name = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        text(s['name'], 15),
        text(plans[s['plan']] ?? 'အခမဲ့', 12, violet),
        text(
          "${person['name'] ?? ''}  ·  ${person['login'] ?? ''}",
          12,
          muted,
          FontWeight.normal,
        ),
      ],
    );
    final badge = Container(
      decoration: BoxDecoration(
        color: colors[i].withValues(alpha: .09),
        borderRadius: BorderRadius.circular(20),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      child: text(filters[i], 12, colors[i]),
    );
    final expiry = text(date(s['valid_until']), 13);
    final actions = Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        IconButton(
          tooltip: 'အကောင့်နှင့် လုပ်ဆောင်ခွင့်',
          onPressed: () => controls(Permissions(s)),
          icon: const Icon(Icons.manage_accounts_outlined, color: violet),
        ),
        TextButton.icon(
          onPressed: () => edit(s),
          icon: const Icon(Icons.edit_calendar_outlined, size: 18),
          label: const Text('သက်တမ်း'),
        ),
        TextButton(
          onPressed: () => edit(s, true),
          child: text(
            s['enabled'] ? 'ပိတ်မည်' : 'ဖွင့်မည်',
            13,
            s['enabled'] ? colors[3] : colors[1],
          ),
        ),
      ],
    );
    if (small) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          name,
          Wrap(spacing: 10, children: [badge, expiry]),
          actions,
        ],
      );
    }
    return Row(
      children: [
        Expanded(flex: 4, child: name),
        Expanded(
          flex: 2,
          child: Align(alignment: Alignment.centerLeft, child: badge),
        ),
        Expanded(flex: 2, child: expiry),
        actions,
      ],
    );
  }

  Widget content(bool compact, double pad) => LayoutBuilder(
    builder: (_, constraints) {
      final w = constraints.maxWidth - 2 * pad, small = w < 840;
      final requests = shops.where((s) => s['renewal']?['status'] == 'pending');
      final visible = shops
          .where(
            (s) =>
                (planFilter == 'all' || s['plan'] == planFilter) &&
                match(s, filter) &&
                [
                  s['name'],
                  manager(s)['name'],
                  manager(s)['login'],
                ].join(' ').toLowerCase().contains(query),
          )
          .toList();
      return ListView(
        padding: EdgeInsets.all(pad),
        children: [
          if (compact) nav(true),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    text(
                      history ? 'လုပ်ဆောင်မှုမှတ်တမ်း' : 'ဆိုင်စီမံခန့်ခွဲမှု',
                      22,
                    ),
                    text('ရန်ကုန်  •  ${date(today)}', 12, muted),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'ပြန်တင်ရန်',
                onPressed: () => run(load),
                icon: const Icon(Icons.refresh),
              ),
              if (!history)
                FilledButton.icon(
                  onPressed: () => edit(),
                  icon: const Icon(Icons.add),
                  label: const Text('ဆိုင်အသစ်'),
                ),
            ],
          ),
          if (error.isNotEmpty) text(error, 14, colors[3]),
          const SizedBox(height: 24),
          if (history)
            panel(
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  text('နောက်ဆုံး မှတ်တမ်း ၅၀', 16),
                  if (log.isEmpty) text('မှတ်တမ်း မရှိသေးပါ။'),
                  for (final l in log)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.history),
                      title: Text(
                        "${l['ff_shops']?['name'] ?? 'ဆိုင်အားလုံး'} · ${{'billing': 'ငွေလက်ခံဆက်တင် ပြင်ဆင်မှု', 'request': 'သက်တမ်းတောင်းဆို', 'withdraw': 'ပြန်ရုပ်သိမ်း', 'approve': 'သက်တမ်းတိုးပြီး', 'reject': 'ငြင်းပယ်', 'create': 'ဆိုင်အသစ်', 'expiry': 'သက်တမ်း', 'appearance': 'အက်ပ်ပုံစံ', 'features': 'လုပ်ဆောင်ခွင့်', 'member': l['enabled'] ? 'အကောင့်ပြန်ဖွင့်' : 'အကောင့်ပိတ်'}[l['action']] ?? (l['enabled'] ? 'ပြန်ဖွင့်' : 'ပိတ်')} ${plans[l['detail']] ?? l['detail'] ?? ''} ${l['valid_until'] == null ? '' : date(l['valid_until'])}",
                      ),
                      subtitle: Text(
                        mm(
                          DateTime.parse(l['created_at'])
                              .toUtc()
                              .add(const Duration(minutes: 390))
                              .toString()
                              .substring(0, 16),
                        ),
                      ),
                    ),
                ],
              ),
            )
          else ...[
            if (requests.isNotEmpty) ...[
              text(
                'အခပေးအစီအစဉ် တောင်းဆိုချက်များ • ${mm(requests.length)}',
                17,
              ),
              for (final shop in requests)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: renewalCard(shop),
                ),
            ],
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: busy ? null : composeNotice,
                  icon: const Icon(Icons.notifications_active_outlined),
                  label: const Text('အသိပေးစာ ပို့ရန်'),
                ),
                OutlinedButton.icon(
                  onPressed: () => controls(BillingEditor(billing)),
                  icon: const Icon(Icons.account_balance_wallet_outlined),
                  label: const Text('ဈေးနှုန်းနှင့် ငွေလက်ခံအကောင့်'),
                ),
                OutlinedButton.icon(
                  onPressed: () => controls(Branding(appearance)),
                  icon: const Icon(Icons.palette_outlined),
                  label: const Text('အက်ပ်ပုံစံနှင့် ကြေညာချက်'),
                ),
                for (final e in {'all': 'အစီအစဉ်အားလုံး', ...plans}.entries)
                  ChoiceChip(
                    label: Text(e.value),
                    selected: planFilter == e.key,
                    onSelected: (_) => setState(() => planFilter = e.key),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            stats(w),
            const SizedBox(height: 24),
            panel(
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 14,
                children: [
                  text('${filters[filter]}  ·  ${mm(visible.length)}', 17),
                  TextField(
                    controller: search,
                    onChanged: (s) =>
                        setState(() => query = s.trim().toLowerCase()),
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      hintText: 'ဆိုင်အမည်၊ ဆိုင်ရှင်၊ အီးမေးလ်ဖြင့် ရှာပါ',
                    ),
                  ),
                  if (!small)
                    Row(
                      children: [
                        Expanded(
                          flex: 4,
                          child: text('ဆိုင် / ဆိုင်ရှင်', 12, muted),
                        ),
                        Expanded(flex: 2, child: text('အခြေအနေ', 12, muted)),
                        Expanded(
                          flex: 2,
                          child: text('နောက်ဆုံးသုံးနိုင်ရက်', 12, muted),
                        ),
                        const SizedBox(width: 225),
                      ],
                    ),
                  if (visible.isEmpty) text('ဆိုင် မတွေ့ပါ။', 14, muted),
                  for (final s in visible) ...[
                    const Divider(color: line, height: 1),
                    row(s, small),
                  ],
                ],
              ),
            ),
          ],
        ],
      );
    },
  );
  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 1000;
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            AbsorbPointer(
              absorbing: busy,
              child: logged
                  ? Column(
                      children: [
                        Container(
                          color: const Color(0xff102847),
                          padding: const EdgeInsets.symmetric(
                            vertical: 10,
                            horizontal: 14,
                          ),
                          child: Row(
                            children: [
                              if (MediaQuery.sizeOf(context).width > 600) ...[
                                const Icon(
                                  Icons.grid_view_rounded,
                                  color: Color(0xff80e4ce),
                                ),
                                const SizedBox(width: 12),
                                text(
                                  'FAST FIX   /   ADMIN',
                                  15,
                                  Colors.white,
                                  FontWeight.w800,
                                ),
                                const Spacer(),
                              ],
                              Expanded(
                                flex: compact ? 3 : 1,
                                child: Center(
                                  child: Container(
                                    padding: const EdgeInsets.all(4),
                                    decoration: BoxDecoration(
                                      color: Colors.white12,
                                      borderRadius: BorderRadius.circular(15),
                                    ),
                                    child: Row(
                                      children: [
                                        for (final java in [false, true])
                                          Expanded(
                                            child: TextButton(
                                              style: TextButton.styleFrom(
                                                backgroundColor:
                                                    javaMode == java
                                                    ? Colors.white
                                                    : Colors.transparent,
                                                foregroundColor:
                                                    javaMode == java
                                                    ? ink
                                                    : Colors.white,
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(11),
                                                ),
                                              ),
                                              onPressed: () => setState(
                                                () => javaMode = java,
                                              ),
                                              child: FittedBox(
                                                child: Text(
                                                  java
                                                      ? 'Original Java'
                                                      : 'Flutter',
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: javaMode
                              ? OriginalPanel(
                                  api: api,
                                  logout: () => run(() async {
                                    await api.logout();
                                    clear();
                                  }),
                                )
                              : Row(
                                  children: [
                                    if (!compact) nav(false),
                                    Expanded(
                                      child: content(
                                        compact,
                                        compact ? 16 : 32,
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ],
                    )
                  : loginPage(),
            ),
            if (busy) const LinearProgressIndicator(),
          ],
        ),
      ),
    );
  }
}
