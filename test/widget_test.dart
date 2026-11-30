// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tafu_app/main.dart';
import 'package:tafu_app/models/tafu_models.dart';
import 'package:tafu_app/utils/formatters.dart';
import 'package:tafu_app/widgets/customer_ui.dart';

void main() {
  test('formatters and domain calculations match Tafu rules', () {
    expect(formatCop(35000), 'COP 35.000');
    expect(formatTicketMoney(1250000), '\$ 1.250.000');
    expect(slugify('Café & Brasa Bogotá!'), 'cafe-brasa-bogota');
    expect(normalizePhone('300 123 4567'), '573001234567');

    final summary = computeTaxSummary(const [
      OrderLineItem(
        id: '1',
        name: 'Plato',
        price: 27000,
        quantity: 1,
        taxType: 'INC',
        taxRate: 800,
      ),
      OrderLineItem(id: '2', name: 'Agua', price: 4000, quantity: 2),
    ]);
    expect(summary.total, 35000);
    expect(summary.base, 33000);
    expect(summary.taxes.length, 1);
    expect(summary.taxes.first.value, 2000);
  });

  testWidgets('TafuApp renders Directory screen cleanly', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const TafuApp());
    await tester.pumpAndSettle();

    expect(find.text('Tafu'), findsOneWidget);
    expect(find.text('Explora pizzerías'), findsOneWidget);
    expect(find.text('Soy restaurante'), findsOneWidget);
  });

  testWidgets('Customer footer leaves the mobile page visible', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 664);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: const Text('Contenido de la carta'),
        bottomNavigationBar: CustomerFooter(
          child: ElevatedButton(
              onPressed: () {}, child: const Text('Ver la carta')),
        ),
      ),
    ));

    expect(tester.getTopLeft(find.text('Contenido de la carta')).dy, 0);
    expect(tester.getTopLeft(find.byType(CustomerFooter)).dy, greaterThan(570));
    expect(tester.getBottomRight(find.byType(CustomerFooter)).dy, 664);
  });
}
