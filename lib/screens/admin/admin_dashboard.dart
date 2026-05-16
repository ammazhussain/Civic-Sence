import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/complaint.dart';
import '../../services/auth_service.dart';
import '../../services/complaint_service.dart';
import '../../utils/constants.dart';
import 'admin_complaint_detail.dart';

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  final _complaintService = ComplaintService();
  String? _categoryFilter;
  String? _statusFilter;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    final adminUcId = auth.currentUser?.ucId ?? '';
    final adminUcName = auth.currentUser?.ucName ?? '';

    final stream = adminUcId.isNotEmpty
        ? _complaintService.getComplaintsByUC(adminUcId)
        : _complaintService.getAllComplaints();

    return Scaffold(
      appBar: AppBar(
        title: Text(adminUcName.isNotEmpty ? adminUcName : 'Admin Dashboard'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: () => setState(() {})),
        ],
      ),
      body: StreamBuilder<List<Complaint>>(
        stream: stream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: AppColors.primary));
          }
          final allComplaints = snapshot.data ?? [];
          var complaints = allComplaints;
          if (_categoryFilter != null) {
            complaints = complaints.where((c) => c.category.name == _categoryFilter).toList();
          }
          if (_statusFilter != null) {
            complaints = complaints.where((c) => c.status.name == _statusFilter).toList();
          }

          final pending = allComplaints.where((c) => c.status == ComplaintStatus.pending).length;
          final inProgress = allComplaints.where((c) => c.status == ComplaintStatus.inProgress).length;
          final resolved = allComplaints.where((c) => c.status == ComplaintStatus.resolved).length;

          return Column(
            children: [
              if (adminUcName.isNotEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  color: AppColors.primary.withValues(alpha: 0.08),
                  child: Row(
                    children: [
                      const Icon(Icons.account_balance, size: 16, color: AppColors.primary),
                      const SizedBox(width: 8),
                      Text('Managing: $adminUcName', style: const TextStyle(fontSize: 13, color: AppColors.primary, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    _StatCard('Total', allComplaints.length, AppColors.primary),
                    const SizedBox(width: 8),
                    _StatCard('Pending', pending, AppColors.warning),
                    const SizedBox(width: 8),
                    _StatCard('In Progress', inProgress, AppColors.primaryLight),
                    const SizedBox(width: 8),
                    _StatCard('Resolved', resolved, AppColors.success),
                  ],
                ),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    _buildFilter('Category', _categoryFilter, ['pothole', 'garbage'],
                        (v) => setState(() => _categoryFilter = v)),
                    const SizedBox(width: 8),
                    _buildFilter('Status', _statusFilter, ['pending', 'inProgress', 'resolved'],
                        (v) => setState(() => _statusFilter = v)),
                    if (_categoryFilter != null || _statusFilter != null)
                      Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: ActionChip(
                          label: const Text('Clear', style: TextStyle(fontSize: 12)),
                          onPressed: () => setState(() {
                            _categoryFilter = null;
                            _statusFilter = null;
                          }),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: complaints.isEmpty
                    ? const Center(child: Text('No complaints found'))
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: complaints.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (_, i) => _AdminComplaintCard(
                          complaint: complaints[i],
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => AdminComplaintDetail(complaint: complaints[i])),
                          ),
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildFilter(String label, String? value, List<String> options, Function(String?) onSelected) {
    return PopupMenuButton<String?>(
      onSelected: onSelected,
      itemBuilder: (_) => [
        PopupMenuItem(value: null, child: Text('All $label')),
        ...options.map((o) => PopupMenuItem(value: o, child: Text(o[0].toUpperCase() + o.substring(1)))),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: value != null ? AppColors.primary : AppColors.border),
          color: value != null ? AppColors.primary.withValues(alpha: 0.08) : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(value ?? label, style: TextStyle(fontSize: 13, color: value != null ? AppColors.primary : AppColors.textSecondary)),
            const SizedBox(width: 4),
            Icon(Icons.arrow_drop_down, size: 18, color: value != null ? AppColors.primary : AppColors.textSecondary),
          ],
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final int count;
  final Color color;

  const _StatCard(this.label, this.count, this.color);

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text('$count', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: color)),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(fontSize: 11, color: color), textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

class _AdminComplaintCard extends StatelessWidget {
  final Complaint complaint;
  final VoidCallback onTap;

  const _AdminComplaintCard({required this.complaint, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = complaint.category == IssueCategory.pothole
        ? AppColors.potholeColor
        : complaint.category == IssueCategory.garbage
            ? AppColors.garbageColor
            : AppColors.textSecondary;
    final statusColor = complaint.status == ComplaintStatus.pending
        ? AppColors.warning
        : complaint.status == ComplaintStatus.inProgress
            ? AppColors.primary
            : complaint.status == ComplaintStatus.disputed
                ? AppColors.error
                : AppColors.success;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(8)),
              clipBehavior: Clip.antiAlias,
              child: complaint.imageUrl.isNotEmpty
                  ? Image.memory(base64Decode(complaint.imageUrl), fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(color: AppColors.surface, child: const Icon(Icons.image)))
                  : Container(color: AppColors.surface, child: const Icon(Icons.image)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(complaint.description, maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                      ),
                      if (complaint.isFlagged)
                        Container(
                          margin: const EdgeInsets.only(left: 6),
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(color: AppColors.error.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(4)),
                          child: const Text('FLAGGED', style: TextStyle(fontSize: 9, color: AppColors.error, fontWeight: FontWeight.w700)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(4)),
                        child: Text(complaint.categoryLabel, style: TextStyle(fontSize: 10, color: color, fontWeight: FontWeight.w600)),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(color: statusColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(4)),
                        child: Text(complaint.statusLabel, style: TextStyle(fontSize: 10, color: statusColor, fontWeight: FontWeight.w600)),
                      ),
                      const Spacer(),
                      Text(DateFormat('d MMM').format(complaint.createdAt),
                          style: const TextStyle(fontSize: 10, color: AppColors.textSecondary)),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text('By ${complaint.userName}', style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.textSecondary, size: 20),
          ],
        ),
      ),
    );
  }
}
