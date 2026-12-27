import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../data/family_store.dart';
import '../data/format.dart';
import '../data/models.dart';
import 'entries_tab.dart';
import 'entry_form.dart';
import 'family_tab.dart';
import 'overview_tab.dart';
import 'repeats_screen.dart';

/// Runs a change without waiting for the server, and says so if it is refused.
void sendChange(BuildContext context, Future<void> change) {
  final messenger = ScaffoldMessenger.of(context);
  change.catchError((Object _) {
    messenger.showSnackBar(
      const SnackBar(content: Text('That change could not be saved.')),
    );
  });
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.store});

  final FamilyStore store;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final _members = widget.store.members();
  late DateTime _month;
  late Stream<List<Entry>> _entries;
  int _tab = 0;

  late final StreamSubscription<List<Repeat>> _repeatsSub;
  late final AppLifecycleListener _lifecycle;
  List<Repeat> _repeats = const [];
  // Months already sent, so a refused one is not sent over and over.
  final _sent = <String>{};

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _showMonth(DateTime(now.year, now.month));
    _repeatsSub = widget.store.repeats().listen((repeats) {
      _repeats = repeats;
      _addDueEntries();
    }, onError: (Object _) {});
    // The app can stay open in the background into the next month.
    _lifecycle = AppLifecycleListener(onResume: _addDueEntries);
  }

  @override
  void dispose() {
    _repeatsSub.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  void _addDueEntries() {
    for (final repeat in _repeats) {
      final dates = repeat.dueDates(DateTime.now());
      if (dates.isEmpty) continue;
      if (!_sent.add('${repeat.id} ${monthKey(dates.last)}')) continue;
      // Refused when another phone was first, which is fine.
      widget.store.addDueEntries(repeat, dates).ignore();
    }
  }

  void _showMonth(DateTime month) {
    _month = month;
    _entries = widget.store.entries(month);
  }

  Future<void> _openForm(List<Member> members, [Entry? entry]) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              EntryForm(store: widget.store, members: members, entry: entry),
        ),
      );

  @override
  Widget build(BuildContext context) => StreamBuilder<List<Member>>(
    stream: _members,
    builder: (context, snapshot) {
      final members = snapshot.data ?? const <Member>[];
      // Right after joining, the list can arrive before this person is in it.
      final ready = members.any((m) => m.id == widget.store.myId);
      return Scaffold(
        appBar: AppBar(
          title: Text(_tab == 2 ? 'Family' : 'Family Expenses'),
          actions: [
            if (ready && _tab == 1)
              IconButton(
                tooltip: 'Repeating entries',
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        RepeatsScreen(store: widget.store, members: members),
                  ),
                ),
                icon: const Icon(Icons.repeat),
              ),
          ],
          bottom: _tab == 2
              ? null
              : PreferredSize(
                  preferredSize: const Size.fromHeight(48),
                  child: _monthBar(),
                ),
        ),
        body: Column(
          children: [
            if (widget.store.isDemo)
              const ListTile(
                dense: true,
                leading: Icon(Icons.info_outline),
                title: Text('Demo with sample data. Nothing is saved.'),
              ),
            Expanded(
              child: snapshot.hasError
                  ? const Center(child: Text('Could not load your family.'))
                  : !ready
                  ? const Center(child: CircularProgressIndicator())
                  : _tab == 2
                  ? FamilyTab(store: widget.store, members: members)
                  : _monthBody(members),
            ),
          ],
        ),
        floatingActionButton: ready && _tab != 2
            ? FloatingActionButton.extended(
                onPressed: () => _openForm(members),
                icon: const Icon(Icons.add),
                label: const Text('Add'),
              )
            : null,
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.pie_chart_outline),
              label: 'Overview',
            ),
            NavigationDestination(
              icon: Icon(Icons.receipt_long_outlined),
              label: 'Entries',
            ),
            NavigationDestination(
              icon: Icon(Icons.group_outlined),
              label: 'Family',
            ),
          ],
        ),
      );
    },
  );

  Widget _monthBar() => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      IconButton(
        tooltip: 'Previous month',
        onPressed: () =>
            setState(() => _showMonth(DateTime(_month.year, _month.month - 1))),
        icon: const Icon(Icons.chevron_left),
      ),
      SizedBox(
        width: 180,
        child: Text(
          monthLabel(_month),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ),
      IconButton(
        tooltip: 'Next month',
        onPressed: () =>
            setState(() => _showMonth(DateTime(_month.year, _month.month + 1))),
        icon: const Icon(Icons.chevron_right),
      ),
    ],
  );

  Widget _monthBody(List<Member> members) => StreamBuilder<List<Entry>>(
    key: ValueKey(_month),
    stream: _entries,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return const Center(child: Text('Could not load the entries.'));
      }
      final entries = snapshot.data;
      if (entries == null) {
        return const Center(child: CircularProgressIndicator());
      }
      if (entries.isEmpty) {
        return const Center(
          child: Text('Nothing recorded this month.\nTap Add to begin.'),
        );
      }
      return _tab == 0
          ? OverviewTab(entries: entries, members: members)
          : EntriesTab(
              entries: entries,
              members: members,
              myId: widget.store.myId,
              onOpen: (entry) => _openForm(members, entry),
            );
    },
  );
}
