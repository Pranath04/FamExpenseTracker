import 'format.dart';

enum EntryType { income, expense }

const incomeCategories = [
  'Salary',
  'Business',
  'Allowance',
  'Rent received',
  'Interest',
  'Gift',
  'Other income',
];

const expenseCategories = [
  'Groceries',
  'Milk & vegetables',
  'Rent & EMI',
  'Electricity & bills',
  'Mobile & internet',
  'Fuel & travel',
  'Medical',
  'Education',
  'Clothes',
  'Eating out',
  'Festivals & gifts',
  'Household help',
  'Business costs',
  'Other expense',
];

const occupations = ['IT employee', 'Army', 'Business', 'Homemaker', 'Other'];

List<String> categoriesFor(EntryType type) =>
    type == EntryType.income ? incomeCategories : expenseCategories;

/// The income category offered first for a person with this occupation.
String usualIncomeFor(String occupation) => switch (occupation) {
  'Business' => 'Business',
  'IT employee' || 'Army' => 'Salary',
  _ => 'Other income',
};

class Member {
  const Member({
    required this.id,
    required this.name,
    required this.occupation,
  });

  final String id;
  final String name;
  final String occupation;
}

class Family {
  const Family({
    required this.id,
    required this.name,
    required this.createdBy,
    required this.joinOpen,
  });

  /// Also the code other people type in to join.
  final String id;
  final String name;
  final String createdBy;
  final bool joinOpen;
}

/// One amount of money that came in or went out.
class Entry {
  const Entry({
    required this.id,
    required this.type,
    required this.paise,
    required this.category,
    required this.memberId,
    required this.addedBy,
    required this.date,
    required this.createdAt,
    this.note = '',
  });

  /// Empty for an entry that has not been saved yet.
  final String id;
  final EntryType type;

  /// Whole paise, so that sums never pick up rounding errors.
  final int paise;
  final String category;

  /// Whose income or spending this is; [addedBy] is who typed it in.
  final String memberId;
  final String addedBy;
  final DateTime date;
  final DateTime createdAt;
  final String note;
}

/// An entry that comes back every month, such as a salary or the rent.
class Repeat {
  const Repeat({
    required this.id,
    required this.type,
    required this.paise,
    required this.category,
    required this.memberId,
    required this.addedBy,
    required this.day,
    required this.lastMonth,
    this.note = '',
  });

  /// Empty for a repeat that has not been saved yet.
  final String id;
  final EntryType type;
  final int paise;
  final String category;
  final String memberId;
  final String addedBy;

  /// Day of the month, 1 to 31. Shorter months use their last day.
  final int day;

  /// The latest month that already has its entry, as yyyy-MM.
  final String lastMonth;
  final String note;

  /// The dates up to [today] that still need an entry, oldest first.
  List<DateTime> dueDates(DateTime today) {
    final last = DateTime.parse('$lastMonth-01');
    final dates = <DateTime>[];
    // At most a year at a time, so one save always stays small.
    for (var i = 1; i <= 12; i++) {
      final daysInMonth = DateTime(last.year, last.month + i + 1, 0).day;
      final date = DateTime(
        last.year,
        last.month + i,
        day < daysInMonth ? day : daysInMonth,
      );
      if (date.isAfter(today)) break;
      dates.add(date);
    }
    return dates;
  }

  /// The entry for [date]. Its id is fixed by the month, so two phones adding
  /// it at the same time still make only one.
  Entry entryOn(DateTime date, {required String addedBy}) => Entry(
    id: '${id}_${monthKey(date)}',
    type: type,
    paise: paise,
    category: category,
    memberId: memberId,
    addedBy: addedBy,
    date: date,
    createdAt: DateTime.now(),
    note: note,
  );
}

/// Totals for a list of entries.
class Summary {
  Summary(Iterable<Entry> entries) {
    for (final e in entries) {
      final isIncome = e.type == EntryType.income;
      if (isIncome) {
        income += e.paise;
      } else {
        expense += e.paise;
      }
      _add(isIncome ? incomeByMember : expenseByMember, e.memberId, e.paise);
      _add(
        isIncome ? incomeByCategory : expenseByCategory,
        e.category,
        e.paise,
      );
    }
  }

  int income = 0;
  int expense = 0;
  final incomeByMember = <String, int>{};
  final expenseByMember = <String, int>{};
  final incomeByCategory = <String, int>{};
  final expenseByCategory = <String, int>{};

  int get balance => income - expense;

  static void _add(Map<String, int> totals, String key, int paise) =>
      totals.update(key, (v) => v + paise, ifAbsent: () => paise);
}
