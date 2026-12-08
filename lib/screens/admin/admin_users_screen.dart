import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';

class AdminUsersScreen extends StatefulWidget {
  final AppState appState;

  const AdminUsersScreen({super.key, required this.appState});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  final List<Map<String, dynamic>> _users = [
    {'name': 'Timuay Datu Vicente', 'email': 'vicente@subanen.ph', 'role': 'Reviewer', 'entries': 42},
    {'name': 'Bae Lilibeth', 'email': 'lilibeth@oroquieta.gov.ph', 'role': 'Reviewer', 'entries': 38},
    {'name': 'USTP CodeVengers', 'email': 'codevengers@ustp.edu.ph', 'role': 'Contributor', 'entries': 29},
    {'name': 'Contributor A', 'email': 'contrib.a@example.com', 'role': 'Contributor', 'entries': 14},
    {'name': 'Learner (Oroquieta)', 'email': 'learner1@ustp.edu.ph', 'role': 'Learner', 'entries': 2},
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.darkForest,
        foregroundColor: Colors.white,
        title: const Text('Users & roles', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: SafeArea(
        child: ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: _users.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final u = _users[index];
            return Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.borderLight, width: 1.5),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: const BoxDecoration(
                      color: AppColors.terracotta,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      u['name'][0],
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 18,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          u['name'],
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                        ),
                        Text(
                          u['email'],
                          style: const TextStyle(fontSize: 13, color: AppColors.textMuted),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: u['role'] == 'Reviewer'
                          ? AppColors.lightForest
                          : AppColors.borderSubtle,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      u['role'],
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: u['role'] == 'Reviewer'
                            ? AppColors.verifiedGreen
                            : AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
