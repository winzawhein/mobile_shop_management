import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:fast_fix_admin/main.dart';
import 'package:fast_fix_admin/api.dart';

class Fake extends AdminApi {
  final calls = <Data>[];
  @override
  Future<void> auth(String type, Data input) async {}
  @override
  Future<Data> send(Data input) async {
    calls.add(input);
    return {
      'shops': [
        <String, dynamic>{
          'id': 'a',
          'admin_version': 1,
          'original_members': [
            {
              'admin_blocked': false,
              'name': 'Owner',
              'role': 'manager',
              'login': 'one@example.com',
            },
          ],
          'original_sessions': [],
          'device_limit': 5,
          'enabled': true,
          'name': 'FAST FIX',
          'ff_members': [
            <String, dynamic>{'login': 'one@example.com', 'name': 'Owner'},
          ],
        },
      ],
      'log': [],
      'today': '2026-12-15',
    };
  }
}

void main() {
  for (final w in [390.0, 1440.0]) {
    testWidgets('Java status filters at $w', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(w, 950);
      addTearDown(t.view.reset);
      await t.pumpWidget(AdminApp(api: Fake()));
      await t.pumpAndSettle();
      await t.tap(find.text('အကောင့်ဝင်မည်'));
      await t.pumpAndSettle();
      await t.tap(find.text('Original Java'));
      await t.pumpAndSettle();
      expect(find.text('FAST FIX'), findsOneWidget);
      await t.tap(find.text('ပိတ်ထား'));
      await t.pumpAndSettle();
      expect(find.text('ဆိုင်မတွေ့ပါ'), findsOneWidget);
    });
  }

  testWidgets('Notification requires confirmation and explicit audience', (
    t,
  ) async {
    final api = Fake();
    await t.pumpWidget(AdminApp(api: api));
    await t.pumpAndSettle();
    Future<void> tap(String label) async {
      final f = find.text(label).last;
      await Scrollable.ensureVisible(t.element(f), alignment: .5);
      await t.pumpAndSettle();
      await t.tap(f);
      await t.pumpAndSettle();
    }

    await tap('အကောင့်ဝင်မည်');
    await tap('အသိပေးစာ ပို့ရန်');
    await t.tap(find.byType(DropdownButtonFormField<String>).last);
    await t.pumpAndSettle();
    await tap('အားလုံး • အက်ပ်သုံးသူတိုင်း');
    final fields = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextField),
    );
    await t.enterText(fields.at(0), 'ခေါင်းစဉ်');
    await t.enterText(fields.at(1), 'ကြေညာချက်');
    await t.pumpAndSettle();
    await tap('ပို့မည်');
    expect(api.calls.last['action'], 'list');
    await tap('အတည်ပြုပို့မည်');
    expect(api.calls.last['action'], 'notify');
    expect(api.calls.last['shop'], 'all');
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Billing accepts Myanmar digits and sends account details', (
    t,
  ) async {
    final api = Fake();
    await t.pumpWidget(AdminApp(api: api));
    await t.pumpAndSettle();
    Future<void> tap(String label) async {
      final f = find.text(label).last;
      await Scrollable.ensureVisible(t.element(f), alignment: .5);
      await t.pumpAndSettle();
      await t.tap(f);
      await t.pumpAndSettle();
    }

    await tap('အကောင့်ဝင်မည်');
    await tap('ဈေးနှုန်းနှင့် ငွေလက်ခံအကောင့်');
    await t.enterText(find.byType(TextFormField).first, '၁၅၀၀၀');
    await tap('ကေပေး');
    await t.enterText(find.byType(TextFormField).at(3), 'Example');
    await t.enterText(find.byType(TextFormField).at(4), '၀၉၀၀၀၀၀၀၀၀၀');
    await tap('သိမ်းမည်');
    expect(api.calls[1]['prices']['30'], 15000);
    expect(api.calls[1]['accounts'].first['phone'], '09000000000');
    expect(api.calls[1]['accounts'].first['method'], 'KPay');
    await t.pumpWidget(const SizedBox());
  });

  test('inclusive end date and disabled precedence', () {
    int check(String? d, [bool enabled = true]) =>
        status({'enabled': enabled, 'valid_until': d}, '2026-12-15');
    expect(check(null), 1);
    expect(check('2026-12-15'), 2);
    expect(check('2026-12-14'), 3);
    expect(check(null, false), 4);
  });
  for (final width in [390.0, 1440.0]) {
    testWidgets('shop controls at $width', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(width, 950);
      addTearDown(t.view.reset);
      final api = Fake();
      await t.pumpWidget(AdminApp(api: api));
      await t.pumpAndSettle();
      Future<void> tap(String label) async {
        final f = find.text(label).last;
        await Scrollable.ensureVisible(t.element(f), alignment: 0.5);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await tap('အကောင့်ဝင်မည်');
      await tap('အက်ပ်ပုံစံနှင့် ကြေညာချက်');
      expect(find.byType(Slider), findsOneWidget);
      await tap('ပိတ်ရန်');
      await tap('ဆိုင်အသစ်');
      expect(find.byType(TextFormField), findsNWidgets(4));
      await tap('မလုပ်တော့ပါ');
      await t.scrollUntilVisible(
        find.text('သက်တမ်း'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('FAST FIX'), findsOneWidget);
      await tap('သက်တမ်း');
      await tap('၃၀ ရက်');
      await tap('သိမ်းမည်');
      expect(api.calls[1]['until'], '2027-01-13');
      await tap('ပိတ်မည်');
      await tap('ဆိုင်ပိတ်မည်');
      expect(api.calls[3]['enabled'], false);
      final icon = find.byIcon(Icons.manage_accounts_outlined);
      await t.ensureVisible(icon);
      await t.pumpAndSettle();
      await t.tap(icon);
      await t.pumpAndSettle();
      expect(find.byType(SwitchListTile), findsNWidgets(6));
      await tap('သိမ်းမည်');
      expect(api.calls[5]['features']['sales'], true);
      await t.pumpWidget(const SizedBox());
    });
  }
}
