import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/complaint.dart';
import '../../services/auth_service.dart';
import '../../services/complaint_service.dart';
import '../../utils/constants.dart';
import '../admin/admin_complaint_detail.dart';

class SuperAdminHome extends StatelessWidget {
  const SuperAdminHome({super.key});

  void _openFilteredList(BuildContext context, String title, ComplaintStatus? filterStatus) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _FilteredComplaintsScreen(title: title, filterStatus: filterStatus),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthService>().currentUser;
    final service = ComplaintService();
    final firestore = FirebaseFirestore.instance;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppColors.primary, AppColors.primaryDark],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const CircleAvatar(
                        radius: 22,
                        backgroundColor: Colors.white24,
                        child: Icon(Icons.shield, color: Colors.white, size: 24),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Welcome, ${user?.name ?? 'Super Admin'}',
                                style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
                            const Text('System-wide oversight',
                                style: TextStyle(color: Colors.white70, fontSize: 12)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            StreamBuilder<List<Complaint>>(
              stream: service.getAllComplaints(),
              builder: (_, snap) {
                final all = snap.data ?? [];
                final pending = all.where((c) => c.status == ComplaintStatus.pending).length;
                final inProgress = all.where((c) => c.status == ComplaintStatus.inProgress).length;
                final resolved = all.where((c) => c.status == ComplaintStatus.resolved).length;
                final disputed = all.where((c) => c.status == ComplaintStatus.disputed).length;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('System Stats', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    const Text('Tap any stat to view filtered complaints', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        _Stat('Total', all.length, AppColors.primary, Icons.bar_chart,
                            onTap: () => _openFilteredList(context, 'All Complaints', null)),
                        const SizedBox(width: 8),
                        _Stat('Pending', pending, AppColors.warning, Icons.hourglass_empty,
                            onTap: () => _openFilteredList(context, 'Pending Complaints', ComplaintStatus.pending)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _Stat('In Progress', inProgress, AppColors.primaryLight, Icons.construction,
                            onTap: () => _openFilteredList(context, 'In Progress', ComplaintStatus.inProgress)),
                        const SizedBox(width: 8),
                        _Stat('Resolved', resolved, AppColors.success, Icons.check_circle_outline,
                            onTap: () => _openFilteredList(context, 'Resolved Complaints', ComplaintStatus.resolved)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (disputed > 0)
                      GestureDetector(
                        onTap: () => _openFilteredList(context, 'Disputed Complaints', ComplaintStatus.disputed),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppColors.error.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.gavel, color: AppColors.error, size: 22),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text('$disputed disputed report${disputed == 1 ? '' : 's'} need review',
                                    style: const TextStyle(color: AppColors.error, fontWeight: FontWeight.w700)),
                              ),
                              const Icon(Icons.chevron_right, color: AppColors.error, size: 20),
                            ],
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),

            const SizedBox(height: 24),

            // Per-UC breakdown
            const Text('UC Performance', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            StreamBuilder<QuerySnapshot>(
              stream: firestore.collection('admins').snapshots(),
              builder: (_, adminSnap) {
                if (!adminSnap.hasData) {
                  return const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator(color: AppColors.primary)));
                }
                final adminDocs = adminSnap.data!.docs.where((d) {
                  final data = d.data() as Map<String, dynamic>;
                  return data['ucId'] != null && data['ucId'] != 'superadmin';
                }).toList();

                return StreamBuilder<List<Complaint>>(
                  stream: service.getAllComplaints(),
                  builder: (_, cSnap) {
                    final all = cSnap.data ?? [];
                    return Column(
                      children: adminDocs.map((doc) {
                        final data = doc.data() as Map<String, dynamic>;
                        final ucId = data['ucId'] as String? ?? '';
                        final ucName = data['ucName'] as String? ?? 'Unknown';
                        final ucComplaints = all.where((c) => c.ucId == ucId).toList();
                        final ucResolved = ucComplaints.where((c) => c.status == ComplaintStatus.resolved).length;
                        final ucDisputed = ucComplaints.where((c) => c.status == ComplaintStatus.disputed).length;
                        final rate = ucComplaints.isNotEmpty ? (ucResolved / ucComplaints.length * 100).toStringAsFixed(0) : '0';

                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(ucName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                                    Text('${ucComplaints.length} reports • $ucResolved resolved • $rate% rate',
                                        style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                                  ],
                                ),
                              ),
                              if (ucDisputed > 0)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(color: AppColors.error.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(6)),
                                  child: Text('$ucDisputed disputed', style: const TextStyle(color: AppColors.error, fontSize: 11, fontWeight: FontWeight.w700)),
                                ),
                            ],
                          ),
                        );
                      }).toList(),
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final int count;
  final Color color;
  final IconData icon;
  final VoidCallback? onTap;
  const _Stat(this.label, this.count, this.color, this.icon, {this.onTap});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withValues(alpha: 0.2)),
          ),
          child: Row(
            children: [
              Icon(icon, color: color, size: 26),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$count', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: color)),
                    Text(label, style: TextStyle(fontSize: 11, color: color.withValues(alpha: 0.8))),
                  ],
                ),
              ),
              if (onTap != null)
                Icon(Icons.chevron_right, color: color.withValues(alpha: 0.5), size: 18),
            ],
          ),
        ),
      ),
    );
  }
}

/// Screen showing filtered complaints when a stat card is tapped
class _FilteredComplaintsScreen extends StatelessWidget {
  final String title;
  final ComplaintStatus? filterStatus;

  const _FilteredComplaintsScreen({required this.title, required this.filterStatus});

  @override
  Widget build(BuildContext context) {
    final service = ComplaintService();
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<List<Complaint>>(
        stream: service.getAllComplaints(),
        builder: (_, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: AppColors.primary));
          }
          var complaints = snap.data ?? [];
          if (filterStatus != null) {
            complaints = complaints.where((c) => c.status == filterStatus).toList();
          }
          if (complaints.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.inbox_outlined, size: 60, color: AppColors.textSecondary.withValues(alpha: 0.5)),
                  const SizedBox(height: 12),
                  Text('No complaints', style: TextStyle(color: AppColors.textSecondary)),
                ],
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: complaints.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (_, i) => _ComplaintListItem(complaint: complaints[i]),
          );
        },
      ),
    );
  }
}

class _ComplaintListItem extends StatelessWidget {
  final Complaint complaint;
  const _ComplaintListItem({required this.complaint});

  @override
  Widget build(BuildContext context) {
    final statusColor = complaint.status == ComplaintStatus.pending
        ? AppColors.warning
        : complaint.status == ComplaintStatus.inProgress
            ? AppColors.primaryLight
            : complaint.status == ComplaintStatus.resolved
                ? AppColors.success
                : AppColors.error;

    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => AdminComplaintDetail(complaint: complaint, showFullUserInfo: true),
        ),
      ),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: complaint.imageUrl.isNotEmpty
                  ? Image.memory(
                      base64Decode(complaint.imageUrl),
                      width: 60,
                      height: 60,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(width: 60, height: 60, color: AppColors.surface, child: const Icon(Icons.image)),
                    )
                  : Container(width: 60, height: 60, color: AppColors.surface, child: const Icon(Icons.image)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(complaint.description, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Text(complaint.address, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(4)),
                        child: Text(complaint.ucName.isEmpty ? 'Unassigned' : complaint.ucName,
                            style: const TextStyle(fontSize: 10, color: AppColors.primary, fontWeight: FontWeight.w700)),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(color: statusColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(4)),
                        child: Text(complaint.statusLabel, style: TextStyle(fontSize: 10, color: statusColor, fontWeight: FontWeight.w700)),
                      ),
                      const Spacer(),
                      Text(DateFormat('d MMM').format(complaint.createdAt),
                          style: const TextStyle(fontSize: 10, color: AppColors.textSecondary)),
                    ],
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.textSecondary, size: 18),
          ],
        ),
      ),
    );
  }
}
