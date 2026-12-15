import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_shop/main.dart';

void main() {
  test('only newer releases for this package are offered', () {
    const release = {'package': 'com.phoneyone.shop', 'code': 11};
    expect(UpdateCheck.available(release, 10), 11);
    expect(UpdateCheck.available(release, 11), isNull);
    expect(UpdateCheck.available(release, 12), isNull);
    expect(UpdateCheck.available({...release, 'package': 'other'}, 10), isNull);
    expect(UpdateCheck.available({...release, 'code': '12'}, 10), isNull);
    expect(UpdateCheck.available(null, 10), isNull);
  });
}
