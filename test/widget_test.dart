import 'package:flutter_test/flutter_test.dart';
import 'package:verzu_messenger/main.dart';

void main() {
  testWidgets('demo mode opens the VERZU messenger shell', (tester) async {
    await tester.pumpWidget(const VerzuApp(supabaseConfigured: false));
    expect(find.text('VERZU MESSENGER'), findsOneWidget);
    expect(find.text('Чаты'), findsOneWidget);
  });
}
