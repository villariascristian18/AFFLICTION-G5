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

Add a Gemini API key in **Settings → AI & Translation**. The key is held in
memory for the current app session and is not saved to the project or device.

The app currently calls Gemini directly, so a key used in a distributed app
could be extracted. Use a server-side proxy with a managed secret for
production; do not bundle a live API key into a Flutter build. Revoke any key
that has been shared publicly and configure its replacement in the app.
