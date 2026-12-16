import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:paket_care/config/constants.dart';
import 'package:paket_care/data/mock/mock_data.dart';
import 'package:paket_care/models/models.dart';
import 'package:paket_care/providers/providers.dart';
import 'package:paket_care/screens/parent/parent_screens.dart';
import 'package:paket_care/services/auth_service.dart';
import 'package:paket_care/services/sync_service.dart';
import 'package:paket_care/widgets/common_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockAuthNotifier extends StateNotifier<AsyncValue<AppUser?>>
    implements AuthNotifier {
  _MockAuthNotifier(super.state);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FailingNotificationRepository extends DataRepository {
  int notificationAttempts = 0;

  @override
  Future<AppNotification> createNotification({
    required String userId,
    required String title,
    required String message,
    NotificationType type = NotificationType.reminder,
    String? childId,
  }) async {
    notificationAttempts++;
    throw StateError('Notification insert denied');
  }
}

class _MockSyncService extends SyncService {
  @override
  Future<void> saveChildOffline(Child child) async {}
}

Future<void> _enterField(
  WidgetTester tester,
  String label,
  String value,
) async {
  final field = find.ancestor(
    of: find.text(label),
    matching: find.byType(AppTextField),
  );
  await tester.ensureVisible(field);
  await tester.enterText(
    find.descendant(of: field, matching: find.byType(TextFormField)),
    value,
  );
}

void main() {
  testWidgets(
    'BHW child registration succeeds when notification insert is unavailable',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(600, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final repository = _FailingNotificationRepository();
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => Scaffold(
              body: TextButton(
                onPressed: () => context.push('/register'),
                child: const Text('Open registration'),
              ),
            ),
          ),
          GoRoute(
            path: '/register',
            builder: (context, state) => const RegisterChildScreen(),
          ),
        ],
      );
      addTearDown(router.dispose);

      final container = ProviderContainer(
        overrides: [
          authStateProvider.overrideWith(
            (ref) => _MockAuthNotifier(
              AsyncValue.data(
                MockData.users.firstWhere((user) => user.role == UserRole.bhw),
              ),
            ),
          ),
          dataRepositoryProvider.overrideWithValue(repository),
          syncServiceProvider.overrideWithValue(_MockSyncService()),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.tap(find.text('Open registration'));
      await tester.pumpAndSettle();

      await _enterField(tester, 'First name', 'Test');
      await _enterField(tester, 'Last name', 'Child');
      await _enterField(tester, 'Place of birth', 'Carmen District Hospital');
      await _enterField(tester, 'Address', 'Purok 1, Barangay Puyat');
      await _enterField(tester, "Mother's name", 'Test Guardian');

      final birthDateField = find.ancestor(
        of: find.text('Date of birth'),
        matching: find.byType(AppTextField),
      );
      final birthDateInput = find.descendant(
        of: birthDateField,
        matching: find.byType(TextFormField),
      );
      await tester.ensureVisible(birthDateInput);
      await tester.tap(birthDateInput);
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      final save = find.text('Save Child Profile');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(repository.notificationAttempts, 0);
      expect(find.text('Resident record saved successfully.'), findsOneWidget);
    },
  );

  testWidgets('BHW registration shows parent account lookup failures', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(600, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final container = ProviderContainer(
      overrides: [
        authStateProvider.overrideWith(
          (ref) => _MockAuthNotifier(
            AsyncValue.data(
              MockData.users.firstWhere((user) => user.role == UserRole.bhw),
            ),
          ),
        ),
        parentDirectoryProvider.overrideWith((ref) async {
          throw StateError('Parent account lookup failed');
        }),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: RegisterChildScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Unable to load parent accounts'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'BHW registration explains when no active parents are available',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(600, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final container = ProviderContainer(
        overrides: [
          authStateProvider.overrideWith(
            (ref) => _MockAuthNotifier(
              AsyncValue.data(
                MockData.users.firstWhere((user) => user.role == UserRole.bhw),
              ),
            ),
          ),
          parentDirectoryProvider.overrideWith((ref) async => []),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: RegisterChildScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('No active parent accounts are available.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
