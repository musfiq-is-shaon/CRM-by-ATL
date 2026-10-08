import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:crm/core/services/ios_force_update_service.dart';
import 'package:crm/presentation/widgets/ios_force_update_gate.dart';

void main() {
  group('IosForceUpdateService.isStoreVersionNewer', () {
    test('treats a higher patch as newer', () {
      expect(
        IosForceUpdateService.isStoreVersionNewer('1.2.12', '1.2.11'),
        isTrue,
      );
    });

    test('treats an equal version as current', () {
      expect(
        IosForceUpdateService.isStoreVersionNewer('1.2.11', '1.2.11'),
        isFalse,
      );
    });

    test('treats a lower store version as current', () {
      expect(
        IosForceUpdateService.isStoreVersionNewer('1.2.10', '1.2.11'),
        isFalse,
      );
    });

    test('compares dotted and plus-build strings by numeric parts', () {
      expect(
        IosForceUpdateService.isStoreVersionNewer('1.3.0', '1.2.11+49'),
        isTrue,
      );
    });
  });

  group('IosForceUpdateGate', () {
    testWidgets('shows a blocking screen when an update is required',
        (tester) async {
      final service = _FakeIosForceUpdateService(
        IosUpdateCheckResult.required(
          IosUpdateInfo(
            currentVersion: '1.2.11',
            storeVersion: '1.2.12',
            storeUrl: Uri.parse('https://apps.apple.com/app/id000'),
          ),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: IosForceUpdateGate(
            service: service,
            child: const Text('app-body'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('app-body'), findsNothing);
      expect(find.text('Update required'), findsOneWidget);
      expect(find.text('Update Now'), findsOneWidget);
      expect(find.textContaining('1.2.12'), findsOneWidget);
    });

    testWidgets('shows the child when no update is required', (tester) async {
      final service = _FakeIosForceUpdateService(
        const IosUpdateCheckResult.upToDate(),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: IosForceUpdateGate(
            service: service,
            child: const Text('app-body'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('app-body'), findsOneWidget);
      expect(find.text('Update required'), findsNothing);
    });
  });
}

class _FakeIosForceUpdateService extends IosForceUpdateService {
  _FakeIosForceUpdateService(this.result);

  final IosUpdateCheckResult result;

  @override
  Future<IosUpdateCheckResult> check() async => result;
}
