import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medconnect/screens/start/no_connection_app.dart';

void main() {
  testWidgets('sem conexão na primeira abertura, dá para tentar de novo',
      (WidgetTester tester) async {
    Completer<void> attempt = Completer<void>();
    int attempts = 0;
    await tester.pumpWidget(
      NoConnectionApp(
        onRetry: () {
          attempts++;
          return attempt.future;
        },
      ),
    );

    expect(find.text('Não foi possível conectar'), findsOneWidget);
    expect(attempts, 0);

    // Enquanto tenta, o botão fica desligado.
    await tester.tap(find.text('Tentar de novo'));
    await tester.pump();
    expect(attempts, 1);
    expect(find.text('Conectando...'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );

    // Se não der de novo, volta a oferecer o botão.
    attempt.complete();
    await tester.pumpAndSettle();
    attempt = Completer<void>();
    await tester.tap(find.text('Tentar de novo'));
    await tester.pump();
    expect(attempts, 2);

    // Se der certo, o app toma o lugar da tela sem erro.
    await tester.pumpWidget(const MaterialApp(home: Text('MedConnect')));
    attempt.complete();
    await tester.pumpAndSettle();
    expect(find.text('MedConnect'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
