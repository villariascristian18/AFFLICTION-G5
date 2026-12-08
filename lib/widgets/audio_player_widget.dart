import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

class AudioPronunciationPlayer extends StatefulWidget {
  final int durationSeconds;
  final String label;
  final Future<Uint8List?> Function()? audioDataLoader;

  const AudioPronunciationPlayer({
    super.key,
    this.durationSeconds = 2,
    this.label = 'Play recording',
    this.audioDataLoader,
  });

  @override
  State<AudioPronunciationPlayer> createState() =>
      _AudioPronunciationPlayerState();
}

class _AudioPronunciationPlayerState extends State<AudioPronunciationPlayer>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late final AudioPlayer _player;
  late final StreamSubscription<void> _completeSubscription;
  bool _isPlaying = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: Duration(seconds: widget.durationSeconds.clamp(1, 5).toInt()),
    );
    _player = AudioPlayer();
    _completeSubscription = _player.onPlayerComplete.listen((_) {
      if (!mounted) return;
      setState(() => _isPlaying = false);
      _controller.reset();
    });
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        setState(() {
          _isPlaying = false;
        });
        _controller.reset();
      }
    });
  }

  @override
  void dispose() {
    unawaited(_completeSubscription.cancel());
    unawaited(_player.dispose());
    _controller.dispose();
    super.dispose();
  }

  Future<void> _togglePlay() async {
    if (_isPlaying) {
      if (widget.audioDataLoader != null) await _player.stop();
      _controller.reset();
      if (mounted) setState(() => _isPlaying = false);
      return;
    }

    try {
      if (widget.audioDataLoader != null) {
        final audio = await widget.audioDataLoader!();
        if (audio == null) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Recording could not be loaded.')),
            );
          }
          return;
        }
        await _player.play(BytesSource(audio));
      }
      if (!mounted) return;
      setState(() => _isPlaying = true);
      _controller.forward(from: 0);
    } on FirebaseException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Could not load recording: ${error.message ?? error.code}',
            ),
          ),
        );
      }
    } on StateError catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not load recording: $error')),
        );
      }
    } on PlatformException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Could not play recording: ${error.message ?? error.code}',
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.lightForest,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: _togglePlay,
            child: Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(
                color: AppColors.terracotta,
                shape: BoxShape.circle,
              ),
              child: Icon(
                _isPlaying ? Icons.pause : Icons.play_arrow,
                color: Colors.white,
                size: 22,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, child) {
                return ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    height: 6,
                    color: Colors.white,
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: _controller.value,
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.terracotta,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(width: 14),
          AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              final currentSec = (_controller.value * widget.durationSeconds)
                  .ceil();
              final displaySec = _isPlaying
                  ? currentSec
                  : widget.durationSeconds;
              return Text(
                '0:0${displaySec > 9 ? displaySec : '0$displaySec'.substring('0$displaySec'.length - 2)}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.darkSageText,
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
