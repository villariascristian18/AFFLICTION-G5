import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../state/app_state.dart';

/// Shows a dialog to export or restore a learner's saved words and history JSON.
Future<void> showPersonalBackupDialog(
  BuildContext context,
  AppState appState,
) async {
  final controller = TextEditingController();
  try {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Personal Backup & Restore'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Export your saved words and translation history as JSON, or paste a backup below to restore it.',
                  style: TextStyle(fontSize: 13, height: 1.4),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () async {
                    final json = appState.exportPersonalBackupJson();
                    await Clipboard.setData(ClipboardData(text: json));
                    appState.showToast('Personal backup JSON copied.');
                  },
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  label: const Text('Copy Backup JSON'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: controller,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'Paste backup JSON to restore',
                    alignLabelWithHint: true,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Close'),
            ),
            FilledButton(
              onPressed: () async {
                final text = controller.text.trim();
                if (text.isEmpty) return;
                final ok = await appState.restorePersonalBackupJson(text);
                if (ok && dialogContext.mounted) {
                  Navigator.pop(dialogContext);
                }
              },
              child: const Text('Restore'),
            ),
          ],
        );
      },
    );
  } finally {
    controller.dispose();
  }
}
