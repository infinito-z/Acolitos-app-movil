import 'package:acolitos_app/features/app_update/domain/app_update.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const ok = {
    'version': '1.0.1',
    'build': 2,
    'apkUrl': 'https://example.com/acolitos.apk',
    'notes': 'Mejoras',
  };

  test('parsea un manifiesto válido', () {
    final u = AppUpdate.tryParse(ok)!;
    expect(u.version, '1.0.1');
    expect(u.build, 2);
    expect(u.notes, 'Mejoras');
  });

  test('compara por número de compilación', () {
    final u = AppUpdate.tryParse(ok)!;
    expect(u.isNewerThan(1), isTrue);
    expect(u.isNewerThan(2), isFalse);
    expect(u.isNewerThan(3), isFalse);
  });

  test('rechaza formatos inválidos y enlaces no https', () {
    expect(AppUpdate.tryParse(null), isNull);
    expect(AppUpdate.tryParse({...ok, 'build': '2'}), isNull);
    expect(AppUpdate.tryParse({...ok, 'apkUrl': 'http://x.com/a.apk'}), isNull);
    expect(AppUpdate.tryParse({...ok, 'apkUrl': 'intent://evil'}), isNull);
  });
}
