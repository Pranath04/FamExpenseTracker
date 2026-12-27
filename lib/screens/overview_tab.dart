import 'package:material_ui/material_ui.dart';

import '../data/format.dart';
import '../data/models.dart';
import '../theme.dart';

class OverviewTab extends StatelessWidget {
  const OverviewTab({super.key, required this.entries, required this.members});

  final List<Entry> entries;
  final List<Member> members;

  @override
  Widget build(BuildContext context) {
    final sum = Summary(entries);
    final text = Theme.of(context).textTheme;
    final income = incomeColor(context);
    final expense = expenseColor(context);
    // One scale for all people, so their bars can be compared.
    final memberMax = [
      ...sum.incomeByMember.values,
      ...sum.expenseByMember.values,
    ].fold(0, (a, b) => a > b ? a : b);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: [
        Text(sum.balance < 0 ? 'Overspent by' : 'Left over'),
        Text(
          rupees(sum.balance.abs()),
          style: text.displaySmall?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: _Total('Income', sum.income, income)),
            Expanded(child: _Total('Expenses', sum.expense, expense)),
          ],
        ),
        const _Heading('By person'),
        for (final m in members) ...[
          Text('${m.name} · ${m.occupation}'),
          _Bar('Income', sum.incomeByMember[m.id] ?? 0, memberMax, income),
          _Bar('Expenses', sum.expenseByMember[m.id] ?? 0, memberMax, expense),
          const SizedBox(height: 12),
        ],
        if (sum.income > 0) ...[
          const _Heading('Income sources'),
          ..._ranked(sum.incomeByCategory, income),
        ],
        if (sum.expense > 0) ...[
          const _Heading('Where it was spent'),
          ..._ranked(sum.expenseByCategory, expense),
        ],
      ],
    );
  }

  Iterable<Widget> _ranked(Map<String, int> totals, Color color) {
    final rows = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return rows.map((r) => _Bar(r.key, r.value, rows.first.value, color));
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 8),
    child: Text(title, style: Theme.of(context).textTheme.titleLarge),
  );
}

class _Total extends StatelessWidget {
  const _Total(this.label, this.paise, this.color);

  final String label;
  final int paise;
  final Color color;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        spacing: 6,
        children: [
          Icon(Icons.circle, size: 10, color: color),
          Text(label),
        ],
      ),
      Text(rupees(paise), style: Theme.of(context).textTheme.titleLarge),
    ],
  );
}

class _Bar extends StatelessWidget {
  const _Bar(this.label, this.paise, this.max, this.color);

  final String label;
  final int paise;
  final int max;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 2,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(label, style: Theme.of(context).textTheme.bodyMedium),
            ),
            Text(rupees(paise)),
          ],
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: max == 0 ? 0 : paise / max,
            child: Container(
              height: 8,
              decoration: BoxDecoration(
                color: color,
                borderRadius: const BorderRadius.horizontal(
                  right: Radius.circular(4),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
