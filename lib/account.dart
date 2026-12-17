part of 'main.dart';

extension _Accounts on _Shop {
  Future<bool> confirm(String label) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(label),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('မလုပ်ပါ'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('အတည်ပြုမည်'),
            ),
          ],
        ),
      ) ??
      false;
  Future<void> team([Data? command]) async {
    final result = await api('staff', command);
    staff = result['staff'];
    go('team', {}, 'settings');
  }

  Widget pin(String key, String label) => field(key, label, '', true, true);
  Widget password() => field('password', 'စကားဝှက်', '', false, true);
  List<Widget> accounts() {
    final localExists = boot['local'] == true, hasPin = boot['pin'] == true;
    switch (page) {
      case 'opening':
        return [
          if (busy)
            const Center(child: CircularProgressIndicator())
          else
            task('ပြန်ဖွင့်မည်', start),
        ];
      case 'welcome':
        return [
          heading('ဆိုင်စာရင်း စတင်ရန်'),
          const Text(
            'ရှိပြီးသား ဆိုင်အကောင့်ဖြင့် ဝင်ပါ၊ သို့မဟုတ် ဤဖုန်းပေါ်မှာ စာရင်းအသစ် စတင်ပါ။',
          ),
          if (localExists)
            task('ဤဖုန်းရှိ ဆိုင်စာရင်း ဖွင့်မည်', local)
          else
            button(
              'ဤဖုန်းပေါ် စာရင်းအသစ်',
              () => go('setup', {}, 'welcome'),
              Icons.phone_android,
            ),
          button(
            'ဆိုင်အကောင့်ဖြင့် ဝင်မည်',
            () => go('login', {}, 'welcome'),
            Icons.cloud_outlined,
            true,
          ),
        ];
      case 'unlock':
        return [
          card([
            heading('လုံခြုံရေးကုဒ်'),
            pin('pin', 'ကုဒ် • ဂဏန်း ၆–၁၀ လုံး'),
            task('ဝင်မည်', () async {
              require(await call('unlock', {'pin': latin(d['pin'])}), 'pin');
              await resume();
            }, Icons.lock_open),
          ]),
        ];
      case 'setup':
      case 'pin':
        final create = page == 'setup';
        return [
          heading(create ? 'ဤဖုန်းပေါ် ဆိုင်စာရင်း စတင်ရန်' : 'လုံခြုံရေးကုဒ်'),
          if (create)
            const Text('ဖုန်းပြောင်းမယ်ဆိုရင် မိတ္တူဖိုင် ထုတ်ထားပါ။'),
          card([
            if (hasPin) pin('old', 'လက်ရှိကုဒ်'),
            pin('pin', 'ကုဒ်အသစ် • ဂဏန်း ၆–၁၀ လုံး'),
            pin('again', 'ကုဒ်အသစ် ထပ်ထည့်ပါ'),
            task(create ? 'ဆိုင်စာရင်း စတင်မည်' : 'ကုဒ်သိမ်းမည်', () async {
              require(latin(d['pin']) == latin(d['again']), 'pin');
              await call('setPin', {
                'pin': latin(d['pin']),
                'old': latin(d['old']),
                'create': create,
              });
              boot = await call('boot');
              if (create) {
                await local();
              } else {
                go('settings');
              }
            }),
          ]),
        ];
      case 'login':
        return [
          heading('ဆိုင်အကောင့် ဝင်ရန်'),
          card([
            field('login', 'အီးမေးလ် / ဖုန်းနံပါတ်'),
            password(),
            task('အကောင့်ဝင်မည်', () async {
              final login = d['login'].trim();
              final a = <String, dynamic>{
                'login': login,
                'project': projectUrl,
              };
              final credentials = await tokens('password', {
                if (login.contains('@'))
                  'email': login
                else
                  'phone': latin(login).replaceAll(RegExp('[ -]'), ''),
                'password': d['password'],
              });
              a.addAll(credentials);
              final r = await api('state', null, a);
              a['user'] = r['user'];
              await call('storeSession', {'session': a});
              session = a;
              unawaited(registerDevice());
              state = r['state'];
              account = a['user'];
              if (d['subscribe'] == true && manager) {
                go('subscription', {}, 'settings');
              } else {
                go('home');
              }
            }),
          ]),
        ];
      case 'settings':
        return [
          heading('အကောင့်နှင့် ဆက်တင်'),
          if (manager) subscriptionLink('settings'),
          if (defaultTargetPlatform == TargetPlatform.android)
            button(
              'ပင်မစာမျက်နှာတွင် ဖြတ်လမ်းထည့်ရန်',
              () async {
                final ok = await homeShortcut(pin: true);
                if (mounted) {
                  toast(
                    ok
                        ? 'ဖြတ်လမ်းရှိပြီးသားဆိုလျှင် ပုံနှင့်အမည်ကို ပြင်ထားပါသည်။ မရှိသေးလျှင် ထည့်ရန် အတည်ပြုပေးပါ။'
                        : 'ဤဖုန်းတွင် ဖြတ်လမ်းထည့်၍ မရပါ။',
                  );
                }
              },
              Icons.add_to_home_screen,
              true,
            ),
          card([
            heading(account['shopName'] ?? 'ဖုန်းဆိုင်'),
            info(account['name'], manager ? 'ဆိုင်ရှင်' : 'ဝန်ထမ်း'),
            if (cloud) ...[
              info(
                'အသုံးပြုခွင့်',
                {
                  'free': 'အခမဲ့',
                  'trial': 'အစမ်းသုံး',
                  'subscription': 'အခပေး',
                }[account['plan']],
              ),
              if (account['until'] != null)
                info('နောက်ဆုံးသုံးနိုင်ရက်', dateLabel(account['until'])),
            ],
            Text(cloud ? 'ချိတ်ဆက်ထားသော ဆိုင်စာရင်း' : 'ဤဖုန်းပေါ်မှ စာရင်း'),
          ], lavender),
          button(
            'လုံခြုံရေးကုဒ်',
            () => go('pin', {}, 'settings'),
            Icons.key,
            true,
          ),
          if (manager) ...[
            if (allowed('backup'))
              button(
                'စာရင်းမိတ္တူ',
                () => go('export', {}, 'settings'),
                Icons.backup_outlined,
                true,
              ),
            button(
              'လုပ်ဆောင်မှု မှတ်တမ်း',
              () => go('audit', {}, 'settings'),
              Icons.history,
              true,
            ),
            if (cloud && allowed('team'))
              task('ဝန်ထမ်းများ', () => team(), Icons.group_outlined),
          ],
          if (cloud) ...[
            task('ဆိုင်စာရင်း ပြန်ယူမည်', () => refresh(true), Icons.sync),
            task('အကောင့်မှ ထွက်မည်', () async {
              await api('logout', {});
              await forget();
            }, Icons.logout),
          ] else
            button(
              'အွန်လိုင်း ဆိုင်အကောင့် ဝင်မည်',
              () => go('login', {}, 'settings'),
              Icons.cloud_outlined,
            ),
          if (defaultTargetPlatform == TargetPlatform.android)
            task(
              'ဗားရှင်းအသစ် စစ်မည်',
              () => updates._check(this, manual: true),
              Icons.system_update,
            ),
          if (hasPin)
            task('ယခု ပိတ်မည်', () => forget(true), Icons.lock_outline),
        ];
      case 'team':
        return [
          heading('ဝန်ထမ်း အကောင့်များ'),
          for (final u in staff)
            card([
              info(u['name'], u['login']),
              Text(u['enabled'] ? 'အသုံးပြုနိုင်' : 'ပိတ်ထား'),
              task(
                u['enabled'] ? 'အကောင့်ပိတ်မည်' : 'အကောင့်ပြန်ဖွင့်မည်',
                () async {
                  if (await confirm('အသုံးပြုခွင့် ပြောင်းမလား။')) {
                    await team({'id': u['id'], 'enabled': !u['enabled']});
                  }
                },
              ),
              button(
                'စကားဝှက်ပြောင်းမည်',
                () => go('reset', {'id': u['id'], 'name': u['name']}, 'team'),
                Icons.password,
                true,
              ),
            ]),
          card([
            heading('ဝန်ထမ်းအသစ်'),
            field('name', 'ဝန်ထမ်းအမည်'),
            field('login', 'အီးမေးလ် / ဖုန်းနံပါတ်'),
            password(),
            const Text('စကားဝှက် အနည်းဆုံး ၁၀ လုံး'),
            task('အကောင့် ဖွင့်မည်', () => team({...d, 'create': true})),
          ]),
        ];
      case 'reset':
        return [
          heading(d['name']),
          password(),
          task(
            'စကားဝှက်ပြောင်းမည်',
            () =>
                team({'reset': true, 'id': d['id'], 'password': d['password']}),
          ),
        ];
      case 'audit':
        return [
          heading('လုပ်ဆောင်မှု မှတ်တမ်း'),
          for (final x in list('audit').take(100))
            card([
              info(
                actions[x['type']] ?? 'မှတ်တမ်း',
                {
                      'income': 'အခြားဝင်ငွေ',
                      'capital': 'မတည်ရင်းနှီးငွေ',
                      'expense': 'အသုံးစရိတ်',
                    }[x['target']] ??
                    x['target'],
              ),
              info(
                x['byName'] ?? 'ဝန်ထမ်း',
                mm(
                  DateTime.parse(x['at'])
                      .toUtc()
                      .add(const Duration(minutes: 390))
                      .toString()
                      .substring(0, 16),
                ),
              ),
            ]),
        ];
      default:
        return [
          heading('စာရင်းမိတ္တူ'),
          task('စာရင်းအပြည့် မိတ္တူထုတ်မည်', () async {
            final Data b = cloud ? await api('backup') : await call('backup');
            b['state'] ??= empty();
            await call('export', {
              'format': 'json',
              'name': 'phone-shop-backup-$today.json',
              'content': jsonEncode(b),
            });
          }, Icons.download),
          task('အရောင်းစာရင်း ဇယားဖိုင်ထုတ်မည်', () async {
            String cell(dynamic value) {
              var s = '${value ?? ''}'.replaceAll('"', '""');
              if (RegExp(r'^[=+@\-\t\r]').hasMatch(s)) s = "'$s";
              return '"$s"';
            }

            final csv = [
              ['ဘောက်ချာ', 'ရက်စွဲ', 'ပစ္စည်း', 'ငွေပေးချေမှု', 'ပမာဏ (ကျပ်)'],
              for (final p in list('sales'))
                if (p['type'] != 'Buy-in')
                  [
                    p['id'],
                    p['date'],
                    p['title'],
                    payments[p['payment']],
                    p['amount'],
                  ],
            ].map((r) => r.map(cell).join(',')).join('\r\n');
            await call('export', {
              'format': 'csv',
              'name': 'phone-shop-sales-$today.csv',
              'content': '\uFEFF$csv',
            });
          }, Icons.table_chart_outlined),
          if (!cloud) task('မိတ္တူဖိုင်မှ ပြန်ယူမည်', restore, Icons.restore),
        ];
    }
  }

  Future<void> restore() async {
    final String? raw = await call('import');
    if (raw == null) return;
    final backup = readBackup(raw);
    if (!await confirm(
      'ဤဖုန်းရှိ လက်ရှိစာရင်းကို မိတ္တူဖိုင်ထဲက စာရင်းဖြင့် အစားထိုးမလား။',
    )) {
      return;
    }
    await call('save', {...backup, 'restore': true});
    state = backup['state'];
    go('home');
  }
}

Data readBackup(String raw) {
  try {
    final Data b = jsonDecode(raw), s = b['state'], photos = b['photos'];
    require(
      b['format'] == 'phone-shop-v1' &&
          s['schema'] == 1 &&
          s['version'] is int &&
          s['version'] >= 0,
    );
    for (final k in ['sale', 'stock', 'repair']) {
      require(s['sequences'][k] is int && s['sequences'][k] >= 0);
    }
    for (final k in buckets) {
      for (final row in rows(s, k)) {
        if (k == 'audit') {
          DateTime.parse(row['at']);
          continue;
        }
        require(row['title'] is String);
        if (k == 'products') {
          require(
            row['id'] is String &&
                row['price'] is int &&
                row['cost'] is int &&
                row['stock'] is int &&
                row['stock'] >= 0 &&
                row['limit'] is int,
          );
          continue;
        }
        require(row['date'] is String);
        if (k == 'jobs') {
          require(
            status.containsKey(row['status']) &&
                row['inspection'] is List &&
                row['inspection'].length == 8 &&
                row['parts'] is List &&
                row['charge'] is int,
          );
        } else if (k != 'movements') {
          require(row['amount'] is int);
        }
        if (k == 'sales' || k == 'jobs') {
          require(row['id'] is String && row['cost'] is int);
          for (final key in ['photo', 'deliveryPhoto']) {
            if (row[key] != null) require(photos.containsKey(row[key]));
          }
        }
      }
    }
    for (final e in photos.entries) {
      require(
        RegExp(r'^[a-z0-9-]{10,80}$').hasMatch(e.key) && validPhoto(e.value),
      );
      base64Decode(e.value.split(',').last);
    }
    totals(s, today, today);
    return b;
  } catch (_) {
    throw const ShopFailure('file');
  }
}
