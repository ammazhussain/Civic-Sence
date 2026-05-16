import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/complaint.dart';
import '../../services/auth_service.dart';
import '../../services/complaint_service.dart';
import '../../utils/constants.dart';
import 'complaint_detail_screen.dart';

class MyReportsScreen extends StatelessWidget {
  const MyReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = context.read<AuthService>().uid;
    final service = ComplaintService();

    return Scaffold(
      appBar: AppBar(title: const Text('My Reports')),
      body: uid == null
          ? const Center(child: Text('Not logged in'))
          : StreamBuilder<List<Complaint>>(
              stream: service.getUserComplaints(uid),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator(color: AppColors.primary));
                }
                final complaints = snapshot.data ?? [];
                if (complaints.isEmpty) {
                  return const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.inbox_outlined, size: 60, color: AppColors.textSecondary),
                        SizedBox(height: 12),
                        Text('No reports yet', style: TextStyle(color: AppColors.textSecondary, fontSize: 16)),
                      ],
                    ),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: complaints.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) => _ReportCard(
                    complaint: complaints[i],
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => ComplaintDetailScreen(complaint: complaints[i])),
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class _ReportCard extends StatelessWidget {
  final Complaint complaint;
  final VoidCallback onTap;

  const _ReportCard({required this.complaint, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final categoryColor = complaint.category == IssueCategory.pothole
        ? AppColors.potholeColor
        : complaint.category == IssueCategory.garbage
            ? AppColors.garbageColor
            : AppColors.normalColor;

    final statusColor = complaint.status == ComplaintStatus.pending
        ? AppColors.warning
        : complaint.status == ComplaintStatus.inProgress
            ? AppColors.primary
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
              width: 56,
              height: 56,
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
                  Text(complaint.description, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                            color: categoryColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(4)),
                        child: Text(complaint.categoryLabel,
                            style: TextStyle(fontSize: 10, color: categoryColor, fontWeight: FontWeight.w600)),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(4)),
                        child: Text(complaint.statusLabel,
                            style: TextStyle(fontSize: 10, color: statusColor, fontWeight: FontWeight.w600)),
                      ),
                      if (complaint.isFlagged) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                              color: AppColors.error.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(4)),
                          child: const Text('Flagged',
                              style: TextStyle(fontSize: 10, color: AppColors.error, fontWeight: FontWeight.w600)),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(DateFormat('d MMM yyyy').format(complaint.createdAt),
                      style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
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
