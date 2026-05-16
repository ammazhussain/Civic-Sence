import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import '../../models/complaint.dart';
import '../../services/auth_service.dart';
import '../../services/complaint_service.dart';
import '../../utils/constants.dart';
import 'admin_complaint_detail.dart';
import 'admin_dashboard.dart';

class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({super.key});

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    final user = auth.currentUser;
    final service = ComplaintService();

    final ucId = user?.ucId ?? '';
    final ucName = user?.ucName ?? 'All Areas';

    final stream = ucId.isNotEmpty
        ? service.getComplaintsByUC(ucId)
        : service.getAllComplaints();

    final ucBoundary = _getUCBoundary(ucId);
    final ucCenter = _getUCCenter(ucBoundary);

    return Scaffold(
      body: SafeArea(
        child: StreamBuilder<List<Complaint>>(
          stream: stream,
          builder: (context, snapshot) {
            final complaints = snapshot.data ?? [];
            final total = complaints.length;
            final pending = complaints.where((c) => c.status == ComplaintStatus.pending).length;
            final inProgress = complaints.where((c) => c.status == ComplaintStatus.inProgress).length;
            final resolved = complaints.where((c) => c.status == ComplaintStatus.resolved).length;
            final disputed = complaints.where((c) => c.status == ComplaintStatus.disputed).length;
            final flagged = complaints.where((c) => c.isFlagged).length;

            final markers = <Marker>{};
            for (final c in complaints) {
              markers.add(Marker(
                markerId: MarkerId(c.id),
                position: LatLng(c.latitude, c.longitude),
                icon: BitmapDescriptor.defaultMarkerWithHue(
                  c.category == IssueCategory.pothole
                      ? BitmapDescriptor.hueRed
                      : c.category == IssueCategory.garbage
                          ? BitmapDescriptor.hueYellow
                          : BitmapDescriptor.hueGreen,
                ),
                infoWindow: InfoWindow(title: c.categoryLabel, snippet: c.description),
                onTap: () => Navigator.push(context, MaterialPageRoute(
                  builder: (_) => AdminComplaintDetail(complaint: c),
                )),
              ));
            }

            return SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 24,
                          backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                          child: const Icon(Icons.admin_panel_settings, color: AppColors.primary, size: 26),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Welcome, ${user?.name ?? 'Admin'}',
                                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                              Text(user?.email ?? '',
                                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.logout, color: AppColors.error),
                          tooltip: 'Logout',
                          onPressed: () => _confirmLogout(context),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.account_balance, size: 18, color: AppColors.primary),
                          const SizedBox(width: 10),
                          Text('Managing: $ucName',
                              style: const TextStyle(fontSize: 13, color: AppColors.primary, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(20, 20, 20, 0),
                    child: Text('Overview', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                    child: GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 1.6,
                      children: [
                        _StatTile(
                          label: 'Total Reports', count: total, color: AppColors.primary, icon: Icons.bar_chart,
                          onTap: () => _showFilteredComplaints(context, 'All Reports', complaints),
                        ),
                        _StatTile(
                          label: 'Pending', count: pending, color: AppColors.warning, icon: Icons.hourglass_empty,
                          onTap: () => _showFilteredComplaints(context, 'Pending', complaints.where((c) => c.status == ComplaintStatus.pending).toList()),
                        ),
                        _StatTile(
                          label: 'In Progress', count: inProgress, color: AppColors.primaryLight, icon: Icons.construction,
                          onTap: () => _showFilteredComplaints(context, 'In Progress', complaints.where((c) => c.status == ComplaintStatus.inProgress).toList()),
                        ),
                        _StatTile(
                          label: 'Resolved', count: resolved, color: AppColors.success, icon: Icons.check_circle_outline,
                          onTap: () => _showFilteredComplaints(context, 'Resolved', complaints.where((c) => c.status == ComplaintStatus.resolved).toList()),
                        ),
                      ],
                    ),
                  ),
                  if (disputed > 0)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                      child: GestureDetector(
                        onTap: () => _showFilteredComplaints(context, 'Disputed',
                            complaints.where((c) => c.status == ComplaintStatus.disputed).toList()),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          decoration: BoxDecoration(
                            color: AppColors.error.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.gavel, color: AppColors.error, size: 20),
                              const SizedBox(width: 10),
                              Text('$disputed disputed report${disputed == 1 ? '' : 's'} — tap to view',
                                  style: const TextStyle(color: AppColors.error, fontWeight: FontWeight.w600, fontSize: 13)),
                              const Spacer(),
                              const Icon(Icons.chevron_right, color: AppColors.error, size: 20),
                            ],
                          ),
                        ),
                      ),
                    ),
                  if (flagged > 0)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                      child: GestureDetector(
                        onTap: () => _showFilteredComplaints(context, 'Flagged',
                            complaints.where((c) => c.isFlagged).toList()),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          decoration: BoxDecoration(
                            color: AppColors.warning.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.warning.withValues(alpha: 0.3)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.flag, color: AppColors.warning, size: 20),
                              const SizedBox(width: 10),
                              Text('$flagged flagged report${flagged == 1 ? '' : 's'} — tap to review',
                                  style: TextStyle(color: AppColors.warning, fontWeight: FontWeight.w600, fontSize: 13)),
                              const Spacer(),
                              Icon(Icons.chevron_right, color: AppColors.warning, size: 20),
                            ],
                          ),
                        ),
                      ),
                    ),
                  if (ucBoundary != null) ...[
                    const Padding(
                      padding: EdgeInsets.fromLTRB(20, 20, 20, 0),
                      child: Text('Area Map', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                      child: Container(
                        height: 260,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.border),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: GoogleMap(
                          initialCameraPosition: CameraPosition(target: ucCenter!, zoom: 14),
                          onMapCreated: (_) {},
                          markers: markers,
                          polygons: {
                            Polygon(
                              polygonId: const PolygonId('uc_boundary'),
                              points: ucBoundary,
                              strokeWidth: 2,
                              strokeColor: AppColors.primary,
                              fillColor: AppColors.primary.withValues(alpha: 0.1),
                            ),
                          },
                          myLocationEnabled: false,
                          zoomControlsEnabled: false,
                        ),
                      ),
                    ),
                  ] else
                    const SizedBox(height: 20),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  void _showFilteredComplaints(BuildContext context, String title, List<Complaint> complaints) {
    Navigator.push(context, MaterialPageRoute(
      builder: (_) => _FilteredComplaintsScreen(title: title, complaints: complaints),
    ));
  }

  List<LatLng>? _getUCBoundary(String ucId) {
    if (ucId.isEmpty) return null;
    for (final uc in ComplaintService.unionCouncils) {
      if (uc.id == ucId) {
        return uc.boundary.map((p) => LatLng(p.lat, p.lng)).toList();
      }
    }
    return null;
  }

  LatLng? _getUCCenter(List<LatLng>? boundary) {
    if (boundary == null || boundary.isEmpty) return null;
    double lat = 0, lng = 0;
    for (final p in boundary) {
      lat += p.latitude;
      lng += p.longitude;
    }
    return LatLng(lat / boundary.length, lng / boundary.length);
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
    }
  }
}

class _FilteredComplaintsScreen extends StatelessWidget {
  final String title;
  final List<Complaint> complaints;

  const _FilteredComplaintsScreen({required this.title, required this.complaints});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('$title (${complaints.length})')),
      body: complaints.isEmpty
          ? const Center(child: Text('No complaints', style: TextStyle(color: AppColors.textSecondary)))
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: complaints.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final c = complaints[i];
                final color = c.category == IssueCategory.pothole ? AppColors.potholeColor
                    : c.category == IssueCategory.garbage ? AppColors.garbageColor : AppColors.textSecondary;
                final statusColor = c.status == ComplaintStatus.pending ? AppColors.warning
                    : c.status == ComplaintStatus.inProgress ? AppColors.primary
                    : c.status == ComplaintStatus.disputed ? AppColors.error : AppColors.success;
                return ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: const BorderSide(color: AppColors.border),
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  leading: Container(
                    width: 44, height: 44,
                    decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
                    child: Icon(c.category == IssueCategory.pothole ? Icons.warning_rounded : Icons.delete_rounded, color: color, size: 22),
                  ),
                  title: Text(c.description, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                  subtitle: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(color: statusColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(4)),
                        child: Text(c.statusLabel, style: TextStyle(fontSize: 10, color: statusColor, fontWeight: FontWeight.w600)),
                      ),
                      const SizedBox(width: 6),
                      Expanded(child: Text(c.address, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary))),
                    ],
                  ),
                  trailing: const Icon(Icons.chevron_right, size: 20, color: AppColors.textSecondary),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AdminComplaintDetail(complaint: c))),
                );
              },
            ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final int count;
  final Color color;
  final IconData icon;
  final VoidCallback onTap;

  const _StatTile({required this.label, required this.count, required this.color, required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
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
            Icon(icon, color: color, size: 28),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('$count', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: color)),
                  Text(label, style: TextStyle(fontSize: 11, color: color.withValues(alpha: 0.8))),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: color.withValues(alpha: 0.5), size: 20),
          ],
        ),
      ),
    );
  }
}
