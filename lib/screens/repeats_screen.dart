import 'package:material_ui/material_ui.dart';

import '../data/family_store.dart';
import '../data/format.dart';
import '../data/models.dart';
import 'home_screen.dart';

/// Lists the entries that repeat every month, to change or stop them.
class RepeatsScreen extends StatefulWidget {
  const RepeatsScreen({super.key, required this.store, required this.members});

  final FamilyStore store;
  final List<Member> members;

  @override
  State<RepeatsScreen> createState() => _RepeatsScreenState();
}

class _RepeatsScreenState extends State<RepeatsScreen> {
  late final _repeats = widget.store.repeats();

  Future<void> _open(Repeat repeat) async {
    final change = await showDialog<Future<void> Function()>(
      context: context,
      builder: (_) => _RepeatDialog(store: widget.store, repeat: repeat),
    );
    if (change != null && mounted) sendChange(context, change());
  }

  @override
  Widget build(BuildContext context) {
    final names = {for (final m in widget.members) m.id: m.name};
    final myId = widget.store.myId;
    return Scaffold(
      appBar: AppBar(title: const Text('Repeating entries')),
      body: StreamBuilder<List<Repeat>>(
        stream: _repeats,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('Could not load this list.'));
          }
          final repeats = snapshot.data;
          if (repeats == null) {
            return const Center(child: CircularProgressIndicator());
          }
          if (repeats.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Nothing repeats yet. When you add an entry, turn on '
                  '"Repeat every month".',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          return ListView(
            children: [
              for (final r in [
                ...repeats,
              ]..sort((a, b) => a.day.compareTo(b.day)))
                ListTile(
                  title: Text(r.category),
                  subtitle: Text(
                    [
                      names[r.memberId] ?? 'Unknown',
                      'day ${r.day}',
                      if (r.note.isNotEmpty) r.note,
                    ].join(' · '),
                  ),
                  trailing: Text(
                    '${r.type == EntryType.income ? '+' : '−'}'
                    '${rupees(r.paise)}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  onTap: r.addedBy == myId || r.memberId == myId
                      ? () => _open(r)
                      : null,
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Closes with the change to make, or null when cancelled.
class _RepeatDialog extends StatefulWidget {
  const _RepeatDialog({required this.store, required this.repeat});

  final FamilyStore store;
  final Repeat repeat;

  @override
  State<_RepeatDialog> createState() => _RepeatDialogState();
}

class _RepeatDialogState extends State<_RepeatDialog> {
  late final _amount = TextEditingController(
    text: rupees(widget.repeat.paise).replaceAll('₹', ''),
  );
  bool _bad = false;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _close(Future<void> Function() change) => Navigator.pop(context, change);

  @override
  Widget build(BuildContext context) {
    final id = widget.repeat.id;
    return AlertDialog(
      title: Text(widget.repeat.category),
      content: TextField(
        controller: _amount,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: 'Amount from now on',
          prefixText: '₹ ',
          helperText: 'Past entries do not change',
          errorText: _bad ? 'Enter an amount, like 250 or 99.50' : null,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => _close(() => widget.store.deleteRepeat(id)),
          child: const Text('Stop repeating'),
        ),
        FilledButton(
          onPressed: () {
            final paise = parseRupees(_amount.text);
            if (paise == null) {
              setState(() => _bad = true);
            } else if (paise == widget.repeat.paise) {
              Navigator.pop(context);
            } else {
              _close(() => widget.store.setRepeatAmount(id, paise));
            }
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
