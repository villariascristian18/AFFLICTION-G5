import 'package:flutter/material.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';

/// Allows users to report suspected unauthorized access or security incidents.
class SecurityReportScreen extends StatefulWidget {
  final AppState appState;

  const SecurityReportScreen({super.key, required this.appState});

  @override
  State<SecurityReportScreen> createState() => _SecurityReportScreenState();
}

class _SecurityReportScreenState extends State<SecurityReportScreen> {
  final _referenceController = TextEditingController();
  final _descriptionController = TextEditingController();
  String _selectedCategory = 'Unauthorized account access';
  bool _isSubmitting = false;

  static const List<String> _categories = [
    'Unauthorized account access',
    'Suspicious translation or entry change',
    'Compromised API key or credential',
    'Abusive or harmful community content',
    'Other security concern',
  ];

  @override
  void dispose() {
    _referenceController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    final desc = _descriptionController.text.trim();
    if (desc.length < 10) {
      widget.appState.showToast(
        'Describe the incident in at least 10 characters.',
      );
      return;
    }
    setState(() => _isSubmitting = true);
    final ok = await widget.appState.submitSecurityReport(
      category: _selectedCategory,
      description: desc,
      targetReference: _referenceController.text.trim(),
    );
    if (!mounted) return;
    setState(() => _isSubmitting = false);
    if (ok) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Container(
        decoration: AppTheme.pageBackground(context),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
                child: Row(
                  children: [
                    InkWell(
                      onTap: () => Navigator.pop(context),
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: AppTheme.glassFill(context, opacity: 0.85),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppTheme.glassBorder(context),
                          ),
                        ),
                        child: Icon(
                          Icons.arrow_back,
                          color: AppTheme.textPrimary(context),
                          size: 20,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Report Security Incident',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary(context),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(18, 6, 18, 28),
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppTheme.glassFill(context, opacity: 0.88),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: AppTheme.glassBorder(context)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Submit suspicious activity or unauthorized access details for administrator review.',
                          style: TextStyle(
                            fontSize: 13.5,
                            height: 1.45,
                            color: AppTheme.textBody(context),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Incident category',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary(context),
                          ),
                        ),
                        const SizedBox(height: 6),
                        DropdownButtonFormField<String>(
                          initialValue: _selectedCategory,
                          isExpanded: true,
                          items: _categories
                              .map(
                                (category) => DropdownMenuItem(
                                  value: category,
                                  child: Text(category),
                                ),
                              )
                              .toList(),
                          onChanged: (value) {
                            if (value != null) {
                              setState(() => _selectedCategory = value);
                            }
                          },
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Affected word, screen, or account (optional)',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary(context),
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _referenceController,
                          decoration: const InputDecoration(
                            hintText: 'Example: Profile screen or word ID',
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'What happened? *',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary(context),
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _descriptionController,
                          maxLines: 5,
                          maxLength: 1500,
                          decoration: const InputDecoration(
                            hintText:
                                'Describe the issue, time noticed, and any unexpected changes.',
                          ),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          height: 50,
                          child: ElevatedButton.icon(
                            onPressed: _isSubmitting ? null : _submit,
                            icon: _isSubmitting
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Icon(Icons.security_rounded, size: 19),
                            label: Text(
                              _isSubmitting ? 'Submitting...' : 'Submit Report',
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.alertRed,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
