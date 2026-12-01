import 'package:flutter_test/flutter_test.dart';
import 'package:libreria_personale/main.dart';

void main() {
  testWidgets('Avvio PersonalLibraryApp', (WidgetTester tester) async {
    await tester.pumpWidget(const PersonalLibraryApp());
    expect(find.byType(PersonalLibraryApp), findsOneWidget);
  });
}
