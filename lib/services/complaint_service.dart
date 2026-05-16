import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/complaint.dart';

class LatLngPoint {
  final double lat;
  final double lng;
  const LatLngPoint(this.lat, this.lng);
}

class UnionCouncil {
  final String id;
  final String name;
  final String area;
  final List<LatLngPoint> boundary;

  const UnionCouncil({
    required this.id,
    required this.name,
    required this.area,
    required this.boundary,
  });
}

class ComplaintService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference get _complaints => _firestore.collection('complaints');

  static final List<UnionCouncil> unionCouncils = [
    // Bahria University listed FIRST — campus sits inside F-8 sector,
    // so it must be matched before F-8 in the lookup order
    UnionCouncil(
      id: 'uc_bahria_uni',
      name: 'UC Bahria University',
      area: 'Bahria University, E-8, Islamabad',
      boundary: [
        LatLngPoint(33.716106, 73.027119), // W corner
        LatLngPoint(33.716401, 73.028116), // N corner
        LatLngPoint(33.716008, 73.030294), // E corner
        LatLngPoint(33.714759, 73.029436), // S corner
      ],
    ),
    // F-8: 9th Ave (W) to 7th Ave (E), Margalla Rd (N) to Jinnah Ave (S)
    UnionCouncil(
      id: 'uc_f8',
      name: 'UC F-8',
      area: 'F-8, Islamabad',
      boundary: [
        LatLngPoint(33.7200, 73.0148), // NW (9th Ave & Margalla Rd)
        LatLngPoint(33.7202, 73.0240), // N mid
        LatLngPoint(33.7198, 73.0338), // NE (7th Ave & Margalla Rd)
        LatLngPoint(33.7125, 73.0342), // E mid
        LatLngPoint(33.7058, 73.0340), // SE (7th Ave & Jinnah Ave)
        LatLngPoint(33.7052, 73.0242), // S mid
        LatLngPoint(33.7048, 73.0145), // SW (9th Ave & Jinnah Ave)
        LatLngPoint(33.7122, 73.0140), // W mid
      ],
    ),
    // G-9: Jinnah Ave (N), 7th Ave (E), Kashmir Hwy (S), 9th Ave (W)
    UnionCouncil(
      id: 'uc_g9',
      name: 'UC G-9',
      area: 'G-9, Islamabad',
      boundary: [
        LatLngPoint(33.7048, 73.0145), // NW
        LatLngPoint(33.7052, 73.0242), // N mid
        LatLngPoint(33.7058, 73.0340), // NE
        LatLngPoint(33.6988, 73.0345), // E mid
        LatLngPoint(33.6920, 73.0342), // SE
        LatLngPoint(33.6918, 73.0242), // S mid
        LatLngPoint(33.6915, 73.0142), // SW
        LatLngPoint(33.6982, 73.0138), // W mid
      ],
    ),
    // H-8: Kashmir Hwy (N), 7th Ave (E), Srinagar Hwy (S), 9th Ave (W)
    UnionCouncil(
      id: 'uc_h8',
      name: 'UC H-8',
      area: 'H-8, Islamabad',
      boundary: [
        LatLngPoint(33.6915, 73.0142), // NW
        LatLngPoint(33.6918, 73.0242), // N mid
        LatLngPoint(33.6920, 73.0342), // NE
        LatLngPoint(33.6848, 73.0346), // E mid
        LatLngPoint(33.6778, 73.0344), // SE
        LatLngPoint(33.6775, 73.0242), // S mid
        LatLngPoint(33.6772, 73.0140), // SW
        LatLngPoint(33.6845, 73.0136), // W mid
      ],
    ),
    // Saddar Rawalpindi: Mall Rd (W) to Murree Rd (E)
    UnionCouncil(
      id: 'uc_saddar',
      name: 'UC Saddar',
      area: 'Saddar, Rawalpindi',
      boundary: [
        LatLngPoint(33.6038, 73.0368), // NW (Mall Rd & Committee Chowk)
        LatLngPoint(33.6042, 73.0455), // N mid
        LatLngPoint(33.6035, 73.0592), // NE (Murree Rd north)
        LatLngPoint(33.5975, 73.0610), // E mid
        LatLngPoint(33.5905, 73.0598), // SE
        LatLngPoint(33.5898, 73.0480), // S mid
        LatLngPoint(33.5892, 73.0362), // SW
        LatLngPoint(33.5960, 73.0355), // W mid
      ],
    ),
    // Gulshan Abad — Adyala Road, Rawalpindi (traced from Google Maps boundary)
    UnionCouncil(
      id: 'uc_gulshan',
      name: 'UC Gulshan Abad',
      area: 'Gulshan Abad, Adyala Road, Rawalpindi',
      boundary: [
        LatLngPoint(33.5380, 73.0510), // NW
        LatLngPoint(33.5390, 73.0580), // N
        LatLngPoint(33.5370, 73.0650), // NE
        LatLngPoint(33.5340, 73.0700), // E upper
        LatLngPoint(33.5300, 73.0720), // E
        LatLngPoint(33.5250, 73.0700), // SE
        LatLngPoint(33.5200, 73.0660), // S
        LatLngPoint(33.5180, 73.0600), // S lower
        LatLngPoint(33.5190, 73.0530), // SW
        LatLngPoint(33.5220, 73.0480), // W lower
        LatLngPoint(33.5280, 73.0470), // W
        LatLngPoint(33.5340, 73.0490), // NW return
      ],
    ),
    // Morgah — south Rawalpindi (traced from Google Maps boundary)
    UnionCouncil(
      id: 'uc_morgah',
      name: 'UC Morgah',
      area: 'Morgah, Rawalpindi',
      boundary: [
        LatLngPoint(33.5620, 73.0720), // NW
        LatLngPoint(33.5640, 73.0780), // N
        LatLngPoint(33.5630, 73.0840), // NE
        LatLngPoint(33.5600, 73.0880), // E upper
        LatLngPoint(33.5560, 73.0910), // E
        LatLngPoint(33.5510, 73.0910), // SE
        LatLngPoint(33.5450, 73.0880), // S
        LatLngPoint(33.5420, 73.0830), // SW lower
        LatLngPoint(33.5430, 73.0770), // W lower
        LatLngPoint(33.5460, 73.0720), // W
        LatLngPoint(33.5510, 73.0700), // NW lower
        LatLngPoint(33.5570, 73.0700), // NW upper
      ],
    ),
    // Kalma Chowk — 1km radius area, Rawalpindi
    UnionCouncil(
      id: 'uc_kalma_chowk',
      name: 'UC Kalma Chowk',
      area: 'Kalma Chowk, Rawalpindi',
      boundary: [
        LatLngPoint(33.5817, 73.0230), // NW
        LatLngPoint(33.5817, 73.0339), // N
        LatLngPoint(33.5817, 73.0450), // NE
        LatLngPoint(33.5727, 73.0450), // E
        LatLngPoint(33.5637, 73.0450), // SE
        LatLngPoint(33.5637, 73.0339), // S
        LatLngPoint(33.5637, 73.0230), // SW
        LatLngPoint(33.5727, 73.0230), // W
      ],
    ),
  ];

  UnionCouncil? getUCForLocation(double lat, double lng) {
    for (final uc in unionCouncils) {
      if (_isPointInPolygon(LatLngPoint(lat, lng), uc.boundary)) {
        return uc;
      }
    }
    return null;
  }

  bool _isPointInPolygon(LatLngPoint point, List<LatLngPoint> polygon) {
    bool inside = false;
    int j = polygon.length - 1;
    for (int i = 0; i < polygon.length; i++) {
      if ((polygon[i].lng > point.lng) != (polygon[j].lng > point.lng) &&
          point.lat < (polygon[j].lat - polygon[i].lat) * (point.lng - polygon[i].lng) /
                  (polygon[j].lng - polygon[i].lng) + polygon[i].lat) {
        inside = !inside;
      }
      j = i;
    }
    return inside;
  }

  double _distanceKm(double lat1, double lng1, double lat2, double lng2) {
    const r = 6371.0;
    final dLat = _toRad(lat2 - lat1);
    final dLng = _toRad(lng2 - lng1);
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_toRad(lat1)) * cos(_toRad(lat2)) * sin(dLng / 2) * sin(dLng / 2);
    return r * 2 * atan2(sqrt(a), sqrt(1 - a));
  }

  double _toRad(double deg) => deg * pi / 180;

  Future<String> imageToBase64(File imageFile) async {
    final bytes = await imageFile.readAsBytes();
    return base64Encode(bytes);
  }

  Future<void> submitComplaint(Complaint complaint) async {
    await _complaints.doc(complaint.id).set(complaint.toFirestore());
  }

  Stream<List<Complaint>> getUserComplaints(String userId) {
    return _complaints
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map((snap) {
      final list = snap.docs.map((d) => Complaint.fromFirestore(d)).toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  Stream<List<Complaint>> getAllComplaints() {
    return _complaints.snapshots().map((snap) {
      final list = snap.docs.map((d) => Complaint.fromFirestore(d)).toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  Stream<List<Complaint>> getNearbyComplaints(double lat, double lng, double radiusKm) {
    return _complaints.snapshots().map((snap) {
      return snap.docs
          .map((d) => Complaint.fromFirestore(d))
          .where((c) {
            // Hide flagged complaints
            if (c.isFlagged) return false;
            // Hide complaints that are resolved AND verified by user
            // (i.e., resolved status with no pending verification = closed)
            if (c.status == ComplaintStatus.resolved && !c.verificationPending) {
              return false;
            }
            // Check distance
            return _distanceKm(lat, lng, c.latitude, c.longitude) <= radiusKm;
          })
          .toList();
    });
  }

  Stream<List<Complaint>> getComplaintsByUC(String ucId) {
    return _complaints
        .where('ucId', isEqualTo: ucId)
        .snapshots()
        .map((snap) {
      final list = snap.docs.map((d) => Complaint.fromFirestore(d)).toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  Future<void> updateStatus(String complaintId, ComplaintStatus newStatus, String note) async {
    final update = StatusUpdate(
      status: newStatus,
      timestamp: DateTime.now(),
      note: note,
    );
    final data = <String, dynamic>{
      'status': newStatus.name,
      'updatedAt': Timestamp.now(),
      'statusHistory': FieldValue.arrayUnion([update.toMap()]),
    };
    if (newStatus == ComplaintStatus.resolved) {
      data['verificationPending'] = true;
    }
    await _complaints.doc(complaintId).update(data);
  }

  Future<void> verifyResolution(String complaintId) async {
    final update = StatusUpdate(
      status: ComplaintStatus.resolved,
      timestamp: DateTime.now(),
      note: 'Resolution verified by citizen',
    );
    await _complaints.doc(complaintId).update({
      'verificationPending': false,
      'updatedAt': Timestamp.now(),
      'statusHistory': FieldValue.arrayUnion([update.toMap()]),
    });
  }

  Future<void> disputeResolution(String complaintId, String reason) async {
    final update = StatusUpdate(
      status: ComplaintStatus.disputed,
      timestamp: DateTime.now(),
      note: 'Disputed by citizen: $reason',
    );
    await _complaints.doc(complaintId).update({
      'status': ComplaintStatus.disputed.name,
      'verificationPending': false,
      'disputeCount': FieldValue.increment(1),
      'updatedAt': Timestamp.now(),
      'statusHistory': FieldValue.arrayUnion([update.toMap()]),
    });
  }

  Stream<List<Complaint>> getPendingVerifications(String userId) {
    return _complaints
        .where('userId', isEqualTo: userId)
        .where('verificationPending', isEqualTo: true)
        .snapshots()
        .map((snap) => snap.docs.map((d) => Complaint.fromFirestore(d)).toList());
  }

  Future<void> uploadAfterImage(String complaintId, String base64Image) async {
    await _complaints.doc(complaintId).update({
      'afterImageUrl': base64Image,
      'updatedAt': Timestamp.now(),
    });
  }

  Future<void> deleteComplaint(String complaintId) async {
    await _complaints.doc(complaintId).delete();
  }
}
