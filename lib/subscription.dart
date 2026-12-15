part of 'main.dart';

extension _Subscription on _Shop {
  bool get expired => account['expired'] == true;
  bool get waiting => account['renewal']?['status'] == 'pending';
  String get planLabel => expired
      ? 'သက်တမ်းကုန်'
      : const {
              'free': 'အခမဲ့',
              'trial': 'အစမ်းသုံး',
              'subscription': 'အခပေး',
            }[account['plan']] ??
            'အခမဲ့';
  String get subscribeLabel => waiting
      ? 'အတည်ပြုချက် စောင့်နေသည်'
      : account['plan'] == 'subscription'
      ? 'သက်တမ်းတိုးမည်'
      : 'အခပေးအစီအစဉ် ဝင်မည်';
  Widget subscriptionLink(String from) => Material(
    color: lavender,
    borderRadius: BorderRadius.circular(corner(15)),
    child: ListTile(
      leading: Icon(Icons.workspace_premium_outlined, color: plum),
      title: heading(subscribeLabel, 14),
      subtitle: Text(
        cloud
            ? '$planLabel${account['until'] == null ? '' : '  ·  ${dateLabel(account['until'])}'}'
            : 'အွန်လိုင်းဆိုင်အတွက်',
        style: const TextStyle(fontSize: 12),
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => go('subscription', {}, from),
    ),
  );
  List<Widget> subscriptionScreen() {
    if (!cloud) {
      return [
        heading('အခပေးအစီအစဉ်'),
        card([
          const Text(
            'အွန်လိုင်းဆိုင်အတွက် အစီအစဉ် တောင်းဆိုရန် ဆိုင်ရှင်အကောင့်ဖြင့် ဝင်ပါ။ ဤဖုန်းရှိ စာရင်းများ သီးခြားကျန်ရှိပါမည်။',
          ),
          button(
            'ဆိုင်အကောင့် ဝင်မည်',
            () => go('login', {'subscribe': true}, 'settings'),
            Icons.login,
          ),
        ]),
      ];
    }
    final request = account['renewal'];

    final ticket = request?['id'];
    return [
      heading('အသုံးပြုခွင့် အစီအစဉ်'),
      card([
        heading(account['shopName'] ?? 'FAST FIX'),
        info('လက်ရှိအစီအစဉ်', planLabel),
        if (account['until'] != null)
          info('နောက်ဆုံးသုံးနိုင်ရက်', dateLabel(account['until'])),
      ], lavender),
      if (expired)
        const Text(
          'သက်တမ်းကုန်နေပါသည်။ သက်တမ်းပြန်တိုးပြီးလျှင် ဆိုင်စာရင်းကို ဆက်သုံးနိုင်ပါမည်။',
        ),
      if (waiting)
        card([
          heading('အတည်ပြုချက် စောင့်နေသည်', 16),
          info('တောင်းဆိုသည့်ရက်', dateLabel(request['date'])),
          info('သက်တမ်း', '${mm(request['days'])} ရက်'),
          if (request['account'] != null) ...[
            info('လွှဲငွေ', money(request['amount'])),
            info(
              walletName(request['account']['method']),
              request['account']['phone'],
            ),
            info('လက်ခံသူ', request['account']['name']),
            const Text(
              'ငွေလွှဲပုံ တင်ပြီးပါပြီ။ စီမံသူ အတည်ပြုပြီးလျှင် သက်တမ်းတိုးပါမည်။',
            ),
          ] else
            const Text(
              'ဤတောင်းဆိုချက်တွင် ပုံမပါပါ။ ပြန်ရုပ်သိမ်းပြီး ငွေလွှဲပုံဖြင့် ထပ်တင်ပါ။ ငွေထပ်မလွှဲပါနှင့်။',
            ),
          task('တောင်းဆိုချက် ပြန်ရုပ်သိမ်းမည်', () async {
            if (!await confirm('တောင်းဆိုချက်ကို ပြန်ရုပ်သိမ်းမလား။')) return;
            final r = await api('renewal', {
              'action': 'withdraw',
              'ticket': ticket,
            });
            draw(() => account['renewal'] = r['renewal']);
          }),
        ])
      else ...[
        if (request?['status'] == 'rejected')
          card([
            const Text(
              'ယခင်တောင်းဆိုချက်ကို လက်မခံခဲ့ပါ။ စနစ်အုပ်ချုပ်သူနှင့် ဆက်သွယ်ပါ။',
            ),
          ], gold),
        if (request?['status'] == 'approved' &&
            !expired &&
            account['plan'] == 'subscription')
          const Text('ယခင်တောင်းဆိုချက် အတည်ပြုပြီးပါပြီ။'),
        ...paymentSteps(),
      ],
      button(
        'အခြေအနေ ပြန်စစ်မည်',
        () => run(() => refresh(true)),
        Icons.refresh,
        true,
      ),
      if (expired)
        task('အကောင့်မှ ထွက်မည်', () async {
          await api('logout', {});
          await forget();
        }, Icons.logout),
    ];
  }

  String walletName(String method) => method == 'KPay' ? 'ကေပေး' : 'ဝေ့ဗ်ပေး';

  List<Widget> paymentSteps() {
    final Data? config = account['billing'];
    final wallets = (config?['accounts'] as List? ?? []).cast<Data>();
    final options = [
      for (final n in [30, 90, 365])
        if ((config?['prices']?['$n'] ?? 0) > 0) n,
    ];
    if (options.isEmpty || wallets.isEmpty) {
      return [
        card([
          const Text(
            'ဈေးနှုန်းနှင့် ငွေလက်ခံအကောင့် သတ်မှတ်ပြီးမှ ငွေလွှဲနိုင်ပါမည်။',
          ),
        ]),
      ];
    }
    final version = config!['version'];
    final int days = options.contains(d['days']) ? d['days'] : options.first;
    final int selected = d['billingVersion'] == version ? d['wallet'] ?? 0 : 0;
    final receiver = wallets[selected];
    final amount = money(config['prices']['$days']);
    final String? photo = d['transfer'];
    final changed = photo != null && version != d['billingVersion'];
    void reset() {
      d.remove('transfer');
      d['billingVersion'] = version;
      d['wallet'] = selected;
    }

    return [
      card([
        heading('၁။ သက်တမ်း ရွေးချယ်ပါ', 16),
        for (final n in options)
          ChoiceChip(
            selected: n == days,
            label: Text('${mm(n)} ရက်  •  ${money(config['prices']['$n'])}'),
            onSelected: (_) {
              if (n != days) {
                draw(() {
                  reset();
                  d['days'] = n;
                });
              }
            },
          ),
      ]),
      card([
        heading('၂။ ငွေလွှဲရန် အကောင့်ရွေးပါ', 16),
        if (wallets.length > 1)
          Wrap(
            spacing: 6,
            children: [
              for (final (i, w) in wallets.indexed)
                ChoiceChip(
                  label: Text("${walletName(w['method'])} • ${w['phone']}"),
                  selected: i == selected,
                  onSelected: (_) {
                    if (i != selected) {
                      draw(() {
                        reset();
                        d['wallet'] = i;
                      });
                    }
                  },
                ),
            ],
          ),
        info('ငွေပေးချေမှု', walletName(receiver['method'])),
        info('လက်ခံသူ', receiver['name']),
        info('ဖုန်းနံပါတ်', receiver['phone']),
        button(
          'ဖုန်းနံပါတ် ကူးယူမည်',
          () async {
            await Clipboard.setData(ClipboardData(text: receiver['phone']));
            toast('ဖုန်းနံပါတ် ကူးယူပြီးပါပြီ။');
          },
          Icons.copy,
          true,
        ),
        info('လွှဲရမည့်ငွေ', amount),
      ], lavender),
      card([
        heading('၃။ ငွေလွှဲပုံ ပူးတွဲပါ', 16),
        const Text(
          'လွှဲငွေ၊ လက်ခံသူနှင့် ငွေလွှဲအမှတ် မြင်ရသော ပုံကို ရွေးပါ။ လျှို့ဝှက်ကုဒ် မပါစေပါနှင့်။',
        ),
        if (changed) Text(errors['billing_changed']!),
        if (photo != null) picture(photo),
        task(photo == null ? 'ငွေလွှဲပုံ ရွေးမည်' : 'ပုံပြန်ရွေးမည်', () async {
          final String? image = await call('transferPhoto');
          if (image != null) {
            draw(() {
              reset();
              d['days'] = days;
              d['transfer'] = image;
            });
          }
        }, Icons.photo_library_outlined),
        if (photo != null)
          TextButton(
            onPressed: () => draw(reset),
            child: const Text('ပုံဖယ်မည်'),
          ),
      ]),
      button(
        'အခပေးအစီအစဉ် တောင်းဆိုမည်',
        photo == null || changed
            ? null
            : () => run(() async {
                if (!await confirm(
                  '${mm(days)} ရက် • $amount အတွက် ငွေလွှဲပုံကို စီမံသူထံ တင်မလား။',
                )) {
                  return;
                }
                final r = await api('renewal', {
                  'action': 'request',
                  'days': days,
                  'wallet': selected,
                  'config': version,
                  'photo': photo,
                });
                draw(() {
                  d.remove('transfer');
                  account['renewal'] = r['renewal'];
                });
              }),
        Icons.send_outlined,
      ),
    ];
  }
}
