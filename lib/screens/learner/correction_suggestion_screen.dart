import 'package:flutter/material.dart';

import '../../models/lexicon_entry.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';

class CorrectionSuggestionScreen extends StatefulWidget {
  final LexiconEntry entry;
  final AppState appState;

  const CorrectionSuggestionScreen({
    super.key,
    required this.entry,
    required this.appState,
  });

  @override
  State<CorrectionSuggestionScreen> createState() =>
      _CorrectionSuggestionScreenState();
}

class _CorrectionSuggestionScreenState
    extends State<CorrectionSuggestionScreen> {
  late final TextEditingController _filipinoController;
  late final TextEditingController _englishController;
  final _notesController = TextEditingController();
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _filipinoController = TextEditingController(text: widget.entry.filipino);
    _englishController = TextEditingController(text: widget.entry.english);
  }

  @override
  void dispose() {
    _filipinoController.dispose();
    _englishController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    final filipino = _filipinoController.text.trim();
    final english = _englishController.text.trim();
    if (filipino.isEmpty || english.isEmpty) {
      widget.appState.showToast(
        'Enter both Filipino and English translations.',
      );
      return;
    }
    if (filipino == widget.entry.filipino.trim() &&
        english == widget.entry.english.trim()) {
      widget.appState.showToast('Change at least one translation first.');
      return;
    }

    setState(() => _isSubmitting = true);
    final submitted = await widget.appState.suggestTranslationCorrection(
      entry: widget.entry,
      filipino: filipino,
      english: english,
      notes: _notesController.text,
    );
    if (!mounted) return;
    setState(() => _isSubmitting = false);
    if (submitted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.darkForest,
        foregroundColor: Colors.white,
        title: const Text(
          'Suggest a correction',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.borderLight, width: 1.5),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'EXISTING DICTIONARY ENTRY',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                      color: AppColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    entry.subanen,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Your proposal will be reviewed and, if approved, will '
                    'update this entry rather than create a new post.',
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.45,
                      color: AppTheme.textBody(context),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _TranslationField(
              label: 'Filipino translation',
              controller: _filipinoController,
            ),
            const SizedBox(height: 12),
            _TranslationField(
              label: 'English translation',
              controller: _englishController,
            ),
            const SizedBox(height: 12),
            _TranslationField(
              label: 'Correction notes (optional)',
              controller: _notesController,
              maxLines: 3,
              hintText: 'Explain what should be corrected or add context.',
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: 50,
              child: FilledButton.icon(
                onPressed: _isSubmitting ? null : _submit,
                icon: _isSubmitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send_outlined),
                label: Text(
                  _isSubmitting ? 'Sending...' : 'Send to admin for review',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TranslationField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final int maxLines;
  final String? hintText;

  const _TranslationField({
    required this.label,
    required this.controller,
    this.maxLines = 2,
    this.hintText,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderLight, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: controller,
            maxLines: maxLines,
            decoration: InputDecoration(
              hintText: hintText,
              filled: true,
              fillColor: AppColors.background,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              contentPadding: const EdgeInsets.all(12),
            ),
          ),
        ],
      ),
    );
  }
}
