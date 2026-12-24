import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:numiit/app.dart';
import 'package:numiit/core/providers/settings_provider.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues({});
    sharedPrefs = await SharedPreferences.getInstance();
  });

  testWidgets('NumiIT splash shows app title', (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: NumiITApp()),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('NumiIT'), findsWidgets);
  });
}
