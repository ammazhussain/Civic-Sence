import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/auth_service.dart';
import '../../utils/constants.dart';
import '../auth/auth_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _pushNotifications = true;
  bool _locationEnabled = true;
  bool _publicReports = true;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    final user = auth.currentUser;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          _sectionHeader('Account'),
          ListTile(
            leading: const Icon(Icons.person_outline, color: AppColors.primary),
            title: const Text('Name'),
            subtitle: Text(user?.name ?? '', style: const TextStyle(color: AppColors.textSecondary)),
            trailing: const Icon(Icons.chevron_right, color: AppColors.textSecondary, size: 20),
            onTap: () => _editName(context),
          ),
          ListTile(
            leading: const Icon(Icons.email_outlined, color: AppColors.primary),
            title: const Text('Email'),
            subtitle: Text(user?.email ?? '', style: const TextStyle(color: AppColors.textSecondary)),
          ),
          ListTile(
            leading: const Icon(Icons.lock_outline, color: AppColors.primary),
            title: const Text('Change Password'),
            trailing: const Icon(Icons.chevron_right, color: AppColors.textSecondary, size: 20),
            onTap: () => _changePassword(context),
          ),
          _sectionHeader('Preferences'),
          SwitchListTile(
            secondary: const Icon(Icons.notifications_outlined, color: AppColors.primary),
            title: const Text('Push Notifications'),
            value: _pushNotifications,
            activeColor: AppColors.primary,
            onChanged: (v) => setState(() => _pushNotifications = v),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.location_on_outlined, color: AppColors.primary),
            title: const Text('Location Services'),
            value: _locationEnabled,
            activeColor: AppColors.primary,
            onChanged: (v) => setState(() => _locationEnabled = v),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.public, color: AppColors.primary),
            title: const Text('Make Reports Public'),
            subtitle: const Text('Show your reports on the public map', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            value: _publicReports,
            activeColor: AppColors.primary,
            onChanged: (v) => setState(() => _publicReports = v),
          ),
          _sectionHeader('Support'),
          ListTile(
            leading: const Icon(Icons.help_outline, color: AppColors.primary),
            title: const Text('FAQs'),
            trailing: const Icon(Icons.chevron_right, color: AppColors.textSecondary, size: 20),
            onTap: () => _showFAQs(context),
          ),
          ListTile(
            leading: const Icon(Icons.feedback_outlined, color: AppColors.primary),
            title: const Text('Send Feedback'),
            trailing: const Icon(Icons.chevron_right, color: AppColors.textSecondary, size: 20),
            onTap: () {},
          ),
          ListTile(
            leading: const Icon(Icons.description_outlined, color: AppColors.primary),
            title: const Text('Terms & Conditions'),
            trailing: const Icon(Icons.chevron_right, color: AppColors.textSecondary, size: 20),
            onTap: () {},
          ),
          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined, color: AppColors.primary),
            title: const Text('Privacy Policy'),
            trailing: const Icon(Icons.chevron_right, color: AppColors.textSecondary, size: 20),
            onTap: () {},
          ),
          _sectionHeader('Account Actions'),
          ListTile(
            leading: const Icon(Icons.logout, color: AppColors.error),
            title: const Text('Sign Out', style: TextStyle(color: AppColors.error, fontWeight: FontWeight.w600)),
            onTap: () => _confirmLogout(context),
          ),
          ListTile(
            leading: const Icon(Icons.delete_forever, color: AppColors.error),
            title: const Text('Delete Account', style: TextStyle(color: AppColors.error)),
            onTap: () => _confirmDelete(context),
          ),
          const SizedBox(height: 20),
          const Center(
            child: Text('CivicSense v1.0.0', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _sectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
      child: Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
    );
  }

  void _editName(BuildContext context) {
    final controller = TextEditingController(text: context.read<AuthService>().currentUser?.name ?? '');
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Edit Name'),
        content: TextField(controller: controller, decoration: const InputDecoration(hintText: 'Enter your name')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(
            onPressed: () async {
              if (controller.text.trim().isNotEmpty) {
                // Update in Firestore
                final auth = context.read<AuthService>();
                await auth.updateName(controller.text.trim());
                if (context.mounted) Navigator.pop(context);
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _changePassword(BuildContext context) {
    final auth = context.read<AuthService>();
    final email = auth.currentUser?.email ?? '';
    if (email.isNotEmpty) {
      auth.resetPassword(email);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Password reset link sent to $email'), backgroundColor: AppColors.success),
      );
    }
  }

  void _showFAQs(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('FAQs'),
        content: const SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('How do I report an issue?', style: TextStyle(fontWeight: FontWeight.w600)),
              SizedBox(height: 4),
              Text('Tap the Report tab, take a photo, and the AI will classify it automatically. Adjust the pin location if needed and submit.', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
              SizedBox(height: 16),
              Text('How do I track my report?', style: TextStyle(fontWeight: FontWeight.w600)),
              SizedBox(height: 4),
              Text('Go to your Profile to see all your submitted reports and their current status.', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
              SizedBox(height: 16),
              Text('What happens after I report?', style: TextStyle(fontWeight: FontWeight.w600)),
              SizedBox(height: 4),
              Text('Your report is sent to the relevant Union Council admin. They will review it and update the status. You will be asked to verify once it is marked as resolved.', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
              SizedBox(height: 16),
              Text('What if the issue is not resolved?', style: TextStyle(fontWeight: FontWeight.w600)),
              SizedBox(height: 4),
              Text('When asked to verify, tap "Not Resolved" and provide a reason. The complaint will be escalated to higher authorities.', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
            ],
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
      ),
    );
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Sign Out'),
        content: const Text('Are you sure you want to sign out?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sign Out', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (confirm == true && context.mounted) {
      await context.read<AuthService>().signOut();
      if (context.mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const AuthScreen()),
          (_) => false,
        );
      }
    }
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete Account'),
        content: const Text('This will permanently delete your account and all your data. This action cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (confirm == true && context.mounted) {
      await context.read<AuthService>().deleteAccount();
      if (context.mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const AuthScreen()),
          (_) => false,
        );
      }
    }
  }
}
