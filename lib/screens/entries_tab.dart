import 'package:material_ui/material_ui.dart';

import '../data/format.dart';
import '../data/models.dart';
import '../theme.dart';

class EntriesTab extends StatelessWidget {
  const EntriesTab({
    super.key,
    required this.entries,
    required this.members,
    required this.myId,
    required this.onOpen,
  });

  /// Newest first.
  final List<Entry> entries;
  final List<Member> members;
  final String myId;
  final ValueChanged<Entry> onOpen;

  @override
  Widget build(BuildContext context) {
    final names = {for (final m in members) m.id: m.name};
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 96),
      itemCount: entries.length,
      itemBuilder: (context, i) {
        final e = entries[i];
        final isIncome = e.type == EntryType.income;
        final canChange = e.addedBy == myId || e.memberId == myId;
        final startsDay = i == 0 || entries[i - 1].date != e.date;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (startsDay)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Text(
                  dayLabel(e.date),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
            ListTile(
              leading: Icon(
                isIncome ? Icons.south_west : Icons.north_east,
                color: isIncome ? incomeColor(context) : expenseColor(context),
                semanticLabel: isIncome ? 'Income' : 'Expense',
              ),
              title: Text(e.category),
              subtitle: Text(
                [
                  names[e.memberId] ?? 'Unknown',
                  if (e.note.isNotEmpty) e.note,
                ].join(' · '),
              ),
              trailing: Text(
                '${isIncome ? '+' : '−'}${rupees(e.paise)}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              onTap: canChange ? () => onOpen(e) : null,
            ),
          ],
        );
      },
    );
  }
}
