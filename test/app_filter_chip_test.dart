import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vetapp/core/theme/app_theme.dart';
import 'package:vetapp/core/widgets/chips/app_filter_chip.dart';

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(body: child),
  ),
);

void main() {
  testWidgets('hugs its label inside a Wrap, 48 dp high', (tester) async {
    await _pump(
      tester,
      Wrap(
        children: [
          AppFilterChip(label: 'Todos', selected: true, onTap: () {}),
          AppFilterChip(label: 'Bajos', selected: false, onTap: () {}),
        ],
      ),
    );
    final uno = tester.getRect(find.byType(AppFilterChip).first);
    final dos = tester.getRect(find.byType(AppFilterChip).last);
    expect(dos.top, uno.top, reason: 'Both chips fit on the same line');
    expect(uno.height, 48);
    expect(uno.width, lessThan(200));
  });

  testWidgets('fills and centers when the parent stretches it', (tester) async {
    await _pump(
      tester,
      Row(
        children: [
          Expanded(
            child: AppFilterChip(label: 'Perro', selected: true, onTap: () {}),
          ),
        ],
      ),
    );
    final chip = tester.getRect(find.byType(AppFilterChip));
    expect(chip.width, 800);
    expect(chip.height, 48);
    expect(tester.getCenter(find.text('Perro')).dx, chip.center.dx);
  });
}
