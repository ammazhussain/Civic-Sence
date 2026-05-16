import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import '../../models/complaint.dart';
import '../../services/auth_service.dart';
import '../../services/complaint_service.dart';
import '../../services/location_service.dart';
import '../../utils/constants.dart';
import '../my_reports/complaint_detail_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _complaintService = ComplaintService();
  final _locationService = LocationService();
  GoogleMapController? _mapController;
  LatLng _currentPosition = const LatLng(33.6844, 73.0479);
  final Set<Marker> _markers = {};
  List<Complaint> _nearbyComplaints = [];
  bool _loading = true;
  String? _userUcId; // UC the user is currently in
  String? _userUcName;

  @override
  void initState() {
    super.initState();
    _initLocation();
  }

  Future<void> _initLocation() async {
    try {
      final pos = await _locationService.getCurrentLocation();
      setState(() => _currentPosition = LatLng(pos.latitude, pos.longitude));
      _mapController?.animateCamera(CameraUpdate.newLatLng(_currentPosition));

      // Determine which UC the user is in
      final uc = _complaintService.getUCForLocation(pos.latitude, pos.longitude);
      if (uc != null) {
        setState(() {
          _userUcId = uc.id;
          _userUcName = uc.name;
        });
      }
    } catch (_) {}
    _loadNearbyComplaints();
  }

  void _loadNearbyComplaints() {
    _complaintService
        .getNearbyComplaints(_currentPosition.latitude, _currentPosition.longitude, 50)
        .listen((complaints) {
      if (mounted) {
        // Filter by user's UC if we have one
        final filtered = _userUcId != null && _userUcId!.isNotEmpty
            ? complaints.where((c) => c.ucId == _userUcId).toList()
            : complaints;

        setState(() {
          _nearbyComplaints = filtered;
          _loading = false;
          _markers.clear();
          for (final c in filtered) {
            _markers.add(Marker(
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
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ComplaintDetailScreen(complaint: c))),
            ));
          }
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthService>().currentUser;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Hello,', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                      Text(user?.name ?? 'User', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.notifications_outlined, color: AppColors.primary),
                    onPressed: () {},
                  ),
                ],
              ),
            ),
            // UC indicator banner
            if (_userUcName != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.location_city, color: AppColors.primary, size: 14),
                      const SizedBox(width: 6),
                      Text('Your UC: $_userUcName',
                          style: const TextStyle(color: AppColors.primary, fontSize: 12, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
              ),
            Expanded(
              flex: 3,
              child: Stack(
                children: [
                  GoogleMap(
                    initialCameraPosition: CameraPosition(target: _currentPosition, zoom: 14),
                    onMapCreated: (c) => _mapController = c,
                    markers: _markers,
                    myLocationEnabled: true,
                    myLocationButtonEnabled: false,
                    zoomControlsEnabled: false,
                  ),
                  Positioned(
                    bottom: 12,
                    right: 12,
                    child: FloatingActionButton.small(
                      backgroundColor: Colors.white,
                      onPressed: () {
                        _mapController?.animateCamera(CameraUpdate.newLatLng(_currentPosition));
                      },
                      child: const Icon(Icons.my_location, color: AppColors.primary, size: 20),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              flex: 2,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _userUcName != null ? 'Issues in ${_userUcName!}' : 'Nearby issues',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                        ),
                        Text('${_nearbyComplaints.length} found',
                            style: const TextStyle(fontSize: 12, color: AppColors.primary, fontWeight: FontWeight.w500)),
                      ],
                    ),
                  ),
                  Expanded(
                    child: _loading
                        ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
                        : _nearbyComplaints.isEmpty
                            ? Center(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.check_circle_outline,
                                        size: 40, color: AppColors.success.withValues(alpha: 0.5)),
                                    const SizedBox(height: 8),
                                    Text(
                                      _userUcId == null
                                          ? 'You are outside any UC area'
                                          : 'No issues in your UC',
                                      style: const TextStyle(color: AppColors.textSecondary),
                                    ),
                                  ],
                                ),
                              )
                            : ListView.builder(
                                scrollDirection: Axis.horizontal,
                                padding: const EdgeInsets.symmetric(horizontal: 16),
                                itemCount: _nearbyComplaints.length,
                                itemBuilder: (_, i) => _NearbyIssueCard(
                                  complaint: _nearbyComplaints[i],
                                  onTap: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(builder: (_) => ComplaintDetailScreen(complaint: _nearbyComplaints[i])),
                                  ),
                                ),
                              ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NearbyIssueCard extends StatelessWidget {
  final Complaint complaint;
  final VoidCallback onTap;

  const _NearbyIssueCard({required this.complaint, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = complaint.category == IssueCategory.pothole
        ? AppColors.potholeColor
        : complaint.category == IssueCategory.garbage
            ? AppColors.garbageColor
            : AppColors.normalColor;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 220,
        margin: const EdgeInsets.only(right: 12, bottom: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Image header
            ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
              child: complaint.imageUrl.isNotEmpty
                  ? Image.memory(
                      base64Decode(complaint.imageUrl),
                      width: double.infinity,
                      height: 90,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        width: double.infinity,
                        height: 90,
                        color: AppColors.surface,
                        child: const Icon(Icons.broken_image, color: AppColors.textSecondary),
                      ),
                    )
                  : Container(
                      width: double.infinity,
                      height: 90,
                      color: AppColors.surface,
                      child: const Icon(Icons.image, color: AppColors.textSecondary),
                    ),
            ),
            // Content
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
                      const SizedBox(width: 6),
                      Text(complaint.categoryLabel, style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w600)),
                      const Spacer(),
                      Text(complaint.statusLabel, style: const TextStyle(fontSize: 10, color: AppColors.textSecondary)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    complaint.description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 4),
                  Text(complaint.address, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
