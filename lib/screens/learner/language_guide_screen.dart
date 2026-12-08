import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';

class LanguageGuideScreen extends StatelessWidget {
  const LanguageGuideScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Container(
        decoration: AppTheme.pastelPageBackground,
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
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.05),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.arrow_back,
                          color: AppColors.textPrimary,
                          size: 20,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'Subanen Language Guide',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 28),
                  children: [
                    _GuideCard(
                      title: 'Central Subanen (syb)',
                      icon: Icons.public_rounded,
                      color: AppColors.pastelLavenderCard,
                      body:
                          'Central Subanen is spoken in the Zamboanga Peninsula of Mindanao, Philippines. This app uses the SIL Philippines Central Subanen Dictionary (philippines.sil.org/resources/works_in_progress/syb and sil-philippines-languages.org/prog/syb/) as its primary lexical source.',
                    ),
                    const SizedBox(height: 12),
                    _GuideCard(
                      title: 'Pronunciation Basics',
                      icon: Icons.record_voice_over_rounded,
                      color: AppColors.pastelMintCard,
                      body:
                          'Vowels (a, e, i, o, u) are pronounced clearly and consistently. The letter "e" often represents a mid-central schwa sound, while "ng" is a single nasal consonant as in "sing".',
                    ),
                    const SizedBox(height: 12),
                    _GuideCard(
                      title: 'Dictionary & Tagalog Search',
                      icon: Icons.search_rounded,
                      color: AppColors.pastelAmberCard,
                      body:
                          'You can search the dictionary using Subanen headwords, English definitions, or common Tagalog terms. Tagalog queries automatically expand to matching English definitions to find the Subanen word.',
                    ),
                    const SizedBox(height: 12),
                    _GuideCard(
                      title: 'Community Verification',
                      icon: Icons.verified_user_rounded,
                      color: AppColors.pastelPinkCard,
                      body:
                          'Community members can submit new words with Tagalog and English definitions. Admins and speaker-reviewers verify every entry before it appears in the Community Hub.',
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GuideCard extends StatelessWidget {
  final String title;
  final String body;
  final IconData icon;
  final Color color;

  const _GuideCard({
    required this.title,
    required this.body,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: AppColors.darkInk, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            body,
            style: const TextStyle(
              fontSize: 13.5,
              color: AppColors.textBody,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}
