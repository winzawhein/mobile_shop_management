part of 'main.dart';

extension _Screens on _Shop {
  Widget _quickActions() {
    final style = FilledButtonTheme.of(context).style!.copyWith(
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      ),
    );
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: FilledButton.icon(
              style: style,
              onPressed: () => go('repair', {}, 'jobs'),
              icon: const Icon(Icons.build_outlined, size: 19),
              label: Text(actions['repair']!, textAlign: TextAlign.center),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: OutlinedButton.icon(
              style: style,
              onPressed: () => go('sale', {}, 'sales'),
              icon: const Icon(Icons.shopping_bag_outlined, size: 19),
              label: const Text('အရောင်းတင်မည်', textAlign: TextAlign.center),
            ),
          ),
        ],
      ),
    );
  }

  Widget record(String k, Data p) {
    final job = k == 'jobs', stock = k == 'products';
    final tail = job
        ? status[p['status']]!
        : stock
        ? '${mm(p['stock'])} ခု'
        : money(p['amount']);
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(corner(16)),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12),
        leading: CircleAvatar(
          backgroundColor: stock && low(p) ? gold : lavender,
          child: Icon(
            job
                ? Icons.build_outlined
                : stock
                ? Icons.inventory_2_outlined
                : Icons.shopping_bag_outlined,
            size: 19,
          ),
        ),
        title: Text(p['title'], maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          "${p['id']} · ${p['note'] ?? payments[p['payment']] ?? ''}",
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 11),
        ),
        trailing: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 105),
          child: Text(
            tail,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: plum,
            ),
          ),
        ),
        onTap: () => detail(k, p['id']),
      ),
    );
  }

  Widget section(String title, String target, [Data? draft]) => Row(
    children: [
      Expanded(child: heading(title, 15)),
      TextButton(
        onPressed: () => go(target, draft),
        child: const Text('အားလုံး ›'),
      ),
    ],
  );
  List<Widget> homeScreen() {
    final jobs = list('jobs').where(active), alerts = products.where(low);
    final t = manager ? totals(state, today, today) : {};
    return [
      info(
        manager ? 'ဆိုင်ရှင် မြင်ကွင်း' : 'ဝန်ထမ်း မြင်ကွင်း',
        dateLabel(today),
      ),
      if (manager) subscriptionLink('home'),
      if ((appearance.value['notice'] ?? '') != '')
        card([Text(appearance.value['notice'])], lavender),
      heading('ယနေ့ ဆိုင်အခြေအနေ', 22),
      Container(
        padding: const EdgeInsets.all(21),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(corner(24)),
          gradient: LinearGradient(
            colors: [plum, Color.lerp(plum, Colors.white, .25)!],
            end: Alignment.bottomRight,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            Row(
              children: [
                Icon(
                  manager
                      ? Icons.account_balance_wallet_outlined
                      : Icons.build_outlined,
                  color: gold,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    manager ? 'ယနေ့ ဝင်ငွေ' : 'ဆောင်ရွက်နေသော ပြင်ဆင်မှု',
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              ],
            ),
            Text(
              manager ? money(t['ဝင်ငွေ']) : '${mm(jobs.length)} လုံး',
              style: const TextStyle(
                fontSize: 26,
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              manager
                  ? '↗  ခန့်မှန်းအမြတ် ${money(t['အသားတင်အမြတ်'])}'
                  : 'ဖုန်းပြင်ဆင်မှု မှတ်တမ်းများ',
              style: const TextStyle(color: gold),
            ),
          ],
        ),
      ),
      pair(
        card([
          Text(manager ? 'ယနေ့ ထွက်ငွေ' : 'ယနေ့ အရောင်း'),
          heading(
            manager
                ? money(t['အသုံးစရိတ်'])
                : mm(list('sales').where((s) => s['date'] == today).length),
            15,
          ),
        ]),
        card([
          const Text('လက်ကျန်နည်း'),
          heading('${mm(alerts.length)} မျိုး', 15),
        ], gold),
      ),
      heading('စာရင်းအသစ်', 16),
      if (allowed('sales') && allowed('repairs'))
        _quickActions()
      else if (allowed('sales'))
        button('အရောင်းတင်မည်', () => go('sale', {}, 'sales'))
      else if (allowed('repairs'))
        button(actions['repair']!, () => go('repair', {}, 'jobs'))
      else
        const Text('စာရင်းအသစ်တင်ခွင့် ပိတ်ထားပါသည်။'),
      section('လုပ်ဆောင်ဆဲ ပြင်ဆင်မှု · ${mm(jobs.length)}', 'jobs'),
      if (jobs.isEmpty) blank,
      for (final j in jobs.take(3)) record('jobs', j),
      section('လက်ကျန်နည်းသော ပစ္စည်း', 'products', {'filter': 'low'}),
      if (alerts.isEmpty) blank,
      for (final p in alerts) record('products', p),
    ];
  }

  Widget get blank => card([const Center(child: Text('မှတ်တမ်း မရှိသေးပါ။'))]);
  List<Widget> browse() {
    final key = page;
    final filter = d['filter'] ?? 'all';
    final query = latin(d['query']).trim().toLowerCase();
    final found = <Widget>[];
    for (final k in key == 'search' ? ['jobs', 'sales', 'products'] : [key]) {
      for (final p in list(k)) {
        if (filter != 'all' &&
            (filter == 'low'
                ? !low(p)
                : filter != (p['status'] ?? p['type']))) {
          continue;
        }
        if (![
          for (final f in [
            'title',
            'note',
            'customer',
            'id',
            'phone',
            'imei',
            'date',
            'delivered',
          ])
            p[f],
          dateLabel(p['date']),
          dateLabel(p['delivered']),
        ].any((v) => latin(v).toLowerCase().contains(query))) {
          continue;
        }
        found.add(record(k, p));
      }
    }
    return [
      heading(
        {
          'sales': 'အရောင်းအဝယ်',
          'jobs': 'ပြင်ဆင်မှုများ',
          'products': 'လက်ကျန်စာရင်း',
          'search': 'ရှာဖွေရန်',
        }[key]!,
      ),
      if (key == 'sales' && allowed('sales')) ...[
        button('အရောင်းသစ်', () => go('sale', {}, key), Icons.add),
        Wrap(
          spacing: 8,
          children: [
            for (final k in kinds.keys.skip(1))
              ActionChip(
                label: Text(kinds[k]!),
                onPressed: () => go('sale', {'kind': k}, key),
              ),
          ],
        ),
      ],
      if (key == 'jobs' && allowed('repairs'))
        button(actions['repair']!, () => go('repair', {}, key), Icons.add),
      if (key == 'products' && manager && allowed('stock'))
        button('ပစ္စည်းအဝင် / အထွက်', () => go('stockNew', {}, key), Icons.add),
      field('query', 'အမည်၊ မော်ဒယ်၊ စက်နံပါတ်၊ ဘောက်ချာ၊ ရက်စွဲ'),
      if (key != 'search')
        chips('filter', {
          'all': 'အားလုံး',
          if (key == 'jobs')
            ...status
          else if (key == 'sales')
            ...kinds
          else ...{
            ...devices,
            'low': 'လက်ကျန်နည်း',
          },
        }),
      if (found.isEmpty) blank,
      ...found,
      if (key == 'products') ...[
        heading('ပစ္စည်းအဝင် / အထွက်', 16),
        for (final m in list('movements').take(100))
          card([
            info(
              m['title'],
              '${m['quantity'] > 0 ? '+' : ''}${mm(m['quantity'])}',
            ),
            Text("${dateLabel(m['date'])} · ${m['note']}"),
          ]),
      ],
    ];
  }

  List<Widget> reports() {
    final tab = d['tab'];
    final start = tab == 'month'
        ? '${today.substring(0, 7)}-01'
        : tab == 'custom'
        ? d['start'] ?? today
        : today;
    final end = tab == 'custom' ? d['end'] ?? today : today;
    final t = totals(state, start, end);
    final entries = [
      for (final k in ['expenses', 'otherIncome', 'capital'])
        for (final e in list(k))
          if (e['date'].compareTo(start) >= 0 && e['date'].compareTo(end) <= 0)
            {...e, 'sign': k == 'expenses' ? '−' : '+'},
    ]..sort((a, b) => b['date'].compareTo(a['date']));
    return [
      heading('ငွေစာရင်းချုပ်'),
      if (allowed('cash'))
        button(actions['cash']!, () => go('cash', {}, 'reports'), Icons.add),
      chips('tab', {'day': 'ယနေ့', 'month': 'ဒီလ', 'custom': 'ရက်စွဲရွေး'}),
      if (tab == 'custom') ...[date('start', 'စရက်'), date('end', 'ဆုံးရက်')],
      if (start.compareTo(end) > 0)
        const Text('ရက်စွဲ ပြန်ရွေးပါ။')
      else ...[
        card([
          const Text('အသားတင်အမြတ်'),
          heading(money(t['အသားတင်အမြတ်']), 23),
        ], lavender),
        card([
          for (final entry in t.entries) info(entry.key, money(entry.value)),
        ]),
        heading('ကာလအတွင်း ငွေစာရင်းမှတ်တမ်းများ', 15),
        for (final e in entries.take(100))
          card([
            info(e['title'], '${e['sign']}${money(e['amount'])}'),
            Text("${dateLabel(e['date'])} · ${e['note']}"),
          ]),
      ],
    ];
  }

  List<Widget> details() {
    final p = item,
        k = d['bucket'],
        job = k == 'jobs',
        buy = p['type'] == 'Buy-in';
    final total = job ? p['charge'] : p['amount'];
    return [
      heading(p['title']),
      Text(p['id']),
      if (k == 'products') ...[
        card([
          info('အမျိုးအစား', devices[p['type']]),
          info('အသေးစိတ်', p['note']),
          info('စက်နံပါတ်', p['imei']),
          info('လက်ကျန်', mm(p['stock'])),
          info('ရောင်းဈေး', money(p['price'])),
          if (manager) ...[
            info('အရင်းဈေး', money(p['cost'])),
            info('ပြင်ဆင်ကုန်ကျစရိတ်', money(p['prepCost'])),
            info('အနည်းဆုံး လက်ကျန်', mm(p['limit'])),
          ],
        ]),
        if (manager && allowed('stock'))
          for (final type in ['stockMove', 'stockPrice'])
            button(actions[type]!, () {
              go(type, {}, 'products');
              chooseProduct(p['id']);
            }),
      ] else ...[
        card([
          info(
            'ဖောက်သည်',
            p['customer'] == '' ? 'ဆိုင်လာဝယ်သူ' : p['customer'],
          ),
          info('ဖုန်းနံပါတ်', p['phone']),
          info('ရက်စွဲ', dateLabel(p['date'])),
          info('စက်နံပါတ်', p['imei']),
          if (job) ...[
            info('ပြဿနာ', p['note']),
            info('အခြေအနေ', status[p['status']]),
            info('ဝန်ဆောင်ခ', money(p['labor'])),
            for (final part in p['parts'])
              info(
                'သုံးခဲ့သည့် ပစ္စည်း',
                "${part['title']} × ${mm(part['qty'])}",
              ),
            info('လုပ်ဆောင်ခဲ့မှု', p['repairNote']),
            if (p['delivered'] != null)
              info('ပြန်အပ်ရက်', dateLabel(p['delivered'])),
          ],
          info('ငွေပေးချေမှု', payments[p['payment']]),
          info('အာမခံ / မှတ်ချက်', p['warranty']),
          info(buy ? 'ဝယ်ယူတန်ဖိုး' : 'စုစုပေါင်း', money(total)),
          if (buy) ...[
            info('လဲလှယ်ကွာခြားငွေ', money(p['difference'])),
            info('လဲလှယ်ပေးလိုက်သော ဖုန်း', p['tradeOut']),
          ] else if (manager) ...[
            info('အရင်း', money(p['cost'])),
            info('အမြတ်', money(total - p['cost'])),
          ],
        ]),
        if (job && active(p) && allowed('repairs'))
          for (final a in ['repairWork', 'repairStatus', 'delivery'])
            button(
              actions[a]!,
              () => go(a, {
                'id': p['id'],
                'revision': p['revision'],
                'status': p['status'],
                'price': p['charge'],
                'labor': p['labor'],
                'repairNote': p['repairNote'] ?? '',
              }, 'detail'),
              Icons.edit_outlined,
              a != 'delivery',
            ),
        for (final key in ['photo', 'deliveryPhoto'])
          if (p[key] != null) ...[
            task(
              key == 'deliveryPhoto'
                  ? 'ပြန်အပ်စဉ် ဓာတ်ပုံ'
                  : job
                  ? 'လက်ခံစဉ် ဓာတ်ပုံ'
                  : 'အရောင်း အထောက်အထား',
              () async {
                final v = cloud
                    ? (await api('photo/${p[key]}'))['photo']
                    : await call('photo', {'id': p[key]});
                draw(() => d[key] = v);
              },
              Icons.photo_outlined,
            ),
            if (d[key] != null) InteractiveViewer(child: picture(d[key])),
          ],
        if (job)
          card([
            heading('ဖုန်းလက်ခံစဉ် စစ်ဆေးချက်', 15),
            for (final (i, label) in inspections.indexed)
              info(label, p['inspection'][i]),
          ]),
        if (!buy)
          button(
            'ဘောက်ချာ ပုံနှိပ် / ဖိုင်သိမ်း',
            () => go('receipt', {'id': p['id'], 'bucket': k}, 'detail'),
            Icons.receipt_long,
          ),
      ],
    ];
  }

  List<Widget> voucher() {
    final p = item;
    return [
      RepaintBoundary(
        key: receipt,
        child: ColoredBox(
          color: Colors.white,
          child: card([
            logo(56),
            heading(account['shopName'] ?? 'ဖုန်းဆိုင်'),
            info('ဘောက်ချာနံပါတ်', p['id']),
            info('ရက်စွဲ', dateLabel(p['delivered'] ?? p['date'])),
            info(
              'ဖောက်သည်',
              p['customer'] == '' ? 'ဆိုင်လာဝယ်သူ' : p['customer'],
            ),
            info('ဖုန်း / ပစ္စည်း', p['title']),
            info('စက်နံပါတ်', p['imei']),
            info('စုစုပေါင်း', money(p['charge'] ?? p['amount'])),
            info('ငွေပေးချေမှု', payments[p['payment']]),
            info(
              'အာမခံ / မှတ်ချက်',
              p['warranty'] == null || p['warranty'] == ''
                  ? p['note']
                  : p['warranty'],
            ),
          ]),
        ),
      ),
      task('ဘောက်ချာ ပုံသိမ်းမည်', () => output(false), Icons.image_outlined),
      task('ပုံနှိပ် / ဖိုင်သိမ်း', () => output(true), Icons.print_outlined),
    ];
  }

  Future<void> output(bool print) async {
    final boundary =
        receipt.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2.5);
    final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!
        .buffer
        .asUint8List();
    image.dispose();
    if (print) {
      await const MethodChannel('fast_fix/upgrade')
          .invokeMethod('print', bytes);
    } else {
      await call('export', {
        'name': 'fast-fix-${latin(item['id']).split('-').last}-$today.png',
        'format': 'png',
        'content': base64Encode(bytes),
      });
    }
  }
}
