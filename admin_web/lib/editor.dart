part of 'main.dart';

class Editor extends StatefulWidget {
  const Editor(this.today, this.shop, this.toggle, {super.key});
  final String today;
  final Data? shop;
  final bool toggle;
  @override
  State<Editor> createState() => _Editor();
}

class _Editor extends State<Editor> {
  final form = GlobalKey<FormState>();
  final values = <String, String>{};
  bool obscure = true;
  late String? until;
  late String plan;
  late final DateTime today;
  @override
  void initState() {
    super.initState();
    today = DateTime.parse(widget.today);
    plan = widget.shop?['plan'] ?? 'subscription';
    until = widget.shop == null
        ? iso(today.add(const Duration(days: 29)))
        : widget.shop!['valid_until'];
  }

  Widget field(String key, String label) {
    final password = key == 'password';
    return TextFormField(
      obscureText: password && obscure,
      autocorrect: false,
      enableSuggestions: !password,
      decoration: InputDecoration(
        labelText: label,
        suffixIcon: password
            ? IconButton(
                icon: Icon(
                  obscure
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
                onPressed: () => setState(() => obscure = !obscure),
              )
            : null,
      ),
      validator: (value) {
        final s = value ?? '';
        if (s.trim().isEmpty) return 'ဖြည့်ရန် လိုအပ်ပါသည်။';
        if (password && s.length < 10) return 'အနည်းဆုံး ၁၀ လုံး ထည့်ပါ။';
        if (key == 'email' &&
            !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(s.trim())) {
          return 'အီးမေးလ် ပြန်စစ်ပါ။';
        }
        return null;
      },
      onSaved: (s) => values[key] = s!,
    );
  }

  Future<void> choose() async {
    final initial = until == null ? today : DateTime.parse(until!);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(today) ? today : initial,
      firstDate: today,
      lastDate: DateTime(2200),
      initialEntryMode: DatePickerEntryMode.calendarOnly,
    );
    if (picked != null) setState(() => until = iso(picked));
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.shop, create = s == null, toggle = widget.toggle;
    final closing = toggle && s!['enabled'] == true;
    final title = create
        ? 'ဆိုင်အကောင့်အသစ်'
        : toggle
        ? (closing ? 'ဆိုင်ပိတ်မည်' : 'ဆိုင်ပြန်ဖွင့်မည်')
        : 'သက်တမ်း သတ်မှတ်ရန်';
    return AlertDialog(
      insetPadding: const EdgeInsets.all(16),
      backgroundColor: Colors.white,
      title: text(title, 20),
      scrollable: true,
      content: SizedBox(
        width: 450,
        child: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 15,
            children: [
              if (create) ...[
                field('shop', 'ဆိုင်အမည်'),
                field('owner', 'ဆိုင်ရှင်အမည်'),
                field('email', 'ဆိုင်ရှင် အီးမေးလ်'),
                field('password', 'စကားဝှက် • အနည်းဆုံး ၁၀ လုံး'),
              ] else ...[
                text(s['name'], 17),
                text(manager(s)['login'] ?? '', 13, muted),
              ],
              if (toggle)
                text(
                  closing
                      ? 'ဆိုင်ရှင်နှင့် ဝန်ထမ်းများ အွန်လိုင်းစာရင်း သုံးခွင့် ရပ်သွားပါမည်။ ဆိုင်စာရင်းများ ဆက်ရှိပါမည်။'
                      : until != null && until!.compareTo(widget.today) < 0
                      ? 'သက်တမ်းကုန်နေပါသည်။ ပြန်ဖွင့်ပြီး သက်တမ်းပါ တိုးပေးပါ။'
                      : 'အွန်လိုင်း အသုံးပြုခွင့် ပြန်ပေးပါမည်။',
                )
              else ...[
                text('အသုံးပြုမည့် အစီအစဉ်', 14),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final e in plans.entries)
                      ChoiceChip(
                        label: Text(e.value),
                        selected: plan == e.key,
                        onSelected: (_) => setState(() {
                          if (plan == e.key) return;
                          plan = e.key;
                          until = plan == 'free'
                              ? null
                              : iso(
                                  today.add(
                                    Duration(days: plan == 'trial' ? 6 : 29),
                                  ),
                                );
                        }),
                      ),
                  ],
                ),
                if (plan == 'free')
                  text('အခမဲ့ • သက်တမ်း အကန့်အသတ်မရှိ', 13, muted)
                else ...[
                  text('နောက်ဆုံးသုံးနိုင်ရက် • ရန်ကုန်အချိန်', 13, muted),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final days in [7, 30, 90, 365])
                        ActionChip(
                          label: Text('${mm(days)} ရက်'),
                          onPressed: () => setState(() {
                            final old = s?['valid_until'];
                            final start =
                                old != null && old.compareTo(widget.today) >= 0
                                ? DateTime.parse(
                                    old,
                                  ).add(const Duration(days: 1))
                                : today;
                            until = iso(start.add(Duration(days: days - 1)));
                          }),
                        ),
                    ],
                  ),
                  OutlinedButton.icon(
                    onPressed: choose,
                    icon: const Icon(Icons.calendar_today_outlined, size: 18),
                    label: Text(date(until)),
                  ),
                ],
                if (!create)
                  text(
                    'သက်တမ်းကျန်ပါက လက်ရှိသက်တမ်းအဆုံးမှ ရက်ထပ်ပေါင်းပါမည်။ ပိတ်ထားသောဆိုင်ကို သီးခြားပြန်ဖွင့်ပေးပါ။',
                    12,
                    muted,
                  ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('မလုပ်တော့ပါ'),
        ),
        FilledButton(
          style: closing
              ? FilledButton.styleFrom(backgroundColor: colors[3])
              : null,
          onPressed: () {
            if (!form.currentState!.validate()) return;
            form.currentState!.save();
            Navigator.pop(context, <String, dynamic>{
              'action': create
                  ? 'create'
                  : toggle
                  ? 'toggle'
                  : 'expiry',
              ...values,
              if (!create) ...{'id': s['id'], 'version': s['admin_version']},
              if (toggle)
                'enabled': !s!['enabled']
              else ...{
                'until': until,
                'plan': plan,
              },
            });
          },
          child: Text(toggle ? title : 'သိမ်းမည်'),
        ),
      ],
    );
  }
}
