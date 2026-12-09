import 'dart:async';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:record/record.dart';

import '../../models/lexicon_entry.dart';
import '../../services/audio_recording_utils.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';

class ContributeScreen extends StatefulWidget {
  final AppState appState;
  final String? initialSubanen;
  final LexiconEntry? initialEntry;
  final VoidCallback? onBack;

  const ContributeScreen({
    super.key,
    required this.appState,
    this.initialSubanen,
    this.initialEntry,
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
  final _audioRecorder = AudioRecorder();
  final _previewPlayer = AudioPlayer();

  String _micState = 'idle'; // 'idle', 'recording', 'recorded'
  int _recordSeconds = 0;
  Timer? _recordTimer;
  StreamSubscription<Uint8List>? _audioStreamSubscription;
  late final StreamSubscription<void> _previewCompleteSubscription;
  BytesBuilder _pcmBuffer = BytesBuilder(copy: false);
  Uint8List? _recordedAudio;
  bool _consent = false;
  bool _isAiFilling = false;
  bool _isSubmitting = false;

  Future<void> _autoFillWithAi() async {
    final word = _subanenController.text.trim();
    if (word.isEmpty || _isAiFilling) return;
    setState(() => _isAiFilling = true);
    final aiEntry = await widget.appState.searchWithAi(word);
    if (!mounted) return;
    if (aiEntry == null) {
      setState(() => _isAiFilling = false);
      return;
    }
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
    final editing = widget.initialEntry;
    _subanenController = TextEditingController(
      text: editing?.subanen ?? widget.initialSubanen ?? '',
    );
    if (editing != null) {
      _filipinoController.text = editing.filipino;
      _englishController.text = editing.english;
      _exampleController.text = editing.exampleSubanen;
      _consent = editing.consentGiven;
    }
    _previewCompleteSubscription = _previewPlayer.onPlayerComplete.listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _recordTimer?.cancel();
    final streamSubscription = _audioStreamSubscription;
    if (streamSubscription != null) unawaited(streamSubscription.cancel());
    unawaited(_previewCompleteSubscription.cancel());
    unawaited(_audioRecorder.dispose());
    unawaited(_previewPlayer.dispose());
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

  Future<void> _toggleMic() async {
    if (_micState == 'recording') {
      await _stopRecording();
      return;
    }

    try {
      if (!await _audioRecorder.hasPermission()) {
        if (!mounted) return;
        widget.appState.showToast('Allow microphone access to record audio.');
        return;
      }
      if (!mounted) return;

      _pcmBuffer = BytesBuilder(copy: false);
      final stream = await _audioRecorder.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 44100,
          numChannels: 1,
        ),
      );
      _audioStreamSubscription = stream.listen(
        _pcmBuffer.add,
        onError: (Object error) {
          unawaited(_audioRecorder.stop());
          if (!mounted) return;
          _recordTimer?.cancel();
          setState(() => _micState = 'idle');
          widget.appState.showToast('Audio recording failed: $error');
        },
      );

      setState(() {
        _recordedAudio = null;
        _recordSeconds = 0;
        _micState = 'recording';
      });
      _recordTimer?.cancel();
      _recordTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted) return;
        setState(() => _recordSeconds++);
        if (_recordSeconds >= 5) _stopRecording();
      });
    } on PlatformException catch (error) {
      if (!mounted) return;
      widget.appState.showToast(
        'Could not start recording: ${error.message ?? error.code}',
      );
    } on MissingPluginException {
      if (!mounted) return;
      widget.appState.showToast(
        'Audio recording is unavailable on this device.',
      );
    }
  }

  Future<void> _stopRecording() async {
    if (_micState != 'recording') return;
    _recordTimer?.cancel();
    try {
      await _audioRecorder.stop();
      await _audioStreamSubscription?.cancel();
      if (!mounted) return;
      final pcmBytes = _pcmBuffer.takeBytes();
      if (pcmBytes.isEmpty) {
        setState(() => _micState = 'idle');
        widget.appState.showToast('No audio was captured. Please try again.');
        return;
      }

      setState(() {
        _recordedAudio = pcm16ToWav(pcmBytes);
        _micState = 'recorded';
      });
    } on PlatformException catch (error) {
      if (!mounted) return;
      setState(() => _micState = 'idle');
      widget.appState.showToast(
        'Could not finish recording: ${error.message ?? error.code}',
      );
    } on MissingPluginException {
      if (!mounted) return;
      setState(() => _micState = 'idle');
      widget.appState.showToast(
        'Audio recording is unavailable on this device.',
      );
    } on ArgumentError catch (error) {
      if (!mounted) return;
      setState(() => _micState = 'idle');
      widget.appState.showToast('Invalid audio recording: ${error.message}');
    }
  }

  Future<void> _togglePreview() async {
    final audio = _recordedAudio;
    if (audio == null) return;

    try {
      if (_previewPlayer.state == PlayerState.playing) {
        await _previewPlayer.stop();
      } else {
        await _previewPlayer.play(BytesSource(audio));
      }
      if (mounted) setState(() {});
    } on PlatformException catch (error) {
      widget.appState.showToast(
        'Could not play recording: ${error.message ?? error.code}',
      );
    }
  }

  Future<void> _submit() async {
    if (!_isFormReady || _isSubmitting) return;
    setState(() => _isSubmitting = true);

    final editing = widget.initialEntry;
    final submitted = editing != null
        ? await widget.appState.updateOwnContribution(
            entryId: editing.id,
            subanen: _subanenController.text,
            filipino: _filipinoController.text,
            english: _englishController.text,
            example: _exampleController.text,
          )
        : await widget.appState.submitContribution(
            subanen: _subanenController.text,
            filipino: _filipinoController.text,
            english: _englishController.text,
            consentGiven: _consent,
            example: _exampleController.text,
            audioBytes: _recordedAudio,
            audioDurationSeconds: _recordSeconds,
          );
    if (!mounted) return;
    setState(() => _isSubmitting = false);
    if (!submitted) return;
    if (editing != null) {
      Navigator.pop(context, true);
      return;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              child: Container(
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
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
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
                          _recordSeconds = 0;
                          _recordedAudio = null;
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
              ),
            ),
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
                    icon: const Icon(
                      Icons.arrow_back,
                      color: AppColors.textPrimary,
                    ),
                    onPressed: _goBack,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Text(
                          'Contribute an entry',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          'Step 1 of 2 • Entry details',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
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
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Subanen word or phrase *',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed:
                                _subanenController.text.trim().isEmpty ||
                                    _isAiFilling
                                ? null
                                : _autoFillWithAi,
                            icon: _isAiFilling
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.auto_awesome, size: 16),
                            label: const Text('AI Auto-fill'),
                          ),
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
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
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
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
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
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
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
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppColors.borderLight,
                          width: 1.5,
                        ),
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
                                _micState == 'recording'
                                    ? Icons.stop
                                    : Icons.mic,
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
                                  : 'Recorded. Tap mic to redo',
                              style: const TextStyle(
                                fontSize: 14,
                                color: AppColors.textBody,
                              ),
                            ),
                          ),
                          if (_recordedAudio != null)
                            IconButton(
                              onPressed: _togglePreview,
                              tooltip:
                                  _previewPlayer.state == PlayerState.playing
                                  ? 'Stop preview'
                                  : 'Play preview',
                              icon: Icon(
                                _previewPlayer.state == PlayerState.playing
                                    ? Icons.stop_circle_outlined
                                    : Icons.play_circle_outline,
                                color: AppColors.deepTerracotta,
                              ),
                            ),
                          Text(
                            _micState == 'idle'
                                ? '0:00'
                                : '0:${_recordSeconds.toString().padLeft(2, '0')}',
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
                        onPressed: _isFormReady && !_isSubmitting
                            ? _submit
                            : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _isFormReady
                              ? AppColors.primaryGreen
                              : AppColors.borderLight,
                          foregroundColor: _isFormReady
                              ? Colors.white
                              : AppColors.textMuted,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                          elevation: 0,
                        ),
                        child: _isSubmitting
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text(
                                'Submit for Review',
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
