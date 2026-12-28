import 'package:flutter_test/flutter_test.dart';
import 'package:quickpay_app/main.dart';

void main() {
  testWidgets('shows the login screen', (tester) async {
    await tester.pumpWidget(const MyApp());
    expect(find.text('QuickPay login'), findsOneWidget);
  });
}
