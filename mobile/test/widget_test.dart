import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:foodlens_mobile/app.dart';
import 'package:foodlens_mobile/screens/auth_screens.dart';
import 'package:foodlens_mobile/state/auth_providers.dart';

void main() {
  test('email and password validators enforce basic constraints', () {
    expect(requiredEmail('invalid'), isNotNull);
    expect(requiredEmail('user@foodlens.ai'), isNull);
    expect(requiredPassword('1234567'), isNotNull);
    expect(requiredPassword('12345678'), isNull);
  });

  testWidgets('welcome screen renders and toggles English/Bangla', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [supabaseConfiguredProvider.overrideWithValue(false)],
        child: const FoodLensApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Welcome to FoodLens AI'), findsOneWidget);
    expect(find.text('Create account'), findsOneWidget);

    await tester.tap(find.text('বাংলা'));
    await tester.pumpAndSettle();

    expect(find.text('FoodLens AI-তে স্বাগতম'), findsOneWidget);
    expect(find.text('অ্যাকাউন্ট তৈরি করুন'), findsOneWidget);
  });
}
