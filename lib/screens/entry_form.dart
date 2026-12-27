import 'package:material_ui/material_ui.dart';

import '../data/family_store.dart';
import '../data/format.dart';
import '../data/models.dart';
import 'home_screen.dart';

class EntryForm extends StatefulWidget {
  const EntryForm({
    super.key,
    required this.store,
    required this.members,
    this.entry,
  });

  final FamilyStore store;
  final List<Member> members;

  /// The entry to change, or null to add a new one.
  final Entry? entry;

  @override
  State<EntryForm> createState() => _EntryFormState();
}

class _EntryFormState extends State<EntryForm> {
  final _form = GlobalKey<FormState>();
  late final _amount = TextEditingController(
    text: widget.entry == null
        ? ''
        : rupees(widget.entry!.paise).replaceAll('₹', ''),
  );
  late final _note = TextEditingController(text: widget.entry?.note);
  late EntryType _type = widget.entry?.type ?? EntryType.expense;
  late String _memberId = widget.entry?.memberId ?? widget.store.myId;
  late DateTime _date =
      widget.entry?.date ?? DateUtils.dateOnly(DateTime.now());
  late String? _category = widget.entry?.category;
  bool _repeats = false;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  String? get _usualCategory => _type == EntryType.income
      ? usualIncomeFor(
          widget.members.firstWhere((m) => m.id == _memberId).occupation,
        )
      : null;

  void _save() {
    if (!_form.currentState!.validate()) return;
    final old = widget.entry;
    sendChange(
      context,
      widget.store.saveEntry(
        Entry(
          id: old?.id ?? '',
          type: _type,
          paise: parseRupees(_amount.text)!,
          category: _category!,
          memberId: _memberId,
          addedBy: old?.addedBy ?? widget.store.myId,
          date: _date,
          createdAt: old?.createdAt ?? DateTime.now(),
          note: _note.text.trim(),
        ),
      ),
    );
    if (_repeats) {
      sendChange(
        context,
        widget.store.addRepeat(
          Repeat(
            id: '',
            type: _type,
            paise: parseRupees(_amount.text)!,
            category: _category!,
            memberId: _memberId,
            addedBy: widget.store.myId,
            day: _date.day,
            lastMonth: monthKey(_date),
            note: _note.text.trim(),
          ),
        ),
      );
    }
    Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this entry?'),
        content: const Text('It will be removed for the whole family.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    sendChange(context, widget.store.deleteEntry(widget.entry!.id));
    Navigator.of(context).pop();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 1, 12, 31),
    );
    if (picked != null) setState(() => _date = picked);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.entry == null ? 'Add entry' : 'Change entry'),
      actions: [
        if (widget.entry != null)
          IconButton(
            tooltip: 'Delete',
            onPressed: _delete,
            icon: const Icon(Icons.delete_outline),
          ),
      ],
    ),
    body: SafeArea(
      child: Form(
        key: _form,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              SegmentedButton<EntryType>(
                segments: const [
                  ButtonSegment(
                    value: EntryType.expense,
                    label: Text('Expense'),
                  ),
                  ButtonSegment(value: EntryType.income, label: Text('Income')),
                ],
                selected: {_type},
                onSelectionChanged: (s) => setState(() {
                  _type = s.first;
                  _category = _usualCategory;
                }),
              ),
              TextFormField(
                key: const Key('amount'),
                controller: _amount,
                autofocus: widget.entry == null,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                style: Theme.of(context).textTheme.headlineSmall,
                decoration: const InputDecoration(
                  labelText: 'Amount',
                  prefixText: '₹ ',
                ),
                validator: (v) => parseRupees(v ?? '') == null
                    ? 'Enter an amount, like 250 or 99.50'
                    : null,
              ),
              DropdownButtonFormField<String>(
                // A new key makes the field show a category set from outside.
                key: ValueKey('$_type $_category'),
                initialValue: _category,
                decoration: InputDecoration(
                  labelText: _type == EntryType.income ? 'Source' : 'Category',
                ),
                items: [
                  for (final c in categoriesFor(_type))
                    DropdownMenuItem(value: c, child: Text(c)),
                ],
                validator: (v) => v == null ? 'Choose one' : null,
                onChanged: (v) => setState(() => _category = v),
              ),
              DropdownButtonFormField<String>(
                initialValue: _memberId,
                decoration: InputDecoration(
                  labelText: _type == EntryType.income
                      ? 'Whose income'
                      : 'Who spent it',
                ),
                items: [
                  for (final m in widget.members)
                    DropdownMenuItem(value: m.id, child: Text(m.name)),
                ],
                onChanged: (v) => setState(() {
                  final wasUsual = _category == _usualCategory;
                  _memberId = v!;
                  if (wasUsual) _category = _usualCategory;
                }),
              ),
              OutlinedButton.icon(
                onPressed: _pickDate,
                icon: const Icon(Icons.calendar_today),
                label: Text('${dayLabel(_date)} ${_date.year}'),
              ),
              if (widget.entry == null)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Repeat every month'),
                  subtitle: Text('Added by itself on day ${_date.day}'),
                  value: _repeats,
                  onChanged: (v) => setState(() => _repeats = v),
                ),
              TextFormField(
                key: const Key('note'),
                controller: _note,
                maxLength: 200,
                decoration: const InputDecoration(labelText: 'Note (optional)'),
              ),
              FilledButton(onPressed: _save, child: const Text('Save')),
            ],
          ),
        ),
      ),
    ),
  );
}
