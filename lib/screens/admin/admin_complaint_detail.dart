import 'dart:convert';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'dart:io';
import '../../models/complaint.dart';
import '../../services/auth_service.dart';
import '../../services/complaint_service.dart';
import '../../utils/constants.dart';
import '../../utils/privacy_util.dart';

class AdminComplaintDetail extends StatefulWidget {
  final Complaint complaint;
  final bool showFullUserInfo;
  const AdminComplaintDetail({super.key, required this.complaint, this.showFullUserInfo = false});

  @override
  State<AdminComplaintDetail> createState() => _AdminComplaintDetailState();
}

class _AdminComplaintDetailState extends State<AdminComplaintDetail> {
  final _complaintService = ComplaintService();
  final _noteController = TextEditingController();
  final _picker = ImagePicker();
  bool _updating = false;

  bool get _isFullyResolved {
    final c = widget.complaint;
    return c.status == ComplaintStatus.resolved && !c.verificationPending;
  }

  Future<void> _updateStatus(ComplaintStatus newStatus) async {
    String? afterImageBase64;
    if (newStatus == ComplaintStatus.resolved) {
      final uploadAfter = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Upload After Photo'),
          content: const Text(
              'Please upload a photo showing the issue has been resolved. This will be shown to the citizen for verification.'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Skip')),
            TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Upload Photo')),
          ],
        ),
      );
      if (uploadAfter == true) {
        final picked = await _picker.pickImage(
            source: ImageSource.camera, maxWidth: 1024, imageQuality: 85);
        if (picked != null) {
          final bytes = await File(picked.path).readAsBytes();
          afterImageBase64 = base64Encode(bytes);
        }
      }
    }

    setState(() => _updating = true);
    try {
      await _complaintService.updateStatus(
          widget.complaint.id, newStatus, _noteController.text.trim());
      if (afterImageBase64 != null) {
        await _complaintService.uploadAfterImage(
            widget.complaint.id, afterImageBase64);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Status updated to ${_statusLabel(newStatus)}'),
              backgroundColor: AppColors.success),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Error: $e'), backgroundColor: AppColors.error));
      }
    } finally {
      if (mounted) setState(() => _updating = false);
    }
  }

  Future<void> _deleteComplaint() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete Complaint'),
        content: const Text('This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete',
                  style: TextStyle(color: AppColors.error))),
        ],
      ),
    );
    if (confirm != true) return;
    await _complaintService.deleteComplaint(widget.complaint.id);
    if (mounted) Navigator.pop(context);
  }

  void _showUpdateStatusSheet() {
    final c = widget.complaint;
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Update Status',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 16),
              TextFormField(
                  controller: _noteController,
                  maxLines: 2,
                  decoration:
                      const InputDecoration(hintText: 'Add a note (optional)')),
              const SizedBox(height: 16),
              if (c.status != ComplaintStatus.inProgress)
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      _updateStatus(ComplaintStatus.inProgress);
                    },
                    icon: const Icon(Icons.construction, size: 18),
                    label: const Text('Mark as In Progress'),
                    style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primary,
                        side: const BorderSide(color: AppColors.primary),
                        padding: const EdgeInsets.symmetric(vertical: 14)),
                  ),
                ),
              if (c.status != ComplaintStatus.inProgress)
                const SizedBox(height: 10),
              if (c.status != ComplaintStatus.resolved)
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      _updateStatus(ComplaintStatus.resolved);
                    },
                    icon: const Icon(Icons.check_circle, size: 18),
                    label: const Text('Mark as Resolved'),
                    style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14)),
                  ),
                ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  void _openFullScreenImage(Uint8List bytes) {
    Navigator.push(context,
        MaterialPageRoute(builder: (_) => _FullScreenImage(imageBytes: bytes)));
  }

  Future<void> _notifyAdmin() async {
    final c = widget.complaint;
    final firestore = FirebaseFirestore.instance;
    final messageController = TextEditingController(
      text: 'This disputed complaint requires your immediate attention. Please review and take appropriate action.',
    );

    // Get admin info
    final adminQuery = await firestore.collection('admins').where('ucId', isEqualTo: c.ucId).limit(1).get();
    if (adminQuery.docs.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No admin assigned to this UC'), backgroundColor: AppColors.warning),
        );
      }
      return;
    }
    final adminData = adminQuery.docs.first.data();
    final adminName = adminData['name'] ?? 'Admin';
    final adminEmail = adminData['email'] ?? '';

    if (!mounted) return;

    final shouldSend = await showDialog<bool>(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: const Text('Notify Admin'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.warning.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(adminName, style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(adminEmail, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  Text('UC: ${c.ucName}', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                ],
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: messageController,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Message',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dCtx, false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(dCtx, true),
            child: const Text('Send Notification'),
          ),
        ],
      ),
    );

    if (shouldSend != true) return;

    try {
      final auth = context.read<AuthService>();
      final senderName = auth.currentUser?.name ?? 'Super Admin';

      await firestore.collection('notifications').add({
        'recipientEmail': adminEmail,
        'recipientUcId': c.ucId,
        'senderName': senderName,
        'senderRole': 'superadmin',
        'message': messageController.text.trim(),
        'complaintId': c.id,
        'complaintDescription': c.description,
        'type': 'dispute_alert',
        'read': false,
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Notification sent to $adminName'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  String _statusLabel(ComplaintStatus s) {
    switch (s) {
      case ComplaintStatus.pending:
        return 'Pending';
      case ComplaintStatus.inProgress:
        return 'In Progress';
      case ComplaintStatus.resolved:
        return 'Resolved';
      case ComplaintStatus.disputed:
        return 'Disputed';
    }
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
    if (c.imageUrl.isNotEmpty) {
      try {
        imageBytes = base64Decode(c.imageUrl);
      } catch (_) {}
    }

    Uint8List? afterBytes;
    if (c.afterImageUrl.isNotEmpty) {
      try {
        afterBytes = base64Decode(c.afterImageUrl);
      } catch (_) {}
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Complaint Detail'),
        actions: [
          IconButton(
              icon: const Icon(Icons.delete_outline, color: AppColors.error),
              onPressed: _deleteComplaint)
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (afterBytes != null && imageBytes != null) ...[
              const Text('Before / After',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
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
                            child: Image.memory(imageBytes,
                                height: 140,
                                width: double.infinity,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Container(
                                    height: 140, color: AppColors.surface)),
                          ),
                          const SizedBox(height: 4),
                          const Text('Before',
                              style: TextStyle(
                                  fontSize: 11,
                                  color: AppColors.error,
                                  fontWeight: FontWeight.w600)),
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
                            child: Image.memory(afterBytes,
                                height: 140,
                                width: double.infinity,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Container(
                                    height: 140, color: AppColors.surface)),
                          ),
                          const SizedBox(height: 4),
                          const Text('After',
                              style: TextStyle(
                                  fontSize: 11,
                                  color: AppColors.success,
                                  fontWeight: FontWeight.w600)),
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
                      child: Image.memory(imageBytes,
                          width: double.infinity,
                          height: 220,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                              height: 220,
                              color: AppColors.surface,
                              child: const Icon(Icons.image,
                                  size: 60, color: AppColors.textSecondary))),
                    ),
                    Positioned(
                        bottom: 8,
                        right: 8,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.5),
                              borderRadius: BorderRadius.circular(8)),
                          child: const Icon(Icons.zoom_in,
                              color: Colors.white, size: 20),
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
                if (c.isFlagged)
                  _Badge(label: 'FLAGGED', color: AppColors.error),
                if (c.disputeCount > 0)
                  _Badge(
                      label: 'Disputed ${c.disputeCount}x',
                      color: AppColors.error),
                if (_isFullyResolved)
                  _Badge(label: 'Verified', color: AppColors.success),
              ],
            ),
            const SizedBox(height: 12),
            Text(c.description,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
            const SizedBox(height: 12),
            _InfoRow(
              icon: Icons.person_outline,
              text: widget.showFullUserInfo
                  ? 'By ${c.userName}'
                  : 'By ${PrivacyUtil.maskName(c.userName)}',
            ),
            _LocationRow(
              address: c.address,
              latitude: c.latitude,
              longitude: c.longitude,
            ),
            _InfoRow(
                icon: Icons.account_balance_outlined,
                text: c.ucName.isNotEmpty ? c.ucName : 'Unassigned'),
            _InfoRow(
                icon: Icons.calendar_today_outlined,
                text: DateFormat('d MMM yyyy, h:mm a').format(c.createdAt)),
            if (!_isFullyResolved) ...[
              const SizedBox(height: 20),
              _updating
                  ? const Center(
                      child:
                          CircularProgressIndicator(color: AppColors.primary))
                  : SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _showUpdateStatusSheet,
                        icon: const Icon(Icons.edit, size: 18),
                        label: const Text('Update Status'),
                        style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            backgroundColor: AppColors.primary),
                      ),
                    ),
              // Show Notify Admin button only for super admin viewing disputed complaints
              if (widget.showFullUserInfo && c.status == ComplaintStatus.disputed) ...[
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _notifyAdmin,
                    icon: const Icon(Icons.notifications_active, size: 18),
                    label: const Text('Notify UC Admin'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.warning,
                      side: const BorderSide(color: AppColors.warning),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
              ],
            ],
            if (_isFullyResolved)
              Padding(
                padding: const EdgeInsets.only(top: 20),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.success.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                        color: AppColors.success.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.verified,
                          color: AppColors.success, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                          child: Text('Resolved and verified by citizen.',
                              style: TextStyle(
                                  color: AppColors.success,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600))),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 24),
            const Text('Status History',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 12),
            if (c.statusHistory.isEmpty)
              const Text('No history yet',
                  style: TextStyle(color: AppColors.textSecondary))
            else
              ...c.statusHistory.reversed.map((update) {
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
                  decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.border)),
                  child: Row(
                    children: [
                      Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                              color: color, shape: BoxShape.circle)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(update.statusLabel,
                                style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: color,
                                    fontSize: 13)),
                            if (update.note.isNotEmpty)
                              Text(update.note,
                                  style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSecondary)),
                          ],
                        ),
                      ),
                      Text(DateFormat('d MMM, h:mm a').format(update.timestamp),
                          style: const TextStyle(
                              fontSize: 11, color: AppColors.textSecondary)),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _noteController.dispose();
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
      appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          elevation: 0),
      body: Center(
          child: InteractiveViewer(
              minScale: 0.5,
              maxScale: 4.0,
              child: Image.memory(imageBytes, fit: BoxFit.contain))),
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
      decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(6)),
      child: Text(label,
          style: TextStyle(
              color: color, fontWeight: FontWeight.w600, fontSize: 13)),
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
          Expanded(
              child: Text(text,
                  style: const TextStyle(
                      color: AppColors.textSecondary, fontSize: 13))),
        ],
      ),
    );
  }
}

class _LocationRow extends StatelessWidget {
  final String address;
  final double latitude;
  final double longitude;
  const _LocationRow({
    required this.address,
    required this.latitude,
    required this.longitude,
  });

  Future<void> _openInMaps(BuildContext context) async {
    final url = Uri.parse(
        'https://www.google.com/maps/search/?api=1&query=$latitude,$longitude');
    try {
      final ok = await launchUrl(url, mode: LaunchMode.externalApplication);
      if (!ok && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not open Google Maps'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error opening map: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: InkWell(
        onTap: () => _openInMaps(context),
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
          child: Row(
            children: [
              const Icon(Icons.location_on_outlined,
                  size: 18, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      address.isEmpty ? 'Tap to open in Google Maps' : address,
                      style: const TextStyle(
                          color: AppColors.primary,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          decoration: TextDecoration.underline,
                          decorationColor: AppColors.primary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${latitude.toStringAsFixed(6)}, ${longitude.toStringAsFixed(6)}',
                      style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11,
                          fontFamily: 'monospace'),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.open_in_new,
                  size: 16, color: AppColors.primary),
            ],
          ),
        ),
      ),
    );
  }
}
