import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/family_store.dart';
import '../data/models.dart';
import 'account_gate.dart';
import 'home_screen.dart';

class FamilyTab extends StatefulWidget {
  const FamilyTab({super.key, required this.store, required this.members});

  final FamilyStore store;
  final List<Member> members;

  @override
  State<FamilyTab> createState() => _FamilyTabState();
}

class _FamilyTabState extends State<FamilyTab> {
  late final _family = widget.store.family();

  Future<void> _editMe(Member me) async {
    final result = await showDialog<(String, String)>(
      context: context,
      builder: (_) => _ProfileDialog(me: me),
    );
    if (result == null || !mounted) return;
    sendChange(context, widget.store.updateMyProfile(result.$1, result.$2));
  }

  @override
  Widget build(BuildContext context) => ListView(
    children: [
      for (final m in widget.members)
        ListTile(
          leading: CircleAvatar(
            child: Text(m.name.characters.first.toUpperCase()),
          ),
          title: Text(m.id == widget.store.myId ? '${m.name} (you)' : m.name),
          subtitle: Text(m.occupation),
          trailing: m.id == widget.store.myId
              ? IconButton(
                  tooltip: 'Change your details',
                  onPressed: () => _editMe(m),
                  icon: const Icon(Icons.edit_outlined),
                )
              : null,
        ),
      const Divider(),
      StreamBuilder<Family>(
        stream: _family,
        builder: (context, snapshot) {
          final family = snapshot.data;
          if (family == null) return const SizedBox.shrink();
          final isOwner = family.createdBy == widget.store.myId;
          return Column(
            children: [
              if (family.joinOpen)
                ListTile(
                  title: Text('Code to join ${family.name}'),
                  subtitle: Text(
                    family.id,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  trailing: IconButton(
                    tooltip: 'Copy code',
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: family.id));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Code copied')),
                      );
                    },
                    icon: const Icon(Icons.copy),
                  ),
                ),
              if (isOwner)
                SwitchListTile(
                  title: const Text('Let new people join'),
                  subtitle: const Text(
                    'Turn this off once everyone in the family is in.',
                  ),
                  value: family.joinOpen,
                  onChanged: (v) =>
                      sendChange(context, widget.store.setJoinOpen(v)),
                ),
            ],
          );
        },
      ),
      if (!widget.store.isDemo)
        ListTile(
          leading: const Icon(Icons.logout),
          title: const Text('Sign out'),
          onTap: widget.store.signOut,
        ),
    ],
  );
}

class _ProfileDialog extends StatefulWidget {
  const _ProfileDialog({required this.me});

  final Member me;

  @override
  State<_ProfileDialog> createState() => _ProfileDialogState();
}

class _ProfileDialogState extends State<_ProfileDialog> {
  late final _name = TextEditingController(text: widget.me.name);
  late String _occupation = widget.me.occupation;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Your details'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 16,
      children: [
        TextField(
          controller: _name,
          maxLength: 40,
          decoration: const InputDecoration(labelText: 'Your name'),
        ),
        OccupationField(value: _occupation, onChanged: (v) => _occupation = v),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          final name = _name.text.trim();
          if (name.isNotEmpty) Navigator.pop(context, (name, _occupation));
        },
        child: const Text('Save'),
      ),
    ],
  );
}
