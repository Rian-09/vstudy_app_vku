import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_application_1/features/auth/presentation/screens/login_screen.dart';
import 'package:flutter_application_1/main.dart';

void main() {
  testWidgets('application starts at splash and opens login', (tester) async {
    await tester.pumpWidget(const MyApp());

    expect(find.text('V - Study'), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);

    await tester.pump(const Duration(milliseconds: 2800));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('Quên mật khẩu?'), findsOneWidget);
  });
}
