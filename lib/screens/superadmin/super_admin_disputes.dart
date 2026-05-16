import 'dart:convert';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../models/complaint.dart';
import '../../services/complaint_service.dart';
import '../../utils/constants.dart';
import '../admin/admin_complaint_detail.dart';

class SuperAdminDisputes extends StatelessWidget {
  const SuperAdminDisputes({super.key});

  @override
  Widget build(BuildContext context) {
    final service = ComplaintService();
    return SafeArea(
      child: StreamBuilder<List<Complaint>>(
        stream: service.getAllComplaints(),
        builder: (_, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: AppColors.primary));
          }
          final disputed = (snap.data ?? []).where((c) => c.status == ComplaintStatus.disputed).toList();

          if (disputed.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.check_circle_outline, size: 60, color: AppColors.success.withValues(alpha: 0.5)),
                  const SizedBox(height: 12),
                  const Text('No disputed reports', style: TextStyle(color: AppColors.textSecondary, fontSize: 15)),
                  const SizedBox(height: 4),
                  const Text('All admins are performing well', style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                ],
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: disputed.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (_, i) => _DisputeCard(complaint: disputed[i]),
          );
        },
      ),
    );
  }
}

class _DisputeCard extends StatelessWidget {
  final Complaint complaint;
  const _DisputeCard({required this.complaint});

  @override
  Widget build(BuildContext context) {
    Uint8List? imageBytes;
    if (complaint.imageUrl.isNotEmpty) {
      try { imageBytes = base64Decode(complaint.imageUrl); } catch (_) {}
    }

    return GestureDetector(
      onTap: () => Navigator.push(context, MaterialPageRoute(
        builder: (_) => AdminComplaintDetail(complaint: complaint, showFullUserInfo: true),
      )),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.error.withValues(alpha: 0.4), width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.gavel, color: AppColors.error, size: 20),
                const SizedBox(width: 8),
                const Text('DISPUTED', style: TextStyle(color: AppColors.error, fontWeight: FontWeight.w800, fontSize: 13)),
                const Spacer(),
                if (complaint.disputeCount > 1)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(color: AppColors.error, borderRadius: BorderRadius.circular(10)),
                    child: Text('${complaint.disputeCount}x', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                if (imageBytes != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.memory(imageBytes, width: 80, height: 80, fit: BoxFit.cover),
                  )
                else
                  Container(width: 80, height: 80, decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(8)),
                      child: const Icon(Icons.image, color: AppColors.textSecondary)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(complaint.description, maxLines: 2, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                      const SizedBox(height: 4),
                      Text(complaint.address, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(4)),
                        child: Text(complaint.ucName, style: const TextStyle(fontSize: 10, color: AppColors.primary, fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Admin info
            _AdminInfoBox(ucId: complaint.ucId),
            const SizedBox(height: 10),
            // Citizen info (super admin sees full info)
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(8)),
              child: Row(
                children: [
                  const Icon(Icons.person_outline, size: 16, color: AppColors.textSecondary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('CITIZEN', style: TextStyle(fontSize: 9, color: AppColors.textSecondary, fontWeight: FontWeight.w700)),
                        Text(complaint.userName, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            // Dispute reason from status history
            ...complaint.statusHistory.where((s) => s.status == ComplaintStatus.disputed).map((s) => Container(
              margin: const EdgeInsets.only(top: 6),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: AppColors.error.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(8)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.format_quote, size: 16, color: AppColors.error),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('CITIZEN\'S REASON', style: TextStyle(fontSize: 9, color: AppColors.error, fontWeight: FontWeight.w700)),
                        Text(s.note, style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic)),
                        const SizedBox(height: 4),
                        Text(DateFormat('d MMM yyyy, h:mm a').format(s.timestamp),
                            style: const TextStyle(fontSize: 10, color: AppColors.textSecondary)),
                      ],
                    ),
                  ),
                ],
              ),
            )),
          ],
        ),
      ),
    );
  }
}

class _AdminInfoBox extends StatelessWidget {
  final String ucId;
  const _AdminInfoBox({required this.ucId});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<QuerySnapshot>(
      future: FirebaseFirestore.instance.collection('admins').where('ucId', isEqualTo: ucId).limit(1).get(),
      builder: (_, snap) {
        if (!snap.hasData) {
          return const SizedBox(height: 40);
        }
        if (snap.data!.docs.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: AppColors.warning.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(8)),
            child: const Row(
              children: [
                Icon(Icons.warning_amber, size: 16, color: AppColors.warning),
                SizedBox(width: 6),
                Text('No admin assigned', style: TextStyle(fontSize: 12, color: AppColors.warning)),
              ],
            ),
          );
        }
        final data = snap.data!.docs.first.data() as Map<String, dynamic>;
        return Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: AppColors.warning.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(8)),
          child: Row(
            children: [
              const Icon(Icons.admin_panel_settings, size: 16, color: AppColors.warning),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('RESPONSIBLE ADMIN', style: TextStyle(fontSize: 9, color: AppColors.warning, fontWeight: FontWeight.w700)),
                    Text('${data['name'] ?? 'Admin'} (${data['email'] ?? ''})',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
