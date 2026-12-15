import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_shop/ledger.dart' hide find;
import 'package:mobile_shop/main.dart';
import 'package:mobile_shop/shop_services.dart';

const photo = 'data:image/jpeg;base64,/9j/2Q==';
Data part = {
  'type': 'Part',
  'model': 'LCD',
  'note': groups.first,
  'price': '၂၀၀',
  'cost': 100,
  'qty': 5,
  'limit': 2,
};
Data phone = {
  'type': 'Phone',
  'brand': 'Apple',
  'model': '12',
  'condition': grades.first,
  'imei': 'AA',
  'cost': 400,
  'price': 800,
  'prepCost': 20,
};
Data job = {
  'model': 'Test',
  'customer': 'A',
  'phone': '09',
  'issue': 'LCD',
  'status': 'Pending',
  'price': 500,
  'labor': 50,
  'photo': photo,
  for (int i = 0; i < 8; i++) 'check$i': checks[0],
};

class FakeShop implements ShopServices {
  FakeShop(this.data, {this.cloud = false});
  final Data data;
  final bool cloud;
  @override
  Future<Object?> run(String op, Data input) async => switch (op) {
    'boot' => {
      'mode': cloud ? 'cloud' : 'local',
      'local': !cloud,
      'pin': false,
    },
    'session' => {
      'project': projectUrl,
      'expires': 4102444800,
      'user': {'role': 'staff', 'name': 'Staff', 'shopName': 'FAST FIX'},
    },
    'network' => {
      'status': 200,
      'body': {
        'state': data,
        'user': {'role': 'staff', 'name': 'Staff', 'shopName': 'FAST FIX'},
      },
    },
    'load' => data,
    _ => true,
  };
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class Locked extends FakeShop {
  Locked() : super(empty());
  @override
  Future<Object?> run(String op, Data input) async {
    if (op == 'boot') return {'mode': 'local', 'local': true, 'pin': true};
    if (op == 'unlock') return input['pin'] == '123456';
    return super.run(op, input);
  }
}

class RenewalShop extends FakeShop {
  RenewalShop(this.expired) : super(empty(), cloud: true);
  final bool expired;
  @override
  Future<Object?> run(String op, Data input) async {
    if (op == 'transferPhoto') return photo;
    if (op != 'network') return super.run(op, input);
    if (input['path'].endsWith('/renewal')) {
      expect(input['body']['days'], 90);
      expect(input['body']['photo'], photo);
      expect(input['body']['wallet'], 0);
      expect(input['body']['config'], 7);
      return {
        'status': 200,
        'body': {
          'renewal': {
            'days': 90,
            'date': today,
            'id': 'test',
            'status': 'pending',
          },
        },
      };
    }
    return {
      'status': 200,
      'body': {
        'state': data,
        'user': {
          'name': 'Owner',
          'shopName': 'FAST FIX',
          'role': 'manager',
          'expired': expired,
          'billing': {
            'version': 7,
            'prices': {'30': 1000, '90': 2000},
            'accounts': [
              {'method': 'KPay', 'phone': '09000000000', 'name': 'TEST'},
            ],
          },
          'plan': 'free',
        },
      },
    };
  }
}

void main() {
  for (final expired in [false, true]) {
    testWidgets('Manager requests 90 days, expired=$expired', (t) async {
      await t.pumpWidget(FastFixApp(services: RenewalShop(expired)));
      await t.pumpAndSettle();
      Future<void> tap(String label) async {
        if (find.text(label).evaluate().isEmpty) {
          await t.scrollUntilVisible(
            find.text(label),
            200,
            scrollable: find.byType(Scrollable).first,
          );
        }
        final f = find.text(label).last;
        await Scrollable.ensureVisible(t.element(f), alignment: .5);
        await t.pump(const Duration(milliseconds: 400));
        await t.tap(f);
        await t.pump();
        await t.pump(const Duration(milliseconds: 400));
      }

      if (!expired) {
        await tap('အခပေးအစီအစဉ် ဝင်မည်');
      } else {
        expect(find.text('ယနေ့ ဆိုင်အခြေအနေ'), findsNothing);
      }
      await tap('၉၀ ရက်  •  ၂,၀၀၀ ကျပ်');
      final submit = find.text('အခပေးအစီအစဉ် တောင်းဆိုမည်');
      await t.scrollUntilVisible(
        submit,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        t
            .widget<FilledButton>(
              find.ancestor(of: submit, matching: find.byType(FilledButton)),
            )
            .onPressed,
        isNull,
      );
      await tap('ငွေလွှဲပုံ ရွေးမည်');
      await tap('အခပေးအစီအစဉ် တောင်းဆိုမည်');
      await tap('အတည်ပြုမည်');
      expect(find.text('အတည်ပြုချက် စောင့်နေသည်'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    });
  }

  testWidgets(
    'Remote appearance changes the existing home without losing navigation',
    (t) async {
      addTearDown(() {
        appearance.value = {};
      });
      await t.pumpWidget(FastFixApp(services: FakeShop(empty())));
      await t.pumpAndSettle();
      final sync = AppearanceSync();
      sync.apply({
        'version': 1,
        'settings': {
          'theme': 2,
          'name': 'Example Shop',
          'radius': 0,
          'notice': 'Updated',
          'logo': '',
        },
      });
      await t.pumpAndSettle();
      expect(find.text('Example Shop'), findsOneWidget);
      expect(find.text('Updated'), findsOneWidget);
      expect(corner(16), 0);
      expect(plum, Color(palette[2]));
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets('Sign in requires no server address', (t) async {
    await t.pumpWidget(FastFixApp(services: FakeShop(empty())));
    await t.pumpAndSettle();
    await t.tap(find.text('ရှင်'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.text('အွန်လိုင်း ဆိုင်အကောင့် ဝင်မည်'),
      150,
    );
    await t.pumpAndSettle();
    await t.tap(find.text('အွန်လိုင်း ဆိုင်အကောင့် ဝင်မည်'));
    await t.pumpAndSettle();
    expect(find.byType(TextFormField), findsNWidgets(2));
    expect(find.text('ဆာဗာလိပ်စာ'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('PIN protects local data and accepts Myanmar digits', (t) async {
    await t.pumpWidget(FastFixApp(services: Locked()));
    await t.pumpAndSettle();
    expect(find.text('ယနေ့ ဆိုင်အခြေအနေ'), findsNothing);
    await t.enterText(find.byType(TextFormField), '၁၂၃၄၅၆');
    await t.tap(find.text('ဝင်မည်'));
    await t.pumpAndSettle();
    expect(find.text('ယနေ့ ဆိုင်အခြေအနေ'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  test('stock, weighted cost, photo, staff prices, atomic errors and CSV-compatible IDs', () {
    final l = Ledger(empty());
    final id = l.apply('stockNew', part);
    expect(id, 'လ-၀၀၀၀၁');
    l.apply('stockMove', {
      'product': id,
      'revision': 1,
      'direction': 'in',
      'qty': 5,
      'unitCost': 200,
    });
    expect(rows(l.state, 'products').first['cost'], 150);
    final sale = {
      'kind': 'Part',
      'product': id,
      'payment': 'Cash',
      'price': 1,
      'qty': 3,
    };
    final staff = {'id': 'a', 'role': 'staff', 'name': 'A'};
    expect(
      () => Ledger(l.state).apply('sale', sale),
      throwsA(isA<ShopFailure>()),
    );
    expect(
      () => Ledger(l.state).apply('stockNew', part, staff),
      throwsA(isA<ShopFailure>()),
    );
    expect(
      () => Ledger(l.state).apply('sale', {...sale, 'photo': photo, 'qty': 11}),
      throwsA(isA<ShopFailure>()),
    );
    l.apply('sale', {...sale, 'photo': photo}, staff);
    expect(rows(l.state, 'products').first['stock'], 7);
    expect(totals(l.state, today, today)['အသားတင်အမြတ်'], 150);
  });
  test(
    'repair, stale revisions, cancellation and delivery, backup validation',
    () {
      final l = Ledger(empty());
      final id = l.apply('stockNew', part);
      final j = l.apply('repair', {...job, 'part': id, 'qty': 2});
      expect(
        () => Ledger(l.state).apply('repairWork', {'id': j, 'revision': 0}),
        throwsA(isA<ShopFailure>()),
      );
      l.apply('repairStatus', {
        'id': j,
        'revision': 1,
        'status': 'Cancel',
        'returnParts': true,
      });
      expect(rows(l.state, 'products').first['stock'], 5);
      final j2 = l.apply('repair', job);
      l.apply('repairWork', {
        'id': j2,
        'revision': 1,
        'part': id,
        'qty': 2,
        'price': 500,
      });
      final delivery = {
        'id': j2,
        'revision': 2,
        'payment': 'KPay',
        'price': 500,
      };
      expect(
        () => Ledger(l.state).apply('delivery', delivery),
        throwsA(isA<ShopFailure>()),
      );
      l.apply('delivery', {...delivery, 'photo': photo});
      l.apply('cash', {
        'kind': 'expense',
        'category': expenses.first,
        'price': 50,
      });
      l.apply('cash', {'kind': 'income', 'price': 70});
      final t = totals(l.state, today, today);
      expect(t['အသားတင်အမြတ်'], 250);
      expect(t['ဝင်ငွေ'], 570);
      final b = {
        'format': 'phone-shop-v1',
        'state': l.state,
        'photos': l.photos,
      };
      expect(readBackup(jsonEncode(b))['state'], l.state);
      expect(
        () => readBackup(jsonEncode({...b, 'photos': {}})),
        throwsA(isA<ShopFailure>()),
      );
    },
  );
  test('trade-in logs both devices with one proof', () {
    final l = Ledger(empty());
    final id = l.apply('stockNew', phone);
    l.apply('sale', {
      ...phone,
      'kind': 'Buy-in',
      'tradeProduct': id,
      'imei': 'bb',
      'price': 500,
      'difference': 200,
      'payment': 'Cash',
      'photo': photo,
    });
    expect(rows(l.state, 'sales').length, 2);
    expect(totals(l.state, today, today)['အသားတင်အမြတ်'], 280);
    expect(rows(l.state, 'products').last['stock'], 0);
    expect(l.photos.length, 1);
  });
  for (final staff in [false, true]) {
    testWidgets('Burmese native navigation and role visibility staff=$staff', (
      t,
    ) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final l = Ledger(empty());
      l.apply('stockNew', part);
      l.apply('repair', job);
      await t.pumpWidget(FastFixApp(services: FakeShop(l.state, cloud: staff)));
      await t.pumpAndSettle();
      expect(find.text('ယနေ့ ဆိုင်အခြေအနေ'), findsOneWidget);
      expect(find.text('စာရင်းချုပ်'), staff ? findsNothing : findsOneWidget);
      Future<void> tap(String label) async {
        final f = find.text(label).first;
        if (find.text(label).evaluate().isEmpty) {
          await t.scrollUntilVisible(
            find.text(label),
            240,
            scrollable: find.byType(Scrollable).first,
          );
        }
        await t.ensureVisible(f);
        await t.tap(f);
        await t.pumpAndSettle();
      }

      Rect actionRect(String label) => t.getRect(
        find.ancestor(
          of: find.text(label),
          matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
        ),
      );
      final repair = actionRect('ဖုန်းလက်ခံမည်');
      final sale = actionRect('အရောင်းတင်မည်');
      expect(sale.size, repair.size);
      expect(sale.top, repair.top);
      expect(sale.height, greaterThanOrEqualTo(50));
      await tap('ဖုန်းလက်ခံမည်');
      for (var i = 0; i < 3; i++) {
        await t.enterText(find.byType(TextFormField).at(i), 'Test');
      }
      await tap('ရှေ့သို့');
      expect(find.text(inspections.first), findsOneWidget);
      await tap('ရှေ့သို့');
      expect(find.text('တွေ့ရသော ပြဿနာ'), findsOneWidget);
      await tap('အရောင်း');
      await tap('အရောင်းသစ်');
      expect(find.text('အရောင်းဘောက်ချာ'), findsOneWidget);
      await tap('လက်ကျန်');
      await tap('LCD');
      expect(find.text('အရင်းဈေး'), staff ? findsNothing : findsOneWidget);
      if (!staff) {
        await tap('စာရင်းချုပ်');
        expect(find.text('ငွေစာရင်းချုပ်'), findsOneWidget);
      }
      await t.pumpWidget(const SizedBox());
    });
  }
}
