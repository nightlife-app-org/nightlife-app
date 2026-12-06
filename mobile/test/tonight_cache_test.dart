import 'package:flutter_test/flutter_test.dart';
import 'package:nightlife/features/events/tonight_cache.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('returns what was saved', () async {
    final cache = TonightCache();
    final at = DateTime.utc(2026, 12, 6, 22);
    await cache.save([
      {'id': 'e1'},
    ], at);
    final loaded = await cache.load(at.add(const Duration(hours: 1)));
    expect(loaded?.events.single['id'], 'e1');
  });

  test('ignores copies older than 12 hours', () async {
    final cache = TonightCache();
    final at = DateTime.utc(2026, 12, 6, 22);
    await cache.save([
      {'id': 'e1'},
    ], at);
    expect(await cache.load(at.add(const Duration(hours: 13))), isNull);
  });

  test('returns null when empty', () async {
    expect(await TonightCache().load(DateTime.now()), isNull);
  });
}
