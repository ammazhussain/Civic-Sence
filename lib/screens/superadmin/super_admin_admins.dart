import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../../services/complaint_service.dart';
import '../../utils/constants.dart';

class SuperAdminAdmins extends StatelessWidget {
  const SuperAdminAdmins({super.key});

  @override
  Widget build(BuildContext context) {
    final firestore = FirebaseFirestore.instance;

    return Scaffold(
      body: SafeArea(
        child: StreamBuilder<QuerySnapshot>(
          stream: firestore.collection('admins').snapshots(),
          builder: (_, snap) {
            if (snap.connectionState == ConnectionState.waiting) {
              return const Center(
                  child: CircularProgressIndicator(color: AppColors.primary));
            }
            final docs = snap.data?.docs ?? [];
            final adminDocs = docs.where((d) {
              final data = d.data() as Map<String, dynamic>;
              return data['ucId'] != null && data['ucId'] != 'superadmin';
            }).toList();

            if (adminDocs.isEmpty) {
              return const Center(
                  child: Text('No admins',
                      style: TextStyle(color: AppColors.textSecondary)));
            }

            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: adminDocs.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (_, i) {
                final data = adminDocs[i].data() as Map<String, dynamic>;
                return _AdminCard(
                  docId: adminDocs[i].id,
                  name: data['name'] ?? 'Admin',
                  email: data['email'] ?? '',
                  ucName: data['ucName'] ?? 'Unknown',
                  ucId: data['ucId'] ?? '',
                );
              },
            );
          },
        ),
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.primary,
        onPressed: () => _showAddAdminDialog(context),
        child: const Icon(Icons.add, color: Colors.white),
      ),
    );
  }

  void _showAddAdminDialog(BuildContext context) {
    final nameController = TextEditingController();
    final emailController = TextEditingController();
    String? selectedUcId;

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (_, setState) => AlertDialog(
          title: const Text('Add UC Admin'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(
                      labelText: 'Admin Name',
                      hintText: 'e.g. Bahria UC Admin'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                      labelText: 'Admin Email',
                      hintText: 'admin@civicsense.pk'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: selectedUcId,
                  decoration: const InputDecoration(labelText: 'Assign to UC'),
                  items: ComplaintService.unionCouncils
                      .map((uc) => DropdownMenuItem(
                            value: uc.id,
                            child:
                                Text(uc.name, overflow: TextOverflow.ellipsis),
                          ))
                      .toList(),
                  onChanged: (v) => setState(() => selectedUcId = v),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                      color: AppColors.warning.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(8)),
                  child: const Text(
                    'Note: After adding here, you must also create this user in Firebase Authentication with the same email and a password.',
                    style: TextStyle(fontSize: 11, color: AppColors.warning),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () async {
                final name = nameController.text.trim();
                final email = emailController.text.trim().toLowerCase();
                if (name.isEmpty || email.isEmpty || selectedUcId == null) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    const SnackBar(content: Text('Fill all fields')),
                  );
                  return;
                }
                final uc = ComplaintService.unionCouncils
                    .firstWhere((u) => u.id == selectedUcId);
                await FirebaseFirestore.instance.collection('admins').add({
                  'name': name,
                  'email': email,
                  'ucId': uc.id,
                  'ucName': uc.name,
                  'role': 'admin',
                  'createdAt': Timestamp.now(),
                });
                if (dialogContext.mounted) Navigator.pop(dialogContext);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text(
                            'Admin added. Now create this account in Firebase Authentication.'),
                        backgroundColor: AppColors.success),
                  );
                }
              },
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
  }
}

class _AdminCard extends StatelessWidget {
  final String docId;
  final String name;
  final String email;
  final String ucName;
  final String ucId;

  const _AdminCard(
      {required this.docId,
      required this.name,
      required this.email,
      required this.ucName,
      required this.ucId});

  Future<void> _remove(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Remove Admin'),
        content: Text(
            'Remove $name from $ucName? They won\'t be able to login as admin anymore. (You must also delete from Firebase Auth manually.)'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child:
                const Text('Remove', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    await FirebaseFirestore.instance.collection('admins').doc(docId).delete();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Admin removed'), backgroundColor: AppColors.success),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: AppColors.primary.withValues(alpha: 0.12),
            child: Text(name.isNotEmpty ? name[0].toUpperCase() : 'A',
                style: const TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                    fontSize: 18)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 14)),
                Text(email,
                    style: const TextStyle(
                        fontSize: 11, color: AppColors.textSecondary)),
                const SizedBox(height: 4),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(4)),
                  child: Text(ucName,
                      style: const TextStyle(
                          fontSize: 10,
                          color: AppColors.primary,
                          fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline, color: AppColors.error),
            onPressed: () => _remove(context),
          ),
        ],
      ),
    );
  }
}
