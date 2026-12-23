import 'package:blood_donation_admin/features/shell/admin_tab_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the tab bar is a bar, and each place opens', (tester) async {
    final opened = <int>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: const SizedBox.expand(), bottomNavigationBar: AdminTabBar(currentIndex: 0, onTap: opened.add)),
    ));
    expect(tester.getSize(find.byType(AdminTabBar)).height, lessThan(100));
    for (final label in ['Today', 'Events', 'Appeals', 'Account']) {
      await tester.tap(find.bySemanticsLabel(label));
    }
    expect(find.bySemanticsLabel('Scan'), findsNothing);
    expect(opened, [0, 1, 2, 3]);
  });
}
