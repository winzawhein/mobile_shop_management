part of 'main.dart';

const plans = {'free': 'အခမဲ့', 'trial': 'အစမ်းသုံး', 'subscription': 'အခပေး'};
const modules = {
  'sales': 'အရောင်းနှင့် အလဲအထပ် တင်ခွင့်',
  'repairs': 'ပြင်ဆင်မှု လက်ခံ၊ ပြင်၊ ပြန်အပ်ခွင့်',
  'stock': 'လက်ကျန်နှင့် ဈေးနှုန်း ပြင်ခွင့်',
  'cash': 'ငွေစာရင်းသစ် တင်ခွင့်',
  'team': 'ဝန်ထမ်း စီမံခွင့်',
  'backup': 'မိတ္တူ ထုတ်ခွင့်',
};
const tones = [
  0xff392457,
  0xff1556aa,
  0xff006454,
  0xff97355c,
  0xff993e12,
  0xff243649,
];
const defaults = {
  'name': 'FAST FIX',
  'logo': '',
  'theme': 0,
  'radius': 16,
  'notice': '',
};

class Branding extends StatefulWidget {
  final Data config;
  const Branding(this.config, {super.key});
  @override
  State<Branding> createState() => _Branding();
}

class _Branding extends State<Branding> {
  late final Data v = {...defaults, ...?widget.config['settings'] as Data?};
  late final name = TextEditingController(text: v['name']);
  late final notice = TextEditingController(text: v['notice']);
  String warning = '';
  bool reading = false;
  @override
  void dispose() {
    name.dispose();
    notice.dispose();
    super.dispose();
  }

  Future<void> choose() async {
    setState(() {
      warning = '';
      reading = true;
    });
    try {
      final f = await openFile(
        acceptedTypeGroups: [
          const XTypeGroup(
            label: 'PNG / JPEG',
            extensions: ['png', 'jpg', 'jpeg'],
          ),
        ],
      );
      if (f == null) return;
      if (await f.length() > 5000000) throw const FormatException();
      final bytes = await f.readAsBytes();
      final decoder = img.findDecoderForData(bytes);
      if (decoder is! img.JpegDecoder && decoder is! img.PngDecoder) {
        throw const FormatException();
      }
      final meta = decoder!.startDecode(bytes);
      if (meta == null || meta.width * meta.height > 16000000) {
        throw const FormatException();
      }
      final source = img.bakeOrientation(decoder.decodeFrame(0)!);
      for (final side in [512, 320, 192]) {
        final wide = source.width >= source.height;
        final resized = img.copyResize(
          source,
          width: wide ? side : null,
          height: wide ? null : side,
        );
        final value = base64Encode(img.encodePng(resized));
        if (value.length <= 240000) {
          v['logo'] = value;
          return;
        }
      }
      throw const FormatException();
    } catch (_) {
      warning = '၅ မီဂါဘိုက်အောက် PNG / JPEG ပုံအသစ် ရွေးပါ။';
    } finally {
      if (mounted) setState(() => reading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = Color(tones[v['theme']]);
    final radius = BorderRadius.circular((v['radius'] as int).toDouble());
    return AlertDialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.all(12),
      scrollable: true,
      title: text('အက်ပ်ပုံစံ • ဆိုင်အားလုံး', 19),
      content: SizedBox(
        width: 520,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 13,
          children: [
            Container(
              decoration: BoxDecoration(
                color: Color.lerp(Colors.white, color, .06),
                borderRadius: radius,
              ),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 10,
                children: [
                  Row(
                    children: [
                      if (v['logo'] != '')
                        Image.memory(
                          base64Decode(v['logo']),
                          height: 45,
                          width: 70,
                        )
                      else if (name.text == 'FAST FIX')
                        brand(),
                      if (v['logo'] != '' || name.text != 'FAST FIX')
                        Expanded(child: text(name.text, 17, color)),
                    ],
                  ),
                  if (notice.text.isNotEmpty) text(notice.text, 13),
                  Container(
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: radius,
                    ),
                    padding: const EdgeInsets.all(15),
                    child: text('ယနေ့ ဝင်ငွေ    •    ၀ ကျပ်', 16, Colors.white),
                  ),
                ],
              ),
            ),
            TextField(
              controller: name,
              maxLength: 44,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'အက်ပ်အမည်'),
            ),
            Wrap(
              children: [
                OutlinedButton.icon(
                  onPressed: reading ? null : choose,
                  icon: const Icon(Icons.add_photo_alternate_outlined),
                  label: const Text('လိုဂို ရွေးရန်'),
                ),
                if (v['logo'] != '')
                  TextButton(
                    onPressed: () => setState(() => v['logo'] = ''),
                    child: const Text('ပုံဖယ်ရန်'),
                  ),
              ],
            ),
            if (warning != '') text(warning, 12, colors[3]),
            text('အရောင်', 13, muted),
            Wrap(
              spacing: 7,
              runSpacing: 6,
              children: [
                for (final (i, t) in tones.indexed)
                  IconButton.filled(
                    style: IconButton.styleFrom(backgroundColor: Color(t)),
                    tooltip: [
                      'ခရမ်း',
                      'အပြာ',
                      'အစိမ်း',
                      'ပန်း',
                      'လိမ္မော်',
                      'မီးခိုး',
                    ][i],
                    onPressed: () => setState(() => v['theme'] = i),
                    icon: Icon(
                      v['theme'] == i ? Icons.check : Icons.circle_outlined,
                      color: Colors.white,
                    ),
                  ),
              ],
            ),
            text("ထောင့်ဝိုင်း အချင်းဝက်  •  ${mm(v['radius'])}", 13),
            Slider(
              value: (v['radius'] as int).toDouble(),
              min: 0,
              max: 32,
              divisions: 32,
              onChanged: (x) => setState(() => v['radius'] = x.round()),
            ),
            TextField(
              controller: notice,
              onChanged: (_) => setState(() {}),
              maxLength: 180,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'ပင်မစာမျက်နှာ ကြေညာချက်',
              ),
            ),
            text(
              'အမည်၊ ပုံနှင့် ကြေညာချက်ကို လူတိုင်း မြင်နိုင်ပါသည်။ ကိုယ်ရေးအချက်အလက် မထည့်ပါနှင့်။',
              12,
              muted,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => setState(() {
            v.addAll(defaults);
            name.text = 'FAST FIX';
            notice.clear();
          }),
          child: const Text('မူလပုံစံ'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('ပိတ်ရန်'),
        ),
        FilledButton(
          onPressed: reading || name.text.trim().isEmpty
              ? null
              : () => Navigator.pop(context, <String, dynamic>{
                  'action': 'appearance',
                  'version': widget.config['version'],
                  'settings': {
                    ...v,
                    'name': name.text.trim(),
                    'notice': notice.text.trim(),
                  },
                }),
          child: const Text('ဆိုင်အားလုံးတွင် သုံးမည်'),
        ),
      ],
    );
  }
}

class Permissions extends StatefulWidget {
  final Data shop;
  const Permissions(this.shop, {super.key});
  @override
  State<Permissions> createState() => _Permissions();
}

class _Permissions extends State<Permissions> {
  late final s = widget.shop;
  late final flags = <String, bool>{
    for (final k in modules.keys) k: s['features']?[k] != false,
  };
  void save(Data action) => Navigator.pop(context, <String, dynamic>{
    'id': s['id'],
    'version': s['admin_version'],
    ...action,
  });
  @override
  Widget build(BuildContext context) => AlertDialog(
    insetPadding: const EdgeInsets.all(14),
    backgroundColor: Colors.white,
    scrollable: true,
    title: text(s['name'], 18),
    content: SizedBox(
      width: 510,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          text('အကောင့်တစ်ခုချင်းစီ', 16),
          for (final m in s['ff_members'])
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: text(m['name']),
              subtitle: Text(
                "${m['login']}\n${m['role'] == 'manager' ? 'ဆိုင်ရှင်' : 'ဝန်ထမ်း'} · ${m['admin_blocked'] == true
                    ? 'စနစ်မှ ပိတ်ထား'
                    : m['enabled'] == false
                    ? 'ဆိုင်မှ ပိတ်ထား'
                    : 'ဖွင့်ထား'}",
              ),
              trailing: m['self'] == true
                  ? const Icon(Icons.shield_outlined)
                  : TextButton(
                      onPressed: () async {
                        final blocked = m['admin_blocked'] != true;
                        final yes = await showDialog<bool>(
                          context: context,
                          builder: (c) => AlertDialog(
                            title: text(m['login']),
                            content: Text(
                              blocked
                                  ? 'အကောင့်ပိတ်မလား။'
                                  : 'စနစ်မှ ပိတ်ထားခြင်းကို ဖယ်မလား။',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(c),
                                child: const Text('မလုပ်ပါ'),
                              ),
                              FilledButton(
                                onPressed: () => Navigator.pop(c, true),
                                child: const Text('အတည်ပြုမည်'),
                              ),
                            ],
                          ),
                        );
                        if (yes == true && mounted) {
                          save({
                            'action': 'member',
                            'member': m['id'],
                            'blocked': blocked,
                          });
                        }
                      },
                      child: Text(
                        m['admin_blocked'] == true ? 'ဖွင့်ရန်' : 'ပိတ်ရန်',
                      ),
                    ),
            ),
          const Divider(),
          text('ဆိုင်တစ်ခုလုံး၏ လုပ်ဆောင်ခွင့်', 16),
          text(
            'အကောင့်တစ်ခုချင်း ပြောင်းလဲမှုကို သီးခြားအတည်ပြုပါ။ အောက်ပါခွင့်များအတွက် သိမ်းမည်ကို နှိပ်ပါ။',
            12,
            muted,
          ),
          for (final e in modules.entries)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: text(e.value, 13),
              value: flags[e.key]!,
              onChanged: (x) => setState(() => flags[e.key] = x),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('မလုပ်တော့ပါ'),
      ),
      FilledButton(
        onPressed: () => save({'action': 'features', 'features': flags}),
        child: const Text('သိမ်းမည်'),
      ),
    ],
  );
}
