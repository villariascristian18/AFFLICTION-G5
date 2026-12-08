import 'dart:async';
import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';

class ContributeScreen extends StatefulWidget {
  final AppState appState;
  final String? initialSubanen;
  final VoidCallback? onBack;

  const ContributeScreen({
    super.key,
    required this.appState,
    this.initialSubanen,
    this.onBack,
  });

  @override
  State<ContributeScreen> createState() => _ContributeScreenState();
}

class _ContributeScreenState extends State<ContributeScreen> {
  late final TextEditingController _subanenController;
  final _filipinoController = TextEditingController();
  final _englishController = TextEditingController();
  final _exampleController = TextEditingController();

  String _micState = 'idle'; // 'idle', 'recording', 'recorded'
  int _recordSeconds = 0;
  Timer? _recordTimer;
  bool _consent = false;
  bool _isAiFilling = false;

  Future<void> _autoFillWithAi() async {
    final word = _subanenController.text.trim();
    if (word.isEmpty || _isAiFilling) return;
    setState(() => _isAiFilling = true);
    final aiEntry = await widget.appState.searchWithAi(word);
    if (!mounted) return;
    setState(() {
      _isAiFilling = false;
      if (_filipinoController.text.trim().isEmpty) {
        _filipinoController.text = aiEntry.filipino;
      }
      if (_englishController.text.trim().isEmpty) {
        _englishController.text = aiEntry.english;
      }
      if (_exampleController.text.trim().isEmpty &&
          aiEntry.exampleSubanen.isNotEmpty) {
        _exampleController.text = aiEntry.exampleSubanen;
      }
    });
    widget.appState.showToast('AI filled suggested translations.');
  }

  @override
  void initState() {
    super.initState();
    _subanenController = TextEditingController(text: widget.initialSubanen ?? '');
  }

  @override
  void dispose() {
    _recordTimer?.cancel();
    _subanenController.dispose();
    _filipinoController.dispose();
    _englishController.dispose();
    _exampleController.dispose();
    super.dispose();
  }

  bool get _isFormReady {
    return _subanenController.text.trim().isNotEmpty &&
        _filipinoController.text.trim().isNotEmpty &&
        _englishController.text.trim().isNotEmpty &&
        _consent;
  }

  void _goBack() {
    if (Navigator.canPop(context)) {
      Navigator.pop(context);
    } else {
      widget.onBack?.call();
    }
  }

  void _toggleMic() {
    setState(() {
      if (_micState == 'recording') {
        _micState = 'recorded';
        _recordTimer?.cancel();
      } else {
        _micState = 'recording';
        _recordSeconds = 0;
        _recordTimer?.cancel();
        _recordTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
          setState(() {
            _recordSeconds++;
            if (_recordSeconds >= 5) {
              _micState = 'recorded';
              _recordTimer?.cancel();
            }
          });
        });
      }
    });
  }

  void _submit() {
    if (!_isFormReady) return;

    widget.appState.submitContribution(
      subanen: _subanenController.text,
      filipino: _filipinoController.text,
      english: _englishController.text,
      example: _exampleController.text,
      hasAudio: _micState == 'recorded',
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(24),
              topRight: Radius.circular(24),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: const BoxDecoration(
                  color: AppColors.lightForest,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check,
                  color: AppColors.verifiedGreen,
                  size: 28,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Submitted for review',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Thank you. Subanen speakers will review your entry before it is published as “Verified”.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  height: 1.5,
                  color: AppColors.textBody,
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _goBack();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryGreen,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(999),
                    ),
                    elevation: 0,
                  ),
                  child: const Text(
                    'Back to home',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  setState(() {
                    _subanenController.clear();
                    _filipinoController.clear();
                    _englishController.clear();
                    _exampleController.clear();
                    _micState = 'idle';
                    _consent = false;
                  });
                },
                child: const Text(
                  'Add another entry',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primaryGreen,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 14, 16, 4),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
                    onPressed: _goBack,
                  ),
                  const SizedBox(width: 4),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: const [
                      Text(
                        'Contribute an entry',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        'Step 1 of 2 • Entry details',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Step Progress Track
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  height: 4,
                  color: AppColors.borderLight,
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: 0.5,
                    child: Container(color: AppColors.terracotta),
                  ),
                ),
              ),
            ),

            // Form Scrollable
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Subanen word or phrase
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Subanen word or phrase *',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                        ),
                        TextButton.icon(
                          onPressed: _subanenController.text.trim().isEmpty || _isAiFilling
                              ? null
                              : _autoFillWithAi,
                          icon: _isAiFilling
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.auto_awesome, size: 16),
                          label: const Text('AI Auto-fill'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _subanenController,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        hintText: 'Type the Subanen word',
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Filipino translation
                    const Text(
                      'Filipino translation *',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _filipinoController,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        hintText: 'Type the Filipino meaning',
                      ),
                    ),
                    const SizedBox(height: 16),

                    // English translation
                    const Text(
                      'English translation *',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _englishController,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        hintText: 'Type the English meaning',
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Example sentence
                    const Text(
                      'Example sentence',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _exampleController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        hintText: 'Use the word in a sentence (optional)',
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Record pronunciation section
                    const Text(
                      'Record pronunciation',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.borderLight, width: 1.5),
                      ),
                      child: Row(
                        children: [
                          GestureDetector(
                            onTap: _toggleMic,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 250),
                              width: 52,
                              height: 52,
                              decoration: BoxDecoration(
                                color: _micState == 'recording'
                                    ? AppColors.alertRed
                                    : AppColors.terracotta,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                _micState == 'recording' ? Icons.stop : Icons.mic,
                                color: Colors.white,
                                size: 24,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              _micState == 'idle'
                                  ? 'Tap the mic and say the word'
                                  : _micState == 'recording'
                                      ? 'Recording… tap to stop'
                                      : 'Clip recorded. Tap to re-record',
                              style: const TextStyle(
                                fontSize: 14,
                                color: AppColors.textBody,
                              ),
                            ),
                          ),
                          Text(
                            _micState == 'idle'
                                ? '0:00'
                                : '0:0${_recordSeconds > 9 ? _recordSeconds : '0$_recordSeconds'.substring('0$_recordSeconds'.length - 2)}',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppColors.deepTerracotta,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Informed Consent Card
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.lightForest,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Checkbox(
                            value: _consent,
                            onChanged: (v) {
                              setState(() {
                                _consent = v ?? false;
                              });
                            },
                            activeColor: AppColors.primaryGreen,
                          ),
                          const Expanded(
                            child: Padding(
                              padding: EdgeInsets.only(top: 8),
                              child: Text(
                                'I consent to my recording and entry being stored and reviewed by Subanen speakers before publication.',
                                style: TextStyle(
                                  fontSize: 13,
                                  height: 1.45,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Submit Button
                    SizedBox(
                      height: 52,
                      child: ElevatedButton(
                        onPressed: _isFormReady ? _submit : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _isFormReady
                              ? AppColors.primaryGreen
                              : AppColors.borderLight,
                          foregroundColor:
                              _isFormReady ? Colors.white : AppColors.textMuted,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                          elevation: 0,
                        ),
                        child: const Text(
                          'Submit for review',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

