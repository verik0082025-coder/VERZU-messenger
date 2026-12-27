import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:verzu_messenger/auth_screen.dart';

void main() {
  testWidgets('VERZU authentication screen renders', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AuthScreen()));
    expect(find.text('VERZU'), findsOneWidget);
    expect(find.text('Войти'), findsOneWidget);
    expect(find.text('Нет аккаунта? Зарегистрироваться'), findsOneWidget);
  });
}
