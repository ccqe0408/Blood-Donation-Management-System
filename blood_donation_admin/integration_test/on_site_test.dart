// Goes through a day on site in the real app against the local emulators and
// the real security rules. Start and seed the emulators as in
// tool/emulator/main.dart, then build this file for the web and open it:
//   flutter build web --release -t integration_test/on_site_test.dart
// Results are printed to the browser's console. Build with --release and serve
// the folder; seed again before each run.
import 'package:blood_donation_admin/app.dart';
import 'package:blood_donation_admin/features/shell/admin_tab_bar.dart';
import 'package:blood_donation_admin/features/events/widgets/donation_tile.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

const _password = 'local-test-only';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await Firebase.initializeApp(
      options: const FirebaseOptions(apiKey: 'demo', appId: '1:1:web:demo', messagingSenderId: '1', projectId: 'demo-bd-admin'),
    );
    FirebaseFirestore.instance.useFirestoreEmulator('127.0.0.1', 8180);
    await FirebaseAuth.instance.useAuthEmulator('127.0.0.1', 9199);
    await FirebaseAuth.instance.setPersistence(Persistence.NONE);
  });

  Future<Map<String, dynamic>?> doc(String path) async =>
      (await FirebaseFirestore.instance.doc(path).get(const GetOptions(source: Source.server))).data();

  void step(String what) => debugPrint('STEP $what');

  testWidgets('a day on site', (tester) async {
    Future<void> until(Finder f, {int seconds = 15}) async {
      final end = DateTime.now().add(Duration(seconds: seconds));
      while (f.evaluate().isEmpty) {
        if (DateTime.now().isAfter(end)) {
          final seen = find.byType(Text).evaluate().map((e) => (e.widget as Text).data).whereType<String>().join(' | ');
          fail('Not shown: $f. On screen: $seen');
        }
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pump(const Duration(milliseconds: 300));
    }

    // Pages build only what is near the screen, so look further down too.
    Future<void> show(Finder f) async {
      await tester.pump(const Duration(milliseconds: 700));
      for (var i = 0; i < 12 && f.evaluate().isEmpty; i++) {
        if (i > 2 && find.byType(Scrollable).evaluate().isNotEmpty) {
          await tester.drag(find.byType(ListView).hitTestable().last, const Offset(0, -250), warnIfMissed: false);
        }
        await tester.pump(const Duration(milliseconds: 500));
      }
      await until(f);
      await tester.ensureVisible(f.first);
      await tester.pump(const Duration(milliseconds: 400));
    }

    Future<void> tap(Finder f) async {
      await show(f);
      await tester.tap(f.first);
      await tester.pump(const Duration(milliseconds: 600));
    }

    Future<void> tapTab(String name) => tap(find.descendant(of: find.byType(AdminTabBar), matching: find.text(name)));
    Future<void> tapText(String t) => tap(find.text(t));
    Finder field(String label) => find.byWidgetPredicate((w) =>
        w is TextField && ((w.decoration?.labelText ?? '') == label || (w.decoration?.hintText ?? '').startsWith(label)));
    Future<void> type(String label, String text) async {
      await until(field(label));
      await tester.ensureVisible(field(label).first);
      await tester.enterText(field(label).first, text);
      await tester.pump(const Duration(milliseconds: 200));
    }

    Future<void> signIn(String who) async {
      await type('Email', '$who@example.com');
      await type('Password', _password);
      await tapText('Sign in');
      await until(find.text("Today's events"));
    }

    // Below the camera, which a browser without one cannot use.
    Future<void> findDonor(String bloodNo) async {
      await type('Enter number', bloodNo);
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump(const Duration(milliseconds: 500));
    }

    Finder button(String label) => find.ancestor(of: find.text(label), matching: find.bySubtype<ButtonStyleButton>());
    Future<void> back() async {
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pageBack();
      await tester.pump(const Duration(milliseconds: 800));
    }

    // The runner outside takes a picture of the screen when it reads this.
    Future<void> shot(String name) async {
      await tester.pump(const Duration(milliseconds: 600));
      debugPrint('SHOT $name');
      await Future<void>.delayed(const Duration(milliseconds: 900));
      await tester.pump(const Duration(milliseconds: 100));
    }

    Future<void> measure({required String hb}) async {
      await type('Weight', '60');
      await type('Hb', hb);
      await type('BP systolic', '120');
      await type('BP diastolic', '80');
    }

    // Text typed by the test reaches the app in a release build only this way.
    tester.testTextInput.register();
    await tester.pumpWidget(const BloodDonationAdminApp());
    step('sign in, Today');
    await signIn('admin1');
    await until(find.text('Mega Blood Drive'));
    await until(find.textContaining('Hospital Kuala Lumpur'));
    expect(find.text('Scan in'), findsNothing);
    expect((await doc('admins/admin1'))?['lastLoginAt'], isNotNull);
    await shot('today');

    step('events: tabs, search, filters');
    await tapTab('Events');
    await until(find.text('Today 2'));
    expect(find.text('New Year Drive'), findsNothing);
    await shot('events');
    await type('Name, number', 'drive');
    await until(find.text('New Year Drive'));
    expect(find.text('Entered by mistake'), findsNothing, reason: 'voided events are hidden');
    await tap(find.byTooltip('Clear search'));
    await tapText('Upcoming 2');
    await until(find.text('Called Off Drive'));
    await tap(find.byTooltip('Filters'));
    await tapText('Johor');
    await shot('filters');
    await tapText('Show results');
    await until(find.text('Nothing matches your search and filters.'));
    await tapText('Clear filters');

    step('a future event cannot be scanned for');
    await tapText('New Year Drive');
    await until(find.textContaining('opens on the day'));
    expect(find.text('Scan donor'), findsNothing);
    await back();

    step('the event page is the workbench');
    await tapText('Today 2');
    await tapText('Mega Blood Drive');
    await until(find.text('Not here yet (2)'));
    await shot('event');
    await tapText('Scan donor');
    await until(find.textContaining('At Community Hall'));
    expect(find.byType(AdminTabBar), findsNothing, reason: 'the scanner fills the screen');

    step('a switched-off donor');
    await findDonor('BD-A00004');
    await until(find.textContaining('Two accounts for one person'));
    expect(find.text('Check in'), findsNothing);
    expect(find.text('Check in anyway'), findsNothing);
    await tapText('Scan next donor');

    step('check in goes straight back to the camera');
    await findDonor('BD-A00001');
    await until(find.text('Can donate'));
    expect(find.text('Record donation'), findsNothing, reason: 'one step at a time');
    await shot('scan_arrived');
    await tapText('Check in');
    await until(find.text('Nurul Aina checked in'));
    await until(find.textContaining('At Community Hall'));
    expect((await doc('checkIns/today1_d1'))?['checkedInBy'], 'admin1');

    step('scanned again: waiting');
    await findDonor('BD-A00001');
    await until(find.textContaining('Waiting just now'));
    await shot('scan_waiting');
    await tap(button('Record donation'));

    step('low Hb leads to a deferral');
    await measure(hb: '11.8');
    await tapText('Defer for this reason');
    await until(find.text('Defer donor'));
    await until(find.textContaining('Hb 11.8'));
    await tap(find.descendant(of: find.byType(AlertDialog), matching: find.byType(ElevatedButton)));
    await until(find.text('Nurul Aina deferred'));
    await until(find.text('On site'));
    final limit = await doc('donorLimits/ic_950312105678');
    expect(limit?['earliestDate'], isNotNull);
    expect(limit?['updatedBy'], 'admin1');

    step('scanned again: deferred here; then the right event is named');
    await tester.pump(const Duration(seconds: 4)); // the message at the foot goes
    await tapText('Scan donor');
    await findDonor('BD-A00001');
    await until(find.text('Deferred here'));
    expect(find.text('Record donation'), findsNothing);
    await tapText('Scan next donor');
    await findDonor('BD-A00002');
    await until(find.text('Booked at another event today'));
    await until(find.textContaining('Campus Drive'));
    await shot('scan_elsewhere');
    await tapText('Check in');
    await until(find.text('Tan Wei Jie checked in'));

    step('the waiting list opens the form; the bag is recorded');
    await back();
    await until(find.text('Waiting (1)'));
    await tester.pump(const Duration(seconds: 3));
    await shot('event_waiting');
    await tapText('Tan Wei Jie');
    await until(field('Weight'));
    expect(field('Volume'), findsNothing, reason: 'under More details');
    await measure(hb: '15');
    await until(find.textContaining('Whole blood · 450 ml · today'));
    await type('Bag No', 'w0000 26 111111');
    await shot('record');
    await tap(button('Record donation'));
    await until(find.textContaining('Donation recorded for Tan Wei Jie'));
    final bag = await doc('bloodBags/W000026111111');
    final recordId = bag!['recordId'] as String;
    final record = await doc('donationRecords/$recordId');
    expect(record?['haemoglobin'], 15);
    expect(record?['volumeMl'], 450);
    expect((await doc('donorLimits/ic_900101145677'))?['earliestDate'], isNotNull);

    step('names behind the numbers; own record opened');
    await until(find.text('Donated'));
    await tapText('Deferred');
    await until(find.text('Goh Li Na'));
    expect(find.byTooltip('Cancel deferral'), findsOneWidget, reason: "only the one admin1 recorded, not super1's");
    await shot('deferred');
    await back();
    await tapText('Donated');
    await tapText('Tan Wei Jie');

    step('moved to the event it was given at');
    await tapText('Edit');
    await until(find.byType(DropdownButtonFormField<String>));
    await tap(find.byType(DropdownButtonFormField<String>).first);
    await tap(find.textContaining('Campus Drive').last);
    await tapText('Save changes');
    await until(find.textContaining('Event Mega Blood Drive → Campus Drive'));
    await tapText('Recorded under the wrong event');
    await tap(find.descendant(of: find.byType(AlertDialog), matching: find.byType(ElevatedButton)));
    await until(find.text('Donation record updated'));
    final moved = await doc('donationRecords/$recordId');
    expect((moved?['eventId'], moved?['eventName'], moved?['location']), ('today2', 'Campus Drive', 'University Hall'));
    expect(await doc('checkIns/today1_d2'), isNull);
    expect((await doc('checkIns/today2_d2'))?['booked'], true);
    expect((await doc('bookings/d2_today2'))?['attendedAt'], isNotNull);
    final history = await FirebaseFirestore.instance.collection('donationRecords/$recordId/history').where('action', isEqualTo: 'edited').get();
    expect(history.docs.single.data()['changes'], {'eventName': {'from': 'Mega Blood Drive', 'to': 'Campus Drive'}});
    await shot('moved');

    step('a paper record after the event; a used bag is refused');
    await back(); // the list
    await back(); // the event
    await back();
    await tapText('Past 1');
    await tapText('Yesterday Drive');
    await tapText('Add a late or paper record');
    await findDonor('BD-A00003');
    await until(find.text('Kumar Raj'));
    await measure(hb: '15');
    await type('Bag No', 'W000026111111');
    await tapText('Record and next donor');
    await until(find.textContaining('already used for another donation'));
    await type('Bag No', 'W000026444444');
    await tapText('Record and next donor');
    await until(find.textContaining('Ready for the next donor'));
    final paper = await doc('donationRecords/${(await doc('bloodBags/W000026444444'))!['recordId']}');
    expect((paper?['donationDate'] as Timestamp).toDate().day, DateTime.now().subtract(const Duration(days: 1)).day);
    await back();
    await back();

    step('appeals stand under their blood bank');
    await tapTab('Appeals');
    await until(find.text('Active 3'));
    expect(button('Scan donor'), findsNWidgets(2), reason: 'one bank typed two ways is one bank');
    await shot('appeals');
    await tapText('Ended 1');
    await until(find.text('Fulfilled'));
    await tapText('Active 3');
    await tap(button('Scan donor'));

    step('a donor already in recovery, then one without a blood type');
    await findDonor('BD-A00002');
    await until(find.text('Cannot donate now'));
    await tapText('Scan next donor');
    await findDonor('BD-A00006');
    await until(find.text("What is the donor's blood type?"));
    expect(find.text('Record donation'), findsNothing);
    await tapText('B+');
    await until(find.textContaining('No appeal here needs B+'));
    await tapText('O−');
    await until(find.textContaining('Suggested'));
    await shot('appeal_choice');
    await tap(button('Record donation'));
    await until(find.textContaining('Emergency · APL-'));
    await measure(hb: '15');
    await type('Bag No', 'W000026222222');
    await until(find.textContaining('awaits the lab'));
    await shot('appeal_record');
    await tap(button('Record donation'));
    await until(find.textContaining('Donation recorded for Farah Idris'));
    expect((await doc('emergencyAppeals/ap1'))?['unitsCollected'], 2);
    await until(find.text('Active 2')); // full, so gone from the list

    step('cancel it from the appeal');
    await tapText('Ended 2');
    await tapText('Hospital Kuala Lumpur');
    await until(find.text('Donations recorded (1)'));
    await tap(find.byType(DonationTile));
    await tapText('Cancel record');
    await tapText('Entered twice');
    await tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('Cancel record')));
    await until(find.text('Donation record cancelled'));
    expect((await doc('emergencyAppeals/ap1'))?['unitsCollected'], 1);
    expect((await doc('donorLimits/ic_930303035554'))?['earliestDate'], isNull);

    step('scan from an appeal: that appeal first');
    await back();
    await tapText('Scan donor');
    await findDonor('BD-A00006');
    await tapText('O−');
    await until(find.textContaining('Suggested'));
    await tapText('Scan next donor');
    await back();
    await back();

    step("someone else's record cannot be changed by an admin; the report shows");
    await tapTab('Today');
    await until(find.text('Recent donations'));
    await tester.ensureVisible(find.text('Recent donations'));
    await tap(find.text('View all').last);
    await until(find.text('All donations'));
    await tester.pump(const Duration(seconds: 1));
    await tester.scrollUntilVisible(find.textContaining(RegExp(r'Drive 2$')), 300,
        scrollable: find.byType(Scrollable).last, maxScrolls: 200, duration: const Duration(milliseconds: 60));
    await tap(find.textContaining(RegExp(r'Drive 2$')));
    await until(find.text('Donor reported a problem'));
    await until(find.textContaining('Only whoever recorded this donation'));
    await back();
    await back();

    step('change password');
    Future<void> signOut() async {
      await tapTab('Account');
      await tapText('Sign out');
      await tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('Sign out')));
    }
    await tapTab('Account');
    await until(find.textContaining('Best on a computer'));
    await shot('account');
    await tapText('Change password');
    await type('Current password', 'wrong-one-1');
    await type('New password', 'changed-pass-2');
    await type('New password again', 'changed-pass-2');
    await tap(button('Change password'));
    await until(find.text('Your current password is not right.'));
    await type('Current password', _password);
    await tap(button('Change password'));
    await until(find.textContaining('Password changed'));

    step('staff see only what is on site');
    await tester.pump(const Duration(seconds: 4));
    await signOut();
    await signIn('staff1');
    await until(find.text('Donations you recorded'));
    expect(find.text('Donations today'), findsNothing);
    expect(find.textContaining('collection is low'), findsNothing);
    await shot('staff_today');
    await tapText('Mega Blood Drive');
    await until(find.text('On site'));
    expect(find.text('Donations recorded at this event'), findsNothing);
    await tapText('Deferred');
    await until(find.text('Goh Li Na'));
    expect(find.byTooltip('Cancel deferral'), findsNothing);
    // The rules say so too, not only the app.
    await expectLater(
      FirebaseFirestore.instance.doc('deferrals/other').update({'status': 'cancelled', 'cancelledBy': 'staff1', 'cancelledAt': Timestamp.now()}),
      throwsA(isA<FirebaseException>()),
    );
    await back();
    await back();
    await tapTab('Account');
    await until(find.text('Change password'));
    expect(find.text('Web console'), findsNothing);

    step('a super admin cancels any deferral and checks in a refused donor with a reason');
    await signOut();
    await signIn('super1');
    await tapText('Mega Blood Drive');
    await until(find.text('On site'));
    await tapText('Scan donor');
    await findDonor('BD-A00003');
    await until(find.text('Cannot donate now'));
    await shot('scan_refused');
    await tapText('Check in anyway');
    await tapText('Donor showed proof');
    await tap(find.descendant(of: find.byType(AlertDialog), matching: find.byType(ElevatedButton)));
    await until(find.text('Kumar Raj checked in'));
    expect((await doc('checkIns/today1_d3'))?['overrideReason'], 'Donor showed proof');
    await back();
    await tapText('Arrived');
    await until(find.text('Kumar Raj'));
    await shot('arrived');
    await tap(find.byTooltip('Undo check-in'));
    await tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('Undo check-in')));
    await until(find.text('Check-in of Kumar Raj undone'));
    await back();
    await tapText('Deferred');
    await until(find.text('Goh Li Na'));
    expect(find.byTooltip('Cancel deferral'), findsNWidgets(2));

    step('the event ends while a donor is on screen');
    await back();
    await tapText('Scan donor');
    await findDonor('BD-A00006');
    await tapText('Check in');
    await until(find.text('Farah Idris checked in'));
    await findDonor('BD-A00006');
    await until(find.textContaining('Waiting just now'));
    final batch = FirebaseFirestore.instance.batch();
    final log = FirebaseFirestore.instance.collection('auditLog').doc();
    batch.set(log, {
      'actorId': FirebaseAuth.instance.currentUser!.uid, 'at': FieldValue.serverTimestamp(), 'action': 'event.edit', 'targetId': 'today1'});
    batch.update(FirebaseFirestore.instance.doc('events/today1'),
        {'endTime': Timestamp.fromDate(DateTime.now().add(const Duration(seconds: 4))), 'logId': log.id});
    await batch.commit();
    await tester.pump(const Duration(milliseconds: 500));
    expect(field('Enter number'), findsOneWidget, reason: 'not over yet');
    await until(find.textContaining('This event ended at'));
    expect(button('Record donation'), findsOneWidget, reason: 'the donor on screen is finished first');
    await tapText('Scan next donor');
    expect(field('Enter number'), findsNothing);
    await shot('scan_ended');
    await tapText('Back to the event');
    await until(find.text('Completed'));
    await until(find.text('Waiting (1)'));
    expect(find.text('Scan donor'), findsNothing);
    expect(find.text('Add a late or paper record'), findsOneWidget);
    await shot('event_ended');
    await tapText('Farah Idris');
    await until(field('Weight'));
    await back();
    await tapTab('Today');
    await until(find.text('Completed'));
    expect(find.text('Ended'), findsNothing);
    await shot('today_ended');

    step('ALL DONE');
  }, timeout: const Timeout(Duration(minutes: 6)));
}
