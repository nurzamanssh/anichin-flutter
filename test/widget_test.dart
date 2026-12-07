import 'package:flutter_test/flutter_test.dart';
import 'package:anichin/main.dart';

void main() {
  testWidgets('App renders home title', (WidgetTester tester) async {
    await tester.pumpWidget(const AnichinApp());
    expect(find.text('Anichin — Donghua Catalog'), findsOneWidget);
  });
}
