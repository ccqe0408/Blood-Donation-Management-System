import 'package:blood_donation_admin/features/shell/connection_banner.dart';
import 'package:blood_donation_admin/shared/offline.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('losing the connection says so and keeps what was typed', (tester) async {
    Widget app(bool offline) => MaterialApp(home: Scaffold(body: OfflineLayout(
          offline: offline,
          child: Column(children: [
            const TextField(),
            Builder(builder: (context) => OfflineScope.of(context) ? const PaperNotice() : const SizedBox()),
          ]),
        )));
    await tester.pumpWidget(app(false));
    await tester.enterText(find.byType(TextField), 'half a form');
    expect(find.textContaining('Offline'), findsNothing);

    await tester.pumpWidget(app(true));
    expect(find.textContaining('Offline'), findsOneWidget);
    expect(find.textContaining('Write it on paper'), findsOneWidget);
    expect(find.text('half a form'), findsOneWidget);
  });
}
