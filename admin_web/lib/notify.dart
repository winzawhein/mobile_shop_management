part of 'main.dart';

extension _PushDashboard on _Dashboard {
  Future<void> composeNotice() async {
    String? target;
    String title = '', message = '';
    final recipients = {
      'all': 'အားလုံး • အက်ပ်သုံးသူတိုင်း',
      for (final shop in shops)
        if (shop['enabled'] == true)
          shop['id'] as String: shop['name'] as String,
    };
    final approved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, change) {
          final valid =
              target != null &&
              title.trim().isNotEmpty &&
              message.trim().isNotEmpty;
          return AlertDialog(
            scrollable: true,
            title: const Text('အသိပေးစာ ပို့ရန်'),
            content: SizedBox(
              width: 440,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'လက်ခံမည့်သူ'),
                    items: recipients.entries
                        .map(
                          (e) => DropdownMenuItem(
                            value: e.key,
                            child: Text(
                              e.value,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => change(() => target = v),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    maxLength: 80,
                    decoration: const InputDecoration(labelText: 'ခေါင်းစဉ်'),
                    onChanged: (v) => change(() => title = v),
                  ),
                  TextField(
                    minLines: 3,
                    maxLines: 6,
                    maxLength: 500,
                    decoration: const InputDecoration(labelText: 'အသိပေးစာ'),
                    onChanged: (v) => change(() => message = v),
                  ),
                  const Text(
                    'ဖုန်းမျက်နှာပြင်ပေါ်တွင် ပေါ်နိုင်သဖြင့် လျှို့ဝှက်အချက်အလက် မထည့်ပါနှင့်။',
                    style: TextStyle(fontSize: 13),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('ပယ်ဖျက်မည်'),
              ),
              FilledButton.icon(
                icon: const Icon(Icons.send_outlined),
                label: const Text('ပို့မည်'),
                onPressed: !valid
                    ? null
                    : () async {
                        final yes = await showDialog<bool>(
                          context: ctx,
                          builder: (c) => AlertDialog(
                            scrollable: true,
                            title: Text('${recipients[target]} သို့ ပို့မလား။'),
                            content: Text(
                              '${title.trim()}\n\n${message.trim()}',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(c, false),
                                child: const Text('ပြန်ပြင်မည်'),
                              ),
                              FilledButton(
                                onPressed: () => Navigator.pop(c, true),
                                child: const Text('အတည်ပြုပို့မည်'),
                              ),
                            ],
                          ),
                        );
                        if (yes == true && ctx.mounted) {
                          Navigator.pop(ctx, true);
                        }
                      },
              ),
            ],
          );
        },
      ),
    );
    if (approved != true || !mounted) return;
    await run(() async {
      final result = await api.send({
        'action': 'notify',
        'shop': target,
        'title': title.trim(),
        'message': message.trim(),
      });
      if (!mounted) return;
      final status = target == 'all'
          ? 'အားလုံးအတွက် အသိပေးစာကို Firebase လက်ခံပြီးပါပြီ။'
          : 'ဖုန်း ${result["total"]} လုံးအနက် ${result["accepted"]} လုံးအတွက် Firebase လက်ခံပြီးပါပြီ။';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(status)));
    });
  }
}
