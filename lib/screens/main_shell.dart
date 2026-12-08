import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';

import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/custom_toast.dart';
import 'learner/community_hub_screen.dart';
import 'learner/dictionary_screen.dart';
import 'learner/home_screen.dart';
import 'learner/profile_screen.dart';
import 'learner/translate_screen.dart';

class MainShell extends StatefulWidget {
  final AppState appState;

  const MainShell({super.key, required this.appState});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _currentIndex = 0;
  Timer? _toastTimer;

  @override
  void initState() {
    super.initState();
    widget.appState.addListener(_handleStateChange);
    if (widget.appState.toastStack.isNotEmpty) {
      _handleStateChange();
    }
  }

  @override
  void dispose() {
    widget.appState.removeListener(_handleStateChange);
    _toastTimer?.cancel();
    super.dispose();
  }

  void _handleStateChange() {
    if (mounted) setState(() {});
    if (widget.appState.toastMessage != null) {
      _toastTimer?.cancel();
      _toastTimer = Timer(const Duration(milliseconds: 2400), () {
        if (mounted) {
          widget.appState.clearToast();
        }
      });
    }
  }

  void _onTabTapped(int index) {
    setState(() {
      _currentIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    final keyboardIsOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final List<Widget> pages = [
      HomeScreen(
        appState: widget.appState,
        onNavigateTab: (index) => _onTabTapped(index),
      ),
      DictionaryScreen(appState: widget.appState, isTab: true),
      TranslateScreen(
        appState: widget.appState,
        isTab: true,
        keyboardIsOpen: keyboardIsOpen,
      ),
      CommunityHubScreen(appState: widget.appState, isTab: true),
      ProfileScreen(appState: widget.appState),
    ];

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      extendBody: true,
      body: Container(
        decoration: AppTheme.pageBackground(context),
        child: Stack(
          children: [
            SafeArea(
              bottom: false,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 360),
                switchInCurve: Curves.easeOutQuart,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, animation) {
                  return FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0.08, 0.02),
                        end: Offset.zero,
                      ).animate(animation),
                      child: ScaleTransition(
                        scale: Tween<double>(
                          begin: 0.97,
                          end: 1.0,
                        ).animate(animation),
                        child: child,
                      ),
                    ),
                  );
                },
                child: KeyedSubtree(
                  key: ValueKey<int>(_currentIndex),
                  child: pages[_currentIndex],
                ),
              ),
            ),
            if (widget.appState.toastStack.isNotEmpty)
              FloatingToastWidget(
                messages: widget.appState.toastStack,
                onDismissIndex: (idx) => widget.appState.dismissToastAt(idx),
                bottomOffset: keyboardIsOpen ? 16 : 128,
              ),
          ],
        ),
      ),
      bottomNavigationBar: keyboardIsOpen
          ? null
          : SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.42),
                        blurRadius: 24,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.glassFill(context, opacity: 0.84),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: AppTheme.glassBorder(context),
                            width: 1.2,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            _buildPillNavItem(
                              index: 0,
                              icon: Icons.home_rounded,
                              label: 'Home',
                            ),
                            _buildPillNavItem(
                              index: 1,
                              icon: Icons.menu_book_rounded,
                              label: 'Dict',
                            ),
                            _buildPillNavItem(
                              index: 2,
                              icon: Icons.translate_rounded,
                              label: 'Translate',
                            ),
                            _buildPillNavItem(
                              index: 3,
                              icon: Icons.forum_rounded,
                              label: 'Hub',
                            ),
                            _buildPillNavItem(
                              index: 4,
                              icon: Icons.person_outline_rounded,
                              label: 'Profile',
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildPillNavItem({
    required int index,
    required IconData icon,
    required String label,
  }) {
    final isSelected = _currentIndex == index;

    return GestureDetector(
      onTap: () => _onTabTapped(index),
      behavior: HitTestBehavior.opaque,
      child: AnimatedScale(
        scale: isSelected ? 1.04 : 0.96,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutBack,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutBack,
          padding: EdgeInsets.symmetric(
            horizontal: isSelected ? 10 : 8,
            vertical: 8,
          ),
          decoration: BoxDecoration(
            gradient: isSelected
                ? const LinearGradient(
                    colors: [AppColors.neonCyan, AppColors.primaryPurple],
                  )
                : null,
            color: isSelected
                ? null
                : AppTheme.softSurface(context).withValues(alpha: 0.65),
            borderRadius: BorderRadius.circular(999),
            border: isSelected
                ? null
                : Border.all(color: AppTheme.glassBorder(context), width: 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                color: isSelected
                    ? Colors.white
                    : AppTheme.textPrimary(context),
                size: 19,
              ),
              if (isSelected) ...[
                const SizedBox(width: 4),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
