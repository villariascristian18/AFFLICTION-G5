# SubaLingua

## Secure Gemini translation

The Flutter app calls the `translateWithGemini` Firebase callable function.
The Gemini API key belongs in Firebase Functions secrets, never in the app,
Firestore, Remote Config, or source control.

1. Revoke the previously exposed Google Cloud credential and create a
   replacement Gemini API key.
2. From the repository root, store the replacement securely:

   ```powershell
   firebase functions:secrets:set GEMINI_API_KEY --project subalingua-database
   ```

   Enter the value at the CLI prompt; do not put it in a command, file, or chat.
3. Deploy the function:

   ```powershell
   firebase deploy --only functions --project subalingua-database
   ```

Firebase Functions deployment requires the project to have billing enabled.
The function accepts requests from signed-in Firebase users only.
