import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:cmac_fuerza_ventas_app/main.dart';

void main() {
  testWidgets('Login de fuerza de ventas muestra marca y acciones', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: LoginPage()));

    expect(find.text('Caja del Santa'), findsOneWidget);
    expect(find.text('Fuerza de ventas'), findsOneWidget);
    expect(find.text('Ingresar'), findsOneWidget);
    expect(find.byIcon(Icons.badge_outlined), findsOneWidget);
  });
}
