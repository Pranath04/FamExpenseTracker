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
