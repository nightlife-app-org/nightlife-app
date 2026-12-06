import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nightlife/features/manage/door/door_controller.dart';
import 'package:nightlife/features/manage/door/door_scanner_screen.dart';
import 'package:nightlife/features/manage/manage_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Repo extends Mock implements ManageRepository {}

void main() {
  testWidgets('a scan shows the verdict and updates the count', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final repo = _Repo();
    when(() => repo.doorListJson('e1')).thenAnswer(
      (_) async => {
        'tickets': [
          {
            'codeHash': hashTicketCode('code-a'),
            'status': 'valid',
            'tierName': 'VIP',
            'checkedInAt': null,
          },
        ],
      },
    );
    when(() => repo.checkIn('e1', 'code-a')).thenAnswer(
      (_) async => (result: CheckInResult.admitted, tierName: 'VIP'),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          manageRepositoryProvider.overrideWithValue(repo),
          doorCameraProvider.overrideWithValue(
            (onCode) => Center(
              child: TextButton(
                onPressed: () => onCode('code-a'),
                child: const Text('fake scan'),
              ),
            ),
          ),
        ],
        child: MaterialApp(
          theme: ThemeData.dark(),
          home: const DoorScannerScreen(eventId: 'e1'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('0 of 1 in'), findsOneWidget);

    await tester.tap(find.text('fake scan'));
    await tester.pumpAndSettle();
    expect(find.text('Let in'), findsOneWidget);
    expect(find.text('VIP'), findsOneWidget);
    expect(find.text('1 of 1 in'), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Let in'), findsNothing);
  });
}
