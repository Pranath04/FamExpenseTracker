import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:fam_expense_tracker/data/family_store.dart';
import 'package:fam_expense_tracker/data/firebase_store.dart';
import 'package:fam_expense_tracker/data/format.dart';
import 'package:fam_expense_tracker/data/models.dart';
import 'package:fam_expense_tracker/main.dart';
import 'package:fam_expense_tracker/screens/home_screen.dart';

Entry entry(String date, {String id = '', int paise = 100}) => Entry(
  id: id,
  type: EntryType.expense,
  paise: paise,
  category: 'Groceries',
  memberId: 'a',
  addedBy: 'a',
  date: DateTime.parse(date),
  createdAt: DateTime(2026),
);

/// Sample data dated around the 20th, so it never spills into another month.
Future<DemoStore> pumpApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(400, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final now = DateTime.now();
  final store = DemoStore(today: DateTime(now.year, now.month, 20));
  await tester.pumpWidget(FamilyExpensesApp(home: HomeScreen(store: store)));
  await tester.pumpAndSettle();
  return store;
}

void main() {
  test('rupees use Indian grouping and show paise only when present', () {
    expect(rupees(12500000), '₹1,25,000');
    expect(rupees(12500050), '₹1,25,000.50');
  });

  test('amounts are read exactly, and bad ones are refused', () {
    expect(parseRupees('1,25,000.5'), 12500050);
    expect(parseRupees('0.29'), 29);
    for (final bad in ['', '0', '-5', '1.234', 'abc', '1.']) {
      expect(parseRupees(bad), isNull, reason: bad);
    }
  });

  test('Firestore: create, join, and entries kept to their month', () async {
    final db = FakeFirebaseFirestore();
    await FamilyMembership(db, 'a').create('Home', 'Asha', 'Business');
    final id = (await FamilyMembership(db, 'a').familyId().first)!;
    expect(id, hasLength(10));
    await FamilyMembership(db, 'b').join(id.toLowerCase(), 'Bala', 'Army');
    expect(await FamilyMembership(db, 'b').familyId().first, id);

    final store = FirebaseStore(
      db: db,
      familyId: id,
      myId: 'a',
      onSignOut: () async {},
    );
    expect((await store.members().first).map((m) => m.name), ['Asha', 'Bala']);

    for (final day in [
      '2026-11-30',
      '2026-12-01',
      '2026-12-31',
      '2027-01-01',
    ]) {
      await store.saveEntry(entry(day));
    }
    final december = await store.entries(DateTime(2026, 12)).first;
    expect(december.map((e) => dayKey(e.date)), ['2026-12-31', '2026-12-01']);

    await store.saveEntry(
      entry('2026-12-31', id: december.first.id, paise: 777),
    );
    final changed = await store.entries(DateTime(2026, 12)).first;
    expect(changed.map((e) => e.paise), [777, 100]);
    await store.deleteEntry(changed.first.id);
    expect(await store.entries(DateTime(2026, 12)).first, hasLength(1));
  });

  test('repeats fall due once a month, on the last day of short months', () {
    const rent = Repeat(
      id: 'r',
      type: EntryType.expense,
      paise: 100,
      category: 'Rent & EMI',
      memberId: 'a',
      addedBy: 'a',
      day: 31,
      lastMonth: '2026-12',
    );
    List<String> due(DateTime today) =>
        rent.dueDates(today).map(dayKey).toList();
    expect(due(DateTime(2026, 12, 31)), isEmpty);
    expect(due(DateTime(2027, 1, 30, 23)), isEmpty);
    expect(due(DateTime(2027, 1, 31)), ['2027-01-31']);
    expect(due(DateTime(2027, 3, 31)), [
      '2027-01-31',
      '2027-02-28',
      '2027-03-31',
    ]);
  });

  testWidgets('Firestore: opening the app adds missed months once', (
    tester,
  ) async {
    final db = FakeFirebaseFirestore();
    final now = DateTime.now();
    final store = FirebaseStore(
      db: db,
      familyId: 'F',
      myId: 'a',
      onSignOut: () async {},
    );
    final family = db.collection('families').doc('F');
    await tester.runAsync(() async {
      await family.set({'name': 'Home', 'createdBy': 'a', 'joinOpen': true});
      await family.collection('members').doc('a').set({
        'name': 'Asha',
        'occupation': 'Business',
      });
      await store.addRepeat(
        Repeat(
          id: '',
          type: EntryType.income,
          paise: 5000,
          category: 'Salary',
          memberId: 'a',
          addedBy: 'a',
          day: 1,
          lastMonth: monthKey(DateTime(now.year, now.month - 2)),
        ),
      );
    });
    Future<int> count() async =>
        (await tester.runAsync(() => family.collection('entries').get()))!
            .docs
            .length;

    await tester.pumpWidget(FamilyExpensesApp(home: HomeScreen(store: store)));
    await tester.pumpAndSettle();
    expect(await count(), 2);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(FamilyExpensesApp(home: HomeScreen(store: store)));
    await tester.pumpAndSettle();
    expect(await count(), 2);
  });

  testWidgets('make an entry repeat, change its amount, stop it', (
    tester,
  ) async {
    final store = await pumpApp(tester);
    Future<List<Repeat>> mine() async =>
        (await tester.runAsync(() => store.repeats().first))!
            .where((r) => r.category == 'Salary')
            .toList();

    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Income'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('amount')), '700');
    await tester.tap(find.text('Repeat every month'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect((await mine()).single.paise, 70000);

    await tester.tap(find.text('Entries'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Repeating entries'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salary'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '800');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect((await mine()).single.paise, 80000);

    await tester.tap(find.text('Salary'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Stop repeating'));
    await tester.pumpAndSettle();
    expect(await mine(), isEmpty);
  });

  testWidgets('overview adds up the month', (tester) async {
    await pumpApp(tester);
    expect(find.text('₹1,96,500'), findsOneWidget); // income
    expect(find.text('₹42,940'), findsOneWidget); // expenses
    expect(find.text('₹1,53,560'), findsOneWidget); // left over
  });

  testWidgets('add income, change it, delete it', (tester) async {
    final store = await pumpApp(tester);
    final now = DateTime.now();
    // Outside the fake clock, where waiting on a stream would never finish.
    Future<List<Entry>> saved() async {
      final all = await tester.runAsync(() => store.entries(now).first);
      return all!.where((e) => e.note == 'Bonus').toList();
    }

    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Enter an amount'), findsOneWidget);
    expect(find.text('Choose one'), findsOneWidget);

    await tester.tap(find.text('Income'));
    await tester.pumpAndSettle();
    expect(find.text('Salary'), findsOneWidget); // usual for an IT employee
    await tester.enterText(find.byKey(const Key('amount')), '5000.50');
    await tester.enterText(find.byKey(const Key('note')), 'Bonus');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect((await saved()).single.paise, 500050);

    await tester.tap(find.text('Entries'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Me · Bonus'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('amount')), '6000');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect((await saved()).single.paise, 600000);

    await tester.tap(find.text('Me · Bonus'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(await saved(), isEmpty);
  });

  testWidgets('usual income source follows the person', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Income'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Me'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Father').last);
    await tester.pumpAndSettle();
    expect(find.text('Business'), findsOneWidget);
  });

  testWidgets("someone else's entry cannot be opened", (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Entries'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Father · Shop sales'));
    await tester.pumpAndSettle();
    expect(find.text('Change entry'), findsNothing);
  });
}
