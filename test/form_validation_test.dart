import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paket_care/config/app_theme.dart';
import 'package:paket_care/config/constants.dart';
import 'package:paket_care/data/mock/mock_data.dart';
import 'package:paket_care/models/models.dart';
import 'package:paket_care/providers/providers.dart';
import 'package:paket_care/screens/auth/auth_screens.dart';
import 'package:paket_care/screens/parent/parent_screens.dart';
import 'package:paket_care/widgets/common_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockAuthNotifier extends StateNotifier<AsyncValue<AppUser?>>
    implements AuthNotifier {
  _MockAuthNotifier(super.state);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('Shared validation', () {
    testWidgets('required field shows an asterisk and fails when empty', (
      tester,
    ) async {
      final key = GlobalKey<FormState>();
      late BuildContext ctx;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Builder(
              builder: (c) {
                ctx = c;
                return Form(
                  key: key,
                  child: Column(
                    children: [
                      const AppTextField(label: 'Address', isRequired: true),
                      AppTextField(
                        label: 'Notes',
                        controller: TextEditingController(text: 'ok'),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      );
      expect(find.byType(RequiredMark), findsOneWidget);

      expect(validateFormWithWarning(ctx, key), isFalse);
      await tester.pump();
      expect(find.text('Address is required'), findsOneWidget);
      expect(find.byKey(const Key('form-validation-warning')), findsOneWidget);
      expect(find.textContaining('• Address'), findsOneWidget);
      expect(find.textContaining('• Notes'), findsNothing);
    });

    testWidgets('inline helper names the fields for dialogs', (tester) async {
      final key = GlobalKey<FormState>();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Form(
              key: key,
              child: const Column(
                children: [
                  AppTextField(label: 'Title', isRequired: true),
                  AppTextField(label: 'Message', isRequired: true),
                ],
              ),
            ),
          ),
        ),
      );
      expect(
        validateFormInline(key),
        'Please complete the required fields: Title, Message.',
      );
    });

    testWidgets('phone field enforces the PH mobile format', (tester) async {
      final key = GlobalKey<FormState>();
      final phone = TextEditingController(text: '+63912');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Form(
              key: key,
              child: AdvancePhoneField(controller: phone, label: 'Mobile'),
            ),
          ),
        ),
      );
      expect(validateFormInline(key), contains('Mobile'));
      phone.text = '09171234567';
      expect(validateFormInline(key), isNull);
    });
  });

  testWidgets('child registration cannot be submitted with missing fields', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(600, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final before = MockData.children.length;
    final container = ProviderContainer(
      overrides: [
        authStateProvider.overrideWith(
          (ref) => _MockAuthNotifier(
            AsyncValue.data(
              MockData.users.firstWhere((u) => u.role == UserRole.bhw),
            ),
          ),
        ),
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

    final save = find.text('Save Child Profile');
    await tester.scrollUntilVisible(
      save,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(save);
    await tester.pump();

    expect(find.byKey(const Key('form-validation-warning')), findsOneWidget);
    // The first four problems are named, the rest summarised.
    for (final f in ['First name', 'Last name', 'Date of birth']) {
      expect(find.textContaining('• $f'), findsOneWidget, reason: f);
    }
    expect(find.textContaining('more'), findsOneWidget);
    // Each field also shows its own message.
    expect(find.text('Address is required'), findsOneWidget);
    expect(MockData.children.length, before, reason: 'nothing saved');
  });

  testWidgets('LoginScreen displays asterisks and enforces validation rules', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(600, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final container = ProviderContainer(
      overrides: [
        authStateProvider.overrideWith(
          (ref) => _MockAuthNotifier(const AsyncValue.data(null)),
        ),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: LoginScreen()),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Both Email or Username and Password have RequiredMark asterisks
    expect(find.byType(RequiredMark), findsNWidgets(2));

    // 2. Submit while empty -> triggers warning and inline required errors
    final signIn = find.widgetWithText(PrimaryButton, 'Sign In');
    await tester.tap(signIn);
    await tester.pump();

    expect(find.byKey(const Key('form-validation-warning')), findsOneWidget);
    expect(find.text('Required fields cannot be left blank.'), findsOneWidget);
    expect(find.text('Enter your email or username'), findsOneWidget);
    expect(find.text('Enter your password'), findsOneWidget);

    // 3. Test short password validation
    final passwordFields = find.byType(TextField);
    await tester.enterText(passwordFields.at(0), 'maria@email.com');
    await tester.enterText(passwordFields.at(1), '123');
    await tester.tap(signIn);
    await tester.pump();

    expect(find.text('Password must be at least 6 characters'), findsOneWidget);

    // 4. Test invalid email validation
    await tester.enterText(passwordFields.at(0), 'not-an-email@');
    await tester.enterText(passwordFields.at(1), 'password123');
    await tester.tap(signIn);
    await tester.pump();

    expect(find.text('Enter a valid email address'), findsOneWidget);

    // 5. Test short username validation
    await tester.enterText(passwordFields.at(0), 'ab');
    await tester.tap(signIn);
    await tester.pump();

    expect(find.text('Username must be at least 3 characters'), findsOneWidget);
  });
}
