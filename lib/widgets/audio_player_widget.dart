import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class AudioPronunciationPlayer extends StatefulWidget {
  final int durationSeconds;
  final String label;

  const AudioPronunciationPlayer({
    super.key,
    this.durationSeconds = 2,
    this.label = 'Play recording',
  });

  @override
  State<AudioPronunciationPlayer> createState() => _AudioPronunciationPlayerState();
}

class _AudioPronunciationPlayerState extends State<AudioPronunciationPlayer>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  bool _isPlaying = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: Duration(seconds: widget.durationSeconds),
    );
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
    _controller.dispose();
    super.dispose();
  }

  void _togglePlay() {
    setState(() {
      if (_isPlaying) {
        _controller.stop();
        _isPlaying = false;
      } else {
        _isPlaying = true;
        _controller.forward(from: _controller.value == 1.0 ? 0.0 : _controller.value);
      }
    });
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
              final currentSec = (_controller.value * widget.durationSeconds).ceil();
              final displaySec = _isPlaying ? currentSec : widget.durationSeconds;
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

