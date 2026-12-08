import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../state/app_state.dart';

Future<bool> showAiApiKeyDialog(BuildContext context, AppState appState) async {
  if (!await appState.loadAiApiKey()) return false;
  if (!context.mounted) return false;
  final saved = await showDialog<bool>(
    context: context,
    builder: (_) => _AiApiKeyDialog(appState: appState),
  );
  return saved ?? false;
}

class _AiApiKeyDialog extends StatefulWidget {
  final AppState appState;

  const _AiApiKeyDialog({required this.appState});

  @override
  State<_AiApiKeyDialog> createState() => _AiApiKeyDialogState();
}

class _AiApiKeyDialogState extends State<_AiApiKeyDialog> {
  final _controller = TextEditingController();
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _controller.text = widget.appState.aiApiKey;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _openGoogleAiStudio() async {
    final uri = Uri.https('aistudio.google.com', '/apikey');
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened) {
        widget.appState.showToast('Could not open Google AI Studio.');
      }
    } on PlatformException {
      widget.appState.showToast('Could not open Google AI Studio.');
    }
  }

  Future<void> _saveKey() async {
    if (_isSaving || _controller.text.trim().isEmpty) return;
    setState(() => _isSaving = true);
    final saved = await widget.appState.setAiApiKey(_controller.text);
    if (!mounted) return;
    if (saved) {
      Navigator.pop(context, true);
    } else {
      setState(() => _isSaving = false);
    }
  }

  Future<void> _clearKey() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    final cleared = await widget.appState.setAiApiKey('');
    if (!mounted) return;
    if (cleared) {
      Navigator.pop(context, false);
    } else {
      setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = widget.appState;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Your Gemini API key',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            const Text('Create your own key in Google AI Studio:'),
            TextButton.icon(
              onPressed: _openGoogleAiStudio,
              icon: const Icon(Icons.open_in_new, size: 18),
              label: const Text('Open Google AI Studio'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _controller,
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              decoration: const InputDecoration(
                hintText: 'Paste your Gemini API key',
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Your key is used directly with Google and saved in your private '
              'Firestore account. Sign in to Firebase to sync it. Firebase '
              'project administrators can access stored data, so use your own '
              'key and do not share it. '
              'Free-tier prompts may be used to improve Google products; '
              'avoid entering sensitive personal information.',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerRight,
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 4,
                children: [
                  TextButton(
                    onPressed: _isSaving
                        ? null
                        : () => Navigator.pop(context, false),
                    child: const Text('Cancel'),
                  ),
                  if (appState.hasAiApiKey)
                    TextButton(
                      onPressed: _isSaving ? null : _clearKey,
                      child: const Text('Clear key'),
                    ),
                  ElevatedButton(
                    onPressed: _isSaving ? null : _saveKey,
                    child: _isSaving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Save'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
