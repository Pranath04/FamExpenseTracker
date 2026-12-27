import { readFileSync } from 'node:fs';
import { after, before, beforeEach, test } from 'node:test';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  collection, deleteDoc, doc, getDoc, getDocs, query, setDoc, updateDoc,
  where, writeBatch,
} from 'firebase/firestore';

const FAMILY = 'ABCDEFGHJK';
const person = { name: 'Asha', occupation: 'Business' };
const entry = {
  type: 'expense', paise: 5000, category: 'Groceries', memberId: 'father',
  addedBy: 'father', date: '2026-12-01', createdAt: new Date(), note: '',
};

let env;
const as = (uid) => env.authenticatedContext(uid).firestore();
const member = (db, uid) => doc(db, 'families', FAMILY, 'members', uid);
const entryDoc = (db, id = 'e1') => doc(db, 'families', FAMILY, 'entries', id);

function createFamily(db, uid, id = FAMILY) {
  const batch = writeBatch(db);
  batch.set(doc(db, 'families', id), { name: 'Home', createdBy: uid, joinOpen: true });
  batch.set(doc(db, 'families', id, 'members', uid), person);
  return batch.commit();
}

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-family',
    firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8') },
  });
});
after(() => env.cleanup());

// Father starts the family, mother joins, "stranger" has an account only.
beforeEach(async () => {
  await env.clearFirestore();
  await assertSucceeds(createFamily(as('father'), 'father'));
  await assertSucceeds(setDoc(member(as('mother'), 'mother'), person));
  await assertSucceeds(setDoc(entryDoc(as('father')), entry));
});

test('every member can read everything', async () => {
  const db = as('mother');
  await assertSucceeds(getDoc(doc(db, 'families', FAMILY)));
  await assertSucceeds(getDocs(collection(db, 'families', FAMILY, 'members')));
  await assertSucceeds(getDocs(query(
    collection(db, 'families', FAMILY, 'entries'),
    where('date', '>=', '2026-12-01'), where('date', '<', '2027-01-01'))));
});

test('outsiders can read and write nothing', async () => {
  for (const db of [as('stranger'), env.unauthenticatedContext().firestore()]) {
    await assertFails(getDoc(doc(db, 'families', FAMILY)));
    await assertFails(getDocs(collection(db, 'families')));
    await assertFails(getDocs(collection(db, 'families', FAMILY, 'members')));
    await assertFails(getDocs(collection(db, 'families', FAMILY, 'entries')));
    await assertFails(setDoc(entryDoc(db, 'x'), { ...entry, addedBy: 'stranger' }));
    await assertFails(deleteDoc(entryDoc(db)));
  }
});

test('joining needs a real, open family, and only as yourself', async () => {
  const db = as('stranger');
  await assertFails(setDoc(doc(db, 'families', 'ZZZZZZZZZZ', 'members', 'stranger'), person));
  await assertFails(setDoc(member(db, 'someone'), person));
  await assertFails(updateDoc(doc(as('mother'), 'families', FAMILY), { joinOpen: false }));
  await assertSucceeds(updateDoc(doc(as('father'), 'families', FAMILY), { joinOpen: false }));
  await assertFails(setDoc(member(db, 'stranger'), person));
  // Existing members can still change their own details, but not each other's.
  await assertSucceeds(updateDoc(member(as('mother'), 'mother'), { name: 'Amma' }));
  await assertFails(updateDoc(member(as('father'), 'mother'), { name: 'X' }));
});

test('a taken family code cannot be taken over', async () => {
  await assertFails(createFamily(as('stranger'), 'stranger'));
});

test('an entry changes only by who added it or whom it is for', async () => {
  await assertFails(updateDoc(entryDoc(as('mother')), { paise: 1 }));
  await assertFails(deleteDoc(entryDoc(as('mother'))));
  await assertSucceeds(updateDoc(entryDoc(as('father')), { paise: 1 }));

  const forFather = { ...entry, addedBy: 'mother' };
  await assertSucceeds(setDoc(entryDoc(as('mother'), 'e2'), forFather));
  await assertSucceeds(updateDoc(entryDoc(as('father'), 'e2'), { paise: 2 }));
  await assertFails(updateDoc(entryDoc(as('father'), 'e2'), { addedBy: 'father' }));
  await assertSucceeds(deleteDoc(entryDoc(as('mother'), 'e2')));
});

test('a repeating entry is added once a month, by any member', async () => {
  const { date, createdAt, ...rest } = entry;
  const repeatDoc = (db) => doc(db, 'families', FAMILY, 'repeats', 'r1');
  const addMonth = (uid, month) => {
    const db = as(uid);
    const batch = writeBatch(db);
    batch.update(repeatDoc(db), { lastMonth: month });
    batch.set(entryDoc(db, `r1_${month}`), { ...entry, addedBy: uid, date: `${month}-05` });
    return batch.commit();
  };
  const repeat = { ...rest, day: 5, lastMonth: '2026-11' };

  await assertFails(setDoc(repeatDoc(as('stranger')), { ...repeat, addedBy: 'stranger' }));
  await assertFails(setDoc(repeatDoc(as('father')), { ...repeat, day: 32 }));
  await assertSucceeds(setDoc(repeatDoc(as('father')), repeat));
  await assertFails(getDoc(repeatDoc(as('stranger'))));
  await assertSucceeds(getDoc(repeatDoc(as('mother'))));

  await assertSucceeds(addMonth('mother', '2026-12'));
  await assertFails(addMonth('father', '2026-12'));
  // Deleting that month's entry must not let a second phone bring it back.
  await assertSucceeds(deleteDoc(entryDoc(as('mother'), 'r1_2026-12')));
  await assertFails(addMonth('father', '2026-12'));
  await assertFails(addMonth('stranger', '2027-01'));
  await assertSucceeds(addMonth('father', '2027-01'));

  await assertFails(updateDoc(repeatDoc(as('mother')), { paise: 1 }));
  await assertSucceeds(updateDoc(repeatDoc(as('father')), { paise: 1 }));
  await assertFails(deleteDoc(repeatDoc(as('mother'))));
  await assertSucceeds(deleteDoc(repeatDoc(as('father'))));
});

test('bad entries are refused', async () => {
  const db = as('father');
  for (const bad of [
    { paise: 0 }, { paise: -5 }, { paise: 1.5 }, { type: 'loan' },
    { date: 'today' }, { memberId: 'stranger' }, { addedBy: 'mother' },
    { extra: true }, { note: 'x'.repeat(201) },
  ]) {
    await assertFails(setDoc(entryDoc(db, 'bad'), { ...entry, ...bad }));
  }
});

test('the user record is private', async () => {
  await assertSucceeds(setDoc(doc(as('mother'), 'users', 'mother'), { familyId: FAMILY }));
  await assertSucceeds(getDoc(doc(as('mother'), 'users', 'mother')));
  await assertFails(getDoc(doc(as('father'), 'users', 'mother')));
  await assertFails(setDoc(doc(as('father'), 'users', 'mother'), { familyId: FAMILY }));
});
