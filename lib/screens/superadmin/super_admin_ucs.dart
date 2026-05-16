import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../models/complaint.dart';
import '../../services/complaint_service.dart';
import '../../utils/constants.dart';

class SuperAdminUCs extends StatelessWidget {
  const SuperAdminUCs({super.key});

  @override
  Widget build(BuildContext context) {
    final ucs = ComplaintService.unionCouncils;

    return SafeArea(
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            color: AppColors.warning.withValues(alpha: 0.08),
            child: const Row(
              children: [
                Icon(Icons.info_outline, color: AppColors.warning, size: 18),
                SizedBox(width: 8),
                Expanded(
                  child: Text('Tap any UC to view detailed info, assigned admin, and stats',
                      style: TextStyle(fontSize: 12, color: AppColors.warning, fontWeight: FontWeight.w500)),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: ucs.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (_, i) {
                final uc = ucs[i];
                return GestureDetector(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => _UCDetailScreen(uc: uc)),
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
                              child: const Icon(Icons.map, color: AppColors.primary, size: 20),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(uc.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                                  Text(uc.area, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_right, color: AppColors.textSecondary, size: 20),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(4)),
                              child: Text('ID: ${uc.id}', style: const TextStyle(fontSize: 10, color: AppColors.primary, fontFamily: 'monospace')),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(color: AppColors.success.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(4)),
                              child: Text('${uc.boundary.length} points', style: const TextStyle(fontSize: 10, color: AppColors.success)),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _UCDetailScreen extends StatelessWidget {
  final UnionCouncil uc;
  const _UCDetailScreen({required this.uc});

  @override
  Widget build(BuildContext context) {
    final firestore = FirebaseFirestore.instance;
    final service = ComplaintService();

    // Calculate UC center
    double centerLat = 0, centerLng = 0;
    for (final point in uc.boundary) {
      centerLat += point.lat;
      centerLng += point.lng;
    }
    centerLat /= uc.boundary.length;
    centerLng /= uc.boundary.length;
    final ucCenter = LatLng(centerLat, centerLng);

    // Build polygon points
    final ucBoundary = uc.boundary.map((p) => LatLng(p.lat, p.lng)).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(uc.name),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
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
                      const Icon(Icons.map, color: Colors.white, size: 28),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(uc.name,
                                style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                            Text(uc.area,
                                style: const TextStyle(color: Colors.white70, fontSize: 12)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),
            const Text('Boundary Map', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                height: 200,
                child: GoogleMap(
                  initialCameraPosition: CameraPosition(target: ucCenter, zoom: 13),
                  polygons: {
                    Polygon(
                      polygonId: const PolygonId('uc_boundary'),
                      points: ucBoundary,
                      strokeWidth: 2,
                      strokeColor: AppColors.primary,
                      fillColor: AppColors.primary.withValues(alpha: 0.2),
                    ),
                  },
                  zoomControlsEnabled: false,
                  myLocationButtonEnabled: false,
                  gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{
                    Factory<OneSequenceGestureRecognizer>(
                        () => EagerGestureRecognizer()),
                  },
                ),
              ),
            ),

            const SizedBox(height: 20),
            const Text('UC Information', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            _InfoBox(
              children: [
                _InfoLine('Name', uc.name),
                _InfoLine('Area', uc.area),
                _InfoLine('ID', uc.id, monospace: true),
                _InfoLine('Boundary Points', '${uc.boundary.length}'),
                _InfoLine('Center',
                    '${ucCenter.latitude.toStringAsFixed(4)}, ${ucCenter.longitude.toStringAsFixed(4)}',
                    monospace: true),
              ],
            ),

            const SizedBox(height: 20),
            const Text('Assigned Admin', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            FutureBuilder<QuerySnapshot>(
              future: firestore.collection('admins').where('ucId', isEqualTo: uc.id).limit(1).get(),
              builder: (_, snap) {
                if (!snap.hasData) {
                  return const Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(color: AppColors.primary));
                }
                if (snap.data!.docs.isEmpty) {
                  return Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.warning.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.warning.withValues(alpha: 0.3)),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.warning_amber, color: AppColors.warning, size: 20),
                        SizedBox(width: 8),
                        Expanded(child: Text('No admin assigned', style: TextStyle(color: AppColors.warning, fontWeight: FontWeight.w600))),
                      ],
                    ),
                  );
                }
                final data = snap.data!.docs.first.data() as Map<String, dynamic>;
                return _InfoBox(
                  children: [
                    _InfoLine('Name', data['name'] ?? 'Admin'),
                    _InfoLine('Email', data['email'] ?? ''),
                    _InfoLine('Role', data['role'] ?? 'admin'),
                  ],
                );
              },
            ),

            const SizedBox(height: 20),
            const Text('Complaint Statistics', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            StreamBuilder<List<Complaint>>(
              stream: service.getAllComplaints(),
              builder: (_, snap) {
                if (!snap.hasData) {
                  return const Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(color: AppColors.primary));
                }
                final ucComplaints = snap.data!.where((c) => c.ucId == uc.id).toList();
                final pending = ucComplaints.where((c) => c.status == ComplaintStatus.pending).length;
                final inProgress = ucComplaints.where((c) => c.status == ComplaintStatus.inProgress).length;
                final resolved = ucComplaints.where((c) => c.status == ComplaintStatus.resolved).length;
                final disputed = ucComplaints.where((c) => c.status == ComplaintStatus.disputed).length;
                final pothole = ucComplaints.where((c) => c.category == IssueCategory.pothole).length;
                final garbage = ucComplaints.where((c) => c.category == IssueCategory.garbage).length;
                final rate = ucComplaints.isNotEmpty ? (resolved / ucComplaints.length * 100).toStringAsFixed(0) : '0';

                return Column(
                  children: [
                    Row(
                      children: [
                        _MiniStat('Total', ucComplaints.length, AppColors.primary),
                        const SizedBox(width: 8),
                        _MiniStat('Pending', pending, AppColors.warning),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _MiniStat('In Progress', inProgress, AppColors.primaryLight),
                        const SizedBox(width: 8),
                        _MiniStat('Resolved', resolved, AppColors.success),
                      ],
                    ),
                    if (disputed > 0) ...[
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.error.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.gavel, color: AppColors.error, size: 18),
                            const SizedBox(width: 8),
                            Text('$disputed disputed',
                                style: const TextStyle(color: AppColors.error, fontWeight: FontWeight.w700)),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    _InfoBox(
                      children: [
                        _InfoLine('Resolution Rate', '$rate%'),
                        _InfoLine('Pothole reports', '$pothole'),
                        _InfoLine('Garbage reports', '$garbage'),
                      ],
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

class _InfoBox extends StatelessWidget {
  final List<Widget> children;
  const _InfoBox({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  final String label;
  final String value;
  final bool monospace;
  const _InfoLine(this.label, this.value, {this.monospace = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary, fontWeight: FontWeight.w500)),
          ),
          Expanded(
            child: Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, fontFamily: monospace ? 'monospace' : null)),
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String label;
  final int count;
  final Color color;
  const _MiniStat(this.label, this.count, this.color);

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$count', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: color)),
            Text(label, style: TextStyle(fontSize: 11, color: color.withValues(alpha: 0.8))),
          ],
        ),
      ),
    );
  }
}
