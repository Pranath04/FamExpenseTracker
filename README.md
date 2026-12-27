# Family Expenses

An Android app for one family to record income and expenses together. Everyone
uses their own phone and sees the same data.

- Record income (salary, business, rent, …) and expenses, for yourself or for
  someone else in the family.
- See each month's total, what is left over, each person's income and spending,
  income sources, and where the money went.
- Works without a connection; changes sync when the phone is online again.
- Everyone sees every entry. An entry can be changed or deleted by the person who
  added it or the person it is about.

**Sync needs a free Firebase project: see
[docs/FIREBASE_SETUP.md](docs/FIREBASE_SETUP.md).** Until then the app runs as a
demo and saves nothing.

## Build

Needs Flutter 3.50 and the Android SDK.

    flutter build apk --release

The APK is `build/app/outputs/flutter-apk/app-release.apk`. It is signed with the
building computer's debug key, so an APK built on another computer will not
install over it: uninstall the old one first. Synced data is not lost.

## Test

    flutter test
    cd rules_test && npm install && npm test    # Firestore rules; needs Java 25

## Code

- `lib/data/`: models, and the two stores (`FirebaseStore`, `DemoStore`) behind
  one `FamilyStore` interface
- `lib/screens/`: sign-in and family setup, overview, entries, family, entry form
- `firestore.rules`: who can read and change what
