import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image/image.dart' as img;
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../../models/complaint.dart';
import '../../services/auth_service.dart';
import '../../services/classifier_service.dart';
import '../../services/complaint_service.dart';
import '../../services/location_service.dart';
import '../../utils/constants.dart';

class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key});

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  final _descController = TextEditingController();
  final _complaintService = ComplaintService();
  final _classifierService = ClassifierService();
  final _locationService = LocationService();
  final _picker = ImagePicker();

  File? _image;
  bool _imageEnhanced = false;
  String? _classificationLabel;
  double? _confidence;
  LatLng _pinLocation = const LatLng(33.6844, 73.0479);
  String _address = '';
  bool _classifying = false;
  bool _submitting = false;
  GoogleMapController? _mapController;
  Set<Marker> _markers = {};

  @override
  void initState() {
    super.initState();
    _initLocation();
  }

  Future<void> _initLocation() async {
    try {
      final pos = await _locationService.getCurrentLocation();
      setState(() {
        _pinLocation = LatLng(pos.latitude, pos.longitude);
        _updateMarker();
      });
      _updateAddress();
      _mapController?.animateCamera(CameraUpdate.newLatLng(_pinLocation));
    } catch (_) {
      _updateMarker();
    }
  }

  void _updateMarker() {
    _markers = {
      Marker(
        markerId: const MarkerId('report_pin'),
        position: _pinLocation,
        draggable: true,
        onDragEnd: (newPos) {
          setState(() => _pinLocation = newPos);
          _updateAddress();
        },
      ),
    };
  }

  Future<void> _updateAddress() async {
    final addr = await _locationService.getAddressFromCoordinates(
      _pinLocation.latitude,
      _pinLocation.longitude,
    );
    if (mounted) setState(() => _address = addr);
  }

  bool _isDarkImage(File imageFile) {
    try {
      final bytes = imageFile.readAsBytesSync();
      final image = img.decodeImage(bytes);
      if (image == null) return false;
      final resized = img.copyResize(image, width: 100, height: 100);
      double totalBrightness = 0;
      for (int y = 0; y < resized.height; y++) {
        for (int x = 0; x < resized.width; x++) {
          final pixel = resized.getPixel(x, y);
          totalBrightness +=
              (pixel.r * 0.299 + pixel.g * 0.587 + pixel.b * 0.114);
        }
      }
      final avgBrightness = totalBrightness / (resized.width * resized.height);
      return avgBrightness < 60;
    } catch (_) {
      return false;
    }
  }

  Future<File> _enhanceImage(File imageFile) async {
    final bytes = await imageFile.readAsBytes();
    var image = img.decodeImage(bytes);
    if (image == null) return imageFile;
    image = img.adjustColor(image, brightness: 1.9, contrast: 1.5);
    image = img.adjustColor(image, gamma: 0.6);
    final enhanced = img.encodeJpg(image, quality: 90);
    final enhancedFile = File('${imageFile.path}_enhanced.jpg');
    await enhancedFile.writeAsBytes(enhanced);
    return enhancedFile;
  }

  Future<void> _pickImage(ImageSource source) async {
    final picked = await _picker.pickImage(
      source: source,
      maxWidth: 1024,
      imageQuality: 85,
    );
    if (picked == null) return;
    var file = File(picked.path);

    setState(() {
      _image = file;
      _classificationLabel = null;
      _confidence = null;
      _imageEnhanced = false;
      _classifying = true;
    });

    // Auto-enhance dark images for better AI classification (no user prompt)
    if (_isDarkImage(file)) {
      file = await _enhanceImage(file);
      setState(() {
        _image = file;
        _imageEnhanced = true;
      });
    }

    try {
      final result = await _classifierService.classifyImage(file);
      final label = result['label'] as String;
      final conf = result['confidence'] as double;
      setState(() {
        // 65% confidence threshold - below this we treat it as uncertain
        if (conf < 0.65 && label != 'normal') {
          _classificationLabel = 'uncertain';
          _confidence = conf;
        } else {
          _classificationLabel = label;
          _confidence = conf;
        }
        _classifying = false;
      });
    } catch (e) {
      setState(() => _classifying = false);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Classification failed: $e')));
      }
    }
  }

  Future<void> _submit() async {
    if (_image == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Please add a photo')));
      return;
    }
    if (_classificationLabel == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please wait for image analysis')),
      );
      return;
    }

    if (_classificationLabel == 'normal' ||
        _classificationLabel == 'uncertain') {
      final msg = _classificationLabel == 'uncertain'
          ? 'The AI is not confident this is a civic issue. Please take a clearer outdoor photo, or submit anyway for admin review.'
          : 'The AI did not detect a civic issue in this image. If you still submit, it will be flagged for admin review.';
      final proceed = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          title: Text(
            _classificationLabel == 'uncertain'
                ? 'Low Confidence'
                : 'No Issue Detected',
          ),
          content: Text(msg),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Retake Photo'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Submit Anyway'),
            ),
          ],
        ),
      );
      if (proceed != true) return;
    }

    setState(() => _submitting = true);
    try {
      final auth = context.read<AuthService>();
      final imageUrl = await _complaintService.imageToBase64(_image!);
      final uc = _complaintService.getUCForLocation(
        _pinLocation.latitude,
        _pinLocation.longitude,
      );
      final isNormal =
          _classificationLabel == 'normal' ||
          _classificationLabel == 'uncertain';
      final complaint = Complaint(
        id: const Uuid().v4(),
        userId: auth.uid!,
        userName: auth.currentUser!.name,
        description: _descController.text.trim().isEmpty
            ? _classificationLabel!.toUpperCase()
            : _descController.text.trim(),
        imageUrl: imageUrl,
        category: _classificationLabel == 'pothole'
            ? IssueCategory.pothole
            : _classificationLabel == 'garbage'
            ? IssueCategory.garbage
            : IssueCategory.normal,
        status: ComplaintStatus.pending,
        isFlagged: isNormal,
        latitude: _pinLocation.latitude,
        longitude: _pinLocation.longitude,
        address: _address,
        ucId: uc?.id ?? 'unassigned',
        ucName: uc?.name ?? 'Unassigned',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        statusHistory: [
          StatusUpdate(
            status: ComplaintStatus.pending,
            timestamp: DateTime.now(),
            note: 'Complaint submitted',
          ),
        ],
      );
      await _complaintService.submitComplaint(complaint);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Complaint submitted to ${uc?.name ?? "General"}!'),
            backgroundColor: AppColors.success,
          ),
        );
        setState(() {
          _image = null;
          _classificationLabel = null;
          _confidence = null;
          _imageEnhanced = false;
          _descController.clear();
          _submitting = false;
        });
      }
    } catch (e) {
      setState(() => _submitting = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Report'),
        actions: [
          IconButton(
            icon: const Icon(Icons.help_outline, color: AppColors.primary),
            onPressed: () => showDialog(
              context: context,
              builder: (_) => AlertDialog(
                title: const Text('How to report'),
                content: const Text(
                  '1. Take or choose a photo of the issue\n2. The AI will detect the issue type\n3. Tap on the map to pin the exact location\n4. Add a description (optional)\n5. Submit',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Got it'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GestureDetector(
              onTap: _showImageSourceSheet,
              child: Container(
                height: 180,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                  image: _image != null
                      ? DecorationImage(
                          image: FileImage(_image!),
                          fit: BoxFit.cover,
                        )
                      : null,
                ),
                child: _image == null
                    ? const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.add_photo_alternate_outlined,
                            size: 40,
                            color: AppColors.primary,
                          ),
                          SizedBox(height: 8),
                          Text(
                            'Add Photo',
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                        ],
                      )
                    : null,
              ),
            ),
            if (_imageEnhanced)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: [
                    Icon(
                      Icons.auto_fix_high,
                      size: 16,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 6),
                    const Text(
                      'Image auto-enhanced for better detection',
                      style: TextStyle(fontSize: 12, color: AppColors.primary),
                    ),
                  ],
                ),
              ),
            if (_classifying)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  children: [
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.primary,
                      ),
                    ),
                    SizedBox(width: 8),
                    Text(
                      'Analyzing image...',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            if (_classificationLabel != null && !_classifying)
              Container(
                margin: const EdgeInsets.symmetric(vertical: 12),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: _classificationLabel == 'pothole'
                      ? AppColors.potholeColor.withValues(alpha: 0.1)
                      : _classificationLabel == 'garbage'
                      ? AppColors.garbageColor.withValues(alpha: 0.1)
                      : _classificationLabel == 'uncertain'
                      ? AppColors.warning.withValues(alpha: 0.1)
                      : AppColors.normalColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(
                      _classificationLabel == 'normal'
                          ? Icons.check_circle
                          : _classificationLabel == 'uncertain'
                          ? Icons.help_outline
                          : Icons.warning_rounded,
                      color: _classificationLabel == 'pothole'
                          ? AppColors.potholeColor
                          : _classificationLabel == 'garbage'
                          ? AppColors.garbageColor
                          : _classificationLabel == 'uncertain'
                          ? AppColors.warning
                          : AppColors.normalColor,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _classificationLabel == 'uncertain'
                            ? 'Low confidence — may not be a civic issue'
                            : 'Detected: ${_classificationLabel![0].toUpperCase()}${_classificationLabel!.substring(1)}',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                          color: _classificationLabel == 'pothole'
                              ? AppColors.potholeColor
                              : _classificationLabel == 'garbage'
                              ? AppColors.garbageColor
                              : _classificationLabel == 'uncertain'
                              ? AppColors.warning
                              : AppColors.normalColor,
                        ),
                      ),
                    ),
                    Text(
                      '${(_confidence! * 100).toStringAsFixed(0)}%',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Text(
                  'Location',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: _initLocation,
                  child: Row(
                    children: [
                      Icon(
                        Icons.my_location,
                        size: 14,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Use my location',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.primary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              _address.isEmpty ? 'Tap on map to set location...' : _address,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              height: 200,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: GoogleMap(
                initialCameraPosition: CameraPosition(
                  target: _pinLocation,
                  zoom: 15,
                ),
                onMapCreated: (c) => _mapController = c,
                markers: _markers,
                onTap: (latLng) {
                  setState(() {
                    _pinLocation = latLng;
                    _updateMarker();
                  });
                  _updateAddress();
                },
                myLocationEnabled: true,
                myLocationButtonEnabled: false,
                zoomControlsEnabled: false,
              ),
            ),
            const Center(
              child: Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text(
                  'Tap or drag pin to set issue location',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Add Description (optional)',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _descController,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: 'Briefly describe the issue...',
              ),
            ),
            const SizedBox(height: 24),
            _submitting
                ? const Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  )
                : ElevatedButton(
                    onPressed: _submit,
                    child: const Text('Submit'),
                  ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  void _showImageSourceSheet() {
    showModalBottomSheet(
      context: context,
      builder: (_) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt, color: AppColors.primary),
              title: const Text('Camera'),
              onTap: () {
                Navigator.pop(context);
                _pickImage(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.photo_library,
                color: AppColors.primary,
              ),
              title: const Text('Gallery'),
              onTap: () {
                Navigator.pop(context);
                _pickImage(ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _descController.dispose();
    _classifierService.dispose();
    super.dispose();
  }
}
