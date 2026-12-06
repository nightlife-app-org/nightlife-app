import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nightlife/core/api/api_exception.dart';
import 'package:nightlife/features/manage/door/door_controller.dart';
import 'package:nightlife/features/manage/door/door_store.dart';
import 'package:nightlife/features/manage/manage_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Repo extends Mock implements ManageRepository {}

final _offline = ApiException('no network');

Map<String, dynamic> _list(Map<String, String> statusByCode) => {
  'eventId': 'e1',
  'generatedAt': '2030-01-01T00:00:00Z',
  'tickets': [
    for (final MapEntry(:key, :value) in statusByCode.entries)
      {
        'codeHash': hashTicketCode(key),
        'status': value,
        'tierName': 'GA',
        'checkedInAt': null,
      },
  ],
};

void main() {
  late _Repo repo;
  late DateTime now;
  DoorController door() => DoorController(
    eventId: 'e1',
    repo: repo,
    store: DoorStore(),
    clock: () => now,
  );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    repo = _Repo();
    now = DateTime(2030, 1, 1, 23);
    when(() => repo.doorListJson('e1')).thenAnswer(
      (_) async => _list({
        'code-a': 'valid',
        'code-b': 'valid',
        'code-used': 'checked_in',
        'code-void': 'void',
      }),
    );
  });

  test('hash matches the server (sha256 hex)', () {
    expect(
      hashTicketCode('abc'),
      'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
    );
  });

  test('online scans go to the server', () async {
    when(
      () => repo.checkIn('e1', 'code-a'),
    ).thenAnswer((_) async => (result: CheckInResult.admitted, tierName: 'GA'));
    final d = door();
    await d.start();
    expect(d.total, 3);
    final r = await d.scan('code-a');
    expect(r!.admitted, isTrue);
    expect(r.offline, isFalse);
    expect(d.checkedIn, 2);
  });

  test('offline: decides from the list, queues, then syncs', () async {
    final d = door();
    await d.start();
    when(() => repo.checkIn('e1', any())).thenThrow(_offline);

    expect((await d.scan('code-a'))!.result, CheckInResult.admitted);
    now = now.add(const Duration(seconds: 5));
    expect((await d.scan('code-a'))!.result, CheckInResult.alreadyCheckedIn);
    expect((await d.scan('code-used'))!.result, CheckInResult.alreadyCheckedIn);
    expect((await d.scan('code-void'))!.result, CheckInResult.voided);
    expect((await d.scan('forged'))!.result, CheckInResult.notFound);
    expect(d.offline, isTrue);
    expect(d.pendingCount, 1);

    // The queue survives an app restart.
    final restarted = door();
    when(() => repo.doorListJson('e1')).thenThrow(_offline);
    when(() => repo.sync('e1', any())).thenThrow(_offline);
    await restarted.start();
    expect(restarted.pendingCount, 1);
    expect(restarted.checkedIn, 2);

    // Back online: another door had already let code-a in.
    when(() => repo.doorListJson('e1')).thenAnswer(
      (_) async => _list({'code-a': 'checked_in', 'code-b': 'valid'}),
    );
    when(() => repo.sync('e1', ['code-a'])).thenAnswer(
      (_) async => [(code: 'code-a', result: CheckInResult.alreadyCheckedIn)],
    );
    await restarted.refresh();
    expect(restarted.offline, isFalse);
    expect(restarted.pendingCount, 0);
    expect(restarted.conflicts, 1);
  });

  test('ignores the camera re-reading the same code', () async {
    when(
      () => repo.checkIn('e1', 'code-b'),
    ).thenAnswer((_) async => (result: CheckInResult.admitted, tierName: 'GA'));
    final d = door();
    await d.start();
    expect(await d.scan('code-b'), isNotNull);
    now = now.add(const Duration(seconds: 1));
    expect(await d.scan('code-b'), isNull);
    verify(() => repo.checkIn('e1', 'code-b')).called(1);
  });
}
