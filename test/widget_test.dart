
import 'package:flutter_test/flutter_test.dart';
import 'package:ambulance/main.dart';

void main() {
  testWidgets('AmbulansApp dapat ditampilkan', (WidgetTester tester) async {
    await tester.pumpWidget(const AmbulansApp());

    expect(find.byType(AmbulansApp), findsOneWidget);
  });
}
