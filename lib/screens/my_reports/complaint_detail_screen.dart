import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../models/complaint.dart';
import '../../services/complaint_service.dart';
import '../../utils/constants.dart';

class ComplaintDetailScreen extends StatefulWidget {
  final Complaint complaint;

  const ComplaintDetailScreen({super.key, required this.complaint});

  @override
  State<ComplaintDetailScreen> createState() => _ComplaintDetailScreenState();
}

class _ComplaintDetailScreenState extends State<ComplaintDetailScreen> {
  final _complaintService = ComplaintService();
  final _disputeReasonController = TextEditingController();

  Future<void> _verifyResolved() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Confirm Resolution'),
        content: const Text('Has this issue been actually resolved in your area?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('No')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Yes, Resolved')),
        ],
      ),
    );
    if (confirm == true && mounted) {
      await _complaintService.verifyResolution(widget.complaint.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Resolution verified. Thank you!'), backgroundColor: AppColors.success),
        );
        Navigator.pop(context);
      }
    }
  }

  Future<void> _disputeResolved() async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Report Unresolved Issue'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('The issue has not been resolved? This will alert higher authorities for review.'),
            const SizedBox(height: 12),
            TextField(
              controller: _disputeReasonController,
              maxLines: 3,
              decoration: const InputDecoration(hintText: 'Describe why the issue is still unresolved...', border: OutlineInputBorder()),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, null), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(context, _disputeReasonController.text.trim()),
            child: const Text('Submit Dispute', style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
    );
    if (reason != null && reason.isNotEmpty && mounted) {
      await _complaintService.disputeResolution(widget.complaint.id, reason);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Dispute submitted. Higher authorities have been alerted.'), backgroundColor: AppColors.warning),
        );
        Navigator.pop(context);
      }
    }
  }

  void _openFullScreenImage(Uint8List bytes) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => _FullScreenImage(imageBytes: bytes)));
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.complaint;
    final categoryColor = c.category == IssueCategory.pothole
        ? AppColors.potholeColor
        : c.category == IssueCategory.garbage
            ? AppColors.garbageColor
            : AppColors.normalColor;

    final statusColor = c.status == ComplaintStatus.pending
        ? AppColors.warning
        : c.status == ComplaintStatus.inProgress
            ? AppColors.primary
            : c.status == ComplaintStatus.disputed
                ? AppColors.error
                : AppColors.success;

    Uint8List? imageBytes;
    if (c.imageUrl.isNotEmpty) { try { imageBytes = base64Decode(c.imageUrl); } catch (_) {} }

    Uint8List? afterBytes;
    if (c.afterImageUrl.isNotEmpty) { try { afterBytes = base64Decode(c.afterImageUrl); } catch (_) {} }

    return Scaffold(
      appBar: AppBar(title: const Text('Report Details')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Before/After comparison or single image
            if (afterBytes != null && imageBytes != null) ...[
              const Text('Before / After', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => _openFullScreenImage(imageBytes!),
                      child: Column(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.memory(imageBytes, height: 140, width: double.infinity, fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Container(height: 140, color: AppColors.surface)),
                          ),
                          const SizedBox(height: 4),
                          const Text('Before', style: TextStyle(fontSize: 11, color: AppColors.error, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => _openFullScreenImage(afterBytes!),
                      child: Column(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.memory(afterBytes, height: 140, width: double.infinity, fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Container(height: 140, color: AppColors.surface)),
                          ),
                          const SizedBox(height: 4),
                          const Text('After', style: TextStyle(fontSize: 11, color: AppColors.success, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ] else if (imageBytes != null)
              GestureDetector(
                onTap: () => _openFullScreenImage(imageBytes!),
                child: Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.memory(imageBytes, width: double.infinity, height: 220, fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(height: 220, color: AppColors.surface,
                              child: const Icon(Icons.image, size: 60, color: AppColors.textSecondary))),
                    ),
                    Positioned(bottom: 8, right: 8, child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.5), borderRadius: BorderRadius.circular(8)),
                      child: const Icon(Icons.zoom_in, color: Colors.white, size: 20),
                    )),
                  ],
                ),
              ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _Badge(label: c.categoryLabel, color: categoryColor),
                _Badge(label: c.statusLabel, color: statusColor),
                if (c.isFlagged) _Badge(label: 'Flagged', color: AppColors.error),
                if (c.disputeCount > 0) _Badge(label: 'Disputed ${c.disputeCount}x', color: AppColors.error),
              ],
            ),
            const SizedBox(height: 16),
            Text(c.description, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
            const SizedBox(height: 12),
            _InfoRow(icon: Icons.location_on_outlined, text: c.address),
            _InfoRow(icon: Icons.account_balance_outlined, text: c.ucName.isNotEmpty ? c.ucName : 'Unassigned'),
            _InfoRow(icon: Icons.calendar_today_outlined, text: DateFormat('d MMM yyyy, h:mm a').format(c.createdAt)),
            if (c.verificationPending) ...[
              const SizedBox(height: 20),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.verified_outlined, color: AppColors.primary, size: 20),
                        SizedBox(width: 8),
                        Expanded(child: Text('Verification Required', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.primary))),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'The admin has marked this issue as resolved. Please verify if the issue has actually been fixed in your area.',
                      style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _disputeResolved,
                            icon: const Icon(Icons.close, size: 18),
                            label: const Text('Not Resolved'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.error,
                              side: const BorderSide(color: AppColors.error),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _verifyResolved,
                            icon: const Icon(Icons.check, size: 18),
                            label: const Text('Yes, Resolved'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.success,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 24),
            const Text('Status History', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 12),
            if (c.statusHistory.isEmpty)
              const Text('No history yet', style: TextStyle(color: AppColors.textSecondary))
            else
              ...c.statusHistory.reversed.map((update) => _StatusHistoryTile(update: update)),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _disputeReasonController.dispose();
    super.dispose();
  }
}

class _FullScreenImage extends StatelessWidget {
  final Uint8List imageBytes;
  const _FullScreenImage({required this.imageBytes});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, elevation: 0),
      body: Center(child: InteractiveViewer(minScale: 0.5, maxScale: 4.0, child: Image.memory(imageBytes, fit: BoxFit.contain))),
    );
  }
}

class _Badge extends StatelessWidget {
  final String label;
  final Color color;
  const _Badge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(6)),
      child: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 13)),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String text;
  const _InfoRow({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.textSecondary),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13))),
        ],
      ),
    );
  }
}

class _StatusHistoryTile extends StatelessWidget {
  final StatusUpdate update;
  const _StatusHistoryTile({required this.update});

  @override
  Widget build(BuildContext context) {
    final color = update.status == ComplaintStatus.pending
        ? AppColors.warning
        : update.status == ComplaintStatus.inProgress
            ? AppColors.primary
            : update.status == ComplaintStatus.disputed
                ? AppColors.error
                : AppColors.success;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(8), border: Border.all(color: AppColors.border)),
      child: Row(
        children: [
          Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(update.statusLabel, style: TextStyle(fontWeight: FontWeight.w600, color: color, fontSize: 13)),
                if (update.note.isNotEmpty) Text(update.note, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              ],
            ),
          ),
          Text(DateFormat('d MMM, h:mm a').format(update.timestamp), style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
        ],
      ),
    );
  }
}
