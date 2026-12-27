import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'family_store.dart';
import 'format.dart';
import 'models.dart';

/// Family data in Cloud Firestore:
///
///     users/{uid}                          familyId
///     families/{familyId}                  name, createdBy, joinOpen
///     families/{familyId}/members/{uid}    name, occupation
///     families/{familyId}/entries/{id}     see [entryToMap]
///     families/{familyId}/repeats/{id}     see [addRepeat]
///
/// firestore.rules checks the same field names and must change with them.
class FirebaseStore implements FamilyStore {
  FirebaseStore({
    required FirebaseFirestore db,
    required this.familyId,
    required this.myId,
    required this.onSignOut,
  }) : _family = db.collection('families').doc(familyId);

  final String familyId;
  @override
  final String myId;
  final DocumentReference<Map<String, dynamic>> _family;
  final Future<void> Function() onSignOut;

  @override
  bool get isDemo => false;

  CollectionReference<Map<String, dynamic>> get _entries =>
      _family.collection('entries');

  @override
  Stream<Family> family() =>
      _family.snapshots().where((doc) => doc.exists).map((doc) {
        final data = doc.data()!;
        return Family(
          id: doc.id,
          name: data['name'] as String,
          createdBy: data['createdBy'] as String,
          joinOpen: data['joinOpen'] as bool,
        );
      });

  @override
  Stream<List<Member>> members() => _family
      .collection('members')
      .snapshots()
      .map(
        (docs) => [
          for (final doc in docs.docs)
            Member(
              id: doc.id,
              name: doc['name'] as String,
              occupation: doc['occupation'] as String,
            ),
        ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())),
      );

  @override
  Stream<List<Entry>> entries(DateTime month) => _entries
      .where(
        'date',
        isGreaterThanOrEqualTo: dayKey(DateTime(month.year, month.month)),
      )
      .where('date', isLessThan: dayKey(DateTime(month.year, month.month + 1)))
      .snapshots()
      .map((docs) => newestFirst(docs.docs.map(_entryFromDoc)));

  @override
  Future<void> saveEntry(Entry entry) =>
      _entries.doc(entry.id.isEmpty ? null : entry.id).set(entryToMap(entry));

  @override
  Future<void> deleteEntry(String id) => _entries.doc(id).delete();

  CollectionReference<Map<String, dynamic>> get _repeats =>
      _family.collection('repeats');

  @override
  Stream<List<Repeat>> repeats() => _repeats.snapshots().map(
    (docs) => [
      for (final doc in docs.docs)
        Repeat(
          id: doc.id,
          type: EntryType.values.byName(doc['type'] as String),
          paise: doc['paise'] as int,
          category: doc['category'] as String,
          memberId: doc['memberId'] as String,
          addedBy: doc['addedBy'] as String,
          day: doc['day'] as int,
          lastMonth: doc['lastMonth'] as String,
          note: doc['note'] as String,
        ),
    ],
  );

  @override
  Future<void> addRepeat(Repeat repeat) => _repeats.doc().set({
    'type': repeat.type.name,
    'paise': repeat.paise,
    'category': repeat.category,
    'memberId': repeat.memberId,
    'addedBy': repeat.addedBy,
    'day': repeat.day,
    'lastMonth': repeat.lastMonth,
    'note': repeat.note,
  });

  @override
  Future<void> setRepeatAmount(String id, int paise) =>
      _repeats.doc(id).update({'paise': paise});

  @override
  Future<void> deleteRepeat(String id) => _repeats.doc(id).delete();

  // One batch: the rules refuse it whole when another phone was first, so an
  // entry that someone has since changed or deleted is never put back.
  @override
  Future<void> addDueEntries(Repeat repeat, List<DateTime> dates) {
    final batch = _family.firestore.batch()
      ..update(_repeats.doc(repeat.id), {'lastMonth': monthKey(dates.last)});
    for (final date in dates) {
      final entry = repeat.entryOn(date, addedBy: myId);
      batch.set(_entries.doc(entry.id), entryToMap(entry));
    }
    return batch.commit();
  }

  @override
  Future<void> updateMyProfile(String name, String occupation) => _family
      .collection('members')
      .doc(myId)
      .update({'name': name, 'occupation': occupation});

  @override
  Future<void> setJoinOpen(bool open) => _family.update({'joinOpen': open});

  @override
  Future<void> signOut() => onSignOut();
}

Map<String, dynamic> entryToMap(Entry e) => {
  'type': e.type.name,
  'paise': e.paise,
  'category': e.category,
  'memberId': e.memberId,
  'addedBy': e.addedBy,
  'date': dayKey(e.date),
  'createdAt': Timestamp.fromDate(e.createdAt),
  'note': e.note,
};

Entry _entryFromDoc(QueryDocumentSnapshot<Map<String, dynamic>> doc) => Entry(
  id: doc.id,
  type: EntryType.values.byName(doc['type'] as String),
  paise: doc['paise'] as int,
  category: doc['category'] as String,
  memberId: doc['memberId'] as String,
  addedBy: doc['addedBy'] as String,
  date: DateTime.parse(doc['date'] as String),
  createdAt: (doc['createdAt'] as Timestamp).toDate(),
  note: doc['note'] as String,
);

/// Creating or joining a family. Unlike entries, these need a connection.
class FamilyMembership {
  FamilyMembership(this._db, this._uid);

  final FirebaseFirestore _db;
  final String _uid;

  static const _timeout = Duration(seconds: 20);

  // No 0/O or 1/I/L, so a code can be read out over the phone.
  static const _alphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';

  static String newCode([Random? random]) {
    final r = random ?? Random.secure();
    return List.generate(
      10,
      (_) => _alphabet[r.nextInt(_alphabet.length)],
    ).join();
  }

  static String cleanCode(String typed) =>
      typed.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');

  /// The family this account belongs to, or null when it has none yet.
  Stream<String?> familyId() => _db
      .collection('users')
      .doc(_uid)
      .snapshots(includeMetadataChanges: true)
      // "Missing" from the offline cache only means it isn't downloaded yet.
      .where((doc) => doc.exists || !doc.metadata.isFromCache)
      .map((doc) => doc.data()?['familyId'] as String?)
      .distinct();

  Future<void> create(String familyName, String name, String occupation) async {
    final family = _db.collection('families').doc(newCode());
    final batch = _db.batch()
      ..set(family, {'name': familyName, 'createdBy': _uid, 'joinOpen': true})
      ..set(family.collection('members').doc(_uid), {
        'name': name,
        'occupation': occupation,
      });
    await batch.commit().timeout(_timeout);
    await _remember(family.id);
  }

  Future<void> join(String code, String name, String occupation) async {
    final id = cleanCode(code);
    await _db
        .collection('families')
        .doc(id)
        .collection('members')
        .doc(_uid)
        .set({'name': name, 'occupation': occupation})
        .timeout(_timeout);
    await _remember(id);
  }

  // Last, because the app opens the family as soon as this is written.
  Future<void> _remember(String familyId) => _db
      .collection('users')
      .doc(_uid)
      .set({'familyId': familyId})
      .timeout(_timeout);
}
