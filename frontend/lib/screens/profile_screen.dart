import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import '../themes/app_theme.dart';
import '../utils/responsive.dart';
import '../widgets/section_card.dart';
import 'login_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _api = ApiService();
  int _assessmentCount = 0;
  int _emergencyCount = 0;
  int _urgentCount = 0;
  int _routineCount = 0;

  @override
  void initState() {
    super.initState();
    _fetchStats();
  }

  Future<void> _fetchStats() async {
    try {
      final token = context.read<AuthProvider>().token;
      if (token != null) {
        final list = await _api.fetchHistory(token);
        if (mounted) {
          setState(() {
            _assessmentCount = list.length;
            _emergencyCount = list.where((x) => x.urgency == 'emergency').length;
            _urgentCount = list.where((x) => x.urgency == 'urgent').length;
            _routineCount = list.where((x) => x.urgency == 'routine').length;
          });
        }
      }
    } catch (_) {}
  }

  String _formatJoinDate(String? raw) {
    if (raw == null) return 'Active Member';
    final date = DateTime.tryParse(raw)?.toLocal();
    if (date == null) return raw;
    final months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return 'Joined ${months[date.month - 1]} ${date.year}';
  }

  void _confirmLogout() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: const Row(
          children: [
            Icon(Icons.logout_rounded, color: AppTheme.emergencyRed),
            SizedBox(width: 8),
            Text('Sign Out'),
          ],
        ),
        content: const Text(
          'Are you sure you want to sign out of your AI Triage account?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.emergencyRed,
              minimumSize: const Size(100, 42),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              await context.read<AuthProvider>().logout();
              if (mounted) {
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const LoginScreen()),
                  (_) => false,
                );
              }
            },
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final name = user?.fullName ?? 'User';
    final email = user?.email ?? '';
    final initial = name.isNotEmpty ? name[0].toUpperCase() : '?';

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Profile'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: Responsive.contentWidth(context),
          ),
          child: ListView(
            padding: Responsive.pagePadding(context),
            children: [
              // User Avatar Card Header
              SectionCard(
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 40,
                      backgroundColor: AppTheme.primaryTeal,
                      child: Text(
                        initial,
                        style: const TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      name,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: AppTheme.deepNavy,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      email,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: const Color(0xFF64748B),
                          ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryTeal.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.verified_user_rounded,
                            size: 14,
                            color: AppTheme.primaryTeal,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _formatJoinDate(user?.createdAt),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.primaryTeal,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Detailed Health Statistics Breakdown
              SectionCard(
                title: 'Clinical Triage Statistics',
                subtitle: 'Breakdown of your historical assessments',
                icon: Icons.analytics_outlined,
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _ProfileStatTile(
                            label: 'Total Triage',
                            value: '$_assessmentCount',
                            color: AppTheme.primaryTeal,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _ProfileStatTile(
                            label: 'Emergency',
                            value: '$_emergencyCount',
                            color: AppTheme.emergencyRed,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _ProfileStatTile(
                            label: 'Urgent',
                            value: '$_urgentCount',
                            color: AppTheme.urgentOrange,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _ProfileStatTile(
                            label: 'Routine',
                            value: '$_routineCount',
                            color: AppTheme.routineGreen,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Settings & Information List
              SectionCard(
                title: 'Application Information',
                icon: Icons.info_outline_rounded,
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.shield_outlined),
                      title: const Text('Privacy & Medical Disclaimer'),
                      subtitle: const Text('Informational preliminary triage only'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () {
                        showAboutDialog(
                          context: context,
                          applicationName: 'AI Symptom Triage System',
                          applicationVersion: '2.0.0 (Final-Year Project)',
                          applicationIcon: const CircleAvatar(
                            backgroundColor: AppTheme.primaryTeal,
                            child: Icon(
                              Icons.health_and_safety_rounded,
                              color: Colors.white,
                            ),
                          ),
                          children: const [
                            Text(
                              'This application is an AI-assisted symptom triage prototype for educational and clinical guidance demonstrations.',
                            ),
                          ],
                        );
                      },
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    const ListTile(
                      leading: Icon(Icons.smart_toy_outlined),
                      title: Text('AI Engine Architecture'),
                      subtitle: Text('Google Gemini API & Local Rule Fallback'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Sign Out Card
              SectionCard(
                padding: EdgeInsets.zero,
                borderColor: AppTheme.emergencyRed.withValues(alpha: 0.3),
                child: ListTile(
                  leading: const Icon(
                    Icons.logout_rounded,
                    color: AppTheme.emergencyRed,
                  ),
                  title: const Text(
                    'Sign Out',
                    style: TextStyle(
                      color: AppTheme.emergencyRed,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onTap: _confirmLogout,
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileStatTile extends StatelessWidget {
  const _ProfileStatTile({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: Color(0xFF64748B),
            ),
          ),
        ],
      ),
    );
  }
}
