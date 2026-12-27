# Turning on sync between phones

Until this is done the app opens as a demo with sample data. One person does
this once, on a computer. The free Spark plan is enough and needs no card.

1. Go to <https://console.firebase.google.com> and create a project, for example
   "family-expenses". Google Analytics is not needed.
2. **Authentication** → Get started → Sign-in method → turn on
   **Email/Password**.
3. **Firestore Database** → Create database → location `asia-south1` (Mumbai) →
   **production mode**. The location cannot be changed later.
4. In Firestore, open the **Rules** tab, replace everything there with the
   contents of [`firestore.rules`](../firestore.rules), and press **Publish**.
   Without this step the app cannot read or save anything.
5. Project settings → Your apps → **Android**. The package name must be exactly
   `com.famexpense.fam_expense_tracker`. Register, then download
   `google-services.json`. Skip the remaining steps shown there.
6. Copy four values from that file into `lib/firebase_config.dart`, or give the
   file to Claude to do it. They identify the project and are not passwords; the
   rules from step 4 are what protect the data.
7. Build and install the app again (see the [README](../README.md)).

## Getting the family in

1. One person creates an account in the app and chooses **Start new**.
2. The **Family** tab shows a 10-character code. Share it with the family.
3. Everyone else installs the same app, creates their own account, chooses
   **Join** and types the code.
4. When all are in, the first person turns off **Let new people join**.
