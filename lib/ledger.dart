import 'dart:convert';
import 'dart:math';

import 'shop_services.dart';

typedef Data = Map<String, dynamic>;
const digits = '၀၁၂၃၄၅၆၇၈၉';
String mm(Object? x) =>
    '$x'.replaceAllMapped(RegExp('[0-9]'), (m) => digits[int.parse(m[0]!)]);
String latin(Object? x) => (x ?? '').toString().replaceAllMapped(
  RegExp('[၀-၉]'),
  (m) => digits.indexOf(m[0]!).toString(),
);
String money(Object? x) =>
    "${mm('${x ?? 0}'.replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[0]},'))} ကျပ်";
String get today => DateTime.now()
    .toUtc()
    .add(const Duration(minutes: 390))
    .toIso8601String()
    .substring(0, 10);
String dateLabel(dynamic x) =>
    mm((x ?? '').toString().split('-').reversed.join('/'));
String uid() {
  final r = Random.secure();
  return [8, 4, 4, 4, 12]
      .map(
        (n) => List.generate(n, (_) => r.nextInt(16).toRadixString(16)).join(),
      )
      .join('-');
}

const buckets = [
  'products',
  'jobs',
  'sales',
  'movements',
  'audit',
  'otherIncome',
  'expenses',
  'capital',
];
Data empty() => {
  'schema': 1,
  'version': 0,
  'sequences': {'stock': 0, 'repair': 0, 'sale': 0},
  for (final k in buckets) k: <dynamic>[],
};
const status = {
  'Pending': 'စောင့်ဆိုင်းဆဲ',
  'Repairing': 'ပြင်ဆင်နေဆဲ',
  'Waiting Parts': 'ပစ္စည်းစောင့်ဆဲ',
  'Completed': 'ပြင်ဆင်ပြီး',
  'Delivered': 'ပြန်အပ်ပြီး',
  'Cancel': 'ပယ်ဖျက်ထား',
};
const payments = {
  'Cash': 'ငွေသား',
  'KPay': 'ကေပေး',
  'WavePay': 'ဝေ့ဗ်ပေး',
  'Other': 'အခြား',
};
const devices = {'Phone': 'ဖုန်း', 'Part': 'အပိုပစ္စည်း'};
const inspections = [
  'မျက်နှာပြင်',
  'ထိတွေ့စနစ်',
  'ကင်မရာ',
  'စပီကာ',
  'အားသွင်းစနစ်',
  'ဘက်ထရီ',
  'မျက်နှာ / လက်ဗွေစနစ်',
  'ကိုယ်ထည် / နောက်မှန်',
];
const checks = ['မစစ်ရသေး', 'ကောင်း', 'ချို့ယွင်း', 'မပါဝင်'];
const grades = ['အသစ်', 'အဆင့် က', 'အဆင့် ခ', 'အဆင့် ဂ'];
const groups = [
  'မျက်နှာပြင်',
  'ဘက်ထရီ',
  'အားသွင်းပေါက် / ဖလက်စ်ကြိုး',
  'အိုင်စီ',
  'နောက်ဖုံး / နောက်မှန်',
  'ကြိုး / အားသွင်းခေါင်း',
  'ဖုန်းအိတ်',
  'အခြား',
];
const expenses = [
  'ဆိုင်လခ',
  'လျှပ်စစ်မီတာ',
  'အင်တာနက် / ဖုန်းဘေလ်',
  'ဝန်ထမ်းစရိတ်',
  'ပစ္စည်းသယ်ယူစရိတ်',
  'အထွေထွေ',
];
const owner = {
  'id': 'local-owner',
  'role': 'manager',
  'name': 'ဆိုင်ရှင်',
  'shopName': 'ဖုန်းဆိုင်',
};
void require(bool ok, [String code = 'invalid']) {
  if (!ok) throw ShopFailure(code);
}

int number(dynamic x, [int min = 0, int max = 1000000000000]) {
  final s = latin(x).trim();
  final n = int.tryParse(s.isEmpty ? '0' : s, radix: 10);
  require(n != null && n >= min && n <= max);
  return n!;
}

bool active(Data j) => !['Delivered', 'Cancel'].contains(j['status']);
bool low(Data p) => p['type'] == 'Part' && p['stock'] <= p['limit'];
List<Data> rows(Data s, String k) => (s[k] as List).cast<Data>();
Data find(Data s, String k, dynamic id) => rows(s, k).firstWhere(
  (x) => x['id'] == id,
  orElse: () => throw const ShopFailure('missing'),
);

class Ledger {
  Ledger(Data previous) : state = jsonDecode(jsonEncode(previous));
  final Data state;
  final photos = <String, String>{};
  String next(String k) {
    final prefix = {'sale': 'ရ', 'repair': 'ပ', 'stock': 'လ'}[k];
    final n = ++state['sequences'][k];
    return '$prefix-${mm(n.toString().padLeft(5, '0'))}';
  }

  void move(Data p, int qty, String note, String date) {
    final count = p['stock'] + qty;
    require(count >= 0, 'stock');
    require(p['type'] == 'Part' || count <= 1, 'serial');
    p['stock'] = count;
    p['revision']++;
    state['movements'].insert(0, {
      'product': p['id'],
      'title': p['title'],
      'quantity': qty,
      'note': note,
      'date': date,
    });
  }

  String apply(String type, Data d, [Data actor = owner]) {
    final manager = actor['role'] == 'manager';
    require(manager || actor['role'] == 'staff', 'forbidden');
    final now = today;
    final date = d['date'] ?? now;
    require(
      DateTime.tryParse(date)?.toIso8601String().substring(0, 10) == date &&
          date.compareTo(now) <= 0,
    );
    String text(String k, [int max = 120, bool needed = false]) {
      final s = (d[k] ?? '').toString().trim();
      require(s.length <= max && (!needed || s.isNotEmpty));
      return s;
    }

    String pick(String k, Iterable<String> opts) {
      final v = text(k);
      require(opts.contains(v));
      return v;
    }

    int numAt(String k) => number(d[k]);
    int qty() => number(d['qty'], 1, 999999);
    String proof() {
      final value = d['photo'];
      require(value is String && validPhoto(value), 'photo');
      final key = uid();
      photos[key] = value;
      return key;
    }

    Data product(String k) => find(state, 'products', d[k]);
    Data add(bool phone, int cost, int price, String note, String day) {
      final p = <String, dynamic>{
        'id': next('stock'),
        'revision': 0,
        'stock': 0,
        'type': phone ? 'Phone' : 'Part',
        'price': price,
        'cost': cost,
        'prepCost': 0,
        'limit': 0,
      };
      if (phone) {
        final serial = latin(text('imei', 65, true)).toUpperCase();
        require(
          !rows(state, 'products').any((x) => x['imei'] == serial),
          'serial',
        );
        final brand = text('brand', 48, true),
            model = text('model', 85, true),
            storage = text('storage', 55),
            color = text('color', 42),
            grade = pick('condition', grades);
        p.addAll({
          'brand': brand,
          'model': model,
          'storage': storage,
          'color': color,
          'condition': grade,
          'imei': serial,
          'prepCost': numAt('prepCost'),
          'title': '$brand $model',
          'note': [
            storage,
            color,
            grade,
          ].where((x) => x.isNotEmpty).join(' · '),
        });
      } else {
        p.addAll({
          'title': text('model', 110, true),
          'note': pick('note', groups),
          'limit': number(d['limit'], 0, 9999),
        });
      }
      state['products'].insert(0, p);
      move(p, phone ? 1 : qty(), note, day);
      return p;
    }

    String target;
    if (type == 'sale') {
      target = next('sale');
      final kind = pick('kind', [...devices.keys, 'Buy-in']);
      final common = {
        'customer': text('customer', 110),
        'phone': text('phone', 42),
        'payment': pick('payment', payments.keys),
        'warranty': text('warranty', 360),
        'createdBy': actor['id'],
        'date': now,
        'photo': proof(),
      };
      void record(Data p, String id, int count, int amount, Data extras) {
        state['sales'].insert(0, {
          ...common,
          'id': id,
          'product': p['id'],
          'title': p['title'] + (count > 1 ? ' × ${mm(count)}' : ''),
          'imei': p['imei'] ?? '',
          'qty': count,
          'amount': number(amount),
          'cost': number(count * (p['cost'] + p['prepCost'])),
          'type': p['type'],
          ...extras,
        });
      }

      if (kind == 'Buy-in') {
        require(manager, 'forbidden');
        final value = numAt('price'),
            diff = number(d['difference'], -1000000000000);
        final out = text('tradeProduct').isEmpty
            ? null
            : product('tradeProduct');
        final incoming = add(
          true,
          value,
          numAt('resalePrice'),
          'ဖုန်းဝယ်ယူမှု $target',
          now,
        );
        if (out != null) {
          require(out['type'] == 'Phone');
          final id = next('sale');
          move(out, -1, 'အလဲအထပ် $id', now);
          record(out, id, 1, value + diff, {'trade': target});
        } else {
          require(diff == 0);
        }
        record(incoming, target, 1, value, {
          'type': kind,
          'difference': diff,
          'tradeOut': out?['title'] ?? '',
          'cost': value,
        });
      } else {
        final p = product('product'), count = qty();
        require(kind == p['type'] && (kind == 'Part' || count == 1));
        move(p, -count, 'အရောင်း $target', now);
        record(
          p,
          target,
          count,
          count * (manager ? numAt('price') : p['price'] as int),
          {},
        );
      }
    } else if ([
      'repair',
      'repairWork',
      'repairStatus',
      'delivery',
    ].contains(type)) {
      final fresh = type == 'repair';
      target = fresh ? next('repair') : text('id');
      final j = fresh
          ? <String, dynamic>{
              'id': target,
              'revision': 0,
              'parts': [],
              'cost': 0,
              'customer': text('customer', 110, true),
              'phone': text('phone', 42, true),
              'title': text('model', 100, true),
              'imei': text('imei', 65),
              'note': text('issue', 700, true),
              'date': date,
              'createdBy': actor['id'],
              'photo': proof(),
              'status': pick('status', status.keys.take(4)),
              'inspection': List.generate(8, (i) => pick('check$i', checks)),
            }
          : find(state, 'jobs', target);
      if (fresh) {
        state['jobs'].insert(0, j);
      } else {
        require(j['revision'] == d['revision'], 'conflict');
        require(active(j), 'closed');
      }
      if (type == 'repairStatus') {
        j['status'] = pick('status', [
          ...status.keys.take(4),
          if (manager) 'Cancel',
        ]);
        if (j['status'] == 'Cancel' && d['returnParts'] == true) {
          for (final part in j['parts']) {
            move(
              find(state, 'products', part['part']),
              part['qty'],
              'ပြန်သွင်းမှု $target',
              now,
            );
          }
          j['partsReturned'] = true;
          j['cost'] = 0;
        }
      } else if (type == 'delivery') {
        j.addAll({
          'deliveryPhoto': proof(),
          'charge': numAt('price'),
          'payment': pick('payment', payments.keys),
          'warranty': text('warranty', 360),
          'status': 'Delivered',
          'delivered': now,
        });
      } else {
        if (text('part').isNotEmpty) {
          final p = product('part'), count = qty();
          require(p['type'] == 'Part');
          move(p, -count, 'ပြင်ဆင်မှု $target', now);
          final cost = count * p['cost'];
          j['cost'] = number(j['cost'] + cost);
          j['parts'].add({
            'part': p['id'],
            'title': p['title'],
            'qty': count,
            'cost': cost,
            'date': now,
          });
        }
        j['labor'] = numAt('labor');
        j['charge'] = numAt('price');
        if (!fresh) j['repairNote'] = text('repairNote', 600);
      }
      j['revision']++;
    } else {
      require(manager, 'forbidden');
      final note = text('noteText', 280);
      if (type == 'cash') {
        target = pick('kind', ['expense', 'income', 'capital']);
        final category = target == 'expense'
            ? pick('category', expenses)
            : text('category', 100);
        state[{
              'expense': 'expenses',
              'income': 'otherIncome',
              'capital': 'capital',
            }[target]]
            .insert(0, {
              'title': category.isNotEmpty
                  ? category
                  : target == 'income'
                  ? 'အခြားဝင်ငွေ'
                  : 'မတည်ရင်းနှီးငွေ',
              'amount': number(d['price'], 1),
              'date': date,
              'note': text('note', 400),
              'createdBy': actor['id'],
            });
      } else if (type == 'stockNew') {
        target = add(
          pick('type', devices.keys) == 'Phone',
          numAt('cost'),
          numAt('price'),
          note.isEmpty ? 'ပစ္စည်းအသစ်' : note,
          date,
        )['id'];
      } else {
        final p = product('product');
        target = p['id'];
        require(p['revision'] == d['revision'], 'conflict');
        final part = p['type'] == 'Part';
        if (type == 'stockPrice') {
          p.addAll({
            'cost': numAt('cost'),
            'price': numAt('price'),
            'prepCost': part ? 0 : numAt('prepCost'),
            'limit': part ? number(d['limit'], 0, 9999) : 0,
          });
          p['revision']++;
        } else {
          require(type == 'stockMove');
          final count = qty(),
              incoming = pick('direction', ['in', 'out']) == 'in';
          if (incoming && part && text('unitCost').isNotEmpty) {
            p['cost'] =
                ((p['stock'] * p['cost'] + count * numAt('unitCost')) /
                        (p['stock'] + count))
                    .round();
          }
          move(
            p,
            incoming ? count : -count,
            note.isEmpty ? 'လက်ကျန် ပြင်ဆင်ခြင်း' : note,
            date,
          );
        }
      }
    }
    state['version']++;
    state['audit'].insert(0, {
      'version': state['version'],
      'type': type,
      'target': target,
      'by': actor['id'],
      'byName': actor['name'],
      'at': DateTime.now().toUtc().toIso8601String(),
    });
    return target;
  }
}

bool validPhoto(String v) =>
    v.length <= 420000 &&
    RegExp(r'^data:image/jpeg;base64,[A-Za-z0-9+/=]+$').hasMatch(v);
Data totals(Data s, String start, String end) {
  bool within(String date) =>
      date.compareTo(start) >= 0 && date.compareTo(end) <= 0;
  int sum(Iterable<Data> list, String field) =>
      list.fold(0, (a, b) => a + (b[field] as int));
  int cash(String key) =>
      sum(rows(s, key).where((x) => within(x['date'])), 'amount');
  final sales = rows(
    s,
    'sales',
  ).where((x) => x['type'] != 'Buy-in' && within(x['date']));
  final jobs = rows(s, 'jobs').where(
    (x) => x['status'] == 'Delivered' && within(x['delivered'] ?? x['date']),
  );
  final sold = sum(sales, 'amount'),
      repair = sum(jobs, 'charge'),
      cost = sum([...sales, ...jobs], 'cost'),
      other = cash('otherIncome'),
      expense = cash('expenses');
  final gross = sold + repair - cost;
  return {
    'ဝင်ငွေ': sold + repair + other,
    'အသုံးစရိတ်': expense,
    'ဖုန်းနှင့် ပစ္စည်း ရောင်းရငွေ': sold,
    'ပြင်ဆင်ရငွေ': repair,
    'အခြားဝင်ငွေ': other,
    'ရောင်း/သုံးပြီး အရင်း': cost,
    'ရောင်း / ပြင် အမြတ်': gross,
    'အသားတင်အမြတ်': gross - expense,
    'လက်ရှိပစ္စည်း လက်ကျန်တန်ဖိုး': rows(s, 'products').fold<int>(
      0,
      (a, p) => a + (p['stock'] * (p['cost'] + (p['prepCost'] ?? 0)) as int),
    ),
    'မတည်ရင်းနှီးငွေ': cash('capital'),
  };
}
