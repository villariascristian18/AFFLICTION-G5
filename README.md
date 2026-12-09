# subanen_translator

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Gemini AI translations

Each user supplies their own Gemini API key:

1. Sign in to Google AI Studio and create a key at
   <https://aistudio.google.com/apikey>.
2. In SubaLingua, open **Settings → AI & Translation → Your Gemini API key**,
   paste the key, and save it.
3. Use **Ask AI** on the Translate screen.

Ask AI accepts full sentences and paragraphs in either direction. Subanen is a
low-resource language, so generated text is a best-effort suggestion rather
than a verified translation; have a fluent Subanen speaker review important
translations. When translating into Subanen, users can select Central,
Northern, Southern, Western, or an unspecified variety. The bundled verified
dictionary is for Central Subanen only; other variety selections are AI-only
best efforts and are not grounded in verified variety-specific references.

The key is stored in the signed-in user's private Firestore document and is
loaded again when that account signs in. Firestore security rules restrict a
user to their own key, but Firebase project administrators can access stored
data. Use a personal key, and do not share it or use someone else's key. Each
user's quota and any billing are associated with their own Google AI Studio
project.
The app does not require deploying Firebase Cloud Functions or upgrading this
Firebase project to Blaze for AI translation.
Saving requires a signed-in Firebase account and an available Firestore
connection. Remove the key in Settings to delete it from Firestore.
Deploy the included Firestore rules (`firebase deploy --only firestore:rules`)
before using this storage so users are restricted to their own key documents.

Keys entered in a client app are available to that user and Firebase project
administrators. Use only a personal key, never a shared project key. Free-tier
prompts may be used to improve Google's products, so users should not submit
sensitive personal information. Revoke any key that has already been shared
publicly and create a replacement.

Email account creation requires a Firebase connection and the Email/Password
sign-in provider enabled in Firebase Authentication.

## Community Hub contributions

Community contributions are saved as pending Firestore entries and only appear
in the Hub after an admin approves them. A live Firebase connection is required
to submit or approve entries; failed Firestore writes are reported instead of
being presented as successful. Contributors can optionally record a
pronunciation clip up to five seconds; the WAV audio is stored as a binary blob
in a separate Firestore document and loaded when someone plays the recording.
This keeps each Firestore document below its 1 MiB size limit and does not
require Firebase Cloud Storage. Microphone access is required, and Android
builds target API 23 or newer.

## Admin account moderation

The Admin Console lists Firebase user profiles and allows admins to suspend,
ban, restore, or mark an account deleted with a reason. Suspended and banned
users are signed out immediately and see a compact reason screen on login.
Deleted users are signed out and sent to account creation without that overlay.
To recreate a deleted profile with the same email, the user must verify with
their existing password (or reset it first); the app then clears the old
Gemini key, history, and saved words and creates a fresh SubaLingua profile.
The Firebase Authentication credential and UID are retained because
permanently deleting another user's credential requires a trusted Admin SDK
service.

Admins can also delete verified community posts from the Community Hub and
pending submissions from the review queue; the post and its audio document are
removed from Firestore.

## Uploading the bundled dictionary

Sign in as `admin@subanen.app`, open the Admin Console, and select **Upload
bundled dictionary to Firebase**. Confirm the upload to write the bundled
dictionary to the `dictionary_entries` collection in batches. Existing
documents with matching dictionary IDs are updated. Deploy the Firestore rules
before uploading; dictionary writes are restricted to the admin account.
