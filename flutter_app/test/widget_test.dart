import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../lib/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Karthik NYC Tour app starts', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const KarthikNycApp());
    await tester.pumpAndSettle();

    expect(find.text('Karthik NYC Tour'), findsWidgets);
  });
}
