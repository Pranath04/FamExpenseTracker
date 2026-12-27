import 'package:firebase_core/firebase_core.dart';

/// Values from google-services.json; see docs/FIREBASE_SETUP.md.
/// While these are empty the app runs in demo mode with sample data.
const firebaseConfig = FirebaseOptions(
  apiKey: '', // client[0].api_key[0].current_key
  appId: '', // client[0].client_info.mobilesdk_app_id
  messagingSenderId: '', // project_info.project_number
  projectId: '', // project_info.project_id
);

bool get isFirebaseConfigured => firebaseConfig.apiKey.isNotEmpty;
