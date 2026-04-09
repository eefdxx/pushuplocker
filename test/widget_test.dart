import 'package:flutter_test/flutter_test.dart';
import 'package:pushuplocker/app.dart';

void main() {
  testWidgets('App launches and shows PushUpLocker title', (WidgetTester tester) async {
    await tester.pumpWidget(const PushUpLockerApp());
    await tester.pump();

    // The app bar should show the PushUpLocker title
    expect(find.text('PushUpLocker'), findsWidgets);
  });
}
