part of 'main.dart';

String compress(String data) {
  final original = img.decodeImage(base64Decode(data));
  if (original == null) throw const ShopFailure('photo');
  final source = img.bakeOrientation(original);
  for (final side in [1280, 960, 720, 480]) {
    final wide = source.width >= source.height;
    final scaled = source.width <= side && source.height <= side
        ? source
        : img.copyResize(
            source,
            width: wide ? side : null,
            height: wide ? null : side,
          );
    final bytes = img.encodeJpg(scaled, quality: 78);
    if (bytes.length <= 314900) {
      return 'data:image/jpeg;base64,${base64Encode(bytes)}';
    }
  }
  throw const ShopFailure('photo');
}

Widget picture(String uri) => Image.memory(
  base64Decode(uri.split(',').last),
  height: 210,
  fit: BoxFit.contain,
  errorBuilder: (_, e, s) => const Text('ပုံဖွင့်မရပါ။'),
);

extension _Forms on _Shop {
  Future<void> attach(bool camera) async {
    final String? raw = await call('pickPhoto', {'camera': camera});
    if (raw != null) {
      final v = await compute(compress, raw);
      draw(() => d['photo'] = v);
    }
  }

  Widget proof() => card([
    heading('အထောက်အထား ဓာတ်ပုံ • မဖြစ်မနေ', 14),
    if (d['photo'] != null) picture(d['photo']),
    pair(
      task('ဓာတ်ပုံရိုက်', () => attach(true), Icons.photo_camera_outlined),
      task('ပုံရွေးရန်', () => attach(false), Icons.photo_library_outlined),
    ),
  ], lavender);
  Widget amount(String key, String label, [dynamic value = '']) =>
      field(key, label, value, true);
  List<Widget> phone() => [
    pair(field('brand', 'အမှတ်တံဆိပ်'), field('model', 'မော်ဒယ်')),
    field('storage', 'သိုလှောင်မှု / မှတ်ဉာဏ်'),
    field('color', 'အရောင်'),
    field('imei', 'စက်နံပါတ် / အမှတ်စဉ်'),
    select('condition', 'ပစ္စည်းအခြေအနေ', options(grades)),
  ];
  Map<String, String> stockOptions([String? type]) => {
    '': 'မရွေးရသေး',
    for (final p in products)
      if (type == null || (p['type'] == type && p['stock'] > 0))
        p['id']: '${p['title']} · ${p['imei'] ?? p['id']} (${mm(p['stock'])})',
  };
  Widget payment() => card([
    heading('ငွေပေးချေမှု', 15),
    chips('payment', payments),
    field('warranty', 'အာမခံ / မှတ်ချက်', '', false, false, 2),
  ]);
  Widget save([bool photo = false]) => button(
    photo ? 'ဘောက်ချာတင်မည်' : 'သိမ်းမည်',
    pending != null || (photo && d['photo'] == null)
        ? null
        : () => run(() => submit()),
    Icons.check_circle_outline,
  );
  List<Widget> forms() {
    if (page == 'sale') {
      d['kind'] ??= 'Phone';
      d['qty'] ??= 1;
      if (d['kind'] != 'Buy-in' && !d.containsKey('product')) {
        final first = products
            .where((p) => p['type'] == d['kind'] && p['stock'] > 0)
            .firstOrNull;
        d['product'] = first?['id'] ?? '';
        d['price'] = first?['price'] ?? '';
      }
      final buy = d['kind'] == 'Buy-in';
      return [
        heading(buy ? 'ဝယ်ယူ / အလဲအထပ်' : 'အရောင်းဘောက်ချာ'),
        chips('kind', kinds, (v) {
          d = {'kind': v};
          generation++;
        }),
        card([
          heading('ပစ္စည်းနှင့် ဈေးနှုန်း', 15),
          if (buy) ...[
            ...phone(),
            amount('price', 'ဝယ်ယူတန်ဖိုး'),
            amount('resalePrice', 'ပြန်ရောင်းဈေး'),
            select('tradeProduct', 'လဲလှယ်ပေးလိုက်သော ဖုန်း', {
              ...stockOptions('Phone'),
              '': 'သီးသန့် ဝယ်ယူမှု',
            }),
            amount('difference', 'လဲလှယ်ကွာခြားငွေ (+/−)', 0),
          ] else ...[
            select('product', 'ပစ္စည်း', stockOptions(d['kind']), (v) {
              d['price'] = v.isEmpty ? '' : find(state, 'products', v)['price'];
            }),
            if (manager)
              amount('price', 'ရောင်းဈေး (ကျပ်)')
            else
              info('ရောင်းဈေး', money(d['price'])),
            if (d['kind'] == 'Part') amount('qty', 'အရေအတွက်', 1),
          ],
          field('customer', 'အမည်'),
          field('phone', 'ဖုန်းနံပါတ်'),
        ]),
        payment(),
        proof(),
        save(true),
      ];
    }
    if (page == 'cash') {
      return [
        heading(actions[page]!),
        chips('kind', {
          'expense': 'အသုံးစရိတ်',
          'income': 'အခြားဝင်ငွေ',
          'capital': 'မတည်ရင်းနှီးငွေ',
        }, (_) => d.remove('category')),
        card([
          if (d['kind'] == 'expense')
            select('category', 'အမျိုးအစား', options(expenses))
          else
            field('category', 'အမည်'),
          amount('price', 'ပမာဏ (ကျပ်)'),
          date('date', 'ရက်စွဲ'),
          field('note', 'မှတ်ချက်'),
        ]),
        save(),
      ];
    }
    if (page.startsWith('stock')) {
      final fresh = page == 'stockNew', move = page == 'stockMove';
      d['type'] ??= 'Phone';
      final part = d['type'] == 'Part';
      return [
        heading('လက်ကျန်စာရင်း'),
        Wrap(
          spacing: 6,
          children: [
            for (final k in ['stockNew', 'stockMove', 'stockPrice'])
              ChoiceChip(
                showCheckmark: false,
                label: Text(actions[k]!),
                selected: page == k,
                onSelected: (_) => go(k, {}, 'products'),
              ),
          ],
        ),
        card([
          if (fresh) ...[
            chips('type', devices, (v) {
              d = {'type': v};
              generation++;
            }),
            if (part) ...[
              field('model', 'ပစ္စည်းအမည်'),
              select('note', 'ပစ္စည်းအုပ်စု', options(groups)),
              amount('qty', 'အရေအတွက်', 1),
            ] else
              ...phone(),
          ] else
            select('product', 'ပစ္စည်း', stockOptions(), chooseProduct),
          if (move) ...[
            chips('direction', {'in': 'အဝင်', 'out': 'အထွက်'}),
            amount('qty', 'အရေအတွက်', 1),
            if (part && d['direction'] == 'in')
              amount('unitCost', 'ထပ်ဝင် တစ်ခုအရင်းဈေး'),
          ] else ...[
            pair(amount('cost', 'အရင်းဈေး'), amount('price', 'ရောင်းဈေး')),
            if (part)
              amount('limit', 'အနည်းဆုံး လက်ကျန်', 2)
            else
              amount('prepCost', 'ပြင်ဆင်ကုန်ကျစရိတ်', 0),
          ],
          if (fresh || move) ...[
            date('date', 'ရက်စွဲ'),
            field('noteText', 'မှတ်ချက်'),
          ],
        ]),
        save(),
      ];
    }
    final fresh = page == 'repair';
    final step = d['step'] ??= 0;
    return [
      heading(actions[page]!),
      if (!fresh)
        heading('${d['id']} · ${find(state, 'jobs', d['id'])['title']}', 15),
      if (page == 'delivery') ...[
        amount('price', 'ပေးချေငွေ (ကျပ်)'),
        payment(),
        proof(),
        save(true),
      ] else if (page == 'repairStatus') ...[
        select('status', 'အခြေအနေ', {
          for (final k in [...status.keys.take(4), if (manager) 'Cancel'])
            k: status[k]!,
        }),
        if (d['status'] == 'Cancel')
          CheckboxListTile(
            value: d['returnParts'] == true,
            onChanged: (v) => draw(() => d['returnParts'] = v),
            title: const Text('သုံးခဲ့သော ပစ္စည်းများ ပြန်သွင်းမည်'),
          ),
        save(),
      ] else ...[
        if (fresh)
          Row(
            children: [
              for (final (i, label) in [
                'အပ်နှံသူ',
                'စစ်ဆေးချက်',
                'ပြင်ဆင်ရန်',
              ].indexed)
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: i == step ? plum : lavender,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${mm(i + 1)} $label',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: i == step ? Colors.white : plum,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        if (fresh && step == 0)
          card([
            field('customer', 'အပ်နှံသူအမည်'),
            field('phone', 'ဆက်သွယ်ရန် ဖုန်းနံပါတ်'),
            field('model', 'ဖုန်းမော်ဒယ်'),
            field('imei', 'စက်နံပါတ် / အမှတ်စဉ်'),
            date('date', 'အပ်နှံရက်'),
          ])
        else if (fresh && step == 1)
          card([
            for (final (i, label) in inspections.indexed)
              select('check$i', label, options(checks)),
          ])
        else
          card([
            if (fresh) ...[
              field('issue', 'တွေ့ရသော ပြဿနာ', '', false, false, 3),
              select(
                'status',
                'လက်ရှိ အခြေအနေ',
                Map.fromEntries(status.entries.take(4)),
              ),
            ],
            select('part', 'အသုံးပြုပြီးသော အပိုပစ္စည်း', {
              ...stockOptions('Part'),
              '': 'မသုံးပါ',
            }),
            if (d['part'] != '') amount('qty', 'သုံးခဲ့သည့် အရေအတွက်', 1),
            amount('labor', 'ဝန်ဆောင်ခ (ကျပ်)', 0),
            amount('price', 'စုစုပေါင်း (ကျပ်)'),
            if (!fresh)
              field(
                'repairNote',
                'လုပ်ဆောင်ခဲ့မှု မှတ်ချက်',
                '',
                false,
                false,
                3,
              ),
          ]),
        if (fresh && step < 2)
          button('ရှေ့သို့', () {
            if (step == 0 &&
                [
                  'customer',
                  'phone',
                  'model',
                ].any((k) => d[k].trim().isEmpty)) {
              toast(errors['invalid']!);
              return;
            }
            draw(() => d['step'] = step + 1);
          }, Icons.arrow_forward)
        else ...[
          if (fresh) proof(),
          save(fresh),
        ],
        if (fresh && step > 0)
          button('နောက်သို့', back, Icons.arrow_back, true),
      ],
    ];
  }

  void chooseProduct(String id) {
    if (id.isEmpty) {
      d = {};
      return;
    }
    final p = find(state, 'products', id);
    d = {
      'product': id,
      for (final k in [
        'type',
        'revision',
        'price',
        'cost',
        'prepCost',
        'limit',
      ])
        k: p[k],
    };
  }
}
