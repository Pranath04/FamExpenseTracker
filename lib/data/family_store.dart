import 'dart:async';

import 'models.dart';

/// Everything the screens need to read and change one family's data.
///
/// Changes to entries and profiles complete only once the server has them, so
/// screens must not wait for them: offline, that can take days. The change
/// itself shows up in the streams at once.
abstract class FamilyStore {
  String get myId;
  bool get isDemo;

  Stream<Family> family();
  Stream<List<Member>> members();

  /// Entries for the calendar month containing [month], newest first.
  Stream<List<Entry>> entries(DateTime month);

  /// Adds the entry when its id is empty, otherwise replaces it.
  Future<void> saveEntry(Entry entry);
  Future<void> deleteEntry(String id);
  Future<void> updateMyProfile(String name, String occupation);
  Future<void> setJoinOpen(bool open);
  Future<void> signOut();
}

List<Entry> newestFirst(Iterable<Entry> entries) =>
    entries.toList()..sort((a, b) {
      final byDay = b.date.compareTo(a.date);
      return byDay != 0 ? byDay : b.createdAt.compareTo(a.createdAt);
    });

/// Sample data kept in memory, used until Firebase is set up.
class DemoStore implements FamilyStore {
  DemoStore({DateTime? today}) {
    final now = today ?? DateTime.now();
    void add(
      EntryType type,
      int rupees,
      String category,
      String member,
      int daysAgo, [
      String note = '',
    ]) {
      final day = DateTime(now.year, now.month, now.day - daysAgo);
      _entries.add(
        Entry(
          id: 'demo${_nextId++}',
          type: type,
          paise: rupees * 100,
          category: category,
          memberId: member,
          addedBy: member,
          date: day,
          createdAt: day,
          note: note,
        ),
      );
    }

    const income = EntryType.income;
    const expense = EntryType.expense;
    add(income, 85000, 'Salary', 'me', 6);
    add(income, 62000, 'Salary', 'brother', 5);
    add(income, 48000, 'Business', 'father', 3, 'Shop sales');
    add(income, 1500, 'Interest', 'mother', 2);
    add(expense, 18500, 'Rent & EMI', 'me', 5);
    add(expense, 12000, 'Business costs', 'father', 4, 'New stock');
    add(expense, 6400, 'Groceries', 'mother', 3);
    add(expense, 2350, 'Electricity & bills', 'father', 2);
    add(expense, 1800, 'Fuel & travel', 'brother', 1);
    add(expense, 640, 'Milk & vegetables', 'mother', 0);
    add(expense, 1250, 'Medical', 'mother', 0, 'Tablets');
  }

  final _entries = <Entry>[];
  final _changes = StreamController<void>.broadcast();
  int _nextId = 1;
  var _members = const [
    Member(id: 'me', name: 'Me', occupation: 'IT employee'),
    Member(id: 'brother', name: 'Brother', occupation: 'Army'),
    Member(id: 'father', name: 'Father', occupation: 'Business'),
    Member(id: 'mother', name: 'Mother', occupation: 'Homemaker'),
  ];
  bool _joinOpen = true;

  @override
  String get myId => 'me';
  @override
  bool get isDemo => true;

  Stream<T> _watch<T>(T Function() read) => Stream.multi((out) {
    out.add(read());
    final sub = _changes.stream.listen((_) => out.add(read()));
    out.onCancel = sub.cancel;
  });

  @override
  Stream<Family> family() => _watch(
    () => Family(
      id: 'DEMOCODE',
      name: 'My family',
      createdBy: 'me',
      joinOpen: _joinOpen,
    ),
  );

  @override
  Stream<List<Member>> members() => _watch(() => _members);

  @override
  Stream<List<Entry>> entries(DateTime month) => _watch(
    () => newestFirst(
      _entries.where(
        (e) => e.date.year == month.year && e.date.month == month.month,
      ),
    ),
  );

  @override
  Future<void> saveEntry(Entry entry) async {
    if (entry.id.isNotEmpty) _entries.removeWhere((e) => e.id == entry.id);
    _entries.add(
      Entry(
        id: entry.id.isEmpty ? 'demo${_nextId++}' : entry.id,
        type: entry.type,
        paise: entry.paise,
        category: entry.category,
        memberId: entry.memberId,
        addedBy: entry.addedBy,
        date: entry.date,
        createdAt: entry.createdAt,
        note: entry.note,
      ),
    );
    _changes.add(null);
  }

  @override
  Future<void> deleteEntry(String id) async {
    _entries.removeWhere((e) => e.id == id);
    _changes.add(null);
  }

  @override
  Future<void> updateMyProfile(String name, String occupation) async {
    _members = [
      Member(id: myId, name: name, occupation: occupation),
      ..._members.where((m) => m.id != myId),
    ];
    _changes.add(null);
  }

  @override
  Future<void> setJoinOpen(bool open) async {
    _joinOpen = open;
    _changes.add(null);
  }

  @override
  Future<void> signOut() async {}
}
