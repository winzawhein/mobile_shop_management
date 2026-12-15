part of 'main.dart';

String numbers(String raw) => raw.trim().replaceAllMapped(
  RegExp('[၀-၉]'),
  (m) => digits.indexOf(m[0]!).toString(),
);
String fee(dynamic v) => "${mm(v)} ကျပ်";
String channel(String key) => key == 'KPay' ? 'ကေပေး' : 'ဝေ့ဗ်ပေး';

class BillingEditor extends StatefulWidget {
  const BillingEditor(this.billing, {super.key});
  final Data billing;
  @override
  State<BillingEditor> createState() => _BillingEditor();
}

class _BillingEditor extends State<BillingEditor> {
  final form = GlobalKey<FormState>();
  late final prices = {
    for (final day in ['30', '90', '365'])
      day: "${widget.billing['prices']?[day] ?? 0}",
  };
  late final accounts = <Data>[
    for (final m in widget.billing['accounts'] ?? []) Data.of(m),
  ];
  String error = '';
  void save() {
    if (!form.currentState!.validate()) return;
    final ids = <String>{};
    final wallets = <Data>[];
    for (final m in accounts) {
      final phone = numbers(m['phone']).replaceAll(RegExp('[ -]'), '');
      if (!ids.add("${m['method']}-$phone")) {
        setState(() => error = 'အကောင့်နံပါတ် ထပ်နေပါသည်။');
        return;
      }
      wallets.add({
        'name': m['name'].trim(),
        'phone': phone,
        'method': m['method'],
      });
    }
    Navigator.pop(context, <String, dynamic>{
      'action': 'billing',
      'version': widget.billing['version'],
      'prices': {
        for (final e in prices.entries)
          e.key: int.parse(numbers(e.value).replaceAll(',', '')),
      },
      'accounts': wallets,
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: Colors.white,
    scrollable: true,
    insetPadding: const EdgeInsets.all(12),
    title: text('ဈေးနှုန်းနှင့် ငွေလက်ခံအကောင့်', 18),
    content: SizedBox(
      width: 520,
      child: Form(
        key: form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 14,
          children: [
            text(
              'ဆိုင်အားလုံးအတွက် သက်တမ်းအလိုက် စုစုပေါင်းကျသင့်ငွေကို ကျပ်ဖြင့် ထည့်ပါ။ ၀ ထားလျှင် ထိုအစီအစဉ်ကို မပြပါ။',
              13,
              muted,
            ),
            for (final day in prices.keys)
              TextFormField(
                key: ValueKey(day),
                initialValue: prices[day],
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: '${mm(day)} ရက်',
                  suffixText: 'ကျပ်',
                ),
                onChanged: (s) => prices[day] = s,
                validator: (value) {
                  final s = numbers(value ?? '').replaceAll(',', '');
                  if (!RegExp(r'^\d+$').hasMatch(s) ||
                      (int.tryParse(s) ?? 2000000000) > 1000000000) {
                    return 'ကျပ်ငွေပမာဏ ပြန်စစ်ပါ။';
                  }
                  return null;
                },
              ),
            const Divider(),
            text('ငွေလက်ခံအကောင့်များ', 16),
            if (accounts.isEmpty)
              text(
                'အကောင့်မရှိလျှင် ဆိုင်ရှင်များ ငွေလွှဲတောင်းဆို၍ မရပါ။',
                13,
                colors[3],
              ),
            for (final m in accounts)
              KeyedSubtree(
                key: ObjectKey(m),
                child: panel(
                  Column(
                    spacing: 12,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: text(channel(m['method']), 15, violet),
                          ),
                          IconButton(
                            tooltip: 'အကောင့်ဖယ်ရန်',
                            onPressed: () => setState(() => accounts.remove(m)),
                            icon: const Icon(Icons.delete_outline),
                          ),
                        ],
                      ),
                      TextFormField(
                        initialValue: m['name'],
                        decoration: const InputDecoration(
                          labelText: 'အကောင့်ပိုင်ရှင်အမည်',
                        ),
                        onChanged: (v) => m['name'] = v,
                        validator: (v) =>
                            v == null || v.trim().isEmpty || v.length > 80
                            ? 'အမည် ပြန်စစ်ပါ။'
                            : null,
                      ),
                      TextFormField(
                        initialValue: m['phone'],
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'ငွေလက်ခံ ဖုန်းနံပါတ်',
                        ),
                        onChanged: (v) => m['phone'] = v,
                        validator: (v) =>
                            RegExp(r'^\+?[0-9]{7,15}$').hasMatch(
                              numbers(v ?? '').replaceAll(RegExp('[ -]'), ''),
                            )
                            ? null
                            : 'ဖုန်းနံပါတ် ပြန်စစ်ပါ။',
                      ),
                    ],
                  ),
                  pad: 12,
                  color: paper,
                ),
              ),
            if (accounts.length < 12)
              Wrap(
                spacing: 8,
                children: [
                  for (final method in ['KPay', 'WavePay'])
                    OutlinedButton.icon(
                      icon: const Icon(Icons.add),
                      label: Text(channel(method)),
                      onPressed: () => setState(
                        () => accounts.add({
                          'name': '',
                          'phone': '',
                          'method': method,
                        }),
                      ),
                    ),
                ],
              ),
            text(
              'သိမ်းပြီးလျှင် အွန်လိုင်းဆိုင်ရှင်များကို ပြသပါမည်။ နံပါတ်နှင့် အမည် မှန်ကန်ကြောင်း စစ်ဆေးပါ။',
              12,
              muted,
            ),
            if (error != '') text(error, 13, colors[3]),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('မလုပ်တော့ပါ'),
      ),
      FilledButton(onPressed: save, child: const Text('သိမ်းမည်')),
    ],
  );
}

class TransferImage extends StatefulWidget {
  const TransferImage(this.api, this.shop, this.ticket, {super.key});
  final AdminApi api;
  final String shop, ticket;
  @override
  State<TransferImage> createState() => _TransferImage();
}

class _TransferImage extends State<TransferImage> {
  late final proof = widget.api.send({
    'action': 'proof',
    'id': widget.shop,
    'ticket': widget.ticket,
  });
  @override
  Widget build(BuildContext context) => AlertDialog(
    insetPadding: const EdgeInsets.all(12),
    title: text('ငွေလွှဲအထောက်အထား', 17),
    content: SizedBox(
      width: 550,
      height: MediaQuery.sizeOf(context).height * .65,
      child: FutureBuilder<Data>(
        future: proof,
        builder: (_, snap) {
          if (snap.hasError) {
            return const Center(child: Text('ပုံဖွင့်မရပါ။ ပြန်စမ်းကြည့်ပါ။'));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          return InteractiveViewer(
            maxScale: 6,
            child: Image.memory(
              base64Decode(snap.data!['jpeg']),
              fit: BoxFit.contain,
            ),
          );
        },
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('ပိတ်ရန်'),
      ),
    ],
  );
}
