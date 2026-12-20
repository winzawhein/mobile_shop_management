part of 'main.dart';

class OriginalPanel extends StatefulWidget {
  final AdminApi api;
  final VoidCallback logout;
  const OriginalPanel({super.key, required this.api, required this.logout});
  @override
  State<OriginalPanel> createState() => _OriginalPanelState();
}

class _OriginalPanelState extends State<OriginalPanel> {
  Data data = {};
  bool busy = false;
  String error = '', query = '';
  int scope = 0;
  List<Data> rows(String key) => ((data[key] ?? []) as List).cast<Data>();
  @override
  void initState() {
    super.initState();
    execute({'action': 'list'});
  }

  Future<void> resetMember(Data shop, Data member) async {
    final random = Random.secure();
    final temporary =
        base64UrlEncode(List.generate(15, (_) => random.nextInt(256))) + 'Aa7!';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: const Text('ယာယီစကားဝှက် ထုတ်ရန်'),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text("${shop['name']} • ${member['name']}"),
            SelectableText(member['login']),
            const SizedBox(height: 14),
            const Text(
              'အတည်ပြုပါက Original Java မှ ထွက်သွားပြီး လက်ရှိစကားဝှက်ကို သုံးမရတော့ပါ။ အောက်ပါ ယာယီစကားဝှက်ကို အရင်ကူးထားပါ။',
            ),
            const SizedBox(height: 12),
            SelectableText(
              temporary,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: violet,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('ပယ်ဖျက်မည်'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('စကားဝှက် ပြန်သတ်မှတ်မည်'),
          ),
        ],
      ),
    );
    if (ok == true && mounted)
      await execute({
        'action': 'resetPassword',
        'shop': shop['id'],
        'id': member['id'],
        'password': temporary,
      });
  }

  Future<void> execute(Data command) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = '';
    });
    try {
      final result = await widget.api.send({...command, '_original': true});
      if (!mounted) return;
      if (command['action'] == 'proof') {
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('ငွေလွှဲအထောက်အထား'),
            content: InteractiveViewer(
              child: Image.network(
                result['url'],
                errorBuilder: (_, e, st) => const Text('ပုံဖွင့်မရပါ'),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('ပိတ်မည်'),
              ),
            ],
          ),
        );
      } else {
        data = result;
        if (command['action'] != 'list')
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Original Java တွင် ပြီးစီးပါပြီ')),
          );
      }
    } catch (e) {
      error =
          ({
            'invalid': 'အချက်အလက်၊ အီးမေးလ်နှင့် APK လင့်ခ် ပြန်စစ်ပါ',
            'conflict': 'စာရင်းပြောင်းသွားပါသည်။ ပြန်ယူပါ။',
            'login': 'ပြန်ဝင်ပါ',
            'forbidden': 'ခွင့်ပြုချက်မရှိပါ',
            'staff_limit': 'ဝန်ထမ်းကန့်သတ်ချက် ပြည့်နေပါသည်',
          }['$e'] ??
          'လုပ်ဆောင်မှု မအောင်မြင်ပါ။ ပြန်ယူပြီး စစ်ပါ။');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> confirm(String text, Data cmd) async {
    if (await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Original Java'),
            content: Text(text),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('မလုပ်ပါ'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('အတည်ပြုမည်'),
              ),
            ],
          ),
        ) ==
        true)
      await execute(cmd);
  }

  Future<void> edit(String op, [Data? shop]) async {
    final cfg = op == 'config', save = op == 'save', send = op == 'send';
    final Data v = cfg
        ? {...data['config']}
        : save
        ? {
            ...shop!,
            'staff': shop['staff_limit'],
            'devices': shop['device_limit'],
            'until': shop['valid_until'] ?? '',
            'features': {
              ...modules.map((k, _) => MapEntry(k, true)),
              ...?shop['features'] as Data?,
            },
          }
        : {};
    if (cfg) {
      for (int i = 0; i < 3; i++) {
        v['price$i'] = v['prices'][i];
      }
      for (final wallet in ['KPay', 'WavePay']) {
        v[wallet] = (v['wallets'] as List)
            .where((e) => e.startsWith('$wallet '))
            .map((e) => e.substring(wallet.length + 1))
            .join();
      }
    }
    String warning = '';
    bool picking = false;
    final form = GlobalKey<FormState>();
    Widget field(
      String key,
      String label, {
      bool optional = false,
      bool number = false,
      int lines = 1,
    }) => Padding(
      padding: const EdgeInsets.only(top: 14),
      child: TextFormField(
        initialValue: '${v[key] ?? ''}',
        maxLines: lines,
        obscureText: key == 'password',
        keyboardType: number ? TextInputType.number : null,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
        validator: (s) {
          if (!optional && (s ?? '').trim().isEmpty) return 'ဖြည့်ပါ';
          if (number && int.tryParse(s!) == null) return 'ဂဏန်းသာ ဖြည့်ပါ';
          if (key == 'password' && s!.length < 10) return 'အနည်းဆုံး ၁၀ လုံး';
          if (key == 'until' &&
              s!.isNotEmpty &&
              !RegExp(r'^\d{4}-\d\d-\d\d$').hasMatch(s))
            return 'YYYY-MM-DD';
          return null;
        },
        onChanged: (s) => v[key] = number ? int.tryParse(s) : s.trim(),
      ),
    );
    final result = await showDialog<Data>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, change) => AlertDialog(
          title: Text(
            cfg
                ? 'Original Java ဆက်တင်'
                : send
                ? 'စာပို့ရန် • ${shop?['name'] ?? 'ဆိုင်အားလုံး'}'
                : save
                ? 'ဆိုင်ပြင်ဆင်ရန်'
                : 'ဆိုင်အသစ် • ၇ ရက် အစမ်း',
          ),
          scrollable: true,
          content: SizedBox(
            width: 480,
            child: Form(
              key: form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (cfg) ...[
                    field('name', 'အက်ပ်အတွင်း အမည်'),
                    if ((v['logo'] ?? '') != '')
                      Image.memory(
                        base64Decode(v['logo'].split(',').last),
                        height: 70,
                      ),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.image_outlined),
                      label: const Text('လိုဂို ရွေးမည်'),
                      onPressed: picking
                          ? null
                          : () async {
                              change(() => picking = true);
                              try {
                                final file = await openFile(
                                  acceptedTypeGroups: [
                                    const XTypeGroup(
                                      label: 'PNG/JPEG',
                                      extensions: ['png', 'jpeg', 'jpg'],
                                    ),
                                  ],
                                );
                                if (file == null) return;
                                if (await file.length() > 5000000)
                                  throw const FormatException();
                                final image = img.decodeImage(
                                  await file.readAsBytes(),
                                )!;
                                final logo = base64Encode(
                                  img.encodePng(
                                    img.copyResize(image, width: 240),
                                  ),
                                );
                                if (logo.length > 195000)
                                  throw const FormatException();
                                v['logo'] = 'data:image/png;base64,$logo';
                                warning = '';
                              } catch (_) {
                                warning = 'ပုံသေးသေး ပြန်ရွေးပါ';
                              } finally {
                                if (ctx.mounted) change(() => picking = false);
                              }
                            },
                    ),
                    TextButton(
                      onPressed: () => change(() => v['logo'] = ''),
                      child: const Text('မူလလိုဂို ပြန်ထားမည်'),
                    ),
                    field('color', 'အဓိကအရောင် #492c76'),
                    field('button', 'ခလုတ်အရောင် #f4e5a2'),
                    field('font', 'စာလုံးအရွယ် 12–20', number: true),
                    field('radius', 'ထောင့်ဝိုင်း 0–30', number: true),
                    field(
                      'banner',
                      'ပင်မစာမျက်နှာ ကြေညာချက်',
                      optional: true,
                      lines: 2,
                    ),
                    SwitchListTile(
                      value: v['maintenance'] == true,
                      onChanged: (x) => change(() => v['maintenance'] = x),
                      title: const Text('ဆိုင်အားလုံး ခေတ္တရပ်မည်'),
                    ),
                    const Divider(),
                    const Text('သက်တမ်းတိုးခ • ကျပ်'),
                    for (int i = 0; i < 3; i++)
                      field('price$i', '${[1, 3, 12][i]} လ', number: true),
                    for (final w in ['KPay', 'WavePay'])
                      field(w, '$w ဖုန်းနှင့် အမည်', optional: true),
                    const Divider(),
                    const Text('လက်ဖြင့် ထုတ်ထားသော APK • GitHub Releases'),
                    field('latest', 'နောက်ဆုံး version code', number: true),
                    field(
                      'minimum',
                      'မဖြစ်မနေလိုအပ်သော version code',
                      number: true,
                    ),
                    field('apk', 'APK လင့်ခ်', optional: true),
                    if (warning != '') Text(warning),
                  ] else if (send) ...[
                    field('title', 'ခေါင်းစဉ်'),
                    field('body', 'အကြောင်းအရာ', lines: 4),
                  ] else if (save) ...[
                    field('name', 'ဆိုင်အမည်'),
                    SwitchListTile(
                      title: const Text('အသုံးပြုခွင့်'),
                      value: v['enabled'],
                      onChanged: (x) => change(() => v['enabled'] = x),
                    ),
                    DropdownButtonFormField<String>(
                      initialValue:
                          [
                            'Free',
                            'Trial',
                            'Basic',
                            'Pro',
                            'Premium',
                          ].contains(v['plan'])
                          ? v['plan']
                          : 'Free',
                      items: [
                        for (final p in [
                          'Free',
                          'Trial',
                          'Basic',
                          'Pro',
                          'Premium',
                        ])
                          DropdownMenuItem(value: p, child: Text(p)),
                      ],
                      onChanged: (p) => change(() => v['plan'] = p),
                    ),
                    field(
                      'until',
                      'နောက်ဆုံးရက် YYYY-MM-DD • ဗလာဆို အကန့်အသတ်မရှိ',
                      optional: true,
                    ),
                    field('staff', 'ဝန်ထမ်းဦးရေ', number: true),
                    field('devices', 'ဖုန်းအရေအတွက်', number: true),
                    for (final m in modules.entries)
                      SwitchListTile(
                        title: Text(m.value),
                        value: v['features'][m.key] != false,
                        onChanged: (x) =>
                            change(() => v['features'][m.key] = x),
                      ),
                  ] else ...[
                    field('shopName', 'ဆိုင်အမည်'),
                    field('name', 'ဆိုင်ရှင်'),
                    field('login', 'အီးမေးလ်'),
                    field('password', 'စကားဝှက်အသစ်'),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('ပယ်ဖျက်မည်'),
            ),
            FilledButton(
              onPressed: picking
                  ? null
                  : () {
                      if (!form.currentState!.validate()) return;
                      if (cfg) {
                        v['prices'] = [
                          for (int i = 0; i < 3; i++) v['price$i'],
                        ];
                        v['wallets'] = [
                          for (final w in ['KPay', 'WavePay'])
                            if (v[w] != '') '$w ${v[w]}',
                        ];
                      }
                      if (save) {
                        if (![
                          'Free',
                          'Trial',
                          'Basic',
                          'Pro',
                          'Premium',
                        ].contains(v['plan']))
                          v['plan'] = 'Free';
                        v['resetDevices'] =
                            v['devices'] < shop!['device_limit'];
                        v.remove('original_members');
                        v.remove('original_sessions');
                      }
                      Navigator.pop(ctx, {
                        'action': op,
                        'shop': shop?['id'],
                        if (cfg) ...{
                          'revision': data['revision'],
                          'config': v,
                        } else
                          ...v,
                      });
                    },
              child: Text(send ? 'ပို့မည်' : 'သိမ်းမည်'),
            ),
          ],
        ),
      ),
    );
    if (result != null) {
      if (send && shop == null ||
          cfg && v['maintenance'] == true ||
          save && result['resetDevices'] == true) {
        await confirm(
          send
              ? 'အသုံးပြုနေသော ဆိုင်အားလုံးထံ ပို့မလား။'
              : cfg
              ? 'Original ဆိုင်အားလုံး ခေတ္တရပ်မလား။'
              : 'ဖုန်းကန့်သတ်ချက်လျှော့လျှင် ဆိုင်၏ ဖုန်းအားလုံး ပြန်ဝင်ရမည်။ ဆက်လုပ်မလား။',
          result,
        );
      } else {
        await execute(result);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final shops = rows('shops');
    final today = DateTime.now()
        .toUtc()
        .add(const Duration(minutes: 390))
        .toIso8601String()
        .substring(0, 10);
    int group(Data s) => !s['enabled']
        ? 3
        : s['valid_until'] != null &&
              s['valid_until'].toString().compareTo(today) < 0
        ? 2
        : 1;
    const labels = ['ဆိုင်အားလုံး', 'အသုံးပြုဆဲ', 'သက်တမ်းကုန်', 'ပိတ်ထား'];
    const tones = [
      Color(0xff2861be),
      Color(0xff007969),
      Color(0xffac560d),
      Color(0xffbb3459),
    ];
    final visible = shops
        .where(
          (s) =>
              (scope == 0 || group(s) == scope) &&
              [
                s['name'],
                for (final m in s['original_members']) m['login'],
              ].join(' ').toLowerCase().contains(query.trim()),
        )
        .toList();
    final names = {for (final s in shops) s['id']: s['name']};
    return Scaffold(
      appBar: AppBar(
        title: text('ဆိုင်စီမံခန့်ခွဲမှု', 20),
        actions: [
          IconButton(
            onPressed: busy ? null : () => execute({'action': 'list'}),
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            onPressed: busy ? null : widget.logout,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: Column(
        children: [
          if (busy) const LinearProgressIndicator(),
          if (error != '')
            Text(error, style: const TextStyle(color: Colors.red)),
          Expanded(
            child: AbsorbPointer(
              absorbing: busy,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 960),
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      LayoutBuilder(
                        builder: (_, box) {
                          final cols = box.maxWidth < 650 ? 2 : 4;
                          return Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              for (int i = 0; i < 4; i++)
                                SizedBox(
                                  width:
                                      (box.maxWidth - 10 * (cols - 1)) / cols,
                                  child: Material(
                                    color: scope == i ? tones[i] : Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(18),
                                      side: BorderSide(
                                        color: scope == i ? tones[i] : line,
                                      ),
                                    ),
                                    child: InkWell(
                                      onTap: () => setState(() => scope = i),
                                      borderRadius: BorderRadius.circular(18),
                                      child: Padding(
                                        padding: const EdgeInsets.all(14),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: text(
                                                    mm(
                                                      i == 0
                                                          ? shops.length
                                                          : shops
                                                                .where(
                                                                  (s) =>
                                                                      group(
                                                                        s,
                                                                      ) ==
                                                                      i,
                                                                )
                                                                .length,
                                                    ),
                                                    25,
                                                    scope == i
                                                        ? Colors.white
                                                        : ink,
                                                    FontWeight.bold,
                                                  ),
                                                ),
                                                Icon(
                                                  [
                                                    Icons.storefront,
                                                    Icons.check_circle_outline,
                                                    Icons.schedule,
                                                    Icons.lock_outline,
                                                  ][i],
                                                  color: scope == i
                                                      ? Colors.white
                                                      : tones[i],
                                                ),
                                              ],
                                            ),
                                            text(
                                              labels[i],
                                              13,
                                              scope == i ? Colors.white : muted,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 18),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton.icon(
                            onPressed: () => edit('create'),
                            icon: const Icon(Icons.add),
                            label: const Text('ဆိုင်ဖွင့်ရန်'),
                          ),
                          OutlinedButton.icon(
                            onPressed: data.isEmpty
                                ? null
                                : () => edit('config'),
                            icon: const Icon(Icons.tune),
                            label: const Text('အက်ပ်နှင့် ဈေးနှုန်း'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => edit('send'),
                            icon: const Icon(Icons.notifications_outlined),
                            label: const Text('အားလုံးထံ စာပို့ရန်'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'သက်တမ်းတိုးရန် စောင့်ဆိုင်းဆဲ • ${mm(rows('payments').length)}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      for (final p in rows('payments'))
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${names[p['shop']]} • ${p['months']} လ • ${mm(p['amount'])} ကျပ်',
                                ),
                                Text(p['wallet']),
                                Wrap(
                                  children: [
                                    TextButton(
                                      onPressed: () => execute({
                                        'action': 'proof',
                                        'id': p['id'],
                                      }),
                                      child: const Text('ငွေလွှဲပုံ'),
                                    ),
                                    for (final approve in [true, false])
                                      TextButton(
                                        onPressed: () => confirm(
                                          approve
                                              ? 'သက်တမ်းတိုးမလား။'
                                              : 'ငြင်းပယ်မလား။',
                                          {
                                            'action': 'review',
                                            'id': p['id'],
                                            'approve': approve,
                                          },
                                        ),
                                        child: Text(
                                          approve ? 'အတည်ပြု' : 'ငြင်းပယ်',
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      const SizedBox(height: 12),
                      TextField(
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.search),
                          hintText:
                              'ဆိုင် / အီးမေးလ် ရှာရန် • ${mm(shops.length)} ဆိုင်',
                        ),
                        onChanged: (s) =>
                            setState(() => query = s.toLowerCase()),
                      ),
                      if (visible.isEmpty && !busy)
                        Padding(
                          padding: const EdgeInsets.all(26),
                          child: Center(child: text('ဆိုင်မတွေ့ပါ', 14, muted)),
                        ),
                      for (final s in visible)
                        Card(
                          key: ValueKey(s['id']),
                          child: ExpansionTile(
                            leading: CircleAvatar(
                              backgroundColor: tones[group(s)].withValues(
                                alpha: .09,
                              ),
                              child: Icon(
                                Icons.storefront_rounded,
                                color: tones[group(s)],
                              ),
                            ),
                            title: text(s['name'], 16),
                            subtitle: Text(
                              "${s['enabled'] ? s['plan'] : 'ပိတ်ထား'} • ${date(s['valid_until'])}\nဖုန်း ${s['original_sessions'].length} / ${s['device_limit']}",
                            ),
                            children: [
                              Wrap(
                                children: [
                                  TextButton(
                                    onPressed: () => edit('save', s),
                                    child: const Text('ပြင်ဆင်ရန်'),
                                  ),
                                  TextButton(
                                    onPressed: () => edit('send', s),
                                    child: const Text('စာပို့ရန်'),
                                  ),
                                  TextButton(
                                    onPressed: () => confirm(
                                      'ဖုန်းအားလုံးမှ ထွက်မလား။',
                                      {'action': 'logout', 'shop': s['id']},
                                    ),
                                    child: const Text('အားလုံးထွက်ရန်'),
                                  ),
                                ],
                              ),
                              for (final m in s['original_members'])
                                ListTile(
                                  title: Text(
                                    "${m['name']} • ${m['role'] == 'manager' ? 'ဆိုင်ရှင်' : 'ဝန်ထမ်း'}",
                                  ),
                                  subtitle: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(m['login']),
                                      TextButton.icon(
                                        onPressed: () => resetMember(s, m),
                                        icon: const Icon(Icons.key),
                                        label: const Text(
                                          'စကားဝှက် ပြန်သတ်မှတ်ရန်',
                                        ),
                                      ),
                                    ],
                                  ),
                                  trailing: Switch(
                                    value: !m['admin_blocked'],
                                    onChanged: (x) => confirm(
                                      "${m['name']} ကို ${x ? 'ပြန်ဖွင့်' : 'ပိတ်'}မလား။",
                                      {
                                        'action': 'block',
                                        'shop': s['id'],
                                        'id': m['id'],
                                        'block': !x,
                                      },
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ExpansionTile(
                        title: const Text('လုပ်ဆောင်မှု မှတ်တမ်း'),
                        children: [
                          for (final x in rows('log'))
                            ListTile(
                              title: Text(
                                "${names[x['shop']] ?? 'Original'} • ${x['action']}",
                              ),
                              subtitle: Text(
                                DateTime.parse(x['at']).toLocal().toString(),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
