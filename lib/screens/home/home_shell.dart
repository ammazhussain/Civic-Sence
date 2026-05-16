import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/auth_service.dart';
import '../../services/complaint_service.dart';
import '../../utils/constants.dart';
import '../admin/admin_shell.dart';
import '../auth/auth_screen.dart';
import '../my_reports/complaint_detail_screen.dart';
import '../profile/profile_screen.dart';
import '../report/report_screen.dart';
import '../superadmin/super_admin_shell.dart';
import 'home_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _currentIndex = 0;
  bool _verificationChecked = false;

  final _userScreens = const [
    HomeScreen(),
    ReportScreen(),
    ProfileScreen(),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AuthService>().addListener(_onAuthChanged);
      _checkPendingVerifications();
    });
  }

  @override
  void dispose() {
    context.read<AuthService>().removeListener(_onAuthChanged);
    super.dispose();
  }

  void _onAuthChanged() {
    final auth = context.read<AuthService>();
    if (!auth.isLoggedIn && mounted) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const AuthScreen()),
        (_) => false,
      );
    }
  }

  Future<void> _checkPendingVerifications() async {
    if (_verificationChecked) return;
    _verificationChecked = true;

    final auth = context.read<AuthService>();
    if (auth.uid == null || auth.currentUser?.hasAdminAccess == true) return;

    final service = ComplaintService();
    service.getPendingVerifications(auth.uid!).first.then((complaints) {
      if (complaints.isNotEmpty && mounted) {
        _showVerificationDialog(complaints.first);
      }
    });
  }

  void _showVerificationDialog(complaint) {
    final rootContext = context;
    showDialog(
      context: rootContext,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Verify Resolution'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('An admin has marked your complaint as resolved:'),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(complaint.description, style: const TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Text(complaint.address, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const Text('Has this issue actually been resolved?'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext);
              Navigator.push(rootContext, MaterialPageRoute(
                builder: (_) => ComplaintDetailScreen(complaint: complaint),
              ));
            },
            child: const Text('View Details'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              await _handleDispute(complaint);
            },
            child: const Text('Not Resolved', style: TextStyle(color: AppColors.error)),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              // Show loading
              ScaffoldMessenger.of(rootContext).showSnackBar(
                const SnackBar(
                  content: Text('Confirming resolution...'),
                  duration: Duration(seconds: 1),
                ),
              );
              try {
                await ComplaintService().verifyResolution(complaint.id);
                if (mounted) {
                  ScaffoldMessenger.of(rootContext).showSnackBar(
                    const SnackBar(
                      content: Row(children: [
                        Icon(Icons.check_circle, color: Colors.white),
                        SizedBox(width: 8),
                        Expanded(child: Text('Thank you for verifying! The issue is now closed.')),
                      ]),
                      backgroundColor: AppColors.success,
                      duration: Duration(seconds: 3),
                    ),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(rootContext).showSnackBar(
                    SnackBar(
                      content: Text('Error: $e'),
                      backgroundColor: AppColors.error,
                    ),
                  );
                }
              }
            },
            child: const Text('Yes, Resolved'),
          ),
        ],
      ),
    );
  }

  Future<void> _handleDispute(complaint) async {
    final rootContext = context;
    final reasonController = TextEditingController();
    final reason = await showDialog<String>(
      context: rootContext,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Why is it not resolved?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Please tell us why you think the issue has not been resolved. This will be sent to higher authorities for review.',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reasonController,
              maxLines: 3,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'e.g. The pothole is still there...',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () {
              if (reasonController.text.trim().isEmpty) {
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  const SnackBar(content: Text('Please enter a reason')),
                );
                return;
              }
              Navigator.pop(dialogContext, reasonController.text.trim());
            },
            child: const Text('Submit Dispute', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (reason == null || !mounted) return;

    ScaffoldMessenger.of(rootContext).showSnackBar(
      const SnackBar(
        content: Text('Submitting dispute...'),
        duration: Duration(seconds: 1),
      ),
    );

    try {
      await ComplaintService().disputeResolution(complaint.id, reason);
      if (mounted) {
        ScaffoldMessenger.of(rootContext).showSnackBar(
          const SnackBar(
            content: Row(children: [
              Icon(Icons.gavel, color: Colors.white),
              SizedBox(width: 8),
              Expanded(child: Text('Dispute submitted. Higher authorities will review.')),
            ]),
            backgroundColor: AppColors.error,
            duration: Duration(seconds: 4),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(rootContext).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthService>().currentUser;

    if (user?.isSuperAdmin == true) {
      return const SuperAdminShell();
    }

    if (user?.isAdmin == true) {
      return const AdminShell();
    }

    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: _userScreens,
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (i) => setState(() => _currentIndex = i),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.map_outlined), activeIcon: Icon(Icons.map), label: 'Home'),
          BottomNavigationBarItem(icon: Icon(Icons.add_circle_outline), activeIcon: Icon(Icons.add_circle), label: 'Report'),
          BottomNavigationBarItem(icon: Icon(Icons.person_outline), activeIcon: Icon(Icons.person), label: 'Profile'),
        ],
        selectedItemColor: AppColors.primary,
        unselectedItemColor: AppColors.textSecondary,
        type: BottomNavigationBarType.fixed,
      ),
    );
  }
}
